-- Native level hooks can miss internal calls, and radius has no OnRep callback.
-- Observe only the small event-maintained base set; never search the world here.
-- Mission screens are not watched: their own hooks redraw them (src/ui.lua), the 5 s refresh reconciles.
return function(E)
    local C,previous,inHand={},{},''
    local function positive(n) return type(n)=='number' and n==n and n>0 and n<math.huge end
    function C.check()
        local models,names=E.objects.tracked('PalBaseCampModel')
        if not models then return false end
        local current,changed={},false
        -- The server and a co-op host build their values directly and never read
        -- the preview, so only a client watches its revision. Decide once per tick.
        local watchPreview
        -- tracked returned only objects found valid, under the name in names, a moment ago.
        for i,model in ipairs(models) do
            if model:IsAvailable() and not model.bTemporary then
                local name=names[i]
                local level,radius=model:GetLevel(),model:GetRange()
                if positive(level) and level%1==0 and positive(radius) then
                    if watchPreview==nil then watchPreview=E.preview~=nil and not E.runtime.isAuthority(model) end
                    local preview=watchPreview and E.preview.revision(model) or nil
                    current[name]={level=level,radius=radius,preview=preview}
                    local old=previous[name]
                    if not old or old.level~=level or math.abs(old.radius-radius)>0.1 or old.preview~=preview then changed=true end
                end
            end
        end
        for name in pairs(previous) do if not current[name] then changed=true end end
        previous=current
        -- A Palbox taken in hand changes build state without any base changing, and can do so
        -- after the notification of its creation: its boundary must not wait five seconds.
        local held=''
        local runtime=E.runtime
        local isPlacing=runtime and runtime.isPlacing
        -- A dedicated server has no player to hold a Palbox: it reads none of these states.
        if isPlacing and not (runtime.dedicatedServer and runtime.dedicatedServer()) then
            for _,box in ipairs(E.objects.tracked('BP_BuildObject_PalBoxV2_C') or {}) do
                if isPlacing(box) then held=held..box:GetFullName()..';' end
            end
        end
        if held~=inHand then inHand=held;changed=true end
        return changed
    end
    function C.install(refresh)
        local quiet=0
        LoopInGameThreadWithDelay(250,function()
            if E.chestUI then E.guard('chest UI observer',E.chestUI.check) end
            -- A dedicated server writes the radius itself and hears level changes from their hook, so its
            -- tracker has little to find: one look a second. Not known yet reads as a machine with a player.
            local runtime=E.runtime
            if runtime and runtime.dedicatedServer and runtime.dedicatedServer()==true then
                quiet=(quiet+1)%4
                if quiet~=0 then return end
            end
            local ok,changed=E.guard('base change observer',C.check)
            if ok and changed then refresh() end
        end)
    end
    return C
end
