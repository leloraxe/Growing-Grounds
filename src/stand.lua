-- Monitoring Stand settings, server side (PK, 2026-12-09). The base Pals' own switches do the work:
--  * Fight filter, every stand: while the only wild Pals in reach of a base are ignored ones (under the
--    minimum level, or Lucky), the base workers' "fight at base" switch (bAllowBaseCampBattle) is off;
--    the moment any other foe is in reach, or a raid targets the base, each Pal's own value is back.
--  * Breaks, every stand: during the chosen hours every work type of the base's Pals is switched off
--    (OffWorkSuitabilityList, the game's per-Pal work switches); they idle, eat and rest on their own.
--  * SAN rest, iron stand (tier 2) and up: a Pal under the SAN threshold stops working until it is
--    back to the threshold + 30 (100 at most).
--  * Groups, every stand, more with a better one (PK, 2026-12-10: "A B C only on the first one, A B C D on
--    the metal one and the last has them all"): A-C, A-D, A-F. Each group has its own break hours. Players
--    choose a Pal's group in the stand's menu (src/stand_ui.lua); a client asks through the game's
--    RequestRepair_ToServer with a GG-marked id, the server checks the sender's guild owns the base,
--    keeps the group in stand-state.txt and shows it to every client on a hidden component of the Pal.
-- Seen on PK's server, 2026-12-10 (Growing Grounds/.local/stand-probe-20261209/RESULT-ingame-20261210.txt):
-- with the switches off no worker fought hit wild Pals inside the base; switched on, 19 fought within 2 s.
-- The work list written element by element sticks; a whole Lua table does not (RESULT.txt, 2026-12-09).
-- Each Pal's own values are kept in stand-state.txt before any change and put back from it, after a
-- restart too. resetToVanilla puts every value back and changes nothing more.
return function(E)
    local X = {}
    local FIGHT_PERIOD, WORK_PERIOD = 1, 5      -- seconds between passes
    local WORK_TYPES = 14                       -- EPalWorkSuitability 1..14: every work type
    local REST_MARGIN = 30                      -- a resting Pal works again at threshold + 30
    local GROUPS = {'A', 'B', 'C', 'D', 'E', 'F'}
    local STATE = (E.root or '') .. 'stand-state.txt'
    local fs = E.fs or {open = io.open, rename = os.rename, remove = os.remove}

    local function read(fn)
        local ok, value = pcall(fn)
        if ok then return value end
    end
    local function guid(g) return table.concat({g.A, g.B, g.C, g.D}, ':') end

    -- Settings ------------------------------------------------------------------------------------
    local function hours(list)
        local set, any = {}, false
        if type(list) == 'table' then
            for _, h in ipairs(list) do
                if type(h) == 'number' and h % 1 == 0 and h >= 1 and h <= 24 then set[h], any = true, true end
            end
        end
        return set, any
    end
    -- config.lua values, checked; anything unreadable takes the default. The three single numbers are
    -- also world settings (Range.settingFields): a world's own values win over config.lua there.
    function X.current()
        local merged = {}
        for k, v in pairs(E.config or {}) do merged[k] = v end
        local world = E.policy and read(E.policy)
        if type(world) == 'table' then
            for _, k in ipairs({'standMinFightLevel', 'standIgnoreLuckyPals', 'standRestSanity'}) do
                if world[k] ~= nil then merged[k] = world[k] end
            end
        end
        return X.settings(merged)
    end
    function X.settings(config)
        config = config or {}
        local s = {}
        local level = config.standMinFightLevel
        s.minFightLevel = (type(level) == 'number' and level == level) and math.max(1, math.min(99, math.floor(level))) or 1
        s.ignoreLucky = config.standIgnoreLuckyPals ~= false and config.standIgnoreLuckyPals ~= 0
        s.breakHours = hours(config.standBreakHours)
        local san = config.standRestSanity
        s.restSanity = (type(san) == 'number' and san == san) and math.max(0, math.min(95, math.floor(san))) or 30
        s.groupHours = {}
        local groups = type(config.standGroupBreakHours) == 'table' and config.standGroupBreakHours or {}
        for _, g in ipairs(GROUPS) do s.groupHours[g] = hours(groups[g]) end
        return s
    end
    -- The stand slot of a game hour: H:00 covers H:00 to H+1:00, and midnight is 24:00.
    function X.slot(hour)
        hour = math.floor(hour or 0) % 24
        return hour == 0 and 24 or hour
    end
    -- The tier of a stand from its map object id. The game names them BaseCampWorkHard, BaseCampWorkHard02 and
    -- BaseCampWorkHard03 (DT_MapObjectMasterDataTable; the blueprints are _02 and _03): 1, 2, 3; 0 for anything
    -- else, an enemy camp's stand included. Read with an underscore, the iron and ancient stands counted as
    -- wooden ones until 2026-12-10 (PK saw no group column at his ancient stand).
    function X.tierOf(id)
        if type(id) ~= 'string' or not id:match('^BaseCampWorkHard') then return 0 end
        if id == 'BaseCampWorkHard' then return 1 end
        local n = tonumber(id:match('^BaseCampWorkHard_?0*(%d+)$'))
        if n and n >= 1 and n <= 3 then return n end
        return 1
    end
    function X.ignored(s, level, lucky)
        if lucky and s.ignoreLucky then return true end
        return type(level) == 'number' and level < s.minFightLevel
    end
    -- One Pal's work this pass: off during a base break, its group's break or a SAN rest (tier 2+).
    -- Returns off, resting (the new rest state).
    function X.workOff(s, tier, slot, group, sanity, resting)
        if tier < 1 then return false, nil end
        local rest = nil
        if tier >= 2 and s.restSanity > 0 and type(sanity) == 'number' then
            if resting then
                rest = sanity < math.min(100, s.restSanity + REST_MARGIN) or nil
            else
                rest = sanity < s.restSanity or nil
            end
        end
        local brk = s.breakHours[slot] or (s.groupHours[group or 'A'] or {})[slot] or false
        return (brk or rest) and true or false, rest
    end

    -- Own values, on disk -------------------------------------------------------------------------
    -- fight[id] = the Pal's own bAllowBaseCampBattle; work[id] = its own OffWorkSuitabilityList;
    -- group[id] = its break group, B to F (A, the default, is not written).
    local own = {fight = {}, work = {}, group = {}}
    local dirty = false
    function X.load()
        local file = fs.open(STATE, 'r')
        if not file then file = fs.open(STATE .. '.bak', 'r') end
        if not file then return end
        for line in file:lines() do
            local kind, id, value = line:match('^(%a+) ([%-%d:]+) (%S+)$')   -- id parts are signed
            if kind == 'fight' and (value == '0' or value == '1') then
                own.fight[id] = value == '1'
            elseif kind == 'group' and value:match('^[B-F]$') then
                own.group[id] = value
            elseif kind == 'work' then
                local list = {}
                if value ~= '-' then
                    for v in value:gmatch('%d+') do list[#list + 1] = tonumber(v) end
                end
                own.work[id] = list
            end
        end
        file:close()
    end
    function X.save()
        if not dirty then return true end
        local lines = {'; Growing Grounds: the own switches of base Pals the Monitoring Stand changed, and their break groups. Keep while the mod runs.'}
        local ids = {}
        for id in pairs(own.fight) do ids[#ids + 1] = 'fight ' .. id end
        for id in pairs(own.work) do ids[#ids + 1] = 'work ' .. id end
        for id in pairs(own.group) do ids[#ids + 1] = 'group ' .. id end
        table.sort(ids)
        for _, key in ipairs(ids) do
            local kind, id = key:match('^(%a+) (.+)$')
            if kind == 'fight' then
                lines[#lines + 1] = key .. ' ' .. (own.fight[id] and '1' or '0')
            elseif kind == 'group' then
                lines[#lines + 1] = key .. ' ' .. own.group[id]
            else
                local list = own.work[id]
                lines[#lines + 1] = key .. ' ' .. (#list > 0 and table.concat(list, ',') or '-')
            end
        end
        local temp, backup = STATE .. '.tmp', STATE .. '.bak'
        local file = fs.open(temp, 'w')
        if not file then return false end
        local ok = file:write(table.concat(lines, '\n') .. '\n')
        local closed = file:close()
        if not (ok and closed) then return false end
        local old = fs.open(STATE, 'r')
        if old then old:close(); fs.remove(backup); if not fs.rename(STATE, backup) then return false end end
        if not fs.rename(temp, STATE) then
            if old then fs.rename(backup, STATE) end
            return false
        end
        fs.remove(backup)
        dirty = false
        return true
    end
    X.own = own

    -- A Pal's switches ----------------------------------------------------------------------------
    local function info(param) return param.SaveParameter.WorkSuitabilityOptionInfo end
    local function workList(param)
        local l = info(param).OffWorkSuitabilityList
        local out = {}
        for i = 1, #l do out[i] = tonumber(read(function() return l[i] end)) or 0 end
        return out
    end
    local function setWork(param, list)
        local l = info(param).OffWorkSuitabilityList
        l:Empty()
        for i, v in ipairs(list) do l[i] = v end
    end
    local function allOff(list)
        if #list < WORK_TYPES then return false end
        local has = {}
        for _, v in ipairs(list) do has[v] = true end
        for v = 1, WORK_TYPES do if not has[v] then return false end end
        return true
    end
    local ALL = {}
    for v = 1, WORK_TYPES do ALL[v] = v end
    -- Fight switch: off keeps the Pal's own value first; on puts it back.
    function X.fight(id, param, off)
        local o = info(param)
        if off then
            if own.fight[id] == nil then
                own.fight[id] = o.bAllowBaseCampBattle == true
                dirty = true
                if not X.save() then return false end   -- never change what could not be kept
            end
            if o.bAllowBaseCampBattle ~= false then o.bAllowBaseCampBattle = false end
        elseif own.fight[id] ~= nil then
            o.bAllowBaseCampBattle = own.fight[id]
            if o.bAllowBaseCampBattle == own.fight[id] then own.fight[id] = nil; dirty = true end
        end
        return true
    end
    function X.work(id, param, off)
        if off then
            if own.work[id] == nil then
                own.work[id] = workList(param)
                dirty = true
                if not X.save() then return false end
            end
            if not allOff(workList(param)) then setWork(param, ALL) end
        elseif own.work[id] ~= nil then
            setWork(param, own.work[id])
            own.work[id] = nil
            dirty = true
        end
        return true
    end

    -- The game --------------------------------------------------------------------------------------
    local utility
    local function U()
        if not E.valid(utility) then utility = E.objects.find('/Script/Pal.Default__PalUtility') end
        return utility
    end
    local function ours(base)
        return E.valid(base) and base:IsAvailable() and not base.bTemporary and E.runtime.isAuthority(base)
    end
    local function baseKey(base)
        return read(function() return guid(base:GetId()) end) or read(function() return guid(base.ID) end)
    end
    -- The bases this machine owns: id -> base.
    local function bases()
        local out = {}
        for _, base in ipairs(E.objects.all('PalBaseCampModel')) do
            if ours(base) then
                local key = baseKey(base)
                if key then out[key] = base end
            end
        end
        return out
    end
    -- The best stand of each of those bases: id -> {base, tier}. A base without a stand is left out.
    local function stands(owned)
        local tiers = {}
        for _, model in ipairs(E.objects.all('PalMapObjectBaseCampPassiveWorkHardModel')) do
            local key = read(function() return guid(model:GetBaseCampIdBelongTo()) end)
            local base = key and owned[key]
            if base then
                local tier = X.tierOf(read(function() return model:TryGetMapObjectId():ToString() end))
                if tier > (tiers[key] and tiers[key].tier or 0) then tiers[key] = {base = base, tier = tier} end
            end
        end
        return tiers
    end
    -- Bases a raid targets; `all` when a raid's target cannot be read (then no base filters).
    local function raids()
        local hit, all = {}, false
        for _, inc in ipairs(E.objects.all('PalInvaderIncidentBase')) do
            if read(function() return inc.InvaderType end) == 1 then
                local key = read(function() return guid(inc:GetTargetCampModel():GetId()) end)
                if key then hit[key] = true else all = true end
            end
        end
        return hit, all
    end
    local function workers(base)
        local out = {}
        local slots = read(function() return base.WorkerDirector.CharacterContainer.SlotArray end)
        if not slots then return out end
        for i = 1, #slots do
            local handle = read(function() return slots[i].Handle end)
            if E.valid(handle) then
                local param = read(function() return handle:TryGetIndividualParameter() end)
                local instance = read(function()
                    local g = handle.ID.InstanceId
                    return {A = g.A, B = g.B, C = g.C, D = g.D}
                end)
                local id = instance and guid(instance)
                if id and E.valid(param) then out[#out + 1] = {id = id, param = param, handle = handle, instance = instance} end
            end
        end
        return out
    end
    -- Wild Pals in reach of a base: how many the filter ignores, and whether any other foe is there.
    local function reach(base, s, extra)
        local centre = base.Transform.Translation
        local r = (read(function() return base.AreaRange end) or 3500) + extra
        local u = U()
        local ignoredCount, foe = 0, false
        for _, ch in ipairs(E.objects.all('PalCharacter')) do
            local at = read(function() return ch:K2_GetActorLocation() end)
            if at then
                local dx, dy, dz = at.X - centre.X, at.Y - centre.Y, at.Z - centre.Z
                if dx * dx + dy * dy + dz * dz <= r * r then
                    local mine = read(function() return u:IsPlayerOrOtomo(ch) or u:IsBaseCampPal(ch) end)
                    local comp = read(function() return ch.CharacterParameterComponent end)
                    local dead = comp and read(function() return comp:IsDead() or comp:IsDying() end)
                    if mine == false and dead == false then
                        local pal = read(function() return u:IsPalMonster(ch) end)
                        local param = pal and read(function() return comp:GetIndividualParameter() end)
                        local level = param and read(function() return param:GetLevel() end)
                        local lucky = param and read(function() return param:IsRarePal() end)
                        if pal and level and X.ignored(s, level, lucky == true) then
                            ignoredCount = ignoredCount + 1
                        else
                            foe = true   -- a Pal worth fighting, a human, or anything unreadable
                        end
                    elseif mine == nil then
                        foe = true
                    end
                end
            end
        end
        return ignoredCount, foe
    end

    -- Groups ----------------------------------------------------------------------------------------
    -- A player picks a Pal's group in the stand's work menu (src/stand_ui.lua). The client asks with the
    -- game's RequestRepair_ToServer(FGuid), seen to reach the server intact on PK's server (2026-12-10):
    -- A = MARK + group index (1..6), B..D = the Pal's InstanceId A..C. 96 bits of a random id name one Pal;
    -- the server looks for it only among the workers of the sender's guild's bases with a stand, and takes
    -- it only within that stand's groups. The game's own repair handler still runs and finds no map object
    -- with that id. Every client sees the group on a hidden replicated component of the Pal's actor, as the
    -- upgrade preview does on the Palbox: X = 0, Y = the stand's group count (3, 4 or 6, so a client cycles
    -- within it), Z = GROUP_MAGIC + index (exact in a float).
    local MARK, GROUP_MAGIC = 0x47475300, 4747000
    local COUNTS = {3, 4, 6}   -- groups per stand tier: A-C, A-D, A-F
    local INDEX, COUNTED = {}, {}
    for i, g in ipairs(GROUPS) do INDEX[g] = i end
    for _, n in ipairs(COUNTS) do COUNTED[n] = true end
    X.GROUPS, X.MARK, X.GROUP_MAGIC = GROUPS, MARK, GROUP_MAGIC
    function X.groupCount(tier) return COUNTS[tier] or 0 end
    local function u32(v)
        v = math.tointeger(v)
        return v and (v & 0xFFFFFFFF)
    end
    function X.key(instance) return guid(instance) end
    function X.encode(instance, index)
        assert(GROUPS[index], 'group index 1..6')
        return {A = MARK + index, B = instance.A, C = instance.B, D = instance.C}
    end
    -- index, {B, C, D} unsigned; nil for anything not ours.
    function X.decode(g)
        local a = u32(read(function() return g.A end))
        if not a or (a & 0xFFFFFF00) ~= MARK then return end
        local index = a & 0xFF
        if not GROUPS[index] then return end
        local b, c, d = u32(read(function() return g.B end)), u32(read(function() return g.C end)), u32(read(function() return g.D end))
        if not (b and c and d) then return end
        return index, {b, c, d}
    end
    -- The group index a scene component carries and its stand's group count, or nil.
    function X.componentGroup(component)
        local at = read(function() return component.RelativeLocation end)
        if not at or at.X ~= 0 or type(at.Y) ~= 'number' or type(at.Z) ~= 'number' then return end
        local count, index = math.tointeger(at.Y), math.tointeger(at.Z - GROUP_MAGIC)
        if count and COUNTED[count] and index and index >= 1 and index <= count then return index, count end
    end
    function X.setGroup(id, letter)
        assert(INDEX[letter], 'group A..F')
        local value = letter ~= 'A' and letter or nil
        if own.group[id] == value then return true end
        own.group[id] = value
        dirty = true
        return X.save()
    end
    local published = {}   -- Pal id -> {component, path, actor}
    local function sceneClass() return E.objects.find('/Script/Engine.SceneComponent') end
    local function publish(w, letter, count)
        local index = INDEX[letter]
        local actor = read(function() return w.handle:TryGetIndividualActor() end)
        local class = sceneClass()
        if not E.valid(actor) or not E.valid(class) then return end
        local actorName = actor:GetFullName()
        local record = published[w.id]
        local component = record and record.actor == actorName and E.valid(record.component)
            and record.component:GetFullName() == record.path and record.component or nil
        if not component then
            for _, item in ipairs(read(function() return actor:K2_GetComponentsByClass(class) end) or {}) do
                local c = read(function() return item:get() end)
                if E.valid(c) and X.componentGroup(c) then component = c; break end
            end
        end
        local location = {X = 0, Y = count, Z = GROUP_MAGIC + index}
        if not component then
            if not actor.bReplicates then return end
            actor:FlushNetDormancy()
            component = actor:AddComponentByClass(class, true, {
                Rotation = {X = 0, Y = 0, Z = 0, W = 1}, Translation = {X = 0, Y = 0, Z = 0}, Scale3D = {X = 1, Y = 1, Z = 1},
            }, false)
            if not E.valid(component) then return end
            component:SetMobility(2)
            component:SetComponentTickEnabled(false)
            component:SetVisibility(false, false)
            component:SetHiddenInGame(true, false)
            component:K2_SetRelativeLocation(location, false, {}, true)
            component:SetIsReplicated(true)
            actor:ForceNetUpdate()
        else
            local was, wasCount = X.componentGroup(component)
            if was == index and wasCount == count then
                published[w.id] = {component = component, path = component:GetFullName(), actor = actorName}
                return
            end
            actor:FlushNetDormancy()
            component:K2_SetRelativeLocation(location, false, {}, true)
            actor:ForceNetUpdate()
        end
        published[w.id] = {component = component, path = component:GetFullName(), actor = actorName}
    end
    local function unpublish(id)
        local record = published[id]
        published[id] = nil
        if record and E.valid(record.component) and record.component:GetFullName() == record.path then
            local owner = read(function() return record.component:GetOwner() end)
            pcall(function() record.component:K2_DestroyComponent(owner) end)
        end
    end
    X.published = published
    -- The guild of the player whose PalNetworkTransmitter sent the request.
    local function senderGuild(component)
        local transmitter = read(function() return component:GetOwner() end)
        if not E.valid(transmitter) then return end
        local controller = read(function() return transmitter:GetOwner() end)
        if not E.valid(controller) then
            -- Not seen in game: should the transmitter have no owner, the controller that holds it.
            local name = transmitter:GetFullName()
            for _, pc in ipairs(E.objects.all('PalPlayerController')) do
                local own = read(function() return pc.Transmitter end)
                if E.valid(own) and own:GetFullName() == name then controller = pc; break end
            end
        end
        if not E.valid(controller) then return end
        local state = read(function() return controller.PlayerState end)
        if not E.valid(state) then return end
        local guild = read(function() return state.GuildBelongTo end)
        if not E.valid(guild) then return end
        return read(function() return guid(guild:GetId()) end)
    end

    -- Passes ----------------------------------------------------------------------------------------
    local lastFight, lastWork, resting, held = nil, nil, {}, {}
    -- A base's state goes to the log when it changes, at most once a minute per base and kind.
    local announced, loggedAt = {}, {}
    local function note(kind, base, text, now)
        local key = kind .. ' ' .. base
        if announced[key] == text then return end
        if loggedAt[key] and now >= loggedAt[key] and now - loggedAt[key] < 60 then return end
        announced[key], loggedAt[key] = text, now
        E.log('Monitoring Stand: ' .. (kind == 'group' and 'guild ' or 'base ') .. base .. ': ' .. text)
    end
    -- Put back every Pal the mod changed that is still at hand (resetToVanilla, or a Pal gone from its base).
    local function restoreHeld(keep)
        for id, param in pairs(held) do
            if not keep[id] then
                if E.valid(param) then
                    E.guard('Monitoring Stand restore', function() X.fight(id, param, false); X.work(id, param, false) end)
                end
                if own.fight[id] == nil and own.work[id] == nil then held[id] = nil end
                if not E.valid(param) then held[id] = nil end
            end
        end
    end
    function X.fightPass(now)
        now = now or os.time()
        if lastFight and now >= lastFight and now - lastFight < FIGHT_PERIOD then return end
        lastFight = now
        local s = X.current()
        local hit, all = raids()
        for key, entry in pairs(stands(bases())) do
            local base = entry.base
            do
                E.guard('Monitoring Stand fight', function()
                    local off, ignoredCount = false, 0
                    if not E.config.resetToVanilla and not hit[key] and not all then
                        local foe
                        -- The game's own reach of base Pals: the base radius + BaseCampPalCombatRange_AddCampRange (20 m).
                        local extra = read(function() return U():GetGameSetting(base).BaseCampPalCombatRange_AddCampRange end) or 2000
                        ignoredCount, foe = reach(base, s, extra)
                        off = ignoredCount > 0 and not foe
                    end
                    for _, w in ipairs(workers(base)) do
                        if off then held[w.id] = w.param end
                        X.fight(w.id, w.param, off)
                    end
                    note('fight', key, off and string.format('Pals hold their fight (%d ignored wild Pal(s) in reach)', ignoredCount)
                        or 'Pals fight as they choose', now)
                end)
            end
        end
        X.save()
    end
    function X.workPass(now)
        now = now or os.time()
        if lastWork and now >= lastWork and now - lastWork < WORK_PERIOD then return end
        lastWork = now
        local s = X.current()
        local tm = E.objects.first('PalTimeManager')
        local hour = E.valid(tm) and read(function() return tm:GetCurrentPalWorldTime_Hour() end)
        local slot = hour and X.slot(hour)
        local live, shown = {}, {}
        local owned = bases()
        local standing = stands(owned)
        for key, entry in pairs(standing) do
            local base = entry.base
            do
                E.guard('Monitoring Stand work', function()
                    local offCount, marked = 0, 0
                    for _, w in ipairs(workers(base)) do
                        live[w.id] = true
                        local off, rest = false, nil
                        if not E.config.resetToVanilla and slot then
                            local sanity = read(function() return w.param:GetSanityValue() end)
                            off, rest = X.workOff(s, entry.tier, slot, X.groupOf(key, w.id, entry.tier), sanity, resting[w.id])
                        end
                        resting[w.id] = rest
                        if off then held[w.id] = w.param; offCount = offCount + 1 end
                        X.work(w.id, w.param, off)
                        if not E.config.resetToVanilla then
                            shown[w.id] = true
                            E.guard('Monitoring Stand group display', function()
                                publish(w, X.groupOf(key, w.id, entry.tier), X.groupCount(entry.tier))
                            end)
                            if published[w.id] then marked = marked + 1 end
                        end
                    end
                    note('work', key, offCount > 0 and string.format('%d Pal(s) on a break or resting', offCount) or 'Pals at work', now)
                    if not E.config.resetToVanilla then
                        note('groups', key, string.format('stand tier %d, groups A to %s, %d Pal(s) marked',
                            entry.tier, GROUPS[X.groupCount(entry.tier)] or '?', marked), now)
                    end
                end)
            end
        end
        for id in pairs(resting) do if not live[id] then resting[id] = nil end end
        for id in pairs(published) do if not shown[id] then unpublish(id) end end
        -- A base that lost its stand (or a restart since): its Pals with kept values get them back.
        if next(own.fight) or next(own.work) then
            for key, base in pairs(owned) do
                if not standing[key] then
                    for _, w in ipairs(workers(base)) do
                        if own.fight[w.id] ~= nil or own.work[w.id] ~= nil then
                            E.guard('Monitoring Stand restore', function() X.fight(w.id, w.param, false); X.work(w.id, w.param, false) end)
                        end
                    end
                end
            end
        end
        -- A Pal the mod changed that is no longer at any stand's base gets its own switches back now.
        restoreHeld(live)
        X.save()
    end
    -- The group of a Pal: chosen in the stand's menu, A until then. With a tier, a group past that stand's
    -- count counts as A (a base whose better stand is gone); the choice stays on disk for its return.
    function X.groupOf(baseKey, palId, tier)
        local letter = own.group[palId] or 'A'
        if tier and INDEX[letter] > X.groupCount(tier) then return 'A' end
        return letter
    end
    -- A group request from a client. True when a Pal of the sender's guild at a stand's base changed.
    function X.request(component, g, now)
        local index, inst = X.decode(g)
        if not index then return false end
        now = now or os.time()
        local guild = senderGuild(component)
        if not guild then
            note('group', '?', 'a group request without a readable guild was refused', now)
            return false
        end
        for key, entry in pairs(stands(bases())) do
            if entry.tier >= 1 and read(function() return guid(entry.base:GetGroupIdBelongTo()) end) == guild then
                for _, w in ipairs(workers(entry.base)) do
                    local id = w.instance
                    if u32(id.A) == inst[1] and u32(id.B) == inst[2] and u32(id.C) == inst[3] then
                        local letter, count = GROUPS[index], X.groupCount(entry.tier)
                        if index > count then
                            note('group', guild, string.format('group %s is past the %d groups of this stand; refused', letter, count), now)
                            return false
                        end
                        if E.config.resetToVanilla or not X.setGroup(w.id, letter) then return false end
                        E.guard('Monitoring Stand group display', function() publish(w, letter, count) end)
                        E.log('Monitoring Stand: base ' .. key .. ': Pal ' .. w.id .. ' is now in group ' .. letter)
                        return true
                    end
                end
            end
        end
        note('group', guild, 'a group request for a Pal outside a stand base of this guild was refused', now)
        return false
    end
    local hooked = false
    function X.installHook()
        if hooked then return end
        RegisterHook('/Script/Pal.PalNetworkMapObjectComponent:RequestRepair_ToServer', function(context, g)
            E.guard('Monitoring Stand group request', function() X.request(context:get(), g:get()) end)
        end)
        hooked = true
    end
    function X.refresh(now)
        X.fightPass(now)
        X.workPass(now)
    end
    E.guard('Monitoring Stand state', X.load)
    return X
end
