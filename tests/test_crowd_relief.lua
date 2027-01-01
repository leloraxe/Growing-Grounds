-- Behavioral harness: crowd relief, driven through the real crowd_relief.lua and crowd_ladder.lua on a fake engine.
-- While the local player stands in a base, the game's importance values (PalGameSetting.RuntimeOptimizeParameter) take the
-- ladder's values at the player's slider and every Pal takes its tier's values at once; leaving the base, a world change
-- or the slider at 0 puts back exactly what the game had. Nothing on a dedicated server, nor where others play on this host.
local root = arg[1] or './'
local UTILITY = '/Script/Pal.Default__PalUtility'
local PREFIX = 'CharacterImportance_TickInterval_'
local GAME = { -- Palworld 1.1, read live on 19 Dec 2026; tiers 1..8
    Actor = {0, 0.1, 0.1, 0.2, 0.3, 1, 2, 3}, Movement = {0, 0, 0, 0.05, 0.1, 0.5, 0.5, 3}, Mesh = {0, 0, 0, 0.01, 0.05, 1, 1, 5},
    Mesh_Update = {0, 0, 0, 0.05, 0.2, 0.5, 0.5, 2}, Mesh_Evaluation = {0, 0, 0, 0.01, 0.05, 1, 1, 5}, Action = {0, 0, 0, 0.05, 0.2, 0.5, 0.5, 2},
    Status = {0, 0, 0, 0.1, 0.2, 1, 2, 3}, LookAt = {0, 0, 0, 0.1, 0.2, 5, 10, 15}, VisualEffect = {0, 0, 0, 0.05, 0.1, 1, 2, 5},
    Shooter = {0, 0, 0, 0.05, 0.1, 0.5, 1, 10}, FlyMesh = {0, 0, 0, 0.1, 0.2, 1, 1, 5}, Controller = {0, 0, 0.1, 0.2, 0.3, 1, 1, 2},
    AIAction = {0, 0, 0, 0, 0.1, 0.2, 0.5, 3}, AISensor = {0, 0.1, 0.1, 0.3, 0.5, 1, 1, 3}, PathFollowing = {0, 0, 0, 0, 0, 0.4, 0.5, 1},
}
local realTime = os.time

local E, Mod, W
local function obj(t) t = t or {}; t.alive = true; function t:IsValid() return self.alive end; return t end
-- a tier table of the game: ForEach hands a key and a value to read and write, as UE4SS does for a TMap
local function tmap(values, kind)
    local m = {values = {}}
    for tier, v in ipairs(values) do m.values[tier] = v end
    function m:ForEach(fn)
        for tier in pairs(self.values) do
            fn({get = function() return tier end}, {
                get = function() return self.values[tier] end,
                set = function(_, v)
                    if W.refuse == kind then error('refused ' .. kind) end
                    if W.refuseOnce and W.refuseOnce[kind] then W.refuseOnce[kind] = nil; error('refused once ' .. kind) end
                    assert(type(v) == 'number' and v == v and v >= 0, kind .. ' tier ' .. tier .. ' is written a number')
                    W.writes = W.writes + 1; self.values[tier] = v
                end})
        end
    end
    return m
end
local function settings(address)
    local p = {CharacterImportance_NearDistance = 5000, CharacterImportance_FarDistance = 10000, CharacterImportance_FarthestDistance = 30000}
    for kind, values in pairs(GAME) do p[PREFIX .. kind] = tmap(values, kind) end
    local s = obj({RuntimeOptimizeParameter = p}); function s:GetAddress() return address end
    return s
end
local function pal(address)
    local c = obj({resets = 0}); function c:GetAddress() return address end
    function c:ResetTickInterval() self.resets = self.resets + 1 end
    return c
end
-- The world: one base of 70 m at the origin, a second of the game's 35 m far away, the local player, 40 Pals.
local function start(opts)
    opts = opts or {}
    W = {writes = 0, now = 1000, at = {X = 0, Y = 0}, setting = settings(7000), finds = 0, alls = 0, players = opts.players or 1}
    os.time = function() return W.now end
    local logs = {}
    W.logs = logs
    local clock = obj({})
    local pawn = pal(1); function pawn:K2_GetActorLocation() return {X = W.at.X, Y = W.at.Y, Z = 0} end
    local controller = obj({Pawn = pawn})
    W.pawn, W.controller, W.clock = pawn, controller, clock
    W.pals = {pawn}; for i = 2, 41 do W.pals[i] = pal(i) end
    local function base(x, y, range)
        local b = obj({AreaRange = range, bTemporary = false}); function b:GetTransform() return {Translation = {X = x, Y = y, Z = 0}} end
        function b:IsAvailable() return self.available ~= false end
        return b
    end
    W.bases = {base(0, 0, 7000), base(100000, 0, nil)}
    local utility = obj({})
    function utility:GetGameSetting(context) assert(context == clock, 'asked with the world'); return W.setting end
    function utility:GetLocalPlayerController(context) assert(context == clock); return W.controller end
    E = {root = root, config = opts.config or {}, valid = function(o) return type(o) == 'table' and o.alive == true end,
        log = function(m) logs[#logs + 1] = m end}
    E.util = dofile(root .. 'src/util.lua')(E)
    E.objects = {
        tracked = function(name) assert(name == 'PalTimeManager'); if W.noWorld then return nil end; return {clock} end,
        find = function(path) assert(path == UTILITY, 'only the game\'s utility is looked up: ' .. path); W.finds = W.finds + 1; return utility end,
        all = function(name)
            W.alls = W.alls + 1
            if name == 'PalCharacter' then return W.pals end
            if name == 'PalBaseCampModel' then return W.bases end
            if name == 'PalPlayerState' then local t = {}; for i = 1, W.players do t[i] = obj({}) end; return t end
            error('unexpected set ' .. name)
        end}
    E.runtime = {dedicatedServer = function() return opts.dedicated end, isGuest = function() return opts.guest == true end}
    if opts.dedicated == nil then E.runtime.dedicatedServer = function() return W.dedicated end; W.dedicated = false end
    Mod = dofile(root .. 'src/crowd_relief.lua')(E)
    return Mod
end
local function p() return W.setting.RuntimeOptimizeParameter end
local function value(kind, tier) return p()[PREFIX .. kind].values[tier] end
local function isGame(where)
    assert(p().CharacterImportance_NearDistance == 5000 and p().CharacterImportance_FarDistance == 10000, where .. ': the game\'s two distances')
    assert(p().CharacterImportance_FarthestDistance == 30000, where .. ': the Farthest distance is never written')
    for kind, values in pairs(GAME) do
        for tier, v in ipairs(values) do assert(value(kind, tier) == v, where .. ': ' .. kind .. ' tier ' .. tier .. ' is the game\'s ' .. v .. ', got ' .. tostring(value(kind, tier))) end
    end
end
local function isStep(step, where)
    local want = Mod.Ladder.at({near = 5000, far = 10000, maps = GAME}, step / 10)
    assert(math.abs(p().CharacterImportance_NearDistance - want.near) < 1e-6 and p().CharacterImportance_FarDistance == 5000, where .. ': the two rings of step ' .. step)
    assert(p().CharacterImportance_NearDistance <= p().CharacterImportance_FarDistance, 'Near never passes Far')
    for kind, values in pairs(GAME) do
        for tier, v in ipairs(values) do
            local expected = want.maps[kind][tier]; if expected == nil then expected = v end
            assert(math.abs(value(kind, tier) - expected) < 1e-9, where .. ': ' .. kind .. ' tier ' .. tier .. ' wants ' .. expected .. ', got ' .. tostring(value(kind, tier)))
        end
    end
end
local function resets() local n = 0; for i = 2, #W.pals do n = n + W.pals[i].resets end; return n end
local function logged(part) local n = 0; for _, l in ipairs(W.logs) do if l:find(part, 1, true) then n = n + 1 end end; return n end
local function second(n) for _ = 1, n or 1 do W.now = W.now + 1; Mod.tick() end end

-- 1. The slider as config.lua holds it
do
    start()
    assert(Mod.STEPS == 10 and Mod.DEFAULT == 3)
    assert(Mod.level() == 3 and Mod.level('x') == 3 and Mod.level(0 / 0) == 3 and Mod.level(true) == 3, 'no line, or not a number: the default')
    assert(Mod.level(0) == 0 and Mod.level(-4) == 0 and Mod.level(10) == 10 and Mod.level(99) == 10 and Mod.level(6.9) == 6, 'a whole step from 0 to 10')
    E.config.crowdRelief = 7; assert(Mod.level() == 7, 'read live from the config')
    print('PASS: the slider is a whole step from 0 to 10, on 3 without a line, read live')
end

-- 2. At 0 nothing is read or written, ever
do
    start({config = {crowdRelief = 0}, guest = true})
    second(30)
    assert(W.finds == 0 and W.alls == 0 and W.writes == 0 and resets() == 0 and #W.logs == 0, 'at 0 the module asks the game nothing')
    isGame('slider at 0')
    print('PASS: with the slider at 0 the game is asked nothing and nothing is written')
end

-- 3. A guest in a base: the ladder goes in once, every Pal settles, the player's own character is left alone
do
    start({guest = true})
    second()
    isStep(3, 'in the base')
    assert(resets() == 40 and W.pawn.resets == 0, 'every Pal takes its tier\'s values now, the local player\'s character does not')
    assert(logged('crowd relief: step 3 of 10 in this base: full rate within 21 m, unseen Pals move every 0.45 s; 40 Pals settled') == 1, W.logs[1])
    local writes = W.writes
    second(30)
    assert(W.writes == writes and resets() == 40 and #W.logs == 1, 'standing still: nothing is written again, nothing said again')
    -- walking inside the base changes nothing; 4 m past its edge is still the base (no flicker at the edge)
    W.at = {X = 6900, Y = 0}; second(2); W.at = {X = 7400, Y = 0}; second(2)
    assert(W.writes == writes, 'at the edge: nothing written')
    isStep(3, '4 m past the edge')
    -- 6 m past: the game's own values are back, exactly, and every Pal settles on them
    W.at = {X = 7600, Y = 0}; second()
    isGame('out of the base')
    assert(resets() == 80 and logged('the game\'s own values are back') == 1, 'the Pals settle on the game\'s values')
    -- back in needs the edge itself: the 5 m are for leaving only
    W.at = {X = 7300, Y = 0}; second(); isGame('3 m outside, coming back')
    W.at = {X = 6990, Y = 0}; second(); isStep(3, 'inside again')
    -- the second base has the game's 35 m when its range is not read
    W.at = {X = 100000 + 3400, Y = 0}; second(); isStep(3, 'in the other base (the game\'s 35 m)')
    W.at = {X = 100000 + 4100, Y = 0}; second(); isGame('past the other base')
    print('PASS: a guest in a base gets the ladder of their step and every Pal settles; 5 m past the edge the game\'s values are back, exactly')
end

-- A guest's shape is captured with the base. The exit margin follows the square.
do
    start({guest = true})
    local square = dofile(root .. 'src/footprint.lua').new('square', 7000, 'inside')
    local calls = 0
    E.shapes = {visible = function(b)
        calls = calls + 1
        if b == W.bases[1] then return square end
    end}
    W.at = {X = 5900, Y = 0}; second(); isGame('outside square but inside circle')
    W.at.X = 4900; second(); isStep(3, 'entered square')
    W.at.X = 5400; second(); isStep(3, 'exit margin')
    W.at.X = 5500; second(); isGame('outside exit margin')
    assert(calls == 2, 'shapes queried between base scans')
end

-- 4. The slider moved in the Mod Settings tab: taken at the next second, from the game's values, never from ours
do
    start({guest = true})
    second(); isStep(3, 'default')
    E.config.crowdRelief = 10; second(); isStep(10, 'slider to 10')
    assert(p().CharacterImportance_NearDistance == 300 and value('Movement', 6) == 1.5 and value('Mesh', 6) == 0 and value('AIAction', 6) == 0,
        'the last step: 3 m, movement 1.5 s, animation and AI at full rate out of view')
    assert(logged('crowd relief: step 10 of 10 in this base: full rate within 3 m, unseen Pals move every 1.50 s') == 1)
    E.config.crowdRelief = 1; second(); isStep(1, 'slider down to 1')
    E.config.crowdRelief = 0; second(); isGame('slider to 0 in the base')
    local writes = W.writes; second(20)
    assert(W.writes == writes, 'then nothing more is written')
    E.config.crowdRelief = 5; second(); isStep(5, 'and back up')
    print('PASS: a moved slider is taken at the next second, each step laid over the game\'s own values; 0 puts them back')
end

-- 5. Who it is for: not a dedicated server, not before the world says what it is, not a host with other players
do
    start({dedicated = true}); second(15)
    assert(W.writes == 0 and W.finds == 0 and resets() == 0, 'a dedicated server writes nothing')
    start(); W.dedicated = nil; second(15)
    assert(W.writes == 0, 'not known yet: nothing')
    W.dedicated = false; second(); isStep(3, 'a solo host, alone in the world')
    -- a second player joins the host's world: the game's values are back within the search interval
    W.players = 2; second(11); isGame('a host with a guest')
    W.players = 1; second(11); isStep(3, 'alone again')
    -- a guest is never counted out by the other players of the server
    start({guest = true, players = 6}); second(); isStep(3, 'a guest among six players')
    print('PASS: nothing on a dedicated server or before the world is known; a host has it only while alone; a guest always')
end

-- 6. A world change puts the game's values back and forgets the world
do
    start({guest = true}); second(); isStep(3, 'before the change')
    Mod.forget()
    isGame('after the map hook')
    assert(Mod.state().applied == 0 and #Mod.state().bases == 0 and Mod.state().controller == nil, 'nothing kept of the world left')
    -- the next world: found again, applied again in a base
    second(); isStep(3, 'in the next world')
    -- a hook that comes when the world is already gone: nothing breaks, and the next world starts from the game's values
    W.noWorld = true; Mod.forget(); W.noWorld = nil
    assert(Mod.state().applied == 3, 'not restored: still known as written')
    W.at = {X = 50000, Y = 0}; second(); isGame('restored at the first second outside a base')
    -- another settings object in the same world (never seen; the safe way out): it holds the game's values and ours were
    -- never in it, so it is left alone until the player comes into a base again, then read and written like the first
    W.at = {X = 0, Y = 0}; second(); isStep(3, 'applied'); W.setting = settings(8000); second(2); isGame('the new object is not written blind')
    W.at = {X = 50000, Y = 0}; second(); isGame('leaving writes nothing into it'); assert(Mod.state().applied == 0)
    W.at = {X = 0, Y = 0}; second(); isStep(3, 'the next entry reads it and writes it')
    W.at = {X = 50000, Y = 0}; second(); isGame('and restores its own values')
    print('PASS: a world change restores the game\'s values; a new settings object is read again before it is written')
end

-- 7. No character for a moment (loading, respawn): nothing changes; no world: nothing
do
    start({guest = true}); second(); isStep(3, 'applied')
    local writes = W.writes
    W.controller.Pawn = nil; second(5)
    assert(W.writes == writes, 'without a character nothing is written'); isStep(3, 'kept')
    W.controller.Pawn = W.pawn; W.noWorld = true; second(5); W.noWorld = nil
    assert(W.writes == writes, 'without a world nothing is written')
    print('PASS: a moment without a character or a world changes nothing')
end

-- 8. A game whose values are not in the shape this version knows is left alone, said once
do
    start({guest = true}); p()[PREFIX .. 'Movement'].values[6] = nil
    second(20)
    assert(W.writes == 0 and resets() == 0 and logged('not in the shape this version knows') == 1, 'left alone, said once')
    start({guest = true}); p().CharacterImportance_FarDistance = 100
    second(5); assert(W.writes == 0 and logged('not in the shape') == 1, 'distances out of order: left alone')
    start({guest = true}); p()[PREFIX .. 'Status'] = nil
    second(5); assert(W.writes == 0 and logged('not in the shape') == 1, 'a table that is gone: left alone')
    print('PASS: a game whose importance values changed shape is left alone, said once')
end

-- 9. A refused write: the game's values go back, three refusals and it stops
do
    start({guest = true}); W.refuse = 'Shooter'
    second()
    assert(logged('could not write the importance values') == 1 and Mod.state().applied == -1, 'said once; the way back was refused too: still owed')
    W.refuse = nil
    local finds = W.finds
    second(); isStep(3, 'a later try goes in')
    start({guest = true}); W.refuse = 'Actor'; second(5)
    assert(Mod.state().dead == true and Mod.state().applied == -1 and logged('could not write') == 1, 'after three refusals it eases no more, said once')
    W.refuse = nil; second()
    isGame('the restore still owed is done once the game takes writes again'); assert(Mod.state().applied == 0)
    local writes = W.writes; second(10)
    assert(W.writes == writes and Mod.state().dead == true, 'then it stops for the session')
    assert(finds > 0)
    print('PASS: a refused write puts the game\'s values back; three refusals stop it for the session, once the game\'s values are back')
end

-- 10. The write and then the way back both refused (review of 20 Dec 2026): the game's values are still owed, and come back
do
    start({guest = true}); W.refuseOnce = {Controller = true, Actor = true}
    second()
    assert(Mod.state().applied == -1 and logged('tried again each second') == 1, 'neither the ladder nor the game\'s values went in whole')
    W.at = {X = 7600, Y = 0}; second()
    isGame('out of the base, the next second'); assert(Mod.state().applied == 0 and Mod.state().dead ~= true)
    W.at = {X = 0, Y = 0}; second(); isStep(3, 'back in the base, the ladder goes in')
    print('PASS: a restore that was refused is done at the next second, in the base or out of it')
end

-- 11. A raid arena or a base being taken down is not a base (as everywhere in the mod)
do
    start({guest = true}); W.bases[1].bTemporary = true
    second(12); assert(W.writes == 0 and #Mod.state().bases == 1, 'a temporary base: nothing eased')
    start({guest = true}); W.bases[1].available = false
    second(12); assert(W.writes == 0, 'a base that is not available: nothing eased')
    start({guest = true}); second(); isStep(3, 'a real base')
    print('PASS: nothing is eased in a raid arena or in a base being taken down')
end
os.time = realTime
