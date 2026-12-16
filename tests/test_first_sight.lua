-- (14 Dec 2026, perf audit) Palboxes coming into view: the dock sphere, glyph and colour passes together, as main.lua's 1 s
-- loop runs them, on one fake engine with the real modules (src/objects.lua, src/preview.lua, src/dock_sphere.lua,
-- src/glyph.lua, src/colors.lua, src/util.lua). The engine counts what costs: LoadAsset, ImportFileAsTexture2D, SpawnActor,
-- file writes, and every StaticFindObject. Two new Palboxes, one teal and one in a colour:
--  1. no 1 s pass does more than one costly step (a dock dress that loads its look, a glyph's import and spawn, one colour map);
--  2. once they are done, everything on screen is what the old single pass made at once;
--  3. with base ready's lookups, the passes look up no /Script object and no teal map;
--  4. after a world change (forget), base ready looks them up again and the next world's first sight is spread the same way.
local root = assert(arg[1], 'pass the mod root with trailing slash')
FName = function(s) return {ToString = function() return s end, name = s} end

local SCENE_PATH = '/Script/Engine.SceneComponent'
local LIB = '/Script/Engine.Default__KismetRenderingLibrary'
local TEAL = {
    '/Game/Pal/Model/Other/PalBox/Material/T_PalBoxBase_E.T_PalBoxBase_E',
    '/Game/Pal/Model/Other/PalBox/Material/T_PalBoxScreen_E.T_PalBoxScreen_E',
    '/Game/Pal/Model/Other/PalSphereLight/T_PalSphere_E.T_PalSphere_E',
}
local isTeal = {}
for _, p in ipairs(TEAL) do isTeal[p] = true end

-- One machine (a client): the engine's globals, the modules, and what was counted in each 1 s pass.
local function machine()
    local M = {pass = 0, now = 1000, events = {}, finds = {}, perf = {}, actors = {}, boxes = {}, logs = {}}
    local function obj(name, t)
        t = t or {}
        t.alive = true
        function t:IsValid() return self.alive end
        function t:GetFullName() return name end
        function t:HasAnyFlags() return false end
        return t
    end
    local function event(kind, path) M.events[#M.events + 1] = {pass = M.pass, kind = kind, path = path} end
    local function mid(name)
        local m = obj(name, {params = {}})
        function m:IsA() return true end   -- a dynamic material instance
        function m:SetTextureParameterValue(k, v) self.params[k.name] = v end
        function m:SetVectorParameterValue(k, v) self.params[k.name] = v end
        function m:SetScalarParameterValue(k, v) self.params[k.name] = v end
        return m
    end
    local assets = {}
    local function asset(path)
        if not assets[path] then
            local a = obj(path)
            function a:IsA() return false end   -- a constant material: never painted
            assets[path] = a
        end
        return assets[path]
    end
    local imported = 0
    local lib = obj(LIB)
    function lib:ImportFileAsTexture2D(_, path)
        event('import', path)
        imported = imported + 1
        -- named by what the file holds (each colour writes the same file name), so two runs compare by content
        local sum, f = 0, io.open(path, 'rb')
        if f then
            local data = f:read('a'); f:close()
            for i = 1, #data, 7 do sum = (sum * 31 + data:byte(i)) % 4294967296 end
        end
        return obj('Texture ' .. path:match('[^/]+$') .. ' ' .. sum)
    end
    local statics = obj('/Script/Engine.Default__GameplayStatics')
    function statics:GetPlayerCameraManager() return nil end
    local niagara = obj('/Script/Niagara.Default__NiagaraFunctionLibrary')
    function niagara:SpawnSystemAtLocation() return obj('NiagaraComponent') end
    local scene = obj('Class ' .. SCENE_PATH)
    local special = {[LIB] = lib, ['/Script/Engine.Default__GameplayStatics'] = statics,
        ['/Script/Niagara.Default__NiagaraFunctionLibrary'] = niagara, [SCENE_PATH] = scene}
    local time = obj('PalTimeManager_0')
    StaticFindObject = function(path)
        M.finds[#M.finds + 1] = {pass = M.pass, path = path}
        if special[path] then return special[path] end
        if path:find('^/Script/') or path:find('^/Engine/') or isTeal[path] then return asset(path) end
    end
    LoadAsset = function(path)
        event('load', path)
        return asset(path)
    end
    FindAllOf = function(name)
        if name == 'BP_BuildObject_PalBoxV2_C' then return M.boxes end
        if name == 'PalTimeManager' then return {time} end
        return {}
    end
    local notify = {}
    NotifyOnNewObject = function(path, callback) notify[path:match('[^.]+$')] = callback end
    local world = obj('World')
    function world:SpawnActor(class, at)
        event('spawn', class:GetFullName())
        local actor = obj('Actor ' .. (#M.actors + 1), {at = at})
        actor.StaticMeshComponent = {SetMobility = function() end}
        function actor:K2_DestroyActor() self.alive = false end
        function actor:K2_SetActorLocation(v) self.at = v end
        function actor:AddComponentByClass(c)
            if c:GetFullName():find('ProceduralMeshComponent', 1, true) then
                local q = {}
                function q:CreateMeshSection() end
                function q:SetCastShadow() end
                function q:SetCollisionEnabled() end
                function q:CreateDynamicMaterialInstance(_, material)
                    actor.mid = mid('Glyph MID ' .. #M.actors .. ' of ' .. material:GetFullName())
                    return actor.mid
                end
                return q
            end
            return {}
        end
        M.actors[#M.actors + 1] = actor
        return actor
    end
    -- A Palbox with its records (each {X, Y, Z}), its dock sphere, screen, base and curtain materials, at x along the map.
    function M.addBox(name, x, records)
        local p = obj(name, {loc = {X = x, Y = 0, Z = 0}})
        function p:K2_GetActorLocation() return self.loc end
        function p:GetWorld() return world end
        local comps = {}
        for i, r in ipairs(records) do
            local c = obj(name .. '.Record' .. i, {RelativeLocation = {X = r[1] + 0.0, Y = r[2] + 0.0, Z = r[3] + 0.0}})
            function c:GetClass() return scene end
            comps[#comps + 1] = c
        end
        function p:K2_GetComponentsByClass()
            local out = {}
            for i, c in ipairs(comps) do out[i] = {get = function() return c end} end
            return out
        end
        p.screen, p.base, p.curtain, p.gameMid = mid(name .. ' screen'), mid(name .. ' base'), mid(name .. ' curtain'), mid(name .. ' sphere')
        p.PCStaticMesh = obj(name .. '.PCStaticMesh')
        function p.PCStaticMesh:GetMaterial(i) return i == 0 and p.screen or p.base end
        p.AreaRange = obj(name .. '.AreaRange')
        function p.AreaRange:GetMaterial() return p.curtain end
        local c = obj(name .. '.PalSphereLight', {mesh = asset('/Game/Pal/Model/Other/PalSphereLight/PalSphereLight.PalSphereLight'), slots = {[0] = p.gameMid}, scale = 2.5})
        function c:SetMobility() end
        function c:SetStaticMesh(m) self.mesh = m end
        function c:GetStaticMesh() return self.mesh end
        function c:SetRelativeScale3D(v) self.scale = v.X end
        function c:SetMaterial(i, m) self.slots[i] = m end
        function c:GetMaterial(i) return self.slots[i] end
        function c:K2_GetComponentLocation() return p.loc end
        p.PalSphereLight = c
        M.boxes[#M.boxes + 1] = p
        if notify.BP_BuildObject_PalBoxV2_C then notify.BP_BuildObject_PalBoxV2_C(p) end   -- the game announces a new Palbox
        return p
    end

    local files = {}
    local fs = {
        open = function(path, mode)
            if mode == 'r' then
                if not files[path] then return end
                local text = files[path]
                return {lines = function() return text:gmatch('[^\n]+') end, close = function() return true end}
            end
            local parts = {}
            return {write = function(_, s) parts[#parts + 1] = s; return true end,
                close = function() files[path] = table.concat(parts); return true end}
        end,
        rename = function(a, b) if not files[a] then return false end files[b], files[a] = files[a], nil; return true end,
        remove = function(a) files[a] = nil; return true end,
    }
    local E = {root = root, fs = fs, config = {}, dockSettle = 0, clock = function() return M.now end,
        valid = function(o) return o ~= nil and o:IsValid() end,
        log = function(m) M.logs[#M.logs + 1] = m end,
        guard = function(_, fn) local ok, err = pcall(fn); if not ok then error(err, 0) end; return ok end,
        runtime = {dedicatedServer = function() return false end, isAuthority = function() return false end, isGuest = function() return true end},
        perf = {start = function(label) M.perf[#M.perf + 1] = {pass = M.pass, text = label .. ' start'}; return 1 end,
            done = function(label, _, detail) M.perf[#M.perf + 1] = {pass = M.pass, text = label .. ' done (' .. detail .. ')'} end},
    }
    E.util = dofile(root .. 'src/util.lua')(E)
    E.objects = dofile(root .. 'src/objects.lua')(E)
    E.objects.install()
    E.objects.all('PalTimeManager')   -- seeded by the 5 s refresh in the game: the passes read it tracked
    E.range = dofile(root .. 'src/range.lua')
    E.preview = dofile(root .. 'src/preview.lua')(E)
    E.colorTexts = dofile(root .. 'src/color_texts.lua').get
    E.colors = dofile(root .. 'src/colors.lua')(E)
    E.dockSphere = dofile(root .. 'src/dock_sphere.lua')(E)
    E.glyph = dofile(root .. 'src/glyph.lua')(E)
    M.E = E
    -- main.lua's 'base ready' lookups
    function M.baseReady()
        E.preview.prewarm(); E.dockSphere.prewarm(); E.glyph.prewarm(); E.colors.prewarm()
    end
    -- main.lua's 1 s loop: one walk, the dock, the glyphs, the colours; with the first-sight budget or (old) without
    local budget = E.util.budget()
    function M.second(useBudget)
        M.pass, M.now = M.pass + 1, M.now + 1
        local walk = E.preview.walk(M.now)
        local B = useBudget and budget or nil
        if B then B.pass() end
        E.dockSphere.dressPass(walk, B)
        E.glyph.drawPass(walk, B)
        E.colors.paintPass(walk, B)
        if B then B.close() end
    end
    -- The costly steps of one pass: a dock dress's loads are one step, as is the effect's load; a glyph's import, material
    -- and spawn are one step; each colour map made is one.
    function M.steps(pass)
        local dock, effect, glyph, spawn, colour, other = 0, 0, 0, 0, 0, {}
        for _, e in ipairs(M.events) do
            if e.pass == pass then
                if e.kind == 'load' and e.path:find('/Effect/', 1, true) then effect = 1
                elseif e.kind == 'load' and (e.path:find('SM_Orb', 1, true) or e.path:find('/Weapon/PalSphere/', 1, true)) then dock = 1
                elseif e.kind == 'load' and e.path:find('Widget3DPassThrough', 1, true) then glyph = 1
                elseif e.kind == 'import' and e.path:find('/assets/glyphs/', 1, true) then glyph = 1
                elseif e.kind == 'load' and e.path:find('/Game/Pal/Texture/UI/InGame/', 1, true) then glyph = 1   -- a game picture
                elseif e.kind == 'spawn' then spawn = spawn + 1
                elseif e.kind == 'import' and e.path:find('/assets/colors/', 1, true) then colour = colour + 1
                else other[#other + 1] = e.kind .. ' ' .. e.path end
            end
        end
        assert(#other == 0, 'an unknown costly call: ' .. table.concat(other, ', '))
        return dock + effect + math.max(glyph, spawn) + colour, spawn
    end
    function M.costly(pass)
        local n = 0
        for _, e in ipairs(M.events) do if e.pass == pass then n = n + 1 end end
        return n
    end
    -- StaticFindObject calls of a pass on /Script paths and the teal maps
    function M.fixedFinds(from, to)
        local out = {}
        for _, f in ipairs(M.finds) do
            if f.pass >= from and f.pass <= (to or math.huge) and (f.path:find('^/Script/') or isTeal[f.path]) then out[#out + 1] = f.path end
        end
        return out
    end
    -- What the screen shows: each Palbox's dock sphere, its painted maps and tints, the glyph over it.
    function M.snapshot()
        local out = {}
        local function name(o) return o and o:GetFullName() or '-' end
        local function vec(v) return v and string.format('%.4f,%.4f,%.4f,%.4f', v.R, v.G, v.B, v.A) or '-' end
        local function short(n) return (n:gsub('^%w+ %d+ of ', '')) end
        for _, p in ipairs(M.boxes) do
            local c = p.PalSphereLight
            local slot0 = c.slots[0]
            out[#out + 1] = table.concat({p:GetFullName(), name(c.mesh), name(slot0), name(c.slots[1]), string.format('%.3f', c.scale),
                name(p.screen.params['Emissive Texture']), name(p.base.params['Emissive Texture']),
                slot0 and slot0.params and name(slot0.params['Emissive Texture']) or 'constant',
                vec(p.screen.params.BaseColor), vec(p.curtain.params.Color)}, ' | ')
            for _, a in ipairs(M.actors) do
                if a.alive and a.at.X == p.loc.X then
                    out[#out + 1] = '  glyph ' .. string.format('%.0f', a.at.Z) .. ' ' .. name(a.mid.params.SlateUI) .. ' ' .. vec(a.mid.params.TintColorAndOpacity)
                        .. ' ' .. short(a.mid:GetFullName())
                end
            end
        end
        return table.concat(out, '\n')
    end
    return M
end

-- The two Palboxes: a teal one with a Legend sphere in its dock and the tower glyph; one in Orange (colour 2), no dock
-- record, another glyph. The glyph records say the slow turn (a quad): the face-you billboard is another test's.
local function scene(M, suffix, x)
    local G, C, S = M.E.glyph, M.E.colors, M.E.dockSphere
    local slow = 32 * G.lookCode({face = false})
    M.addBox('PalboxTeal' .. (suffix or ''), x or 0, {{0, 1, C.RECORD}, {6, 0, S.RECORD}, {3 + slow, 7, 13000003}})
    M.addBox('PalboxOrange' .. (suffix or ''), (x or 0) + 50000, {{2, 3, C.RECORD}, {4 + slow, 7, 13000003}})
end

-- The old way: one pass does it all (no budget, no lookups at base ready).
local old = machine()
scene(old)
old.second(false)
local oldSteps = old.steps(1)
assert(oldSteps >= 5, 'the old first pass did every step at once: ' .. oldSteps)
assert(#old.fixedFinds(1, 1) > 0, 'and looked up the fixed objects itself')
old.second(false); old.second(false)
assert(old.costly(2) == 0 and old.costly(3) == 0, 'then nothing')
local want = old.snapshot()
assert(want:find('SM_Orb_x500', 1, true) and want:find('T_PalBoxScreen_E', 1, true) and want:find('import-sphere.png', 1, true), want)
assert(select(2, want:gsub('glyph ', '')) == 2, 'two glyphs drawn: ' .. want)

-- The new way: base ready's lookups, then one costly step a second.
local new = machine()
scene(new)
new.baseReady()
local before = #new.finds
local passes = 0
repeat
    new.second(true)
    passes = passes + 1
    local steps = new.steps(new.pass)
    assert(steps <= 1, 'pass ' .. new.pass .. ' did ' .. steps .. ' costly steps')
until (passes >= 3 and new.costly(new.pass) == 0 and new.costly(new.pass - 1) == 0) or passes > 20
assert(passes <= 20, 'the first sight ends')
local steps = 0
for i = 1, new.pass do steps = steps + new.steps(i) end
assert(steps == oldSteps, 'the same steps, spread: ' .. steps .. ' against ' .. oldSteps)
assert(new.snapshot() == want, 'the same screen as the old single pass:\n' .. new.snapshot() .. '\n---\n' .. want)
local fixed = new.fixedFinds(1)
assert(#fixed == 0, 'base ready\'s lookups: the passes look up no /Script object and no teal map: ' .. table.concat(fixed, ', '))
assert(#new.finds == before, 'nor anything else by name')
-- the timing lines (perf.txt): one start and one done for each pass that took a step, naming it
for i = 1, new.pass do
    local lines = {}
    for _, l in ipairs(new.perf) do if l.pass == i then lines[#lines + 1] = l.text end end
    if new.steps(i) == 1 then
        assert(#lines == 2 and lines[1] == 'first sight start' and (lines[2]:find('^first sight done %(%a+, palbox Palbox%w+%)$') or lines[2] == 'first sight done (dock effect)'), table.concat(lines, ' / '))
    else
        assert(#lines == 0, 'a pass without a step writes no line')
    end
end
print('PASS: two Palboxes coming into view: one costly step a second, the old screen in the end, no lookup by name in the passes')

-- Two Palboxes that share the dock's sphere kind, the glyph and the colour: the second one's dock dresses for free in the
-- pass the first one loads the look, and its glyph and colour maps are in hand. A step that is no longer needed never takes
-- a turn: no pass goes by without a step while one is still to come (audit, 14 Dec: pass 3 used to do nothing).
do
    local function twins(M)
        local G, C, S = M.E.glyph, M.E.colors, M.E.dockSphere
        local slow = 32 * G.lookCode({face = false})
        M.addBox('PalboxA', 0, {{2, 3, C.RECORD}, {6, 0, S.RECORD}, {3 + slow, 7, 13000003}})
        M.addBox('PalboxB', 50000, {{2, 3, C.RECORD}, {6, 0, S.RECORD}, {3 + slow, 7, 13000003}})
    end
    local o = machine()
    twins(o)
    o.second(false); o.second(false)
    local wantTwins = o.snapshot()
    local n = machine()
    twins(n)
    n.baseReady()
    for _ = 1, 14 do n.second(true) end
    local last, total = 0, 0
    for i = 1, n.pass do
        if n.steps(i) > 0 then last = i end
        total = total + n.steps(i)
    end
    local per = {}
    for i = 1, last do per[i] = n.steps(i) end
    for i = 1, last do
        assert(per[i] == 1, 'pass ' .. i .. ' did ' .. per[i] .. ' steps while one was still to come: ' .. table.concat(per, ' '))
    end
    assert(total == o.steps(1), 'the same steps as the old single pass: ' .. total .. ' against ' .. o.steps(1))
    assert(n.snapshot() == wantTwins, 'the same screen as the old single pass:\n' .. n.snapshot() .. '\n---\n' .. wantTwins)
end
print('PASS: two Palboxes sharing a look: no pass without a step while one is still to come')

-- A world change: everything of the old world is forgotten; base ready looks the fixed objects up again, and the new
-- world's Palboxes come in one step a second, with no lookup by name in the passes.
do
    local E = new.E
    local find = E.objects.find
    local asked = {}
    E.objects.find = function(path) asked[path] = (asked[path] or 0) + 1; return find(path) end
    E.dockSphere.forget(); E.glyph.forget()
    for _, p in ipairs(new.boxes) do p.alive = false end   -- the old world's Palboxes are gone
    new.boxes = {}
    scene(new, 'B', 100000)
    new.events, new.perf = {}, {}
    new.baseReady()
    for _, path in ipairs({LIB, '/Script/Engine.StaticMeshActor', '/Script/ProceduralMeshComponent.ProceduralMeshComponent',
        '/Script/Engine.RotatingMovementComponent', '/Script/Engine.MaterialBillboardComponent',
        '/Engine/EngineMaterials/Widget3DPassThrough_Translucent.Widget3DPassThrough_Translucent', SCENE_PATH,
        TEAL[1], TEAL[2], TEAL[3]}) do
        assert(asked[path], 'looked up again for the new world: ' .. path)
    end
    -- (the dock sphere keeps its handles across worlds, by name, as before: the Niagara library is still in hand)
    local from = new.pass + 1
    for _ = 1, 12 do
        new.second(true)
        assert(new.steps(new.pass) <= 1, 'the new world: one step a pass')
    end
    assert(#new.fixedFinds(from) == 0, 'the new world\'s passes look up nothing by name')
    local glyphs = 0
    for _, a in ipairs(new.actors) do if a.alive and a.at.X >= 100000 then glyphs = glyphs + 1 end end
    assert(glyphs == 2 and new.boxes[1].PalSphereLight.mesh:GetFullName():find('SM_Orb_x500', 1, true)
        and new.boxes[2].screen.params['Emissive Texture'] and new.boxes[2].base.params['Emissive Texture'], 'the new world\'s Palboxes are set up')
    assert(new.costly(new.pass) == 0, 'the colour maps were still in hand: ' .. new.costly(new.pass))
end
print('PASS: a world change: base ready looks the fixed objects up again; the next first sight is spread the same way')
