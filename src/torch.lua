-- Server-owned torch burn time. A torch inside a valid base burns for its native
-- IgnitionMinutes * (100 + bonus) / 100, the bonus following the base level.
--
-- Proved on an isolated server (2026-11-28, see the notes in GROWING-GROUNDS.md):
--  * The server reads the model's IgnitionMinutes when a torch is lit and keeps no
--    other timer: it compares ExtinctionDateTime.Ticks with the game clock.
--  * RequestTriggerIgnition_ToServer fires pre and post hooks, also when called from Lua.
--    A write of model.IgnitionMinutes in the pre-hook is the burn time of that ignition,
--    and the value stays on the model for later ignitions.
--  * Neither survives a save: a lit torch comes back with native IgnitionMinutes and a
--    deadline of load time + native. Once per session a lit torch in a base therefore
--    gets the extra minutes added to its Ticks (600,000,000 ticks per game minute).
-- Native is always read from the torch actor's own TorchParameter component, which
-- this module never writes, so the bonus cannot compound.
return function(E)
    local T={}
    local MODEL='PalMapObjectTorchModel'
    local TICKS_PER_MINUTE=600000000
    local SWITCH_ON=0
    local nativeOf,seen,ignited={}, {}, {}
    local lastKey,warned
    local function positive(n) return type(n)=='number' and n==n and n>0 and n<math.huge end
    local function round(n) return math.floor(n+0.5) end
    local function integer(n) return math.tointeger and math.tointeger(n) or n end
    local function read(fn)
        local ok,value=pcall(fn)
        if ok then return value end
    end
    -- The native burn time of this torch: the actor's component first, the model's own
    -- value only when the component cannot be read and we have not written it yet.
    local function native(model,name)
        if nativeOf[name] then return nativeOf[name] end
        local fromComponent=read(function()
            local actor=model:GetActor()
            if not E.valid(actor) then return end
            local component=actor.TorchParameter
            if E.valid(component) then return component.IgnitionMinutes end
        end)
        local value=positive(fromComponent) and fromComponent or read(function()return model.IgnitionMinutes end)
        if positive(value) then nativeOf[name]=value;return value end
    end
    -- nil: not ours to change (a client); otherwise the percent, 0 outside a valid base.
    local function bonusOf(model)
        local base=model:GetBaseCampModelBelongTo()
        if not (E.valid(base) and base:IsAvailable() and not base.bTemporary) then
            if E.runtime.isAuthority(model) then return 0 end
            return nil
        end
        if not E.runtime.isAuthority(base) then return nil end
        if E.config.resetToVanilla then return 0,base end
        local policy=E.runtime.policy(base)
        local cap=policy.maxTorchBonusPercent
        if not cap or cap<=0 then return 0,base end
        return E.range.torchBonus(base:GetLevel(),cap,E.runtime.levels(),policy.torchStartLevel),base
    end
    -- Write the burn time the next ignition of this torch will use. Returns false for
    -- a torch that is not ours (client), nil while its native time cannot be read.
    local function prepare(model)
        local bonus,base=bonusOf(model)
        if not bonus then return false end
        local name=model:GetFullName()
        local minutes=native(model,name)
        if not minutes then return end
        local target=round(minutes*(100+bonus)/100)
        if read(function()return model.IgnitionMinutes end)~=target then
            model.IgnitionMinutes=target
            assert(model.IgnitionMinutes==target,'Torch burn time write did not stick')
            return target,bonus,base,minutes,name,true
        end
        return target,bonus,base,minutes,name,false
    end
    local function lit(model)
        local ok,state=pcall(function()return model:GetSwitchModule():GetSwitchState()end)
        if not ok or state~=SWITCH_ON then return false end
        local ticks=read(function()return model.ExtinctionDateTime.Ticks end)
        return type(ticks)=='number' and ticks>0 and ticks
    end
    -- A torch that was already burning when the mod first sees it was lit by a save
    -- load, so the game gave it a native deadline. Extend it once, to the bonus time.
    local function carry(model,name,target,minutes,base)
        if seen[name] or not base then return false end
        seen[name]=true
        if ignited[name] or target<=minutes then return false end
        local ticks=lit(model)
        if not ticks then return false end
        model.ExtinctionDateTime.Ticks=integer(ticks+(target-minutes)*TICKS_PER_MINUTE)
        return true
    end
    -- The pre-hook writes the burn time the game is about to use, whatever the sweep
    -- last saw. A torch lit through it never takes the load-time extension.
    local function onIgnition(context)
        E.guard('torch ignition',function()
            local model=context:get()
            if not E.valid(model) then return end
            local target,_,base,_,name=prepare(model)
            if target and base then ignited[name]=true;seen[name]=true end
        end)
    end
    function T.ignition(context) onIgnition(context) end
    -- One sweep per change of the things a burn time depends on, not one per refresh.
    local function key(models)
        local parts={tostring(E.config.resetToVanilla),tostring(#models)}
        for _,base in ipairs(E.objects.all('PalBaseCampModel')) do
            if E.valid(base) then
                local policy=E.runtime.policy(base)
                parts[#parts+1]=base:GetFullName()..':'..tostring(base:GetLevel())..':'..tostring(base:IsAvailable())
                    ..':'..tostring(policy and policy.maxTorchBonusPercent)..':'..tostring(E.runtime.levels())
            end
        end
        return table.concat(parts,'|')
    end
    function T.refresh()
        if not E.valid(E.objects.find('/Script/Pal.'..MODEL)) then
            if not warned then warned=true;E.log('torch burn time: '..MODEL..' not found; torches keep native burn time') end
            return
        end
        local models=E.objects.all(MODEL)
        local now=key(models)
        if now==lastKey then return end
        local written,carried=0,0
        local complete=true
        for _,model in ipairs(models) do
            E.guard('torch burn time',function()
                if not E.valid(model) then return end
                local target,_,base,minutes,name,wrote=prepare(model)
                if target==false then return end
                if not target then complete=false;return end
                if wrote then written=written+1 end
                if carry(model,name,target,minutes,base) then carried=carried+1 end
            end)
        end
        -- A torch not yet resolvable (base or actor still loading) means try again.
        if complete then lastKey=now end
        if written>0 or carried>0 then
            E.log(string.format('torch burn time: %d torch(es) written, %d lit torch(es) extended',written,carried))
        end
    end
    E.guard('torch ignition hooks',function()
        for _,name in ipairs({'RequestTriggerIgnition_ToServer','OnWorkBootUp_ServerInternal'}) do
            RegisterHook('/Script/Pal.'..MODEL..':'..name,onIgnition)
        end
    end)
    return T
end
