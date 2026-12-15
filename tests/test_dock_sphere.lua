-- Dock sphere (src/dock_sphere.lua) on fakes: no game, files only in a scratch table.
local root = assert(arg[1], 'pass the mod root with trailing slash')
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
FName = function(s) return {ToString = function() return s end, name = s} end

local files, failWrite = {}, false
local fs = {
    open = function(path, mode)
        if mode == 'r' then
            if not files[path] then return end
            local text = files[path]
            return {lines = function() return text:gmatch('[^\n]+') end, close = function() return true end}
        end
        if failWrite then return end
        local parts = {}
        return {write = function(_, s) parts[#parts + 1] = s; return true end,
            close = function() files[path] = table.concat(parts); return true end}
    end,
    rename = function(a, b) if not files[a] then return false end files[b], files[a] = files[a], nil; return true end,
    remove = function(a) files[a] = nil; return true end,
}
local function valid(o) return o and o:IsValid() end
local nextAddress = 1000
local function obj(name, t)
    t = t or {}
    t.alive = true
    nextAddress = nextAddress + 1
    local address = nextAddress
    function t:IsValid() return self.alive end
    function t:GetFullName() return name end
    function t:GetAddress() return address end
    return t
end
local SCENE = obj('Class /Script/Engine.SceneComponent')

-- One machine: its objects, its log, its timers. Everything the module reads from the game is here.
local function machine(opts)
    opts = opts or {}
    local W = {logs = {}, timers = {}, hooks = {}, hookTries = 0, config = {}, destroyed = 0, attached = 0}
    local bases, boxes, boxNames = {}, {}, {}
    W.palboxes = {}
    local ballClass = obj('Class ' .. 'BP_ThrowCaptureObjectBase_C')
    W.ballClass = ballClass
    W.maxBounceSetting = 2
    local utility = obj('Default__PalUtility', {
        GetGameSetting = function() return {CaptureBallBoundCountMax = W.maxBounceSetting} end,
        FindOwnerPalCharacter = function(_, ball) return W.finder and W.finder(ball) end,
    })
    local time = obj('PalTimeManager_0')
    local server = opts.server ~= false
    W.now = 0
    W.E = {root = root, fs = fs, config = W.config, valid = valid, dockSettle = opts.settle or 0, clock = function() return W.now end,
        log = function(m) W.logs[#W.logs + 1] = m end,
        guard = function(_, fn) local ok, err = pcall(fn); if not ok then error(err, 0) end; return ok end,
        runtime = {isAuthority = function() return server end, dedicatedServer = function() if opts.dedicated == 'unknown' then return nil end return opts.dedicated == true end},
        objects = {
            all = function(name)
                if name == 'PalBaseCampModel' then return bases end
                if name == 'BP_BuildObject_PalBoxV2_C' then return boxes, boxNames end
                return {}
            end,
            tracked = function(name) if name == 'PalTimeManager' then return {time} end end,
            find = function(path)
                if path == '/Script/Engine.SceneComponent' then return SCENE end
                if path == '/Script/Pal.Default__PalUtility' then return utility end
                if path:find('BP_ThrowCaptureObjectBase', 1, true) then return ballClass end
                return W.assets and W.assets[path]
            end,
        },
    }
    -- the real shared record code (src/preview.lua), with the game's own parts - the Palbox list and the component maker - the test's
    W.E.range = dofile(root .. 'src/range.lua')
    W.E.preview = dofile(root .. 'src/preview.lua')(withUtil(W.E))
    W.E.preview.palboxes = function() return W.palboxes end
    W.E.preview.attach = function(palbox, want, check)
            local c = obj(palbox:GetFullName() .. '.Record' .. (W.attached + 1), {RelativeLocation = {X = want.X + 0.0, Y = want.Y + 0.0, Z = want.Z + 0.0}})
            W.attached = W.attached + 1
            assert(check(c), 'the record reads back')
            function c:GetClass() return SCENE end
            function c:K2_DestroyComponent(owner) assert(owner == palbox); self.alive = false; W.destroyed = W.destroyed + 1 end
            function c:K2_SetRelativeLocation(v) self.RelativeLocation = {X = v.X + 0.0, Y = v.Y + 0.0, Z = v.Z + 0.0} end
            palbox.components[#palbox.components + 1] = c
            return c
    end
    -- A base and its Palbox, owned by guild {1, 1, 1, 1}.
    function W.addBase(n, replicates)
        local id = {A = n, B = 2, C = 3, D = 4}
        local base = obj('base' .. n, {bTemporary = false, IsAvailable = function() return true end,
            GetId = function() return id end, GetGroupIdBelongTo = function() return {A = 1, B = 1, C = 1, D = 1} end})
        local palbox = obj('palbox' .. n, {bReplicates = replicates ~= false, components = {}})
        function palbox:FlushNetDormancy() end
        function palbox:ForceNetUpdate() end
        function palbox:K2_GetComponentsByClass()
            local out = {}
            for i, c in ipairs(self.components) do out[i] = {get = function() return c end} end
            return out
        end
        bases[#bases + 1] = base
        boxes[#boxes + 1] = palbox
        boxNames[#boxNames + 1] = palbox:GetFullName()
        W.palboxes[n .. ':2:3:4'] = palbox
        return n .. ':2:3:4', palbox, base
    end
    function W.removeBase(base, palbox, key)
        for i, b in ipairs(bases) do if b == base then table.remove(bases, i) end end
        for i, b in ipairs(boxes) do if b == palbox then table.remove(boxes, i); table.remove(boxNames, i) end end
        W.palboxes[key] = nil
    end
    RegisterHook = function(path, fn)
        W.hookTries = W.hookTries + 1
        assert(path == '/Script/Pal.PalBullet:OnBlock', path)
        if W.hookTries <= (opts.hookFails or 0) then error('function not found') end
        W.hook = fn
    end
    ExecuteInGameThreadWithDelay = function(ms, fn) W.timers[#W.timers + 1] = {ms, fn} end
    -- No per-animation loop any more (PK, 12 Dec: "just a click is nice"): any loop this module asks for is a failure.
    W.loopCalls = {}
    LoopInGameThreadWithDelay = function(ms) W.loopCalls[#W.loopCalls + 1] = ms; return #W.loopCalls end
    function W.runTimers()
        local list = W.timers
        W.timers = {}
        for _, t in ipairs(list) do t[2]() end
    end
    LoadAsset = nil
    W.S = dofile(root .. 'src/dock_sphere.lua')(withUtil(W.E))
    -- main.lua's one walk of the Palboxes per second: the pass is handed it
    local dressPass = W.S.dressPass
    function W.S.dressPass(walk, budget) return dressPass(walk or W.E.preview.walk(os.time()), budget) end
    return W
end

-- 1. readSphere ----------------------------------------------------------------------------------------------------
do
    local W = machine()
    local S = W.S
    assert(#S.SPHERES == 10 and S.RECORD == 13000002)
    for k = 1, 10 do
        assert(S.readSphere(S.record(k)) == k, 'kind ' .. k)
        assert(S.readSphere({X = k, Y = 0, Z = S.RECORD}) == k)
        -- the engine's FVector is double: a record comes back as floats
        assert(S.readSphere({X = k + 0.0, Y = 0.0, Z = S.RECORD + 0.0}) == k, 'float record ' .. k)
    end
    local none = {{X = 0, Y = 0, Z = 13000002}, {X = 11, Y = 0, Z = 13000002}, {X = 3, Y = 1, Z = 13000002},
        {X = 3, Y = 0, Z = 13000001}, {X = 2.5, Y = 0, Z = 13000002}, {X = 3, Y = 0.5, Z = 13000002}, {X = 3, Y = 0, Z = 13000002.5},
        {X = -1, Y = 0, Z = 13000002}, {X = 3, Y = 0, Z = 0}, {X = 0 / 0, Y = 0, Z = 13000002}, {X = '3', Y = 0, Z = 13000002}, {}, 5, nil}
    for i = 1, 14 do assert(S.readSphere(none[i]) == nil, 'not a record: ' .. i) end
    -- the game's struct is userdata; a table that errors on read is not a record either
    assert(S.readSphere(setmetatable({}, {__index = function() error('unreadable') end})) == nil)
    assert(S.record(7).Y == 0 and S.record(7).Z == 13000002)
    -- a table of ten: the order is released once; the ids are the game's items, Ancient written with its underscore
    assert(S.SPHERES[1].id == 'PalSphere' and S.SPHERES[6].id == 'PalSphere_Legend' and S.SPHERES[9].id == 'PalSphere_Ancient_1')
    assert(math.abs(S.ORB_SCALE - 0.50119) < 1e-4, 'the orb is drawn as big as the dock sphere: 2.5 * 5.0725 / 25.3021')
    print('PASS: readSphere takes 1..10 at Z 13 000 002 and nothing else')
end

-- 2. The installed decoders ignore the record -------------------------------------------------------------------------
do
    local W = machine()
    local S = W.S
    local E = W.E
    local C = dofile(root .. 'src/colors.lua')(withUtil(E))
    local Stand = dofile(root .. 'src/stand.lua')(withUtil({root = '/nonexistent/', fs = fs, config = {}, valid = valid, log = E.log,
        guard = function(_, fn) return pcall(fn) end, objects = E.objects, preview = E.preview}))
    -- preview.lua keeps its decoders local: the same source with them handed out.
    local source = assert(io.open(root .. 'src/preview.lua')):read('a')
    local patched, n = source:gsub('    return P\nend%s*$', '    P.decode, P.extraDecode = decode, extraDecode\n    return P\nend')
    assert(n == 1, 'preview.lua ends as expected')
    local Preview = assert(load(patched, '@src/preview.lua'))()(withUtil({range = dofile(root .. 'src/range.lua'), valid = valid, log = E.log,
        runtime = {}, objects = E.objects}))
    -- the preview's own records do decode (so the two checks below prove something)
    assert(Preview.decode({X = 14000, Y = 14500, Z = 441050}), 'a real preview record decodes')
    for k = 0, 10 do
        local at = S.record(k)
        assert(C.readRecord(at) == nil, 'colours: ' .. k)
        assert(Stand.recordIndex(at) == nil, 'stand: ' .. k)
        assert(Preview.decode(at) == nil, 'preview: ' .. k)
        assert(Preview.extraDecode(at) == nil, 'preview extra: ' .. k)
    end
    -- and the colour record is not a sphere
    assert(S.readSphere(C.record(3, 5)) == nil and S.readSphere(S.record(0)) == nil, 'X = 0 is the game\'s own sphere')
    print('PASS: the colour, stand and preview decoders ignore the sphere record (X = 0 as well), and it ignores theirs')
end

-- 3. State file ---------------------------------------------------------------------------------------------------
do
    files = {}
    local S = machine().S
    assert(S.kindOf('1:2:3:4') == 0)
    local ok, changed = S.set('1:2:3:4', 6)
    assert(ok and changed and S.kindOf('1:2:3:4') == 6)
    assert(S.set('1:2:3:4', 6) and select(2, S.set('1:2:3:4', 6)) == false, 'the same kind changes nothing')
    S.set('-5:7:8:9', 1)
    S.set('2:2:3:4', 10)
    local text = files[root .. 'dock-sphere.txt']
    assert(text:sub(1, 2) == '; ' and text:find('sphere 1:2:3:4 PalSphere_Legend\n', 1, true), text)
    assert(text:find('sphere 2:2:3:4 PalSphere_Ancient_2\n', 1, true) and text:find('sphere -5:7:8:9 PalSphere\n', 1, true),
        'the item id is written, not the place in the list')
    local again = machine().S
    assert(again.kindOf('1:2:3:4') == 6 and again.kindOf('-5:7:8:9') == 1 and again.kindOf('2:2:3:4') == 10, 'round trip')
    again.set('1:2:3:4', 0)
    assert(not files[root .. 'dock-sphere.txt']:find('1:2:3:4', 1, true), 'back to the game\'s own: no line')
    -- other lines are skipped: unknown ids, colours, garbage, a number where an id belongs
    files[root .. 'dock-sphere.txt'] = table.concat({'; header', 'sphere 1:1:1:1 PalSphere_Robbery', 'sphere 2:2:2:2 PalSphere_Debug',
        'sphere 3:3:3:3 PalSphere_Mega', 'color 4:4:4:4 5', 'sphere 5:5:5:5 6', 'sphere nonsense PalSphere_Giga', 'garbage',
        'sphere 6:6:6:6 PalSphere_Giga extra', 'sphere 7:7:7:7 PalSphere_Giga'}, '\n')
    local loaded = machine().S
    local count = 0
    for _ in pairs(loaded.chosen) do count = count + 1 end
    assert(count == 2 and loaded.kindOf('3:3:3:3') == 2 and loaded.kindOf('7:7:7:7') == 3, 'only known ids on well-formed lines')
    -- the .bak is read when the file is missing
    files = {[root .. 'dock-sphere.txt.bak'] = 'sphere 9:9:9:9 PalSphere_Master\n'}
    assert(machine().S.kindOf('9:9:9:9') == 5, 'the backup is the fallback')
    -- a write that fails keeps the old state and says so
    files = {}
    local W = machine()
    W.S.set('1:2:3:4', 2)
    failWrite = true
    local saved = W.S.set('1:2:3:4', 3)
    failWrite = false
    assert(saved == false and W.S.kindOf('1:2:3:4') == 2, 'not saved: nothing changed')
    assert(files[root .. 'dock-sphere.txt']:find('PalSphere_Mega', 1, true) and not files[root .. 'dock-sphere.txt.tmp'])
    print('PASS: the state file round-trips by item id, skips what it does not know, falls back to .bak, keeps the old state on a failed write')
end

-- 4. The throw ----------------------------------------------------------------------------------------------------
-- A world: one base of guild 1:1:1:1, this machine its server, the hook installed by the first tick.
local function world(opts)
    files = {}
    local W = machine(opts)
    local key, palbox, base = W.addBase(1)
    W.key, W.palbox, W.base = key, palbox, base
    W.S.serve()
    local first = palbox.components[1]
    assert(#palbox.components == 1 and first.RelativeLocation.X == 0 and first.RelativeLocation.Y == 0 and first.RelativeLocation.Z == 13000002,
        'every owned base has its record from the first serve, X = 0 until a throw')
    W.S.tick()
    W.guildId = {A = 1, B = 1, C = 1, D = 1}
    local guild = obj('guild', {GetId = function() return W.guildId end})
    W.state = obj('state', {GuildBelongTo = guild})
    W.char = obj('char', {PlayerState = W.state, GetClass = function() return {GetFName = function() return {ToString = function() return 'BP_PlayerCharacter_C' end} end} end})
    W.finder = function() return W.char end
    -- a throw: returns the ball. fields: id, count, owner (false = no weapon)
    function W.throw(t)
        t = t or {}
        local ball = obj('ball', {BoundCount = t.count or 1, position = {X = 10, Y = 20, Z = 30}, destroyedCalls = 0})
        local weapon = t.noWeapon and nil or obj('weapon', {ownItemID = {StaticId = {ToString = function() return t.id or 'PalSphere_Legend' end}},
            GetOwner = function() return W.char end})
        if t.weapon then for k, v in pairs(t.weapon) do weapon[k] = v end end
        function ball:IsA(c) return c == W.ballClass end
        function ball:GetOwner() return weapon end
        function ball:K2_GetActorLocation() return self.position end
        function ball:K2_DestroyActor() self.destroyedCalls = self.destroyedCalls + 1 end
        function ball:GetClass() return {GetFName = function() return {ToString = function() return t.class or 'BP_PalSphere_ThrowObject_C' end} end} end
        ball.OwnerStaticItemId = {ToString = function() return 'None' end}
        function ball.block(at)
            W.hook({get = function() return ball end}, {get = function() end}, {get = function() return at or W.palbox end})
        end
        return ball, weapon
    end
    return W
end
local function untouched(W, ball, why)
    assert(#W.timers == 0 and ball.destroyedCalls == 0 and W.S.kindOf(W.key) == (W.before or 0), why .. ': the ball is left alone')
end

do
    local W = world()
    local S = W.S
    assert(W.hook and W.hookTries == 1, 'the first tick on a server takes the hook')
    local ball = W.throw()
    ball.block()
    assert(#W.timers == 1 and W.timers[1][1] == 16, 'the swap waits for the next tick')
    assert(ball.destroyedCalls == 0 and S.kindOf(W.key) == 0, 'nothing is destroyed or saved inside the hook')
    ball.block()   -- the same ball blocks again (bounce 2) before the timer
    assert(#W.timers == 1, 'one ball, one swap')
    W.runTimers()
    assert(ball.destroyedCalls == 1 and S.kindOf(W.key) == 6, 'used up, kept')
    assert(files[root .. 'dock-sphere.txt']:find('sphere 1:2:3:4 PalSphere_Legend', 1, true), 'saved before the record')
    local record = W.palbox.components[1]
    assert(record and record.RelativeLocation.X == 6 and record.RelativeLocation.Y == 0 and record.RelativeLocation.Z == 13000002, 'the record is written at once')
    local said = table.concat(W.logs, '\n')
    assert(said:find('thrown PalSphere_Legend hit the Palbox of base 1:2:3:4 at bounce 1', 1, true), 'the first hit is logged')
    assert(said:find('base 1:2:3:4 now shows PalSphere_Legend', 1, true))
    for _, step in ipairs({'FindOwnerPalCharacter found', 'the thrower is a BP_PlayerCharacter_C', 'player state found', 'guild found',
        'the guild\'s id found', 'guild 1:1:1:1'}) do
        assert(said:find(step, 1, true), 'the thrower chain says ' .. step)
    end
    -- every step is logged once per session: a second throw (another kind) adds no chain line
    local before = #W.logs
    local second = W.throw({id = 'PalSphere_Mega'})
    second.block(); W.runTimers()
    assert(S.kindOf(W.key) == 2 and second.destroyedCalls == 1 and W.palbox.components[1].RelativeLocation.X == 2, 'the record is moved in place')
    assert(#W.palbox.components == 1, 'one record per base')
    for i = before + 1, #W.logs do assert(not W.logs[i]:find('thrower chain', 1, true) and not W.logs[i]:find('hit the Palbox', 1, true), W.logs[i]) end
    -- a plain Pal Sphere gives the plain look (kind 1), not the game's own
    local plain = W.throw({id = 'PalSphere'})
    plain.block(); W.runTimers()
    assert(S.kindOf(W.key) == 1 and plain.destroyedCalls == 1)
    print('PASS: a sphere thrown at its own base\'s Palbox is used up, kept in the file and written as the record; once per session logs')
end

do
    local W = world()
    local S = W.S
    S.set(W.key, 3)
    W.before = 3
    local function refused(t, why, setup)
        local ball = W.throw(t)
        if setup then setup() end
        local logged = #W.logs
        ball.block()
        untouched(W, ball, why)
        return logged
    end
    refused({count = 3}, 'the last bounce')
    refused({count = 4}, 'a count past the limit')
    refused({id = 'PalSphere_Giga'}, 'the same kind as now')
    refused({id = 'PalSphere_Robbery'}, 'Robbery')
    refused({id = 'PalSphere_Debug'}, 'Debug')
    refused({id = 'PalSphere_Mystery'}, 'an unknown id', nil)
    W.timers = {}
    local good = W.throw({id = 'PalSphere_Legend'})
    W.guildId = {A = 9, B = 9, C = 9, D = 9}
    good.block()
    untouched(W, good, 'another guild')
    W.guildId = {A = 1, B = 1, C = 1, D = 1}
    -- unreadable guild: no character from either path
    W.finder = function() return nil end
    local lost = W.throw({id = 'PalSphere_Legend', weapon = {GetOwner = function() return nil end}})
    lost.block()
    untouched(W, lost, 'an unreadable guild')
    W.finder = function() return W.char end
    W.state.GuildBelongTo = nil
    local noGuild = W.throw({id = 'PalSphere_Legend'})
    noGuild.block()
    untouched(W, noGuild, 'a thrower without a guild')
    local said = table.concat(W.logs, '\n')
    for _, why in ipairs({'last bounce', 'the base already shows it', 'not a sphere this mod shows', 'not the guild of this base',
        'the thrower\'s guild is not readable'}) do
        assert(said:find(why, 1, true), 'a refusal says why: ' .. why)
    end
    local _, count = said:gsub('%(last bounce%)', '')
    assert(count == 1, 'the first of each reason only')
    -- a ball the hook cannot place at a tracked Palbox is not even logged
    local elsewhere = W.throw()
    local logged = #W.logs
    elsewhere.block(obj('a foundation'))
    assert(#W.timers == 0 and #W.logs == logged and elsewhere.destroyedCalls == 0, 'a hit on anything else is ignored')
    -- a hit by something that is not a sphere
    local arrow = W.throw()
    function arrow:IsA() return false end
    arrow.block()
    assert(#W.timers == 0 and #W.logs == logged)
    print('PASS: late bounce, another guild, no guild, Robbery, Debug, unknown, same kind: refused, the ball untouched')
end

do
    -- the ball is gone by the time the timer runs (the game, or Palished\'s roll, destroyed it): no swap, no duplicate path
    local W = world()
    local ball = W.throw()
    ball.block()
    ball.position = {X = 0, Y = 0, Z = 0}
    W.runTimers()
    assert(ball.destroyedCalls == 0 and W.S.kindOf(W.key) == 0 and #W.palbox.components == 1 and W.palbox.components[1].RelativeLocation.X == 0, 'a destroyed ball swaps nothing')
    assert(table.concat(W.logs, '\n'):find('the ball was already gone', 1, true))
    local freed = W.throw()
    freed.block()
    freed.alive = false
    W.runTimers()
    assert(W.S.kindOf(W.key) == 0, 'a ball that is no longer valid swaps nothing')
    -- the timer clears the ball\'s address: a later ball at the same address can be taken
    local again = W.throw()
    again.block(); W.runTimers()
    assert(W.S.kindOf(W.key) == 6)
    -- a failed save: no destroy, no record, the sphere stays in the world
    local W2 = world()
    local lost = W2.throw()
    lost.block()
    failWrite = true
    W2.runTimers()
    failWrite = false
    assert(lost.destroyedCalls == 0 and W2.S.kindOf(W2.key) == 0 and W2.palbox.components[1].RelativeLocation.X == 0, 'a failed save gives no destroy')
    assert(table.concat(W2.logs, '\n'):find('not saved; the sphere is left alone', 1, true))
    -- once the file can be written, the same throw works
    local retry = W2.throw()
    retry.block(); W2.runTimers()
    assert(retry.destroyedCalls == 1 and W2.S.kindOf(W2.key) == 6)
    print('PASS: a ball gone at the timer, or a save that fails, swaps nothing and destroys nothing')
end

do
    -- the thrower\'s guild by the weapon\'s owner when the game\'s own chain gives nothing; the player state through the controller
    local W = world()
    W.finder = function() error('not callable from Lua') end
    local ball = W.throw()
    ball.block()
    assert(#W.timers == 1, 'the weapon\'s owner is the fallback')
    W.runTimers()
    local said = table.concat(W.logs, '\n')
    assert(said:find('FindOwnerPalCharacter not found', 1, true) and said:find('the weapon\'s owner found', 1, true))
    local W2 = world()
    W2.char.PlayerState = nil
    W2.char.GetController = function() return {PlayerState = W2.state} end
    local b2 = W2.throw()
    b2.block()
    assert(#W2.timers == 1, 'the controller\'s player state is the second way')
    -- the switch off, and the world changing
    local W3 = world()
    W3.config.dockSpheres = false
    W3.S.serve()
    local b3 = W3.throw()
    b3.block()
    assert(#W3.timers == 0, 'switched off: nothing is looked at')
    W3.config.dockSpheres = nil
    W3.S.serve()
    W3.S.forget()
    local b4 = W3.throw()
    b4.block()
    assert(#W3.timers == 0, 'a new world forgets every address and flag until the next tick and serve')
    -- a tick alone takes nothing back: the role comes from serve() finding this machine's own Palboxes
    W3.S.tick()
    local b5 = W3.throw()
    b5.block()
    assert(#W3.timers == 0, 'after a tick and before the serve, an old Palbox address is not known')
    W3.S.serve()
    b4.block()
    assert(#W3.timers == 0, 'after the serve and before a tick, the role is not known yet')
    W3.S.tick()
    b4.block()
    assert(#W3.timers == 1, 'and takes them again')
    print('PASS: the weapon\'s owner and the controller are the fallbacks; the switch and a map change stop the hook')
end

do
    -- two balls of one kind blocking before the first timer runs: one is taken, the other is not used up for nothing
    local W = world()
    local a, b = W.throw(), W.throw()
    a.block(); b.block()
    assert(#W.timers == 2, 'both pass the hook: the kind is not stored yet')
    W.runTimers()
    assert(a.destroyedCalls + b.destroyedCalls == 1 and W.S.kindOf(W.key) == 6, 'one ball used up, the other bounces on')
    assert(table.concat(W.logs, '\n'):find('the base already shows it', 1, true))
    print('PASS: two balls of one kind in the same window use up one sphere')
end

do
    -- a ball at its last bounce: the bounce limit is the game\'s setting plus one
    local W = world()
    W.maxBounceSetting = 4
    W.S.forget(); W.S.serve(); W.S.tick()
    local b = W.throw({count = 4})
    b.block()
    assert(#W.timers == 1, 'bounce 4 of 5 is taken')
    W.runTimers()
    W.before = 6
    local late = W.throw({count = 5})
    late.block()
    untouched(W, late, 'bounce 5 of 5')
    -- only a machine that owns bases takes the hook; a client does not
    local client = machine({server = false})
    client.S.tick()
    assert(client.hook == nil and client.hookTries == 0, 'a client never installs the hook')
    -- bounded retries
    local flaky = machine({hookFails = 3})
    flaky.addBase(1); flaky.S.serve()
    for _ = 1, 3 do flaky.S.tick() end
    assert(flaky.hook == nil and flaky.hookTries == 3)
    flaky.S.tick()
    assert(flaky.hook and flaky.hookTries == 4 and #flaky.logs >= 1, 'the fourth try works')
    flaky.S.tick()
    assert(flaky.hookTries == 4, 'installed once')
    local hopeless = machine({hookFails = 100})
    hopeless.addBase(1); hopeless.S.serve()
    for _ = 1, 20 do hopeless.S.tick() end
    assert(hopeless.hookTries == 6 and hopeless.hook == nil, 'six tries, then no more')
    -- the world settles first: nothing is loaded or hooked in the first 10 s after this machine's Palboxes are found
    local slow = machine({settle = 10})
    slow.now = 100
    slow.addBase(1); slow.S.serve()
    slow.now = 105; slow.S.tick()
    assert(slow.hookTries == 0, 'not hooked 5 s after the bases appear')
    slow.now = 110; slow.S.tick()
    assert(slow.hook and slow.hookTries == 1, 'hooked once the world has been up 10 s')
    assert(table.concat(slow.logs, '\n'):find('this machine owns bases', 1, true))
    print('PASS: the bounce limit is the game\'s plus one; the hook goes in on a server only, a few tries')
end

-- Records: serve ---------------------------------------------------------------------------------------------------
do
    local W = world()
    local S = W.S
    local key2, palbox2, base2 = W.addBase(2)
    local key3, palbox3 = W.addBase(3, false)
    S.set(W.key, 6); S.set(key2, 9); S.set(key3, 4)
    S.serve()
    assert(#W.palbox.components == 1 and W.palbox.components[1].RelativeLocation.X == 6, 'a swapped base carries its record')
    assert(palbox2.components[1].RelativeLocation.X == 9)
    assert(#palbox3.components == 0, 'a Palbox that does not replicate yet is left for the next 5 s')
    S.serve()
    assert(#W.palbox.components == 1 and W.attached == 2, 'created once, then left alone')
    S.set(W.key, 7)
    S.serve()
    assert(W.palbox.components[1].RelativeLocation.X == 7 and W.attached == 2, 'moved in place')
    S.set(W.key, 0)
    S.serve()
    assert(W.palbox.components[1].alive and W.palbox.components[1].RelativeLocation.X == 0 and W.attached == 2,
        'the game\'s own sphere again: the record stays, X = 0')
    W.removeBase(base2, palbox2, key2)
    S.serve()
    assert(palbox2.components[1].alive == false, 'a base that is gone loses its record')
    -- an extra copy is destroyed, the first kept
    S.set(W.key, 6)
    local function copy(name)
        return obj(name, {RelativeLocation = {X = 3, Y = 0, Z = 13000002}, GetClass = function() return SCENE end,
            K2_DestroyComponent = function(self) self.alive = false end, K2_SetRelativeLocation = function(self, v) self.RelativeLocation = v end})
    end
    local first, second = copy('first'), copy('second')
    W.palbox.components = {first, second}
    for k in pairs(S.boards) do S.boards[k] = nil end
    S.serve()
    assert(first.alive and not second.alive and first.RelativeLocation.X == 6, 'one record stays, the extra is destroyed')
    -- switched off: every record goes
    W.config.resetToVanilla = true
    S.serve()
    local live = 0
    for _, c in ipairs(W.palbox.components) do if c.alive then live = live + 1 end end
    assert(live == 0, 'resetToVanilla: no record')
    -- a client owns no base: serve does nothing
    local client = machine({server = false})
    client.E.objects.all = function() return {} end
    client.S.serve()
    print('PASS: serve writes and moves the record of every base this machine owns (X = 0 for the game\'s own), and removes them with the switch')
end

-- 5. The kind chain -----------------------------------------------------------------------------------------------
do
    local S = machine().S
    local function name(n) return function() return {GetFName = function() return {ToString = function() return n end} end} end end
    local function ball(weapon, class, extra)
        local b = obj('b', {GetClass = name(class or 'BP_Something_C'), OwnerStaticItemId = {ToString = function() return 'PalSphere_Legend' end}})
        function b:GetOwner() return weapon end
        for k, v in pairs(extra or {}) do b[k] = v end
        return b
    end
    local function text(v) return {ToString = function() return v end} end
    local function boom() error('unreadable') end
    local function weapon(t)
        local w = obj('w', {GetClass = name(t.class or 'BP_Rifle_C')})
        if t.item then w.ownItemID = {StaticId = text(t.item)} end
        if t.bullet then w.BulletItemName = text(t.bullet) end
        if t.last then w.LastReloadedBulletItemId = text(t.last) end
        return w
    end
    local id, from = S.kindOfBall(ball(weapon({item = 'PalSphere_Mega', bullet = 'PalSphere_Giga', last = 'PalSphere_Tera'})))
    assert(id == 'PalSphere_Mega' and from == 'the weapon\'s item')
    id, from = S.kindOfBall(ball(weapon({item = 'None', bullet = 'PalSphere_Giga', last = 'PalSphere_Tera'})))
    assert(id == 'PalSphere_Giga' and from == 'the weapon\'s bullet', 'then the weapon\'s bullet')
    id, from = S.kindOfBall(ball(weapon({bullet = 'None', last = 'PalSphere_Tera'})))
    assert(id == 'PalSphere_Tera' and from == 'the weapon\'s last bullet', 'then its last reloaded bullet')
    local w = weapon({class = 'BP_PalSphere_Ultimate_C'})
    w.ownItemID = setmetatable({}, {__index = boom})
    id, from = S.kindOfBall(ball(w))
    assert(id == 'PalSphere_Ultimate' and from == 'the weapon\'s class', 'then the weapon\'s class name (an unreadable item is skipped)')
    id = S.kindOfBall(ball(weapon({class = 'BP_PalSphere_Ancient1_C'})))
    assert(id == 'PalSphere_Ancient_1', 'Ancient1 is the item Ancient_1')
    id = S.kindOfBall(ball(weapon({class = 'BP_PalSphere_Ancient2_C'})))
    assert(id == 'PalSphere_Ancient_2')
    id = S.kindOfBall(ball(weapon({}), 'BP_PalSphere_ThrowObject_Exotic_C'))
    assert(id == 'PalSphere_Exotic', 'then the ball\'s own class name')
    id, from = S.kindOfBall(ball(nil, 'BP_PalSphere_ThrowObject_C'))
    assert(id == 'PalSphere' and from == 'the sphere\'s class', 'no weapon: the ball\'s class; the plain sphere')
    id, from = S.kindOfBall(ball(weapon({item = 'PalSphere_Robbery', bullet = 'PalSphere_Giga', class = 'BP_PalSphere_Mega_C'}), 'BP_PalSphere_ThrowObject_Tera_C'))
    assert(id == nil and from:find('PalSphere_Robbery', 1, true), 'a sphere the mod does not show ends the search: no later source turns it into another')
    id, from = S.kindOfBall(ball(weapon({item = 'None', bullet = 'PalSphere_Debug', class = 'BP_PalSphere_Mega_C'})))
    assert(id == nil and from:find('PalSphere_Debug', 1, true), 'Debug too, and what was tried is said')
    id = S.kindOfBall(ball(weapon({item = 'SphereLauncher', bullet = 'PalSphere_Giga'})))
    assert(id == 'PalSphere_Giga', 'a weapon that is not a sphere: its bullet is read')
    id, from = S.kindOfBall(ball(nil, 'BP_Other_C'))
    assert(id == nil and from:find('no weapon', 1, true), 'nothing found')
    -- the ball\'s own item (None on a dedicated server) is never read
    id = S.kindOfBall(ball(weapon({}), 'BP_Other_C', {OwnerStaticItemId = text('PalSphere_Legend')}))
    assert(id == nil, 'OwnerStaticItemId is not a source')
    print('PASS: the sphere\'s kind is read from the weapon\'s item, bullet, last bullet and class, then the ball\'s class')
end

-- 6. A client's Palbox on fakes -------------------------------------------------------------------------------------
-- One Palbox with its PalSphereLight. kind = the record's X at the start (nil: no record component yet).
local REST = {Z = 30.0, Yaw = 45.0}
local DOCK_AT = {X = 111.0, Y = 222.0, Z = 333.0}
local function dockWorld(kind, opts)
    local D = {now = 1000, assets = {}, calls = {}, realTime = os.time, spawns = {}, fxLoads = {}}
    local W = machine(opts or {})
    D.W, D.S, D.E = W, W.S, W.E
    os.time = function() return D.now end
    LoadAsset = function(path)
        -- the effect's systems are kept apart: the dress order below is about the look only
        if path:find('/Effect/', 1, true) then D.fxLoads[#D.fxLoads + 1] = path else D.calls[#D.calls + 1] = 'load ' .. path:match('[^/]+$') end
        if D.missing and path:find(D.missing, 1, true) then return nil end
        D.assets[path] = D.assets[path] or obj(path)
        return D.assets[path]
    end
    -- The Niagara library: found by name (never loaded), it spawns a system at a place and gives back a component.
    W.assets = {}
    D.library = obj('NiagaraFunctionLibrary ' .. D.S.NIAGARA)
    W.assets[D.S.NIAGARA] = D.library
    function D.library:SpawnSystemAtLocation(...)
        if D.spawnFails then error('spawn failed') end
        D.spawns[#D.spawns + 1] = {...}
        return obj('NiagaraComponent')
    end
    local game = {mesh = obj('StaticMesh /Game/Pal/Model/Other/PalSphereLight/PalSphereLight.PalSphereLight'), mid = obj('MID')}
    D.game = game
    local c = obj('light', {RelativeLocation = {X = 10.0, Y = 20.0, Z = REST.Z}, RelativeRotation = {Pitch = 0.0, Yaw = REST.Yaw, Roll = 0.0},
        scale = 2.5, moves = 0, mesh = game.mesh, slots = {[0] = game.mid}})
    local calls = D.calls
    function c:SetMobility(m) calls[#calls + 1] = 'mobility ' .. m end
    function c:SetStaticMesh(m) self.mesh = m; calls[#calls + 1] = 'mesh ' .. m:GetFullName():match('[^/]+$') end
    function c:GetStaticMesh() return self.mesh end
    function c:SetRelativeScale3D(v)
        assert(v.X == v.Y and v.Y == v.Z); self.scale = v.X
        calls[#calls + 1] = string.format('scale %.3f', v.X)
    end
    function c:K2_GetComponentLocation() return DOCK_AT end
    function c:K2_SetRelativeLocation() c.moves = c.moves + 1 end
    function c:K2_SetRelativeRotation() c.moves = c.moves + 1 end
    function c:SetMaterial(slot, m) self.slots[slot] = m; calls[#calls + 1] = 'material ' .. slot .. ' ' .. m:GetFullName():match('[^/]+$') end
    function c:GetMaterial(slot) return self.slots[slot] end
    function c:CreateDynamicMaterialInstance(slot, parent, name)
        calls[#calls + 1] = 'dynamic ' .. slot .. ' ' .. parent:GetFullName():match('[^/]+$') .. ' ' .. name.name
        self.slots[slot] = obj('newMID')
    end
    D.c = c
    D.palbox = obj('palbox', {PalSphereLight = c, components = {}})
    function D.palbox:K2_GetComponentsByClass()
        local out = {}
        for i, comp in ipairs(self.components) do out[i] = {get = function() return comp end} end
        return out
    end
    D.record = obj('record', {RelativeLocation = {X = kind or 0, Y = 0, Z = D.S.RECORD}, GetClass = function() return SCENE end})
    if kind then D.palbox.components = {D.record} end
    D.E.objects.all = function(name) if name == 'BP_BuildObject_PalBoxV2_C' then return {D.palbox}, {'palbox'} end return {} end
    function D.reset() calls = {}; D.calls = calls end
    function D.run() D.reset(); D.S.dressPass(); return table.concat(calls, ' | ') end
    function D.set(x) D.record.RelativeLocation = {X = x, Y = 0, Z = D.S.RECORD} end
    -- the name of the system a spawn was given, from its path
    function D.system(i) return D.spawns[i][2]:GetFullName():match('[^/.]+$') end
    function D.close() os.time = D.realTime; LoadAsset = nil end
    return D
end
local function noLoop(W, why) assert(#W.loopCalls == 0, 'no loop of its own: ' .. why) end

-- No animation in the source, and no loop but the ones main.lua starts.
do
    local f = assert(io.open(root .. 'src/dock_sphere.lua', 'r'))
    local text = f:read('a'); f:close()
    assert(not text:find('LoopInGameThreadWithDelay', 1, true) and not text:find('CancelDelayedAction', 1, true), 'the 16 ms loop is gone')
    assert(not text:find('ANIM', 1, true) and not text:find('startAnimation', 1, true), 'the animation is gone')
    print('PASS: the docking animation and its 16 ms loops are gone from the source')
end

-- dressPass: first sight, the game's own look back, a look not loaded yet, the switch.
do
    local d = dockWorld(nil)
    local S, W, c = d.S, d.W, d.c
    local function run() return d.run() end
    -- no record yet: a Palbox never dressed is left alone
    assert(run() == '', 'no record, nothing dressed')
    d.palbox.components = {d.record}
    d.set(6)
    assert(run() == '', 'a Palbox without a record is looked at again every 5 s, not every second')
    d.now = d.now + 5
    local first = run()
    assert(first:find('mobility 2 | mesh SM_Orb_x500.SM_Orb_x500 | scale 0.501 | material 0 MI_PalSphere_Gold.MI_PalSphere_Gold | material 1 MI_LegendPalSphere_Crystal.MI_LegendPalSphere_Crystal$'),
        first)
    assert(c.slots[0]:GetFullName():find('MI_PalSphere_Gold', 1, true) and c.slots[1]:GetFullName():find('MI_LegendPalSphere_Crystal', 1, true))
    assert(table.concat(W.logs, '\n'):find('a Palbox now shows PalSphere_Legend', 1, true))
    assert(#d.spawns == 0 and c.moves == 0 and select(2, next(S.dressed)).seen == 6, 'the first sight of a Palbox is dressed with no effect')
    assert(run() == '', 'dressed once: nothing again while the mesh stays')
    -- the game puts its own mesh back (a hover in dismantle mode): dressed again, without losing the game\'s own to give back
    c.mesh = d.game.mesh
    assert(run():find('mobility 2 | mesh SM_Orb_x500', 1, true), 'dressed again')
    -- the game puts its own materials back on the orb mesh (hover, damage, paint): dressed again
    c.slots[0] = d.game.mid
    local mats = run()
    assert(mats:find('material 0 MI_PalSphere_Gold', 1, true) and mats:find('material 1 MI_LegendPalSphere_Crystal', 1, true), 'dressed again: slot 0 was the game\'s')
    assert(run() == '', 'and left alone again')
    c.slots[1] = d.game.mid
    assert(run():find('material 1 MI_LegendPalSphere_Crystal', 1, true), 'dressed again: slot 1 was the game\'s')
    assert(run() == '')
    assert(#d.spawns == 0 and c.moves == 0, 'a repair is not a docking: no effect')
    -- the game's own material kept to give back is still the first one, not the dressed shell
    assert(select(2, next(S.dressed)).dockMid == d.game.mid, 'the game\'s own material is still kept')
    -- a different kind is a docking: dressPass swaps it at once when the watcher has not, and plays the effect once
    d.set(9)
    local ancient = run()
    assert(ancient:find('mesh SM_Orb_x500.SM_Orb_x500 | scale 0.501 | material 0 MI_PalSphere_Gold_Ancient.MI_PalSphere_Gold_Ancient | material 1 MI_UltimatePalSphere_Crystal1.MI_UltimatePalSphere_Crystal1', 1, true), ancient)
    assert(#d.spawns == 1, 'a change seen by dressPass: one effect')
    assert(run() == '' and #d.spawns == 1, 'and once it is dressed, nothing is left to dress or play')
    -- the record is not a sphere any more (kind 0, damaged, or the server stopped writing it): the game\'s own comes back
    d.set(0)
    local back = run()
    assert(back:find('mesh PalSphereLight.PalSphereLight | scale 2.500 | material 0 MID', 1, true), back)
    assert(c.slots[0] == d.game.mid, 'the game\'s own dynamic material is back in slot 0, for the base colour to paint')
    assert(#d.spawns == 2, 'the game\'s own sphere docks with the effect too')
    assert(c.scale == 2.5 and run() == '' and #d.spawns == 2, 'restored once')
    -- a missing look: the Palbox is not touched and no effect plays; dressPass dresses it next second, with the effect, once
    d.missing = 'MI_ExoticPalSphere_Crystal'
    d.set(8)
    run()
    assert(c.mesh == d.game.mesh and c.scale == 2.5 and #d.spawns == 2, 'one look missing: the Palbox is not touched, no effect yet')
    run()
    assert(c.mesh == d.game.mesh and #d.spawns == 2, 'still missing: still nothing')
    d.missing = nil
    assert(run():find('MI_ExoticPalSphere_Crystal', 1, true) and c.scale == S.ORB_SCALE, 'tried again the next second')
    assert(#d.spawns == 3, 'the effect plays when the swap happens, once')
    assert(run() == '' and #d.spawns == 3)
    -- the switch off on this machine: the game's own comes back; the material is made again when the saved one is gone
    W.config.dockSpheres = false
    d.game.mid.alive = false
    local off = run()
    assert(off:find('mesh PalSphereLight.PalSphereLight | scale 2.500 | load MI_PalProp_PalSphereLight.MI_PalProp_PalSphereLight | dynamic 0 MI_PalProp_PalSphereLight.MI_PalProp_PalSphereLight None', 1, true), off)
    W.config.dockSpheres = nil
    run()
    assert(c.mesh:GetFullName():find('SM_Orb_x500', 1, true), 'on again')
    -- the record gone: the search is skipped inside 5 s (the dock keeps its look), then the game's sphere comes back
    d.palbox.components = {}
    d.record.alive = false
    local before = #d.spawns
    assert(run() == '' and #d.spawns == before, 'a record that cannot be searched for yet changes nothing')
    d.now = d.now + 10
    run()
    assert(c.mesh == d.game.mesh, 'a record that is gone puts the game\'s sphere back')
    noLoop(W, 'dressPass')
    d.close()
    print('PASS: the dock is dressed in order (mobility, mesh, scale, slot 0, slot 1), restored with the game\'s own material; an effect only for a docking, once')
end

-- A dedicated server dresses nothing, watches nothing and spawns nothing.
do
    local D2 = dockWorld(6, {dedicated = true})
    D2.run()
    D2.set(9)
    D2.S.watch()
    D2.run()
    assert(#D2.calls == 0 and #D2.spawns == 0 and D2.c.moves == 0 and #D2.W.loopCalls == 0, 'a dedicated server draws nothing')
    D2.close()
    local U2 = dockWorld(6, {dedicated = 'unknown'})
    U2.run()
    U2.set(9)
    U2.S.watch()
    U2.run()
    assert(#U2.calls == 0 and #U2.spawns == 0 and U2.c.moves == 0 and #U2.W.loopCalls == 0, 'an answer not known yet draws nothing')
    U2.close()
    print('PASS: a dedicated server draws no dock and spawns no effect')
end

-- 7. The docking: the swap at once, the chosen effect once -------------------------------------------------------------
do
    local d = dockWorld(6)
    local S, W, c = d.S, d.W, d.c
    S.watch()
    assert(#d.spawns == 0, 'the watcher knows no Palbox before dressPass has seen one')
    d.run()
    assert(#d.spawns == 0 and c.moves == 0 and c.scale == S.ORB_SCALE, 'first sight: dressed, no effect')
    S.watch()
    assert(#d.spawns == 0, 'a record that has not changed plays nothing')
    -- the watcher sees the change within one call and swaps at once, spawning the default effect at the dock's place
    d.reset()
    d.set(9)
    S.watch()
    assert(c.slots[1]:GetFullName():find('MI_UltimatePalSphere_Crystal1', 1, true) and c.scale == S.ORB_SCALE, 'swapped at once, in one call')
    assert(#d.spawns == 1, 'one change, one effect')
    local s = d.spawns[1]
    assert(s[1] == d.palbox, 'the Palbox is the world context')
    assert(d.system(1) == 'NS_PalCatch_Success', 'the default is the capture-success effect: ' .. d.system(1))
    assert(s[2] == d.assets[S.EFFECTS.catch], 'the system')
    assert(s[3] == DOCK_AT, 'at the dock sphere\'s place in the world')
    assert(s[4].Pitch == 0 and s[4].Yaw == 0 and s[4].Roll == 0, 'no rotation')
    assert(s[5].X == 1.0 and s[5].Y == 1.0 and s[5].Z == 1.0 and S.EFFECT_SCALE == 1.0, 'scale 1')
    assert(s[6] == true and s[7] == true and s[8] == 0 and s[9] == false, 'the proven call: auto destroy, auto activate, pooling none, no precull')
    S.watch(); S.watch(); d.run()
    assert(#d.spawns == 1, 'the same change is not played again')
    assert(c.moves == 0, 'the dock never moves or sizes up and down')
    -- the game's own sphere again
    d.set(0)
    S.watch()
    assert(c.mesh == d.game.mesh and c.scale == 2.5 and #d.spawns == 2, 'back to the game\'s own: a click and an effect')
    -- each docking reads the choice again
    for _, case in ipairs({{'close', 'NS_PalCatch_Close'}, {'sparkles', 'NS_BuildObject_Complete'}, {'catch', 'NS_PalCatch_Success'}}) do
        W.config.dockEffect = case[1]
        d.set(3); S.watch()
        local n = #d.spawns
        assert(d.system(n) == case[2], case[1] .. ' plays ' .. case[2] .. ': ' .. d.system(n))
        d.set(0); S.watch()
        assert(#d.spawns == n + 1)
    end
    -- off plays nothing, and the swap still happens
    W.config.dockEffect = 'off'
    local n = #d.spawns
    d.set(4); S.watch()
    assert(#d.spawns == n and c.slots[1]:GetFullName():find('MI_TeraPalSphere_Crystal', 1, true), 'off: swapped, no effect')
    -- absent or unknown or not a string means catch
    for _, v in ipairs({'nope', 7, true, ''}) do
        W.config.dockEffect = v
        d.set(5); S.watch(); d.set(0); S.watch()
        assert(d.system(#d.spawns) == 'NS_PalCatch_Success', 'unknown ' .. tostring(v) .. ' plays catch')
    end
    W.config.dockEffect = nil
    -- a failing spawn: still swapped, logged once
    d.spawnFails = true
    local logs = #W.logs
    d.set(2); S.watch()
    assert(c.slots[1]:GetFullName():find('MI_MegaPalSphere_Crystal', 1, true), 'the swap never depends on the effect')
    d.set(0); S.watch(); d.set(2); S.watch()
    assert(c.slots[1]:GetFullName():find('MI_MegaPalSphere_Crystal', 1, true))
    local failed = 0
    for i = logs + 1, #W.logs do if W.logs[i]:find('effect failed', 1, true) then failed = failed + 1 end end
    assert(failed == 1, 'the failure is logged once: ' .. failed)
    d.spawnFails = nil
    -- no library: no effect, logged once, and the swap still holds. The cached handle is made invalid too: watch() would
    -- otherwise keep using it, and the missing-library path would never run.
    d.library.alive = false
    W.assets[S.NIAGARA] = nil
    local n2, logs2 = #d.spawns, #W.logs
    d.set(2); S.watch()
    assert(c.slots[1]:GetFullName():find('MI_MegaPalSphere_Crystal', 1, true), 'no library: the swap holds')
    d.set(0); S.watch(); d.set(2); S.watch()
    assert(#d.spawns == n2, 'no library: no effect played')
    local missed = 0
    for i = logs2 + 1, #W.logs do if W.logs[i]:find('effect is not loaded; none played', 1, true) then missed = missed + 1 end end
    assert(missed == 1, 'no library: logged once: ' .. missed)
    d.library.alive = true
    W.assets[S.NIAGARA] = d.library
    d.set(0); S.watch()
    d.close()
    noLoop(W, 'watch')
    print('PASS: a change seen by watch() swaps at once and spawns the chosen system once at the dock; off, unknown, failing')
end

-- The look is not loaded when the watcher sees the change: dressPass swaps it later, and the effect plays then, once.
do
    local d = dockWorld(6)
    local S, W, c = d.S, d.W, d.c
    d.run()
    d.missing = 'MI_UltimatePalSphere_Crystal1'
    d.set(9)
    S.watch()
    assert(c.slots[1]:GetFullName():find('Legend', 1, true) and #d.spawns == 0, 'the swap failed: nothing changed, no effect yet')
    S.watch()
    assert(#d.spawns == 0)
    d.missing = nil
    d.run()
    assert(c.slots[1]:GetFullName():find('MI_UltimatePalSphere_Crystal1', 1, true) and #d.spawns == 1, 'dressPass swapped it; the effect plays now')
    d.run(); S.watch()
    assert(#d.spawns == 1, 'once')
    -- the chosen system was loaded by dressPass (a timer), ahead of the docking, and by name only once
    assert(d.assets[S.EFFECTS.catch] and #d.fxLoads == 1, 'loaded once: ' .. #d.fxLoads)
    d.close()
    print('PASS: a swap left to dressPass plays its effect when it happens, once')
end

-- A first sight spawns nothing, however late the record or the Palbox comes.
do
    local d = dockWorld(nil)
    local S, W, c = d.S, d.W, d.c
    d.run()
    d.palbox.components = {d.record}
    d.set(6)
    d.now = d.now + 5
    d.run()
    assert(#d.spawns == 0 and c.moves == 0 and select(2, next(S.dressed)).seen == 6, 'a record that arrives late is a first sight')
    S.watch()
    assert(#d.spawns == 0)
    -- the Palbox streams out and in again
    local out = d.E.objects.all
    d.E.objects.all = function() return {}, {} end
    S.dressPass()
    d.E.objects.all = out
    d.set(9)
    d.run()
    assert(#d.spawns == 0 and select(2, next(S.dressed)).seen == 9 and c.slots[1]:GetFullName():find('Crystal1', 1, true), 'a stream-in is dressed at once, no effect')
    -- a new world: everything known is forgotten, the next sight is a first one
    S.watch()
    S.forget()
    -- (the new world's component is a fresh one: the game's own look)
    c.scale, c.mesh, c.slots = 2.5, d.game.mesh, {[0] = d.game.mid}
    d.set(3)
    d.run()
    assert(#d.spawns == 0 and c.slots[1]:GetFullName():find('MI_GigaPalSphere_Crystal', 1, true), 'a new world is a first sight')
    -- the switch off on this machine is a change like another
    d.W.config.resetToVanilla = true
    S.watch()
    assert(c.mesh == d.game.mesh and #d.spawns == 1, 'switched off: the game\'s own sphere docks with the effect')
    d.W.config.resetToVanilla = nil
    noLoop(W, 'first sight')
    d.close()
    print('PASS: a Palbox seen for the first time is dressed with no effect')
end

-- (14 Dec, perf audit) A Palbox coming into view: a dress that loads its look is one of the 1 s pass's first-sight steps
-- (src/util.lua budget), as is the effect's load; a dock already set up is dressed at once, whatever the budget.
do
    local d = dockWorld(6)
    local S, c = d.S, d.c
    local B = d.E.util.budget()
    local function pass(taken)
        d.reset(); d.fxLoads = {}
        B.pass()
        if taken then assert(B.take('glyph', 'another Palbox'), 'another step had the turn') end
        S.dressPass(nil, B)
        B.close()
        return table.concat(d.calls, ' | ')
    end
    assert(pass() == '' and #d.fxLoads == 1, 'the first pass: the effect\'s load is its one step, the dock waits')
    assert(c.mesh == d.game.mesh, 'the dock is not touched yet')
    local first = pass()
    assert(#d.fxLoads == 0 and first:find('^load SM_Orb_x500.SM_Orb_x500 | load MI_PalSphere_Gold.MI_PalSphere_Gold | load MI_LegendPalSphere_Crystal.MI_LegendPalSphere_Crystal | mobility 2 | mesh SM_Orb_x500'), first)
    assert(#d.spawns == 0, 'a first sight, no effect')
    -- set up: the game puts its own mesh back, the step of the pass taken by another: dressed again at once (its look is in)
    c.mesh = d.game.mesh
    assert(pass(true):find('mesh SM_Orb_x500', 1, true), 'a set-up dock is dressed again at once')
    -- a docking to a look not loaded yet, seen by the pass: swapped at once with its loads, the budget spent or not
    d.set(9)
    local dock = pass(true)
    assert(dock:find('load MI_PalSphere_Gold_Ancient', 1, true) and dock:find('material 1 MI_UltimatePalSphere_Crystal1', 1, true) and #d.spawns == 1, dock)
    -- a new world: the next sight is a first one again; another step holding the turn, it waits a second
    S.forget()
    c.scale, c.mesh, c.slots = 2.5, d.game.mesh, {[0] = d.game.mid}
    d.set(3)
    B.pass(); assert(B.take('glyph', 'Y') and not B.take('colour', 'X')); B.close()   -- X refused: the next turn is X's
    assert(pass() == '', 'the turn of another step: the dock waits')
    assert(c.mesh == d.game.mesh)
    assert(pass():find('MI_GigaPalSphere_Crystal', 1, true), 'its turn: dressed')
    -- without a budget (a caller other than main.lua's pass): dressed at once, as before
    S.forget()
    c.scale, c.mesh, c.slots = 2.5, d.game.mesh, {[0] = d.game.mid}
    d.set(4)
    assert(d.run():find('MI_TeraPalSphere_Crystal', 1, true), 'no budget: at once')
    d.close()
    print('PASS: a first-sight dress that loads its look waits for the pass\'s one step; a set-up dock and a docking do not')
end
