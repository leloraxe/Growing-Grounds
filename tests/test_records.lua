-- The Palbox record code the colours, the dock sphere and the glyphs share (src/preview.lua): the wire constants, kept
-- handles, own bases, the server's record board and the clients' one walk and one record search.
local root = assert(arg[1])
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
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
local SCENE = obj('Class /Script/Engine.SceneComponent', {fullName = 'Class /Script/Engine.SceneComponent'})
local OTHER = obj('Class /Script/Engine.StaticMeshComponent', {fullName = 'Class /Script/Engine.StaticMeshComponent'})
local scans, boxes, boxNames, bases = 0, {}, {}, {}
local E = {range = dofile(root .. 'src/range.lua'), valid = valid, log = function() end,
    runtime = {isAuthority = function(b) return b.authority ~= false end},
    objects = {
        find = function(path) if path == '/Script/Engine.SceneComponent' then return SCENE end end,
        all = function(name)
            if name == 'PalBaseCampModel' then return bases end
            if name == 'BP_BuildObject_PalBoxV2_C' then return boxes, boxNames end
            return {}
        end,
    }}
local P = dofile(root .. 'src/preview.lua')(withUtil(E))
local W = P.wire

-- Wire: the values are the ones saved records and old clients know; no two features share an op or a Z.
do
    assert(W.MARK == 0x47475300 and W.color.op == 0x20 and W.glyph.op == 0x22 and W.glyph.lookOp == 0x23)
    assert(W.color.z == 13000001 and W.dock.z == 13000002 and W.glyph.z == 13000003 and W.version.z == 13000004)
    assert(W.glyph.band == 13100000 and W.glyph.bandTop == 13165535 and W.glyph.bandTop < 2 ^ 24, 'the glyph band: 65 536 Zs, floats stay whole')
    assert(W.stand.records == 12000000 and W.stand.group == 4747000)
    local ops, n = {}, 0
    local function op(v) assert(v > 0 and v < 256, 'an op is the low byte of MARK + op'); assert(not ops[v], 'op ' .. v .. ' is shared'); ops[v] = true; n = n + 1 end
    for _, v in pairs(W.stand.ops) do op(v) end
    op(W.color.op); op(W.glyph.op); op(W.glyph.lookOp)
    assert(n == 8)
    -- the Zs as ranges: a stand writes 4 records of 128 revisions, a Pal's group marker is group + 1..6
    local ranges = {{W.stand.records, W.stand.records + 4 * 128 - 1}, {W.stand.group + 1, W.stand.group + 6},
        {W.color.z, W.color.z}, {W.dock.z, W.dock.z}, {W.glyph.z, W.glyph.z}, {W.version.z, W.version.z}, {W.glyph.band, W.glyph.bandTop},
        {100000, 100127}, {400000, 999999}}   -- the preview's own, as its file says
    for i = 1, #ranges do
        for j = i + 1, #ranges do
            assert(ranges[i][2] < ranges[j][1] or ranges[j][2] < ranges[i][1], 'two features share Z ' .. ranges[i][1] .. ' and ' .. ranges[j][1])
        end
    end
end
-- a band's records are found under its first Z; any other Z is its own key
do
    assert(P.recordKey(W.glyph.band) == W.glyph.band and P.recordKey(W.glyph.band + 7) == W.glyph.band and P.recordKey(W.glyph.bandTop) == W.glyph.band)
    assert(P.recordKey(W.glyph.band - 1) == W.glyph.band - 1 and P.recordKey(W.glyph.bandTop + 1) == W.glyph.bandTop + 1)
    assert(P.recordKey(W.glyph.band + 0.5) == W.glyph.band + 0.5 and P.recordKey(W.glyph.z) == W.glyph.z and P.recordKey(nil) == nil)
end
print('PASS: the wire constants keep their values and no two features share an op or a Z; a band is one key')

-- Kept handles
do
    local a = obj('A')
    local h = P.keep(a)
    assert(P.held(h) == a)
    a.alive = false
    assert(P.held(h) == nil, 'a destroyed object is not held')
    a.alive = true
    a.fullName = 'Renamed'
    assert(P.held(h) == nil, 'a handle that reads valid as another object is not held')
    assert(P.keep(nil) == nil and P.held(nil) == nil and P.keep({IsValid = function() return false end}) == nil)
end
print('PASS: a kept object is held only while valid and still under its name')

-- Own bases carry the fingerprint and the guild
do
    local function base(a, authority)
        return obj('base', {bTemporary = false, authority = authority, IsAvailable = function() return true end,
            GetId = function() return {A = a, B = 2, C = 3, D = 4} end, GetGroupIdBelongTo = function() return {A = 9, B = 9, C = 9, D = 9} end})
    end
    local mine = base(1)
    local temp = base(5); temp.bTemporary = true
    bases = {mine, base(7, false), temp}
    local own = P.ownBases()
    assert(next(own, next(own)) == nil and own['1:2:3:4'].base == mine, 'only an available base of this authority')
    assert(own['1:2:3:4'].fingerprint == 1 ~ 2 ~ 3 ~ 4 and own['1:2:3:4'].guild == '9:9:9:9')
    mine.GetId = function() return {A = -1, B = 2, C = 3, D = 4} end
    assert(P.ownBases()['-1:2:3:4'].fingerprint == 0xFFFFFFFF ~ 2 ~ 3 ~ 4, 'a negative part is read as 32 bits')
    bases = {}
end
print('PASS: ownBases lists the authority\'s bases with their fingerprint and guild')

-- A Palbox with components; a record is any scene component
local function palbox(name)
    local p = obj(name, {bReplicates = true, components = {}, flushed = 0})
    function p:FlushNetDormancy() self.flushed = self.flushed + 1 end
    function p:ForceNetUpdate() end
    function p:K2_GetComponentsByClass(class)
        assert(class == SCENE)
        scans = scans + 1
        local out = {}
        for i, c in ipairs(self.components) do out[i] = {get = function() return c end} end
        return out
    end
    return p
end
local function component(p, class, x, y, z)
    local c = obj(p:GetFullName() .. '.c', {RelativeLocation = {X = x, Y = y, Z = z}})
    function c:GetClass() return class end
    function c:K2_SetRelativeLocation(v) self.RelativeLocation = {X = v.X, Y = v.Y, Z = v.Z} end
    function c:K2_DestroyComponent(owner) assert(owner == p); self.alive = false end
    p.components[#p.components + 1] = c
    return c
end

-- The server's board: found, extras destroyed, made once, moved in place, hidden; noCreate makes nothing
do
    local made = 0
    function P.attach(p, want, check)
        made = made + 1
        local c = component(p, SCENE, want.X, want.Y, want.Z)
        assert(check(c))
        return c
    end
    local p = palbox('P1')
    local B = P.board(W.dock.z)
    local want = {X = 3, Y = 0, Z = W.dock.z}
    B.show('k', p, want, true)
    assert(made == 0 and next(B.boards) == nil, 'noCreate: a missing record is left to the next serve')
    B.show('k', p, want, false)
    assert(made == 1 and B.boards.k and #p.components == 1)
    local record = p.components[1]
    B.show('k', p, {X = 4, Y = 0, Z = W.dock.z}, false)
    assert(made == 1 and record.RelativeLocation.X == 4, 'moved in place, not made again')
    -- a second board for another Z does not touch it; another copy of this Z is destroyed on adoption
    component(p, SCENE, 1, 1, W.color.z)
    component(p, OTHER, 9, 9, W.dock.z)
    local copy = component(p, SCENE, 8, 8, W.dock.z)
    B.boards.k = nil
    scans = 0
    B.show('k', p, {X = 5, Y = 0, Z = W.dock.z}, false)
    assert(made == 1 and scans == 1 and record.RelativeLocation.X == 5 and not copy.alive and record.alive, 'the first record is adopted, a copy destroyed')
    assert(p.components[2].alive and p.components[2].RelativeLocation.Z == W.color.z, 'another feature\'s record is left alone')
    B.hide('k')
    assert(not record.alive and next(B.boards) == nil, 'hide takes the record away')
    B.hide('k')
end
print('PASS: the board finds, adopts, makes once, moves in place and hides a record, and makes nothing for noCreate')

-- The clients' walk: one search of a Palbox for all three records, a 5 s wait for a missing one
do
    local p1, p2 = palbox('P1'), palbox('P2')
    local color, dock = component(p1, SCENE, 1, 1, W.color.z), component(p1, SCENE, 2, 0, W.dock.z)
    boxes, boxNames = {p1, p2}, {p1:GetFullName(), p2:GetFullName()}
    scans = 0
    local walk = P.walk(100)
    assert(#walk == 2 and walk.live[p1:GetFullName()] and walk.live[p2:GetFullName()])
    local c, skipped, path = P.recordOf(walk[1], W.color.z)
    assert(c == color and not skipped and path == color:GetFullName() and scans == 1)
    assert(P.recordOf(walk[1], W.dock.z) == dock and scans == 1, 'the second record came from the same search')
    local g, gs = P.recordOf(walk[1], W.glyph.z)
    assert(g == nil and gs == false and scans == 1, 'searched and empty: not skipped')
    -- the next second: the two held are read without a search; the missing one waits for 5 s
    walk = P.walk(101)
    assert(P.recordOf(walk[1], W.color.z) == color and P.recordOf(walk[1], W.dock.z) == dock and scans == 1)
    local _, wait = P.recordOf(walk[1], W.glyph.z)
    assert(wait == true and scans == 1, 'a missing record is not searched again within 5 s')
    -- the glyph arrives; at +5 the first pass to ask searches for all three
    local glyph = component(p1, SCENE, 7, 7, W.glyph.z)
    walk = P.walk(105)
    assert(P.recordOf(walk[1], W.glyph.z) == glyph and scans == 2)
    -- a record held a long time and then lost is searched for at once, as when each module searched alone (the glyph's
    -- search at +5 does not make the dock wait)
    dock.alive = false
    walk = P.walk(106)
    local d, ds = P.recordOf(walk[1], W.dock.z)
    assert(d == nil and ds == false and scans == 3, 'held, then lost: searched at once, found empty')
    local color2, cs = P.recordOf(walk[1], W.color.z)
    assert(color2 == color and not cs and scans == 3, 'the next module reads that search, none of its own')
    local gone, gs2 = P.recordOf(walk[1], W.glyph.z)
    assert(gone == glyph and not gs2 and scans == 3)
    -- missed at that search: it waits 5 s for the next one, the caller keeping its look meanwhile
    walk = P.walk(108)
    local d3, ds3 = P.recordOf(walk[1], W.dock.z)
    assert(d3 == nil and ds3 == true and scans == 3, 'missed 2 s ago: skipped')
    walk = P.walk(111)
    local d4, ds4 = P.recordOf(walk[1], W.dock.z)
    assert(d4 == nil and ds4 == false and scans == 4, '5 s after the miss: searched again')
    -- a Palbox with no records is searched once per 5 s for all modules
    scans = 0
    walk = P.walk(112)
    for _, z in ipairs({W.color.z, W.dock.z, W.glyph.z}) do P.recordOf(walk[2], z) end
    assert(scans == 1, 'three modules, one search of a Palbox without records')
    -- a Palbox that is gone loses its entry; a new world forgets all
    boxes, boxNames = {p2}, {p2:GetFullName()}
    walk = P.walk(111)
    assert(not walk.live[p1:GetFullName()])
    boxes, boxNames = {p1}, {p1:GetFullName()}
    scans = 0
    walk = P.walk(111)
    assert(P.recordOf(walk[1], W.color.z) == color and scans == 1, 'a Palbox seen again is searched again')
    P.forgetRecords()
    walk = P.walk(111)
    assert(P.recordOf(walk[1], W.color.z) == color and scans == 2)
    -- a band record is found under the band's first Z, whatever its Z in the band, and stays held when its Z moves
    local band = component(p1, SCENE, 1, 0, W.glyph.band + 3)
    walk = P.walk(120)
    local b, bs = P.recordOf(walk[1], W.glyph.band)
    assert(b == band and not bs, 'a band record found under the band\'s key')
    band.RelativeLocation.Z = W.glyph.band + 9
    walk = P.walk(121)
    assert(P.recordOf(walk[1], W.glyph.band) == band, 'held when its Z moves in the band')
    assert(select(1, P.findRecord(p1, W.glyph.band)) == band and P.findRecord(p1, W.glyph.band + 9) == nil, 'the board finds it by the key')
    band.alive = false
end
print('PASS: the walk searches a Palbox once for all its records and waits 5 s for a missing one; a band record is found under its first Z')
