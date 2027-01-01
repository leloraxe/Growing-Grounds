-- Crowd relief (PK, 19 Dec 2026: "optimise the game with lots of pals in base", then "a slider for it"). While the
-- local player stands in a base, the Pals outside the camera's view are updated less often; nothing in view is updated less often
-- than the game does. The why and the measurements are in src/crowd_ladder.lua and GROWING-GROUNDS.md ("Bases très peuplées").
--
-- How: the game sorts every character into an importance tier and reads each tier's tick intervals from
-- PalGameSetting.RuntimeOptimizeParameter. This module writes the two ring distances and the tier tables there (the
-- values of crowd_ladder.lua at the player's slider, config.lua's crowdRelief, 0 to 10; 0 is the game and costs nothing),
-- then calls the game's own PalCharacter:ResetTickInterval() so each Pal takes its tier's values at once (the game only
-- reads a table when a Pal changes tier). Leaving the base, changing world or setting the slider to 0 writes the game's
-- values back, read live the first time. Nothing is saved by the game, nothing is sent to a server.
--
-- Per machine, not per base: it changes what this machine updates, and a base-wide value would force one player's choice
-- on every guest. Not on a dedicated server (nobody looks), and not where the world is hosted for other players: the
-- tiers there are the host's, and what an eased Pal looks like to a guest is not measured.
return function(E)
    local C = {}
    local read, valid = E.util.read, E.valid
    local Ladder = dofile(E.root .. 'src/crowd_ladder.lua')
    local UTILITY = '/Script/Pal.Default__PalUtility'
    local PREFIX = 'CharacterImportance_TickInterval_'
    local KINDS = {'Actor', 'Movement', 'Mesh', 'Mesh_Update', 'Mesh_Evaluation', 'Action', 'Status', 'LookAt', 'VisualEffect',
        'Shooter', 'FlyMesh', 'Controller', 'AIAction', 'AISensor', 'PathFollowing'}
    C.Ladder = Ladder
    C.STEPS, C.DEFAULT = Ladder.STEPS, Ladder.DEFAULT
    local SEARCH_S = 10   -- the bases' centres and ranges are read again this often (a base does not move)
    local RADIUS = 3500   -- cm: the game's own base radius, when a base's AreaRange is not read
    local LEAVE = 500     -- cm past a base's edge before the relief is lifted: no flicker at the edge
    local once = E.util.newOnce()
    local state = {applied = 0, inside = false, bases = {}, searched = -math.huge, failed = 0}

    -- The slider as config.lua holds it: a whole step from 0 to C.STEPS; absent or not a number is the default.
    function C.level(v)
        if v == nil then v = E.config.crowdRelief end
        if type(v) ~= 'number' or v ~= v then return C.DEFAULT end
        return math.max(0, math.min(C.STEPS, math.floor(v)))
    end

    local function world()
        local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
        local context = list and list[1]
        if valid(context) then return context end
    end
    local function parameter(context)
        local setting = read(function() return E.objects.find(UTILITY):GetGameSetting(context) end)
        if not valid(setting) then return end
        local p = read(function() return setting.RuntimeOptimizeParameter end)
        if p == nil then return end
        return p, setting
    end
    -- The game's own values, read from the live object: the two ring distances and every tier table.
    local function snapshot(p)
        local s = {near = p.CharacterImportance_NearDistance, far = p.CharacterImportance_FarDistance, maps = {}}
        for _, kind in ipairs(KINDS) do
            local row = {}
            p[PREFIX .. kind]:ForEach(function(key, value) row[key:get()] = value:get() end)
            s.maps[kind] = row
        end
        return s
    end
    -- Usable when the ladder can be laid over it whole: two distances in order and every table the ladder writes.
    local function usable(s)
        if type(s.near) ~= 'number' or type(s.far) ~= 'number' or s.near <= 0 or s.far < s.near then return false end
        local full = Ladder.at(s, 1)
        if not full then return false end
        for _, list in ipairs({Ladder.LOOK, Ladder.LOGIC, Ladder.AI, {'Movement'}}) do
            for _, kind in ipairs(list) do if not full.maps[kind] then return false end end
        end
        return true
    end
    -- want over the game's values (nil: the game's alone). The shrinking ring is written first, so Near never passes Far.
    local function write(p, game, want)
        local near, far = want and want.near or game.near, want and want.far or game.far
        if near <= p.CharacterImportance_NearDistance then
            p.CharacterImportance_NearDistance = near; p.CharacterImportance_FarDistance = far
        else
            p.CharacterImportance_FarDistance = far; p.CharacterImportance_NearDistance = near
        end
        for kind, row in pairs(game.maps) do
            local over = want and want.maps[kind]
            p[PREFIX .. kind]:ForEach(function(key, value)
                local tier = key:get()
                local v = over and over[tier]
                if v == nil then v = row[tier] end
                if v ~= nil then value:set(v) end
            end)
        end
    end
    -- Every Pal takes its tier's values now. The local player's own character is left alone.
    local function settle()
        local n = 0
        for _, c in ipairs(E.objects.all('PalCharacter')) do
            if valid(c) and read(function() return c:GetAddress() end) ~= state.pawn then
                if pcall(function() c:ResetTickInterval() end) then n = n + 1 end
            end
        end
        return n
    end
    local function apply(context, level)
        local p, setting = parameter(context)
        if not p then return end
        local address = read(function() return setting:GetAddress() end)
        if state.game and state.gameOf ~= address then
            state.game, state.applied = nil, 0 -- another settings object: it holds the game's values, ours were never in it
            if level == 0 then return end
        end
        if not state.game then
            local ok, s = pcall(snapshot, p)
            if not ok or not usable(s) then
                state.dead = true
                return once('shape', 'crowd relief: the game\'s importance values are not in the shape this version knows; left alone')
            end
            state.game, state.gameOf = s, address
        end
        local began = os.clock()
        local want = Ladder.at(state.game, level / C.STEPS)
        local ok, err = pcall(write, p, state.game, want)
        if not ok then
            state.failed = state.failed + 1
            -- The game's values go back. If that write fails too, -1 is no level the tick can want: it tries again each second.
            local back = pcall(write, p, state.game, nil)
            state.applied = back and 0 or -1
            if state.failed >= 3 then state.dead = true end
            return once('write', 'crowd relief: could not write the importance values (' .. tostring(err) .. '); '
                .. (back and 'the game\'s own are back' or 'putting the game\'s own back is tried again each second'))
        end
        local pals = settle()
        state.applied = level
        if level > 0 then
            once('on ' .. level, string.format('crowd relief: step %d of %d in this base: full rate within %.0f m, unseen Pals move every %.2f s; %d Pals settled in %.1f ms',
                level, C.STEPS, want.near / 100, want.maps.Movement[6], pals, (os.clock() - began) * 1000))
        else
            once('off', 'crowd relief: the game\'s own values are back (left the base, or the slider is at 0)')
        end
    end

    -- The bases' centres and ranges, and on a host how many players the world holds.
    local function search(now)
        state.searched = now
        local list, guest = {}, E.runtime.isGuest()
        local shapes = E.shapes and (guest or E.shapes.hasCustom())
        for _, b in ipairs(E.objects.all('PalBaseCampModel')) do
            -- A real base, as everywhere in the mod: not a raid arena (temporary), not one being taken down.
            local real = read(function() return b:IsAvailable() and not b.bTemporary end)
            local l = real and read(function() return b:GetTransform().Translation end)
            local x, y = l and read(function() return l.X end), l and read(function() return l.Y end)
            local r = read(function() return b.AreaRange end)
            if type(x) == 'number' and type(y) == 'number' then
                -- Only the resolved geometry survives the scan, never a base model.
                list[#list + 1] = {X = x, Y = y, range = (type(r) == 'number' and r > 0) and r or RADIUS,
                    footprint = shapes and E.shapes.visible(b)}
            end
        end
        state.bases = list
        state.alone = guest or #E.objects.all('PalPlayerState') <= 1
    end
    local function inBase(x, y)
        local margin = state.inside and LEAVE or 0
        for _, b in ipairs(state.bases) do
            local dx, dy, f = x - b.X, y - b.Y, b.footprint
            if f then
                local factor = f.scale / (f.scale + margin)
                if f:contains(dx * factor, dy * factor) then return true end
            elseif dx * dx + dy * dy <= (b.range + margin) ^ 2 then return true end
        end
        return false
    end
    -- Where the local player stands, or nil (no character yet, a loading screen).
    local function place(context)
        if not valid(state.controller) then
            state.controller = read(function() return E.objects.find(UTILITY):GetLocalPlayerController(context) end)
            if not valid(state.controller) then return end
        end
        local pawn = read(function() return state.controller.Pawn end)
        if not valid(pawn) then return end
        state.pawn = read(function() return pawn:GetAddress() end)
        local l = read(function() return pawn:K2_GetActorLocation() end)
        local x, y = l and read(function() return l.X end), l and read(function() return l.Y end)
        if type(x) == 'number' and type(y) == 'number' then return x, y end
    end

    -- Once a second (main.lua). With the slider at 0 and nothing written, it reads nothing.
    function C.tick()
        if state.dead and state.applied == 0 then return end
        local level = state.dead and 0 or C.level() -- given up: nothing more is eased, but a restore still owed is done
        if level == 0 and state.applied == 0 then return end
        if E.runtime.dedicatedServer() ~= false then return end
        local context = world()
        if not context then return end
        local want = 0
        if level > 0 then
            local x, y = place(context)
            if x then
                local now = os.time()
                if now - state.searched >= SEARCH_S then search(now) end
                state.inside = inBase(x, y)
                if state.inside and state.alone then want = level end
            else
                want = state.applied -- no character for a moment: nothing changes
            end
        end
        if want ~= state.applied then apply(context, want) end
    end

    -- Before another world loads: the game's values go back (its settings object outlives a world), the rest is forgotten.
    function C.forget()
        if state.applied ~= 0 and state.game then
            local context = world()
            local p, setting = nil, nil
            if context then p, setting = parameter(context) end
            if p and read(function() return setting:GetAddress() end) == state.gameOf and pcall(write, p, state.game, nil) then
                state.applied = 0
            end
        end
        state.inside, state.bases, state.searched, state.controller, state.pawn = false, {}, -math.huge, nil, nil
    end
    function C.state() return state end
    return C
end
