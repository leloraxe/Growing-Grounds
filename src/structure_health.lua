-- Server-owned extra HP of the structures of a base. A structure inside a valid base gets
-- native max HP * (100 + bonus) / 100, the bonus following the base level; its current HP keeps
-- the same share of the max, so a structure at half HP stays at half HP when the bonus changes.
--
-- Proved on an isolated server (2026-12-03, Growing Grounds/.local/structure-hp-20261203/RESULT.txt):
--  * model.Hp = {CurrentValue, MaxValue} (replicated, transient) is written from Lua and read back by GetHP.
--  * A save keeps HP as a share of the max: a raised 3000/11250 fence came back as 667/2500 after a
--    reload. Every load therefore starts from native max HP, and this module raises it again.
--  * The map object master data is NOT the native max: it says 500 for a wooden fence that loads
--    with 2500 in game. Native max HP is therefore read from each structure before this module
--    first writes it: a loaded or newly built structure always starts native.
return function(E)
    local H = {}
    local MODEL = 'PalMapObjectModel'
    local SAFETY = 120 -- seconds between two full passes when nothing announced a change
    local written = {} -- full name -> {native=, target=} for every structure this module changed
    local dirty, lastKey, lastFull = true, nil, nil
    -- New models wait here for the next refresh, so a build costs a few models and not the whole world.
    local queue = {}
    local QUEUE_MAX = 1000 -- a flood (a world loading) is cheaper as one full walk
    local TRIES = 3 -- a new model may not know its base yet: it waits for up to this many refreshes
    -- The full walk goes a slice at a time: one go over 3945 models took 52-63 ms on PK's server (perf lines, 15 Dec 2026),
    -- a stall every two minutes. A slice reads SLICE models (about 3 ms there); the refresh reads the first, and main.lua runs
    -- the rest (H.busy, H.step), a slice every 50 ms, so a walk still ends within about a second.
    local SLICE = 200
    H.SLICE = SLICE
    local walk = nil -- the walk under way: {records=, i=, key=, bonuses=, changed=, count=, slices=}
    local util = E.util
    local read, guid = util.read, util.guid
    local function positive(n) return type(n) == 'number' and n == n and n > 0 and n < 2^31 end
    -- The key of the base a model belongs to; nil for the zero id (no base yet) and for anything that is not a whole id.
    local function baseKey(g)
        if not g then return end
        local a, b, c, d = g.A, g.B, g.C, g.D
        if type(a) ~= 'number' or type(b) ~= 'number' or type(c) ~= 'number' or type(d) ~= 'number' then return end
        if a == 0 and b == 0 and c == 0 and d == 0 then return end
        return guid(g)
    end
    local function round(n) return math.floor(n + 0.5) end
    local function report(tally)
        if tally.changed > 0 then
            E.log(string.format('structure health: %d of %d structure(s) set to their base bonus', tally.changed, tally.count))
        end
    end
    -- A constructed model is only queued: it may still be initializing, so it is read at the next refresh.
    -- Without an object, the next refresh walks every model.
    function H.changed(object)
        if not object or #queue >= QUEUE_MAX then
            queue, dirty = {}, true
            return
        end
        queue[#queue + 1] = {object = object, tries = 0}
    end
    -- Handles of the old world may read valid in the next one: forget them and walk everything once.
    function H.forget() queue = {}; dirty = true; walk = nil end
    -- Other modules that need a look at the map objects (the base glyphs' deeds) ride this module's walks instead of
    -- walking the world again: each is called with every model the full walk or the queued pass visits, bonus or not. A visitor
    -- that returns true could not read a queued model yet: the queued pass looks at it again, like a model with no base.
    local visitors = {}
    local step -- the walk's next slice (defined with the walk, below)
    function H.onModel(fn) visitors[#visitors + 1] = fn end
    local function nativeOf(model, name)
        local record = written[name]
        if record then return record.native end
        -- Not changed by this module yet: a structure loads with its native max.
        local max = read(function() return model.Hp.MaxValue end)
        if positive(max) then return max end
    end
    -- Bring one structure to `bonus` percent. Returns true when its HP was written.
    local function apply(model, name, bonus)
        local native = nativeOf(model, name)
        if not native then return false end
        local target = round(native * (100 + bonus) / 100)
        local max, current = model.Hp.MaxValue, model.Hp.CurrentValue
        if not positive(max) or type(current) ~= 'number' then return false end
        if max ~= target then
            local share = current <= 0 and 0 or math.max(1, math.min(target, round(current * target / max)))
            model.Hp.MaxValue = target
            model.Hp.CurrentValue = share
            assert(model.Hp.MaxValue == target, 'Structure HP write did not stick')
        end
        written[name] = target ~= native and {native=native, target=target} or nil
        return max ~= target
    end
    -- Percent for the structures of this base; nil when the base is not ours to change.
    local function bonusOf(base)
        if not (E.valid(base) and base:IsAvailable() and not base.bTemporary) then return end
        if not E.runtime.isAuthority(base) then return end
        if E.config.resetToVanilla then return 0 end
        local policy = E.runtime.policy(base)
        local cap = policy.maxStructureHealthBonusPercent
        if not cap or cap <= 0 then return 0 end
        return E.range.structureHealthBonus(base:GetLevel(), cap, E.runtime.levels(), policy.structureStartLevel)
    end
    -- One model at `bonuses`; `tally` counts the structures looked at and written. True when a visitor asks for it again.
    local function visit(model, name, bonuses, tally)
        local again = false
        for _, fn in ipairs(visitors) do
            E.guard('structure health visitor', function() if fn(model, name) == true then again = true end end)
        end
        E.guard('structure health', function()
            local key = baseKey(model.BaseCampIdBelongTo)
            local bonus = key and bonuses[key]
            -- Outside every base of ours: back to native if this module raised it.
            if not bonus and written[name] then bonus = 0 end
            if bonus then
                tally.count = tally.count + 1
                if apply(model, name, bonus) then tally.changed = tally.changed + 1 end
            end
        end)
        return again
    end
    -- The walk's next SLICE models. A model gone or reused since the list was taken is skipped (E.objects.keep drops it from
    -- the list it keeps). True while models remain; the last slice writes the walk's line.
    step = function()
        local w = walk
        if not w then return false end
        local mark = E.perf and E.perf.start('structure slice')   -- perf.txt only (src/perf.lua)
        local first, last = w.i, math.min(#w.records, w.i + SLICE - 1)
        for i = first, last do
            local record = w.records[i]
            if read(function() return E.objects.keep(MODEL, record) end) then visit(record.object, record.name, w.bonuses, w) end
        end
        w.i, w.slices = last + 1, w.slices + 1
        if mark then E.perf.done('structure slice', mark, 'models ' .. (last - first + 1)) end
        if w.i <= #w.records then return true end
        walk = nil
        if E.perf and E.perf.line then E.perf.line(string.format('structure walk models %d in %d slice(s)', #w.records, w.slices)) end
        report(w)
        return false
    end
    function H.refresh(now)
        now = now or os.time()
        local bonuses, parts = {}, {tostring(E.config.resetToVanilla), tostring(E.runtime.levels())}
        local any = false
        for _, base in ipairs(E.objects.all('PalBaseCampModel')) do
            local bonus = read(function() return bonusOf(base) end)
            if bonus then
                local id = guid(base:GetId())
                bonuses[id] = bonus
                parts[#parts+1] = id .. '=' .. bonus
                any = true
            end
        end
        -- A client owns no base: it never scans the structures.
        if not any and next(written) == nil then queue, walk = {}, nil; return end
        local key = table.concat(parts, '|')
        -- A walk under way at other bonuses (a level, the cap, a reset) or after a map load starts over at the new ones.
        if walk and (dirty or key ~= walk.key) then walk = nil end
        local due = not lastFull or now < lastFull or now - lastFull >= SAFETY
        local full = not walk and (dirty or key ~= lastKey or due)
        if not full and #queue == 0 then return end
        if full then
            -- Every model will be looked at: whatever waited in the queue is in the walk's list. A model built from now on is
            -- not: it waits in the queue, which the queued pass of the next refreshes reads while the walk goes on.
            dirty, queue = false, {}
            walk = {records = E.objects.records(MODEL), i = 1, key = key, bonuses = bonuses, changed = 0, count = 0, slices = 0}
            lastKey, lastFull = key, now
            step()
        elseif #queue > 0 then
            local tally = {changed = 0, count = 0}
            local waiting = queue
            queue = {}
            for _, entry in ipairs(waiting) do
                local model = entry.object
                -- The game announces class defaults and templates too (a Blueprint class loading in play): like the full
                -- walk (src/objects.lua), only real models are read; a template has no base id (seen in game, 13 Dec).
                if E.valid(model) and not read(function() return model:HasAnyFlags(0x30) end) then
                    -- No base yet, or a visitor could not read it yet: look again at the next refresh, a few times.
                    local unset = not read(function() return baseKey(model.BaseCampIdBelongTo) end)
                    if visit(model, model:GetFullName(), bonuses, tally) then unset = true end
                    entry.tries = entry.tries + 1
                    if unset and entry.tries < TRIES then queue[#queue + 1] = entry end
                end
            end
            report(tally)
        end
    end
    -- True while a full walk has models left; H.step reads its next slice and says whether more remain.
    function H.busy() return walk ~= nil end
    function H.step() return step() end
    return H
end
