-- Dock sphere (PK, 2026-12-12: "throwing a ball on the palbox and it replace the current ball"). A guild member throws a
-- Pal sphere at their own base's Palbox; the server uses the ball up and remembers which sphere that was; every client
-- then shows that sphere in the Palbox's dock instead of the game's own PalSphereLight.
--  * Server: one hook on PalBullet:OnBlock. A ball that hits a Palbox of this machine, at a bounce the game has not ended,
--    of a kind in SPHERES, thrown by a member of the base's guild, is destroyed a moment later (never inside the hook) and
--    the kind is kept in dock-sphere.txt (never in the save) and written on one hidden replicated component of the Palbox:
--    RelativeLocation {X = kind, Y = 0, Z = RECORD}. Any other throw is left alone and flies on as in the game.
--    Every owned base's Palbox carries the record from the start (X = 0 until a throw: the game's own sphere), so a client
--    knows the component from load and sees a change the moment it is written.
--  * Every machine but a dedicated server: reads that record and dresses the dock's mesh (the game's one mesh for all ten
--    spheres, its two materials); no record, or the switch off, puts the game's own dock sphere back. A change of the
--    record seen on a Palbox already known (S.watch, every 100 ms) swaps the dock at once and plays one game effect there,
--    the one the player picked (dockEffect in config.lua); the first sight of a Palbox is dressed at once with none.
-- Its own record and its own file, so src/colors.lua's record (Z 13 000 001, base-look.txt) is not touched, and an older
-- build never reads this one (tests/test_dock_sphere.lua).
return function(E)
    local S = {}
    local RECORD = 13000002        -- no decoder of an older build reads this Z (src/preview.lua, src/stand.lua, src/colors.lua)
    -- The docking effect (PK, 2026-12-12 14:16: "once reached the dock, it has an effect like a poof or sparkle"; 14:19: "dont
    -- make it size up and size down, just a click is nice"; 14:20: "make them configurable by the player in settings, id pick
    -- the first one by default, the one where you finish catching a pal"). The swap is a click; the effect plays once on it.
    -- Game Niagara systems, all three seen in the test copy at the dock. dockEffect in config.lua picks one, on each machine:
    -- a display choice, never a server rule. Absent or unknown means 'catch', PK's default; 'off' plays nothing.
    local EFFECTS = {
        catch = '/Game/Pal/Effect/Common/PalCatch/NS_PalCatch_Success.NS_PalCatch_Success',      -- the capture-success effect
        close = '/Game/Pal/Effect/Common/PalCatch/NS_PalCatch_Close.NS_PalCatch_Close',
        sparkles = '/Game/Pal/Effect/Common/CraftFin/NS_BuildObject_Complete.NS_BuildObject_Complete',
    }
    local EFFECT_DEFAULT = 'catch'
    local EFFECT_SCALE = 1.0       -- what PK saw and picked
    local NIAGARA = '/Script/Niagara.Default__NiagaraFunctionLibrary'
    local STATE = (E.root or '') .. 'dock-sphere.txt'
    local fs = E.fs or {open = io.open, rename = os.rename, remove = os.remove}
    local BALL = '/Game/Pal/Blueprint/Weapon/Bullet/NewPalSPhere/BP_ThrowCaptureObjectBase.BP_ThrowCaptureObjectBase_C'
    local HOOK = '/Script/Pal.PalBullet:OnBlock'
    local DELAY_MS = 16            -- the destroy waits this long: the ball's Blueprint is still running when OnBlock returns
    -- Nothing is loaded or hooked until this machine's bases have been up this many seconds: in the test copy (12 Dec) a
    -- world load once hung at "Now Loading" with the first build, which decided its role and loaded the ball class then.
    local SETTLE = E.dockSettle or 10
    local clock = E.clock or os.time

    -- Looks: all ten legal spheres are one mesh in two materials (item visuals of Pak of Two's 6 Dec table dump). The order
    -- is sent over the network as X and written in no file (the file keeps the item id): append only once released.
    local ORB = '/Game/Pal/Blueprint/Item/VisualModel/Base/SM_Orb_x500.SM_Orb_x500'
    local MAT = '/Game/Pal/Model/Weapon/PalSphere/PalSphere_001/Material/'
    local function mi(n) return MAT .. n .. '.' .. n end
    local GOLD = mi('MI_PalSphere_Gold')
    local SPHERES = {
        {id = 'PalSphere', shell = GOLD, crystal = mi('MI_PalSphere_Crystal')},
        {id = 'PalSphere_Mega', shell = GOLD, crystal = mi('MI_MegaPalSphere_Crystal')},
        {id = 'PalSphere_Giga', shell = GOLD, crystal = mi('MI_GigaPalSphere_Crystal')},
        {id = 'PalSphere_Tera', shell = GOLD, crystal = mi('MI_TeraPalSphere_Crystal')},
        {id = 'PalSphere_Master', shell = GOLD, crystal = mi('MI_MasterPalSphere_Crystal')},
        {id = 'PalSphere_Legend', shell = GOLD, crystal = mi('MI_LegendPalSphere_Crystal')},
        {id = 'PalSphere_Ultimate', shell = GOLD, crystal = mi('MI_UltimatePalSphere_Crystal')},
        {id = 'PalSphere_Exotic', shell = GOLD, crystal = mi('MI_ExoticPalSphere_Crystal')},
        {id = 'PalSphere_Ancient_1', shell = mi('MI_PalSphere_Gold_Ancient'), crystal = mi('MI_UltimatePalSphere_Crystal1')},
        {id = 'PalSphere_Ancient_2', shell = mi('MI_PalSphere_Gold_Ancient_2'), crystal = mi('MI_UltimatePalSphere_Crystal1_2')},
    }
    -- The game's own dock sphere, and the size that makes the orb as big (ratio of the two meshes' bounds radii).
    local DOCK = {mesh = '/Game/Pal/Model/Other/PalSphereLight/PalSphereLight.PalSphereLight', scale = 2.5,
        parent = '/Game/Pal/Model/Other/PalSphereLight/MI_PalProp_PalSphereLight.MI_PalProp_PalSphereLight'}
    local ORB_SCALE = DOCK.scale * 5.072517 / 25.302132
    local KIND = {}
    for i, s in ipairs(SPHERES) do KIND[s.id] = i end
    S.SPHERES, S.RECORD, S.ORB, S.ORB_SCALE, S.DOCK = SPHERES, RECORD, ORB, ORB_SCALE, DOCK
    S.EFFECTS, S.EFFECT_SCALE, S.NIAGARA = EFFECTS, EFFECT_SCALE, NIAGARA

    local function read(fn)
        local ok, value = pcall(fn)
        if ok then return value end
    end
    local function int(v) return type(v) == 'number' and math.tointeger(v) or nil end
    local function guid(g) return table.concat({g.A, g.B, g.C, g.D}, ':') end
    local said = {}
    local function once(key, message)
        if not said[key] then said[key] = true; E.log(message) end
    end
    local function enabled() return E.config.dockSpheres ~= false and not E.config.resetToVanilla end
    S.enabled = enabled

    -- The record ----------------------------------------------------------------------------------------
    function S.record(kind) return {X = kind, Y = 0, Z = RECORD} end
    -- The sphere kind (1..#SPHERES) a location tells; nil for any other location, which means the game's own sphere.
    function S.readSphere(at)
        if type(at) ~= 'table' and type(at) ~= 'userdata' then return end
        local x, y, z = int(read(function() return at.X end)), int(read(function() return at.Y end)), int(read(function() return at.Z end))
        if z ~= RECORD or y ~= 0 or not x or x < 1 or x > #SPHERES then return end
        return x
    end

    -- Server state ----------------------------------------------------------------------------------------
    local chosen, dirty = {}, false   -- base key -> kind (1..#SPHERES); the game's own sphere is not written
    function S.load()
        local file = fs.open(STATE, 'r') or fs.open(STATE .. '.bak', 'r')
        if not file then return end
        for line in file:lines() do
            local key, id = line:match('^sphere ([%-%d:]+) (PalSphere[%w_]*)$')
            if key and KIND[id] then chosen[key] = KIND[id] end
        end
        file:close()
    end
    -- The item id is written, not its place in the list, so the file does not depend on the table's order.
    function S.save()
        if not dirty then return true end
        local lines = {'; Growing Grounds: the sphere each base\'s Palbox shows (dock spheres). Keep while the mod runs.'}
        local keys = {}
        for key in pairs(chosen) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do lines[#lines + 1] = 'sphere ' .. key .. ' ' .. SPHERES[chosen[key]].id end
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
    function S.kindOf(key) return chosen[key] or 0 end
    -- true, changed; false when it could not be kept (nothing changed then).
    function S.set(key, kind)
        local prior = chosen[key]
        local value = kind ~= 0 and kind or nil
        if prior == value then return true, false end
        chosen[key] = value
        dirty = true
        if S.save() then return true, true end
        chosen[key] = prior
        return false
    end
    S.chosen = chosen

    -- Server: the bases this machine owns, their records -----------------------------------------------------
    local function ownBases()
        local out = {}
        for _, base in ipairs(E.objects.all('PalBaseCampModel')) do
            if E.valid(base) and read(function() return base:IsAvailable() and not base.bTemporary end) and E.runtime.isAuthority(base) then
                local id = read(function() local g = base:GetId(); return {A = g.A, B = g.B, C = g.C, D = g.D} end)
                if id then out[guid(id)] = base end
            end
        end
        return out
    end
    local boards = {}   -- base key -> {component, path, palbox}
    local SCENE = 'Class /Script/Engine.SceneComponent'
    local function findRecord(palbox)
        local class = E.objects.find('/Script/Engine.SceneComponent')
        if not E.valid(class) then return end
        local found, extra = nil, {}
        for _, item in ipairs(read(function() return palbox:K2_GetComponentsByClass(class) end) or {}) do
            local c = read(function() return item:get() end)
            if E.valid(c) and read(function() return c:GetClass():GetFullName() end) == SCENE
                and read(function() return c.RelativeLocation.Z end) == RECORD then
                if found then extra[#extra + 1] = c else found = c end
            end
        end
        return found, extra
    end
    local function current(board, palbox)
        return board and E.valid(board.component) and read(function() return board.component:GetFullName() end) == board.path
            and E.valid(board.palbox) and read(function() return board.palbox:GetFullName() end) == read(function() return palbox:GetFullName() end)
    end
    -- Make one base's record say {kind}; created once, then moved in place (the same calls as src/colors.lua).
    local function show(key, palbox, kind)
        local want = S.record(kind)
        local board = boards[key]
        local component = current(board, palbox) and board.component or nil
        if not component then
            local extra
            component, extra = findRecord(palbox)
            for _, c in ipairs(extra or {}) do pcall(function() palbox:FlushNetDormancy(); c:K2_DestroyComponent(palbox); palbox:ForceNetUpdate() end) end
        end
        if not component then
            component = E.preview.attach(palbox, want, function(c)
                local at = c.RelativeLocation
                return at and at.X == want.X and at.Y == want.Y and at.Z == want.Z
            end)
        else
            local at = component.RelativeLocation
            if at.X ~= want.X or at.Y ~= want.Y or at.Z ~= want.Z then
                palbox:FlushNetDormancy()
                component:K2_SetRelativeLocation(want, false, {}, true)
                palbox:ForceNetUpdate()
            end
        end
        boards[key] = {component = component, path = component:GetFullName(), palbox = palbox}
    end
    local function hide(key)
        local board = boards[key]
        boards[key] = nil
        if board and current(board, board.palbox) then
            pcall(function() board.palbox:FlushNetDormancy(); board.component:K2_DestroyComponent(board.palbox); board.palbox:ForceNetUpdate() end)
        end
    end
    S.boards = boards

    -- What the hook looks at: Palbox address -> base key, base key -> its guild; rebuilt every 5 s and at each map load.
    local keyByAddress, gidByKey, taken = {}, {}, {}
    local ownedSince = nil   -- when serve() first found this machine's own Palboxes in this world
    -- Every 5 s on the machine that owns bases (dedicated server, host, solo): every base carries its record, X = 0 while it
    -- shows the game's own sphere (so a client has the component from load, and a throw is only a change of X); a base that
    -- is gone loses its record; switched off, nothing is shown.
    function S.serve()
        if not enabled() then
            for key in pairs(boards) do hide(key) end
            keyByAddress, gidByKey, ownedSince = {}, {}, nil
            return
        end
        local own = ownBases()
        if next(own) == nil and next(boards) == nil then keyByAddress, gidByKey, ownedSince = {}, {}, nil; return end   -- a client owns no base
        local palboxes = E.preview.palboxes()
        local addresses, gids, seen = {}, {}, {}
        for key, base in pairs(own) do
            local palbox = palboxes[key]
            if E.valid(palbox) and read(function() return palbox.bReplicates end) then
                seen[key] = true
                local gid = read(function() return guid(base:GetGroupIdBelongTo()) end)
                local address = read(function() return palbox:GetAddress() end)
                if gid and address then addresses[address], gids[key] = key, gid end
                local kind = S.kindOf(key)
                E.guard('dock sphere record', function() show(key, palbox, kind) end)
            end
        end
        for key in pairs(boards) do if not seen[key] then hide(key) end end
        keyByAddress, gidByKey = addresses, gids
        if next(addresses) == nil then ownedSince = nil elseif not ownedSince then ownedSince = clock() end
    end

    -- Server: the throw --------------------------------------------------------------------------------------
    local server, ballHandle, utility, maxBounce, hooked, tries = nil, nil, nil, nil, false, 0
    local function ballClass()
        local h = ballHandle
        if h and E.valid(h.object) and read(function() return h.object:GetFullName() end) == h.path then return h.object end
    end
    local function alive(ball)
        local class = ballClass()
        if not (class and E.valid(ball) and read(function() return ball:IsA(class) end)) then return false end
        local p = read(function() return ball:K2_GetActorLocation() end)
        -- a ball the game has just destroyed still says valid, at (0, 0, 0)
        return p ~= nil and not (p.X == 0 and p.Y == 0 and p.Z == 0)
    end
    local function className(o)
        local name = read(function() return o:GetClass():GetFName():ToString() end)
        return type(name) == 'string' and name or nil
    end
    -- "BP_PalSphere_ThrowObject_Mega_C" and "BP_PalSphere_Mega_C" name the Mega sphere; "..._Ancient1_C" the item
    -- PalSphere_Ancient_1. Only a name the table knows is taken. (Palished's server_spheres.lua, copied: GG never needs it.)
    local function fromClass(name)
        if not name then return end
        local rest = name:match('^BP_PalSphere_ThrowObject(.-)_C$') or name:match('^BP_PalSphere(.-)_C$')
        if not rest then return end
        local as = 'PalSphere' .. rest
        if KIND[as] then return as end
        local spaced = as:gsub('(%a)(%d+)$', '%1_%2')
        if KIND[spaced] then return spaced end
    end
    -- The item id of a thrown sphere and where it was read, or nil and everything that was tried. Never the ball's own
    -- OwnerStaticItemId: it reads None on a dedicated server. The weapon still owns the ball at a bounce the game has not ended.
    local function kindOfBall(ball)
        local tried = {}
        local function try(source, fn)
            local id = read(fn)
            id = id ~= nil and tostring(id) or nil
            tried[#tried + 1] = source .. ' \'' .. tostring(id or '?') .. '\''
            if id and KIND[id] then return id end
            -- a sphere the mod does not show (Robbery, Debug) ends the search: a later source must not turn it into another
            if id and id:match('^PalSphere') then return false end
        end
        local weapon = read(function() return ball:GetOwner() end)
        if E.valid(weapon) then
            for _, c in ipairs({
                {'the weapon\'s item', function() return weapon.ownItemID.StaticId:ToString() end},
                {'the weapon\'s bullet', function() return weapon.BulletItemName:ToString() end},
                {'the weapon\'s last bullet', function() return weapon.LastReloadedBulletItemId:ToString() end},
            }) do
                local id = try(c[1], c[2])
                if id == false then return nil, table.concat(tried, ', ') end
                if id then return id, c[1] end
            end
            local name = className(weapon)
            tried[#tried + 1] = 'the weapon\'s class \'' .. tostring(name) .. '\''
            local id = fromClass(name)
            if id then return id, 'the weapon\'s class' end
        else
            tried[#tried + 1] = 'no weapon'
        end
        local name = className(ball)
        tried[#tried + 1] = 'the sphere\'s class \'' .. tostring(name) .. '\''
        local id = fromClass(name)
        if id then return id, 'the sphere\'s class' end
        return nil, table.concat(tried, ', ')
    end
    S.kindOfBall = kindOfBall
    -- The guild id of whoever threw the ball, or nil. The game's own chain is PalUtility.FindOwnerPalCharacter (the sphere's
    -- Blueprint); the weapon's owner is the fallback. Each step says once what it found: the first throw on a server settles
    -- which of them work from Lua.
    local function throwerGuild(ball)
        local function step(name, found, text)
            once('thrower ' .. name .. (found and ' found' or ' none'), 'dock sphere: thrower chain: ' .. text .. (found and ' found' or ' not found'))
            return found
        end
        local char = read(function() return utility:FindOwnerPalCharacter(ball) end)
        if not step('FindOwnerPalCharacter', E.valid(char), 'FindOwnerPalCharacter') then
            char = read(function() return ball:GetOwner():GetOwner() end)
            step('weapon owner', E.valid(char), 'the weapon\'s owner')
        end
        if not E.valid(char) then return end
        once('thrower class', 'dock sphere: thrower chain: the thrower is a ' .. tostring(className(char)))
        local state = read(function() return char.PlayerState end)
        if not E.valid(state) then state = read(function() return char:GetController().PlayerState end) end
        if not step('player state', E.valid(state), 'the thrower\'s player state') then return end
        local guild = read(function() return state.GuildBelongTo end)
        if not step('guild', E.valid(guild), 'the thrower\'s guild') then return end
        local id = read(function() return guid(guild:GetId()) end)
        step('guild id', id ~= nil, 'the guild\'s id')
        if id then once('thrower id', 'dock sphere: thrower chain: guild ' .. id) end
        return id
    end
    local function refuse(key, why)
        once('refused ' .. why, 'dock sphere: a throw at the Palbox of base ' .. key .. ' was refused (' .. why .. '); the ball is left alone')
    end
    -- Every bullet that hits anything passes here: the first lines read a flag, a table or a field and search nothing.
    function S.onBlock(context, _, other)
        if not server or maxBounce == nil then return end
        -- the class is looked at again every second by tick(), not here
        local class = ballHandle and ballHandle.object
        if not class then return end
        local ball = context:get()
        if not ball:IsA(class) then return end
        local key = keyByAddress[other:get():GetAddress()]
        if not key then return end
        local count = ball.BoundCount
        if count >= maxBounce then
            -- the game has already destroyed it (and Palatable, when it runs, gives it back): a swap would be a duplicate
            return refuse(key, 'last bounce')
        end
        local address = ball:GetAddress()
        if taken[address] then return end
        local id, source = kindOfBall(ball)
        once('hit', 'dock sphere: thrown ' .. tostring(id or 'a sphere of unknown kind') .. ' hit the Palbox of base ' .. key .. ' at bounce '
            .. tostring(count) .. (id and ' (read from ' .. source .. ')' or ' (' .. tostring(source) .. ')'))
        local kind = id and KIND[id]
        if not kind then return refuse(key, 'not a sphere this mod shows') end
        if kind == chosen[key] then return refuse(key, 'the base already shows it') end
        local gid = throwerGuild(ball)
        if not gid then return refuse(key, 'the thrower\'s guild is not readable') end
        if gid ~= gidByKey[key] then return refuse(key, 'not the guild of this base') end
        once('accepted', 'dock sphere: the first throw was taken: ' .. id .. ' at base ' .. key)
        taken[address] = true
        -- Never destroyed inside the hook: the ball's Blueprint keeps running on itself after OnBlock. No reference to
        -- the ball is kept past the callback: a ball the game has destroyed crashes the server when read.
        ExecuteInGameThreadWithDelay(DELAY_MS, function()
            E.guard('dock sphere swap', function()
                taken[address] = nil
                if not alive(ball) then return refuse(key, 'the ball was already gone') end
                local kept, changed = S.set(key, kind)
                if not kept then
                    E.log('dock sphere: base ' .. key .. ' not saved; the sphere is left alone')
                    return
                end
                -- two balls of one kind in the same window: the second changes nothing, so it is not used up
                if not changed then return refuse(key, 'the base already shows it') end
                ball:K2_DestroyActor()
                local palbox = E.preview.palboxes()[key]
                if E.valid(palbox) then E.guard('dock sphere record', function() show(key, palbox, kind) end) end
                E.log('dock sphere: base ' .. key .. ' now shows ' .. id)
            end)
        end)
    end
    -- RegisterHook looks the function up itself and throws when it is missing: a try that fails leaves the loader a
    -- reference to the callback, hence a few tries only (JEU.md, "RegisterHook raté sous pcall").
    function S.install()
        if hooked or tries >= 6 then return hooked end
        tries = tries + 1
        local ok, err = pcall(RegisterHook, HOOK, function(context, hitComp, other)
            if server and next(keyByAddress) ~= nil then
                E.guard('dock sphere hook', function() S.onBlock(context, hitComp, other) end)
            end
        end)
        hooked = ok == true
        if hooked then E.log('dock sphere: watching thrown spheres on this machine')
        else E.log('dock sphere: hook not in yet (try ' .. tries .. ' of 6): ' .. tostring(err)) end
        return hooked
    end
    -- Every second, any machine. The machine that takes the throws is the one whose serve() found its own bases' Palboxes
    -- (dedicated server, host, solo): never judged at the title screen, where a solo game reads as a client. The objects
    -- the hook needs are found here, never in the hook (a /Game lookup costs about 27 ms), once the world has settled.
    function S.tick()
        if not enabled() then return end
        if not ownedSince or next(keyByAddress) == nil or clock() - ownedSince < SETTLE then return end
        if not server then
            server = true
            once('role', 'dock sphere: this machine owns bases: it takes the throws')
        end
        if not ballClass() then
            -- LoadAsset gives the class in memory or loads it (0.2 ms); the lookup by name is the slow way (tests, old loaders)
            local class
            if type(LoadAsset) == 'function' then class = read(function() return LoadAsset(BALL) end) else class = E.objects.find(BALL) end
            ballHandle = E.valid(class) and {object = class, path = read(function() return class:GetFullName() end)} or nil
            if not ballHandle then once('no ball class', 'dock sphere: the thrown sphere class is not loaded yet; tried again next second') end
        end
        if maxBounce == nil then
            local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
            utility = E.objects.find('/Script/Pal.Default__PalUtility')
            local max = E.valid(utility) and E.valid(list and list[1]) and
                read(function() return utility:GetGameSetting(list[1]).CaptureBallBoundCountMax end)
            -- the count of bounces the game allows is the setting plus one: the last of them destroys the ball
            if int(max) then maxBounce = int(max) + 1 end
        end
        if not hooked then E.guard('dock sphere hook', S.install) end
    end
    -- A new world: the old one's objects may read valid again at other places (JEU.md), so nothing of them is kept.
    function S.forget()
        server, ballHandle, utility, maxBounce, ownedSince = nil, nil, nil, nil, nil
        keyByAddress, gidByKey, taken = {}, {}, {}
        for key in pairs(boards) do boards[key] = nil end
        S.dressed = {}
        -- S.dedicated stays: a machine is a dedicated server or not for its whole life
    end

    -- Every machine but a dedicated server: dress the dock ---------------------------------------------------
    local handles = {}   -- path -> {object, name}
    local function asset(path, byName)
        local h = handles[path]
        if h and E.valid(h.object) and read(function() return h.object:GetFullName() end) == h.name then return h.object end
        -- From a timer only, never a hook: LoadAsset gives the one in memory or loads it. byName looks an object up by its
        -- name instead (the Niagara library is a default object of a script class, not an asset to load).
        local object
        if type(LoadAsset) == 'function' and not byName then object = read(function() return LoadAsset(path) end) else object = E.objects.find(path) end
        handles[path] = E.valid(object) and {object = object, name = read(function() return object:GetFullName() end)} or nil
        return handles[path] and object
    end
    local function dress(palbox, p, kind)
        local c = read(function() return palbox.PalSphereLight end)
        if not E.valid(c) then return end
        local sphere = SPHERES[kind]
        local orb, shell, crystal = asset(ORB), asset(sphere.shell), asset(sphere.crystal)
        if not (orb and shell and crystal) then
            once('assets ' .. sphere.id, 'dock sphere: the ' .. sphere.id .. ' look is not loaded yet; tried again next second')
            return
        end
        if (p.sphere or 0) == 0 then
            -- the game's own, kept to give it back: its mesh and the dynamic material in slot 0 (the base colour paints it)
            p.dockMesh = read(function() return c:GetStaticMesh() end)
            p.dockMid = read(function() return c:GetMaterial(0) end)
            -- kept by name too: a freed object's handle can read valid once its memory holds another (JEU.md)
            p.dockMeshName = p.dockMesh and read(function() return p.dockMesh:GetFullName() end)
            p.dockMidName = p.dockMid and read(function() return p.dockMid:GetFullName() end)
        end
        pcall(function() c:SetMobility(2) end)   -- a Static component refuses a mesh at run time
        c:SetStaticMesh(orb)
        c:SetRelativeScale3D({X = ORB_SCALE, Y = ORB_SCALE, Z = ORB_SCALE})
        -- slot 0 is set too: the game's dynamic material stays there otherwise, and the array grows with slot 1
        c:SetMaterial(0, shell)
        c:SetMaterial(1, crystal)
        if p.sphere ~= kind then once('dressed ' .. kind, 'dock sphere: a Palbox now shows ' .. sphere.id) end
        p.sphere = kind
        return true
    end
    local function restore(palbox, p)
        local c = read(function() return palbox.PalSphereLight end)
        p.sphere = 0
        if not E.valid(c) then return end
        local function same(o, name) return name and E.valid(o) and read(function() return o:GetFullName() end) == name end
        local mesh = same(p.dockMesh, p.dockMeshName) and p.dockMesh or asset(DOCK.mesh)
        if E.valid(mesh) then c:SetStaticMesh(mesh) end
        c:SetRelativeScale3D({X = DOCK.scale, Y = DOCK.scale, Z = DOCK.scale})
        local mid = p.dockMid
        if same(mid, p.dockMidName) then
            c:SetMaterial(0, mid)
        else
            local parent = asset(DOCK.parent)
            if E.valid(parent) then c:CreateDynamicMaterialInstance(0, parent, FName('None')) end
        end
        once('restored', 'dock sphere: a Palbox shows the game\'s own sphere again')
        return true
    end
    -- The docking effect ------------------------------------------------------------------------------------
    local function effectName()
        local name = E.config.dockEffect
        if name == 'off' or (type(name) == 'string' and EFFECTS[name]) then return name end
        return EFFECT_DEFAULT
    end
    -- The chosen system and the library, kept ready by the 1 s pass so the swap never waits on a load.
    local function preload()
        local name = effectName()
        if name == 'off' then return end
        asset(NIAGARA, true); asset(EFFECTS[name])
    end
    -- One effect at the dock sphere's place in the world. Never the swap's business: any failure is logged once and passes.
    local function play(palbox)
        local name = effectName()
        if name == 'off' or S.dedicated then return end
        local ok, err = pcall(function()
            local library, system = asset(NIAGARA, true), asset(EFFECTS[name])
            if not (library and system) then return once('fx assets ' .. name, 'dock sphere: the ' .. name .. ' effect is not loaded; none played') end
            local at = palbox.PalSphereLight:K2_GetComponentLocation()
            local made = library:SpawnSystemAtLocation(palbox, system, at, {Pitch = 0, Yaw = 0, Roll = 0},
                {X = EFFECT_SCALE, Y = EFFECT_SCALE, Z = EFFECT_SCALE}, true, true, 0, false)
            if not E.valid(made) then once('fx made ' .. name, 'dock sphere: the ' .. name .. ' effect gave no component') end
        end)
        if not ok then once('fx error ' .. name, 'dock sphere: the ' .. name .. ' effect failed: ' .. tostring(err)) end
    end
    -- The swap: the same calls dressPass makes. A swap that fails (a look not loaded yet) is left to dressPass, which calls
    -- this again every second; the effect owed for a docking (p.owed) plays when the swap happens, once.
    local function put(palbox, p, kind)
        local done
        if kind > 0 then done = dress(palbox, p, kind) else done = restore(palbox, p) end
        if p.owed and (done or kind == 0) then
            p.owed = nil
            if done then play(palbox) end
        end
        return done
    end
    -- A kind seen on a Palbox. The first one is the Palbox's first sight (no effect); a different one later is a docking.
    local function observe(palbox, p, kind)
        if p.seen == nil then p.seen = kind; return end
        if p.seen == kind then return end
        p.seen = kind
        p.owed = true
        put(palbox, p, kind)
    end

    -- The record a Palbox carries, kept by path; a Palbox without one is looked at again every 5 s, not every tick.
    -- The second value says a search was skipped for that reason.
    local function recordOf(palbox, p, now)
        if p.record and E.valid(p.record) and read(function() return p.record:GetFullName() end) == p.recordPath then return p.record end
        p.record, p.recordPath = nil, nil
        if p.searched and now - p.searched < 5 then return nil, true end
        p.searched = now
        local found = findRecord(palbox)
        if found then p.record, p.recordPath = found, found:GetFullName() end
        return found
    end
    S.dressed = {}   -- Palbox full name -> {sphere, seen, owed, record, ...}
    -- Runs before the base colours' paint pass in the same second: the paint then reads the dock's materials as dressed.
    function S.dressPass()
        if S.dedicated == nil then
            local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
            local context = list and list[1]
            if not E.valid(context) then return end
            S.dedicated = read(function() return E.runtime.isDedicated(context) end) == true
        end
        if S.dedicated then return end
        preload()
        local live, now = {}, os.time()
        local boxes, names = E.objects.all('BP_BuildObject_PalBoxV2_C')
        for i, palbox in ipairs(boxes) do
            local name = names and names[i] or read(function() return palbox:GetFullName() end)
            if name then
                live[name] = true
                S.dressed[name] = S.dressed[name] or {}
                local p = S.dressed[name]
                p.palbox = palbox   -- the watcher reads this Palbox's record from here, by name
                E.guard('dock sphere dress', function()
                    local component, skipped = recordOf(palbox, p, now)
                    local kind = component and S.readSphere(read(function() return component.RelativeLocation end)) or 0
                    if not enabled() then kind = 0
                    -- the search was skipped, not empty: a Palbox that had its record keeps its look until the next search
                    elseif skipped and p.seen ~= nil then return end
                    if component or p.seen ~= nil then observe(palbox, p, kind) end
                    if kind > 0 then
                        -- the game may put its own mesh or materials back (a hover in dismantle mode, damage): then the sphere is dressed again
                        local c = p.sphere == kind and read(function() return palbox.PalSphereLight end)
                        local sphere = SPHERES[kind]
                        local shell, crystal = handles[sphere.shell], handles[sphere.crystal]
                        local function nameAt(i) return read(function() return c:GetMaterial(i):GetFullName() end) end
                        local still = c and E.valid(c) and (read(function() return c:GetStaticMesh():GetFullName() end) or ''):find(ORB, 1, true)
                            and shell and crystal and nameAt(0) == shell.name and nameAt(1) == crystal.name
                        if not still then put(palbox, p, kind) end
                    elseif (p.sphere or 0) > 0 then
                        put(palbox, p, 0)
                    end
                end)
            end
        end
        for name in pairs(S.dressed) do
            if not live[name] then S.dressed[name] = nil end
        end
    end
    -- Every 100 ms, a client or a host (never a dedicated server, which has no dock to dress): the Palboxes dressPass knows,
    -- one read each of their record, by name. It searches nothing; a different kind than the last one seen is swapped
    -- at once, with its effect, instead of at the next dressPass.
    function S.watch()
        if S.dedicated ~= false then return end
        for name, p in pairs(S.dressed) do
            local palbox, record = p.palbox, p.record
            if p.seen ~= nil and record and E.valid(palbox) and E.valid(record) then
                E.guard('dock sphere watch', function()
                    if read(function() return palbox:GetFullName() end) ~= name
                        or read(function() return record:GetFullName() end) ~= p.recordPath then return end
                    local kind = enabled() and S.readSphere(read(function() return record.RelativeLocation end)) or 0
                    observe(palbox, p, kind)
                end)
            end
        end
    end

    E.guard('dock sphere state', S.load)
    return S
end
