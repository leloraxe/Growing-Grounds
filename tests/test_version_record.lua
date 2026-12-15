-- The server's version on its bases' Palbox (src/version_record.lua): the record's numbers, the serve on the machine that
-- owns bases, the client's read, and the old decoders that must not take it for theirs.
local root = assert(arg[1])
local function withUtil(e) if not e.util then e.util = dofile(root .. 'src/util.lua')(e) end return e end
local function valid(o) return o and o:IsValid() end
local serial = 0
local function obj(name, t)
    t = t or {}
    t.alive = true
    serial = serial + 1
    local full = name .. '_' .. serial
    function t:IsValid() return self.alive end
    function t:GetFullName() return t.fullName or full end
    return t
end
local SCENE = obj('Class', {fullName = 'Class /Script/Engine.SceneComponent'})
local boxes, boxNames, bases = {}, {}, {}
local E = {range = dofile(root .. 'src/range.lua'), valid = valid, log = function() end, version = '0.2.8-beta',
    guard = function(_, fn) local ok, err = pcall(fn); assert(ok, err); return ok end,
    runtime = {isAuthority = function(b) return b.authority ~= false end},
    objects = {
        find = function(path) if path == '/Script/Engine.SceneComponent' then return SCENE end end,
        all = function(name)
            if name == 'PalBaseCampModel' then return bases end
            if name == 'BP_BuildObject_PalBoxV2_C' then return boxes, boxNames end
            return {}
        end,
    }}
E.preview = dofile(root .. 'src/preview.lua')(withUtil(E))
local V = dofile(root .. 'src/version_record.lua')(E)
local Z = E.preview.wire.version.z

-- The numbers: whole, under 2^24, read back to the same text; anything else is no version.
do
    local r = V.record('0.2.8-beta')
    assert(r.X == 208 and r.Y == 1 and r.Z == Z, 'X = 10000 major + 100 minor + patch, Y = beta')
    assert(V.read(r) == '0.2.8-beta' and V.read(V.record('1.0.0')) == '1.0.0' and V.read(V.record('12.34.56-alpha')) == '12.34.56-alpha')
    local top = V.record('999.99.99-alpha')
    assert(top.X < 2 ^ 24 and top.X == 9999999, 'the largest version stays a whole float')
    for _, bad in ipairs({'0.2', '0.2.8-rc', '0.2.8beta', 'v0.2.8', '0.100.1', '1000.0.0', '', nil, 3}) do
        assert(V.record(bad) == nil, 'not a version: ' .. tostring(bad))
    end
    assert(V.read({X = 208, Y = 1, Z = Z + 1}) == nil and V.read({X = 208, Y = 3, Z = Z}) == nil and V.read({X = -1, Y = 0, Z = Z}) == nil)
    assert(V.read({X = 208.5, Y = 0, Z = Z}) == nil and V.read(nil) == nil, 'a broken record reads as none')
    assert(V.same('0.2.8-beta', '0.2.08-beta') and not V.same('0.2.8-beta', '0.2.8') and not V.same('0.2.7-beta', '0.2.8-beta'))
    assert(V.same('weird', 'weird') and not V.same('weird', '0.2.8'))
end
print('PASS: the version record: whole numbers under 2^24, read back to the same text, anything else read as none')

-- An older client never takes it for its own: the base record's decoder refuses its location, like the colour record's.
do
    local r = V.record('999.99.99-alpha')
    assert(type(E.preview.decode) == 'function')
    local decoded = E.preview.decode(r) or E.preview.decode(V.record('0.0.0')) or E.preview.decode(V.record('0.2.8-beta'))
    assert(decoded == nil, 'the base record decoder refuses the version record')
    assert(E.preview.recordKey(Z) == Z, 'its own key')
end
print('PASS: an older decoder refuses the version record')

-- The serve: each own base's replicated Palbox wears this build's version; a Palbox gone takes its record away.
local function palbox(name)
    local p = obj(name, {bReplicates = true, components = {}})
    function p:FlushNetDormancy() end
    function p:ForceNetUpdate() end
    function p:K2_GetComponentsByClass(class)
        local out = {}
        for i, c in ipairs(self.components) do out[i] = {get = function() return c end} end
        return out
    end
    return p
end
local function component(p, x, y, z)
    local c = obj(p:GetFullName() .. '.c', {RelativeLocation = {X = x, Y = y, Z = z}})
    function c:GetClass() return SCENE end
    function c:K2_SetRelativeLocation(v) self.RelativeLocation = {X = v.X, Y = v.Y, Z = v.Z} end
    function c:K2_DestroyComponent() self.alive = false end
    p.components[#p.components + 1] = c
    return c
end
function E.preview.attach(p, want, check)
    local c = component(p, want.X, want.Y, want.Z)
    assert(check(c))
    return c
end
do
    local p1, p2 = palbox('P1'), palbox('P2')
    local own = {a = {}, b = {}}
    V.serve(own, {a = p1, b = p2})
    assert(#p1.components == 1 and V.read(p1.components[1].RelativeLocation) == '0.2.8-beta' and #p2.components == 1)
    V.serve(own, {a = p1, b = p2})
    assert(#p1.components == 1, 'made once')
    E.version = '0.2.9-beta'
    V.serve(own, {a = p1, b = p2})
    assert(V.read(p1.components[1].RelativeLocation) == '0.2.9-beta' and #p1.components == 1, 'a new build moves the record in place')
    V.serve({a = {}}, {a = p1})
    assert(not p2.components[1].alive, 'a base no longer owned: its record goes')
    -- a client owns no base and has made none: nothing is read
    local V2 = dofile(root .. 'src/version_record.lua')(E)
    V2.serve({}, nil)
    -- a Palbox that does not replicate is not given one
    local p3 = palbox('P3'); p3.bReplicates = false
    V.serve({c = {}}, {c = p3})
    assert(#p3.components == 0)
    -- a version that does not fit the record: no record, no error
    E.version = 'dev'
    local p4 = palbox('P4')
    V.serve({d = {}}, {d = p4})
    assert(#p4.components == 0)
    E.version = '0.2.8-beta'
end
print('PASS: the serve puts this build\'s version on each own replicated Palbox, once, moves it on a new build, takes it from a base gone')

-- The client: the Palbox's version; false when GG's records are there but not this one (a server before it).
do
    local p = palbox('Client')
    component(p, 3, 0, E.preview.wire.color.z)
    assert(V.serverOf(p) == false, 'no version record: an older server')
    component(p, 207, 1, Z)
    assert(V.serverOf(p) == '0.2.7-beta')
    assert(V.serverOf(nil) == nil, 'no Palbox: nothing tells')
end
print('PASS: a client reads the server\'s version from the Palbox, false when the server is older than the record')
