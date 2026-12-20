-- The pure ladder of crowd relief (src/crowd_ladder.lua), on the game's own values as read in Palworld 1.1 on 19 Dec 2026.
-- PK, 19 Dec 2026: "push further the linear graduation to avoid too much visual hurt, and have a slider for it", then
-- "a blast upfront has a good linear but backward from the camera is unbalanced": in view nothing is ever slower than the
-- game makes it at that distance; only the Pals out of view, inside the game's Near distance, are eased.
local root = arg[1] or './'
local Ladder = dofile(root .. 'src/crowd_ladder.lua')

-- tiers 1..8: AllUpdate, Nearest, Near, Mid in view, Far in view, Mid out of view, Far out of view, Farthest
local function game()
    return {near = 5000, far = 10000, maps = {
        Actor = {0, 0.1, 0.1, 0.2, 0.3, 1, 2, 3},
        Movement = {0, 0, 0, 0.05, 0.1, 0.5, 0.5, 3},
        Mesh = {0, 0, 0, 0.01, 0.05, 1, 1, 5},
        Mesh_Update = {0, 0, 0, 0.05, 0.2, 0.5, 0.5, 2},
        Mesh_Evaluation = {0, 0, 0, 0.01, 0.05, 1, 1, 5},
        Action = {0, 0, 0, 0.05, 0.2, 0.5, 0.5, 2},
        Status = {0, 0, 0, 0.1, 0.2, 1, 2, 3},
        LookAt = {0, 0, 0, 0.1, 0.2, 5, 10, 15},
        VisualEffect = {0, 0, 0, 0.05, 0.1, 1, 2, 5},
        Shooter = {0, 0, 0, 0.05, 0.1, 0.5, 1, 10},
        FlyMesh = {0, 0, 0, 0.1, 0.2, 1, 1, 5},
        Controller = {0, 0, 0.1, 0.2, 0.3, 1, 1, 2},
        AIAction = {0, 0, 0, 0, 0.1, 0.2, 0.5, 3},
        AISensor = {0, 0.1, 0.1, 0.3, 0.5, 1, 1, 3},
        PathFollowing = {0, 0, 0, 0, 0, 0.4, 0.5, 1},
    }}
end
local function near(a, b) return math.abs(a - b) < 1e-9 end
local KINDS = 0; for _ in pairs(game().maps) do KINDS = KINDS + 1 end

-- 1. The slider's own numbers, and 0 is the game: nothing to write
do
    assert(Ladder.STEPS == 10 and Ladder.DEFAULT == 3, 'ten steps, on 3 without a line (PK: "raise the linear a bit by default")')
    assert(Ladder.DEFAULT > 0 and Ladder.DEFAULT < Ladder.STEPS / 2, 'the default is mild')
    for _, s in ipairs({0, -1, 0 / 0, false, 'x'}) do assert(Ladder.at(game(), s) == nil, 'nothing to write at ' .. tostring(s)) end
    assert(Ladder.at(game(), nil) == nil, 'nor without a position')
    print('PASS: ten steps, the default is 3, and 0 (or anything unreadable) is the game: nothing to write')
end

-- 2. The strongest step, value by value
do
    local g, l = game(), Ladder.at(game(), 1)
    assert(l.near == 300 and l.far == 5000, 'full rate within 3 m, and the Mid ring ends where the game\'s Near ended')
    local n = 0
    for kind, row in pairs(l.maps) do
        n = n + 1
        for tier in pairs(row) do assert(tier >= 4 and tier <= 7, kind .. ' writes tier ' .. tier .. ': Near and Farthest are the game\'s') end
        assert(row[4] == g.maps[kind][3], kind .. ': in view inside the old Near distance, the game\'s Near value')
        assert(row[5] == g.maps[kind][4], kind .. ': in view beyond it, the game\'s Mid in view value')
        assert(row[7] >= row[6] and row[7] >= g.maps[kind][7] or kind == 'Controller' or kind == 'AIAction' or kind == 'AISensor' or kind == 'PathFollowing',
            kind .. ': farther out of view is never updated more often than nearer')
    end
    assert(n == KINDS, 'every table of the game has its row: ' .. n)
    -- what is seen: the animation of an unseen Pal stays at full rate, so it animates on the frame it comes into view
    for _, kind in ipairs(Ladder.LOOK) do assert(l.maps[kind][6] == 0, kind .. ' out of view: full rate') end
    -- a host's Pals think as fast as the game makes them: Near values out of view, the game's Mid out of view beyond
    for _, kind in ipairs(Ladder.AI) do
        assert(l.maps[kind][6] == g.maps[kind][3] and l.maps[kind][7] == g.maps[kind][6], kind .. ': the AI is not eased')
    end
    -- the rest, out of view: the game's own Mid out of view values, and the movement tick at 1.5 s
    for _, kind in ipairs(Ladder.LOGIC) do assert(l.maps[kind][6] == g.maps[kind][6], kind .. ' out of view: the game\'s Mid out of view value') end
    assert(l.maps.Movement[6] == 1.5 and l.maps.Movement[7] == 1.5, 'an unseen Pal moves every 1.5 s, near or far')
    assert(l.maps.Actor[7] == 2 and l.maps.LookAt[7] == 10, 'beyond, the game\'s own Far out of view values')
    print('PASS: at the last step, full rate within 3 m; in view the game\'s values; out of view movement 1.5 s, logic as the game\'s Mid, animation and AI untouched')
end

-- 3. Gradual: every step eases a little more, none jumps
do
    local before
    for step = 1, Ladder.STEPS do
        local l = Ladder.at(game(), step / Ladder.STEPS)
        assert(l.far == 5000, 'the Mid ring does not move')
        if before then
            assert(l.near < before.near, 'the ring shrinks at step ' .. step)
            assert(near(l.near / before.near, (300 / 5000) ^ (1 / Ladder.STEPS)), 'by the same share each step')
            for kind, row in pairs(l.maps) do
                assert(row[6] >= before.maps[kind][6] and row[7] >= before.maps[kind][7], kind .. ' is never eased less at a higher step')
                assert(row[4] == before.maps[kind][4] and row[5] == before.maps[kind][5], kind .. ': in view, the same at every step')
            end
            assert(near(l.maps.Movement[6] - before.maps.Movement[6], 1.5 / Ladder.STEPS), 'the movement tick grows by the same amount each step')
        end
        before = l
    end
    local third = Ladder.at(game(), Ladder.DEFAULT / Ladder.STEPS)
    assert(near(third.near, 5000 * (300 / 5000) ^ 0.3) and third.near > 2100 and third.near < 2200, 'the default: full rate within 21 m')
    assert(near(third.maps.Movement[6], 0.45) and near(third.maps.Actor[6], 0.1 * 0.7 + 1 * 0.3), 'the default: movement 0.45 s, the actor tick a third of the way')
    assert(Ladder.at(game(), 7).near == 300, 'past the last step is the last step')
    print('PASS: each step shrinks the ring by the same share and eases the unseen a little more; in view never changes')
end

-- 4. A game that changed: a smaller Near distance is never widened, a missing tier leaves that table alone, nothing is edited
do
    local g = game(); g.near, g.far = 200, 400
    local l = Ladder.at(g, 1)
    assert(l.near == 200 and l.far == 200, 'a Near distance already under 3 m is kept')
    g = game(); g.maps.Movement[6] = 4
    assert(Ladder.at(g, 1).maps.Movement[6] == 1.5 and Ladder.at(g, 1).maps.Movement[7] == 1.5, 'the movement target is ours, not the game\'s Mid value')
    g = game(); g.maps.Movement[3] = 2
    assert(Ladder.at(g, 1).maps.Movement[6] == 2, 'never faster out of view than the game\'s Near value')
    g = game(); g.maps.Shooter[6] = nil; g.maps.Status = nil
    l = Ladder.at(g, 0.5)
    assert(l.maps.Shooter == nil and l.maps.Status == nil and l.maps.Actor, 'a table without its tiers is left to the game')
    local a, b = game(), game()
    Ladder.at(a, 0.6)
    for kind, row in pairs(b.maps) do for tier, v in ipairs(row) do assert(a.maps[kind][tier] == v, 'the game\'s values are read, never written') end end
    assert(a.near == 5000 and a.far == 10000)
    print('PASS: a smaller Near distance is kept, a table missing a tier is left alone, the values handed in are not edited')
end
