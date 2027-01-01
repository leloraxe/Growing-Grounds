-- Only the synchronous material query or build sees the extended membership.
-- Keep Palworld's own inventory, permissions, costs and occupancy events.
return function(E,S)
    local valid,guid=E.valid,E.util.guid
    local zero={A=0,B=0,C=0,D=0}
    local empty=guid(zero)
    local function same(a,b)
        return valid(a) and valid(b) and a:GetAddress()==b:GetAddress()
    end
    local function sender(component)
        if not valid(component) then return end
        local transmitter=component:GetOwner()
        if not valid(transmitter) then return end
        local pc=transmitter:GetOwner()
        if valid(pc) and same(pc.Transmitter,transmitter) and same(transmitter.Player,component) then
            return pc
        end
    end
    local function localPlayer(context)
        if not valid(context) or E.runtime.isDedicated(context) then return end
        local utility=E.objects.find('/Script/Pal.Default__PalUtility')
        if valid(utility) then return utility:GetLocalPlayerController(context) end
    end

    local function extension(guild,authority,at,target)
        local found
        for _,base in ipairs(E.objects.all('PalBaseCampModel')) do
            if valid(base) and not base.bTemporary and base:IsAvailable()
                    and guid(base:GetGroupIdBelongTo())==guild and E.runtime.isAuthority(base)==authority then
                local origin=base:GetTransform().Translation
                local x,y=at.X-origin.X,at.Y-origin.Y
                local d2=x*x+y*y
                -- The largest supported outline (triangle) reaches two radii.
                -- Don't look up a replicated Palbox record for distant bases.
                if d2<=4*base:GetRange()^2 then
                    local fp=S.visible(base)
                    if fp and d2>fp.scale^2 and fp:contains(x,y)
                            and (not target or fp:contains(target.X-origin.X,target.Y-origin.Y)) then
                        if found then return end -- never choose between conflicting records
                        local id=base:GetId()
                        if guid(id)==empty then return end
                        found={A=id.A,B=id.B,C=id.C,D=id.D}
                    end
                end
            end
        end
        return found
    end

    local function enter(frame,kind,self,context,second)
        local build=kind=='build'
        local pc,target
        if build then
            if not S.active() or not S.hasCustom() then return end
            pc=sender(self:get())
            target=second:get()
            if not target then return end
        else
            pc=localPlayer(context:get())
        end
        if not valid(pc) then return end
        local authority=E.runtime.isAuthority(pc)
        if authority==true then
            if not S.active() or not S.hasCustom() then return end
        elseif build or authority~=false then return end
        local pawn=pc.Pawn
        if not valid(pawn) or not same(pawn:GetController(),pc)
                or pawn:HasAuthority()~=authority then return end
        local check=pawn.InsideBaseCampCheckComponent
        if not valid(check) or guid(check.NowInsideBaseCampID)~=empty then return end
        local state=pc.PlayerState
        if not valid(state) or not valid(state.GuildBelongTo) then return end
        if kind=='combined' then
            local uid=guid(second:get())
            if uid==empty or uid~=guid(state.PlayerUId) then return end
        end
        local guild=guid(state.GuildBelongTo:GetId())
        if guild==empty then return end
        local id=extension(guild,authority,pawn:K2_GetActorLocation(),target)
        if not id then return end
        frame.check,frame.id=check,id
        check.NowInsideBaseCampID=id
    end

    -- Suspend even across different hooks. A nested request must qualify on
    -- its own, and native changes to a different base must win on return.
    local stack={}
    local function restore(frame)
        if frame and valid(frame.check) and guid(frame.check.NowInsideBaseCampID)==guid(frame.id) then
            frame.check.NowInsideBaseCampID=zero
            return true
        end
    end
    local function register(path,kind)
        local function before(self,context,second)
            local parent=stack[#stack]
            local frame={}
            stack[#stack+1]=frame
            local ok=E.guard('shape storage',function()
                frame.resume=restore(parent)
                enter(frame,kind,self,context,second)
            end)
            if not ok then E.guard('shape storage rollback',function() restore(frame) end) end
        end
        local function after()
            local frame=table.remove(stack)
            if not frame then return end
            E.guard('shape storage restore',function() restore(frame) end)
            if frame.resume then
                local parent=stack[#stack]
                E.guard('shape storage resume',function()
                    if valid(parent.check) and guid(parent.check.NowInsideBaseCampID)==empty then
                        parent.check.NowInsideBaseCampID=parent.id
                    end
                end)
            end
        end
        local a,b=RegisterHook('/Script/Pal.'..path,before,after)
        assert(type(a)=='number' and a>=0 and type(b)=='number' and b>=0,'Missing hook '..path)
    end
    return {install=function()
        register('PalItemUtility:CountLocalPlayerInsideBaseCampItemNum64')
        register('PalItemUtility:CountLocalPlayerAndInsideBaseCampItemNum64','combined')
        register('PalNetworkPlayerComponent:RequestBuild_ToServer','build')
    end}
end
