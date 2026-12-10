-- Server-owned EXP bonus of the Pals working at a base. Each pass reads the EXP of every
-- worker of every base this machine owns; what a Pal gained since the previous pass earns
-- bonus% more, written into its own saved EXP. The player and party Pals are never touched.
--
-- Proved on an isolated server (2026-12-02, Growing Grounds/.local/pal-exp-20261202/RESULT.txt):
--  * Base workers gain EXP on their own (+1 a minute each, no player near), through no
--    hookable UFunction: only polling sees it.
--  * param.SaveParameter.Exp written from Lua sticks, and the Pal's next natural gain
--    applies the level-up natively, several levels at once if due (Bastet 16 -> 18).
--  * PalUtility:GiveExpToAroundCharacter does not target one Pal reliably (its distance is
--    not the actor's location) and is not used.
--  * Reading the world settings struct (ExpRate) from Lua ended the server: not done here.
--    The bonus follows what the Pal actually gained, so the world's EXP rate is already in it.
-- A Pal is first seen without a bonus (its baseline); one that leaves every base is forgotten,
-- so it starts again from a new baseline when it comes back.
-- An item used on a Pal is not base work: PalItemUseProcessor:UseItemToCharacter_ServerInternal
-- (seen on the server for every item a player uses on a Pal, Veteran Pals 2026-12-03) holds that
-- Pal for a few seconds, and every pass in that time takes its EXP as the new baseline. An EXP
-- item thus gives what the game gives, no more; the Pal's own +1 a minute loses its bonus for
-- those seconds only.
return function(E)
    local X = {}
    local PERIOD = 4 -- seconds between passes; the slow refresh comes every 5
    local REPORT = 300 -- seconds between two log lines about granted EXP
    local HOLD = 10 -- seconds a Pal's gains stay out of the bonus after an item is used on it
    local seen, carry, held = {}, {}, {}
    local last, reportedAt, grantedExp, grantedPals, failed
    local function read(fn)
        local ok, value = pcall(fn)
        if ok then return value end
    end
    local function guid(g) return table.concat({g.A, g.B, g.C, g.D}, ':') end
    local function count(value) return type(value) == 'number' and value == value and value >= 0 and value < 2^62 end
    -- Percent for this base's workers; nil when the base is not ours to change.
    local function bonusOf(base)
        if not (E.valid(base) and base:IsAvailable() and not base.bTemporary) then return end
        if not E.runtime.isAuthority(base) then return end
        if E.config.resetToVanilla then return 0 end
        local policy = E.runtime.policy(base)
        local cap = policy.maxPalExpBonusPercent
        if not cap or cap <= 0 then return 0 end
        return E.range.palExpBonus(base:GetLevel(), cap, E.runtime.levels(), policy.palExpStartLevel or 1)
    end
    -- One worker: its id, parameter and current EXP, or nil while it cannot be read.
    local function worker(slot)
        local handle = slot.Handle
        if not E.valid(handle) then return end
        local param = handle:TryGetIndividualParameter()
        if not E.valid(param) then return end
        local id = read(function() return guid(handle.ID.InstanceId) end)
        local exp = read(function() return param:GetExp() end)
        if not id or not count(exp) then return end
        return id, param, exp
    end
    local function grant(param, exp, extra)
        param.SaveParameter.Exp = exp + extra
        local now = param:GetExp()
        if now ~= exp + extra then
            if not failed then failed = true;E.log('Pal EXP bonus: the EXP write did not stick; no bonus is granted') end
            return exp
        end
        return now
    end
    -- One Pal's pass: the EXP it gained since the previous pass earns `bonus` percent more.
    -- Fractions carry over in whole hundredths of EXP, so +1 at a time adds up exactly.
    local function visit(id, param, exp, bonus, now)
        local before = seen[id]
        local hold = held[id]
        if hold then
            -- Re-baseline on every pass while held, at least once after the use.
            if not now or now > hold or now < hold - HOLD then held[id] = nil end
            if before and exp > before then
                E.log(string.format('Pal EXP bonus: +%d EXP after an item use, left without bonus', exp - before))
            end
            seen[id] = exp
            return 0
        end
        if before == nil or exp < before then
            seen[id], carry[id] = exp, 0
            return 0
        end
        local gained = exp - before
        if gained > 0 and bonus > 0 and not failed and not read(function() return param:IsLevelMax() end) then
            local share = (carry[id] or 0) + gained * bonus
            local extra = math.floor(share / 100)
            carry[id] = share - extra * 100
            if extra >= 1 then
                local now = grant(param, exp, extra)
                seen[id] = now
                return now - exp
            end
        end
        seen[id] = exp
        return 0
    end
    X.visit = visit
    -- Pre-hook of the item use: `target` is the Pal's FPalInstanceID.
    function X.onItemUse(target, now)
        local id = read(function() return guid(target:get().InstanceId) end)
        if id then held[id] = (now or os.time()) + HOLD end
    end
    function X.refresh(now)
        now = now or os.time()
        if last and now >= last and now - last < PERIOD then return end
        last = now
        local live = {}
        for _, base in ipairs(E.objects.all('PalBaseCampModel')) do
            E.guard('Pal EXP base', function()
                local bonus = bonusOf(base)
                if not bonus then return end
                local slots = base.WorkerDirector.CharacterContainer.SlotArray
                for i = 1, #slots do
                    local id, param, exp = worker(slots[i])
                    if id then
                        live[id] = true
                        local added = visit(id, param, exp, bonus, now)
                        if added > 0 then
                            grantedExp, grantedPals = (grantedExp or 0) + added, (grantedPals or 0) + 1
                        end
                    end
                end
            end)
        end
        for id in pairs(seen) do
            if not live[id] then seen[id], carry[id] = nil, nil end
        end
        for id, hold in pairs(held) do
            if not live[id] and (now > hold or now < hold - HOLD) then held[id] = nil end
        end
        reportedAt = reportedAt or now
        if grantedExp and (now < reportedAt or now - reportedAt >= REPORT) then
            E.log(string.format('Pal EXP bonus: +%d EXP over %d grant(s) to base Pals', grantedExp, grantedPals))
            grantedExp, grantedPals, reportedAt = nil, nil, now
        end
    end
    E.guard('Pal EXP item hook', function()
        RegisterHook('/Script/Pal.PalItemUseProcessor:UseItemToCharacter_ServerInternal', function(_, _, target)
            E.guard('Pal EXP item use', function() X.onItemUse(target) end)
        end, function() end)
    end)
    return X
end
