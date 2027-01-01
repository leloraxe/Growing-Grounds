-- The server accepts changes. Clients can preview drafts and read confirmed choices.
return function(E, fs)
    local S={}
    local F,valid,guid = E.footprint,E.valid,E.util.guid
    local enabled=E.config.baseShapes==true and not E.config.resetToVanilla
    local state=enabled and dofile(E.root..'src/shape_state.lua')(E,fs)
    local safety=dofile(E.root..'src/shape_safety.lua')(E)
    local boundary=dofile(E.root..'src/shape_boundary.lua')(E)
    local membership=dofile(E.root..'src/shape_membership.lua')(E,S)
    local work=dofile(E.root..'src/shape_work.lua')(E,S)
    local payment=dofile(E.root..'src/shape_payment.lua')(E)
    S.price,S.cost=payment.price,payment.cost
    local storageInstalled=false
    local function installStorage()
        if storageInstalled or E.config.resetToVanilla then return end
        storageInstalled=true
        dofile(E.root..'src/shape_storage.lua')(E,S).install()
    end
    local ready, placed = false, {}
    local default={shape=E.config.baseShapeDefault or 'circle',angle=0,sizing=E.config.baseShapeSizing or 'equal'}
    local circle={shape='circle',angle=0,sizing=default.sizing}
    local function usable(b)
        return valid(b) and not b.bTemporary and b:IsAvailable()
    end
    function S.active() return ready and not E.config.resetToVanilla end
    function S.hasCustom() return S.active() and state.any() end
    function S.custom(id) return S.active() and state.get(id)~=nil end
    function S.choice(b) return S.active() and state.get(guid(b:GetId())) or circle end
    -- Palworld rebuilds ownership from its saved radius before Lua sees jobs.
    -- Keep that circle inside the shape. GG progression still uses the full
    -- reference radius, so loading the same save never compounds the scaling.
    local function scale(c)
        if not c or c.shape=='circle' or c.sizing=='enclose' then return 1 end
        return F.new(c.shape,1,c.sizing,0).scale
    end
    function S.nativeRadius(b,reference)
        return reference*scale(S.choice(b))
    end
    function S.radius(b,c)
        if not c then
            if E.runtime.isAuthority(b) then c=S.choice(b)
            else c=E.shapeSync.read(b) end
        end
        return b:GetRange()/scale(c)
    end
    function S.geometry(b,r)
        local c=S.choice(b)
        if c.shape~='circle' then return F.new(c.shape,r,'enclose',c.angle) end
    end
    function S.visible(b,box)
        if not usable(b) then return end
        if E.runtime.isAuthority(b) then
            if S.hasCustom() then return S.geometry(b,membership.radius(b)) end
            return
        end
        local c=E.shapeSync.read(b,box)
        if c and c.shape~='circle' then
            -- A guest can join a shaped world with local settings left at defaults.
            installStorage()
            return F.new(c.shape,b:GetRange(),'enclose',c.angle)
        end
    end
    local function localGuild(base)
        if E.runtime.isDedicated(base) then return end
        local util=E.objects.find('/Script/Pal.Default__PalUtility')
        local pc=util:GetLocalPlayerController(base)
        if valid(pc) and valid(pc.PlayerState) then
            local guild=pc.PlayerState.GuildBelongTo
            if valid(guild) then return guid(guild:GetId()),pc end
        end
    end
    function S.balance(base)
        local _,pc=localGuild(base)
        return payment.balance(pc)
    end
    function S.options(base)
        if not usable(base) then return end
        local c,edit,price
        if E.runtime.isAuthority(base) then
            if not S.active() then return end
            c=S.choice(base)
            edit=E.config.baseShapePerBase~=false
            price=S.price
        else
            c=E.shapeSync.read(base)
            if not c then return end
            edit=c.canEdit
            price=c.price
        end
        local guild=guid(base:GetGroupIdBelongTo())
        if guild=='0:0:0:0' or E.util.read(function()return localGuild(base)end)~=guild then return end
        return {shape=c.shape,sizing=c.sizing,angle=c.angle,canEdit=edit,radius=S.radius(base,c),price=price}
    end

    local function save(base,c,price,pc,guild)
        if not state.valid(c) then return false,'Invalid shape' end
        local safe,reason,fp,retry=safety.check(base,c)
        if not safe then return false,reason,retry end
        local previous=base:GetRange()
        local key=guid(base:GetId())
        local paid,refund=payment.debit(pc,guild,price)
        if not paid then return false,'Payment unavailable' end
        local ok,saved=E.guard('save base shape',function()
            base.AreaRange=fp.scale
            assert(math.abs(base:GetRange()-fp.scale)<0.1,'Base radius unavailable')
            return state.put(key,c)
        end)
        if not ok or not saved then
            E.guard('restore base radius',function() base.AreaRange=previous end)
            if refund then refund() end
            return false,'Shape could not be saved'
        end
        work.reset()
        placed[key]=nil
        return true
    end
    function S.accept(base,c,guild,pc)
        if not S.active() or E.config.baseShapePerBase==false or not usable(base)
            or not E.runtime.isAuthority(base) or not guild or guild=='0:0:0:0'
            or guid(base:GetGroupIdBelongTo())~=guild then return false,'Base unavailable' end
        if not state.valid(c) then return false,'Invalid shape' end
        local price=S.cost(S.choice(base),c,S.price)
        local ok,reason=save(base,c,price,pc,guild)
        return ok,reason
    end
    local function editable(base)
        local o=S.options(base)
        return o and o.canEdit
    end
    function S.apply(base,c,quote)
        local current=S.options(base)
        if not current or not current.canEdit or current.price~=quote then return false,'Base unavailable' end
        if not E.runtime.isAuthority(base) then
            local sent,message=E.shapeSync.request(base,c,quote)
            return sent,message,sent
        end
        return S.accept(base,c,localGuild(base))
    end
    function S.preview(base,c)
        if not editable(base) then return false,'Base unavailable' end
        return boundary.show(base,F.new(c.shape,S.radius(base),c.sizing,c.angle))
    end
    function S.cancel() boundary.clear() end
    function S.reset() placed={}; work.reset(); boundary.reset() end

    -- A streamed Palbox can belong to an old save. Only a new placement
    -- receives the host's default, including the first Palbox in a world.
    function S.placed(object)
        if default.shape=='circle' or not valid(object) or
                object.MapObjectMasterDataId:ToString()~='PalBoxV2' then return end
        local id=guid(object.BaseCampIdBelongTo)
        if id~='0:0:0:0' and not state.get(id) and E.runtime.isAuthority(object) then
            placed[id]='new'
        end
    end

    function S.reserve(b)
        if not S.active() then return 1 end
        return safety.reserve(b and S.choice(b) or default)
    end
    function S.refresh(own,boxes)
        if not own or not boxes then return end
        if S.active() then
            for id,stage in pairs(placed) do
                local entry=own[id]
                if state.get(id) then
                    placed[id]=nil
                elseif entry and usable(entry.base) and valid(boxes[id]) then
                    local ok,err,retry=save(entry.base,default,0)
                    if retry then
                        -- Another Palbox is loading. Recheck all safety rules next refresh.
                        placed[id]='waiting'
                    elseif not ok then
                        placed[id]=nil
                        E.log('New base kept its circle. '..tostring(err))
                    end
                elseif stage=='waiting' then
                    placed[id]=nil
                end
            end
        end
        local ok=E.guard('station selection',function() work.refresh(own) end)
        if not ok then work.reset() end
        E.shapeSync.serve(own,boxes)
        if E.runtime.dedicatedServer()==false then
            boundary.refresh((S.hasCustom() or E.runtime.isGuest()) and boxes or nil)
        end
    end
    function S.install()
        if not enabled then return end
        if not state.readable then E.log('Cannot read base-shapes.txt. Base shapes disabled.');return end
        if not state.valid(default) then E.log('Invalid base shape defaults. Base shapes disabled.');return end
        membership.install()
        installStorage()
        work.install()
        ready=true
        E.log('Base shape registration enabled')
    end
    return S
end
