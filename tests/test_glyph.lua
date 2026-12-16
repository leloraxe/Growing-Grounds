-- Base glyph (src/glyph.lua) on fakes: no game, files only in a scratch table.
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
local serial = 1000
-- tower_grass draws the game's crest since 16 Dec 2026 (src/glyph.lua, `game`)
local TOWER_GRASS = '/Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_0.T_prt_bossbattle_symbol_0'
-- the crests fill their square: drawn on CREST of the look's size (src/glyph.lua, `fit`), the size of GG's own copies
local CREST = 0.77
local function near(a, b) return math.abs(a - b) < 1e-6 end
local function obj(name, t)
    t = t or {}
    t.alive = true
    serial = serial + 1
    local address, full = serial, name .. '_' .. serial
    function t:IsValid() return self.alive end
    function t:GetFullName() return t.fullName or full end
    function t:GetAddress() return address end
    return t
end
local SCENE = obj('Class /Script/Engine.SceneComponent', {fullName = 'Class /Script/Engine.SceneComponent'})
local PATHS = {
    actor = '/Script/Engine.StaticMeshActor', mesh = '/Script/ProceduralMeshComponent.ProceduralMeshComponent',
    spinner = '/Script/Engine.RotatingMovementComponent', billboard = '/Script/Engine.MaterialBillboardComponent', lib = '/Script/Engine.Default__KismetRenderingLibrary',
    material = '/Engine/EngineMaterials/Widget3DPassThrough_Translucent.Widget3DPassThrough_Translucent',
}
local BASE_COLOR_LINEAR = {[0] = {0.1, 0.8, 0.7}, [5] = {0.5, 0.25, 1}, [7] = {1, 0.5, 0.125}}

-- One machine: its objects, its log. Everything the module reads from the game is here.
local function machine(opts)
    opts = opts or {}
    local W = {logs = {}, config = {}, destroyed = 0, attached = 0, now = 100, palboxes = {}, states = {}, guilds = {},
        colorOf = {}, spawned = 0, actors = {}, imports = {}, standGuild = true, lists = {}, listed = {}}
    local bases, boxes, boxNames = {}, {}, {}
    local time = obj('PalTimeManager_0')
    local server = opts.server ~= false
    local world = obj('World')
    W.assets = {}
    for k, path in pairs(PATHS) do W.assets[path] = obj('Asset ' .. k) end
    W.assets[PATHS.lib].ImportFileAsTexture2D = function(_, context, path)
        assert(context == time, 'the import runs on the game time manager')
        W.imports[#W.imports + 1] = path
        if W.importFails == true or (type(W.importFails) == 'string' and path:find(W.importFails, 1, true)) then return nil end
        return obj('Texture ' .. path:match('([^/]+)%.png$'), {path = path})
    end
    W.E = {root = root, fs = fs, config = W.config, valid = valid, clock = function() return W.now end,
        log = function(m) W.logs[#W.logs + 1] = m end,
        guard = function(_, fn) local ok, err = pcall(fn); if not ok then error(err, 0) end; return ok end,
        runtime = {isAuthority = function() return server end, dedicatedServer = function() if opts.dedicated == 'unknown' then return nil end return opts.dedicated == true end},
        objects = {
            all = function(name)
                if name == 'PalBaseCampModel' then return bases end
                if name == 'BP_BuildObject_PalBoxV2_C' then return boxes, boxNames end
                if name == 'PalPlayerState' then return W.states end
                if name == 'PalGroupGuild' then return W.guilds end
                if W.lists[name] then W.listed[name] = (W.listed[name] or 0) + 1; return W.lists[name] end
                return {}
            end,
            tracked = function(name) if name == 'PalTimeManager' then return {time} end end,
            find = function(path)
                if path == '/Script/Engine.SceneComponent' then return SCENE end
                -- the game has its pictures (src/glyph.lua, `game`), unless a test says it lost them; fetching one counts in
                -- W.imports like a file import, so the counts of pictures fetched hold for both kinds
                local had = W.assets[path]
                if (had == nil or had.alive == false) and not W.gameMissing and path:find('^/Game/Pal/Texture/UI/InGame/') then
                    W.assets[path] = obj('Texture ' .. path:match('([^.]+)$'), {path = path})
                    W.imports[#W.imports + 1] = path
                end
                return W.assets[path]
            end,
        },
        colors = {of = function(palbox) return W.colorOf[palbox] end,
            linear = function(i) return assert(BASE_COLOR_LINEAR[i], 'a colour the test knows') end},
        stand = {senderGuild = function(component)
            if component.guildId then return component.guildId, component.guild end
        end},
    }
    -- the real shared record code (src/preview.lua), with the game's own parts - the Palbox list and the component maker - the test's
    W.E.range = dofile(root .. 'src/range.lua')
    W.E.preview = dofile(root .. 'src/preview.lua')(withUtil(W.E))
    W.E.preview.palboxes = function() return W.palboxes end
    W.E.preview.attach = function(palbox, want, check)
            local c = obj(palbox:GetFullName() .. '.Record', {RelativeLocation = {X = want.X + 0.0, Y = want.Y + 0.0, Z = want.Z + 0.0}})
            W.attached = W.attached + 1
            assert(check(c), 'the record reads back')
            function c:GetClass() return SCENE end
            function c:K2_DestroyComponent(owner) assert(owner == palbox); self.alive = false; W.destroyed = W.destroyed + 1 end
            function c:K2_SetRelativeLocation(v) self.RelativeLocation = {X = v.X + 0.0, Y = v.Y + 0.0, Z = v.Z + 0.0} end
            palbox.components[#palbox.components + 1] = c
            return c
    end
    local function palboxOf(name, bReplicates)
        local palbox = obj(name, {bReplicates = bReplicates ~= false, components = {}, loc = {X = 100, Y = 200, Z = 300}})
        function palbox:FlushNetDormancy() end
        function palbox:ForceNetUpdate() end
        function palbox:K2_GetActorLocation() return self.loc end
        function palbox:GetWorld() return world end
        function palbox:K2_GetComponentsByClass()
            local out = {}
            for i, c in ipairs(self.components) do out[i] = {get = function() return c end} end
            return out
        end
        return palbox
    end
    -- A base and its Palbox (the server's side), owned by a guild (default {1, 1, 1, 1}).
    function W.addBase(id, guild, replicates)
        id = type(id) == 'table' and id or {A = id, B = 2, C = 3, D = 4}
        guild = guild or {A = 1, B = 1, C = 1, D = 1}
        local key = table.concat({id.A, id.B, id.C, id.D}, ':')
        local base = obj('base' .. key, {bTemporary = false, IsAvailable = function() return true end,
            GetId = function() return id end, GetGroupIdBelongTo = function() return guild end})
        local palbox = palboxOf('palbox' .. key, replicates)
        bases[#bases + 1] = base
        boxes[#boxes + 1] = palbox
        boxNames[#boxNames + 1] = palbox:GetFullName()
        W.palboxes[key] = palbox
        return key, palbox, base
    end
    function W.removeBase(base, palbox, key)
        for i, b in ipairs(bases) do if b == base then table.remove(bases, i) end end
        for i, b in ipairs(boxes) do if b == palbox then table.remove(boxes, i); table.remove(boxNames, i) end end
        W.palboxes[key] = nil
    end
    -- A Palbox of the client's side, with or without the record a server writes on it.
    function W.addBox(name, record)
        local palbox = palboxOf(name)
        boxes[#boxes + 1] = palbox
        boxNames[#boxNames + 1] = palbox:GetFullName()
        if record then W.setRecord(palbox, record[1], record[2], record[3]) end
        return palbox
    end
    function W.dropBox(palbox)
        for i, b in ipairs(boxes) do if b == palbox then table.remove(boxes, i); table.remove(boxNames, i) end end
    end
    function W.setRecord(palbox, x, y, z)
        local c = palbox.components[1]
        if not c then
            c = obj('record', {})
            function c:GetClass() return SCENE end
            palbox.components[1] = c
        end
        c.RelativeLocation = {X = x + 0.0, Y = y + 0.0, Z = (z or 13000003) + 0.0}
        return c
    end
    -- The band record beside it (a newer server writes both), or none (nil).
    function W.setBand(palbox, at)
        local c = palbox.components[2]
        if not at then
            if c then c.alive = false; palbox.components[2] = nil end
            return
        end
        if not c then
            c = obj('band', {})
            function c:GetClass() return SCENE end
            palbox.components[2] = c
        end
        c.RelativeLocation = {X = at.X + 0.0, Y = at.Y + 0.0, Z = at.Z + 0.0}
        return c
    end
    -- The drawing: a world that makes actors, with every call they get kept.
    function world:SpawnActor(class, at, rot)
        if W.failSpawn then error('spawn failed') end
        assert(class == W.assets[PATHS.actor], 'the actor class')
        W.spawned = W.spawned + 1
        local actor = obj('Actor', {at = at, rot = rot, moves = 0, destroys = 0, components = {}})
        actor.StaticMeshComponent = {SetMobility = function(_, m) actor.mobility = m end}
        function actor:K2_DestroyActor() self.alive = false; self.destroys = self.destroys + 1 end
        function actor:K2_SetActorLocation(v) self.at = v; self.moves = self.moves + 1 end
        local function material(component)
            function component:CreateDynamicMaterialInstance(i, material, name)
                if W.failMid then error('no material instance') end
                assert(i == 0 and material == W.assets[PATHS.material], 'the widget material, element 0')
                local mid = obj('Mid', {params = {}})
                function mid:SetTextureParameterValue(n, t) self.params[n:ToString()] = t end
                function mid:SetVectorParameterValue(n, v) self.params[n:ToString()] = v; self.writes = (self.writes or 0) + 1 end
                function mid:SetScalarParameterValue(n, v) self.params[n:ToString()] = v end
                actor.mid = mid
                return mid
            end
        end
        function actor:AddComponentByClass(class2, _, _, _)
            if class2 == W.assets[PATHS.mesh] then
                local q = {sections = 0}
                function q:CreateMeshSection(i, v, tris, n, uv, a, b, c) self.sections = self.sections + 1; self.verts, self.tris = v, tris end
                function q:SetCastShadow(on) self.shadow = on end
                function q:SetCollisionEnabled(m) self.collision = m end
                material(q)
                actor.quad = q
                return q
            end
            if class2 == W.assets[PATHS.billboard] then
                local bb = obj('Billboard', {Elements = {}, adds = 0})
                function bb:AddElement(m, curveA, screen, x, y, curveB)
                    self.adds = self.adds + 1
                    if W.failBillboard then error('AddElement failed') end
                    if W.nilRefused and (curveA == nil or curveB == nil) then error('nil is not a curve') end
                    if W.noElement then return 0 end
                    assert(m == W.assets[PATHS.material], 'the widget material')
                    self.Elements[#self.Elements + 1] = {Material = m, BaseSizeX = x, BaseSizeY = y, screen = screen, curves = {curveA, curveB}}
                    return #self.Elements - 1
                end
                function bb:SetCastShadow(on) self.shadow = on end
                function bb:SetCollisionEnabled(m) self.collision = m end
                material(bb)
                actor.billboard = bb
                return bb
            end
            assert(class2 == W.assets[PATHS.spinner], 'the spinner class')
            actor.spinner = {}
            return actor.spinner
        end
        W.actors[#W.actors + 1] = actor
        return actor
    end
    LoadAsset = nil
    W.G = dofile(root .. (opts.module or 'src/glyph.lua'))(withUtil(W.E))
    -- main.lua's one walk of the Palboxes per second, here at the test's own clock: the pass is handed it
    local drawPass = W.G.drawPass
    function W.G.drawPass(walk, budget) return drawPass(walk or W.E.preview.walk(W.now), budget) end
    W.E.glyph = W.G
    return W
end
local function has(W, text)
    for _, m in ipairs(W.logs) do if m:find(text, 1, true) then return true end end
end
local function count(W, text)
    local n = 0
    for _, m in ipairs(W.logs) do if m:find(text, 1, true) then n = n + 1 end end
    return n
end
local GUILD = '1:1:1:1'
-- A record's X with the look in it: the shape and, above it, the base's look (src/glyph.lua G.lookCode). SLOW is the look whose
-- only choice is the slow turn (the quad and its spinner), what the first glyph build drew.
local G0 = machine().G
local function xOf(shape, look) return shape + 32 * G0.lookCode(look) end
local SLOW = 32 * G0.lookCode({face = false})
local FREE = G0.FREE                       -- the free glyphs' bits: the camp, star, leaf, heart, bolt
local FREE_Z = 13100000 + (FREE >> 24)     -- the band record's Z for a mask of the free glyphs only

-- 1. The list, the record, the wire ---------------------------------------------------------------------------------
do
    local W = machine()
    local G = W.G
    assert(#G.LIST == 38 and G.RECORD == 13000003 and G.BAND == 13100000 and G.MARK == 0x47475300 and G.OP == 0x22)
    local ids = {'camp', 'guild', 'tower_grass', 'tower_forest', 'tower_desert', 'tower_electric', 'tower_snow', 'tower_sakurajima',
        'tower_viking', 'arena_bronze', 'arena_silver', 'arena_gold', 'arena_platinum', 'arena_diamond', 'arena_master', 'arena_legend',
        -- 13 Dec 2026, appended in PK's order (the binoculars after the beam star dropped, PK, 14 Dec: "remove the spyglass")
        'swords', 'wreath', 'skull', 'shield', 'claws', 'strike', 'swirl', 'chest', 'keyhole', 'nest', 'wheat', 'revive', 'handshake',
        'moon_eye', 'beam_star', 'snowflake', 'star', 'bulb', 'feather', 'leaf', 'heart', 'bolt'}
    assert(#ids == 38)
    for i, id in ipairs(ids) do
        assert(G.LIST[i].id == id, 'the released order: ' .. id)
        if G.gamePath(id) then   -- the game's own picture (16 Dec 2026): no file shipped
            assert(G.gamePath(id):find('^/Game/Pal/Texture/UI/InGame/'), 'a game picture: ' .. id)
            assert(not io.open(root .. 'assets/glyphs/' .. id .. '.png', 'rb'), 'no shipped copy: ' .. id)
        else
            local f = assert(io.open(root .. 'assets/glyphs/' .. id .. '.png', 'rb'), 'its picture: ' .. id); f:close()
        end
    end
    -- free: the camp, star, leaf, heart, bolt; every other one has a deed
    local free = {camp = true, star = true, leaf = true, heart = true, bolt = true}
    for i, s in ipairs(G.LIST) do assert((s.deed == 'free') == (free[s.id] or false), 'free or earned: ' .. s.id) end
    assert(G.FREE == 1 | (1 << 32) | (1 << 35) | (1 << 36) | (1 << 37))
    assert(G.LIST[1].deed == 'free' and G.LIST[2].deed == 'guild' and G.LIST[3].deed == 'tower' and G.LIST[3].key == 'GrassBoss')
    assert(G.LIST[10].deed == 'arena' and G.LIST[10].rank == 0 and G.LIST[10].name == 'bronze' and G.LIST[16].rank == 6)
    for s = 0, 16 do
        local mask = (1 << 16) - 1
        local x, y = G.readRecord(G.record(s, mask))
        assert(x == s and y == mask, 'shape ' .. s)
        x, y = G.readRecord({X = s + 0.0, Y = 5.0, Z = 13000003.0})
        assert(x == s and y == 5, 'the engine\'s doubles: ' .. s)
    end
    local none = {{X = 17, Y = 0, Z = 13000003}, {X = -1, Y = 0, Z = 13000003}, {X = 1, Y = 65536, Z = 13000003}, {X = 1, Y = -1, Z = 13000003},
        {X = 1.5, Y = 0, Z = 13000003}, {X = 1, Y = 0.5, Z = 13000003}, {X = 1, Y = 0, Z = 13000003.5}, {X = 1, Y = 0, Z = 13000002},
        {X = 1, Y = 0, Z = 13000001}, {X = 1, Y = 0, Z = 0}, {X = 0 / 0, Y = 0, Z = 13000003}, {X = '1', Y = 0, Z = 13000003},
        {X = 1, Y = nil, Z = 13000003}, {}, 5, nil}
    for i = 1, 16 do assert(G.readRecord(none[i]) == nil, 'not a record: ' .. i) end
    assert(G.readRecord(setmetatable({}, {__index = function() error('unreadable') end})) == nil, 'an unreadable struct is not a record')
    assert(G.record(3, 5).X == 3 and G.record(3, 5).Y == 5 and G.record(3, 5).Z == 13000003)
    -- unlocked
    assert(G.unlocked(0, 0) and G.unlocked(1, 1) and not G.unlocked(1, 2) and G.unlocked(3, 2) and G.unlocked(1 << 15, 16))
    assert(not G.unlocked(0, 1) and not G.unlocked(nil, 3) and not G.unlocked(1, 17) and G.unlocked(0, 0), 'Off needs nothing')
    assert(G.unlocked(1 << 37, 38) and not G.unlocked(-1 >> 1, 39), 'up to 38')
    -- encode / decode
    local g = G.encode(0xFFFFFFFE, 7)
    assert(g.A == 0x47475322 and g.B == -2 and g.C == 7 and g.D == 0, 'the fingerprint travels signed')
    local d = G.decode(g)
    assert(d and d.fingerprint == 0xFFFFFFFE and d.shape == 7)
    assert(G.decode({A = 0x47475320, B = 1, C = 1, D = 0}) == nil, 'a colour request is not ours (nil, no word)')
    assert(G.decode({A = 0x47475301, B = 1, C = 1, D = 0}) == nil and G.decode({A = 5, B = 1, C = 1, D = 0}) == nil)
    assert(G.decode({A = 0x47475322, B = 1, C = 38, D = 0}).shape == 38, 'a new glyph travels')
    local bad, why = G.decode({A = 0x47475322, B = 1, C = 39, D = 0})
    assert(bad == nil and why == 'out of range', 'ours but bad')
    bad, why = G.decode({A = 0x47475322, B = 1, C = 1, D = 1})
    assert(bad == nil and why == 'out of range')
    bad, why = G.decode({A = 0x47475322, B = 'x', C = 1, D = 0})
    assert(bad == nil and why == 'unreadable')
    assert(not pcall(G.encode, 1, 39) and not pcall(G.encode, 1, -1), 'the encoder refuses a shape out of range')
    assert(G.decode(G.encode(5, 0)).shape == 0, 'Off travels')
    assert(G.path('camp') == root .. 'assets/glyphs/camp.png')
    -- enabled
    assert(G.enabled())
    W.config.baseGlyphs = false; assert(not G.enabled()); W.config.baseGlyphs = nil
    W.config.baseColors = false; assert(not G.enabled(), 'glyphs need the colours'); W.config.baseColors = nil
    W.config.resetToVanilla = true; assert(not G.enabled()); W.config.resetToVanilla = nil
    assert(G.enabled())
    print('PASS: the list (38, five free, each with its picture), the 0.2.6 record (Z 13 000 003, shape 0..16, mask under 2^16), the request wire, the switch')
end

-- 2. Every older decoder refuses Z 13000003 ---------------------------------------------------------------------------
do
    local W = machine()
    local G, E = W.G, W.E
    local C = dofile(root .. 'src/colors.lua')(withUtil(E))
    local S = dofile(root .. 'src/dock_sphere.lua')(withUtil(E))
    local Stand = dofile(root .. 'src/stand.lua')(withUtil({root = '/nonexistent/', fs = fs, config = {}, valid = valid, log = E.log,
        guard = function(_, fn) return pcall(fn) end, objects = E.objects, preview = E.preview}))
    -- preview.lua keeps its decoders local: the same source with them handed out.
    local source = assert(io.open(root .. 'src/preview.lua')):read('a')
    local patched, n = source:gsub('    return P\nend%s*$', '    P.decode, P.extraDecode = decode, extraDecode\n    return P\nend')
    assert(n == 1, 'preview.lua ends as expected')
    local Preview = assert(load(patched, '@src/preview.lua'))()(withUtil({range = dofile(root .. 'src/range.lua'), valid = valid, log = E.log,
        runtime = {}, objects = E.objects}))
    assert(Preview.decode({X = 14000, Y = 14500, Z = 441050}), 'a real preview record decodes, so the checks below prove something')
    assert(C.readRecord(C.record(3, 5)) == 3 and S.readSphere(S.record(3)) == 3, 'and so do the colours and the dock sphere')
    for _, mask in ipairs({0, 1, 5, 65535}) do
        for shape = 0, 16 do
            local at = G.record(shape, mask)
            assert(C.readRecord(at) == nil, 'colours: ' .. shape .. ' ' .. mask)
            assert(S.readSphere(at) == nil, 'dock sphere: ' .. shape .. ' ' .. mask)
            assert(Stand.recordIndex(at) == nil, 'stand: ' .. shape .. ' ' .. mask)
            assert(Preview.decode(at) == nil, 'preview: ' .. shape .. ' ' .. mask)
            assert(Preview.extraDecode(at) == nil, 'preview extra: ' .. shape .. ' ' .. mask)
        end
    end
    -- and theirs are not glyphs
    assert(G.readRecord(C.record(3, 5)) == nil and G.readRecord(S.record(3)) == nil and G.readRecord(S.record(0)) == nil)
    -- the requests do not cross either: a glyph request is no colour, no group, no setting
    local req = G.encode(77, 5)
    assert(C.decode(req) == nil and Stand.decode(req) == nil and Stand.decodeSetting(req) == nil, 'older routers read a glyph request as nothing')
    assert(G.decode(C.encode(77, 5)) == nil, 'and a colour request is not a glyph request')
    print('PASS: the preview, stand, colour and dock sphere decoders refuse Z 13 000 003, and the glyph one refuses theirs')
end

-- 3. State file ---------------------------------------------------------------------------------------------------
do
    files = {}
    local W = machine()
    local G = W.G
    assert(G.shapeOf('1:2:3:4') == 0)
    local ok, changed = G.set('1:2:3:4', 4)
    assert(ok and changed and G.shapeOf('1:2:3:4') == 4)
    assert(select(2, G.set('1:2:3:4', 4)) == false, 'the same shape changes nothing')
    G.set('-5:7:8:9', 1)
    G.set('2:2:3:4', 16)
    G.unlock(GUILD, 3); G.unlock(GUILD, 2); G.unlock('-9:0:0:1', 12)
    assert(not G.unlock(GUILD, 1) and not G.unlock(GUILD, 3), 'the camp is not an unlock; a second time is nothing')
    assert(G.save() and not files[root .. 'base-glyph.txt.tmp'] and not files[root .. 'base-glyph.txt.bak'])
    local text = files[root .. 'base-glyph.txt']
    assert(text:sub(1, 2) == '; ' and text:find('glyph 1:2:3:4 tower_forest\n', 1, true), text)
    assert(text:find('glyph 2:2:3:4 arena_legend\n', 1, true) and text:find('glyph -5:7:8:9 camp\n', 1, true), 'a pick of the camp is written')
    assert(text:find('unlock 1:1:1:1 guild\n', 1, true) and text:find('unlock 1:1:1:1 tower_grass\n', 1, true)
        and text:find('unlock -9:0:0:1 arena_gold\n', 1, true), 'unlocks are written by id')
    assert(not text:find('unlock [^\n]* camp'), 'the camp is never written as an unlock')
    local again = machine().G
    assert(again.shapeOf('1:2:3:4') == 4 and again.shapeOf('-5:7:8:9') == 1 and again.shapeOf('2:2:3:4') == 16, 'round trip: picks')
    assert(again.maskOf(GUILD) == FREE | 2 | 4 and again.maskOf('-9:0:0:1') == FREE | (1 << 11) and again.maskOf('7:7:7:7') == FREE, 'round trip: unlocks')
    again.set('1:2:3:4', 0)
    assert(not files[root .. 'base-glyph.txt']:find('1:2:3:4', 1, true), 'Off: no line')
    assert(files[root .. 'base-glyph.txt']:find('unlock 1:1:1:1 guild', 1, true), 'the unlocks stay')
    -- the old file kept when a write fails, and the pick given back
    failWrite = true
    local kept, ch = again.set('3:3:3:3', 5)
    failWrite = false
    assert(kept == false and again.shapeOf('3:3:3:3') == 0 and ch == nil, 'not saved: not changed')
    assert(files[root .. 'base-glyph.txt']:find('glyph 2:2:3:4', 1, true), 'the file is as it was')
    -- the .bak is read when the file is gone (a crash between the two renames)
    files[root .. 'base-glyph.txt.bak'] = files[root .. 'base-glyph.txt']; files[root .. 'base-glyph.txt'] = nil
    assert(machine().G.shapeOf('2:2:3:4') == 16, 'read from the backup')
    -- other lines are skipped: unknown ids, other files' lines, garbage
    files[root .. 'base-glyph.txt.bak'] = nil
    files[root .. 'base-glyph.txt'] = table.concat({'; header', 'glyph 1:1:1:1 tower_unknown', 'glyph 2:2:2:2 camp', 'sphere 3:3:3:3 PalSphere_Mega',
        'glyph 4:4:4:4 5', 'glyph nonsense arena_gold', 'garbage', 'glyph 6:6:6:6 arena_gold extra', 'glyph 7:7:7:7 arena_gold',
        'unlock 8:8:8:8 tower_nothing', 'unlock 9:9:9:9 guild', 'unlock bad tower_snow', 'unlock 5:5:5:5 camp'}, '\n')
    local loaded = machine().G
    assert(loaded.shapeOf('1:1:1:1') == 0 and loaded.shapeOf('2:2:2:2') == 1 and loaded.shapeOf('3:3:3:3') == 0 and loaded.shapeOf('4:4:4:4') == 0
        and loaded.shapeOf('6:6:6:6') == 0 and loaded.shapeOf('7:7:7:7') == 12, 'unknown ids and garbage are skipped')
    assert(loaded.maskOf('8:8:8:8') == FREE and loaded.maskOf('9:9:9:9') == FREE | 2 and loaded.maskOf('5:5:5:5') == FREE, 'and so are unknown unlocks')
    -- the binoculars, dropped before release (PK, 14 Dec: "remove the spyglass"), are an unknown id like any other: a file
    -- that has them (PK's server earned the unlock) loads, the base falls back to no glyph with its look, the rest is read,
    -- and the next write leaves them out
    files[root .. 'base-glyph.txt'] = table.concat({'; header', 'glyph 1:1:1:1 binoculars 16.35.60.0', 'glyph 2:2:2:2 binoculars',
        'glyph 3:3:3:3 snowflake', 'unlock 9:9:9:9 binoculars', 'unlock 9:9:9:9 bolt', 'unlock 9:9:9:9 guild', 'unlock 9:9:9:9 feather'}, '\n')
    local spy = machine().G
    assert(spy.shapeOf('1:1:1:1') == 0 and spy.shapeOf('2:2:2:2') == 0, 'a base that showed the binoculars shows no glyph')
    assert(spy.lookOf('1:1:1:1') == 0 and spy.lookOf('2:2:2:2') == 0, 'and its line is skipped whole, as any unknown glyph')
    assert(spy.LIST[spy.shapeOf('3:3:3:3')].id == 'snowflake', 'the glyph after it still read by its id')
    local feather
    for i, s in ipairs(spy.LIST) do assert(s.id ~= 'binoculars', 'no binoculars in the list'); if s.id == 'feather' then feather = i end end
    assert(spy.maskOf('9:9:9:9') == FREE | 2 | (1 << (feather - 1)), 'the binoculars unlock skipped, the guild and the feather kept')
    spy.set('3:3:3:3', 1)
    assert(not files[root .. 'base-glyph.txt']:find('binoculars', 1, true), 'the next write leaves them out')
    assert(files[root .. 'base-glyph.txt']:find('unlock 9:9:9:9 feather\n', 1, true), 'and keeps the rest')
    files = {}
    print('PASS: base-glyph.txt: ids not numbers, round trip, .bak, a failed write keeps the old file, unknown lines skipped (the dropped binoculars too)')
end

-- 4. The deeds ----------------------------------------------------------------------------------------------------
local function guildOf(W, roles, id)
    local items = {}
    for i, r in ipairs(roles) do items[i] = {PlayerInfo = {Role = r}} end
    local g = obj('Guild', {GetId = function() return id or {A = 1, B = 1, C = 1, D = 1} end, PlayerInfoRepInfoArray = {Items = items}})
    W.guilds[#W.guilds + 1] = g
    return g
end
local function playerOf(W, guild, towers, arena)
    local function map(list)
        local items = {}
        for i, e in ipairs(list or {}) do items[i] = {Key = type(e[1]) == 'string' and FName(e[1]) or e[1], Value = e[2]} end
        return {Items = items}
    end
    local s = obj('PlayerState', {GuildBelongTo = guild, RecordData = {TowerBossDefeatFlag = map(towers), ArenaSoloClearCount = map(arena)}})
    W.states[#W.states + 1] = s
    return s
end
do
    files = {}
    local W = machine()
    local G = W.G
    W.addBase(1)    -- the server owns a base: the deeds are read
    local guild = guildOf(W, {0, 4, 4})
    playerOf(W, guild, {{'BOSS_BATTLE_NAME_GrassBoss', true}, {'BOSS_BATTLE_NAME_ForestBoss', false}, {'BOSS_BATTLE_NAME_Unknown', true}})
    playerOf(W, guild, {{'BOSS_BATTLE_NAME_DesertBoss', true}})
    playerOf(W, nil, {{'BOSS_BATTLE_NAME_SnowBoss', true}})                      -- no guild: nobody's deed
    G.serve()
    assert(G.maskOf(GUILD) == FREE | (1 << 2) | (1 << 4), 'grass and desert; not forest (false), not the guest-only guild, not snow (no guild)')
    assert(count(W, 'base glyph: guild ' .. GUILD .. ' earned tower_grass') == 1 and count(W, 'earned tower_desert') == 1)
    G.serve(); G.serve()
    assert(count(W, 'earned') == 2, 'each earning is logged once')
    assert(files[root .. 'base-glyph.txt']:find('unlock 1:1:1:1 tower_grass', 1, true), 'saved at once')
    -- every tower, by key
    local all = {}
    for i, k in ipairs({'Grass', 'Forest', 'Desert', 'Electric', 'Snow', 'Sakurajima', 'Viking'}) do all[i] = {'BOSS_BATTLE_NAME_' .. k .. 'Boss', true} end
    playerOf(W, guild, all)
    G.serve()
    for shape = 3, 9 do assert(G.unlocked(G.maskOf(GUILD), shape), 'tower shape ' .. shape) end
    assert(not G.unlocked(G.maskOf(GUILD), 2), 'the guild is still alone')
    -- the guild deed: two members that are not guests
    W.guilds[1].PlayerInfoRepInfoArray.Items[2].PlayerInfo.Role = 1
    G.serve()
    assert(G.unlocked(G.maskOf(GUILD), 2) and count(W, 'earned guild') == 1, 'a second member that is not a guest')
    -- the latch: nothing shrinks
    local before = G.maskOf(GUILD)
    W.guilds[1].PlayerInfoRepInfoArray.Items[2].PlayerInfo.Role = 4
    W.states[1].RecordData.TowerBossDefeatFlag.Items[1].Value = false
    table.remove(W.states, 2); table.remove(W.states, 2)
    G.serve()
    assert(G.maskOf(GUILD) == before, 'a flag that reads false later, a member who leaves: nothing is removed')
    -- a guild of three guests and one member is not two
    local lone = guildOf(W, {0, 4, 4, 4}, {A = 2, B = 2, C = 2, D = 2})
    G.serve()
    assert(G.maskOf('2:2:2:2') == FREE, 'one member and three guests')
    -- unreadable roles are not members; a missing array is not an error
    guildOf(W, {}, {A = 3, B = 3, C = 3, D = 3})
    W.guilds[#W.guilds].PlayerInfoRepInfoArray = nil
    guildOf(W, {0}, {A = 4, B = 4, C = 4, D = 4}).PlayerInfoRepInfoArray.Items[2] = {PlayerInfo = setmetatable({}, {__index = function() error('no') end})}
    G.serve()
    assert(G.maskOf('3:3:3:3') == FREE and G.maskOf('4:4:4:4') == FREE)
    -- the mask is on the record and the file
    files = {}
    print('PASS: deeds: tower keys, the guild with a guest not counted, the latch, one log line each, the file saved')
end

-- The guild knot (PK, 14 Dec 2026: "what if someone plays in solo?"): a second member OR a second base of the guild on this
-- machine; latched; a guild that has it reads nothing for it, and a guild with no base here is not read.
do
    local function counting(W, roles, id)
        local g = guildOf(W, roles, id)
        local n, array = {items = 0}, g.PlayerInfoRepInfoArray
        g.PlayerInfoRepInfoArray = setmetatable({}, {__index = function(_, k) n.items = n.items + 1; return array[k] end})
        return g, n
    end
    -- one member, one base: not earned
    files = {}
    local W = machine()
    W.addBase(1)
    local _, n = counting(W, {0})
    W.G.serve()
    assert(W.G.maskOf(GUILD) == FREE and n.items == 1, 'one member and one base: no knot, the members read')
    -- one member, two bases: earned, and the members are not read for it
    W.addBase(2)
    n.items = 0
    W.G.serve()
    assert(W.G.unlocked(W.G.maskOf(GUILD), 2) and count(W, 'earned guild') == 1, 'one member and two bases: the knot')
    assert(n.items == 0, 'opened by the bases: the member list not read')
    assert(files[root .. 'base-glyph.txt']:find('unlock ' .. GUILD .. ' guild\n', 1, true), 'saved')
    -- latched: a base gone, the knot stays and nothing is read again for it
    files = {}
    local L = machine()
    L.addBase(1)
    local _, ln = counting(L, {0})
    local k2, p2, b2 = L.addBase(2)
    L.G.serve()
    assert(L.G.unlocked(L.G.maskOf(GUILD), 2))
    L.removeBase(b2, p2, k2)
    ln.items = 0
    L.G.serve()
    assert(L.G.unlocked(L.G.maskOf(GUILD), 2) and ln.items == 0 and count(L, 'earned guild') == 1, 'latched: one base again, kept, nothing read')
    -- two members, one base: earned (as before)
    files = {}
    local M = machine()
    M.addBase(1)
    counting(M, {0, 0})
    M.G.serve()
    assert(M.G.unlocked(M.G.maskOf(GUILD), 2), 'two members and one base: the knot')
    -- two bases of two guilds are one each: neither earns it; a guild with no base here is not read, however many members
    files = {}
    local T = machine()
    T.addBase(1); T.addBase(2, {A = 5, B = 5, C = 5, D = 5})
    counting(T, {0}); counting(T, {0}, {A = 5, B = 5, C = 5, D = 5})
    local _, far = counting(T, {0, 0, 0}, {A = 8, B = 8, C = 8, D = 8})
    T.G.serve()
    assert(T.G.maskOf(GUILD) == FREE and T.G.maskOf('5:5:5:5') == FREE, 'one base each: no knot')
    assert(far.items == 0 and T.G.maskOf('8:8:8:8') == FREE, 'a guild with no base here: not read, nothing earned')
    files = {}
    print('PASS: the guild knot: a second member or a second base (one member and one base not), latched, nothing read once earned or by the bases')
end

do
    files = {}
    local W = machine()
    local G = W.G
    W.addBase(1)
    local guild = guildOf(W, {0})
    playerOf(W, guild, nil, {{'Bronze', 1}, {'EPalArenaRank::Gold', 2}, {FName('3'), 1}, {'Rank_4', 5}, {'Mystery', 9}, {'Silver', 0}, {6, 3}})
    G.serve()
    local mask = G.maskOf(GUILD)
    local want = {[10] = true, [12] = true, [13] = true, [14] = true, [16] = true}
    for shape = 10, 16 do assert(G.unlocked(mask, shape) == (want[shape] or false), 'arena shape ' .. shape .. ' ' .. tostring(G.unlocked(mask, shape))) end
    assert(not G.unlocked(mask, 11), 'Silver = 0 clears: not earned')
    assert(count(W, 'earned arena_') == 5)
    for _, line in ipairs({"arena record key 'Bronze' = 1", "arena record key 'EPalArenaRank::Gold' = 2", "arena record key '3' = 1",
        "arena record key 'Rank_4' = 5", "arena record key 'Mystery' = 9", "arena record key 'Silver' = 0", "arena record key '6' = 3"}) do
        assert(count(W, 'base glyph: ' .. line) == 1, 'logged once: ' .. line)
    end
    assert(count(W, "'Mystery' matches no rank") == 1 and not has(W, "'Bronze' matches no rank"), 'unknown text is logged and ignored')
    G.serve(); G.serve()
    assert(count(W, 'arena record key') == 8, 'each key text is logged once (and the unknown one named once more), however often it is read')
    -- the name match itself
    assert(G.arenaRank('Bronze') == 0 and G.arenaRank('bronze') == 0 and G.arenaRank('EPalArenaRank::Gold') == 2 and G.arenaRank('3') == 3)
    assert(G.arenaRank('Rank_4') == 4 and G.arenaRank('EPalArenaRank::Rank_5') == 5 and G.arenaRank('Arena_Legend') == 6 and G.arenaRank('Legend') == 6)
    assert(G.arenaRank('NewEnumerator1') == nil and G.arenaRank('EPalArenaRank::Master') == 5 and G.arenaRank('Pal.Arena.Diamond') == 4)
    assert(G.arenaRank('Rank_10') == nil and G.arenaRank('7') == nil and G.arenaRank('') == nil and G.arenaRank('Platinum') == 3)
    files = {}
    print('PASS: arena deeds: Bronze, EPalArenaRank::Gold, 3, Rank_4 matched; unknown text logged once and ignored; 0 clears earn nothing')
end

-- 5. onRequest ------------------------------------------------------------------------------------------------------
do
    files = {}
    local W = machine()
    local G = W.G
    local k1 = W.addBase(1)
    local fp = 1 ~ 2 ~ 3 ~ 4
    local mine = {guildId = GUILD}
    assert(G.onRequest(mine, {A = 0x47475320, B = 1, C = 1, D = 0}) == nil, 'a colour request is not ours')
    assert(G.onRequest(mine, {A = 0x47475301, B = 1, C = 1, D = 0}) == nil and G.onRequest(mine, {A = 7, B = 1, C = 1, D = 0}) == nil)
    -- no guild
    assert(G.onRequest({}, G.encode(fp, 1)) == false and has(W, 'without a readable guild'))
    -- bad fields
    assert(G.onRequest(mine, {A = 0x47475322, B = fp, C = 39, D = 0}) == false and has(W, 'was refused: out of range'))
    assert(G.onRequest(mine, {A = 0x47475322, B = fp, C = 1, D = 4}) == false)
    assert(G.onRequest(mine, {A = 0x47475322, B = 'x', C = 1, D = 0}) == false and has(W, 'was refused: unreadable'))
    assert(G.shapeOf(k1) == 0)
    -- no matching base, another guild's base with the right fingerprint
    assert(G.onRequest(mine, G.encode(fp ~ 1, 1)) == false and has(W, 'not a base of this guild'))
    assert(G.onRequest({guildId = '9:9:9:9'}, G.encode(fp, 1)) == false, 'a base of another guild')
    assert(count(W, 'not a base of this guild') == 1, 'logged once per reason')
    -- locked
    assert(G.onRequest(mine, G.encode(fp, 3)) == false and has(W, 'tower_grass, not earned'))
    assert(G.onRequest(mine, G.encode(fp, 16)) == false and count(W, 'asked for tower_grass') == 1)
    assert(G.shapeOf(k1) == 0 and not files[root .. 'base-glyph.txt'], 'a refusal changes and writes nothing')
    -- the camp is free; the record follows at once
    assert(G.onRequest(mine, G.encode(fp, 1)) == true and G.shapeOf(k1) == 1)
    assert(W.attached == 0 and not W.palboxes[k1].components[1], 'nothing is constructed inside the request hook')
    G.serve()
    local record, bandRecord = W.palboxes[k1].components[1], W.palboxes[k1].components[2]
    assert(record and bandRecord and W.attached == 2, 'the next pass writes the two missing records')
    assert(record and record.RelativeLocation.X == 1 and record.RelativeLocation.Y == 1 and record.RelativeLocation.Z == 13000003)
    assert(bandRecord.RelativeLocation.X == 1 and bandRecord.RelativeLocation.Y == 1 and bandRecord.RelativeLocation.Z == FREE_Z)
    assert(has(W, 'base glyph: base ' .. k1 .. ' now shows camp'))
    assert(files[root .. 'base-glyph.txt']:find('glyph ' .. k1 .. ' camp', 1, true), 'saved')
    -- an earned one is taken, and the record is written at once
    G.unlock(GUILD, 3)
    assert(G.onRequest(mine, G.encode(fp, 3)) == true and G.shapeOf(k1) == 3)
    assert(record.RelativeLocation.X == 3 and record.RelativeLocation.Y == (1 | 4), 'the record is updated in the request')
    assert(bandRecord.RelativeLocation.X == 3 and bandRecord.RelativeLocation.Y == (1 | 4), 'and the band record with it')
    local logged = #W.logs
    assert(G.onRequest(mine, G.encode(fp, 3)) == true and #W.logs == logged, 'the same pick again: taken, nothing to say')
    -- Off
    assert(G.onRequest(mine, G.encode(fp, 0)) == true and G.shapeOf(k1) == 0 and record.RelativeLocation.X == 0 and bandRecord.RelativeLocation.X == 0)
    assert(not files[root .. 'base-glyph.txt']:find('glyph ' .. k1, 1, true), 'Off is not written')
    -- several bases match
    local a, b = W.addBase({A = 5, B = 6, C = 7, D = 8}), W.addBase({A = 6, B = 5, C = 7, D = 8})
    local fp2 = 5 ~ 6 ~ 7 ~ 8
    assert(G.onRequest(mine, G.encode(fp2, 1)) == false and has(W, 'several bases match'))
    assert(G.shapeOf(a) == 0 and G.shapeOf(b) == 0)
    -- a pick that cannot be saved is refused, not half taken
    failWrite = true
    assert(G.onRequest(mine, G.encode(fp, 1)) == false and G.shapeOf(k1) == 0 and has(W, 'not saved'))
    failWrite = false
    -- switched off: refused
    W.config.baseGlyphs = false
    assert(G.onRequest(mine, G.encode(fp, 1)) == false and has(W, 'glyphs are off'))
    W.config.baseGlyphs = nil
    W.config.baseColors = false
    assert(G.onRequest(mine, G.encode(fp, 1)) == false, 'no colours, no glyphs')
    W.config.baseColors = nil
    W.config.resetToVanilla = true
    assert(G.onRequest(mine, G.encode(fp, 1)) == false)
    W.config.resetToVanilla = nil
    assert(G.onRequest(mine, G.encode(fp, 1)) == true and G.shapeOf(k1) == 1)
    files = {}
    print('PASS: onRequest: not ours, no guild, bad fields, no or several bases, locked, off, unsaved; taken ones update the record at once')
end

-- 6. serve --------------------------------------------------------------------------------------------------------
do
    files = {}
    local W = machine()
    local G = W.G
    local k1, p1, b1 = W.addBase(1)
    local k2, p2 = W.addBase(2, {A = 8, B = 8, C = 8, D = 8})
    local k3, p3 = W.addBase(3, {A = 9, B = 9, C = 9, D = 9}, false)   -- a guild of its own: two bases would earn the knot
    G.serve()
    local r1, r2, b1r, b2r = p1.components[1], p2.components[1], p1.components[2], p2.components[2]
    assert(r1 and r1.RelativeLocation.X == 0 and r1.RelativeLocation.Y == 1 and r1.RelativeLocation.Z == 13000003,
        'every base carries its record from the start: X = 0 (no pick), Y with bit 0 (the camp) set')
    assert(b1r and b1r.RelativeLocation.X == 0 and b1r.RelativeLocation.Y == 1 and b1r.RelativeLocation.Z == FREE_Z, 'and its band record: the free glyphs\' bits from 24 up in Z')
    assert(r2 and r2.RelativeLocation.X == 0 and r2.RelativeLocation.Y == 1 and b2r.RelativeLocation.Y == 1)
    assert(#p3.components == 0, 'a Palbox that does not replicate is left alone')
    assert(W.attached == 4)
    G.serve()
    assert(W.attached == 4 and #p1.components == 2, 'the records are made once')
    -- a pick and a guild's mask
    G.set(k1, 2); G.unlock(GUILD, 2); G.unlock(GUILD, 12)
    G.serve()
    assert(r1.RelativeLocation.X == 2 and r1.RelativeLocation.Y == (1 | 2 | (1 << 11)) and W.attached == 4, 'moved in place')
    assert(b1r.RelativeLocation.X == 2 and b1r.RelativeLocation.Y == (1 | 2 | (1 << 11)) and b1r.RelativeLocation.Z == FREE_Z)
    assert(r2.RelativeLocation.X == 0 and r2.RelativeLocation.Y == 1, 'another guild: its own mask')
    -- a gone base loses its records
    W.removeBase(b1, p1, k1)
    G.serve()
    assert(not r1.alive and not b1r.alive and W.destroyed == 2 and r2.alive and b2r.alive, 'a gone base loses its records')
    -- switched off: every record goes
    W.config.baseGlyphs = false
    G.serve()
    assert(not r2.alive and not b2r.alive and W.destroyed == 4, 'switched off: no record stays')
    W.config.baseGlyphs = nil
    G.serve()
    assert(W.attached == 6, 'and back on: the records again')
    -- a client owns no base: nothing happens
    files = {}
    local C = machine({server = false})
    C.addBase(1)
    C.G.serve()
    assert(C.attached == 0 and C.G.chosen[k1] == nil, 'a machine that owns no base writes nothing')
    -- forget drops the boards
    G.forget()
    assert(next(G.boards) == nil and next(G.bandBoards) == nil)
    files = {}
    print('PASS: serve: every base carries X = 0 and the camp bit from the start in both records, picks and masks move them in place, gone and off remove them')
end

-- 7. drawPass -----------------------------------------------------------------------------------------------------
do
    files = {}
    -- a dedicated server draws nothing, with or without a record
    local D = machine({dedicated = true})
    D.addBox('boxD', {3 + SLOW, 5})
    D.G.drawPass(); D.G.drawPass()
    assert(D.spawned == 0 and #D.imports == 0, 'no actor and no import on a dedicated server')
    -- no answer yet (no world clock): it waits and draws nothing
    local U = machine({dedicated = 'unknown'})
    U.addBox('boxU', {3 + SLOW, 5})
    U.G.drawPass(); U.G.drawPass()
    assert(U.spawned == 0 and #U.imports == 0, 'no actor and no import while the answer is not known')

    local W = machine({server = false})
    local G = W.G
    local box = W.addBox('box1', {3 + SLOW, 7})
    W.colorOf[box] = 5
    G.drawPass()
    assert(W.spawned == 1, 'an actor for shape > 0')
    local a = W.actors[1]
    assert(a.at.X == 100 and a.at.Y == 200 and a.at.Z == 3800, 'over the Palbox: +35 m (the default)')
    assert(a.mobility == 2 and a.quad.sections == 1 and #a.quad.verts == 4 and #a.quad.tris == 12, 'one quad, both faces')
    -- the tower crest is the game's picture, which fills its square: drawn on 0.77 of it (G.fit), so it shows as big as GG's own
    assert(G.fit(3) == 0.77 and G.fit(1) == 1 and G.fit(0) == 1 and G.fit(99) == 1, 'a game picture\'s share; 1 for the others')
    assert(near(a.quad.verts[3].Y, 800 * CREST) and near(a.quad.verts[3].Z, 800 * CREST), '16 m wide (the default), at its share')
    assert(a.quad.shadow == false and a.quad.collision == 0 and a.spinner.RotationRate.Yaw == 20 and a.spinner.RotationRate.Pitch == 0)
    local back, tint = a.mid.params.BackColor, a.mid.params.TintColorAndOpacity
    assert(back.R == 0 and back.G == 0 and back.B == 0 and back.A == 0, 'BackColor is transparent black, never the tint')
    assert(math.abs(tint.R - 0.8) < 1e-9 and math.abs(tint.G - 0.4) < 1e-9 and math.abs(tint.B - 1.6) < 1e-9 and tint.A == 0.6, 'the base colour times 1.6, at the default opacity (60 %)')
    assert(a.mid.params.OpacityFromTexture == 1)
    assert(a.mid.params.SlateUI.path == TOWER_GRASS, 'its picture')
    assert(W.imports[1] == TOWER_GRASS and #W.imports == 1, 'the game\'s crest, fetched once')
    assert(select(1, G.of(box)) == 3 and select(2, G.of(box)) == 7, 'of: the record as read')
    G.drawPass(); G.drawPass()
    assert(W.spawned == 1 and #W.imports == 1 and a.moves == 0 and a.destroys == 0, 'nothing changes: nothing is done')
    -- the game's teal: no colour known
    W.colorOf[box] = nil
    G.drawPass()
    assert(math.abs(a.mid.params.TintColorAndOpacity.G - 1.28) < 1e-9, 'no colour: the teal, tint follows')
    -- this player's "Show base colours" Off: the Palbox is teal on this machine, and so is its glyph (a colour is on record)
    W.colorOf[box] = 5
    W.config.showBaseColors = false
    G.drawPass()
    assert(math.abs(a.mid.params.TintColorAndOpacity.R - 0.16) < 1e-9 and math.abs(a.mid.params.TintColorAndOpacity.G - 1.28) < 1e-9 and W.spawned == 1,
        'showBaseColors = false with a colour on record: the teal tint, on the same actor')
    W.config.showBaseColors = nil
    G.drawPass()
    assert(math.abs(a.mid.params.TintColorAndOpacity.R - 0.8) < 1e-9, 'switched back on: the colour again')
    -- a colour change
    W.colorOf[box] = 7
    G.drawPass()
    assert(math.abs(a.mid.params.TintColorAndOpacity.R - 1.6) < 1e-9 and W.spawned == 1, 'a new tint on the same actor')
    -- a shape change: the texture is swapped, not the actor
    W.setRecord(box, 4 + SLOW, 7)
    G.drawPass()
    assert(W.spawned == 1 and a.mid.params.SlateUI.path == '/Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_1.T_prt_bossbattle_symbol_1' and a.destroys == 0, 'texture swapped on a shape change')
    assert(select(1, G.of(box)) == 4)
    -- the Palbox moved
    box.loc = {X = 150, Y = 250, Z = 310}
    G.drawPass()
    assert(a.moves == 1 and a.at.X == 150 and a.at.Z == 3810 and W.spawned == 1, 'the actor follows the Palbox')
    -- shape 0: destroyed
    W.setRecord(box, 0 + SLOW, 7)
    G.drawPass()
    assert(not a.alive and a.destroys == 1 and W.spawned == 1, 'shape 0: the actor is destroyed')
    G.drawPass()
    assert(a.destroys == 1, 'and not again')
    -- back to a shape: a new actor
    W.setRecord(box, 5 + SLOW, 7)
    G.drawPass()
    assert(W.spawned == 2 and W.actors[2].alive)
    local b = W.actors[2]
    -- the actor gone (the world's own cleanup): made again
    b.alive = false
    G.drawPass()
    assert(W.spawned == 3 and b.destroys == 0, 'a dead actor is made again, not destroyed again')
    local c = W.actors[3]
    -- a handle that reads valid at another name is not trusted
    c.fullName = 'Actor_somewhere_else'
    G.drawPass()
    assert(W.spawned == 4 and c.destroys == 0, 'a renamed actor is not touched, and made again')
    local d = W.actors[4]
    -- switched off: destroyed
    W.config.baseGlyphs = false
    G.drawPass()
    assert(not d.alive and d.destroys == 1 and G.of(box) == nil, 'switched off: destroyed, and the card has nothing to show')
    W.config.baseGlyphs = nil
    G.drawPass()
    assert(W.spawned == 5, 'and back on')
    local e = W.actors[5]
    -- the Palbox gone: destroyed
    W.dropBox(box)
    G.drawPass()
    assert(not e.alive and e.destroys == 1, 'a Palbox that is gone loses its glyph')
    -- a Palbox with no record: no actor, nothing from of
    local plain = W.addBox('box2')
    G.drawPass()
    assert(W.spawned == 5 and G.of(plain) == nil, 'no record, no glyph')
    -- the record arrives later (found at the next search, 5 s on)
    W.setRecord(plain, 2 + SLOW, 1)
    G.drawPass()
    assert(W.spawned == 5, 'the search was just made: it waits')
    W.now = W.now + 5
    G.drawPass()
    assert(W.spawned == 6 and select(1, G.of(plain)) == 2, 'found at the next search')
    -- a record that is not ours (another Z) shows nothing
    local other = W.addBox('box3', {2, 1, 13000002})
    G.drawPass()
    assert(W.spawned == 6, 'the dock sphere\'s record is not a glyph')
    -- forget: nothing kept, nothing destroyed (the world took them), and the next pass makes them again
    local f = W.actors[6]
    G.forget()
    assert(G.of(plain) == nil)
    W.now = W.now + 5
    G.drawPass()
    assert(f.destroys == 0 and W.spawned == 7, 'after a map load the glyphs are made again')
    print('PASS: drawPass: none on a dedicated server; an actor for shape > 0 with BackColor transparent black and the base tint; texture and tint swapped, moved with the Palbox, destroyed on shape 0, off or gone; remade when dead or renamed')
end

-- (14 Dec, perf audit) A Palbox coming into view: its picture's import and its actor are one of the 1 s pass's first-sight
-- steps (src/util.lua budget); a Palbox set up (record read, glyph drawn) changes at once, whatever the budget.
do
    files = {}
    local W = machine({server = false})
    local G = W.G
    local B = W.E.util.budget()
    local function pass(taken)
        B.pass()
        if taken then assert(B.take('dock', 'another Palbox'), 'another step had the turn') end
        G.drawPass(nil, B)
        B.close()
    end
    local b1 = W.addBox('boxA', {3 + SLOW, 7})
    local b2 = W.addBox('boxB', {4 + SLOW, 7})
    pass()
    assert(W.spawned == 1 and #W.imports == 1, 'one Palbox a pass: its import and its actor in one step')
    pass()
    assert(W.spawned == 2 and #W.imports == 2, 'the other one the next second')
    pass()
    assert(W.spawned == 2 and #W.imports == 2, 'then nothing')
    -- set up: a new shape (an import) and an actor to make again go at once, the pass's step held by another
    W.setRecord(b1, 5 + SLOW, 7)
    W.actors[2].alive = false
    pass(true)
    assert(#W.imports == 3 and W.spawned == 3 and W.actors[1].alive, 'set-up Palboxes do their work at once')
    assert(W.actors[1].mid.params.SlateUI.path == W.imports[3] and W.actors[3].mid.params.SlateUI.path == W.imports[2], 'the new picture; the remade one keeps its own')
    -- a newcomer whose picture is in: its spawn is a step; another holding the turn, it waits a second
    local b3 = W.addBox('boxC', {3 + SLOW, 7})
    B.pass(); assert(B.take('dock', 'Y') and not B.take('colour', 'X')); B.close()   -- X refused: the next turn is X's
    pass()
    assert(W.spawned == 3, 'X\'s turn: the newcomer waits')
    pass()
    assert(W.spawned == 4 and #W.imports == 3, 'its turn: drawn, no import (its picture was in)')
    -- no budget (any caller but main.lua's pass): both at once, as before
    local N = machine({server = false})
    N.addBox('boxA', {3 + SLOW, 7}); N.addBox('boxB', {4 + SLOW, 7})
    N.G.drawPass()
    assert(N.spawned == 2 and #N.imports == 2, 'no budget: every Palbox at once')
    print('PASS: a first-sight glyph (import and actor) waits for the pass\'s one step; a set-up Palbox does not')
end

-- (14 Dec, perf audit) 'base ready' (main.lua): the library, the four classes and the widget material looked up by name, nothing
-- loaded; the first sight then looks none of them up and loads no material. A new world (forget) looks them up again.
do
    files = {}
    local W = machine({server = false})
    local finds, loads = {}, {}
    local find = W.E.objects.find
    W.E.objects.find = function(path) finds[#finds + 1] = path; return find(path) end
    LoadAsset = function(path) loads[#loads + 1] = path; return W.assets[path] end
    local fixed = {}
    for _, k in ipairs({'lib', 'actor', 'mesh', 'spinner', 'billboard', 'material'}) do fixed[PATHS[k]] = true end
    local function looked() local n = 0; for _, p in ipairs(finds) do if fixed[p] then n = n + 1 end end; return n end
    W.G.prewarm()
    assert(looked() == 6 and #finds == 7 and finds[7] == '/Script/Engine.Default__GameplayStatics' and #loads == 0, 'six lookups by name and the camera\'s library, no load')
    finds = {}
    W.addBox('boxA', {3 + SLOW, 7})
    W.G.drawPass()
    assert(W.spawned == 1 and #W.imports == 1, 'the first sight draws')
    local function picture(p) return p:find('/Texture/UI/InGame/', 1, true) end   -- the glyph's own game picture, not a class
    local others = 0; for _, p in ipairs(loads) do if not picture(p) then others = others + 1 end end
    assert(looked() == 0 and others == 0, 'and looks none of them up again, nor loads the material')
    W.G.forget()
    finds = {}
    W.G.prewarm()
    assert(looked() == 6, 'a new world: looked up again')
    -- without the lookups, the first sight finds and loads them itself, as before
    local N = machine({server = false})
    local nloads = 0
    LoadAsset = function(path) if not path:find('/Texture/UI/InGame/', 1, true) then nloads = nloads + 1 end; return N.assets[path] end
    N.addBox('boxA', {3 + SLOW, 7})
    N.G.drawPass()
    assert(N.spawned == 1 and nloads == 1, 'no lookups at base ready: the material is loaded at the first sight')
    -- glyphs off on this machine, or a dedicated server: nothing looked up
    W.G.forget(); finds = {}
    W.config.showBaseGlyphs = false
    W.G.prewarm()
    assert(#finds == 0, 'Show base glyphs off: nothing looked up')
    W.config.showBaseGlyphs = nil
    local D = machine({dedicated = true})
    local dfinds = 0
    local dfind = D.E.objects.find
    D.E.objects.find = function(path) dfinds = dfinds + 1; return dfind(path) end
    D.G.prewarm()
    assert(dfinds == 0, 'a dedicated server: nothing looked up')
    LoadAsset = nil
    print('PASS: base ready looks up the glyph\'s library, classes and material by name; the first sight then looks up none')
end

-- 8. drawPass: failures ---------------------------------------------------------------------------------------------
do
    local W = machine({server = false})
    local G = W.G
    local box = W.addBox('box1', {1 + SLOW, 3})   -- the camp: a shipped picture (the guild knot is the game's own)
    -- the picture does not import: no actor, one log line, a retry after 30 s
    W.importFails = true
    G.drawPass(); G.drawPass()
    assert(W.spawned == 0 and #W.imports == 1 and count(W, 'camp.png did not import') == 1, 'one try, one line')
    W.now = W.now + 31
    W.importFails = false
    G.drawPass()
    assert(W.spawned == 1 and #W.imports == 2, 'tried again later')
    G.forget()
    -- the world cannot spawn: one line, the next pass tries again
    W.failSpawn = true
    W.now = W.now + 5
    G.drawPass(); G.drawPass()
    assert(W.spawned == 1 and count(W, 'drawing a glyph failed') == 1, 'a failing step logs once')
    W.failSpawn = false
    G.drawPass()
    assert(W.spawned == 2, 'and leaves the Palbox for the next pass')
    -- classes not loaded: the pass waits
    local N = machine({server = false})
    N.addBox('box1', {2 + SLOW, 3})
    N.assets[PATHS.material] = nil
    N.G.drawPass()
    assert(N.spawned == 0 and has(N, 'not loaded yet'), 'a missing material waits')
    N.assets[PATHS.material] = obj('Asset material')
    N.G.drawPass()
    assert(N.spawned == 1, 'and draws once it is there')
    -- a step failing half way leaves no actor behind
    local H = machine({server = false})
    H.addBox('box1', {2 + SLOW, 3})
    H.failMid = true    -- the build fails after the actor exists
    H.G.drawPass()
    assert(H.spawned == 1 and not H.actors[1].alive and H.actors[1].destroys == 1, 'a half-built actor is destroyed')
    assert(has(H, 'drawing a glyph failed'))
    print('PASS: drawPass failures: no import, no spawn, no material, a half-built actor: logged once, retried, nothing left behind')
end

-- 9. A client with no record sees no glyph and the card has nothing --------------------------------------------------
do
    local W = machine({server = false})
    local box = W.addBox('box1')
    W.G.drawPass()
    assert(W.G.of(box) == nil and W.spawned == 0)
    -- icon: imported once from a timer, kept; nil for Off and for numbers out of the list
    local time = W.E.objects.tracked('PalTimeManager')[1]
    assert(W.G.icon(0, time) == nil and W.G.icon(39, time) == nil and W.G.icon(nil, time) == nil)
    assert(W.G.icon(5, time, true) == nil and #W.imports == 0, 'noImport: none imported')
    local t, tried = W.G.icon(5, time)
    assert(t and tried == true and t.path == '/Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_2.T_prt_bossbattle_symbol_2' and #W.imports == 1, 'the card\'s 128 px copy imported, and said so')
    local t2, tried2 = W.G.icon(5, time)
    assert(t2 == t and tried2 == false and W.G.icon(5, time, true) == t and #W.imports == 1, 'imported once, kept')
    assert(select(1, W.G.icon(38, time)).path == root .. 'assets/glyphs/card/bolt.png', 'a new glyph\'s card picture')
    t.alive = false
    assert(W.G.icon(5, time) ~= t and #W.imports == 3, 'a collected texture is imported again')
    W.importFails = true
    assert(W.G.icon(10, time) == nil, 'nil until imported')   -- arena_bronze: a shipped picture
    print('PASS: icon: nil for Off and outside the list, imported once, kept by name, imported again when collected')
end

-- The card copy and the world picture fail apart: a missing card copy neither holds the world glyph back 30 s nor takes
-- its log line, and the line names the file that is missing.
do
    local W = machine({server = false})
    local box = W.addBox('box1', {1 + SLOW, 3})   -- the camp: a shipped picture and its card copy
    local time = W.E.objects.tracked('PalTimeManager')[1]
    W.importFails = '/card/'
    assert(W.G.icon(1, time) == nil and count(W, 'card/camp.png did not import') == 1, 'the card copy failed, by its name')
    W.G.drawPass()
    assert(W.spawned == 1 and W.imports[#W.imports] == root .. 'assets/glyphs/camp.png', 'the world glyph drawn at once')
    W.importFails = true
    W.G.forget()
    W.G.drawPass()
    assert(count(W, 'base glyph: camp.png did not import') == 1, 'the world picture\'s own line')
    print('PASS: icon: a missing card copy and a missing world picture fail apart')
end

-- 10. The base's look: steps, the packing in the record, old records, the tint cap, the height floor ------------------------------
do
    local W = machine({server = false})
    local G = W.G
    assert(table.concat(G.STEPS.size, ',') == '10,12,14,16,18,20,25,30' and table.concat(G.STEPS.height, ',') == '10,15,20,25,35,45,60,80')
    assert(table.concat(G.STEPS.brightness, ',') == '20,40,60,80,100,120', 'six brightness steps: no Off per base, the glyph grid\'s Off hides a base\'s glyph')
    assert(table.concat(G.STEPS.opacity, ',') == '20,40,60,80,100', 'five opacity steps: no 0, the glyph grid\'s Off hides a base\'s glyph')
    local d = G.DEFAULT
    assert(d.size == 16 and d.height == 35 and d.brightness == 100 and d.face == true and d.opacity == 60, 'defaults: 16 m, 35 m, 100 %, faces the player, 60 % opacity')
    assert(G.step('opacity', 50) == 40 and G.step('opacity', 51) == 60 and G.step('opacity', 0) == 20 and G.step('opacity', 150) == 100 and G.step('opacity', nil) == 60)
    -- a value off the steps snaps to the nearest (a tie to the lower); a non-number or none is the default
    assert(G.step('size', 13) == 12 and G.step('size', 13.1) == 14 and G.step('size', 22.5) == 20 and G.step('size', 22.6) == 25 and G.step('size', 7) == 10 and G.step('size', 1) == 10 and G.step('size', 99) == 30)
    assert(G.step('size', 6) == 10 and G.step('size', 8) == 10, 'a size saved under the old steps comes back on the new floor')
    assert(G.step('size', math.huge) == 30 and G.step('size', -math.huge) == 10, 'infinity is the top, minus infinity the bottom')
    assert(G.step('size', 0 / 0) == 16 and G.step('size', nil) == 16 and G.step('size', '8') == 16 and G.step('size', true) == 16, 'not a number: the default')
    assert(G.step('height', 33) == 35 and G.step('height', 30) == 25 and G.step('height', 30.1) == 35 and G.step('height', 99) == 80 and G.step('brightness', 110) == 100 and G.step('brightness', 111) == 120 and G.step('brightness', 0) == 20)
    assert(G.stepIndex('brightness', 100) == 4 and G.stepIndex('brightness', 20) == 0 and G.stepIndex('size', nil) == 3 and G.stepIndex('height', 25) == 3 and G.stepIndex('height', nil) == 4)
    assert(G.step('height', 40) == 35 and G.step('height', 45) == 45, 'a height saved under the old steps comes back on the nearest new one (a tie to the lower)')

    -- the packing: one number, a digit a field, 0 = "the default"; X = shape + 32 * look
    assert(G.LEGACY_LOOKS == 9 * 9 * 7 * 3 and G.LEGACY_LOOKS == 1701, '0.2.6: size 8 steps + default, height 8 + default, brightness 6 + default, face 3')
    assert(G.LOOKS == 1701 * 6 and G.LOOKS == 10206, 'and the opacity\'s digit above them: 5 steps + default')
    assert(G.lookCode({}) == 0 and G.lookCode(nil) == 0 and G.lookCode({size = nil, face = nil}) == 0, 'no field, no look: 0')
    local look0 = G.readLook(0)
    assert(look0.size == 16 and look0.height == 35 and look0.brightness == 100 and look0.face == true and look0.opacity == 60, '0 reads as the default look')
    assert(G.sameLook(look0, G.defaultLook()) and G.defaultLook() ~= G.defaultLook(), 'a fresh table each time')
    -- every combination, the opacity unset (a 0.2.6 look) or on each of its steps: its own number, back to the same look; the
    -- number without its opacity (G.legacyCode) is the 0.2.6 look, under 1701
    local OPACITIES = {false, 20, 40, 60, 80, 100}
    local seen, n = {}, 0
    for _, size in ipairs(G.STEPS.size) do for _, height in ipairs(G.STEPS.height) do for _, brightness in ipairs(G.STEPS.brightness) do
        for _, face in ipairs({true, false}) do for _, opacity in ipairs(OPACITIES) do
            local look = {size = size, height = height, brightness = brightness, face = face, opacity = opacity or nil}
            local code = G.lookCode(look)
            assert(math.type(code) == 'integer' and code > 0 and code < G.LOOKS and not seen[code], 'one number each, under 10 206')
            assert((code < 1701) == not opacity, 'a number under 1701 exactly when the opacity is unset')
            seen[code] = true; n = n + 1
            local back = G.readLook(code)
            assert(back.opacity == (opacity or 60), 'the opacity back, unset reads the default (60 %)')
            back.opacity = look.opacity
            assert(G.sameLook(back, {size = size, height = height, brightness = brightness, face = face, opacity = look.opacity}),
                'and back: ' .. size .. ' ' .. height .. ' ' .. brightness .. ' ' .. tostring(face) .. ' ' .. tostring(opacity))
            local legacy = G.legacyCode(code)
            assert(legacy < 1701 and legacy == G.lookCode({size = size, height = height, brightness = brightness, face = face}), 'without its opacity: the 0.2.6 number')
            assert(64 * code + 63 < 2 ^ 24, 'the band record\'s X stays under 2^24')
        end end
    end end end
    assert(n == 8 * 8 * 6 * 2 * 6, 'every look has its own number')
    assert(64 * G.LOOKS < 2 ^ 24 and 32 * G.LEGACY_LOOKS < 2 ^ 24, 'both records\' X under 2^24 for every look')
    assert(G.lookCode({opacity = 60}) == 3 * 1701 and G.sameLook(G.readLook(3 * 1701), {size = 16, height = 35, brightness = 100, face = true, opacity = 60}),
        'the opacity alone: its digit times 1701, the rest default')
    assert(G.lookCode({opacity = 100}) ~= 0 and G.legacyCode(G.lookCode({opacity = 100})) == 0, 'an explicit solid is its own number, 0 without it')
    assert(G.lookCode({size = 14}) ~= 0 and G.sameLook(G.readLook(G.lookCode({size = 14})), {size = 14, height = 35, brightness = 100, face = true, opacity = 60}), 'a look with one field: the rest default')
    assert(G.lookCode({size = 13.1}) == G.lookCode({size = 14}) and G.lookCode({size = 16}) ~= 0, 'a value is put on its step; an explicit 16 is not the same number as the default')
    assert(G.readLook(G.lookCode({face = false})).face == false and G.readLook(G.lookCode({face = true})).face == true)
    for _, bad in ipairs({-1, 10206, 1.5, '5', 0 / 0, math.huge, true, {}}) do assert(G.readLook(bad) == nil, 'not a look: ' .. tostring(bad)) end
    -- in the record: X = shape + 32 * look; a record of the first build (X = shape) is the default look
    local top = G.record(16, 0xFFFF, G.LOOKS - 1)
    assert(top.X == 16 + 32 * 1700 and top.X < 2 ^ 24 and G.record(3, 5).X == 3 and G.record(3, 5, 0).X == 3, 'under 2^24, and none is the shape alone')
    -- the 0.2.6 record carries the look without its opacity: a 0.2.6 client draws it solid
    local faint = G.lookCode({size = 20, height = 10, brightness = 20, face = false, opacity = 40})
    assert(G.record(7, 99, faint).X == 7 + 32 * G.lookCode({size = 20, height = 10, brightness = 20, face = false}), 'the 0.2.6 record drops the opacity')
    assert(select(3, G.readRecord(G.record(7, 99, faint))).opacity == 60, 'and this build reads it at the default opacity')
    for s = 0, 16 do
        local shape, mask, look = G.readRecord({X = s + 0.0, Y = 5.0, Z = 13000003.0})
        assert(shape == s and mask == 5 and G.sameLook(look, G.defaultLook()), 'old X = shape ' .. s .. ' reads as the default look')
    end
    local code = G.lookCode({size = 20, height = 10, brightness = 20, face = false})
    local shape, mask, look = G.readRecord(G.record(7, 99, code))
    assert(shape == 7 and mask == 99 and look.size == 20 and look.height == 10 and look.brightness == 20 and look.face == false, 'shape, mask and look')
    shape, _, look = G.readRecord({X = 32 * code + 0.0, Y = 1.0, Z = 13000003.0})
    assert(shape == 0 and look.size == 20, 'no glyph can still carry a look')
    for i, at in ipairs({{X = 17, Y = 0, Z = 13000003}, {X = 31, Y = 0, Z = 13000003}, {X = 32 * 1701, Y = 0, Z = 13000003}, {X = 32 * 1701 + 1, Y = 0, Z = 13000003},
        {X = 2 ^ 24, Y = 0, Z = 13000003}, {X = 32 * code + 0.5, Y = 0, Z = 13000003}, {X = -32, Y = 0, Z = 13000003}, {X = 32 * code + 1, Y = 65536, Z = 13000003}}) do
        assert(G.readRecord(at) == nil, 'strict: not a record ' .. i)
    end
    -- the world's centimetres: the floor lifts a big glyph, the face is kept as asked
    local function metrics(spec) local l = G.defaultLook(); for k, v in pairs(spec) do l[k] = v end return G.metrics(l) end
    local m = metrics({})
    assert(m.size == 1600 and m.height == 3500 and m.brightness == 100 and m.face == true, 'the default look in centimetres')
    m = metrics({size = 30, height = 20}); assert(m.size == 3000 and m.height == 2100, 'the top size, 30 m wide: its floor is 21 m')
    m = metrics({size = 20, height = 10}); assert(m.size == 2000 and m.height == 1600, 'the bottom edge stays 6 m up: 20 m wide needs 16 m')
    m = metrics({size = 6, height = 10}); assert(m.size == 600 and m.height == 1000, 'a small glyph at 10 m: the floor (9 m) is under it')
    m = metrics({size = 14, height = 15}); assert(m.height == 1500 and m.size == 1400, '14 m wide: the floor is 13 m, the 15 m pick stays')
    m = metrics({size = 14, height = 10}); assert(m.height == 1300, '14 m wide at 10 m: lifted to the 13 m floor')
    assert(metrics({face = false}).face == false)
    assert(m.opacity == 60 and metrics({opacity = 40}).opacity == 40 and G.metrics({size = 16, height = 35, brightness = 100}).opacity == 60, 'the opacity in percent, the default (60 %) when unset')

    -- the tint: today's at 100 %, the cap on the luminance by the teal's, the percent on top (the percent is the base's)
    BASE_COLOR_LINEAR[8] = {1, 1, 1}; BASE_COLOR_LINEAR[9] = {1, 0, 0}; BASE_COLOR_LINEAR[10] = {1, 1, 0}; BASE_COLOR_LINEAR[11] = {0, 0, 1}
    local function lum(t) return 0.2126 * t.R + 0.7152 * t.G + 0.0722 * t.B end
    local box = W.addBox('box1', {1 + SLOW, 1})
    local function tintAt(color, percent)
        W.setRecord(box, xOf(1, {brightness = percent, face = false}), 1)
        W.colorOf[box] = color
        G.drawPass()
        return W.actors[#W.actors].mid.params.TintColorAndOpacity
    end
    local TEAL = {R = 0.16, G = 1.28, B = 1.12}
    local t = tintAt(nil, 100)
    assert(math.abs(t.R - TEAL.R) < 1e-9 and math.abs(t.G - TEAL.G) < 1e-9 and math.abs(t.B - TEAL.B) < 1e-9 and t.A == 0.6, 'the teal at 100 % is exactly today\'s (its alpha: the default opacity)')
    local L100 = lum(TEAL)
    local white = tintAt(8, 100)
    assert(math.abs(lum(white) - L100) < 1e-9 and math.abs(white.R - white.G) < 1e-9 and math.abs(white.G - white.B) < 1e-9 and white.R < 1.6, 'white comes down to the teal\'s luminance, still white')
    local yellow = tintAt(10, 100)
    assert(math.abs(lum(yellow) - L100) < 1e-9 and math.abs(yellow.R - yellow.G) < 1e-9 and yellow.B == 0, 'yellow too, its hue kept')
    local red = tintAt(9, 100)
    assert(red.R == 1.6 and red.G == 0 and red.B == 0, 'red unchanged')
    local blue = tintAt(11, 100)
    assert(blue.R == 0 and blue.G == 0 and blue.B == 1.6, 'blue unchanged')
    local purple = tintAt(5, 100)
    assert(math.abs(purple.R - 0.8) < 1e-9 and math.abs(purple.G - 0.4) < 1e-9 and math.abs(purple.B - 1.6) < 1e-9, 'purple unchanged')
    t = tintAt(nil, 60); assert(math.abs(t.G - 1.28 * 0.6) < 1e-9 and math.abs(t.R - 0.16 * 0.6) < 1e-9, 'the teal at 60 %')
    white = tintAt(8, 60); assert(math.abs(lum(white) - L100 * 0.6) < 1e-9, 'white at 60 % is capped at the teal\'s 60 %')
    red = tintAt(9, 60); assert(math.abs(red.R - 1.6 * 0.6) < 1e-9, 'red at 60 %')
    t = tintAt(nil, 120); assert(math.abs(t.G - 1.28 * 1.2) < 1e-9, 'the teal at 120 %')
    white = tintAt(8, 120); assert(math.abs(lum(white) - L100 * 1.2) < 1e-9, 'white at 120 %: the teal\'s luminance at 120 %')
    red = tintAt(9, 120); assert(math.abs(red.R - 1.6 * 1.2) < 1e-9, 'red at 120 %')
    assert(W.spawned == 1, 'all of it on one actor')
    print('PASS: the base look: steps, snapping, the packing (1701 looks, old X = shape reads as the default look, strict), the height floor, the tint cap and the percent')
end

-- 11. Live: each base's own look; height and brightness in place, size and face-you by a new actor, the player's switch -----------------
do
    local W = machine({server = false})
    local G = W.G
    -- a record with no look: the default look, a billboard 16 m across, 35 m up
    local box = W.addBox('box1', {3, 7})
    W.colorOf[box] = 5
    G.drawPass()
    local a = W.actors[1]
    assert(W.spawned == 1 and a.at.Z == 3800 and a.billboard and near(a.billboard.Elements[1].BaseSizeX, 800 * CREST) and not a.spinner, 'the default look: faces the player, 16 m, 35 m up')
    -- height: in place
    W.setRecord(box, xOf(3, {height = 45}), 7)
    G.drawPass()
    assert(W.spawned == 1 and a.moves == 1 and a.at.Z == 4800 and a.destroys == 0, 'height moves the same actor')
    G.drawPass()
    assert(a.moves == 1, 'and only once')
    -- brightness: the tint, in place
    W.setRecord(box, xOf(3, {height = 45, brightness = 60}), 7)
    G.drawPass()
    local t = a.mid.params.TintColorAndOpacity
    assert(W.spawned == 1 and math.abs(t.R - 0.48) < 1e-9 and math.abs(t.B - 0.96) < 1e-9 and a.destroys == 0, 'brightness changes the tint of the same actor')
    -- size: a new actor at the new size, the old one destroyed, none per second after
    W.setRecord(box, xOf(3, {height = 45, brightness = 60, size = 18}), 7)
    G.drawPass()
    local b = W.actors[2]
    assert(W.spawned == 2 and a.destroys == 1 and not a.alive and near(b.billboard.Elements[1].BaseSizeX, 900 * CREST), 'size: rebuilt at 18 m across')
    assert(b.at.Z == 300 + 4500 and math.abs(b.mid.params.TintColorAndOpacity.R - 0.48) < 1e-9, 'at the height and brightness asked')
    G.drawPass(); G.drawPass()
    assert(W.spawned == 2 and b.moves == 0 and b.destroys == 0, 'nothing is done when nothing changed')
    -- the floor in the same path: 20 m wide at 10 m up is lifted to 16 m
    W.setRecord(box, xOf(3, {size = 20, height = 10, face = false}), 7)
    G.drawPass()
    local c = W.actors[3]
    assert(W.spawned == 3 and b.destroys == 1 and c.at.Z == 300 + 1600 and near(c.quad.verts[3].Y, 1000 * CREST), 'the bottom edge stays 6 m over the Palbox; face off: the quad and its spinner')
    assert(c.spinner and not c.billboard, 'the slow turn')
    -- the record's look is the BASE's: two Palboxes, two looks
    local other = W.addBox('box2', {xOf(4, {size = 12, face = true}), 7})
    G.drawPass()
    local d = W.actors[4]
    assert(W.spawned == 4 and near(d.billboard.Elements[1].BaseSizeX, 600 * CREST) and c.alive and near(c.quad.verts[3].Y, 1000 * CREST), 'each Palbox is drawn with its own record\'s look')
    -- a look carried by Off (no glyph): nothing drawn
    W.setRecord(other, xOf(0, {size = 12}), 7)
    G.drawPass()
    assert(not d.alive and select(1, G.of(other)) == 0 and select(3, G.of(other)).size == 12, 'shape 0 with a look draws nothing; the card reads the look')
    -- the card reads shape, mask and look
    local shape, mask, look = G.of(box)
    assert(shape == 3 and mask == 7 and look.size == 20 and look.height == 10 and look.face == false)

    -- the player's switch: no glyph drawn on this machine, the actors taken away, drawn again when it is back; the record untouched
    local spawned = W.spawned
    W.config.showBaseGlyphs = false
    G.drawPass()
    assert(not c.alive and c.destroys == 1, 'showBaseGlyphs = false: the actor is taken away')
    G.drawPass(); G.drawPass()
    assert(W.spawned == spawned and select(1, G.of(box)) == 3 and G.enabled(), 'none is made while it is off; the card and the module still read the record')
    W.config.showBaseGlyphs = true
    G.drawPass()
    assert(W.spawned == spawned + 1, 'on again: drawn again')
    W.config.showBaseGlyphs = nil
    print('PASS: live: each Palbox has its record\'s look; height and brightness change the actor in place, size and face-you make a new one, the floor, a look with no glyph draws nothing, the player\'s switch only hides')
end

-- 12. Face-you: a material billboard in place of the quad and the spinner; the fallbacks keep the slow turn ----------------------
do
    local function faced(opts)
        local W = machine({server = false})
        for k, v in pairs(opts or {}) do W[k] = v end
        local box = W.addBox('box1', {3, 7})      -- no look in the record: faces the player
        W.colorOf[box] = 7
        return W, box
    end
    -- made as a billboard
    local W, box = faced()
    local G = W.G
    G.drawPass()
    local a = W.actors[1]
    assert(W.spawned == 1 and a.billboard and not a.quad and not a.spinner, 'a billboard, no quad, no spinner')
    local bb = a.billboard
    assert(#bb.Elements == 1 and bb.adds == 1 and near(bb.Elements[1].BaseSizeX, 800 * CREST) and near(bb.Elements[1].BaseSizeY, 800 * CREST) and bb.Elements[1].screen == false, 'one element, 800 half-width for 16 m, world size')
    assert(bb.Elements[1].curves[1] == nil and bb.Elements[1].curves[2] == nil, 'no curves')
    assert(bb.shadow == false and bb.collision == 0 and a.mobility == 2 and a.at.Z == 3800, 'no shadow, no collision, over the Palbox')
    local p, tint = a.mid.params, a.mid.params.TintColorAndOpacity
    assert(p.BackColor.A == 0 and p.OpacityFromTexture == 1 and p.SlateUI.path == TOWER_GRASS, 'the same picture, back and opacity')
    assert(math.abs(tint.R - 1.6) < 1e-9 and math.abs(tint.G - 0.8) < 1e-9, 'and tint')
    assert(has(W, 'a glyph made as a billboard'), 'said')
    G.drawPass(); G.drawPass()
    assert(W.spawned == 1 and a.destroys == 0 and a.moves == 0, 'nothing is done each second')
    -- the other settings follow in place (brightness, height) or by a new actor (size)
    W.setRecord(box, xOf(3, {brightness = 40, height = 20}), 7)
    G.drawPass()
    assert(W.spawned == 1 and a.moves == 1 and a.at.Z == 2300 and math.abs(a.mid.params.TintColorAndOpacity.R - 0.64) < 1e-9, 'height and brightness in place')
    W.setRecord(box, xOf(3, {brightness = 40, height = 20, size = 20}), 7)
    G.drawPass()
    local b = W.actors[2]
    assert(W.spawned == 2 and not a.alive and near(b.billboard.Elements[1].BaseSizeX, 1000 * CREST) and b.at.Z == 300 + 2000, 'size: a new billboard, 1000 half-width, the floor lifts it to 16 m')
    -- face-you off: the quad and the spinner again
    W.setRecord(box, xOf(3, {brightness = 40, height = 20, face = false}), 7)
    G.drawPass()
    local c = W.actors[3]
    assert(W.spawned == 3 and not b.alive and c.quad and c.spinner and not c.billboard and near(c.quad.verts[3].Y, 800 * CREST), 'off: the slow turn again')
    W.setRecord(box, xOf(3, {brightness = 40, height = 20, face = true}), 7)
    G.drawPass()
    assert(W.spawned == 4 and not c.alive and W.actors[4].billboard, 'on again: a billboard')
    -- the player's switch takes a billboard away too
    W.config.showBaseGlyphs = false
    G.drawPass()
    assert(not W.actors[4].alive)

    -- nil refused for the two curves: the null object instead
    local calls = 0
    CreateInvalidObject = function() calls = calls + 1; return {null = true} end
    W, box = faced({nilRefused = true})
    W.G.drawPass()
    a = W.actors[1]
    assert(W.spawned == 1 and a.billboard and a.billboard.adds == 2 and #a.billboard.Elements == 1 and calls == 1 and a.billboard.Elements[1].curves[1].null and a.billboard.Elements[1].curves[2].null, 'tried again with the null object')
    CreateInvalidObject = nil
    -- nil refused and no null object: the quad, said once, the half-made actor destroyed, not tried again each second
    W, box = faced({nilRefused = true})
    W.G.drawPass()
    assert(W.spawned == 2 and not W.actors[1].alive and W.actors[1].destroys == 1 and W.actors[2].quad and W.actors[2].spinner, 'the slow turn instead, nothing left behind')
    assert(count(W, 'face-you could not be made') == 1, 'said once')
    W.G.drawPass(); W.G.drawPass()
    assert(W.spawned == 2 and count(W, 'face-you could not be made') == 1, 'not retried each second')
    -- the call fails
    W, box = faced({failBillboard = true})
    W.G.drawPass()
    assert(W.spawned == 2 and W.actors[1].destroys == 1 and W.actors[2].quad and count(W, 'face-you could not be made') == 1, 'a failing AddElement: the quad')
    -- the material cannot be made on it
    W, box = faced({failMid = true})
    W.G.drawPass()
    assert(W.spawned == 2 and W.actors[1].destroys == 1 and W.actors[2].destroys == 1 and count(W, 'drawing a glyph failed') == 1, 'no material for either: both destroyed, retried next second')
    -- the class is not there
    W, box = faced()
    W.assets[PATHS.billboard] = nil
    W.G.drawPass()
    assert(W.spawned == 1 and W.actors[1].quad and W.actors[1].spinner and count(W, 'no MaterialBillboardComponent class') == 1, 'no class: the quad, said once')
    -- an element count that is not one is refused
    W, box = faced({noElement = true})
    W.G.drawPass()
    assert(W.spawned == 2 and W.actors[1].destroys == 1 and W.actors[2].quad and count(W, 'has 0 elements, not 1') == 1, 'no element made: the quad')
    print('PASS: face-you: a billboard of half the width, no quad or spinner, the same four parameters, height and brightness in place, size and the switch by a new actor, null object when nil is refused, the slow turn (said once) when it cannot be made')
end

-- 13. The sweep takes away what an earlier load drew: turning quads and billboards in the widget material --------------------
do
    local W = machine({server = false})
    local function ghost(material, spinner)
        local actor = obj('Ghost', {destroys = 0})
        function actor:K2_DestroyActor() self.destroys = self.destroys + 1 end
        function actor:K2_GetComponentsByClass() return spinner and {1} or {} end
        local component = obj('GhostComponent')
        function component:GetOwner() return actor end
        function component:GetMaterial() return {GetBaseMaterial = function() return {GetFullName = function() return material end} end} end
        return actor, component
    end
    local WIDGET = 'Material /Engine/EngineMaterials/Widget3DPassThrough_Translucent.Widget3DPassThrough_Translucent'
    local turning, quad = ghost(WIDGET, true)
    local still, quad2 = ghost(WIDGET, false)
    local other, quad3 = ghost('Material /Game/Other.Other', true)
    local faces, bb = ghost(WIDGET, false)
    local foreign, bb2 = ghost('Material /Game/Other.Other', false)
    FindAllOf = function(name)
        if name == 'ProceduralMeshComponent' then return {quad, quad2, quad3} end
        if name == 'MaterialBillboardComponent' then return {bb, bb2} end
        return {}
    end
    W.G.sweep()
    FindAllOf = nil
    assert(turning.destroys == 1 and still.destroys == 0 and other.destroys == 0, 'a turning widget quad goes; a quad that does not turn, or in another material, stays')
    assert(faces.destroys == 1 and foreign.destroys == 0, 'a widget billboard goes; another material\'s stays')
    assert(has(W, '2 glyph(s) left by an earlier load taken away'))
    print('PASS: sweep: turning widget quads and widget billboards of an earlier load taken away, nothing else')
end

-- 14. The wire: op 0x23 carries the look, op 0x22 the shape ---------------------------------------------------------------------
do
    local W = machine()
    local G = W.G
    assert(G.OP == 0x22 and G.LOOK_OP == 0x23)
    local code = G.lookCode({size = 8, height = 45, brightness = 120, face = false})
    local g = G.encodeLook(0xFFFFFFFE, code)
    assert(g.A == 0x47475323 and g.B == -2 and g.C == code and g.D == 0, 'op 0x23: the fingerprint signed, the look in C')
    local d = G.decode(g)
    assert(d and d.op == 0x23 and d.fingerprint == 0xFFFFFFFE and d.look == code and d.shape == nil, 'decoded as a look request')
    d = G.decode(G.encode(5, 3))
    assert(d.op == 0x22 and d.shape == 3 and d.look == nil, 'a shape request is still one')
    assert(G.decode(G.encodeLook(5, 0)).look == 0, 'the default look can be asked for')
    local bad, why = G.decode({A = 0x47475323, B = 1, C = G.LOOKS, D = 0})
    assert(bad == nil and why == 'out of range', 'ours but no look')
    local faint = G.lookCode({size = 20, opacity = 20})
    assert(faint >= 1701 and G.decode(G.encodeLook(5, faint)).look == faint and G.decode(G.encodeLook(5, G.LOOKS - 1)).look == G.LOOKS - 1, 'a look with its opacity: past the 0.2.6 range, taken')
    bad, why = G.decode({A = 0x47475323, B = 1, C = 5, D = 1})
    assert(bad == nil and why == 'out of range', 'D is 0')
    bad, why = G.decode({A = 0x47475323, B = 'x', C = 5, D = 0})
    assert(bad == nil and why == 'unreadable')
    assert(G.decode({A = 0x47475324, B = 1, C = 1, D = 0}) == nil and G.decode({A = 0x47475320, B = 1, C = 1, D = 0}) == nil, 'other ops are not ours')
    assert(not pcall(G.encodeLook, 1, G.LOOKS) and not pcall(G.encodeLook, 1, -1) and not pcall(G.encodeLook, 1, 1.5), 'the encoder refuses a number that is no look')
    -- no older router reads it as a colour, a group or a setting
    local E = W.E
    local C = dofile(root .. 'src/colors.lua')(withUtil(E))
    local Stand = dofile(root .. 'src/stand.lua')(withUtil({root = '/nonexistent/', fs = fs, config = {}, valid = valid, log = E.log,
        guard = function(_, fn) return pcall(fn) end, objects = E.objects, preview = E.preview}))
    assert(C.decode(g) == nil and Stand.decode(g) == nil and Stand.decodeSetting(g) == nil and G.decode(C.encode(77, 5)) == nil, 'op 0x23 crosses no other router')
    print('PASS: the wire: op 0x23 carries the look, 0x22 the shape, each strict, neither read by the other routers')
end

-- 15. The look on the server: the file, the request, the record -----------------------------------------------------------------
do
    files = {}
    local W = machine()
    local G = W.G
    local STATE = root .. 'base-glyph.txt'
    -- the file: a look is its values in the line, a line without one is the default look
    local look = {size = 16, height = 35, brightness = 60, face = false}
    local code = G.lookCode(look)
    assert(G.lookOf('1:2:3:4') == 0 and G.shapeOf('1:2:3:4') == 0)
    local ok, changed = G.set('1:2:3:4', 4)
    assert(ok and changed and G.lookOf('1:2:3:4') == 0, 'a pick alone leaves the default look')
    ok, changed = G.setLook('1:2:3:4', code)
    assert(ok and changed and G.lookOf('1:2:3:4') == code and G.shapeOf('1:2:3:4') == 4, 'the look is set, the shape kept')
    assert(select(2, G.setLook('1:2:3:4', code)) == false, 'the same look changes nothing')
    G.set('2:2:3:4', 1)                                         -- no look: a two-field line
    G.setLook('3:3:3:3', G.lookCode({size = 20}))               -- no glyph, a look: kept under "off"
    assert(G.save())
    local text = files[STATE]
    assert(text:find('glyph 1:2:3:4 tower_forest 16.35.60.0\n', 1, true), 'a look is written as its values: ' .. text)
    assert(text:find('glyph 2:2:3:4 camp\n', 1, true), 'without a look: the two-field line')
    assert(text:find('glyph 3:3:3:3 off 20.35.100.1\n', 1, true), 'a base with no glyph keeps its look under off: unset fields are written as the defaults')
    local again = machine().G
    assert(again.shapeOf('1:2:3:4') == 4 and again.lookOf('1:2:3:4') == code, 'round trip: shape and look')
    assert(again.lookOf('2:2:3:4') == 0 and again.shapeOf('2:2:3:4') == 1, 'a two-field line reads as the default look')
    assert(again.shapeOf('3:3:3:3') == 0 and again.readLook(again.lookOf('3:3:3:3')).size == 20, 'off with a look')
    -- a pick afterwards keeps the look; Off keeps it too; a look back to the default code removes it from the file
    again.set('1:2:3:4', 10)
    assert(again.lookOf('1:2:3:4') == code and files[STATE]:find('glyph 1:2:3:4 arena_bronze 16.35.60.0', 1, true), 'a new pick keeps the look')
    again.set('1:2:3:4', 0)
    assert(again.lookOf('1:2:3:4') == code and files[STATE]:find('glyph 1:2:3:4 off 16.35.60.0', 1, true), 'Off keeps the look')
    again.setLook('1:2:3:4', 0)
    assert(not files[STATE]:find('1:2:3:4', 1, true), 'no glyph and the default look: no line')
    -- a failed write gives the look back
    failWrite = true
    local kept, ch = again.setLook('5:5:5:5', code)
    failWrite = false
    assert(kept == false and ch == nil and again.lookOf('5:5:5:5') == 0, 'not saved: not changed')
    -- other lines: a garbled look skips the line, an old file loads, values off the steps are put on them
    files[STATE .. '.bak'] = nil
    files[STATE] = table.concat({'; header', 'glyph 1:1:1:1 guild 12.25.100.1', 'glyph 2:2:2:2 guild 12.25.100', 'glyph 3:3:3:3 guild 13.26.101.0',
        'glyph 4:4:4:4 guild 12.25.100.2', 'glyph 5:5:5:5 guild x', 'glyph 6:6:6:6 camp'}, '\n')
    local l = machine().G
    assert(l.shapeOf('1:1:1:1') == 2 and l.readLook(l.lookOf('1:1:1:1')).size == 12, 'a look of defaults loads')
    assert(l.shapeOf('2:2:2:2') == 0 and l.shapeOf('4:4:4:4') == 0 and l.shapeOf('5:5:5:5') == 0, 'a garbled look token skips the line')
    local third = l.readLook(l.lookOf('3:3:3:3'))
    assert(l.shapeOf('3:3:3:3') == 2 and third.size == 12 and third.height == 25 and third.brightness == 100 and third.face == false, 'off-step values snap to their steps')
    assert(l.shapeOf('6:6:6:6') == 1 and l.lookOf('6:6:6:6') == 0, 'the first build\'s line: the default look')
    files = {}
    print('PASS: base-glyph.txt: glyph <base> <id> [<look>], two fields read as the default look, off keeps a look, a pick keeps it, a failed write undoes it, garbage skipped')
end

-- 16. Op 0x23 on the server: validated like 0x22, keeps the shape; 0x22 keeps the look -------------------------------------------
do
    files = {}
    local W = machine()
    local G = W.G
    local k1, p1 = W.addBase(1)
    local fp = 1 ~ 2 ~ 3 ~ 4
    local mine = {guildId = GUILD}
    local code = G.lookCode({size = 18, height = 20, brightness = 40, face = false})
    local look = G.encodeLook(fp, code)
    assert(G.onRequest(mine, {A = 0x47475324, B = 1, C = 1, D = 0}) == nil, 'another op is not ours')
    -- refused like a shape: no guild, bad fields, another guild's base, no match, several, off, unsaved
    assert(G.onRequest({}, look) == false and has(W, 'without a readable guild'))
    assert(G.onRequest(mine, {A = 0x47475323, B = fp, C = G.LOOKS, D = 0}) == false and has(W, 'was refused: out of range'))
    assert(G.onRequest(mine, {A = 0x47475323, B = fp, C = 5, D = 3}) == false)
    assert(G.onRequest(mine, {A = 0x47475323, B = 'x', C = 5, D = 0}) == false and has(W, 'was refused: unreadable'))
    assert(G.onRequest({guildId = '9:9:9:9'}, look) == false, 'a base of another guild')
    assert(G.onRequest(mine, G.encodeLook(fp ~ 1, code)) == false and has(W, 'not a base of this guild'))
    assert(G.lookOf(k1) == 0 and not files[root .. 'base-glyph.txt'], 'a refusal changes and writes nothing')
    W.config.baseGlyphs = false
    assert(G.onRequest(mine, look) == false and has(W, 'glyphs are off'))
    W.config.baseGlyphs = nil
    failWrite = true
    assert(G.onRequest(mine, look) == false and G.lookOf(k1) == 0 and has(W, 'not saved'))
    failWrite = false
    -- taken: a base with no glyph yet keeps the look; the record is made by the next pass, in the request nothing is constructed
    assert(G.onRequest(mine, look) == true and G.lookOf(k1) == code and G.shapeOf(k1) == 0)
    assert(W.attached == 0, 'nothing is constructed inside the request hook')
    assert(has(W, 'now has the look 18.20.40.0'))
    G.serve()
    local record = p1.components[1]
    assert(record.RelativeLocation.X == 32 * code and record.RelativeLocation.Y == 1, 'the record carries shape 0 and the look')
    -- a shape afterwards keeps the look; the look afterwards keeps the shape
    assert(G.onRequest(mine, G.encode(fp, 1)) == true and G.shapeOf(k1) == 1 and G.lookOf(k1) == code)
    assert(record.RelativeLocation.X == 1 + 32 * code, '0x22 keeps the look: X = 1 + 32 * look')
    local code2 = G.lookCode({size = 6, height = 45, brightness = 120, face = true})
    local logged = #W.logs
    assert(G.onRequest(mine, G.encodeLook(fp, code2)) == true and G.shapeOf(k1) == 1 and G.lookOf(k1) == code2)
    assert(record.RelativeLocation.X == 1 + 32 * code2 and #W.logs == logged + 1, '0x23 keeps the shape, updates the record in place at once')
    logged = #W.logs
    assert(G.onRequest(mine, G.encodeLook(fp, code2)) == true and #W.logs == logged, 'the same look again: taken, nothing to say')
    -- Off keeps the look in the record
    assert(G.onRequest(mine, G.encode(fp, 0)) == true and record.RelativeLocation.X == 32 * code2)
    -- the default look: 0 clears it
    assert(G.onRequest(mine, G.encodeLook(fp, 0)) == true and G.lookOf(k1) == 0 and record.RelativeLocation.X == 0)
    -- the record reads back through the module: a glyph, a look
    G.onRequest(mine, G.encode(fp, 1)); G.onRequest(mine, G.encodeLook(fp, code))
    local shape, mask, got = G.readRecord(record.RelativeLocation)
    assert(shape == 1 and mask == 1 and got.size == 18 and got.height == 20 and got.brightness == 40 and got.face == false)
    -- it lasts: a restart serves the same record
    local again = machine()
    local k2 = again.addBase(1)
    again.G.serve()
    assert(again.palboxes[k2].components[1].RelativeLocation.X == 1 + 32 * code, 'the file brings the look back after a restart')
    -- display only: the player's switches never touch serving
    W.config.showBaseGlyphs = false; W.config.showBaseColors = false
    assert(G.onRequest(mine, G.encodeLook(fp, code2)) == true and G.lookOf(k1) == code2, 'a host who hides glyphs still takes a guest\'s request')
    G.serve()
    assert(record.RelativeLocation.X == 1 + 32 * code2 and record.alive, 'and still serves the record')
    W.config.showBaseGlyphs, W.config.showBaseColors = nil, nil
    -- a number with no opacity digit (a 0.2.6 client, or one that has not found the band record) keeps the base's opacity
    assert(G.onRequest(mine, G.encodeLook(fp, G.lookCode({size = 18, height = 20, brightness = 40, face = false, opacity = 60}))) == true)
    assert(G.readLook(G.lookOf(k1)).opacity == 60)
    local old = G.legacyCode(G.lookCode({size = 10, height = 45, brightness = 120, face = true, opacity = 100}))
    assert(old < G.LEGACY_LOOKS)
    assert(G.onRequest(mine, G.encodeLook(fp, old)) == true and has(W, 'now has the look 10.45.120.1.60'))
    local kept = G.readLook(G.lookOf(k1))
    assert(kept.size == 10 and kept.height == 45 and kept.brightness == 120 and kept.face == true and kept.opacity == 60,
        'an old client\'s change goes through and the opacity another member chose stays')
    assert(G.onRequest(mine, G.encodeLook(fp, 0)) == true and G.lookOf(k1) == 3 * G.LEGACY_LOOKS, 'the old default look keeps it too')
    assert(G.onRequest(mine, G.encodeLook(fp, G.lookCode({size = 10, height = 45, brightness = 120, face = true, opacity = 100}))) == true
        and G.readLook(G.lookOf(k1)).opacity == 100, 'a new client choosing solid gets solid')
    -- a base that never chose an opacity: a change without one (the card sends every change but an Opacity one without it)
    -- leaves it unchosen, so the file keeps four values and a default that changes still moves it (PK, 15 Dec 2026)
    G.setLook(k1, G.lookCode({size = 12}))
    assert(G.onRequest(mine, G.encodeLook(fp, G.legacyCode(G.lookCode({size = 20, opacity = 60})))) == true)
    local unchosen = G.readLook(G.lookOf(k1))
    assert(G.lookOf(k1) < G.LEGACY_LOOKS and unchosen.size == 20 and unchosen.opacity == 60, 'still unchosen, drawn at the default')
    assert(G.save())
    local four = files[root .. 'base-glyph.txt']:match('glyph ' .. (k1:gsub('%-', '%%-')) .. ' [%w_]+ ([%d%.]+)\n')
    assert(four == '20.35.100.1', 'four values in the file: ' .. tostring(four))
    files = {}
    print('PASS: op 0x23: validated like 0x22, keeps the shape, the record carries it, 0x22 keeps the look, it lasts; the player\'s switches never stop serving; a look with no opacity digit keeps the base\'s opacity')
end

-- 17. The world's switches: World Settings first, config.lua for a world with no line -------------------------------------------
do
    local W = machine()
    local G = W.G
    -- main.lua gives E.worldOn; without it config.lua is the switch (the tests above)
    local world = {}
    W.E.worldOn = function(key) if world[key] ~= nil then return world[key] end return W.config[key] ~= false end
    assert(G.enabled(), 'on')
    world.baseGlyphs = false
    assert(not G.enabled(), 'the world\'s Base glyphs off: glyphs off')
    world.baseGlyphs = nil; world.baseColors = false
    assert(not G.enabled(), 'the world\'s Base colours off: no glyphs either')
    world.baseColors = nil
    W.config.baseGlyphs = false
    assert(not G.enabled(), 'a world with no line follows config.lua')
    world.baseGlyphs = true
    assert(G.enabled(), 'a world that says on wins over config.lua')
    world.baseGlyphs = nil; W.config.baseGlyphs = nil
    W.config.resetToVanilla = true; assert(not G.enabled()); W.config.resetToVanilla = nil
    -- serving follows the world's switch
    local k1, p1 = W.addBase(1)
    G.serve()
    assert(p1.components[1] and p1.components[1].alive, 'on: the record')
    world.baseGlyphs = false
    G.serve()
    assert(not p1.components[1].alive, 'off: no record stays')
    assert(G.onRequest({guildId = GUILD}, G.encode(1 ~ 2 ~ 3 ~ 4, 1)) == false and G.onRequest({guildId = GUILD}, G.encodeLook(1 ~ 2 ~ 3 ~ 4, 5)) == false, 'and every request is refused')
    -- drawing follows it too
    local C = machine({server = false})
    local cworld = {}
    C.E.worldOn = function(key) if cworld[key] ~= nil then return cworld[key] end return true end
    local box = C.addBox('box1', {3, 7})
    C.G.drawPass()
    assert(C.spawned == 1)
    cworld.baseColors = false
    C.G.drawPass()
    assert(not C.actors[1].alive and C.G.of(box) == nil, 'the world\'s colours off: the glyph goes')
    print('PASS: the world\'s Base colours / Base glyphs: glyphs need both, config.lua is the value of a world with no line, serving, requests and drawing follow')
end

-- 17. The close-range fade (PK, 13 Dec: "I'd make it fade yes"): this camera's distance in glyph widths, the tint's alpha only,
-- a write only when the step changes, nothing read when nothing is drawn -------------------------------------------------------
do
    local G = machine({server = false}).G
    -- full at 2.5 widths and beyond, a quarter at 1 width and closer, a line between, in twentieths
    assert(G.alpha(4000, 1600) == 1 and G.alpha(1600 * 2.5, 1600) == 1 and G.alpha(1e9, 1600) == 1, 'far: full')
    assert(G.alpha(1600, 1600) == 0.25 and G.alpha(0, 1600) == 0.25 and G.alpha(100, 3000) == 0.25, 'close: a quarter')
    assert(G.alpha(1600 * 1.75, 1600) == 0.65, 'half way: 0.625 on its twentieth (0.65)')
    assert(G.alpha(1600 * 2.4, 1600) == 0.95, 'just inside: 0.95')
    assert(G.alpha(nil, 1600) == 1 and G.alpha(1600, 0) == 1 and G.alpha(0 / 0, 1600) == 1 and G.alpha(1600, 0 / 0) == 1 and G.alpha('5', 1600) == 1 and G.alpha(math.huge, 1600) == 1,
        'not a usable number: full')

    local W = machine({server = false})
    G = W.G
    -- the fade alone: these records carry no opacity, so a solid default here keeps the drawn alpha the fade's (the product with
    -- the opacity, 60 % by default, has its own block below)
    G.DEFAULT.opacity = 100
    local STATICS = '/Script/Engine.Default__GameplayStatics'
    local cam = {X = 100, Y = 200, Z = 300 + 3500 + 100000}   -- 1 km over the default glyph (16 m wide, 35 m up)
    local managers, asks = 0, 0
    local manager
    local function newManager()
        managers = managers + 1
        manager = obj('CameraManager', {})
        function manager:GetCameraLocation() return {X = cam.X, Y = cam.Y, Z = cam.Z} end
        return manager
    end
    local statics = obj('GameplayStatics', {})
    function statics:GetPlayerCameraManager(context, index)
        asks = asks + 1
        assert(context and context:GetFullName():find('PalTimeManager', 1, true) and index == 0, 'the game time manager, player 0')
        return manager and manager.alive and manager or newManager()
    end
    W.assets[STATICS] = statics
    -- nothing drawn: the fast pass reads no camera
    G.fadePass()
    assert(asks == 0, 'no glyph: no camera read')
    local box = W.addBox('box1', {3, 7})
    W.colorOf[box] = 5
    G.drawPass()
    local a = W.actors[1]
    local t = a.mid.params.TintColorAndOpacity
    assert(W.spawned == 1 and t.A == 1 and managers == 1, 'far: made at full')
    local r, g, b = t.R, t.G, t.B
    local writes = a.mid.writes
    G.fadePass(); G.fadePass()
    assert(a.mid.writes == writes and asks == 3 and managers == 1, 'far and still: no write; the camera asked for fresh each pass')
    G.drawPass()
    assert(asks == 3, 'the 1 s pass asks for the camera only to make a glyph')
    -- the camera comes to one width of the glyph's centre: a quarter, the colour untouched
    cam = {X = 100 + 1600, Y = 200, Z = 300 + 3500}
    G.fadePass()
    t = a.mid.params.TintColorAndOpacity
    assert(t.A == 0.25 and t.R == r and t.G == g and t.B == b and a.mid.writes == writes + 1, 'close: a quarter, the tint kept')
    G.fadePass()
    assert(a.mid.writes == writes + 1, 'the same step: no write')
    cam = {X = 100 + 1600 * 1.75, Y = 200, Z = 300 + 3500}
    G.fadePass()
    assert(a.mid.params.TintColorAndOpacity.A == 0.65 and a.mid.writes == writes + 2, 'half way')
    -- the 1 s pass keeps the fade: a new brightness changes the colour, not the alpha
    W.setRecord(box, xOf(3, {brightness = 60}), 7)
    G.drawPass()
    t = a.mid.params.TintColorAndOpacity
    assert(W.spawned == 1 and t.A == 0.65 and math.abs(t.R - r * 0.6) < 1e-9, 'brightness in place, the fade kept')
    -- a size change close by: the new actor is made at its fade, never at full first
    cam = {X = 100, Y = 200 + 1800, Z = 300 + 3500}   -- 1 width of the new 18 m glyph
    W.setRecord(box, xOf(3, {brightness = 60, size = 18}), 7)
    G.drawPass()
    local b2 = W.actors[2]
    assert(W.spawned == 2 and not a.alive and b2.mid.params.TintColorAndOpacity.A == 0.25 and b2.mid.writes == 2, 'rebuilt close: a quarter from the start (its two colour writes: the tint and the back)')
    -- face-you off: the turning quad fades the same way
    cam = {X = 100, Y = 200, Z = 300 + 3500 + 100000}
    W.setRecord(box, xOf(3, {brightness = 60, size = 18, face = false}), 7)
    G.drawPass()
    local c = W.actors[3]
    assert(c.quad and c.mid.params.TintColorAndOpacity.A == 1, 'the quad, far: full')
    cam = {X = 100, Y = 200, Z = 300 + 3500 + 1800}
    G.fadePass()
    assert(c.mid.params.TintColorAndOpacity.A == 0.25, 'the quad, close: a quarter')
    -- a material that went: no write, no error; a camera manager that went: asked again
    local w = c.mid.writes
    c.mid.alive = false
    cam = {X = 100, Y = 200, Z = 300 + 3500 + 100000}
    G.fadePass()
    assert(c.mid.writes == w, 'a stale material is not written')
    c.mid.alive = true
    manager.alive = false
    G.fadePass()
    assert(managers == 2 and c.mid.params.TintColorAndOpacity.A == 1, 'a new camera manager; far again: full')
    -- a camera manager whose location cannot be read: no fade change, no error
    function manager:GetCameraLocation() error('stale') end
    local m0 = managers
    G.fadePass()
    manager.GetCameraLocation = function() return {X = cam.X, Y = cam.Y, Z = cam.Z} end
    G.fadePass()
    assert(managers == m0, 'an unreadable location: nothing changes, the next pass reads it again')
    -- a new world: the glyphs are made again, each at its fade (the camera asked for once in that pass)
    G.forget()
    local before, asked = managers, asks
    manager.alive = true
    G.drawPass()
    assert(asks == asked + 1 and managers == before, 'after a map load: one camera read for the pass that makes the glyph again')
    -- no camera (loading): the fast pass does nothing, a new glyph is made at full
    W.assets[STATICS] = nil
    G.forget()
    G.fadePass()
    local box2 = W.addBox('box2', {3, 7})
    G.drawPass()
    local last = W.actors[#W.actors]
    assert(last.mid.params.TintColorAndOpacity.A == 1, 'no camera: full')
    -- the player's switch takes the glyphs away: nothing to fade, no camera read
    W.config.showBaseGlyphs = false
    G.drawPass()
    W.assets[STATICS] = obj('GameplayStatics', {GetPlayerCameraManager = function() asks = asks + 1; return newManager() end})
    local n = asks
    G.fadePass()
    assert(asks == n, 'no glyph drawn: no camera read')
    W.config.showBaseGlyphs = nil
    -- a dedicated server draws nothing, so it fades nothing
    local D = machine({server = true, dedicated = true})
    D.assets[STATICS] = obj('GameplayStatics', {GetPlayerCameraManager = function() error('a dedicated server reads no camera') end})
    D.addBox('box1', {3, 7})
    D.G.drawPass(); D.G.fadePass()
    assert(D.spawned == 0)
    print('PASS: the close-range fade: full at 2.5 widths, a quarter at 1, twentieths between; the alpha only, a write per step, kept by the 1 s pass, a glyph rebuilt close made at its fade, the quad too, stale handles, a new world, no camera, nothing drawn reads nothing')
end

-- 18. The band record for the list's shapes (38 since 14 Dec) (PK, 13 Dec 2026): X = shape + 64 * look, Y = the mask's 24 low bits, Z = 13 100 000 + the
-- rest; the 0.2.6 record beside it; older decoders refuse the band -------------------------------------------------------
do
    local W = machine()
    local G, E = W.G, W.E
    local N = #G.LIST
    local TOP = (1 << N) - 1
    local masks = {0, 1, 5, 0xFFFF, 0x10000, (1 << 24) - 1, 1 << 24, (1 << 24) | 7, 1 << (N - 1), TOP}
    local function exact(n) return n == math.floor(n) and n >= 0 and n < 2 ^ 24 end
    for shape = 0, N do
        for _, mask in ipairs(masks) do
            for _, look in ipairs({0, 1, G.lookCode({size = 20, height = 80, brightness = 60, face = false}),
                G.lookCode({size = 20, height = 80, brightness = 60, face = false, opacity = 40}), G.LOOKS - 1}) do
                local at = G.bandRecord(shape, mask, look)
                assert(exact(at.X) and exact(at.Y) and exact(at.Z) and at.Z >= 13100000 and at.Z <= 13165535, 'every number whole and under 2^24')
                assert(at.X == shape + 64 * look and at.Y == mask & 0xFFFFFF and at.Z == 13100000 + (mask >> 24))
                local s2, m2, l2 = G.readBand({X = at.X + 0.0, Y = at.Y + 0.0, Z = at.Z + 0.0}, N)
                assert(s2 == shape and m2 == mask and G.sameLook(l2, G.readLook(look)), 'round trip: ' .. shape .. ' ' .. mask .. ' ' .. look)
                -- the 0.2.6 record beside it: a shape past 16 is no glyph, the mask its 16 low bits, the look kept
                local old = G.record(shape, mask, look)
                assert(old.Z == 13000003 and old.X == (shape <= 16 and shape or 0) + 32 * (look % 1701) and old.Y == mask & 0xFFFF and exact(old.X))
                local s3, m3, l3 = G.readLegacy(old)
                assert(s3 == (shape <= 16 and shape or 0) and m3 == mask & 0xFFFF and G.sameLook(l3, G.readLook(look % 1701)), 'the look without its opacity')
                -- either one through readRecord; neither reader takes the other's
                assert(G.readRecord(at, N) == shape and G.readRecord(old) == s3)
                assert(G.readLegacy(at) == nil and G.readBand(old, N) == nil)
            end
        end
    end
    assert(G.bandRecord(N, TOP, G.LOOKS - 1).X == N + 64 * 10205 and G.bandRecord(N, TOP, G.LOOKS - 1).X < 2 ^ 24 and G.bandRecord(N, TOP).Z == 13100000 + (TOP >> 24))
    -- strict: a shape past the list, a mask bit past it, a look out of range, Y of 2^24, a Z outside the band, fractions
    local bad = {
        {X = N + 1, Y = 0, Z = 13100000}, {X = 63, Y = 0, Z = 13100000}, {X = 64 * 10206, Y = 0, Z = 13100000}, {X = -1, Y = 0, Z = 13100000},
        {X = 1, Y = 1 << 24, Z = 13100000}, {X = 1, Y = -1, Z = 13100000}, {X = 1, Y = 0, Z = 13100000 + (1 << (N - 24))},
        {X = 1, Y = 0, Z = 13099999}, {X = 1, Y = 0, Z = 13165536}, {X = 1, Y = 0, Z = 13000003}, {X = 1, Y = 0, Z = 13000001},
        {X = 1.5, Y = 0, Z = 13100000}, {X = 1, Y = 0.5, Z = 13100000}, {X = 1, Y = 0, Z = 13100000.5}, {X = 0 / 0, Y = 0, Z = 13100000},
        {X = '1', Y = 0, Z = 13100000}, {X = 1, Z = 13100000}, {}}
    for i, at in ipairs(bad) do assert(G.readBand(at, N) == nil, 'not a band record: ' .. i) end
    assert(G.readBand(5, N) == nil and G.readBand(nil, N) == nil)
    assert(G.readBand(setmetatable({}, {__index = function() error('unreadable') end}), N) == nil)
    -- the list's own length bounds the reader: a shape or a mask bit past it is refused
    assert(G.readBand(G.bandRecord(#G.LIST, 1)) == #G.LIST and G.readBand(G.bandRecord(#G.LIST + 1, 1)) == nil)
    assert(G.readBand(G.bandRecord(1, 1 << #G.LIST)) == nil and G.readBand(G.bandRecord(1, (1 << #G.LIST) - 1)) == 1)
    -- every older decoder refuses every band record (and the 0.2.6 record stays theirs to refuse, section 2)
    local C = dofile(root .. 'src/colors.lua')(withUtil(E))
    local S = dofile(root .. 'src/dock_sphere.lua')(withUtil(E))
    local Stand = dofile(root .. 'src/stand.lua')(withUtil({root = '/nonexistent/', fs = fs, config = {}, valid = valid, log = E.log,
        guard = function(_, fn) return pcall(fn) end, objects = E.objects, preview = E.preview}))
    local source = assert(io.open(root .. 'src/preview.lua')):read('a')
    local patched = source:gsub('    return P\nend%s*$', '    P.decode, P.extraDecode = decode, extraDecode\n    return P\nend')
    local Preview = assert(load(patched, '@src/preview.lua'))()(withUtil({range = dofile(root .. 'src/range.lua'), valid = valid, log = E.log,
        runtime = {}, objects = E.objects}))
    local Old = machine({module = 'tests/fixtures/glyph_0_2_6.lua'}).G
    for shape = 0, N do
        for _, mask in ipairs(masks) do
            for _, look in ipairs({0, 1700, G.lookCode({size = 12, opacity = 20}), G.LOOKS - 1}) do
                local at = G.bandRecord(shape, mask, look)
                local what = shape .. ' ' .. mask .. ' ' .. look
                assert(C.readRecord(at) == nil and S.readSphere(at) == nil and Stand.recordIndex(at) == nil, 'colours, dock, stand: ' .. what)
                assert(Preview.decode(at) == nil and Preview.extraDecode(at) == nil, 'preview: ' .. what)
                assert(Old.readRecord(at) == nil, 'the published 0.2.6 glyph reader: ' .. what)
                -- and the 0.2.6 reader reads the record written beside it: glyphs 1..16 as they are, a later one as none
                local s0, m0, l0 = Old.readRecord(G.record(shape, mask, look))
                assert(s0 == (shape <= 16 and shape or 0) and m0 == mask & 0xFFFF and Old.sameLook(l0, Old.readLook(look % 1701)), '0.2.6 reads: ' .. what)
            end
        end
    end
    print('PASS: the band record: 38 shapes, masks up to 2^38 - 1, every number whole under 2^24, strict; the 0.2.6 record beside it; no older decoder reads the band, the published 0.2.6 reader reads the 0.2.6 record')
end

-- 19. Clients: the band record first, the 0.2.6 record from a 0.2.6 server; a 0.2.6 client reads its own ------------------
do
    files = {}
    -- a newer server's Palbox: both records
    local W = machine({server = false})
    local G = W.G
    local box = W.addBox('box1', {3, 7})
    W.setBand(box, G.bandRecord(5, 7 | 16))
    G.drawPass()
    local a = W.actors[1]
    assert(W.spawned == 1 and a.mid.params.SlateUI.path == '/Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_2.T_prt_bossbattle_symbol_2', 'the band record is read first')
    local shape, mask, _, band = G.of(box)
    assert(shape == 5 and mask == 7 | 16 and band == true and G.server(box) == 'band', 'of: the band record, and it says so')
    -- the band record moves: the glyph follows it, the 0.2.6 one is not read
    W.setBand(box, G.bandRecord(6, 7 | 32))
    W.setRecord(box, 2, 1)
    G.drawPass()
    assert(W.spawned == 1 and a.mid.params.SlateUI.path == '/Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_3.T_prt_bossbattle_symbol_3' and G.of(box) == 6)
    -- a glyph past 16: drawn from the band record, while the 0.2.6 record says none
    local later = G.record(30, 7)
    W.setRecord(box, later.X, later.Y)
    W.setBand(box, G.bandRecord(30, 7 | (1 << 29)))
    G.drawPass()
    -- a skill icon is drawn at another share than a crest (G.fit): a new actor at its size
    assert(W.spawned == 2 and not a.alive and W.actors[2].mid.params.SlateUI.path == '/Game/Pal/Texture/UI/InGame/SkillIcon/T_icon_skill_pal_NightVision.T_icon_skill_pal_NightVision' and G.of(box) == 30, 'a new glyph drawn')
    -- a 0.2.6 server writes only the 0.2.6 record: read that one
    files = {}
    local O = machine({server = false})
    local obox = O.addBox('box1', {4, 15})
    O.G.drawPass()
    assert(O.spawned == 1 and O.actors[1].mid.params.SlateUI.path == '/Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_1.T_prt_bossbattle_symbol_1' and O.G.of(obox) == 4,
        'no band record: the 0.2.6 one')
    -- (review, 13 Dec) the card is told it is a 0.2.6 server, also with glyphs off on this machine
    assert(select(4, O.G.of(obox)) == false and O.G.server(obox) == 'legacy', 'of and server: the 0.2.6 record')
    -- the band record arrives later (the server updated): it is taken at the next search
    O.now = O.now + 5
    O.setBand(obox, O.G.bandRecord(7, 15 | 64))
    O.G.drawPass()
    assert(O.G.of(obox) == 7 and O.actors[1].mid.params.SlateUI.path == '/Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_4.T_prt_bossbattle_symbol_4')
    -- the band record is taken away (a server back on 0.2.6): while its search waits (5 s from the last one) the glyph it
    -- drew is kept; then the 0.2.6 record is read again
    O.setBand(obox, nil)
    O.now = O.now + 1
    O.G.drawPass()
    assert(O.actors[1].alive and O.actors[1].mid.params.SlateUI.path == '/Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_4.T_prt_bossbattle_symbol_4', 'kept while the search waits')
    O.now = O.now + 4
    O.G.drawPass()
    assert(O.G.of(obox) == 4 and O.actors[1].mid.params.SlateUI.path == '/Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_1.T_prt_bossbattle_symbol_1')
    -- a 0.2.6 client on a newer server: its own record, glyphs 1..16; a later one is no glyph
    files = {}
    local P = machine({server = false, module = 'tests/fixtures/glyph_0_2_6.lua'})
    local pbox = P.addBox('box1')
    local NG = machine().G
    local old = NG.record(3, (1 << 30) | 7)
    P.setRecord(pbox, old.X, old.Y, old.Z)
    P.setBand(pbox, NG.bandRecord(3, (1 << 30) | 7))
    P.G.drawPass()
    assert(P.spawned == 1 and P.actors[1].mid.params.SlateUI.path == root .. 'assets/glyphs/tower_grass.png', '0.2.6 client: glyph 3 drawn (from its own install\'s file)')
    assert(select(2, P.G.of(pbox)) == 7, '0.2.6 client: the 16 low bits of the mask')
    old = NG.record(20, 7)
    P.setRecord(pbox, old.X, old.Y, old.Z)
    P.G.drawPass()
    assert(not P.actors[1].alive and P.G.of(pbox) == 0, '0.2.6 client: a later glyph shows as none')
    -- (review, 13 Dec) this player's glyphs off: the card is still told a 0.2.6 server; no glyph record tells nothing
    files = {}
    local Q = machine({server = false})
    Q.config.showBaseGlyphs = false
    local qbox, none = Q.addBox('box1', {0, 1}), Q.addBox('box2')
    Q.G.drawPass()
    assert(Q.G.server(qbox) == 'legacy' and Q.G.server(none) == nil, 'told with this player\'s switch off; nothing without a record')
    files = {}
    print('PASS: clients read the band record first and the 0.2.6 record without it; a 0.2.6 client draws glyphs 1..16 from its own record and none for a later one')
end

-- 20. The 18 deeds of 13 Dec 2026 (the expedition's dropped 14 Dec): each opens its glyph only; a guild that has a glyph reads nothing for it; a map walk stops
-- once nothing is left to find; the lab is walked once a pass; keyed maps log a true key they do not know, once -------------
do
    local reads = {}   -- what the game was asked, by name
    local function counted(name, t)
        return setmetatable({}, {__index = function(_, k)
            local key = name .. '.' .. tostring(k)
            reads[key] = (reads[key] or 0) + 1
            return t[k]
        end})
    end
    local function mapOf(name, list)
        local items = {}
        for i, e in ipairs(list) do items[i] = counted(name .. '[' .. i .. ']', {Key = FName(e[1]), Value = e[2]}) end
        return {Items = items}
    end
    -- One world: a base of GUILD (1:2:3:4), one member, a player with the given maps and items, the guild's own parts.
    local function world(d)
        files, reads = {}, {}
        local W = machine()
        W.addBase(1)
        local guild = guildOf(W, {0})
        local live = function() return true end
        guild.CharacterTeamMission = counted('mission', {GuildExpedtionCount = 1, IsValid = live})   -- an expedition sent: no glyph since 14 Dec
        guild.Lab = counted('lab', {ResearchRepInfoArray = {Items = d.lab or {}}, IsValid = live})
        local maps = {}
        for name, list in pairs(d.maps or {}) do maps[name] = mapOf(name, list) end
        local inventory = {CountItemNum = function(_, item)
            local k = 'count ' .. item:ToString()
            reads[k] = (reads[k] or 0) + 1
            return (d.items or {})[item:ToString()] or 0
        end}
        W.states[#W.states + 1] = obj('PlayerState', {GuildBelongTo = guild, RecordData = counted('record', maps), InventoryData = inventory})
        W.lists.PalInvaderInfo = d.raids or {}
        W.lists.PalMapObjectModel = d.buildings or {}
        -- structure_health.lua's walk of the map objects (its own 120 s pass in game) hands each one, with its full name, to the
        -- glyphs before a serve
        local serve = W.G.serve
        W.G.serve = function()
            for i, object in ipairs(W.lists.PalMapObjectModel) do
                local ok, name = pcall(function() return object:GetFullName() end)
                W.G.visitModel(object, ok and name or 'map object ' .. i)
            end
            return serve()
        end
        return W, guild
    end
    local function building(id, guild, concrete)
        return obj('MapObject', {BuildObjectId = FName(id), GroupIdBelongTo = guild or {A = 1, B = 1, C = 1, D = 1},
            GetConcreteModel = function() return obj('Concrete', concrete) end})
    end
    local function bit(id) local G = G0; for i, s in ipairs(G.LIST) do if s.id == id then return 1 << (i - 1) end end end
    local cases = {
        {'swords', {maps = {FindAreaFlag = {{'Area_Desert_01', true}, {'PvP_Arena_Entrance', true}}}}},
        {'wreath', {maps = {TowerBossDefeatFlag = {{'BOSS_BATTLE_NAME_WorldTreeBoss', true}}}}},
        {'skull', {maps = {RaidBossDefeatCount = {{'RaidBoss_A', 0}, {'RaidBoss_B', 2}}}}},
        {'shield', {raids = {obj('Invader', {BaseCampId = {A = 9, B = 9, C = 9, D = 9}}), obj('Invader', {BaseCampId = {A = 1, B = 2, C = 3, D = 4}})}}},
        {'claws', {items = {PredatorCrystal = 1}}},
        {'strike', {maps = {NormalBossDefeatFlag = {{'Grass_FBOSS_3', false}, {'Grass_FBOSS_4', true}}}}},
        {'swirl', {maps = {FindAreaFlag = {{'Area_UndergroundCave_03', true}}}}},
        {'chest', {maps = {ItemPickupObtainForInstanceFlag = {{'A1B2C3', true}}}}},
        {'keyhole', {maps = {NormalBossDefeatFlag = {{'81_1_Grass_FBOSS_15', true}}}}, 'strike'},
        {'nest', {buildings = {building('BreedFarm', nil, {SpawnedEggInstanceIds = {}}), building('BreedFarm', {A = 5, B = 5, C = 5, D = 5}, {SpawnedEggInstanceIds = {1}}),
            building('BreedFarm', nil, {SpawnedEggInstanceIds = {7}})}}},
        {'wheat', {buildings = {building('FarmBlockV2_wheet', nil, {CurrentState = 2}), building('FarmBlockV2_wheet', nil, {CurrentState = 4})}}},
        {'revive', {items = {PalRevive = 3}}},
        {'handshake', {maps = {NpcItemTradeFlag = {{'Trade_1', true}}}}},
        {'moon_eye', {maps = {NormalBossDefeatFlag = {{'Sakura_Purple_D_LilyQueen_Dark', true}}}}, 'strike'},
        {'beam_star', {maps = {RelicObtainForInstanceFlag_SphereHoming = {{'R1', true}}}}},
        {'snowflake', {maps = {FindAreaFlag = {{'Area_Frost_North', true}}}}},
        {'bulb', {lab = {{ResearchId = FName('GG_Color_Red'), WorkAmount = 10, RequiredWorkAmount = 10},
            {ResearchId = FName('Tech_Unlock_Sword'), WorkAmount = 3, RequiredWorkAmount = 5}, {ResearchId = FName('Tech_Unlock_Bow'), WorkAmount = 5, RequiredWorkAmount = 5}}}},
        {'feather', {maps = {RelicObtainForInstanceFlag_GliderSpeed = {{'R2', true}}}}},
    }
    assert(#cases == 18)   -- 22 new glyphs, four of them free
    for _, c in ipairs(cases) do
        local W = world(c[2])
        W.G.serve()
        local want = FREE | bit(c[1]) | (c[3] and bit(c[3]) or 0)
        assert(W.G.maskOf(GUILD) == want, c[1] .. ': its glyph only, got ' .. string.format('%x', W.G.maskOf(GUILD)) .. ' wanted ' .. string.format('%x', want))
        assert(count(W, 'earned ' .. c[1]) == 1 and files[root .. 'base-glyph.txt']:find('unlock ' .. GUILD .. ' ' .. c[1] .. '\n', 1, true), c[1] .. ': logged and saved')
        -- the record carries it to the clients, in the band record
        local band = W.palboxes['1:2:3:4'].components[2]
        assert(select(2, W.G.readBand(band.RelativeLocation)) == want, c[1] .. ': on the band record')
    end
    -- what opens nothing: false flags, counts of 0, no items, an egg-less farm, wheat not grown, only colours researched
    do
        local W = world({maps = {FindAreaFlag = {{'PvP_Arena', false}, {'Area_Frost', false}}, RaidBossDefeatCount = {{'B', 0}},
            NormalBossDefeatFlag = {{'81_1_grass_FBOSS_15', false}}, ItemPickupObtainForInstanceFlag = {{'X', false}},
            TowerBossDefeatFlag = {{'BOSS_BATTLE_NAME_WorldTreeBoss', false}}},
            items = {PredatorCrystal = 0}, buildings = {building('BreedFarm', nil, {SpawnedEggInstanceIds = {}}), building('FarmBlockV2_wheet', nil, {CurrentState = 1}),
                building('FarmBlockV2_tomato', nil, {CurrentState = 4})},
            lab = {{ResearchId = FName('GG_Color_Red'), WorkAmount = 10, RequiredWorkAmount = 10}, {ResearchId = FName('Tech_Zero'), WorkAmount = 0, RequiredWorkAmount = 0}},
            raids = {obj('Invader', {BaseCampId = {A = 8, B = 8, C = 8, D = 8}})}})
        W.G.serve()
        assert(W.G.maskOf(GUILD) == FREE and not has(W, 'earned'), 'nothing earned')
    end
    -- wheat as text, as an enum may read
    do
        local W = world({buildings = {building('FarmBlockV2_wheet', nil, {CurrentState = 'EPalFarmCropState::Growup'})}})
        W.G.serve()
        assert(W.G.unlocked(W.G.maskOf(GUILD), 27), 'Growup as text')
    end
    -- a guild that has a glyph reads nothing for it: everything earned, nothing asked of the game
    do
        local W, guild = world({maps = {FindAreaFlag = {{'PvP_Arena', true}}, TowerBossDefeatFlag = {}, ArenaSoloClearCount = {}, NormalBossDefeatFlag = {}},
            items = {PredatorCrystal = 1}, buildings = {building('BreedFarm', nil, {SpawnedEggInstanceIds = {1}})},
            raids = {obj('Invader', {BaseCampId = {A = 1, B = 2, C = 3, D = 4}})}})
        for shape = 2, #W.G.LIST do W.G.unlock(GUILD, shape) end
        reads, W.listed = {}, {}
        W.G.serve()
        assert(next(reads) == nil, 'read for a glyph already earned: ' .. tostring(next(reads)))
        assert(not W.listed.PalMapObjectModel and not W.listed.PalInvaderInfo, 'no map object walk, no raid list')
    end
    -- the same, one map at a time: strike earned, the alpha map is still read for keyhole and moon_eye; all three earned, not
    do
        local W = world({maps = {NormalBossDefeatFlag = {{'Some_FBOSS_1', true}}}})
        W.G.unlock(GUILD, 22)
        W.G.serve()
        assert((reads['record.NormalBossDefeatFlag'] or 0) == 1, 'keyhole and moon_eye still wanted: read')
        W.G.unlock(GUILD, 25); W.G.unlock(GUILD, 30)
        reads = {}
        W.G.serve()
        assert(reads['record.NormalBossDefeatFlag'] == nil, 'all three earned: not read')
        assert(reads['count PredatorCrystal'] == 1 and reads['count PalRevive'] == 1, 'the items not earned are counted')
        assert(reads['lab.ResearchRepInfoArray'] == 1, 'the guild\'s own still read')
        assert(reads['mission.GuildExpedtionCount'] == nil, 'the expedition count is never read (no glyph since 14 Dec)')
    end
    -- a walk stops at its first match when that was the last shape wanted; the items after it are never read
    do
        local W = world({maps = {FindAreaFlag = {{'Area_A', true}, {'Area_UndergroundCave_1', true}, {'Area_B', true}, {'Area_C', true}}}})
        W.G.unlock(GUILD, 17); W.G.unlock(GUILD, 32)   -- swords and snowflake: only the cave is wanted
        W.G.serve()
        assert(W.G.unlocked(W.G.maskOf(GUILD), 23) and reads['FindAreaFlag[2].Key'] == 1, 'the cave found')
        assert(reads['FindAreaFlag[3].Key'] == nil and reads['FindAreaFlag[4].Key'] == nil, 'and the walk stopped there')
        -- the first unknown true key is logged once, however often the map is read; the map's other keys never
        assert(count(W, "FindAreaFlag record key 'Area_A' is true and names no glyph") == 1)
        W.G.serve(); W.G.serve()
        assert(count(W, "FindAreaFlag record key 'Area_A'") == 1 and count(W, "'Area_UndergroundCave_1' is true") == 0)
    end
    -- a walk over many unknown keys (nothing found, the whole map read, every pass) logs one line for the map, not one a key
    do
        local W = world({maps = {FindAreaFlag = {{'Area_A', true}, {'Area_B', true}, {'Area_C', true}}}})
        W.G.serve(); W.G.serve()
        assert(reads['FindAreaFlag[3].Key'] ~= nil, 'the whole map was walked')
        assert(count(W, "FindAreaFlag record key 'Area_A' is true") == 1, 'the first unknown key')
        assert(count(W, "'Area_B'") == 0 and count(W, "'Area_C'") == 0, 'one line per map, not one per key')
    end
    -- (14 Dec, perf audit) a map of 50 unknown true keys, read on 10 more passes: the log text is built once, not on each pass
    do
        local items = {}
        for i = 1, 50 do items[i] = {'Area_Unknown_' .. i, true} end
        local W = world({maps = {FindAreaFlag = items}})
        W.G.serve()
        local real, formats = string.format, 0
        string.format = function(f, ...) if type(f) == 'string' and f:find('record key', 1, true) then formats = formats + 1 end return real(f, ...) end
        for _ = 1, 10 do W.G.serve() end
        string.format = real
        assert(formats == 0, 'no log text built after the first pass: ' .. formats)
        assert(count(W, "FindAreaFlag record key 'Area_Unknown_1' is true") == 1 and count(W, "'Area_Unknown_2'") == 0)
    end
    do
        local W = world({maps = {NormalBossDefeatFlag = {{'Grass_FBOSS_4', true}, {'Grass_FBOSS_5', false}}, TowerBossDefeatFlag = {{'BOSS_BATTLE_NAME_MoonBoss', true}}}})
        W.G.serve(); W.G.serve(); W.G.serve()
        assert(count(W, "NormalBossDefeatFlag record key 'Grass_FBOSS_4' is true and names no glyph") == 1, 'an alpha key not chained or night: once')
        assert(count(W, "'Grass_FBOSS_5'") == 0, 'a false key is not logged')
        assert(count(W, "TowerBossDefeatFlag record key 'BOSS_BATTLE_NAME_MoonBoss'") == 1, 'an unknown tower: once')
    end
    -- the lab: one walk a pass per guild, even when the guild is listed twice, stopped at the first finished research
    do
        local items = {}
        for i = 1, 185 do items[i] = counted('research' .. i, {ResearchId = FName('Tech_' .. i), WorkAmount = i == 3 and 5 or 0, RequiredWorkAmount = 5}) end
        local W, guild = world({lab = items})
        W.guilds[#W.guilds + 1] = guild
        W.G.serve()
        assert(reads['lab.ResearchRepInfoArray'] == 1, 'the lab read once in the pass')
        assert(reads['research3.ResearchId'] == 1 and reads['research4.ResearchId'] == nil, 'stopped at the first finished one')
        assert(W.G.unlocked(W.G.maskOf(GUILD), 34))
        reads = {}
        W.G.serve()
        assert(reads['lab.ResearchRepInfoArray'] == nil, 'earned: the lab is not read again')
        -- none finished: the whole list, once a pass, no more than 256 entries
        local more = {}
        for i = 1, 300 do more[i] = counted('r' .. i, {ResearchId = FName('Tech_' .. i), WorkAmount = 0, RequiredWorkAmount = 5}) end
        local V, g2 = world({lab = more})
        V.guilds[#V.guilds + 1] = g2
        V.G.serve()
        assert(reads['lab.ResearchRepInfoArray'] == 1 and reads['r256.ResearchId'] == 1 and reads['r257.ResearchId'] == nil, 'one walk, 256 at most')
        -- (review, 13 Dec) a whole walk that found nothing rests the lab 60 s: the next passes read none of it
        reads = {}
        V.now = V.now + 5; V.G.serve()
        V.now = V.now + 50; V.G.serve()
        assert(reads['lab.ResearchRepInfoArray'] == nil and reads['r1.ResearchId'] == nil, 'nothing finished: the lab rests')
        V.now = V.now + 5; V.G.serve()
        assert(reads['lab.ResearchRepInfoArray'] == 1, 'after 60 s it is walked again')
        more[2] = counted('r2', {ResearchId = FName('Tech_2'), WorkAmount = 5, RequiredWorkAmount = 5})
        V.now = V.now + 60; V.G.serve()
        assert(V.G.unlocked(V.G.maskOf(GUILD), 34), 'a research finished meanwhile opens the bulb at the next walk')
    end
    -- (review, 13 Dec) a guild with no base on this machine is not read at all (a dedicated server keeps every player's solo
    -- guild); a stale lab is not read further
    do
        local W = world({})
        local items = {}
        for i = 1, 185 do items[i] = counted('far' .. i, {ResearchId = FName('Tech_' .. i), WorkAmount = 0, RequiredWorkAmount = 5}) end
        local far = guildOf(W, {0, 0}, {A = 8, B = 8, C = 8, D = 8})
        far.Lab = counted('farLab', {ResearchRepInfoArray = {Items = items}, IsValid = function() return true end})
        W.G.serve()
        assert(reads['farLab.ResearchRepInfoArray'] == nil and reads['far1.ResearchId'] == nil, 'a base-less guild: no lab read')
        assert(W.G.maskOf('8:8:8:8') == FREE, 'and nothing earned for it')
        assert(reads['lab.ResearchRepInfoArray'] == 1, 'the base\'s own guild is read')
        local stale = W.guilds[1]
        stale.Lab = counted('staleLab', {ResearchRepInfoArray = {Items = items}, IsValid = function() return false end})
        W.now = W.now + 200; W.G.serve()
        assert(reads['staleLab.ResearchRepInfoArray'] == nil, 'a stale lab: its list is not read')
    end
    -- (review, 13 Dec, 14 Dec) the map objects are not walked by the glyphs: structure_health.lua hands each farm over (every
    -- 120 s in game), and the 5 s pass reads only those candidates until an egg or a crop is grown
    do
        local farm = building('BreedFarm', nil, {SpawnedEggInstanceIds = {}})
        local W = world({buildings = {farm}})
        W.G.serve()
        assert(W.listed.PalMapObjectModel == nil, 'the glyphs never list the map objects')
        for _ = 1, 23 do W.now = W.now + 5; W.G.serve() end
        assert(not W.G.unlocked(W.G.maskOf(GUILD), 26) and W.listed.PalMapObjectModel == nil, 'no egg yet: nothing found, no walk')
        farm.GetConcreteModel = function() return obj('Concrete', {SpawnedEggInstanceIds = {1}}) end
        W.now = W.now + 5; W.G.serve()
        assert(W.G.unlocked(W.G.maskOf(GUILD), 26) and W.listed.PalMapObjectModel == nil, 'the egg found at the next 5 s pass, still no walk')
    end
    -- (review, 14 Dec) a candidate is kept as the same object, not as a valid handle: a dismantled farm's memory taken by
    -- another model (another guild's Breeding Farm with an egg, a grown berry plot) reads valid, yet earns nothing for the
    -- candidate's guild, is dropped and is not read again
    do
        local farm = building('BreedFarm', nil, {SpawnedEggInstanceIds = {}})
        local field = building('FarmBlockV2_wheet', nil, {CurrentState = 1})
        local W = world({buildings = {farm, field}})
        W.G.serve()
        assert(not W.G.unlocked(W.G.maskOf(GUILD), 26) and not W.G.unlocked(W.G.maskOf(GUILD), 27), 'no egg, no crop yet')
        W.lists.PalMapObjectModel = {}   -- the 5 s passes before the next structure walk
        local concreteReads = 0
        farm.fullName = 'MapObject_OtherGuildBreedFarm'
        farm.GetConcreteModel = function() concreteReads = concreteReads + 1; return obj('Concrete', {SpawnedEggInstanceIds = {1}}) end
        field.fullName = 'MapObject_BerryPlot'
        field.GetConcreteModel = function() concreteReads = concreteReads + 1; return obj('Concrete', {CurrentState = 4}) end
        for _ = 1, 3 do W.now = W.now + 5; W.G.serve() end
        assert(not W.G.unlocked(W.G.maskOf(GUILD), 26), 'an egg in the model now at the farm\'s address: no nest')
        assert(not W.G.unlocked(W.G.maskOf(GUILD), 27), 'a crop grown in the model now at the field\'s address: no wheat')
        assert(concreteReads == 0, 'the other models are dropped, never read: ' .. concreteReads)
        print('PASS: a candidate whose address another model took earns nothing and is dropped')
    end
    -- the map objects: visited only while a guild of an own base lacks the nest or the wheat, and no further once none does
    do
        local W = world({buildings = {building('BreedFarm', nil, {SpawnedEggInstanceIds = {1}}), building('FarmBlockV2_wheet', nil, {CurrentState = 3}),
            counted('late', {BuildObjectId = FName('BreedFarm'), IsValid = function() return true end})}})
        W.G.serve()
        assert(W.G.unlocked(W.G.maskOf(GUILD), 26) and W.G.unlocked(W.G.maskOf(GUILD), 27))
        reads, W.listed = {}, {}
        W.G.serve()
        assert(reads['late.BuildObjectId'] == nil, 'the visit stopped once no guild needed anything')
        assert(not W.listed.PalMapObjectModel, 'both earned: no walk at all')
    end
    -- a farm just built may not know its build id or its guild when structure_health.lua's queued pass first hands it over:
    -- the visit asks for it again (returns true) and takes it as a candidate once both are set; any other model is not asked for
    do
        local W = world({})
        W.G.serve()
        local farm = obj('MapObject', {BuildObjectId = FName('None'), GroupIdBelongTo = {A = 0, B = 0, C = 0, D = 0}, fullName = 'new farm',
            GetConcreteModel = function() return obj('Concrete', {SpawnedEggInstanceIds = {1}}) end})
        assert(W.G.visitModel(farm, 'new farm') == true, 'no build id yet: asked for again')
        farm.BuildObjectId = FName('BreedFarm')
        assert(W.G.visitModel(farm, 'new farm') == true, 'no guild yet: asked for again')
        W.now = W.now + 5; W.G.serve()
        assert(not W.G.unlocked(W.G.maskOf(GUILD), 26), 'not a candidate before its guild is known')
        farm.GroupIdBelongTo = {A = 1, B = 1, C = 1, D = 1}
        assert(W.G.visitModel(farm, 'new farm') == nil, 'both set: taken, not asked for again')
        W.now = W.now + 5; W.G.serve()
        assert(W.G.unlocked(W.G.maskOf(GUILD), 26), 'the egg found at the next pass')
        local wall = obj('MapObject', {BuildObjectId = FName('WoodenWall'), GroupIdBelongTo = {A = 0, B = 0, C = 0, D = 0}})
        assert(W.G.visitModel(wall, 'wall') == nil, 'a wall is never asked for again')
    end
    -- (audit, 14 Dec) a world of 650 map objects: the 5 s pass between two structure walks reads only its candidates (no list,
    -- no build id read); a map load (G.forget) empties them, and the next walk fills them again
    do
        local live = function() return true end
        local list = {}
        for i = 1, 648 do list[i] = counted('model' .. i, {BuildObjectId = FName('WoodenWall'), GroupIdBelongTo = {A = 1, B = 1, C = 1, D = 1}, IsValid = live}) end
        local eggs = {}
        local farm = counted('farm', {GetFullName = function() return 'MapObject farm' end, BuildObjectId = FName('BreedFarm'), GroupIdBelongTo = {A = 1, B = 1, C = 1, D = 1}, IsValid = live,
            GetConcreteModel = function() return obj('Concrete', {SpawnedEggInstanceIds = eggs}) end})
        local field = counted('field', {GetFullName = function() return 'MapObject field' end, BuildObjectId = FName('FarmBlockV2_wheet'), GroupIdBelongTo = {A = 1, B = 1, C = 1, D = 1}, IsValid = live,
            GetConcreteModel = function() return obj('Concrete', {CurrentState = 1}) end})
        list[649], list[650] = farm, field
        local W = world({buildings = list})
        W.G.serve()   -- the structure walk hands all 650 over, then the pass
        local function idReads()
            local n = 0
            for key, count in pairs(reads) do if key:sub(-14) == '.BuildObjectId' then n = n + count end end
            return n
        end
        assert(idReads() == 650, 'the walk reads each build id once: ' .. idReads())
        W.lists.PalMapObjectModel = {}   -- the 5 s passes before the next structure walk
        reads, W.listed = {}, {}
        for _ = 1, 3 do W.now = W.now + 5; W.G.serve() end
        assert(idReads() == 0 and W.listed.PalMapObjectModel == nil, 'between walks: no list, no build id read')
        assert(not W.G.unlocked(W.G.maskOf(GUILD), 26) and not W.G.unlocked(W.G.maskOf(GUILD), 27), 'no egg, no crop: nothing earned')
        W.G.forget()
        eggs[1] = 1
        W.now = W.now + 5; W.G.serve()
        assert(not W.G.unlocked(W.G.maskOf(GUILD), 26), 'after a map load the candidates are gone: nothing read before the next walk')
        W.lists.PalMapObjectModel = list   -- the walk after the map load (structure health walks every model once)
        W.now = W.now + 5; W.G.serve()
        assert(W.G.unlocked(W.G.maskOf(GUILD), 26) and not W.G.unlocked(W.G.maskOf(GUILD), 27), 'the next walk fills them again: the egg found')
        print('PASS: 650 map objects: between walks the pass reads only its candidates; a map load empties them, the next walk refills them')
    end
    -- a raid reaching a base this machine does not own opens nothing; the base's guild is the one that earns
    do
        local W = world({raids = {obj('Invader', {BaseCampId = {A = 7, B = 7, C = 7, D = 7}})}})
        W.addBase(5, {A = 6, B = 6, C = 6, D = 6})
        W.lists.PalInvaderInfo[2] = obj('Invader', {BaseCampId = {A = 5, B = 2, C = 3, D = 4}})
        W.G.serve()
        assert(W.G.maskOf(GUILD) == FREE and W.G.unlocked(W.G.maskOf('6:6:6:6'), 20), 'the raided base\'s guild earns the shield')
    end
    -- unreadable parts are no deed and no error
    do
        local W = world({})
        W.states[1].RecordData = setmetatable({}, {__index = function() error('unreadable') end})
        W.states[1].InventoryData = setmetatable({}, {__index = function() error('unreadable') end})
        W.guilds[1].Lab = nil
        W.guilds[1].CharacterTeamMission = nil
        W.lists.PalMapObjectModel = {obj('MapObject', {})}
        W.lists.PalInvaderInfo = {obj('Invader', {})}
        W.G.serve()
        assert(W.G.maskOf(GUILD) == FREE)
    end
    files = {}
    print('PASS: the 18 new deeds: each opens its glyph only (keyhole and moon_eye with strike), saved and on the band record; nothing for false, 0 or unfinished; a glyph earned is not read again; walks stop when nothing is left; the lab once a pass; unknown true keys logged once')
end

-- 21. Opacity (PK, 13 Dec 2026: "Add a transparence slider"): the file (four values or five), the request and both records,
-- the alpha drawn = the close-range fade x the base's opacity, the brightness untouched ---------------------------------
do
    files = {}
    local STATE = root .. 'base-glyph.txt'
    -- the alpha: the fade times the opacity, solid when none is given
    local G = machine({server = false}).G
    assert(G.alpha(4000, 1600, 100) == 1 and G.alpha(4000, 1600) == 1 and G.alpha(4000, 1600, 40) == 0.4, 'far: the opacity alone')
    assert(math.abs(G.alpha(1600, 1600, 40) - 0.1) < 1e-12 and math.abs(G.alpha(1600 * 1.75, 1600, 60) - 0.65 * 0.6) < 1e-12, 'close: fade x opacity')
    assert(G.alpha(1600, 1600, 0 / 0) == 0.25 and G.alpha(1600, 1600, '40') == 0.25, 'an opacity that is not a number: the fade alone')
    for _, opacity in ipairs(G.STEPS.opacity) do
        for _, d in ipairs({0, 1600, 2000, 2800, 3600, 4000, 1e9}) do
            assert(math.abs(G.alpha(d, 1600, opacity) - G.alpha(d, 1600) * opacity / 100) < 1e-12, 'the product at ' .. d .. ' and ' .. opacity .. ' %')
        end
    end

    -- the file: five values for a base that chose an opacity (solid included), four for one that never did; all load
    local W = machine()
    G = W.G
    local faint = G.lookCode({size = 20, height = 45, brightness = 80, face = false, opacity = 60})
    G.set('1:1:1:1', 3); G.setLook('1:1:1:1', faint)
    G.set('2:2:2:2', 3); G.setLook('2:2:2:2', G.lookCode({size = 20, opacity = 100}))
    G.set('8:8:8:8', 3); G.setLook('8:8:8:8', G.lookCode({size = 20}))
    assert(G.save())
    local text = files[STATE]
    assert(text:find('glyph 1:1:1:1 tower_grass 20.45.80.0.60\n', 1, true), 'the opacity as a fifth value: ' .. text)
    assert(text:find('glyph 2:2:2:2 tower_grass 20.35.100.1.100\n', 1, true), 'a chosen solid writes its opacity: ' .. text)
    assert(text:find('glyph 8:8:8:8 tower_grass 20.35.100.1\n', 1, true), 'no opacity chosen: four values (a 0.2.6 build still reads the line)')
    local again = machine().G
    assert(again.lookOf('1:1:1:1') == faint and again.readLook(again.lookOf('2:2:2:2')).opacity == 100 and again.readLook(again.lookOf('8:8:8:8')).opacity == 60,
        'all back after a restart: the chosen solid stays solid, the unchosen one takes the default')
    files[STATE .. '.bak'] = nil
    files[STATE] = table.concat({'; header', 'glyph 1:1:1:1 guild 12.25.100.1.20', 'glyph 2:2:2:2 guild 12.25.100.1', 'glyph 3:3:3:3 guild 12.25.100.1.55',
        'glyph 4:4:4:4 guild 12.25.100.1.100', 'glyph 5:5:5:5 guild 12.25.100.1.x', 'glyph 6:6:6:6 guild 12.25.100.1.20.1', 'glyph 7:7:7:7 off 16.35.100.1.40'}, '\n')
    local l = machine().G
    local function lookAt(key) return l.readLook(l.lookOf(key)) end
    assert(l.shapeOf('1:1:1:1') == 2 and lookAt('1:1:1:1').opacity == 20 and lookAt('1:1:1:1').size == 12, 'five values')
    assert(l.shapeOf('2:2:2:2') == 2 and lookAt('2:2:2:2').opacity == 60 and l.lookOf('2:2:2:2') < 1701, 'four values: no opacity chosen, the default (60 %), a 0.2.6 look')
    assert(lookAt('3:3:3:3').opacity == 60, 'an opacity off the steps snaps to the nearest')
    assert(lookAt('4:4:4:4').opacity == 100, 'an explicit 100')
    assert(l.shapeOf('5:5:5:5') == 0 and l.shapeOf('6:6:6:6') == 0, 'a garbled or sixth value skips the line')
    assert(l.shapeOf('7:7:7:7') == 0 and lookAt('7:7:7:7').opacity == 40, 'off keeps its opacity')
    files = {}

    -- the request: the full look taken; the band record carries it, the 0.2.6 record the same look without the opacity
    W = machine()
    G = W.G
    local k1, p1 = W.addBase(1)
    local fp = 1 ~ 2 ~ 3 ~ 4
    local mine = {guildId = GUILD}
    assert(G.onRequest(mine, G.encode(fp, 1)) == true)
    assert(G.onRequest(mine, G.encodeLook(fp, faint)) == true and G.lookOf(k1) == faint and has(W, 'now has the look 20.45.80.0.60'))
    G.serve()
    local legacy, bandAt
    for _, c in pairs(p1.components) do
        local z = c.RelativeLocation and c.RelativeLocation.Z
        if z == 13000003 then legacy = c.RelativeLocation elseif z and z >= 13100000 then bandAt = c.RelativeLocation end
    end
    assert(legacy and bandAt, 'both records')
    assert(bandAt.X == 1 + 64 * faint and bandAt.X < 2 ^ 24, 'the band carries the whole look')
    assert(legacy.X == 1 + 32 * (faint % 1701) and legacy.X < 32 * 1701, 'the 0.2.6 record: the look without its opacity')
    local s, _, look = G.readRecord(bandAt)
    assert(s == 1 and look.opacity == 60 and look.size == 20 and look.face == false)
    local Old = machine({module = 'tests/fixtures/glyph_0_2_6.lua'}).G
    local s0, _, l0 = Old.readRecord(legacy)
    assert(s0 == 1 and l0.size == 20 and l0.height == 45 and l0.brightness == 80 and l0.face == false and l0.opacity == nil, 'the published 0.2.6 reader: the look, drawn solid')
    -- a 0.2.6 server refuses a look past its 1701 (its op 0x23 reader, unchanged): what the card avoids on such a server
    local OW = machine({module = 'tests/fixtures/glyph_0_2_6.lua'})
    local ok1 = OW.addBase(1)
    assert(OW.G.onRequest(mine, {A = 0x47475323, B = fp, C = faint, D = 0}) == false, 'a 0.2.6 server refuses the opacity')
    assert(OW.G.onRequest(mine, {A = 0x47475323, B = fp, C = G.legacyCode(faint), D = 0}) == true and OW.G.lookOf(ok1) == G.legacyCode(faint), 'and takes the same look without it')
    files = {}

    -- the drawing: alpha = fade x opacity, the tint's colour untouched, changed in place, kept by the fast pass
    W = machine({server = false})
    G = W.G
    local STATICS = '/Script/Engine.Default__GameplayStatics'
    local cam = {X = 100, Y = 200, Z = 300 + 3500 + 100000}
    local manager = obj('CameraManager', {})
    function manager:GetCameraLocation() return {X = cam.X, Y = cam.Y, Z = cam.Z} end
    W.assets[STATICS] = obj('GameplayStatics', {GetPlayerCameraManager = function() return manager end})
    local box = W.addBox('box1', {3, 7})
    W.colorOf[box] = 5
    W.setBand(box, G.bandRecord(3, 7, G.lookCode({opacity = 40})))
    G.drawPass()
    local a = W.actors[1]
    local t = a.mid.params.TintColorAndOpacity
    assert(W.spawned == 1 and t.A == 0.4, 'far: made at its opacity')
    local r, g, b = t.R, t.G, t.B
    W.setBand(box, G.bandRecord(3, 7, G.lookCode({opacity = 100})))
    G.drawPass()
    t = a.mid.params.TintColorAndOpacity
    assert(W.spawned == 1 and t.A == 1 and t.R == r and t.G == g and t.B == b, 'solid again: in place, the colour as it was')
    W.setBand(box, G.bandRecord(3, 7, G.lookCode({opacity = 60})))
    G.drawPass()
    local writes = a.mid.writes
    cam = {X = 100 + 1600, Y = 200, Z = 300 + 3500}   -- one width away: the fade's quarter
    G.fadePass()
    t = a.mid.params.TintColorAndOpacity
    assert(math.abs(t.A - 0.25 * 0.6) < 1e-12 and t.R == r and a.mid.writes == writes + 1, 'close: a quarter of 60 %')
    G.fadePass()
    assert(a.mid.writes == writes + 1, 'the same step: no write')
    W.setBand(box, G.bandRecord(3, 7, G.lookCode({opacity = 20, brightness = 60})))
    G.drawPass()
    t = a.mid.params.TintColorAndOpacity
    assert(W.spawned == 1 and math.abs(t.A - 0.25 * 0.2) < 1e-12 and math.abs(t.R - r * 0.6) < 1e-9, 'the 1 s pass: the fade kept, the new opacity, the brightness in the colour')
    -- rebuilt close by (a size change): made at fade x opacity from the start
    cam = {X = 100, Y = 200 + 1800, Z = 300 + 3500}
    W.setBand(box, G.bandRecord(3, 7, G.lookCode({opacity = 20, brightness = 60, size = 18})))
    G.drawPass()
    assert(W.spawned == 2 and math.abs(W.actors[2].mid.params.TintColorAndOpacity.A - 0.25 * 0.2) < 1e-12, 'rebuilt close: fade x opacity')
    -- from a 0.2.6 server (its record only, no opacity): the default opacity
    local O = machine({server = false})
    local obox = O.addBox('box1', {3 + 32 * G.legacyCode(G.lookCode({opacity = 40})), 7})
    O.G.drawPass()
    assert(O.actors[1].mid.params.TintColorAndOpacity.A == 0.6, 'a 0.2.6 record: the default opacity (60 %)')
    print('PASS: opacity: the alpha is fade x opacity; base-glyph.txt with four values (no opacity chosen: the default, 60 %) or five (a chosen one, solid included); the request taken whole, the band record carries it, the 0.2.6 record and the published 0.2.6 reader get it without; a 0.2.6 server refuses it; drawn in place, kept by the fast pass')
end

-- 16 Dec 2026 (PK: "If palworld had an exposition we could [use] it and simplify our code"): 20 glyphs draw the game's own
-- white picture, loaded by LoadAsset: one texture for the world glyph and the card, no file imported for them. One the game
-- no longer has is said once in the log and left undrawn.
do
    files = {}
    local W = machine({server = false})
    local G = W.G
    local guild = G.gamePath('guild')
    assert(guild == '/Game/Pal/Texture/UI/InGame/T_prt_option_symbol.T_prt_option_symbol', 'the guild knot: the game\'s option sign')
    assert(G.gamePath('skull') == '/Game/Pal/Texture/UI/InGame/SkillIcon/T_icon_skill_pal_PoisonMaster.T_icon_skill_pal_PoisonMaster')
    assert(G.gamePath('tower_viking') == '/Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_6.T_prt_bossbattle_symbol_6')
    assert(G.gamePath('camp') == nil and G.gamePath('arena_gold') == nil and G.gamePath('star') == nil,
        'coloured, reworked and mask glyphs keep their own file')
    local n = 0
    for _, g in ipairs(G.LIST) do if G.gamePath(g.id) then n = n + 1 end end
    assert(n == 20, 'twenty from the game')
    local loads = {}
    W.assets[guild] = obj('Texture T_prt_option_symbol')
    LoadAsset = function(path) loads[#loads + 1] = path; return W.assets[path] end
    local card = G.icon(2)
    assert(card == W.assets[guild] and #loads == 1 and loads[1] == guild and #W.imports == 0, 'the card loads the game\'s picture')
    assert(G.icon(2) == card and #loads == 1, 'kept: not loaded again')
    assert(G.icon(19, nil, true) == nil, 'noImport: a game picture not loaded yet waits')
    W.addBox('boxA', {2 + SLOW, 7})
    G.drawPass()
    local pictureLoads = 0
    for _, l in ipairs(loads) do if l == guild then pictureLoads = pictureLoads + 1 end end
    assert(W.spawned == 1 and #W.imports == 0 and pictureLoads == 1, 'the world glyph draws the same texture: nothing imported, the picture not loaded again')
    assert(W.actors[1].mid.params.SlateUI == card, 'the very texture the card shows')
    -- a picture the game no longer has
    local M = machine({server = false})
    M.gameMissing = true
    LoadAsset = function() return nil end
    assert(M.G.icon(3) == nil and M.G.icon(3) == nil, 'not drawn')
    local said = 0
    for _, l in ipairs(M.logs) do if l:find("the game's picture /Game/Pal/Texture/UI/InGame/T_prt_bossbattle_symbol_0", 1, true) then said = said + 1 end end
    assert(said == 1, 'said once')
    LoadAsset = nil
    print('PASS: twenty glyphs draw the game\'s own picture, loaded once and shared by the card and the world glyph')
end
