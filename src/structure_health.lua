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
    local function read(fn)
        local ok, value = pcall(fn)
        if ok then return value end
    end
    local function positive(n) return type(n) == 'number' and n == n and n > 0 and n < 2^31 end
    local function guid(g) return table.concat({g.A, g.B, g.C, g.D}, ':') end
    local function zero(g) return g.A == 0 and g.B == 0 and g.C == 0 and g.D == 0 end
    local function round(n) return math.floor(n + 0.5) end
    function H.changed() dirty = true end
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
        if not any and next(written) == nil then return end
        local key = table.concat(parts, '|')
        local due = not lastFull or now < lastFull or now - lastFull >= SAFETY
        if not dirty and key == lastKey and not due then return end
        dirty = false
        local changed, count = 0, 0
        local models, names = E.objects.all(MODEL)
        for i, model in ipairs(models) do
            local name = names and names[i] or model:GetFullName()
            E.guard('structure health', function()
                local belong = model.BaseCampIdBelongTo
                local bonus = not zero(belong) and bonuses[guid(belong)]
                -- Outside every base of ours: back to native if this module raised it.
                if not bonus and written[name] then bonus = 0 end
                if bonus then
                    count = count + 1
                    if apply(model, name, bonus) then changed = changed + 1 end
                end
            end)
        end
        lastKey, lastFull = key, now
        if changed > 0 then
            E.log(string.format('structure health: %d of %d structure(s) set to their base bonus', changed, count))
        end
    end
    return H
end
