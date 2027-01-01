-- Monitoring Stand settings, server side (PK, 2026-12-09). The base Pals' own switches do the work:
--  * Fight filter, every stand (smart defence, PK, 2026-12-13: "lets say there is a higher level then the set level in
--    the monitor stand, the pals dont all jump the small pals, but rather maybe 1 or 2, in the surounding, maximum,
--    help out the concerned pal being attack or in the attack." and "As for the under the minimal level, well nobody
--    helps"; settled the same day: under the level the hit Pal fights back ALONE). The lever is each Pal's own "fight at
--    base" switch (bAllowBaseCampBattle). Once a player has set "Fight wild Pals from level" above 1, every second,
--    while a wild Pal is in reach of the base:
--      - a raid, a human, a boss (RAID_/BOSS_ character) or any character that cannot be read: every Pal has its own
--        value, the whole base may fight, exactly as before;
--      - the concerned Pal is the one the wild Pal targets, failing that the one it hit last;
--      - a wild Pal at or above the level: the concerned Pal keeps its own value, and at most HELPERS = 2 more among the
--        Pals whose own switch is on: those already chosen for this foe (kept while it stays in reach), then those already
--        on it (their combat action targets it, or they hit it last), then the nearest to the concerned Pal (to the foe
--        while none is concerned); every other Pal's switch is off, however many had jumped on it;
--      - a wild Pal under the level (or Lucky while the stand ignores Lucky Pals): nobody helps, only the concerned Pal
--        keeps its value (it fights back alone); a Pal that attacks it unhit is switched off;
--      - several wild Pals: a Pal allowed for any of them keeps its own value.
--    At the default (level 1) nothing is read and nothing changes: a setting is the game's own behaviour until a player sets
--    it. At level 1 with only "ignore Lucky Pals" set, the old base-wide rule stays: ignored Pals alone, all off; any other
--    foe, every Pal's own value. X.allowed is the pure choice; the pass reads the game and logs each change of the set.
--    A Pal whose own value is off is never turned on (X.fight puts its own value back, whatever that is).
--  * Breaks, every stand: during the chosen hours every work type of the base's Pals is switched off
--    (OffWorkSuitabilityList, the game's per-Pal work switches); they idle, eat and rest on their own.
--  * SAN rest, iron stand (tier 2) and up: a Pal under the SAN threshold stops working until it is
--    back to the threshold + 30 (100 at most).
--  * Eat their fill, every stand (PK, 2026-12-15: "its a good feature"; Palished's idea): a hungry Pal that goes to
--    the feed box eats until the chosen share of its stomach, then goes back to work. The game ends a base Pal's meal at
--    80 points and half its stomach, or after 10 items (BaseCampWorkerFinishEatingFullStomach, BaseCampWorkerFinishEatCount
--    and FullStomachPalStartEatFood; a 380 Pal stops at 203), so it comes back soon. Each meal is a
--    PalAIActionBaseCampRecoverHungry whose HungeryParameter copies those values; every second the rule raises the
--    meal of a Pal at a base whose stand has it on: RecoverSatietyTo to the share of its stomach (points, never lower than
--    the game's) and EatMaxNum to 99. Proved in the test copy, 2026-12-15 (Growing Grounds/.local/eat-fill-20261215):
--    raised to 90 %, five Pals stopped at 91..99 %, the others at the game's 88/150; raised mid-meal, it holds; with the box
--    emptied mid-meal the raised Pals left it (none held). A share only raises: at or under the game's own end it changes
--    nothing. Nothing is saved: a meal under way ends at the share it began with, the next one starts from the game's
--    values, so 0, resetToVanilla or removing the mod is the game's rule from the next meal.
--  * Groups, every stand, more with a better one (PK, 2026-12-10: "A B C only on the first one, A B C D on
--    the metal one and the last has them all"): A-C, A-D, A-F. Each group has its own break hours. Players
--    choose a Pal's group in the stand's menu (src/stand_ui.lua); a client asks through the game's
--    RequestRepair_ToServer with a GG-marked id, the server checks the sender's guild owns the base,
--    keeps the group in stand-state.txt and shows it to every client on a hidden component of the Pal.
-- Seen on PK's server, 2026-12-10 (Growing Grounds/.local/stand-probe-20261209/RESULT-ingame-20261210.txt):
-- with the switches off no worker fought hit wild Pals inside the base; switched on, 19 fought within 2 s.
-- The work list written element by element sticks; a whole Lua table does not (RESULT.txt, 2026-12-09).
-- Settings per base (PK, 2026-12-11): the level, Lucky, SAN and break hours above are chosen by the players
--  at each base's stand and kept by the server, a player's value over config.lua's, over the game's own.
--  A client asks with the same RequestRepair_ToServer (ops 0x10..0x14) and sees the answer on four hidden
--  components of the base's Palbox; the pure helpers both sides share are on this module.
-- Each Pal's own values are kept in stand-state.txt before any change and put back from it, after a
-- restart too. resetToVanilla puts every value back and changes nothing more.
return function(E)
    local X = {}
    local FIGHT_PERIOD, WORK_PERIOD = 1, 5      -- seconds between passes
    local WORK_TYPES = 14                       -- EPalWorkSuitability 1..14: every work type
    local REST_MARGIN = 30                      -- a resting Pal works again at threshold + 30
    local EAT_TOP, EAT_ITEMS = 95, 99           -- eat their fill: the highest share; the item limit of a raised meal
    -- The game's own share: a base Pal's meal ends at half its stomach (and at least 80 points), or after 10 items
    -- (PK, 15 Dec 2026: the row starts "at palworld default"). A share of 50 or less is the game's rule, untouched.
    local EAT_GAME = 50
    local GROUPS = {'A', 'B', 'C', 'D', 'E', 'F'}
    local STATE = (E.root or '') .. 'stand-state.txt'

    local util = E.util
    local read, guid, u32, int, signed = util.read, util.guid, util.u32, util.int, util.signed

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
    -- config.lua values, checked; anything unreadable takes the default. Every default is the game's own
    -- value (PK, 2026-12-10): the base fights every wild Pal, Lucky Pals included, and the iron stand and up rest a
    -- Pal under the game's own SAN warning, 30 (BaseCampWorkerSanityWarningThreshold).
    function X.settings(config)
        config = config or {}
        local s = {}
        local level = config.standMinFightLevel
        s.minFightLevel = (type(level) == 'number' and level == level) and math.max(1, math.min(99, math.floor(level))) or 1
        s.ignoreLucky = config.standIgnoreLuckyPals == true or config.standIgnoreLuckyPals == 1
        s.breakHours = hours(config.standBreakHours)
        local san = config.standRestSanity
        s.restSanity = (type(san) == 'number' and san == san) and math.max(0, math.min(95, math.floor(san))) or 30
        local fill = config.standEatFill
        s.eatFill = (type(fill) == 'number' and fill == fill) and math.max(EAT_GAME, math.min(EAT_TOP, math.floor(fill))) or EAT_GAME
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
    -- Smart defence, the pure choice ------------------------------------------------------------------
    -- Who keeps their own fight value this pass. Inputs are plain tables, positions in cm:
    --   workers: {id, own (the Pal's own switch is on), x, y, z, actor (its actor's key), name, target (the actor key its
    --            combat action targets), hitBy (instance key of the last Pal that hit it)};
    --   wilds:   {key (its actor's key), iid (its instance key), name, level, lucky, x, y, z, target (actor key of its
    --            combat target), hitBy (instance key of the last attacker it took), whole (a reason: this is no ordinary
    --            wild Pal: a human, a boss, a character that cannot be read)};
    --   sticky:  one base's table, foe key -> the helpers chosen for it; changed here (a foe gone is forgotten).
    -- Returns allowed (worker id -> true: keeps its own value; every other Pal's switch goes off) and a report for the log.
    local HELPERS = 2
    X.HELPERS = HELPERS
    local function dist2(a, b)
        if not (a.x and a.y and b.x and b.y) then return math.huge end   -- an unread place ranks last
        local dx, dy, dz = a.x - b.x, a.y - b.y, (a.z or 0) - (b.z or 0)
        return dx * dx + dy * dy + dz * dz
    end
    -- The n workers nearest to any of refs among those with their own switch on, outside `taken`; ties by id.
    local function nearest(workers, refs, n, taken)
        local ranked = {}
        for _, w in ipairs(workers) do
            if w.own == true and not taken[w.id] then
                local d = math.huge
                for _, r in ipairs(refs) do d = math.min(d, dist2(w, r)) end
                ranked[#ranked + 1] = {w = w, d = d}
            end
        end
        table.sort(ranked, function(a, b)
            if a.d ~= b.d then return a.d < b.d end
            return tostring(a.w.id) < tostring(b.w.id)
        end)
        local out = {}
        for i = 1, math.min(n, #ranked) do out[i] = ranked[i].w end
        return out
    end
    local function label(x) return x.name or tostring(x.id or x.key) end
    function X.allowed(workers, wilds, s, sticky)
        sticky = sticky or {}
        local present = {}
        for _, f in ipairs(wilds) do if f.key then present[f.key] = true end end
        for key in pairs(sticky) do if not present[key] then sticky[key] = nil end end   -- a foe gone: its helpers are free
        local allowed, byId = {}, {}
        for _, w in ipairs(workers) do byId[w.id] = w end
        local function everyone(reason)
            for id in pairs(byId) do allowed[id] = true end
            return allowed, {whole = reason, foes = {}}
        end
        if #wilds == 0 then return everyone(nil) end
        local whole, fights = nil, false
        for _, f in ipairs(wilds) do
            if f.whole then whole = whole or f.whole
            elseif not f.key then whole = whole or 'a wild Pal that cannot be read'
            elseif type(f.level) ~= 'number' then whole = whole or 'a wild Pal whose level cannot be read'
            elseif not X.ignored(s, f.level, f.lucky == true) then fights = true end
        end
        if whole then return everyone(whole) end
        if s.minFightLevel <= 1 then   -- the old base-wide rule (only "ignore Lucky Pals" is set)
            if fights then return everyone('a wild Pal worth fighting') end
            for _, w in ipairs(workers) do if w.own == false then allowed[w.id] = true end end
            return allowed, {foes = {}, held = #wilds}
        end
        local report = {foes = {}}
        for _, f in ipairs(wilds) do
            local above = not X.ignored(s, f.level, f.lucky == true)
            -- The Pal the foe fights back against: its combat target, else (no target read) the Pal it hit last.
            local concerned = {}
            for _, w in ipairs(workers) do
                if w.actor ~= nil and f.target == w.actor then concerned[#concerned + 1] = w end
            end
            if #concerned == 0 and f.iid ~= nil then
                for _, w in ipairs(workers) do
                    if w.hitBy == f.iid then concerned[#concerned + 1] = w end
                end
            end
            local taken, helpers = {}, {}
            for _, w in ipairs(concerned) do allowed[w.id] = true; taken[w.id] = true end
            if above then   -- at most HELPERS more: those kept for this foe, then those already on it, then the nearest
                local kept = {}
                local function keep(w)
                    if w and w.own == true and not taken[w.id] and #kept < HELPERS then kept[#kept + 1] = w; taken[w.id] = true end
                end
                for _, id in ipairs(sticky[f.key] or {}) do keep(byId[id]) end
                local refs = #concerned > 0 and concerned or {f}   -- nearest to the Pal it fights, else to the foe
                if #kept < HELPERS then
                    local engaged = {}
                    for _, w in ipairs(workers) do
                        if (w.target ~= nil and w.target == f.key) or (f.hitBy ~= nil and f.hitBy == w.id) then engaged[#engaged + 1] = w end
                    end
                    for _, w in ipairs(nearest(engaged, refs, HELPERS - #kept, taken)) do keep(w) end
                end
                if #kept < HELPERS then
                    for _, w in ipairs(nearest(workers, refs, HELPERS - #kept, taken)) do keep(w) end
                end
                local ids = {}
                for i, w in ipairs(kept) do ids[i] = w.id; allowed[w.id] = true; helpers[i] = w end
                sticky[f.key] = ids
            end
            local entry = {foe = label(f), level = f.level, above = above, concerned = {}, helpers = {}}
            for i, w in ipairs(concerned) do entry.concerned[i] = label(w) end
            for i, w in ipairs(helpers) do entry.helpers[i] = label(w) end
            report.foes[#report.foes + 1] = entry
        end
        -- A Pal whose own switch is off has nothing to hold: it keeps it, and nothing of its is written to disk.
        for _, w in ipairs(workers) do if w.own == false then allowed[w.id] = true end end
        return allowed, report
    end
    -- The log text of a report, nil when there is nothing to say (no foe, or the old rule).
    function X.describe(report)
        if report.whole then return 'whole base fights (' .. report.whole .. ')' end
        local parts = {}
        for _, e in ipairs(report.foes) do
            parts[#parts + 1] = string.format('%s lv %s (%s the level): %s fight back, helpers %s', e.foe, tostring(e.level),
                e.above and 'above' or 'under', #e.concerned > 0 and table.concat(e.concerned, ', ') or 'nobody',
                #e.helpers > 0 and table.concat(e.helpers, ', ') or 'none')
        end
        if #parts > 0 then return table.concat(parts, ' | ') end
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

    -- Eat their fill: the points a meal should end at, for a Pal of `max` stomach at a base whose share is `fill`
    -- (percent); nil while the game's own value stands (the rule off, a stomach unread, or `own`, the meal's
    -- RecoverSatietyTo now, already as high).
    function X.eatTarget(fill, max, own)
        fill, max = int(fill), tonumber(max)
        if not fill or fill <= EAT_GAME or not max or max ~= max or max <= 0 then return nil end
        local target = max * math.min(fill, EAT_TOP) / 100
        if type(own) == 'number' and own >= target then return nil end
        return target
    end

    -- Own values, on disk -------------------------------------------------------------------------
    -- fight[id] = the Pal's own bAllowBaseCampBattle; work[id] = its own OffWorkSuitabilityList;
    -- group[id] = its break group, B to F (A, the default, is not written);
    -- base[key] = what players set at that base: minFightLevel, ignoreLucky, restSanity, breakHours (a set,
    -- empty when set empty), groupHours[A..F]; a field never set is nil.
    local own = {fight = {}, work = {}, group = {}, base = {}}
    local dirty = false
    local loadBase, baseLines   -- the per-base lines of the file, below with the base settings
    function X.load()
        local file = util.openState(E.fs, STATE)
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
            elseif kind then
                loadBase(kind, id, value)
            end
        end
        file:close()
    end
    function X.save()
        if not dirty then return true end
        local lines = {'; Growing Grounds: the own switches of base Pals the Monitoring Stand changed, and their break groups, and what players set at each base. Keep while the mod runs.'}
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
        baseLines(lines)
        if not util.writeState(E.fs, STATE, lines) then return false end
        dirty = false
        return true
    end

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
    -- Every character and where it stands, read once: the list and the places are the same for every base of a pass.
    local function characters()
        local out = {}
        for _, ch in ipairs(E.objects.all('PalCharacter')) do
            local at = read(function() return ch:K2_GetActorLocation() end)
            if at then out[#out + 1] = {ch = ch, X = at.X, Y = at.Y, Z = at.Z} end
        end
        return out
    end
    -- The filter at its default (every level 1 and up fights, Lucky Pals too) ignores no Pal: X.ignored is false for
    -- any level from 1, so reach() could only say "no ignored Pal", and the base's Pals keep their own switches.
    local function ignoresNothing(s) return s.minFightLevel <= 1 and not s.ignoreLucky end
    -- Reads below are all under read(): a stale or odd value is nil, never an error, and nil means "unknown" to X.allowed.
    local function validNow(o) return read(function() return E.valid(o) end) == true end
    local function actorKey(actor) return validNow(actor) and read(function() return actor:GetFullName() end) or nil end
    -- A key of an instance id read from the game: a FGuid, or a struct holding one as InstanceId.
    local function instanceKey(id)
        if id == nil then return nil end
        local g = read(function() return id.InstanceId end)
        if g == nil then g = id end
        return read(function() return guid({A = g.A, B = g.B, C = g.C, D = g.D}) end)
    end
    -- The actor the character's current combat action targets (a PalAIActionCombatBase has TargetActor), else nil.
    local function targetOf(actor)
        local action = read(function() return actor:GetController().AIActionComponent:GetCurrentAction_BP() end)
        local target = validNow(action) and read(function() return action.TargetActor end)
        return target and actorKey(target) or nil
    end
    local function lastAttackerOf(actor)
        local comp = read(function() return actor.DamageReactionComponent end)
        return validNow(comp) and instanceKey(read(function() return comp:GetLastAttackerInstanceID() end)) or nil
    end
    -- A readable name for the log: the tail of the actor's full name.
    local function shortName(key) return key and (key:match('([^%.:]+)$') or key) or nil end
    -- A base worker for X.allowed: place, action target, last attacker, and its own switch (the one on disk when we turned it off).
    local function workerView(w)
        local v = {id = w.id}
        local saved = own.fight[w.id]
        if saved ~= nil then v.own = saved else v.own = read(function() return info(w.param).bAllowBaseCampBattle end) == true end
        local actor = read(function() return w.handle:TryGetIndividualActor() end)
        if not validNow(actor) then return v end
        v.actor = actorKey(actor)
        v.name = shortName(v.actor)
        local at = read(function() return actor:K2_GetActorLocation() end)
        if at then v.x, v.y, v.z = at.X, at.Y, at.Z end
        v.target = targetOf(actor)
        v.hitBy = lastAttackerOf(actor)
        return v
    end
    -- Not an ordinary wild Pal: a summoned raid boss or a boss. The character's id starts with RAID_ or BOSS_ (the game's
    -- own row names; not seen in game yet), or its spawn type is RaidBoss or RaidBossServant (EPalSpawnedCharacterType 6, 7).
    -- Neither readable: ordinary (a read that never works must not switch the smart defence off for every foe).
    local function bossOf(ch, param)
        local cid = read(function() return param.SaveParameter.CharacterID:ToString() end)
        if type(cid) == 'string' and (cid:match('^RAID_') or cid:match('^BOSS_')) then return 'boss ' .. cid end
        local kind = read(function() return ch.StaticCharacterParameterComponent.SpawnedCharacterType end)
        if kind == 6 or kind == 7 then return 'raid boss' end
    end
    -- Wild Pals in reach of a base, each for X.allowed. Anything that is not clearly an ordinary wild Pal (a human, a character
    -- that cannot be read, a boss) is a {whole = reason}: the whole base fights it.
    local function reach(base, s, extra, around)
        local centre = base.Transform.Translation
        local r = (read(function() return base.AreaRange end) or 3500) + extra
        -- Read the shape once for this base, outside the character scan. Add
        -- combat reach to its apothem and keep the native vertical limit.
        local footprint = E.shapes and E.shapes.hasCustom() and E.shapes.visible(base)
        local factor = footprint and footprint.scale / (footprint.scale + extra)
        local u = U()
        local out = {}
        for _, at in ipairs(around) do
            local ch = at.ch
            local dx, dy, dz = at.X - centre.X, at.Y - centre.Y, at.Z - centre.Z
            local inside
            if footprint then
                inside = math.abs(dz) <= r and footprint:contains(dx * factor, dy * factor)
            else
                inside = dx * dx + dy * dy + dz * dz <= r * r
            end
            if inside then
                local mine = read(function() return u:IsPlayerOrOtomo(ch) or u:IsBaseCampPal(ch) end)
                local comp = read(function() return ch.CharacterParameterComponent end)
                local dead = comp and read(function() return comp:IsDead() or comp:IsDying() end)
                if mine == false and dead == false then
                    local pal = read(function() return u:IsPalMonster(ch) end)
                    local param = pal and read(function() return comp:GetIndividualParameter() end)
                    local level = param and read(function() return param:GetLevel() end)
                    local lucky = param and read(function() return param:IsRarePal() end)
                    if not pal then
                        out[#out + 1] = {whole = pal == false and 'a human or other non-Pal' or 'a character that cannot be read'}
                    elseif not level then
                        out[#out + 1] = {whole = 'a wild Pal whose level cannot be read'}
                    else
                        local key = actorKey(ch)
                        local f = {key = key, name = shortName(key), level = level, lucky = lucky == true,
                            x = at.X, y = at.Y, z = at.Z, whole = bossOf(ch, param)}
                        if not f.whole and s.minFightLevel > 1 then   -- only the smart rule needs who fights whom
                            f.iid = instanceKey(read(function() return comp.IndividualHandle.ID end)) or instanceKey(read(function() return param:GetIndividualID() end))
                            f.target = targetOf(ch)
                            f.hitBy = lastAttackerOf(ch)
                        end
                        out[#out + 1] = f
                    end
                elseif mine == nil then
                    out[#out + 1] = {whole = 'a character that cannot be read'}
                end
            end
        end
        return out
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
    local WIRE = E.preview.wire   -- every op and record Z of GG, in src/preview.lua
    local MARK, GROUP_MAGIC = WIRE.MARK, WIRE.stand.group
    local COUNTS = {3, 4, 6}   -- groups per stand tier: A-C, A-D, A-F
    local INDEX, COUNTED = {}, {}
    for i, g in ipairs(GROUPS) do INDEX[g] = i end
    for _, n in ipairs(COUNTS) do COUNTED[n] = true end
    X.GROUPS, X.MARK, X.GROUP_MAGIC = GROUPS, MARK, GROUP_MAGIC
    function X.groupCount(tier) return COUNTS[tier] or 0 end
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

    -- Settings per base ---------------------------------------------------------------------------------
    -- What a player sets at a base's stand is kept for that base: a player's value > config.lua's > the game's
    -- own (X.settings). A client asks with the same RequestRepair_ToServer FGuid, one setting's whole value
    -- per message (a repeat or a reordering does no harm):
    --   A = MARK + op   0x10 minFightLevel 1..99, 0x11 ignoreLucky 0/1, 0x12 restSanity 0..95 (stand tier 2
    --                   and up), 0x13 break hours of the base, 0x14 break hours of the group named in D,
    --                   0x15 eatFill 0..95
    --   B = the base's fingerprint, u32(A) ~ u32(B) ~ u32(C) ~ u32(D) of its id
    --   C = the value; hours are a 24-bit mask, bit H-1 for hour H
    --   D = the group index 1..6 for 0x14, else 0
    -- Today's X.decode reads none of these. The server shows the base's values on five hidden components of
    -- its Palbox, one RelativeLocation each (X.records): Z = RECORDS + k*128 + revision (k 0 = head, 1 = groups
    -- A/B, 2 = C/D, 3 = E/F, 4 = meals); X and Y are exact integers below 2^24. The head's X packs the level (7 bits),
    -- Lucky (1), SAN rest (7) and the stand tier (2), its Y is the base break hours; a group record's X and Y
    -- are two groups' hours; the meals record's X is the eat-fill share, its Y 0. The revision is bumped on any
    -- change, and a reader waits until the records agree. The meals record came in 0.2.8: a 0.2.7 reader does not
    -- see it (its range stops at k 3), and a reader treats a server without it as the game's rule (0).
    -- RECORDS is out of every older decoder's range: the preview's Palbox records stop at a Z whose
    -- Palbox cap passes 64 (Z over 9,328,320), and its other records sit at 100000..100127 and 4747001..4747006.
    local OPS = WIRE.stand.ops
    local FIELDS = {}
    for field, op in pairs(OPS) do FIELDS[op] = field end
    local RECORDS, REVISIONS, MASK24, RECORD_COUNT = WIRE.stand.records, 128, 0xFFFFFF, 5
    X.OPS = OPS
    -- The base id (A, B, C, D) as a 32-bit fingerprint; nil if a part is unreadable.
    function X.fingerprint(id)
        local a, b, c, d = u32(id.A), u32(id.B), u32(id.C), u32(id.D)
        if a and b and c and d then return a ~ b ~ c ~ d end
    end
    function X.mask(set)
        local m = 0
        for h = 1, 24 do
            if set and set[h] then m = m | (1 << (h - 1)) end
        end
        return m
    end
    function X.hourSet(mask)
        local set = {}
        mask = int(mask) or 0
        for h = 1, 24 do
            if (mask & (1 << (h - 1))) ~= 0 then set[h] = true end
        end
        return set
    end
    local function inRange(field, value)
        value = int(value)
        if not value then return false end
        if field == 'minFightLevel' then return value >= 1 and value <= 99 end
        if field == 'ignoreLucky' then return value == 0 or value == 1 end
        if field == 'restSanity' then return value >= 0 and value <= 95 end
        if field == 'eatFill' then return value >= 0 and value <= EAT_TOP end
        return value >= 0 and value <= MASK24
    end
    -- The FGuid of one setting. value: a number, or for ignoreLucky a boolean, for the hours a set or a mask;
    -- group (1..6) goes with groupHours only. B is signed, as the game's FGuid parts are.
    function X.encodeSetting(field, fingerprint, value, group)
        local op = assert(OPS[field], 'setting name')
        if type(value) == 'boolean' then value = value and 1 or 0 end
        if type(value) == 'table' then value = X.mask(value) end
        assert(inRange(field, value), 'setting value in range')
        assert((field == 'groupHours') == (group ~= nil) and (group == nil or GROUPS[group]), 'group index 1..6, for the group hours only')
        return {A = MARK + op, B = signed(fingerprint), C = value, D = group or 0}
    end
    -- {field, fingerprint, value, group}; nil for anything that is not a setting, and nil plus the reason for
    -- a setting that is out of range (the op is ours, the rest is not).
    function X.decodeSetting(g)
        local a = u32(read(function() return g.A end))
        if not a or (a & 0xFFFFFF00) ~= MARK then return end
        local field = FIELDS[a & 0xFF]
        if not field then return end
        local b, c, d = u32(read(function() return g.B end)), u32(read(function() return g.C end)), u32(read(function() return g.D end))
        if not (b and c and d) then return nil, 'unreadable' end
        if not inRange(field, c) then return nil, field .. ' out of range' end
        if field == 'groupHours' then
            if not GROUPS[d] then return nil, 'group out of range' end
        elseif d ~= 0 then
            return nil, 'unexpected group'
        end
        return {field = field, fingerprint = b, value = c, group = d ~= 0 and d or nil}
    end
    -- Own values, per base.
    local function equal(a, b)
        if type(a) == 'table' then return type(b) == 'table' and X.mask(a) == X.mask(b) end
        return a == b
    end
    -- Keep one setting of a base: field as in X.settings, value a number, a boolean or a set, letter the
    -- group for groupHours. true, changed; false when it could not be kept (then nothing changed).
    function X.setBase(key, field, value, letter)
        assert(OPS[field], 'setting name')
        local b = own.base[key]
        local prior
        if field == 'groupHours' then
            assert(INDEX[letter], 'group A..F')
            prior = b and b.groupHours[letter]
        else
            prior = b and b[field]
        end
        if prior ~= nil and equal(prior, value) then return true, false end
        local created = b == nil
        b = b or {groupHours = {}}
        own.base[key] = b
        if field == 'groupHours' then b.groupHours[letter] = value else b[field] = value end
        dirty = true
        if X.save() then return true, true end
        if field == 'groupHours' then b.groupHours[letter] = prior else b[field] = prior end
        if created then own.base[key] = nil end
        return false
    end
    -- The settings a base lives by now: config.lua's (or the game's) with the players' values over them,
    -- field by field and group by group. A new table every time.
    function X.current(key)
        local s = X.settings(E.config)
        local b = key and own.base[key]
        if b then
            if b.minFightLevel ~= nil then s.minFightLevel = b.minFightLevel end
            if b.ignoreLucky ~= nil then s.ignoreLucky = b.ignoreLucky end
            if b.restSanity ~= nil then s.restSanity = b.restSanity end
            if b.eatFill ~= nil then s.eatFill = math.max(EAT_GAME, b.eatFill) end
            if b.breakHours ~= nil then s.breakHours = X.hourSet(X.mask(b.breakHours)) end
            for _, g in ipairs(GROUPS) do
                if b.groupHours[g] ~= nil then s.groupHours[g] = X.hourSet(X.mask(b.groupHours[g])) end
            end
        end
        return s
    end
    -- On disk, one line per value after the Pals' lines, as `kind base value`: level, lucky (0/1), rest, eat, hours
    -- and hoursA..hoursF (hour numbers, comma separated; - is a set that is empty on purpose, a line that is
    -- absent is a value never set). An older build skips these lines.
    function loadBase(kind, key, value)
        local group = kind:match('^hours([A-F])$')
        local b = own.base[key]
        local function entry()
            b = b or {groupHours = {}}
            own.base[key] = b
            return b
        end
        if kind == 'level' and value:match('^%d+$') and inRange('minFightLevel', tonumber(value)) then
            entry().minFightLevel = tonumber(value)
        elseif kind == 'lucky' and (value == '0' or value == '1') then
            entry().ignoreLucky = value == '1'
        elseif kind == 'rest' and value:match('^%d+$') and inRange('restSanity', tonumber(value)) then
            entry().restSanity = tonumber(value)
        elseif kind == 'eat' and value:match('^%d+$') and inRange('eatFill', tonumber(value)) then
            entry().eatFill = tonumber(value)
        elseif (kind == 'hours' or group) and (value == '-' or value:match('^[%d,]+$')) then
            local set, any = {}, false
            for text in value:gmatch('%d+') do
                local v = tonumber(text)
                if v >= 1 and v <= 24 then set[v], any = true, true end
            end
            -- '-' is an explicitly empty set; a line with no hour in 1..24 (hand-edited) is skipped, as other bad lines.
            if value == '-' or any then
                if group then entry().groupHours[group] = set else entry().breakHours = set end
            end
        end
    end
    local function hourList(set)
        local list = {}
        for h = 1, 24 do if set[h] then list[#list + 1] = h end end
        return #list > 0 and table.concat(list, ',') or '-'
    end
    function baseLines(lines)
        local keys = {}
        for key in pairs(own.base) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do
            local b = own.base[key]
            if b.minFightLevel ~= nil then lines[#lines + 1] = 'level ' .. key .. ' ' .. b.minFightLevel end
            if b.ignoreLucky ~= nil then lines[#lines + 1] = 'lucky ' .. key .. ' ' .. (b.ignoreLucky and '1' or '0') end
            if b.restSanity ~= nil then lines[#lines + 1] = 'rest ' .. key .. ' ' .. b.restSanity end
            if b.eatFill ~= nil then lines[#lines + 1] = 'eat ' .. key .. ' ' .. b.eatFill end
            if b.breakHours ~= nil then lines[#lines + 1] = 'hours ' .. key .. ' ' .. hourList(b.breakHours) end
            for _, g in ipairs(GROUPS) do
                if b.groupHours[g] ~= nil then lines[#lines + 1] = 'hours' .. g .. ' ' .. key .. ' ' .. hourList(b.groupHours[g]) end
            end
        end
    end
    -- The five records of a base: settings s (X.current), its best stand's tier 1..3 and a revision 0..127.
    -- A list of {X, Y, Z}, the head first.
    function X.records(s, tier, rev)
        rev, tier = int(rev), int(tier)
        assert(rev and rev >= 0 and rev < REVISIONS, 'revision 0..127')
        assert(tier and tier >= 1 and tier <= 3, 'stand tier 1..3')
        local list = {{
            X = s.minFightLevel | ((s.ignoreLucky and 1 or 0) << 7) | (s.restSanity << 8) | (tier << 15),
            Y = X.mask(s.breakHours), Z = RECORDS + rev}}
        for k = 1, 3 do
            list[k + 1] = {X = X.mask(s.groupHours[GROUPS[2 * k - 1]]), Y = X.mask(s.groupHours[GROUPS[2 * k]]),
                Z = RECORDS + k * REVISIONS + rev}
        end
        list[5] = {X = s.eatFill or EAT_GAME, Y = 0, Z = RECORDS + 4 * REVISIONS + rev}
        return list
    end
    -- k (0 head, 1..3 groups, 4 meals) and the revision when a location is one of these records, else nil.
    function X.recordIndex(at)
        -- In game a RelativeLocation is a UE4SS struct (userdata), in the tests a table.
        if type(at) ~= 'table' and type(at) ~= 'userdata' then return end
        local x, y, z = int(read(function() return at.X end)), int(read(function() return at.Y end)), int(read(function() return at.Z end))
        if not (x and y and z) or x < 0 or x > MASK24 or y < 0 or y > MASK24 then return end
        if z < RECORDS or z >= RECORDS + RECORD_COUNT * REVISIONS then return end
        return (z - RECORDS) // REVISIONS, (z - RECORDS) % REVISIONS
    end
    -- The settings a base's locations tell, {minFightLevel, ignoreLucky, restSanity, eatFill, breakHours, groupHours,
    -- tier, revision}; any other location in the list is skipped. nil plus a word while a record is missing
    -- ('head' for the head), the revisions differ ('revisions') or a value cannot be read. The meals record may be
    -- absent (a 0.2.7 server): then eatFill is 50, the game's rule, and meals is false (the panel hides the row).
    function X.readRecords(list)
        local found = {}
        for _, at in ipairs(list or {}) do
            local k, rev = X.recordIndex(at)
            if k then
                local x, y = int(at.X), int(at.Y)
                local prior = found[k]
                if prior and (prior.x ~= x or prior.y ~= y or prior.rev ~= rev) then return nil, 'revisions' end
                found[k] = {x = x, y = y, rev = rev}
            end
        end
        if not found[0] then return nil, 'head' end
        for k = 1, 3 do
            if not found[k] then return nil, 'missing' end
            if found[k].rev ~= found[0].rev then return nil, 'revisions' end
        end
        local x = found[0].x
        local s = {minFightLevel = x & 0x7F, ignoreLucky = ((x >> 7) & 1) == 1, restSanity = (x >> 8) & 0x7F,
            tier = (x >> 15) & 3, breakHours = X.hourSet(found[0].y), groupHours = {}, revision = found[0].rev}
        if x >> 17 ~= 0 or s.minFightLevel < 1 or s.minFightLevel > 99 or s.restSanity > 95 or s.tier < 1 then return nil, 'head' end
        s.eatFill, s.meals = EAT_GAME, found[4] ~= nil
        if found[4] then
            if found[4].rev ~= found[0].rev then return nil, 'revisions' end
            if found[4].x > EAT_TOP or found[4].y ~= 0 then return nil, 'meals' end
            s.eatFill = math.max(EAT_GAME, found[4].x)   -- a server before 50 sent 0 for the game's rule
        end
        for k = 1, 3 do
            s.groupHours[GROUPS[2 * k - 1]] = X.hourSet(found[k].x)
            s.groupHours[GROUPS[2 * k]] = X.hourSet(found[k].y)
        end
        return s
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
    -- A base's settings on its Palbox: five hidden replicated components made with the preview's recipe
    -- (src/preview.lua, shared through E.preview), found again by their Z, so a reload adopts them.
    local boards = {}   -- base key -> {palbox}; the bases whose records this machine keeps
    local swept = false -- records an earlier instance left were looked for (X.workPass)
    X.boards = boards
    local SCENE = 'Class /Script/Engine.SceneComponent'
    local function recordsOn(palbox)
        local parts, extra = {}, {}
        local class = sceneClass()
        if not E.valid(class) then return parts, extra end
        for _, item in ipairs(read(function() return palbox:K2_GetComponentsByClass(class) end) or {}) do
            local c = read(function() return item:get() end)
            if E.valid(c) and read(function() return c:GetClass():GetFullName() end) == SCENE then
                local k = X.recordIndex(read(function() return c.RelativeLocation end))
                if k then
                    if parts[k] then extra[#extra + 1] = c else parts[k] = c end
                end
            end
        end
        return parts, extra
    end
    local function destroy(palbox, component)
        pcall(function()
            palbox:FlushNetDormancy()
            component:K2_DestroyComponent(palbox)
            palbox:ForceNetUpdate()
        end)
    end
    -- Make the five records of one base say what X.current(key) says: created once, then set in place, the
    -- revision bumped when any value changed.
    local function show(key, tier, palboxes)
        local palbox = E.preview and palboxes()[key]
        if not E.valid(palbox) then return end
        boards[key] = {palbox = palbox}
        local parts, extra = recordsOn(palbox)
        for _, c in ipairs(extra) do destroy(palbox, c) end
        local rev, changed = nil, false   -- the head's revision, else any record's
        for k = 0, RECORD_COUNT - 1 do
            local _, r = X.recordIndex(parts[k] and parts[k].RelativeLocation)
            rev = rev or r
        end
        local want = X.records(X.current(key), tier, rev or 0)
        for k = 0, RECORD_COUNT - 1 do
            local at = parts[k] and parts[k].RelativeLocation
            local _, r = X.recordIndex(at)
            if parts[k] and (r ~= rev or at.X ~= want[k + 1].X or at.Y ~= want[k + 1].Y) then changed = true end
        end
        if changed then
            rev = (rev + 1) % REVISIONS
            want = X.records(X.current(key), tier, rev)
        end
        for k = 0, RECORD_COUNT - 1 do
            local location = want[k + 1]
            if not parts[k] then
                local component = E.preview.attach(palbox, location, function(c)
                    local at = c.RelativeLocation
                    return at and at.Z == location.Z and at.X == location.X and at.Y == location.Y
                end)
                parts[k] = component
            else
                local at = parts[k].RelativeLocation
                if at.X ~= location.X or at.Y ~= location.Y or at.Z ~= location.Z then
                    palbox:FlushNetDormancy()
                    parts[k]:K2_SetRelativeLocation(location, false, {}, true)
                    palbox:ForceNetUpdate()
                end
            end
        end
    end
    -- Take a base's records off its Palbox (its stand is gone, the mod is reset, the base is gone).
    local function hide(key, palboxes)
        local board = boards[key]
        boards[key] = nil
        local palbox = board and E.valid(board.palbox) and board.palbox or E.preview and palboxes()[key]
        if not E.valid(palbox) then return end
        local parts, extra = recordsOn(palbox)
        for _, c in pairs(parts) do destroy(palbox, c) end
        for _, c in ipairs(extra) do destroy(palbox, c) end
    end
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
        return read(function() return guid(guild:GetId()) end), guild, controller
    end
    -- The base colours (src/colors.lua) check their requests' guild the same way.
    X.senderGuild = senderGuild

    -- Passes ----------------------------------------------------------------------------------------
    local lastFight, lastWork, lastEat, resting, held = nil, nil, nil, {}, {}
    -- Eat their fill: the Pals of the bases with a share, by the full name of their individual parameter ->
    -- {key, fill, max, name}; made again by every work pass. owners: a meal's full name -> its Pal's parameter name.
    local eaters, owners = {}, {}
    local MEALS = 'PalAIActionBaseCampRecoverHungry'
    -- A base's state goes to the log when it changes, at most once a minute per base and kind.
    local announced, loggedAt = {}, {}
    local function note(kind, base, text, now)
        local key = kind .. ' ' .. base
        if announced[key] == text then return end
        if loggedAt[key] and now >= loggedAt[key] and now - loggedAt[key] < 60 then return end
        announced[key], loggedAt[key] = text, now
        E.log('Monitoring Stand: ' .. ((kind == 'group' or kind == 'set') and 'guild ' or 'base ') .. base .. ': ' .. text)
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
    -- Smart defence, per base: the helpers kept for each foe, and the last allowed set that went to the log.
    local helpersOf, smartSig, smartAt = {}, {}, {}
    local function smartLog(key, report, allowed, now)
        local ids = {}
        for id in pairs(allowed) do ids[#ids + 1] = id end
        table.sort(ids)
        local text = X.describe(report)
        local sig = text and (report.whole and 'whole:' .. report.whole or 'set:' .. table.concat(ids, ',')) or ''
        if (smartSig[key] or '') == sig then return end   -- nothing to say before the first foe
        if smartAt[key] and now >= smartAt[key] and now - smartAt[key] < 3 then return end   -- a flicker: next pass says it
        smartSig[key], smartAt[key] = sig, now
        E.log('Monitoring Stand: smart defence: ' .. (text or 'no foe in reach, every Pal has its own value') .. ' [base ' .. key .. ']')
    end
    function X.fightPass(now)
        now = now or os.time()
        if lastFight and now >= lastFight and now - lastFight < FIGHT_PERIOD then return end
        lastFight = now
        local hit, all = raids()
        local around   -- the characters, read at the first base that needs them
        local live = {}
        for key, entry in pairs(stands(bases())) do
            local base = entry.base
            live[key] = true
            do
                E.guard('Monitoring Stand fight', function()
                    local s = X.current(key)   -- this base's own settings, never another's
                    local list = workers(base)
                    local allowed, report
                    if not E.config.resetToVanilla and not hit[key] and not all and not ignoresNothing(s) then
                        -- The game's own reach of base Pals: the base radius + BaseCampPalCombatRange_AddCampRange (20 m).
                        local extra = read(function() return U():GetGameSetting(base).BaseCampPalCombatRange_AddCampRange end) or 2000
                        around = around or characters()
                        local wilds = reach(base, s, extra, around)
                        local views = {}
                        if #wilds > 0 and s.minFightLevel > 1 then   -- who fights whom is read only while something is in reach
                            for i, w in ipairs(list) do views[i] = workerView(w) end
                        else
                            for i, w in ipairs(list) do views[i] = {id = w.id} end
                        end
                        helpersOf[key] = helpersOf[key] or {}
                        allowed, report = X.allowed(views, wilds, s, helpersOf[key])
                    else
                        helpersOf[key] = nil
                    end
                    for _, w in ipairs(list) do
                        local off = allowed ~= nil and not allowed[w.id]
                        if off then held[w.id] = w.param end
                        X.fight(w.id, w.param, off)
                    end
                    if report and s.minFightLevel > 1 then
                        smartLog(key, report, allowed, now)
                    else
                        smartSig[key] = nil
                        local heldCount = report and report.held
                        note('fight', key, heldCount and string.format('Pals hold their fight (%d ignored wild Pal(s) in reach)', heldCount)
                            or 'Pals fight as they choose', now)
                    end
                end)
            end
        end
        for key in pairs(helpersOf) do if not live[key] then helpersOf[key] = nil end end
        X.save()
    end
    function X.workPass(now)
        now = now or os.time()
        if lastWork and now >= lastWork and now - lastWork < WORK_PERIOD then return end
        lastWork = now
        local tm = E.objects.first('PalTimeManager')
        local hour = E.valid(tm) and read(function() return tm:GetCurrentPalWorldTime_Hour() end)
        local slot = hour and X.slot(hour)
        local live, shown, shownBases, boxes = {}, {}, {}, nil
        local function palboxes()
            boxes = boxes or E.preview.palboxes()
            return boxes
        end
        local owned = bases()
        local standing = stands(owned)
        local eating = {}
        for key, entry in pairs(standing) do
            local base = entry.base
            do
                E.guard('Monitoring Stand work', function()
                    local s = X.current(key)   -- this base's own settings, never another's
                    local offCount, marked = 0, 0
                    local fill = not E.config.resetToVanilla and s.eatFill or 0
                    for _, w in ipairs(workers(base)) do
                        live[w.id] = true
                        if fill > EAT_GAME then
                            local name = read(function() return w.param:GetFullName() end)
                            local max = read(function() return w.param:GetMaxFullStomach() end)
                            if name and max then
                                eating[name] = {key = key, fill = fill, max = max,
                                    name = read(function() return w.param.SaveParameter.CharacterID:ToString() end) or '?'}
                            end
                        end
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
                        note('eat', key, fill > EAT_GAME and string.format('Pals eat until %d%% full', fill) or 'Pals eat as the game does', now)
                    end
                    if not E.config.resetToVanilla then
                        note('groups', key, string.format('stand tier %d, groups A to %s, %d Pal(s) marked',
                            entry.tier, GROUPS[X.groupCount(entry.tier)] or '?', marked), now)
                    end
                end)
                if not E.config.resetToVanilla then
                    E.guard('Monitoring Stand settings display', function() show(key, entry.tier, palboxes) end)
                    if boards[key] then shownBases[key] = true end
                end
            end
        end
        for key in pairs(boards) do
            if not shownBases[key] then E.guard('Monitoring Stand settings display', function() hide(key, palboxes) end) end
        end
        -- Once per instance, the records an earlier one left (a Lua reload) on a base this one does not show:
        -- resetToVanilla set before the reload, or a stand lost meanwhile. Only this server's own bases.
        if not swept and E.preview and next(owned) then
            for key in pairs(owned) do
                if not shownBases[key] and not boards[key] then
                    E.guard('Monitoring Stand settings display', function() hide(key, palboxes) end)
                end
            end
            swept = true
        end
        eaters = eating
        -- Seeds the meals' set (X.eatPass reads it every second); while no base has a share, reading the set (no search
        -- unless seeded) keeps the meals the game makes meanwhile from piling up in its queue.
        if next(eating) then E.objects.all(MEALS) else E.objects.tracked(MEALS) end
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
    -- Eat their fill, every second: each meal under way of a Pal in `eaters` ends at its base's share, not at the
    -- game's 80 points or 10 items. A meal is raised once; the game starts the next one from its own values again.
    function X.eatPass(now)
        now = now or os.time()
        if lastEat and now >= lastEat and now - lastEat < FIGHT_PERIOD then return end
        lastEat = now
        if not next(eaters) then owners = {}; return end
        -- Never a global search here: the work pass seeds the set, construction notifications keep it.
        local meals, names = E.objects.tracked(MEALS)
        if not meals then return end
        local seen = {}
        for i, meal in ipairs(meals) do
            local id = names and names[i] or read(function() return meal:GetFullName() end)
            if id then
                -- ActionsComp < the Pal's AI controller < its pawn's own parameter.
                local owner = owners[id] or read(function()
                    return meal:GetOuter():GetOuter():K2_GetPawn().CharacterParameterComponent:GetIndividualParameter():GetFullName()
                end)
                seen[id] = owner
                local e = owner and eaters[owner]
                if e then
                    local own = read(function() return meal.HungeryParameter.RecoverSatietyTo end)
                    local target = X.eatTarget(e.fill, e.max, own)
                    if target then
                        local ok = pcall(function()
                            meal.HungeryParameter.RecoverSatietyTo = target
                            if meal.HungeryParameter.EatMaxNum < EAT_ITEMS then meal.HungeryParameter.EatMaxNum = EAT_ITEMS end
                        end)
                        note('meal', e.key, ok and string.format('%s eats to %.0f of %.0f (the game: %s)', e.name, target, e.max, tostring(own))
                            or 'a meal could not be raised', now)
                    end
                end
            end
        end
        owners = seen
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
    -- A setting request from a client (see Settings per base). True when a base of the sender's guild, with
    -- a stand, took the value. The fingerprint must name exactly one such base.
    local NAMES = {minFightLevel = 'minimum fight level', ignoreLucky = 'ignore Lucky Pals', restSanity = 'SAN rest',
        eatFill = 'eat until full (%)', breakHours = 'break hours', groupHours = 'break hours of group'}
    function X.settingRequest(component, g, now)
        local d, why = X.decodeSetting(g)
        if not d and not why then return false end
        now = now or os.time()
        local guild = senderGuild(component)
        if not guild then
            note('set', '?', 'a setting request without a readable guild was refused', now)
            return false
        end
        if not d then
            note('set', guild, 'a setting request was refused: ' .. why, now)
            return false
        end
        if E.config.resetToVanilla then
            note('set', guild, 'a setting request was refused: the mod is reset to vanilla', now)
            return false
        end
        local key, entry, matches = nil, nil, 0
        for k, e in pairs(stands(bases())) do
            if e.tier >= 1 and read(function() return guid(e.base:GetGroupIdBelongTo()) end) == guild then
                local fp = read(function() return X.fingerprint(e.base:GetId()) end)
                    or read(function() return X.fingerprint(e.base.ID) end)
                if fp == d.fingerprint then key, entry, matches = k, e, matches + 1 end
            end
        end
        if matches ~= 1 then
            note('set', guild, matches == 0 and 'a setting request for a base outside this guild\'s stand bases was refused'
                or 'a setting request matching several bases of this guild was refused', now)
            return false
        end
        local value, letter = d.value, nil
        if d.field == 'restSanity' and entry.tier < 2 then
            note('set', guild, 'the SAN rest needs the High Quality stand or better; refused', now)
            return false
        elseif d.field == 'groupHours' then
            letter = GROUPS[d.group]
            if d.group > X.groupCount(entry.tier) then
                note('set', guild, string.format('group %s is past the %d groups of this stand; refused', letter, X.groupCount(entry.tier)), now)
                return false
            end
        end
        local text
        if d.field == 'ignoreLucky' then value, text = value == 1, value == 1 and 'on' or 'off'
        elseif d.field == 'breakHours' or d.field == 'groupHours' then
            value = X.hourSet(value)
            local list = {}
            for h = 1, 24 do if value[h] then list[#list + 1] = h end end
            text = #list > 0 and table.concat(list, ',') or 'none'
        else
            text = tostring(value)
        end
        local ok, changed = X.setBase(key, d.field, value, letter)
        if not ok then return false end
        if changed then
            E.guard('Monitoring Stand settings display', function()
                local boxes
                show(key, entry.tier, function() boxes = boxes or E.preview.palboxes(); return boxes end)
            end)
            E.log('Monitoring Stand: base ' .. key .. ': ' .. NAMES[d.field] .. (letter and (' ' .. letter) or '')
                .. ' set to ' .. text .. ' by guild ' .. guild)
        end
        return true
    end
    -- The hook's one entry: a base colour (src/colors.lua, op 0x20), a base glyph (src/glyph.lua, op 0x22 its shape, 0x23 its look), a footprint (0x24), a setting, else a group.
    function X.onRequest(component, g, now)
        if E.colors then
            local taken = E.colors.onRequest(component, g, now)
            if taken ~= nil then return taken end
        end
        if E.glyph then
            local taken = E.glyph.onRequest(component, g, now)
            if taken ~= nil then return taken end
        end
        if E.shapeSync then
            local taken = E.shapeSync.onRequest(component, g)
            if taken ~= nil then return taken end
        end
        local d, why = X.decodeSetting(g)
        if d or why then return X.settingRequest(component, g, now) end
        return X.request(component, g, now)
    end
    local hooked = false
    function X.installHook()
        if hooked then return end
        RegisterHook('/Script/Pal.PalNetworkMapObjectComponent:RequestRepair_ToServer', function(context, g)
            E.guard('Monitoring Stand request', function() X.onRequest(context:get(), g:get()) end)
        end)
        hooked = true
    end
    function X.refresh(now)
        X.fightPass(now)
        X.workPass(now)
        E.guard('Monitoring Stand meals', function() X.eatPass(now) end)
    end
    E.guard('Monitoring Stand state', X.load)
    return X
end
