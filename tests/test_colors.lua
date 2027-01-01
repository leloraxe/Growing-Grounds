-- Base colours (src/colors.lua, src/color_texts.lua) on fakes: no game, files only in a scratch table.
local root = assert(arg[1], 'pass the mod root with trailing slash')
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
FName = function(s) return {ToString = function() return s end, name = s} end
FText = function(s) return {text = s} end
local logs = {}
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
local function valid(o) return o ~= nil and (type(o) ~= 'table' or o.alive ~= false) end
local config = {}
local all = {}
local E = {root = root, fs = fs, config = config, valid = valid,
    log = function(m) logs[#logs + 1] = m end,
    guard = function(_, fn) local ok, err = pcall(fn); if not ok then error(err, 0) end; return ok end,
    objects = {all = function(name) return all[name] or {} end, find = function() end},
    runtime = {isAuthority = function() return true end, dedicatedServer = function() return false end},
    colorTexts = dofile(root .. 'src/color_texts.lua').get,
    range = dofile(root .. 'src/range.lua'),
}
E.preview = dofile(root .. 'src/preview.lua')(withUtil(E))   -- the shared record code; the tests below give it the game's Palbox list and component maker
local C = dofile(root .. 'src/colors.lua')(withUtil(E))
-- main.lua's one walk of the Palboxes per second: the pass is handed it
local paintPass = C.paintPass
function C.paintPass(walk, budget) return paintPass(walk or E.preview.walk(os.time()), budget) end

-- The list: 17 researched colours, names unique, a hex each, a tree each, at most four materials once padded; then the
-- two free ones (PK, 13 Dec: Plum, Rose; a third left out, "we will let one color off"), with no tree, no work and no
-- materials.
assert(#C.COLORS == 19 and C.RESEARCHED == 17, 'way more colours: 17 researched, 2 free, and the teal')
local seen = {}
-- Each tree's first-column and second-column last research (depth-first in table order, DT_LabResearchDataTable dump of
-- 12 Dec): the primary colour under the first (far left), the second under the second; the far right stays free.
local first = {EmitFlame1_6 = 1, Deforest1_6 = 1, GenerateEnergy1_6 = 1, Seeding1_6 = 1, Cool1_6 = 1, Watering1_6 = 1,
    Handcraft1_6 = 1, Medicine1_6 = 1, Mining1_6 = 1}
local secondColumn = {EmitFlame4_4 = 'EmitFlame1_6', Deforest2_6 = 'Deforest1_6', Seeding2_6 = 'Seeding1_6', Cool4_3 = 'Cool1_6',
    Watering4_2 = 'Watering1_6', Handcraft4_4 = 'Handcraft1_6', Medicine3_3 = 'Medicine1_6', Mining4_3 = 'Mining1_6'}
local trees, used = {}, {}
for i = 1, C.RESEARCHED do
    local c = C.COLORS[i]
    assert(not seen[c.name] and c.hex:match('^%x%x%x%x%x%x$') and not c.free, c.name)
    seen[c.name] = true
    assert(first[c.rank], c.name .. ': the rank row is a tree\'s rank-7 first-column research')
    assert(c.parent == c.rank or secondColumn[c.parent] == c.rank, c.name .. ': under its tree\'s first or second column')
    assert(not used[c.parent], c.name .. ': one colour per parent, so no column splits')
    used[c.parent] = true
    trees[c.rank] = true
    assert(#c.materials >= 2 and #c.materials <= 4 and c.work >= 600000, c.name)
    assert(C.index(c.name) == i and C.id(i) == 'GG_Color_' .. c.name)
end
local n = 0
for _ in pairs(trees) do n = n + 1 end
assert(n == 9, 'every one of the nine lab trees gives a colour')
for rank in pairs(first) do assert(used[rank], rank .. ': every tree has its primary colour on the far left') end
local FREE = {[18] = {'Plum', '9A5AA8'}, [19] = {'Rose', 'C85A7A'}}
for i, want in pairs(FREE) do
    local c = C.COLORS[i]
    assert(c.name == want[1] and c.hex == want[2] and c.free == true and not seen[c.name], want[1] .. ' is free, at ' .. i)
    assert(c.parent == nil and c.rank == nil and c.work == nil and c.materials == nil, c.name .. ': no lab row to build')
    assert(C.isFree(i) and C.index(c.name) == i)
end
assert(C.isFree(0) and not C.isFree(1) and not C.isFree(17) and not C.isFree(20), 'the teal and the two only')
-- The free colours glow at their own shade (PK, 13 Dec): raised to full brightness Plum glowed as the Pink.
local shaded = 0
for i, want in pairs(FREE) do
    local s3, hex = C.srgb(i), want[2]
    for k = 1, 3 do
        assert(math.abs(s3[k] - tonumber(hex:sub(2 * k - 1, 2 * k), 16) / 255) < 1e-9, want[1] .. ': its own shade, not raised')
    end
    assert(math.max(s3[1], s3[2], s3[3]) < 1, want[1] .. ': dimmer than a researched colour')
    local top = C.palette(i):sub(-3)
    assert(top:byte(1) == tonumber(hex:sub(1, 2), 16) and top:byte(2) == tonumber(hex:sub(3, 4), 16) and top:byte(3) == tonumber(hex:sub(5, 6), 16), want[1] .. ': the map tops out at its shade')
    shaded = shaded + 1
end
assert(shaded == 2, 'Plum and Rose both checked at their own shade')
for i = 1, 17 do local s3 = C.srgb(i); assert(math.abs(math.max(s3[1], s3[2], s3[3]) - 1) < 1e-9, C.COLORS[i].name .. ': a researched colour keeps its full glow') end
print('PASS: 17 colours, a primary under each tree\'s first column and a second under its second; no split; Plum and Rose free after them')

-- Colour values.
local s = C.srgb(1)
assert(s[1] == 1 and s[2] < 0.2, 'red is red')
assert(C.screenTint(0).G == 0.36, 'teal keeps the game\'s screen tint')
local t = C.screenTint(1)
assert(math.abs(t.R - 0.36) < 1e-9 and t.G <= 0.04, 'red screen tint')
assert(C.curtain(0).B == 2.5, 'teal keeps the game\'s curtain colour')
assert(C.glow(0, 0, false) == nil and C.glow(nil) == nil, 'GG\'s glow keeps its teal for the game\'s colour')
local core, second = C.glow(1, 0, false)
assert(core.R > core.B and second.R == 2.5, 'a red base glows red')
print('PASS: screen tint, curtain and GG glow follow the colour; teal keeps the game\'s values')

-- Palette PNGs: the CRC is zlib's, a repainted PNG keeps its length and carries the colour's palette.
assert(C.crc32('123456789') == 0xCBF43926, 'CRC-32 check value')
local p = C.palette(1)
assert(#p == 768 and p:byte(1) == 0 and p:byte(766) == 255, 'entry 255 of red is (255, 42, 26)')
local file = assert(io.open(root .. 'assets/colors/palbox-base.png', 'rb'))
local png = file:read('a')
file:close()
local red = assert(C.repaint(png, p), 'the shipped map is a palette PNG')
assert(#red == #png and red ~= png and red:find(p, 1, true), 'same length, new palette')
assert(C.repaint(png, p:sub(2)) == nil and C.repaint('not a png', p) == nil, 'a wrong palette or file is refused')
for _, map in ipairs({'screen', 'sphere'}) do   -- all three maps: a recompressed one must keep the palette in front of the pixels
    local f = assert(io.open(root .. 'assets/colors/palbox-' .. map .. '.png', 'rb'))
    local data = f:read('a')
    f:close()
    local repainted = C.repaint(data, p)
    assert(repainted and #repainted == #data and repainted:find(p, 1, true), map .. ': a palette PNG')
end
for _, map in ipairs({'base', 'screen', 'sphere'}) do   -- the Prism maps are JPEG: the game reads a file by its content
    local f = assert(io.open(root .. 'assets/colors/prism-' .. map .. '.jpg', 'rb'))
    assert(f:read(2) == '\xFF\xD8', map .. ': a JPEG')
    f:close()
end
local scratch = os.getenv('GG_COLORS_OUT')
if scratch then local out = io.open(scratch, 'wb'); out:write(red); out:close() end
print('PASS: a colour is the shipped grey map with its palette rewritten')

-- Requests and records.
local g = C.encode(0xF0000001, 5)
assert(g.A == 0x47475320 and g.B == 0xF0000001 - 0x100000000 and g.C == 5 and g.D == 0, 'signed fingerprint, as FGuid parts are')
local d = C.decode(g)
assert(d.fingerprint == 0xF0000001 and d.index == 5)
assert(C.decode({A = 0x47475310, B = 1, C = 1, D = 0}) == nil, 'a stand setting is not a colour')
assert(C.decode({A = 0x47475301, B = 1, C = 1, D = 0}) == nil, 'a group request is not a colour')
assert(C.decode({A = 0x47475320, B = 1, C = 19, D = 0}).index == 19, 'Rose can be asked for')
local bad, why = C.decode({A = 0x47475320, B = 1, C = 20, D = 0})
assert(bad == nil and why == 'out of range', 'nothing past Rose (20 was its number before a free colour left)')
assert(not pcall(C.encode, 1, 20), 'only 0..19 can be sent')
local r = C.record(3, 5)
local index, mask = C.readRecord(r)
assert(index == 3 and mask == 5)
assert(C.readRecord({X = 18, Y = 0, Z = C.RECORD}) == 18 and C.readRecord({X = 19, Y = (1 << 17) - 1, Z = C.RECORD}) == 19, 'a free colour worn')
assert(C.readRecord({X = 3, Y = 5, Z = 12000000}) == nil and C.readRecord({X = 20, Y = 0, Z = C.RECORD}) == nil
    and C.readRecord({X = 1, Y = 1 << 17, Z = C.RECORD}) == nil and C.readRecord({X = 1, Y = 1 << 19, Z = C.RECORD}) == nil,
    'only this record, in range: the mask holds the 17 researched colours only')
assert(C.unlocked(0, 0) and not C.unlocked(0, 1) and C.unlocked(1, 1) and C.unlocked(1 << 16, 17))
assert(C.unlocked(0, 18) and C.unlocked(0, 19) and C.unlocked(nil, 19), 'the free colours need no research')
assert(not C.unlocked((1 << 20) - 1, 20), 'no colour past Rose')
assert(C.mask({{id = 'GG_Color_Red', work = 10, required = 10}, {id = 'GG_Color_Blue', work = 9, required = 10},
    {id = 'Handcraft1_2', work = 5, required = 5}, {id = 'GG_Color_Prism', work = 5000000, required = 5000000},
    {id = 'GG_Color_Rose', work = 5, required = 5}, {id = 'GG_Color_Plum', work = 5, required = 5}}) == (1 | (1 << 16)),
    'finished colours only, game rows ignored, a free colour never in the mask')
assert(C.ALL == (1 << 17) - 1, 'ALL: every researched colour, no free one (a 0.2.6 client reads it as all researched)')
-- No older decoder takes the colour record (src/stand.lua's records sit at 12 000 000 .. 12 000 511).
local Stand = dofile(root .. 'src/stand.lua')(withUtil({root = '/nonexistent/', fs = fs, config = config, valid = valid, log = E.log,
    guard = function(_, fn) return pcall(fn) end, objects = E.objects, preview = E.preview}))
assert(Stand.recordIndex(r) == nil and Stand.decode(g) == nil and Stand.decodeSetting(g) == nil, 'the stand reads neither')
print('PASS: op 0x20 requests, the Z 13 000 001 record, research masks; the stand decoders ignore both')

-- A lab row from its parent: tree, research space and rank band copied; the rest from the list.
local parent = {LabCategoryWorkSuitability = 3, AssignDefineId = FName('Lab_Fire_7'), ResearchSpaceBlueprintClassName = FName('BP_LabResearchSpace_EmitFlame'),
    ResearchSpaceClassPath = {soft = true}}
local row = C.row(1, parent)
assert(row.TextId.name == 'NAME_GG_COLOR_RED' and row.EffectDescriptionTextIdOverwrite.name == 'DESC_GG_COLOR_RED')
assert(row.LabCategoryWorkSuitability == 3 and row.AssignDefineId.name == 'Lab_Fire_7' and row.ResearchSpaceClassPath == parent.ResearchSpaceClassPath)
local low = {LabCategoryWorkSuitability = 3, AssignDefineId = FName('Lab_Fire_6'), ResearchSpaceBlueprintClassName = FName('BP_LabResearchSpace_EmitFlame'),
    ResearchSpaceClassPath = {soft = true}}
local orange = C.row(2, low, parent)
assert(orange.AssignDefineId.name == 'Lab_Fire_7' and orange.RequiredResearchId.name == 'EmitFlame4_4', 'the second colour: rank 7 band, under the second column')
assert(row.RequiredResearchId.name == 'EmitFlame1_6' and row.RequiredWorkAmount == 20000000 and row.LabCategorySubType == 29 and row.EffectType == 0)
assert(row.Material1_Id.name == 'Ruby' and row.Material3_Id.name == 'PalCrystal_Ex' and row.Material4_Id.name == 'AncientParts3' and row.Material4_Count == 50)
local gg = C.row(1, parent, parent, 'GG_Lab_Fire_8')
assert(gg.AssignDefineId.name == 'GG_Lab_Fire_8' and gg.RequiredResearchId.name == 'EmitFlame1_6', 'a GG band replaces the rank row\'s')
local prism = C.row(17, parent)
assert(prism.Material3_Id.name == 'AncientParts2' and prism.Material4_Count == 70, 'Prism brings its own four materials')
print('PASS: each row copies its parent\'s tree and research space, its rank row\'s band, and costs its two materials, Ancient Parts and Manuscripts')

-- Rows in fake tables: the work bands first (rank 8 copies, once per tree, in both assign tables), then the research
-- rows pointing at them, texts in the game's language.
do
    local labRows, textRows = {}, {}
    local function tribesOf(n) return {GetArrayNum = function() return n end} end
    local function band(name, tribes)
        return {GenusCategory = 0, ElementType = 0, WorkSuitability = 1, WorkSuitabilityRank = 7, bPlayerWorkable = false,
            bBaseCampWorkerWorkable = true, WorkableTribeIDs = tribesOf(tribes or 0), WorkableSizeMin = 0, WorkableSizeMax = 0,
            WorkType = 40, WorkActionType = 37, WorkerMaxNum = 0, AffectSanityValue = -0.15, AffectFullStomachValue = 1.0,
            MultiWorkSuitability1 = 0, MultiWorkType1 = 0, MultiWorkActionType1 = 0, MultiRequiredRank1 = 1,
            MultiWorkSuitability2 = 0, MultiWorkType2 = 0, MultiWorkActionType2 = 0, MultiRequiredRank2 = 1}
    end
    -- Each tree's rank row names its own band: Lab_<Tree>_7 (the real names are Lab_Fire_7, Lab_Wood_7 ...).
    local assign = {{rows = {}, adds = {}}, {rows = {}, adds = {}}}
    local function assignTable(t)
        return {FindRow = function(_, k) return t.rows[k] end, AddRow = function(_, k, v)
            t.adds[#t.adds + 1] = k
            local copy = {}
            for key, value in pairs(v) do copy[key] = value end
            copy.WorkType, copy.WorkActionType = 0, 0   -- AddRow drops the enum fields on this loader
            t.rows[k] = copy
        end}
    end
    for name in pairs(first) do
        local tree = name:gsub('1_6$', '')
        local rankRow = {}
        for key, value in pairs(parent) do rankRow[key] = value end
        rankRow.AssignDefineId = FName('Lab_' .. tree .. '_7')
        labRows[name] = rankRow
        for _, t in ipairs(assign) do t.rows['Lab_' .. tree .. '_7'] = band(tree, tree == 'Medicine' and 2 or 0) end
    end
    for name in pairs(secondColumn) do labRows[name] = low end
    -- Strict as the engine is: a row id is a Lua string (FindRow with an FName crashes the game outside pcall; RemoveRow is held to the same).
    local lab = {FindRow = function(_, k) assert(type(k) == 'string', 'FindRow needs a Lua string'); return labRows[k] end, AddRow = function(_, k, v)
        local copy = {}
        for key, value in pairs(v) do copy[key] = value end
        copy.LabCategorySubType = 0   -- written only in part, as AddRow does on this loader
        labRows[k] = copy
    end}
    local words = {FindRow = function(_, k) return textRows[k] end, AddRow = function(_, k, v) textRows[k] = {TextData = v.TextData} end}
    local tables = {assignTable(assign[1]), assignTable(assign[2])}
    local missing = true   -- the assign tables are not loaded yet
    local E2 = {}
    for k, v in pairs(E) do E2[k] = v end
    E2.objects = {find = function(path)
        if path:find('AssignData_Common', 1, true) then return not missing and tables[2] or nil end
        if path:find('AssignData', 1, true) then return not missing and tables[1] or nil end
        return path:find('Text') and words or lab
    end, all = E.objects.all}
    E2.culture = function() return 'fr' end
    local C2 = dofile(root .. 'src/colors.lua')(withUtil(E2))
    assert(C2.rowsIn() == false, 'rowsIn: not before the rows are in')
    assert(C2.addRows() == false and C2.rowsIn() == false and labRows.GG_Color_Red.AssignDefineId.name == 'Lab_EmitFlame_7' and labRows.GG_Color_Green.AssignDefineId.name == 'Lab_Seeding_7',
        'no assign table yet: every research row still goes in, on its tree\'s own rank-7 band')
    -- One tree\'s band missing in one table: that tree keeps rank 7, the others get rank 8, and the whole is tried again.
    missing = false
    local lost = assign[2].rows.Lab_Seeding_7
    assign[2].rows.Lab_Seeding_7 = nil
    assert(C2.addRows() == false, 'a band that cannot be made is not done')
    assert(labRows.GG_Color_Red.AssignDefineId.name == 'GG_Lab_EmitFlame_8' and labRows.GG_Color_Green.AssignDefineId.name == 'Lab_Seeding_7',
        'the other trees get rank 8, the failing tree keeps rank 7')
    assert(assign[1].rows.GG_Lab_Seeding_8 == nil and assign[2].rows.GG_Lab_Seeding_8 == nil, 'no half-made band')
    assign[2].rows.Lab_Seeding_7 = lost
    assert(C2.rowsIn() == false, 'rowsIn: not while a band is missing')
    assert(C2.addRows() == true and C2.addRows() == true, logs[#logs])
    assert(C2.rowsIn() == true, 'rowsIn: true once every row read back (the lab\'s label follows it)')
    assert(labRows.GG_Color_Green.AssignDefineId.name == 'GG_Lab_Seeding_8', 'the next call switches the row to rank 8')
    for _, t in ipairs(assign) do
        assert(#t.adds == 8, 'one rank-8 band per tree (the tree with tribes keeps rank 7), in each table: ' .. #t.adds)
        local seenBand = {}
        for _, k in ipairs(t.adds) do assert(not seenBand[k], k .. ' added twice'); seenBand[k] = true end
        local fire = t.rows.GG_Lab_EmitFlame_8
        assert(fire and fire.WorkSuitabilityRank == 8 and t.rows.Lab_EmitFlame_7.WorkSuitabilityRank == 7, 'rank 8, the game\'s own band untouched')
        assert(fire.WorkType == 40 and fire.WorkActionType == 37, 'the enum fields AddRow dropped are written again')
        assert(fire.WorkSuitability == 1 and fire.bBaseCampWorkerWorkable == true and fire.AffectSanityValue == -0.15 and fire.MultiRequiredRank2 == 1, 'the rest is the source\'s')
        assert(fire.WorkableTribeIDs.GetArrayNum == nil and next(fire.WorkableTribeIDs) == nil, 'no tribes')
        assert(t.rows.GG_Lab_Medicine_8 == nil, 'a band with tribes is not copied')
    end
    assert(labRows.GG_Color_Red.AssignDefineId.name == 'GG_Lab_EmitFlame_8' and labRows.GG_Color_Orange.AssignDefineId.name == 'GG_Lab_EmitFlame_8',
        'the primary and the second colour of a tree both research at rank 8')
    assert(labRows.GG_Color_Pink.AssignDefineId.name == 'Lab_Medicine_7' and labRows.GG_Color_Magenta.AssignDefineId.name == 'Lab_Medicine_7',
        'a tree whose band has tribes keeps rank 7')
    for i = 1, C.RESEARCHED do
        local c = C.COLORS[i]
        local want = c.rank:find('^Medicine') and 'Lab_Medicine_7' or 'GG_Lab_' .. c.rank:gsub('1_6$', '') .. '_8'
        assert(labRows[C.id(i)].AssignDefineId.name == want, c.name .. ' researches at ' .. want)
    end
    local tribeLogs = 0
    for _, m in ipairs(logs) do if m:find('lists tribes', 1, true) then tribeLogs = tribeLogs + 1 end end
    assert(tribeLogs == 1, 'the tree with tribes is said once')
    for i = 18, #C.COLORS do
        assert(labRows[C.id(i)] == nil and textRows['NAME_GG_COLOR_' .. C.COLORS[i].name:upper()] == nil, C.COLORS[i].name .. ': free, no lab row, no row text')
    end
    assert(labRows.GG_Color_Red.LabCategorySubType == 29, 'a field AddRow dropped is written again')
    assert(textRows.NAME_GG_COLOR_RED.TextData.text == 'Couleur de la base : Rouge', 'texts in the game\'s language')
    assert(textRows.DESC_GG_COLOR_PRISM.TextData.text:find('Prisme', 1, true))
    E2.culture = function() return 'de' end
    C2.writeTexts()
    assert(textRows.NAME_GG_COLOR_RED.TextData.text == 'Lagerfarbe: Rot', 'a language change rewrites them')

    -- Colour research Off (PK, 13 Dec): the rows leave the lab's table, by RemoveRow with a Lua string, each checked with FindRow.
    local function said(text) local n = 0; for _, m in ipairs(logs) do if m:find(text, 1, true) then n = n + 1 end end; return n end
    local RESTART = 'colour researches could not be taken out of the lab; restart the game to take them out'
    local removed = {}
    function lab.RemoveRow(_, k) assert(type(k) == 'string', 'RemoveRow needs a Lua string, never an FName'); removed[#removed + 1] = k; labRows[k] = nil end
    local bandsBefore, textsBefore = #assign[1].adds, 0
    for _ in pairs(textRows) do textsBefore = textsBefore + 1 end
    assert(C2.rowsIn() == true and labRows.GG_Color_Red and labRows.EmitFlame1_6)
    assert(C2.removeRows() == true and #removed == 17, 'every colour row is taken out, once')
    for i = 1, 17 do assert(labRows[C.id(i)] == nil, C.id(i) .. ' is gone') end
    assert(C2.rowsIn() == false, 'rowsIn reads false: a later world with the lock On adds them again')
    assert(labRows.EmitFlame1_6 and labRows.Seeding1_6, 'the game\'s own rows are untouched')
    assert(assign[1].rows.GG_Lab_EmitFlame_8 and assign[2].rows.GG_Lab_EmitFlame_8 and #assign[1].adds == bandsBefore, 'the rank-8 work bands stay (inert without the colour rows)')
    local textsAfter = 0
    for _ in pairs(textRows) do textsAfter = textsAfter + 1 end
    assert(textsAfter == textsBefore and said(RESTART) == 0, 'the text rows stay, nothing is said')
    assert(C2.removeRows() == true and #removed == 17, 'again with no rows: nothing to remove, nothing called')
    assert(C2.addRows() == true and C2.rowsIn() == true and labRows.GG_Color_Red.LabCategorySubType == 29 and labRows.GG_Color_Prism, 'a world with the lock On puts them back')
    -- RemoveRow that is not there / raises: not thrown, said once, the rows stay and rowsIn still reads true
    local realRemove = lab.RemoveRow
    lab.RemoveRow = nil
    assert(C2.removeRows() == false and C2.rowsIn() == true and labRows.GG_Color_Red, 'no RemoveRow in this loader: false, the rows stay in')
    assert(said(RESTART) == 1, 'the restart line, once')
    lab.RemoveRow = function() error('engine refused', 0) end
    assert(C2.removeRows() == false and C2.rowsIn() == true and said(RESTART) == 1, 'a RemoveRow that raises: false, not said again')
    lab.RemoveRow = function() end   -- returns, but the row is still there when read again
    assert(C2.removeRows() == false and said(RESTART) == 1, 'a RemoveRow that leaves the row in is a failure too (the return value is not trusted)')
    -- some rows gone, then a failure: the whole is not in any more, the next add completes it
    local n = 0
    lab.RemoveRow = function(_, k) n = n + 1; if n > 3 then error('engine refused', 0) end; labRows[k] = nil end
    assert(C2.removeRows() == false and C2.rowsIn() == false and labRows.GG_Color_Red == nil and labRows.GG_Color_Orange == nil and labRows.GG_Color_Prism, 'part removed: rowsIn false')
    assert(C2.addRows() == true and C2.rowsIn() == true and labRows.GG_Color_Red, 'the next add writes the missing ones')
    lab.RemoveRow = realRemove
end
print('PASS: a rank-8 work band per tree in both assign tables, the 17 rows point at it and read back; their words follow the game\'s language; removeRows takes them out by Lua string, keeps the bands, and a failing RemoveRow is said once')

-- Words: every culture names the teal, the 17 colours and the 2 free ones, and each line holds one %s.
local ColorTexts = dofile(root .. 'src/color_texts.lua')
for _, culture in ipairs(ColorTexts.cultures) do
    local w = ColorTexts.get(culture)
    assert(#w.names == 20, culture .. ' names')
    local seenName = {}
    for i, name in ipairs(w.names) do
        assert(type(name) == 'string' and name ~= '' and #name <= 40 and not seenName[name], culture .. ' name ' .. i)
        seenName[name] = true
    end
    for _, key in ipairs({'named', 'desc', 'locked', 'serverOld'}) do
        local _, count = w[key]:gsub('%%s', '')
        assert(count == 1 and not w[key]:gsub('%%s', ''):find('%', 1, true), culture .. ' ' .. key)
    end
end
assert(ColorTexts.get('xx') == ColorTexts.get('en'))
assert(ColorTexts.get('en').names[19] == 'Plum' and ColorTexts.get('en').names[20] == 'Rose')
assert(ColorTexts.get('fr').names[20] == 'Vieux rose' and ColorTexts.get('fr').names[16] == 'Rose', 'French: Pink is Rose, so Rose is Vieux rose')
assert(ColorTexts.get('de').names[20] == 'Altrosa', 'German: Rose stays Altrosa')
print('PASS: the teal, 17 colours and Plum and Rose named in all 17 cultures')

-- The base glyphs' words (the card's second section): every culture has the 38 names, the 38 deed lines (the free ones'
-- empty - camp, star, leaf, heart, bolt - the others not), Off, and the two format lines that take one %s.
assert(#ColorTexts.cultures == 17)
local FREE_GLYPHS = {[1] = true, [33] = true, [36] = true, [37] = true, [38] = true}
for _, culture in ipairs(ColorTexts.cultures) do
    local w = ColorTexts.get(culture)
    assert(type(w.glyphs) == 'table' and #w.glyphs == 38, culture .. ' glyph names')
    assert(type(w.glyphDeeds) == 'table' and #w.glyphDeeds == 38, culture .. ' glyph deeds')
    assert(type(w.glyphOff) == 'string' and w.glyphOff ~= '', culture .. ' glyphOff')
    assert(w.glyphDeeds[1] == '', culture .. ': the camp is never locked, so its deed line is empty')
    local seen = {}
    for i = 1, 38 do
        assert(type(w.glyphs[i]) == 'string' and w.glyphs[i] ~= '', culture .. ' glyph name ' .. i)
        assert(not seen[w.glyphs[i]] or i <= 9, culture .. ' glyph name ' .. i .. ' is not another\'s')   -- the towers' names may repeat in Latin letters
        seen[w.glyphs[i]] = true
        assert(type(w.glyphDeeds[i]) == 'string' and (w.glyphDeeds[i] == '') == (FREE_GLYPHS[i] or false), culture .. ' deed ' .. i)
    end
    for _, key in ipairs({'glyphNamed', 'glyphLocked'}) do
        local _, count = w[key]:gsub('%%s', '')
        assert(count == 1 and not w[key]:gsub('%%s', ''):find('%', 1, true), culture .. ' ' .. key)
        assert(pcall(string.format, w[key], w.glyphDeeds[2]), culture .. ' ' .. key .. ' fills with a deed line')
    end
end
do
    local en = ColorTexts.get('en')
    assert(en.glyphNamed == 'Glyph: %s' and en.glyphLocked == '%s to unlock it' and en.glyphOff == 'Off')
    assert(en.glyphs[1] == 'Base Camp' and en.glyphs[2] == 'Guild' and en.glyphs[9] == 'Bjorn' and en.glyphs[16] == 'Arena: Legend')
    assert(en.glyphDeeds[2] == 'Have a second player or a second base' and en.glyphDeeds[9] == "Beat Bjorn's tower")
    assert(en.glyphDeeds[3] == 'Beat the Rayne Syndicate Tower' and en.glyphDeeds[7] == 'Beat the PAL Genetic Research Unit Tower')
    assert(en.glyphDeeds[10] == 'Clear the Bronze solo arena' and en.glyphDeeds[16] == 'Clear the Legend solo arena')
    assert(en.glyphs[17] == 'Swords' and en.glyphs[38] == 'Bolt' and en.glyphDeeds[19] == 'Beat a raid boss' and en.glyphDeeds[35] == 'Find a Glider Speed effigy')
    assert(string.format(en.glyphLocked, en.glyphDeeds[2]) == 'Have a second player or a second base to unlock it')
    -- Not left in English by accident: the other cultures' glyph name for the camp or guild differs from English somewhere.
    for _, culture in ipairs(ColorTexts.cultures) do
        if culture ~= 'en' then
            local w = ColorTexts.get(culture)
            assert(w.glyphNamed ~= en.glyphNamed and w.glyphLocked ~= en.glyphLocked, culture .. ' is translated')
        end
    end
end
-- The look lines' words: one short word each in every culture, none left empty, no two alike within a culture.
for _, culture in ipairs(ColorTexts.cultures) do
    local w = ColorTexts.get(culture)
    local seen = {}
    for _, key in ipairs({'lookSize', 'lookHeight', 'lookBrightness', 'lookOpacity', 'lookFace'}) do
        assert(type(w[key]) == 'string' and w[key] ~= '' and #w[key] <= 40 and not seen[w[key]], culture .. ' ' .. key)
        seen[w[key]] = true
    end
    if culture ~= 'en' then assert(w.lookOpacity ~= 'Opacity', culture .. ' Opacity is translated') end
end
assert(ColorTexts.get('en').lookOpacity == 'Opacity')
print('PASS: the base glyphs named and their deeds told in all 17 cultures; the five look words in each')

-- State: kept per base, the teal not written, a bad line skipped.
assert(C.set('1:2:3:4', 3) and C.colorOf('1:2:3:4') == 3)
assert(files[root .. 'base-look.txt']:find('color 1:2:3:4 3', 1, true))
assert(select(2, C.set('1:2:3:4', 3)) == false, 'the same colour changes nothing')
C.set('1:2:3:4', 0)
assert(not files[root .. 'base-look.txt']:find('1:2:3:4', 1, true), 'teal is the absence of a line')
-- 20 was Rose's number before a free colour left (never released): skipped as any unknown number, no crash.
files[root .. 'base-look.txt'] = 'color -5:6:7:8 17\ncolor 1:1:1:1 99\ncolor 9:9:9:9 19\ncolor 2:2:2:2 20\njunk\n'
local C3 = dofile(root .. 'src/colors.lua')(withUtil(E))
assert(C3.colorOf('-5:6:7:8') == 17 and C3.colorOf('1:1:1:1') == 0)
assert(C3.colorOf('9:9:9:9') == 19 and C3.colorOf('2:2:2:2') == 0, 'Rose kept at 19; a line naming 20 skipped')
print('PASS: base-look.txt keeps each base\'s colour; the teal and bad lines are not kept')

-- A request: the sender's guild must own the base and have researched the colour.
do
    local function items(list)
        return {ForEach = function(_, fn) for i, e in ipairs(list) do fn(i, {get = function() return e end}) end end}
    end
    local function entry(id, work, required) return {ResearchId = FName(id), WorkAmount = work, RequiredWorkAmount = required} end
    local guild = {Lab = {ResearchRepInfoArray = {Items = items({entry('GG_Color_Red', 10, 10), entry('GG_Color_Blue', 1, 10)})}}}
    local ours = {A = 1, B = 2, C = 3, D = 4}
    local base = {bTemporary = false, IsAvailable = function() return true end, GetId = function() return ours end,
        GetGroupIdBelongTo = function() return {A = 9, B = 9, C = 9, D = 9} end}
    guild.GetId = function() return {A = 9, B = 9, C = 9, D = 9} end
    all.PalBaseCampModel = {base}
    all.PalGroupGuild = {guild}
    local records = {}
    local palbox = {bReplicates = true, FlushNetDormancy = function() end, ForceNetUpdate = function() end, GetFullName = function() return 'Palbox' end,
        K2_GetComponentsByClass = function() return {} end}
    E.preview.palboxes = function() return {['1:2:3:4'] = palbox} end
    E.preview.attach = function(_, at, check)
        local c = {RelativeLocation = {X = at.X, Y = at.Y, Z = at.Z}, GetFullName = function() return 'Record' end}
        c.K2_SetRelativeLocation = function(self, l) self.RelativeLocation = {X = l.X, Y = l.Y, Z = l.Z} end
        assert(check(c)); records[#records + 1] = c; return c
    end
    E.stand = {senderGuild = function() return '9:9:9:9', guild end}
    local fp = 1 ~ 2 ~ 3 ~ 4
    assert(C.onRequest({}, {A = 0x47475310, B = 1, C = 1, D = 0}) == nil, 'a stand setting is left to the stand')
    assert(C.onRequest({}, C.encode(fp, 10)) == false, 'Blue is not finished: refused')
    assert(C.onRequest({}, C.encode(fp ~ 1, 1)) == false, 'another base: refused')
    assert(C.onRequest({}, C.encode(fp, 1)) == true and C.colorOf('1:2:3:4') == 1, 'Red is finished: kept')
    assert(#records == 0, 'nothing is constructed inside the request hook: the record is left to the next serve')
    local passed
    E.colorCosts = {pass = function(g) passed = g end}
    C.serve()
    assert(#records == 1 and records[1].RelativeLocation.X == 1 and records[1].RelativeLocation.Y == 1, 'the next serve makes the record: Red and the guild\'s mask')
    assert(passed and passed['9:9:9:9'] == guild and next(passed, '9:9:9:9') == nil, 'the serve hands the cost check the guilds of the bases it owns')
    -- (14 Dec, perf audit) the masks come from the costs pass's own list, not a second walk of the lab
    do
        local walks = 0
        local items = guild.Lab.ResearchRepInfoArray.Items
        local forEach = items.ForEach
        items.ForEach = function(self, fn) walks = walks + 1; return forEach(self, fn) end
        E.colorCosts = {pass = function() return {['9:9:9:9'] = {}} end}   -- the pass says: no colour researched
        C.serve()
        items.ForEach = forEach
        assert(walks == 0, 'the lab is not walked again by the serve: ' .. walks)
        assert(records[1].RelativeLocation.Y == 0, 'the mask is the pass\'s list (none), not the lab\'s (Red)')
        E.colorCosts = {pass = function(g) passed = g end}
        C.serve()
        assert(records[1].RelativeLocation.Y == 1, 'without a list the mask is read from the lab as before')
    end
    -- (14 Dec, perf audit) the golden check, with the real costs pass: a cost raised in this pass (Red's work written up to
    -- its new cost) and the others as the lab holds them; one walk of the lab per serve, and the mask the old second walk
    -- reads from the lab afterwards.
    do
        local lab = guild.Lab.ResearchRepInfoArray
        local oldItems = lab.Items
        local red = entry('GG_Color_Red', 10000000, 20000000)   -- finished at the old cost: raised to the new one
        lab.Items = items({red, entry('GG_Color_Blue', 1, 10), entry('GG_Color_Sky', 600000, 600000),
            entry('GG_Color_Orange', 5, 20000000), entry('Tech_Other', 3, 3)})
        local walks, forEach = 0, lab.Items.ForEach
        lab.Items.ForEach = function(self, fn) walks = walks + 1; return forEach(self, fn) end
        E.colorCosts = dofile(root .. 'src/color_costs.lua')(withUtil({root = '/golden/', fs = fs, valid = valid, log = function() end}))
        C.serve()
        assert(walks == 1, 'one walk of the lab in a serve with the costs pass: ' .. walks)
        assert(red.WorkAmount == 20000000, 'fixture: the pass raised Red\'s work')
        local mask = C.guildMask(guild)
        assert(mask ~= 0 and records[1].RelativeLocation.Y == mask, 'the mask equals the lab read again after the writes: ' .. mask .. ' ' .. records[1].RelativeLocation.Y)
        local function bit(name) for i = 1, #C.COLORS do if C.id(i) == 'GG_Color_' .. name then return 1 << (i - 1) end end end
        assert(mask & bit('Red') ~= 0 and mask & bit('Sky') ~= 0 and mask & bit('Blue') == 0 and mask & bit('Orange') == 0,
            'Red (raised, finished) and Sky in; Blue and Orange out')
        lab.Items = oldItems
    end
    E.colorCosts = nil
    config.resetToVanilla = true
    assert(C.onRequest({}, C.encode(fp, 0)) == false and C.colorOf('1:2:3:4') == 1, 'reset to vanilla: refused')
    config.resetToVanilla = false
    assert(C.onRequest({}, C.encode(fp, 0)) == true and C.colorOf('1:2:3:4') == 0, 'the teal is always allowed')
    assert(records[1].RelativeLocation.X == 0, 'the record moved in place')
    -- Colour research Off (PK, 13 Dec): no lock. Every guild is served every colour and a request needs no research.
    local ALL = (1 << 17) - 1
    local world = {colorResearch = false}
    E.worldOn = function(key) return world[key] ~= false end
    assert(C.ALL == ALL)
    assert(C.onRequest({}, C.encode(fp, 10)) == true and C.colorOf('1:2:3:4') == 10, 'Blue is not researched but the lock is Off: kept')
    assert(records[1].RelativeLocation.X == 10 and records[1].RelativeLocation.Y == ALL, 'the record shows the colour with every colour free')
    C.serve()
    assert(records[1].RelativeLocation.Y == ALL and records[1].RelativeLocation.Z == 13000001, 'the next serve writes mask ALL, record format unchanged')
    assert(C.readRecord(records[1].RelativeLocation) == 10 and select(2, C.readRecord(records[1].RelativeLocation)) == ALL, 'a 0.2.6 client reads it')
    all.PalGroupGuild = {}   -- a guild the server cannot find is served all the same
    C.serve()
    assert(records[1].RelativeLocation.Y == ALL, 'every guild gets the full mask, found or not')
    all.PalGroupGuild = {guild}
    world.colorResearch = true
    C.serve()
    assert(records[1].RelativeLocation.Y == 1, 'the lock On again: the guild\'s own mask')
    assert(C.onRequest({}, C.encode(fp, 11)) == false and C.colorOf('1:2:3:4') == 10, 'Indigo is not researched and the lock is On: refused')
    -- The free colours (PK, 13 Dec): taken with the lock On and no research; the mask still carries researched colours only.
    -- 0.2.6's reader (git show v0.2.6-beta:src/colors.lua): Z 13000001, X 0..17, Y under 2^17.
    local function old(at) if at.Z == 13000001 and at.X >= 0 and at.X <= 17 and at.Y >= 0 and at.Y < (1 << 17) then return at.X, at.Y end end
    assert(C.onRequest({}, C.encode(fp, 18)) == true and C.colorOf('1:2:3:4') == 18, 'Plum needs no research: kept')
    C.serve()
    assert(records[1].RelativeLocation.X == 18 and records[1].RelativeLocation.Y == 1, 'Plum worn, the guild\'s mask unchanged (no bit for a free colour)')
    assert(old(records[1].RelativeLocation) == nil and C.readRecord(records[1].RelativeLocation) == 18, 'a 0.2.6 client refuses it (teal there); a new one reads Plum')
    assert(C.onRequest({}, C.encode(fp, 19)) == true and C.colorOf('1:2:3:4') == 19, 'Rose too')
    world.colorResearch = false
    C.serve()
    assert(records[1].RelativeLocation.Y == ALL, 'lock Off: ALL, still the 17 researched bits only')
    assert(C.onRequest({}, C.encode(fp, 1)) == true, 'Red')
    C.serve()
    assert(old(records[1].RelativeLocation) == 1 and select(2, old(records[1].RelativeLocation)) == ALL, 'a 0.2.6 client reads a researched colour with the lock Off')
    world.colorResearch = true
    C.serve()
    assert(old(records[1].RelativeLocation) == 1 and select(2, old(records[1].RelativeLocation)) == 1, 'and with it On')
    C.set('1:2:3:4', 0)
    E.worldOn = nil
end
print('PASS: a request needs the sender\'s guild to own the base and to have finished the colour\'s research; with the lock Off every colour is served and accepted; the free colours need none and never enter the mask')

-- Paint: a Palbox with a record wears its colour; the teal puts the game's maps back.
do
    local function mid(name)
        return {name = name, set = {}, vec = {}, GetFullName = function() return name end, IsA = function() return true end,
            SetTextureParameterValue = function(self, k, v) self.set[k.name] = v end,
            SetVectorParameterValue = function(self, k, v) self.vec[k.name] = v end}
    end
    local screen, base, sphere, curtain = mid('MID screen'), mid('MID base'), mid('MID sphere'), mid('MID curtain')
    local record = {RelativeLocation = {X = 1, Y = 1, Z = C.RECORD}, GetFullName = function() return 'Record' end,
        GetClass = function() return {GetFullName = function() return 'Class /Script/Engine.SceneComponent' end} end}
    local palbox = {GetFullName = function() return 'Palbox' end,
        PCStaticMesh = {GetMaterial = function(_, i) return i == 0 and screen or base end},
        PalSphereLight = {GetMaterial = function() return sphere end},
        AreaRange = {GetMaterial = function() return curtain end},
        K2_GetComponentsByClass = function() return {{get = function() return record end}} end}
    all.BP_BuildObject_PalBoxV2_C = {palbox}
    all.PalTimeManager = {{}}
    local imported = {}
    local game = {}
    E.objects.tracked = function(name) return all[name] end
    E.objects.find = function(path)
        if path:find('SceneComponent') then return {} end
        if path:find('KismetRenderingLibrary') then
            return {ImportFileAsTexture2D = function(_, _, file)
                local f = io.open(file, 'rb'); local data = f:read('a'); f:close()
                imported[#imported + 1] = {file = file, size = #data}
                return {GetFullName = function() return 'Texture ' .. file end}
            end}
        end
        game[path] = game[path] or {GetFullName = function() return path end}
        return game[path]
    end
    local scratchRoot = os.getenv('GG_COLORS_ROOT')
    if scratchRoot then E.root = scratchRoot end
    C.paintPass()
    assert(screen.set['Emissive Texture'] and base.set['Emissive Texture'] and sphere.set['Emissive Texture'], 'the three maps in red')
    assert(#imported == 3, 'three imports for one colour')
    assert(screen.vec.BaseColor.R > screen.vec.BaseColor.G and curtain.vec.Color.R > curtain.vec.Color.B, 'screen tint and curtain in red')
    assert(C.tint(palbox) == 1, 'GG\'s effects read the Palbox\'s colour')
    C.paintPass()
    assert(#imported == 3, 'nothing again while nothing changed')
    record.RelativeLocation = {X = 0, Y = 1, Z = C.RECORD}
    C.paintPass()
    assert(screen.set['Emissive Texture'] == game['/Game/Pal/Model/Other/PalBox/Material/T_PalBoxScreen_E.T_PalBoxScreen_E'], 'teal: the game\'s own map')
    assert(screen.vec.BaseColor.G == 0.36 and C.tint(palbox) == nil)
    config.baseColors = false
    record.RelativeLocation = {X = 5, Y = 31, Z = C.RECORD}
    C.paintPass()
    assert(screen.vec.BaseColor.G == 0.36, 'colours off on this machine: the game\'s look')
    config.baseColors = nil
    -- The player's switch (Mod Settings > Base looks): every Palbox in the game's teal on THIS machine, display only. The record
    -- stays what the server wrote, the card still reads it, and it is back when the switch is.
    C.paintPass()
    assert(C.tint(palbox) == 5, 'colour 5 again (its record)')
    local colourR = screen.vec.BaseColor.R
    config.showBaseColors = false
    C.paintPass()
    local tealR = screen.vec.BaseColor.R
    assert(tealR ~= colourR and screen.vec.BaseColor.G == 0.36 and C.tint(palbox) == nil, 'showBaseColors = false: the teal here, no tint for the effects')
    assert(select(1, C.of(palbox)) == 5 and select(2, C.of(palbox)) == 31 and record.RelativeLocation.X == 5, 'the record is untouched and the card still reads the colour')
    config.showBaseColors = nil
    C.paintPass()
    assert(screen.vec.BaseColor.R ~= tealR and C.tint(palbox) == 5, 'switched back on: the colour is painted again')
    -- The world's switch (World Settings, else config.lua; main.lua's E.worldOn): colours do not exist in that world
    local world = {baseColors = false}
    E.worldOn = function(key) return world[key] ~= false end
    C.paintPass()
    assert(screen.vec.BaseColor.R == tealR and C.tint(palbox) == nil, 'the world\'s Base colours off: the teal')
    world.baseColors = true
    C.paintPass()
    assert(screen.vec.BaseColor.R == colourR and C.tint(palbox) == 5, 'on in the world: painted')
    E.worldOn = nil
end
print('PASS: a Palbox with a record wears its colour, back to the game\'s maps for the teal; the player\'s and the world\'s switches')

-- (14 Dec, perf audit) A Palbox coming into view: each colour map to make is one of the 1 s pass's first-sight steps
-- (src/util.lua budget), set as soon as it is in; the teal's maps are the game's, set at once; a Palbox painted before is
-- painted at once, whatever the budget.
do
    local function mid(name)
        return {name = name, set = {}, vec = {}, GetFullName = function() return name end, IsA = function() return true end,
            SetTextureParameterValue = function(self, k, v) self.set[k.name] = v end,
            SetVectorParameterValue = function(self, k, v) self.vec[k.name] = v end}
    end
    local function box(name, x)
        local b = {screen = mid(name .. ' screen'), base = mid(name .. ' base'), sphere = mid(name .. ' sphere'), curtain = mid(name .. ' curtain')}
        b.record = {RelativeLocation = {X = x, Y = 1, Z = C.RECORD}, GetFullName = function() return name .. '.Record' end,
            GetClass = function() return {GetFullName = function() return 'Class /Script/Engine.SceneComponent' end} end}
        b.palbox = {GetFullName = function() return name end,
            PCStaticMesh = {GetMaterial = function(_, i) return i == 0 and b.screen or b.base end},
            PalSphereLight = {GetMaterial = function() return b.sphere end},
            AreaRange = {GetMaterial = function() return b.curtain end},
            K2_GetComponentsByClass = function() return {{get = function() return b.record end}} end}
        return b
    end
    local red, teal = box('PalboxRed', 2), box('PalboxTeal', 0)   -- Orange: no map of it made yet in this file
    all.BP_BuildObject_PalBoxV2_C = {red.palbox, teal.palbox}
    all.PalTimeManager = {{}}
    local imported, game = 0, {}
    E.objects.tracked = function(name) return all[name] end
    E.objects.find = function(path)
        if path:find('SceneComponent') then return {} end
        if path:find('KismetRenderingLibrary') then
            return {ImportFileAsTexture2D = function(_, _, file)
                imported = imported + 1
                local n = imported
                return {GetFullName = function() return 'Texture ' .. file .. ' ' .. n end}
            end}
        end
        game[path] = game[path] or {GetFullName = function() return path end}
        return game[path]
    end
    local scratchRoot = os.getenv('GG_COLORS_ROOT')
    if scratchRoot then E.root = scratchRoot end
    local B = E.util.budget()
    local function pass(taken)
        B.pass()
        if taken then assert(B.take('dock', 'another Palbox'), 'another step had the turn') end
        C.paintPass(nil, B)
        B.close()
    end
    local function worn(text) local n = 0; for _, m in ipairs(logs) do if m:find(text, 1, true) then n = n + 1 end end; return n end
    local redSaid, tealSaid = worn('now wears Orange'), worn('now wears the game\'s teal')
    pass(true)
    assert(imported == 0 and teal.screen.set['Emissive Texture'] == game['/Game/Pal/Model/Other/PalBox/Material/T_PalBoxScreen_E.T_PalBoxScreen_E']
        and teal.base.set['Emissive Texture'] and teal.sphere.set['Emissive Texture'], 'the teal\'s maps are the game\'s: set at once, no step')
    assert(worn('now wears the game\'s teal') == tealSaid + 1, 'and said')
    assert(red.screen.vec.BaseColor and not red.screen.set['Emissive Texture'], 'the red waits: its tint only')
    pass()
    assert(imported == 1 and red.screen.set['Emissive Texture'] and not red.base.set['Emissive Texture'], 'one map a second, set as soon as it is in')
    assert(worn('now wears Orange') == redSaid, 'not said before it is done')
    pass()
    assert(imported == 2 and red.base.set['Emissive Texture'] and not red.sphere.set['Emissive Texture'])
    pass()
    assert(imported == 3 and red.sphere.set['Emissive Texture'] and worn('now wears Orange') == redSaid + 1, 'the third: painted, said once')
    pass()
    assert(imported == 3 and worn('now wears Orange') == redSaid + 1, 'nothing more')
    -- painted before: a new colour's three maps at once, the pass's step held by another
    red.record.RelativeLocation = {X = 3, Y = 31, Z = C.RECORD}
    teal.record.RelativeLocation = {X = 4, Y = 31, Z = C.RECORD}
    pass(true)
    assert(imported == 9, 'a Palbox painted before is painted at once: ' .. imported)
    -- no budget (any caller but main.lua's pass): at once, as before
    all.BP_BuildObject_PalBoxV2_C = {box('PalboxNew', 6).palbox}
    C.paintPass()
    assert(imported == 12, 'no budget: the three maps at once')
    all.BP_BuildObject_PalBoxV2_C = nil
end
print('PASS: a first-sight colour makes one map a second, the teal at once; a Palbox painted before is painted at once')

-- (14 Dec, perf audit) 'base ready' (main.lua): the rendering library and the three teal maps looked up by name, for the
-- first sight to find in hand (src/objects.lua keeps them); none with the world's colours off or on a dedicated server.
do
    local finds = {}
    local find = E.objects.find
    E.objects.find = function(path) finds[#finds + 1] = path; return {} end
    C.prewarm()
    table.sort(finds)
    assert(table.concat(finds, ' ') == '/Game/Pal/Model/Other/PalBox/Material/T_PalBoxBase_E.T_PalBoxBase_E /Game/Pal/Model/Other/PalBox/Material/T_PalBoxScreen_E.T_PalBoxScreen_E /Game/Pal/Model/Other/PalSphereLight/T_PalSphere_E.T_PalSphere_E /Script/Engine.Default__KismetRenderingLibrary',
        table.concat(finds, ' '))
    finds = {}
    E.worldOn = function(key) return key ~= 'baseColors' end
    C.prewarm()
    assert(#finds == 0, 'the world\'s Base colours off: nothing looked up')
    E.worldOn = nil
    local server = E.runtime.dedicatedServer
    E.runtime.dedicatedServer = function() return true end
    C.prewarm()
    assert(#finds == 0, 'a dedicated server: nothing looked up')
    E.runtime.dedicatedServer = server
    E.objects.find = find
end
print('PASS: base ready looks up the rendering library and the three teal maps by name')

-- The card (src/color_ui.lua) on fake widgets: the glyph section follows the Palbox's glyph record, its cells dim and
-- frame as the colours do, a locked click names the deed, a free one asks the server, pictures only from the 1 s refresh.
do
    local made, counter = {}, 0
    local writes, creates = 0, 0   -- every Set call on a fake widget; every WidgetBlueprintLibrary:Create
    local function widget(kind)
        counter = counter + 1
        local w = {kind = kind, id = counter, state = {}, calls = {}}
        local id = counter; w.GetFullName = function() return kind .. '_' .. id end
        w.GetClass = function() return {isText = kind == 'Text' or kind == 'Example'} end
        w.IsA = function() return true end
        setmetatable(w, {__index = function(t, k)
            if type(k) ~= 'string' or not k:match('^%u') then return nil end
            return function(self, v)
                self.calls[k] = (self.calls[k] or 0) + 1
                writes = writes + (k:match('^Set') and 1 or 0)
                if k:match('^Set') then self.state[k:sub(4)] = v end
                if k:match('^Add') then return widget('Slot') end
            end
        end})
        made[#made + 1] = w
        return w
    end
    -- The game's timer: ExecuteInGameThreadWithDelay(0, fn) runs fn at the start of a later frame. Queued here; drain() runs the
    -- queue a tick at a time (what a tick queues runs on the next one) and gives the number of ticks.
    local queue = {}
    ExecuteInGameThreadWithDelay = function(_, fn) queue[#queue + 1] = fn end
    local function drain(onTick, most)
        local ticks = 0
        while #queue > 0 and ticks < (most or math.huge) do
            local due = queue
            queue = {}
            ticks = ticks + 1
            for _, fn in ipairs(due) do fn() end
            if onTick then onTick(ticks) end
        end
        return ticks
    end
    local textClass = {isText = true}
    local example = widget('Example')
    example.GetClass = function() return textClass end
    local campInfo = widget('CampInfo')
    campInfo.GetFName = function() return {ToString = function() return 'CampInfo' end} end
    campInfo.GetChildrenCount = function() return 0 end
    local cardSlot
    campInfo.AddChildToCanvas = function() cardSlot = widget('Slot'); return cardSlot end
    local net = {sent = {}}
    net.RequestRepair_ToServer = function(self, g) self.sent[#self.sent + 1] = g end
    local screen = widget('Screen')
    screen.WidgetTree = {}
    screen.WBP_IngameMenu_MissionLevelEffect_1 = {Text_Efefct = example, GetParent = function() return campInfo end}
    screen.GetBaseCampModel = function() return {alive = true, GetId = function() return {A = 1, B = 2, C = 3, D = 4} end} end
    screen.GetOwningPlayer = function() return {Transmitter = {GetMapObject = function() return net end}} end
    screen.IsActivated = function() return true end
    local released = {}
    local hooks = {}
    StaticConstructObject = function(cls, _, name)
        local kind = cls.isText and 'Text' or cls.path:match('[^.]+$')
        return widget(kind)
    end
    local finds, classChecks = {}, 0   -- objects.find calls by path; full-name checks of a kept class (the card's own counters)
    local missing = {}    -- paths LoadAsset cannot give (a game build without the class)
    LoadAsset = function(path)
        if missing[path] then return nil end
        local kind = path:find('ListContentSlider', 1, true) and 'Slider' or path:find('CheckBox_0', 1, true) and 'Cell' or 'Swatch'
        return {kind = kind, GetFullName = function() classChecks = classChecks + 1; return kind .. 'Class' end}
    end
    RegisterHook = function(path, fn) hooks[path] = fn end
    local palbox = {alive = true}
    local paletteIndex, glyphRecord, glyphServer = 2, nil, nil
    local iconCalls, icons, importing = 0, {}, nil
    local ui = {root = root, config = {}, valid = valid, log = function(m) logs[#logs + 1] = m end,
        guard = function(_, fn) fn() end, colorTexts = dofile(root .. 'src/color_texts.lua').get,
        objects = {all = function(name) return name == 'WBP_IngameMenu_Mission_C' and {screen} or {} end,
            tracked = function(name) return name == 'PalTimeManager' and {{alive = true}} or nil end,
            find = function(path)
                finds[path] = (finds[path] or 0) + 1
                if path:find('WidgetBlueprintLibrary') then
                    return {Create = function(_, _, cls)
                        creates = creates + 1
                        local w = widget(cls and cls.kind or 'Swatch')
                        if w.kind == 'Slider' then
                            -- the game's stepped slider: its value, its text, its bar parts (the fake gives a function for any capitalised name)
                            w.CurrentValue = 0
                            w.BP_PalTextBlock_Value = widget('Text')
                            w.Slider, w.ProgressBar = {GetParent = function() return {} end}, {}
                        elseif w.kind == 'Cell' then
                            w.PalCheckBox = widget('Tick')
                        end
                        return w
                    end}
                end
                return {path = path}
            end},
        runtime = {dedicatedServer = function() return false end},
        stand = {key = function() return '1:2:3:4' end, fingerprint = function() return 7 end},
        preview = {palboxes = function() return {['1:2:3:4'] = palbox} end}}
    ui.colors = setmetatable({of = function() return paletteIndex, 0x3FFFF end}, {__index = C})
    -- the look's own functions and the list are the real module's (its steps, its numbers, its 38 shapes); the rest is the
    -- stub of the card's other tests
    local Real = dofile(root .. 'src/glyph.lua')(withUtil(E))
    local LIST = {}
    for i, s in ipairs(Real.LIST) do LIST[i] = {id = s.id} end
    ui.glyph = {LIST = LIST, enabled = function() return true end,
        STEPS = Real.STEPS, stepIndex = Real.stepIndex, defaultLook = Real.defaultLook, lookCode = Real.lookCode, sameLook = Real.sameLook,
        encodeLook = Real.encodeLook, LOOKS = Real.LOOKS, legacyCode = Real.legacyCode,
        of = function() if glyphRecord then return glyphRecord.shape, glyphRecord.mask, glyphRecord.look, glyphRecord.band end end,
        server = function() return glyphServer end, FREE = Real.FREE, LEGACY_SHAPES = Real.LEGACY_SHAPES,
        unlocked = function(mask, shape) return shape == 0 or (mask >> (shape - 1)) & 1 == 1 end,
        encode = function(fp, shape) return {A = 0x47475322, B = fp, C = shape, D = 0} end, fit = Real.fit,
        icon = function(i, _, noImport)
            iconCalls = iconCalls + 1
            if importing and not icons[i] then
                if noImport then return nil, false end
                importing = importing + 1   -- an import tried this pass
                return nil, true
            end
            return icons[i]
        end}
    local U = dofile(root .. 'src/color_ui.lua')(withUtil(ui))
    local t = ui.colorTexts('en')

    local function texts() local r = {}; for _, w in ipairs(made) do if w.kind == 'Text' then r[#r + 1] = w end end; return r end
    local function slotOf() return cardSlot end

    -- No glyph record: the card is today's, the glyph section collapsed.
    finds, classChecks = {}, 0
    U.refresh(100)
    -- (perf audit, 14 Dec) a build looks each widget class up once, not once per widget: objects.find compares a full name on
    -- every call. The swatch class is checked once per build, not once per cell: what remains (22) is the 1 s refresh's own
    -- loads and hooks and the look lines' slider and cell (was 80, one more per cell).
    for path, n in pairs(finds) do assert(n == 1, path .. ' looked up ' .. n .. ' times in one build') end
    assert(classChecks <= 22, 'the kept classes checked ' .. classChecks .. ' times in one refresh that builds the card')
    -- (perf audit, 14 Dec) paint is the only writer of what it paints: the build leaves each cell's frame, picture and lock
    -- and a colour swatch's colour to the first paint, in the same call, so each is written once (was twice: built collapsed,
    -- then collapsed again by the first paint, whose S.shown starts empty).
    local function cellParts(swatch)
        local parts, from = {}, nil
        for j, w in ipairs(made) do if w == swatch then from = j; break end end
        for k = from + 1, #made do
            local x = made[k]
            if x.kind == 'SizeBox' and x.state.WidthOverride == 54 then break end
            if x.kind == 'Image' then parts[#parts + 1] = x end
        end
        return parts
    end
    local function writtenOnce(first, last)
        local n = 0
        for _, w in ipairs(made) do
            if w.kind == 'Swatch' then
                n = n + 1
                if n >= first and n <= last then
                    assert((w.calls.SetRenderOpacity or 0) == 1, 'swatch ' .. n .. ': opacity written ' .. tostring(w.calls.SetRenderOpacity))
                    if n <= 20 then assert(w.calls.SetColor == 1, 'colour ' .. n .. ': colour written ' .. tostring(w.calls.SetColor)) end
                    for p, x in ipairs(cellParts(w)) do
                        assert(x.calls.SetVisibility == 1, 'cell ' .. n .. ' part ' .. p .. ': visibility written ' .. tostring(x.calls.SetVisibility))
                    end
                end
            end
        end
    end
    writtenOnce(1, 20)
    -- (perf audit, 14 Dec) a Palbox without a glyph record: the 20 colour cells only, no glyph cell made or on its way
    local function count(kind) local n = 0; for _, w in ipairs(made) do if w.kind == kind then n = n + 1 end end; return n end
    assert(count('Swatch') == 20 and count('Slider') == 0 and #queue == 0, 'no record: the 20 colour cells only, no glyph grid on its way')
    local boxes = {}
    for _, w in ipairs(made) do if w.kind == 'VerticalBox' then boxes[#boxes + 1] = w end end
    local section = boxes[2]
    assert(section and section.state.Visibility == 1, 'no record: the section is collapsed')
    local base = slotOf()
    local plain = base.state.Size.Y
    -- (15 Dec, PK: bigger cells, spaced evenly edge to edge) cells of 54, 6 to a row, the rows exactly as wide as a look line
    -- (352): 5.6 between two cells and between two rows; the card 388 wide with or without the look lines
    local function near(a, b) return math.abs(a - b) < 1e-6 end
    local GAP = (352 - 6 * 54) / 5
    assert(near(GAP, 5.6) and U.GAP == GAP and U.CELL == 54 and U.COLUMNS == 6 and U.PAGE == 18 and 6 * 54 + 5 * GAP == 352)
    assert(near(plain, 18 + 10 + 22 + 6 + 4 * 54 + 3 * GAP) and base.state.Size.X == 388,
        'the colour-only card: 288.8 x 388 (padding 18 and 10, title, its gap of 6, four rows of 54 cells): ' .. plain)
    assert(texts()[1].state.Text.text == 'Base Color: Orange' and texts()[2].state.Text.text == '', 'the colour title as before, the glyph title empty')
    U.refresh(100.5)
    assert(count('Swatch') == 20 and #queue == 0, 'still none a second later')
    -- A record comes: the frame that first sees it makes no glyph cell. The card takes its height at once (no jump later: a
    -- page's three rows and the page line under them), the section stays collapsed; the first page's 18 cells come a row a
    -- tick (the page line's two buttons with the first row), the section shows with the page's last row, and the look lines
    -- (4 sliders, 2 cells) come on one more tick. The other pages are not made.
    local PAGE_H = 3 * 54 + 2 * GAP
    local GLYPHS_H = 10 + 22 + 6 + PAGE_H + GAP + 26
    glyphRecord = {shape = 0, mask = 1}
    creates = 0
    U.refresh(101)
    assert(creates == 0 and count('Swatch') == 20, 'no glyph cell in the frame that first sees the record')
    assert(section.state.Visibility == 1 and near(base.state.Size.Y, plain + GLYPHS_H), 'the glyph height at once, the section collapsed')
    local perTick, shownAt = {}, nil
    local ticks = drain(function(tick)
        perTick[tick], creates = creates, 0
        if not shownAt and section.state.Visibility == 0 then shownAt = tick end
    end)
    assert(ticks == 4, 'the first page\'s three rows and the look lines: ' .. ticks .. ' ticks')
    assert(perTick[1] == 2 + 6, 'the first tick: the page line\'s two buttons and a row, not ' .. perTick[1])
    for tick, n in ipairs(perTick) do assert(n <= 8, 'tick ' .. tick .. ' made ' .. n .. ' widgets of the game') end
    assert(perTick[4] == 4 + 2, 'the look lines\' tick: 4 sliders and 2 cells')
    assert(shownAt == 3, 'the section shows with the page\'s last row, not before: tick ' .. tostring(shownAt))
    assert(count('Swatch') == 20 + 2 + 18 and count('Slider') == 4 and count('Cell') == 2,
        'the colours, the page buttons, the first page and the look lines made; nothing of the other pages: ' .. count('Swatch'))
    assert(near(base.state.Size.Y, plain + GLYPHS_H), 'the card did not move')
    writtenOnce(21, 40)
    -- the next 1 s pass puts the game's lock on the new glyph cells (as it does for every new cell); after it, a paint with
    -- nothing changed writes nothing
    U.refresh(101.5)
    writes = 0
    U.refresh(101.7)
    assert(writes == 0, 'a paint with nothing new wrote ' .. writes .. ' values')
    local _, S = next(U.screens)
    local function G(i) return S.glyphItems[i] end
    local sw = {}
    for i, w in ipairs(made) do if w.kind == 'Swatch' then sw[#sw + 1] = {w = w, at = i} end end
    -- every cell is a fixed 54 x 54 box, whatever the swatch's own 36 and whether a picture is in, and the swatch fills it
    -- inside the frame
    local boxed, filled, looks = 0, 0, #made
    for j, w in ipairs(made) do if w.kind == 'Slider' then looks = j; break end end   -- the look lines come after the grids
    for j, w in ipairs(made) do
        if w.kind == 'SizeBox' and w.state.WidthOverride == 54 and w.state.HeightOverride == 54 then boxed = boxed + 1 end
        local p = j < looks and w.kind == 'Slot' and w.state.Padding
        if p and p.Left == 2 and p.Top == 2 and w.state.HorizontalAlignment == 0 and w.state.VerticalAlignment == 0 then filled = filled + 1 end
    end
    assert(boxed == 20 + 18, 'each of the 38 cells in a 54 x 54 box, not ' .. boxed)
    assert(filled == 38 + 17, 'the 38 swatches and the page\'s 17 pictures fill their cell inside the frame, not ' .. filled)
    -- the page place keeps a page's height; the page line: two buttons a cell wide (under the first and last columns), the page
    -- between them over the rest of the width
    local stackBox, buttons, between = nil, 0, nil
    for _, w in ipairs(made) do
        if w.kind == 'SizeBox' and w.state.WidthOverride == 352 and w.state.HeightOverride and near(w.state.HeightOverride, PAGE_H) then stackBox = w end
        if w.kind == 'SizeBox' and w.state.WidthOverride == 54 and w.state.HeightOverride == 26 then buttons = buttons + 1 end
        if w.kind == 'SizeBox' and w.state.WidthOverride == 352 - 2 * 54 and w.state.HeightOverride == 26 then between = w end
    end
    assert(stackBox and buttons == 2 and between, 'the page place, the two buttons and the page number between them')
    -- Display order (PK, 14 Dec): the teal, Plum and Rose side by side in the top row, the researched ones after them in their
    -- own order; the glyphs Off, the free ones, the guild, the towers, the arenas, then the newer deeds in LIST order. The wire
    -- numbers stay the list indices.
    local COLOR_ORDER = {0, 18, 19, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17}
    local colorAt = {}
    assert(#U.colorOrder() == 20 and U.colorOrder()[21] == nil, 'the teal and 19 colours: 20 places')
    for at, i in ipairs(U.colorOrder()) do
        assert(i == COLOR_ORDER[at], 'colour place ' .. at)
        colorAt[i] = at
        local l, c = C.linear(i), sw[at].w.state.Color
        assert(c and c.R == l[1] and c.G == l[2] and c.B == l[3], 'the cell at place ' .. at .. ' wears colour ' .. i)
    end
    local function colourCell(i) return sw[colorAt[i]] end
    local wantGlyphs = {'camp', 'star', 'heart', 'leaf', 'bolt', 'guild', 'tower_grass', 'tower_forest', 'tower_desert', 'tower_electric',
        'tower_snow', 'tower_sakurajima', 'tower_viking', 'arena_bronze', 'arena_silver', 'arena_gold', 'arena_platinum', 'arena_diamond',
        'arena_master', 'arena_legend', 'swords', 'wreath', 'skull', 'shield', 'claws', 'strike', 'swirl', 'chest', 'keyhole', 'nest', 'wheat',
        'revive', 'handshake', 'moon_eye', 'beam_star', 'snowflake', 'bulb', 'feather'}
    local glyphOrder = U.glyphOrder()
    assert(#glyphOrder == 39 and glyphOrder[1] == 0, 'Off first, 39 cells')
    for at, i in ipairs(glyphOrder) do
        if at > 1 then assert(LIST[i].id == wantGlyphs[at - 1], 'glyph place ' .. at .. ': ' .. LIST[i].id) end
        if at <= 18 then assert(G(i), 'place ' .. at .. ' is on the first page, made') else assert(not G(i), 'place ' .. at .. ' is not made yet') end
    end
    -- rows of 6: the colour grid makes 4 rows (6, 6, 6, 2: PK, "we jump one line if needed"), the page 3; the HorizontalBoxes
    -- before the look lines' own are these rows and the page line
    local rows, lastColour = 0, sw[20].at
    local colourRows = {}
    for j, w in ipairs(made) do if w.kind == 'HorizontalBox' and j < lastColour then rows = rows + 1; colourRows[rows] = j end end
    assert(rows == 4, 'four rows of colours, not ' .. rows)
    local perRow = {0, 0, 0, 0}
    for k = 1, 20 do
        local r = 1
        for n = 2, 4 do if sw[k].at > colourRows[n] then r = n end end
        perRow[r] = perRow[r] + 1
    end
    assert(perRow[1] == 6 and perRow[2] == 6 and perRow[3] == 6 and perRow[4] == 2, 'rows of 6, 6, 6 and 2 colour cells: ' .. table.concat(perRow, ', '))
    -- the top row starts with the teal, Plum, Rose (the free ones, PK 14 Dec: "put it at the top beside the base glyph"), then
    -- the researched in order
    assert(U.colorOrder()[1] == 0 and U.colorOrder()[2] == 18 and U.colorOrder()[3] == 19, 'the teal, Plum and Rose side by side in the top row')
    assert(C.COLORS[18].free and C.COLORS[19].free, 'Plum and Rose are the free ones')
    for at, i in ipairs(U.colorOrder()) do
        if at > 3 then assert(not C.COLORS[i].free, 'place ' .. at .. ': a researched colour') end
    end
    for k = 1, 3 do assert(sw[k].at < colourRows[2], 'place ' .. k .. ' is in the top row') end
    assert(sw[20].w.state.Color.R == C.linear(17)[1], 'the last colour cell is the Prism, under the second column')
    rows = 0
    for j, w in ipairs(made) do if w.kind == 'HorizontalBox' and j > lastColour and j < looks then rows = rows + 1 end end
    assert(rows == 1 + 3, 'the page line and three rows of glyphs, not ' .. rows)
    -- the cells' slots: the space after every cell of a row but the last place of a row, 5.6; a short row keeps the columns
    -- (its cells padded as in a full row), so it starts on the left
    -- a cell box's slot in its row: the first slot with a padding after the box (the box's own slot for its overlay has none)
    local function rowSlot(j)
        for k = j + 1, #made do if made[k].kind == 'Slot' and made[k].state.Padding then return made[k] end end
    end
    local rights = {}
    for j, w in ipairs(made) do
        if w.kind == 'SizeBox' and w.state.WidthOverride == 54 and w.state.HeightOverride == 54 then
            local slot = rowSlot(j)
            assert(slot and slot.state.Padding.Left == 0, 'a cell\'s slot, nothing on its left')
            rights[#rights + 1] = slot.state.Padding.Right
        end
    end
    for k = 1, 20 do assert(rights[k] == ((k % 6 == 0) and 0 or GAP), 'colour place ' .. k .. ': ' .. tostring(rights[k])) end
    for k = 1, 18 do assert(rights[20 + k] == ((k % 6 == 0) and 0 or GAP), 'glyph place ' .. k) end
    -- the rows' slots: the gap above every row but a grid's first, none under the last (what gridH counts); the page line
    -- the same gap under the page place
    local firsts, betweenRows = 0, 0
    for j, w in ipairs(made) do
        if w.kind == 'HorizontalBox' and j < looks then
            local slot = made[j + 1]
            assert(slot and slot.kind == 'Slot' and slot.state.Padding.Bottom == 0, 'no gap under a row')
            if slot.state.Padding.Top == 0 then firsts = firsts + 1 elseif slot.state.Padding.Top == GAP then betweenRows = betweenRows + 1 end
        end
    end
    assert(firsts == 2 and betweenRows == 3 + 2 + 1, 'the two grids\' first rows, the gaps between rows, the page line: ' .. firsts .. ', ' .. betweenRows)

    -- A record: shown, the card taller, the second title names the glyph.
    assert(texts()[2].state.Text.text == 'Glyph: Off')
    local function cellOf(i) local item = G(i); for j, w in ipairs(made) do if w == item.swatch then return {w = w, at = j} end end end
    local function frameOf(i) return G(i).frame end
    local function iconOf(i) return G(i).image end
    local function lockOf(i) return G(i).lock end
    assert(frameOf(0).state.Visibility == 4 and frameOf(1).state.Visibility == 1, 'the orange frame is on Off')
    assert(cellOf(0).w.state.RenderOpacity == 1 and cellOf(1).w.state.RenderOpacity == 1, 'Off and the camp are free')
    assert(cellOf(2).w.state.RenderOpacity == 0.3 and cellOf(13).w.state.RenderOpacity == 0.3, 'unearned shapes are dimmed')
    assert(iconOf(1).state.Visibility == 1, 'no picture yet: the image stays collapsed')
    assert(cellOf(0).w.state.Color.R == 0.02 and cellOf(5).w.state.Color.B == 0.03, 'dark glass')
    assert(S.pager.count.state.Text.text == '1 / 3', 'the page line: the first of three')

    -- The pictures come from the 1 s refresh, with the base colour's tint.
    icons[1] = {GetFullName = function() return 'Texture camp' end}
    iconCalls = 0
    U.refresh(102)
    assert(iconCalls == 17, 'the refresh asks for each of the page\'s 17 pictures, not ' .. iconCalls)
    -- the card's 128 px pictures all come in one pass, and a cell that has its brush is not asked again
    importing = 0
    U.refresh(102.5)
    assert(importing == 16, 'the 16 pictures not set yet imported in one pass, not ' .. importing)
    importing = nil
    iconCalls = 0
    U.refresh(102.6)
    assert(iconCalls == 16, 'the picture already set is not asked again: 16 asks, not ' .. iconCalls)
    assert(iconOf(1).state.BrushFromTexture == icons[1] and iconOf(1).state.Visibility == 4, 'the camp picture is set and shown')
    assert(iconOf(2).state.Visibility == 1, 'a picture not imported yet stays collapsed')
    -- (16 Dec) a game picture fills its square: its cell draws it inset to its share (0.77 for the guild knot), the camp's
    -- own picture at the full cell, so both show as big
    icons[2] = {GetFullName = function() return 'Texture guild' end}
    U.refresh(102.7)
    local inset = G(2).imageSlot.state.Padding
    assert(math.abs(inset.Left - (2 + 50 * 0.23 / 2)) < 1e-9 and inset.Top == inset.Left and inset.Right == inset.Left and inset.Bottom == inset.Left, 'the guild knot inset to 0.77: ' .. tostring(inset.Left))
    assert(G(1).imageSlot.state.Padding.Left == 2, 'the camp at the full cell, inside the frame\'s 2')
    local l = C.linear(2)
    assert(math.abs(iconOf(1).state.ColorAndOpacity.R - l[1]) < 1e-9 and iconOf(1).state.ColorAndOpacity.A == 1, 'in the base colour')
    iconCalls = 0
    local sent = #net.sent
    assert(U.click(cellOf(1).w, 103) == true and #net.sent == sent + 1, 'a free shape: asked at once')
    assert(iconCalls == 0, 'a click never asks for a picture')
    local g = net.sent[#net.sent]
    assert(g.A == 0x47475322 and g.B == 7 and g.C == 1, 'the request carries the fingerprint and the shape')
    assert(texts()[2].state.Text.text == 'Glyph: Base Camp' and frameOf(1).state.Visibility == 4 and frameOf(0).state.Visibility == 1,
        'the wish shows at once')
    assert(U.click(cellOf(1).w, 103) == false and #net.sent == sent + 1, 'the same shape again asks nothing')
    U.refresh(104)
    assert(texts()[2].state.Text.text == 'Glyph: Base Camp', 'the wish holds under 5 s')
    U.refresh(109)
    assert(texts()[2].state.Text.text == 'Glyph: Off', 'the record never agreed: back to it after 5 s')

    -- A locked shape: the deed line for 6 s, nothing sent.
    sent = #net.sent
    assert(U.click(cellOf(3).w, 200) == false and #net.sent == sent)
    assert(texts()[2].state.Text.text == 'Beat the Rayne Syndicate Tower to unlock it')
    U.refresh(205)
    assert(texts()[2].state.Text.text:find('unlock it', 1, true), 'the note holds under 6 s')
    U.refresh(207)
    assert(texts()[2].state.Text.text == 'Glyph: Off', 'then the glyph again')

    -- The server's record agrees with an earned shape: named, framed, free ones lit.
    glyphRecord = {shape = 2, mask = 0x3}
    U.refresh(300)
    assert(texts()[2].state.Text.text == 'Glyph: Guild' and frameOf(2).state.Visibility == 4 and frameOf(0).state.Visibility == 1)
    assert(cellOf(2).w.state.RenderOpacity == 1 and cellOf(3).w.state.RenderOpacity == 0.3)
    assert(iconOf(2).state.RenderOpacity == 1 and iconOf(3).state.RenderOpacity == 0.5, 'a locked glyph\'s picture is dimmed with its cell')
    assert(iconOf(3).state.ColorAndOpacity.R == 0.6 and iconOf(3).state.ColorAndOpacity.G == 0.6, 'and grey')
    assert(iconOf(2).state.ColorAndOpacity.R ~= 0.6, 'an earned one wears the base colour')
    assert(lockOf(3).state.Visibility == 4 and lockOf(3).state.BrushFromTexture, 'a locked glyph wears the game\'s lock')
    assert(lockOf(2).state.Visibility == 1 and lockOf(13).state.Visibility == 4, 'an earned glyph has none')
    -- A colour click still goes as before, and Off is a request too.
    assert(U.click(colourCell(3).w, 301) == true and net.sent[#net.sent].C == 3, 'a colour cell still asks for its colour')
    assert(U.click(cellOf(0).w, 302) == true and net.sent[#net.sent].C == 0 and net.sent[#net.sent].A == 0x47475322, 'Off is asked for')

    -- A colour the guild has not researched: greyed toward its own grey, dimmed, the lock in its corner.
    local function colourLock(i)
        for j = colourCell(i).at + 2, #made do if made[j].kind == 'Image' then return made[j] end end
    end
    ui.colors.of = function() return paletteIndex, 0x3FFFF & ~(1 << 4) end   -- colour 5 not researched
    U.refresh(350)
    local five, l5 = colourCell(5).w.state, C.linear(5)
    assert(five.RenderOpacity == 0.5 and colourLock(5).state.Visibility == 4, 'colour 5: dimmed and locked')
    assert(math.abs(five.Color.G - (l5[2] + ((0.2126 * l5[1] + 0.7152 * l5[2] + 0.0722 * l5[3]) - l5[2]) * 0.6)) < 1e-9, 'greyed')
    assert(colourCell(4).w.state.RenderOpacity == 1 and colourLock(4).state.Visibility == 1, 'colour 4: free, no lock')
    ui.colors.of = function() return paletteIndex, 0x3FFFF end
    U.refresh(351)
    assert(five.RenderOpacity == 1 and five.Color.G == l5[2] and colourLock(5).state.Visibility == 1, 'researched: its colour back, no lock')
    -- Nothing researched: the free colours (Plum, Rose) stay lit, with no lock made for them; a click asks for one.
    ui.colors.of = function() return paletteIndex, 0 end
    U.refresh(352)
    -- the lock Images a colour cell made: those in the lock's tint among its parts (up to its 46 box; the card's corner dots,
    -- in the same tint, are made after the last colour cell)
    local function locksIn(i)
        local n = 0
        for _, x in ipairs(cellParts(colourCell(i).w)) do
            local c = x.state.ColorAndOpacity
            if c and c.G == 0.887069 then n = n + 1 end
        end
        return n
    end
    assert(locksIn(17) == 1 and locksIn(5) == 1 and locksIn(0) == 0, 'a researched colour has its lock, the teal none')
    for i = 18, 19 do
        assert(colourCell(i).w.state.RenderOpacity == 1, C.COLORS[i].name .. ': free, lit')
        assert(locksIn(i) == 0, C.COLORS[i].name .. ': no lock made')
    end
    assert(five.RenderOpacity == 0.5, 'a researched colour not done is dimmed')
    assert(U.click(colourCell(18).w, 353) == true and net.sent[#net.sent].C == 18 and net.sent[#net.sent].A == 0x47475320, 'Plum is asked for with no research')
    assert(U.click(widget('Swatch'), 354) == false, 'a swatch the card did not make (the empty corner has none) asks nothing')
    ui.colors.of = function() return paletteIndex, 0x3FFFF end
    U.refresh(360)
    -- (15 Dec) The pages: the first was made at the opening (the base's glyph is on it). The next button makes the second a row
    -- a tick and shows it once its last row is in, the first hidden then, the page line saying 2 / 3; the last page's three
    -- cells sit in the same place. The buttons do nothing past either end, dimmed there, and ask nothing of the server. A
    -- page made before shows at once. Each opening shows the page with the base's glyph. A later page's pictures and locks
    -- come with the next 1 s pass, as the first page's did.
    do
        local pageText = S.pager.count
        local function shownPage()
            local n
            for k, page in ipairs(S.pages) do
                if page.box and page.box.state.Visibility == 4 then assert(not n, 'one page shown'); n = k end
            end
            return n
        end
        assert(#S.pages == 3 and #S.pages[1].order == 18 and #S.pages[2].order == 18 and #S.pages[3].order == 3, 'pages of 18, 18 and 3')
        assert(S.pages[2].box == nil and S.pages[3].box == nil, 'the other pages not made')
        assert(pageText.state.Text.text == '1 / 3' and shownPage() == 1)
        assert(S.pager.previous.swatch.state.RenderOpacity == 0.3 and S.pager.next.swatch.state.RenderOpacity == 1, 'no page before the first: dimmed')
        sent, creates = #net.sent, 0
        assert(U.click(S.pager.previous.swatch, 361) == false and shownPage() == 1 and #queue == 0, 'nothing before the first page')
        assert(U.click(S.pager.next.swatch, 362) == false and #net.sent == sent, 'the next page: nothing asked of the server')
        assert(shownPage() == 1 and pageText.state.Text.text == '1 / 3', 'the first page stays until the second is in')
        local t2 = drain()
        assert(t2 == 3 and creates == 18, 'the second page: three rows in three ticks, its 18 cells: ' .. t2 .. ', ' .. creates)
        assert(shownPage() == 2 and pageText.state.Text.text == '2 / 3', 'then shown: ' .. tostring(shownPage()))
        assert(G(16) and G(17) and not G(35) and S.pages[3].box == nil, 'the legend arena and swords are on the second page, the feather on the third')
        assert(S.pager.previous.swatch.state.RenderOpacity == 1 and S.pager.next.swatch.state.RenderOpacity == 1)
        creates = 0
        U.click(S.pager.next.swatch, 363)
        local t3 = drain()
        assert(t3 == 1 and creates == 3 and shownPage() == 3 and pageText.state.Text.text == '3 / 3', 'the last page: one row of three')
        assert(S.pager.next.swatch.state.RenderOpacity == 0.3 and S.pager.next.label.state.RenderOpacity == 0.3, 'no page after the last: dimmed')
        assert(U.click(S.pager.next.swatch, 364) == false and #queue == 0 and shownPage() == 3, 'nothing after the last page')
        -- the last row of the last page on the first columns, as a short colour row
        local placed = {}
        for j, w in ipairs(made) do
            if w.kind == 'SizeBox' and w.state.WidthOverride == 54 and w.state.HeightOverride == 54 then placed[#placed + 1] = rowSlot(j).state.Padding.Right end
        end
        assert(#placed == 20 + 39 and placed[59] == GAP and placed[58] == GAP and placed[57] == GAP, 'the three cells keep the columns\' spacing')
        creates = 0
        U.click(S.pager.previous.swatch, 365)
        assert(#queue == 0 and creates == 0 and shownPage() == 2, 'a page made before: shown at once, nothing made')
        assert(near(base.state.Size.Y, U.cardH(true, true)) and base.state.Size.X == 388, 'the card never moved')
        -- the next 1 s pass: the new pages' pictures asked for, their locks set
        icons[17] = {GetFullName = function() return 'Texture swords' end}
        iconCalls = 0
        U.refresh(366)
        assert(iconCalls == 21 + 15, 'the 21 new cells\' pictures asked, and the first page\'s still missing (camp and guild set): ' .. iconCalls)
        assert(iconOf(17).state.BrushFromTexture == icons[17] and lockOf(17).state.BrushFromTexture, 'a later page: its picture and lock set')
        -- a new opening: the page with the base's glyph (the guild, on the first)
        screen.IsActivated = function() return false end
        U.refresh(367)
        screen.IsActivated = function() return true end
        U.refresh(368)
        assert(shownPage() == 1 and pageText.state.Text.text == '1 / 3', 'a new opening: the page with the base\'s glyph')
        -- a base whose glyph is on the third page opens there
        local was = glyphRecord
        glyphRecord = {shape = 35, mask = 0x3FFFFFFFFF}
        screen.IsActivated = function() return false end
        U.refresh(369)
        screen.IsActivated = function() return true end
        U.refresh(370)
        assert(shownPage() == 3 and frameOf(35).state.Visibility == 4, 'the feather\'s page, framed')
        glyphRecord = was
        U.refresh(371)
        assert(shownPage() == 3, 'the page stays while the card stays open')
        screen.IsActivated = function() return false end
        U.refresh(372)
        screen.IsActivated = function() return true end
        U.refresh(373)
        assert(shownPage() == 1)
    end
    -- (review, 13 Dec) A 0.2.6 server: the Palbox carries only its 0.2.6 glyph record. The free colours and the glyphs past
    -- 16 are greyed without the lock, and a click says the server needs a newer Growing Grounds, nothing sent; the old
    -- glyphs keep their lock and their deed line.
    assert(lockOf(33) == nil and lockOf(1) == nil and lockOf(2) and lockOf(17), 'no lock is made for the free glyphs')
    glyphServer, glyphRecord = 'legacy', {shape = 0, mask = 1, band = false}
    U.refresh(370)
    assert(colourCell(18).w.state.RenderOpacity == 0.5 and colourCell(0).w.state.RenderOpacity == 1, 'Plum greyed on a 0.2.6 server, the teal not')
    sent = #net.sent
    assert(U.click(colourCell(18).w, 371) == false and #net.sent == sent, 'Plum: nothing sent')
    assert(texts()[1].state.Text.text == 'Plum: the server needs a newer Growing Grounds', texts()[1].state.Text.text)
    assert(cellOf(33).w.state.RenderOpacity == 0.3 and cellOf(17).w.state.RenderOpacity == 0.3, 'star and swords greyed')
    assert(lockOf(17).state.Visibility == 1 and lockOf(3).state.Visibility == 4, 'swords without its lock, a tower with it')
    assert(U.click(cellOf(33).w, 372) == false and texts()[2].state.Text.text == 'Star: the server needs a newer Growing Grounds', texts()[2].state.Text.text)
    assert(U.click(cellOf(17).w, 373) == false and texts()[2].state.Text.text == 'Swords: the server needs a newer Growing Grounds')
    assert(U.click(cellOf(2).w, 374) == false and texts()[2].state.Text.text == 'Have a second player or a second base to unlock it', 'an old glyph names its deed')
    assert(#net.sent == sent, 'no glyph asked')
    -- a band record (0.2.7 and later): the free ones lit and asked for
    glyphServer, glyphRecord = 'band', {shape = 0, mask = ui.glyph.FREE, band = true}
    U.refresh(390)
    assert(colourCell(18).w.state.RenderOpacity == 1 and cellOf(33).w.state.RenderOpacity == 1, 'Plum and the star lit')
    assert(U.click(colourCell(18).w, 391) == true and net.sent[#net.sent].C == 18, 'Plum asked for')
    paletteIndex = 18
    U.refresh(392)
    paletteIndex = 2
    assert(U.click(cellOf(33).w, 393) == true and net.sent[#net.sent].C == 33, 'the star asked for')
    U.refresh(400)
    -- no glyph record (glyphs off on that server): a free colour is asked for; never answered, the same line shows
    glyphServer, glyphRecord = nil, nil
    sent = #net.sent
    assert(U.click(colourCell(19).w, 410) == true and #net.sent == sent + 1, 'Rose asked for')
    U.refresh(414)
    assert(texts()[1].state.Text.text == 'Base Color: Rose', 'the wish shows')
    U.refresh(416)
    assert(texts()[1].state.Text.text == 'Rose: the server needs a newer Growing Grounds', 'never answered: the server is older')
    U.refresh(423)
    assert(U.click(colourCell(18).w, 430) == true)
    paletteIndex = 18
    U.refresh(431)
    paletteIndex = 2
    U.refresh(437)
    assert(texts()[1].state.Text.text == 'Base Color: Orange', 'answered: no note')
    assert(U.click(colourCell(3).w, 440) == true)
    U.refresh(446)
    assert(texts()[1].state.Text.text == 'Base Color: Orange', 'a researched colour never answered: no note')
    -- The titles stand in a box of the grid's width that shrinks a long line: never wider than the card.
    local scaled = 0
    for _, w in ipairs(made) do if w.kind == 'ScaleBox' and w.state.Stretch == 3 and w.state.StretchDirection == 1 then scaled = scaled + 1 end end
    assert(scaled == 2 + 5, 'both titles and the five look labels shrink to fit')

    -- The look lines (PK, 12 Dec: the glyph's size, height, brightness and facing are the base's): under the glyph grid, only with a
    -- shape above 0; four lines, label left, control right. The card is wider and taller then, and its right edge stays put.
    ui.texts = function() return dofile(root .. 'src/texts.lua').get('en') end
    local OUTSIDE = 40 + 16 + 40
    local function slotState() return slotOf().state end
    local function widgets(kind) local r = {}; for _, w in ipairs(made) do if w.kind == kind then r[#r + 1] = w end end; return r end
    local lookBox = boxes[3]
    local sliders, cells = widgets('Slider'), widgets('Cell')
    assert(lookBox and #sliders == 4 and #cells == 2, 'four sliders and the two cells of Faces you were made')
    -- every look row as tall as the slider box (42): the sliders' boxes and the two face cells
    local tall = {}
    for _, w in ipairs(made) do
        if w.kind == 'SizeBox' and w.state.HeightOverride then tall[w.state.WidthOverride] = (tall[w.state.WidthOverride] or 0) + (w.state.HeightOverride == 42 and 1 or 0) end
    end
    assert(tall[240] == #sliders and tall[60] == 2, 'the slider boxes and the face cells are 42 tall')
    -- the orange frames: the last two of the card belong to the cells (On first, then Off)
    local orange = {}
    for _, w in ipairs(made) do if w.kind == 'Image' and w.state.ColorAndOpacity and w.state.ColorAndOpacity.G == 0.486 then orange[#orange + 1] = w end end
    local faceOn, faceOff = S.lookItems.face[true].frame, S.lookItems.face[false].frame
    assert(faceOn == orange[#orange - 21 - 1] and faceOff == orange[#orange - 21], 'the two frames made before the later pages\' 21 cells')
    local function valueText(w) return w.BP_PalTextBlock_Value.state.Text.text end
    local function lastRequest() return net.sent[#net.sent] end

    glyphRecord = {shape = 0, mask = 1}
    U.refresh(500)
    assert(lookBox.state.Visibility == 1 and near(slotState().Size.Y, plain + GLYPHS_H) and slotState().Size.X == 388, 'shape 0 (Off): the glyph page (gap, title, three rows, the page line), no look lines, the card as wide')
    glyphRecord = nil
    U.refresh(501)
    assert(lookBox.state.Visibility == 1 and slotState().Size.Y == plain and slotState().Size.X == 388 and slotState().Position.X == -OUTSIDE - 388, 'no record: the colour card, its height and width')
    glyphRecord = {shape = 2, mask = 0x3}                          -- no look in the record: the default look
    U.refresh(502)
    local size = slotState().Size
    assert(lookBox.state.Visibility == 0, 'a glyph: the look lines are shown')
    assert(size.X == 388 and near(size.Y, plain + GLYPHS_H + 236), 'as wide (388) and taller (+236: five lines of 42, four gaps, the section gap): ' .. size.X .. ' x ' .. size.Y)
    -- The tallest card fits CampInfo (744 x 772): 18 + 10 + 22 + 6 + (4*54 + 3*5.6) + 10 + 22 + 6 + (3*54 + 2*5.6) + 5.6 + 26
    -- + 236 = 767.6.
    assert(near(size.Y, 767.6) and size.Y <= 772 and near(U.cardH(true, true), 767.6) and U.CAMP_INFO_H == 772, 'the tallest card, with five look lines, fits CampInfo\'s 772: ' .. size.Y)
    assert(U.CARD_W == 388 and U.WIDE_W == 388, 'the grids (352) are as wide as the look lines: the card 388 wide')
    assert(slotState().Position.X == -OUTSIDE - 388, 'the right edge stays where it was')
    local seen = {}
    for _, w in ipairs(texts()) do seen[w.state.Text.text] = true end
    for _, word in ipairs({'Size', 'Height', 'Brightness', 'Opacity', 'Faces you', 'On', 'Off'}) do assert(seen[word], 'the label ' .. word) end
    -- the lines in this order, top to bottom: Size, Height, Brightness, Opacity, Faces you
    local order, labels = {}, {Size = 1, Height = 2, Brightness = 3, Opacity = 4, ['Faces you'] = 5}
    for _, w in ipairs(texts()) do if labels[w.state.Text.text] then order[#order + 1] = labels[w.state.Text.text] end end
    assert(table.concat(order, ',') == '1,2,3,4,5', 'the line order: ' .. table.concat(order, ','))
    -- each slider sits on its step with our text: 16 m is the 4th size step, 35 m the 5th height, 100 % the 5th brightness
    assert(sliders[1].state.ValueInt == 3 and valueText(sliders[1]) == '16 m', 'size: 16 m, step 3')
    assert(sliders[2].state.ValueInt == 4 and valueText(sliders[2]) == '35 m', 'height: 35 m, step 4')
    assert(sliders[3].state.ValueInt == 4 and valueText(sliders[3]) == '100 %', 'brightness: 100 %, step 4')
    assert(sliders[4].state.ValueInt == 2 and valueText(sliders[4]) == '60 %', 'opacity: 60 % (the default), step 2')
    assert(faceOn.state.Visibility == 4 and faceOff.state.Visibility == 1, 'faces you: On framed (the default look)')
    -- the record's own look shows
    glyphRecord = {shape = 2, mask = 0x3, look = {size = 30, height = 80, brightness = 20, face = false, opacity = 40}}
    U.refresh(503)
    assert(sliders[1].state.ValueInt == 7 and valueText(sliders[1]) == '30 m' and sliders[2].state.ValueInt == 7 and valueText(sliders[2]) == '80 m'
        and sliders[3].state.ValueInt == 0 and valueText(sliders[3]) == '20 %' and faceOn.state.Visibility == 1 and faceOff.state.Visibility == 4, 'the record\'s look')
    assert(sliders[4].state.ValueInt == 1 and valueText(sliders[4]) == '40 %', 'the record\'s opacity')
    glyphRecord.look = ui.glyph.defaultLook()
    U.refresh(504)

    -- A slider moved by the mouse: its steps wait; it sends ONE request when let go, the whole look
    local function drag(w, at) w.CurrentValue = at end
    local sent = #net.sent
    U.grab(sliders[1])
    drag(sliders[1], 5.3); U.moved(sliders[1])
    assert(sliders[1].state.ValueInt == 5 and valueText(sliders[1]) == '20 m', 'dragging: the handle on its step, our text over the number')
    drag(sliders[1], 6.4); U.moved(sliders[1])
    assert(valueText(sliders[1]) == '25 m' and #net.sent == sent, 'dragging sends nothing')
    glyphRecord.look = {size = 16, height = 45, brightness = 100, face = true}       -- the server changes under the hand: left alone
    U.refresh(510)
    assert(valueText(sliders[1]) == '25 m' and sliders[1].state.ValueInt == 6, 'a slider held by the mouse is not moved by the card')
    glyphRecord.look = ui.glyph.defaultLook()
    drag(sliders[1], 5.4)
    assert(U.release(sliders[1], 520) == true and #net.sent == sent + 1, 'let go: one request')
    local r = lastRequest()
    assert(r.A == 0x47475323 and r.B == 7 and r.D == 0, 'op 0x23 with the base\'s fingerprint')
    local asked = ui.glyph.lookCode({size = 20, height = 35, brightness = 100, face = true})
    assert(r.C == asked and r.C < 1701, 'the whole look in C: 20 m, the rest as shown, without the opacity (the server keeps the base\'s own)')
    assert(sliders[1].state.ValueInt == 5 and valueText(sliders[1]) == '20 m', 'put on its step')
    -- the wish shows until the record agrees, then goes
    U.refresh(521)
    assert(valueText(sliders[1]) == '20 m' and sliders[1].state.ValueInt == 5, 'the asked value shows while the record has not changed')
    U.refresh(524)
    assert(valueText(sliders[1]) == '20 m', 'still, under 5 s')
    glyphRecord.look = {size = 20, height = 35, brightness = 100, face = true, opacity = 60}
    U.refresh(525)
    assert(valueText(sliders[1]) == '20 m', 'the record agrees')
    glyphRecord.look = ui.glyph.defaultLook()
    U.refresh(526)
    assert(valueText(sliders[1]) == '16 m' and sliders[1].state.ValueInt == 3, 'the wish is gone once the record agreed: the record\'s value shows')
    -- the record never agrees: back to it after 5 s
    drag(sliders[2], 5.0); U.grab(sliders[2]); U.release(sliders[2], 600)
    assert(valueText(sliders[2]) == '45 m' and #net.sent == sent + 2)
    U.refresh(604); assert(valueText(sliders[2]) == '45 m', 'held under 5 s')
    U.refresh(606); assert(valueText(sliders[2]) == '35 m' and sliders[2].state.ValueInt == 4, 'the record never agreed: back to it')
    -- let go on the value it already shows: nothing is asked
    sent = #net.sent
    drag(sliders[3], 4); U.grab(sliders[3])
    assert(U.release(sliders[3], 700) == false and #net.sent == sent, 'the same value: no request')
    -- a request for the brightness keeps the other fields of what the card shows (two asks in a row compose)
    drag(sliders[3], 1); U.grab(sliders[3]); assert(U.release(sliders[3], 710) == true)
    drag(sliders[2], 0); U.grab(sliders[2]); assert(U.release(sliders[2], 711) == true)
    local both = ui.glyph.lookCode({size = 16, height = 10, brightness = 40, face = true})
    assert(lastRequest().C == both, 'the second ask carries the first one\'s value too')
    U.refresh(790)

    -- Faces you: a click on the other cell asks at once, a click on the shown one asks nothing
    sent = #net.sent
    assert(U.clickFace(cells[2], 800) == true and #net.sent == sent + 1, 'Off clicked')
    assert(lastRequest().A == 0x47475323 and lastRequest().C == ui.glyph.lookCode({size = 16, height = 35, brightness = 100, face = false}), 'the look with face off, without the opacity')
    assert(faceOff.state.Visibility == 4 and faceOn.state.Visibility == 1, 'the card shows it at once')
    assert(U.clickFace(cells[2], 801) == false and #net.sent == sent + 1, 'the shown one again: nothing')
    assert(U.clickFace(cells[1], 802) == true and #net.sent == sent + 2 and faceOn.state.Visibility == 4, 'On again')
    U.refresh(810)
    -- Opacity: a let-go asks for the whole look with it (a band record, a server of this version)
    glyphRecord = {shape = 2, mask = 0x3, look = ui.glyph.defaultLook(), band = true}
    glyphServer = 'band'
    U.refresh(820)
    local opacityRow
    for j, w in ipairs(made) do if w == sliders[4] then for k = j + 1, #made do if made[k].kind == 'HorizontalBox' then opacityRow = made[k]; break end end break end end
    assert(opacityRow and (opacityRow.state.RenderOpacity or 1) == 1, 'a band record: the Opacity line lit')
    sent = #net.sent
    drag(sliders[4], 2); U.grab(sliders[4])
    assert(U.release(sliders[4], 821) == false and #net.sent == sent and valueText(sliders[4]) == '60 %', 'opacity let go on the default (60 %): nothing asked')
    drag(sliders[4], 1); U.grab(sliders[4])
    assert(U.release(sliders[4], 821) == true and #net.sent == sent + 1 and valueText(sliders[4]) == '40 %', 'opacity 40 % asked')
    local faint = ui.glyph.lookCode({size = 16, height = 35, brightness = 100, face = true, opacity = 40})
    assert(lastRequest().A == 0x47475323 and lastRequest().C == faint and faint >= 1701, 'the whole look with its opacity: ' .. lastRequest().C)
    glyphRecord.look = {size = 16, height = 35, brightness = 100, face = true, opacity = 40}
    U.refresh(822)
    drag(sliders[1], 5); U.grab(sliders[1]); assert(U.release(sliders[1], 823) == true)
    assert(lastRequest().C == ui.glyph.lookCode({size = 20, height = 35, brightness = 100, face = true}) and lastRequest().C < 1701,
        'a size change goes without the opacity: the server keeps the base\'s 40 %')
    glyphRecord.look = ui.glyph.defaultLook()
    U.refresh(840)
    -- a 0.2.6 server (its record only): the Opacity line greyed; a let-go asks nothing, says the server needs a newer GG and goes
    -- back; the other lines ask the same look without the opacity (its op 0x23 refuses 1701 and up)
    glyphRecord = {shape = 2, mask = 0x3, look = ui.glyph.defaultLook(), band = false}
    glyphServer = 'legacy'
    U.refresh(850)
    assert(opacityRow.state.RenderOpacity == 0.5, 'a 0.2.6 server: the Opacity line greyed')
    for _, w in ipairs(made) do
        if w.kind == 'HorizontalBox' and w ~= opacityRow then assert((w.state.RenderOpacity or 1) == 1, 'only the Opacity line is greyed') end
    end
    sent = #net.sent
    drag(sliders[4], 1); U.grab(sliders[4])
    assert(U.release(sliders[4], 851) == false and #net.sent == sent, 'opacity on a 0.2.6 server: nothing sent')
    assert(valueText(sliders[4]) == '60 %' and sliders[4].state.ValueInt == 2, 'back on the step shown')
    assert(texts()[2].state.Text.text == 'Opacity: the server needs a newer Growing Grounds', texts()[2].state.Text.text)
    drag(sliders[2], 5); U.grab(sliders[2])
    assert(U.release(sliders[2], 852) == true and #net.sent == sent + 1, 'a height change is asked')
    assert(lastRequest().C == ui.glyph.lookCode({size = 16, height = 45, brightness = 100, face = true}) and lastRequest().C < 1701, 'without the opacity: under 1701')
    assert(U.clickFace(cells[2], 853) == true and lastRequest().C < 1701, 'Faces you too')
    glyphRecord = {shape = 2, mask = 0x3, look = ui.glyph.defaultLook(), band = true}
    glyphServer = 'band'
    U.refresh(870)
    assert(opacityRow.state.RenderOpacity == 1, 'a band record again: lit')
    -- a control that is not ours (the game's own, the stand panel's): nothing
    local stranger = widget('Slider'); stranger.CurrentValue = 5
    sent = #net.sent
    assert(U.release(stranger, 900) == false and U.clickFace(widget('Cell'), 900) == false and #net.sent == sent, 'only the card\'s own controls answer')
    -- the hooks: the slider's three events and the cell's click, each answering only its own widgets
    local sp = 'WBP_OptionSettings_ListContentSlider_C'
    local hookNames = {}
    for path in pairs(hooks) do if path:find(sp, 1, true) or path:find('CheckBox_0', 1, true) then hookNames[#hookNames + 1] = path end end
    assert(#hookNames == 4, 'three slider hooks and one cell hook: ' .. #hookNames)
    local function fire(suffix, widgetObj)
        for path, fn in pairs(hooks) do if path:find(suffix, 1, true) then fn({get = function() return widgetObj end}) end end
    end
    drag(sliders[1], 7); fire('OnMouseCaptureBeginEvent', sliders[1]); fire('OnFloatValueChangedEvent', sliders[1])
    assert(valueText(sliders[1]) == '30 m', 'the hook moves our text')
    sent = #net.sent
    fire('OnMouseCaptureEndEvent', stranger); assert(#net.sent == sent, 'a stranger\'s let-go is ignored')
    fire('OnMouseCaptureEndEvent', sliders[1]); assert(#net.sent == sent + 1 and lastRequest().A == 0x47475323, 'our let-go asks once')
    fire('CommonButtonBaseClicked', cells[2]); assert(#net.sent == sent + 2, 'the cell hook asks')
    U.refresh(1000)

    -- (perf audit, 14 Dec) The painted card, cell by cell, as the card built in one piece showed it: what the player sees must
    -- not change when the card is built and painted otherwise. A fresh card on a Palbox with a glyph, a colour not researched
    -- and some pictures in; each cell gives its swatch's colour and opacity, its frame, picture and lock (visibility, opacity,
    -- tint), then the card's size and the look lines.
    do
        ui.texts = function() return dofile(root .. 'src/texts.lua').get('en') end
        made = {}
        local U3 = dofile(root .. 'src/color_ui.lua')(withUtil(ui))
        glyphServer, glyphRecord = 'band', {shape = 2, mask = 0x3 | (1 << 20), band = true,
            look = {size = 30, height = 80, brightness = 20, face = false, opacity = 40}}
        ui.colors.of = function() return 7, 0x3FFFF & ~(1 << 4) end   -- colour 7 shown, colour 5 not researched
        icons = {[1] = {GetFullName = function() return 'Texture camp' end}, [2] = {GetFullName = function() return 'Texture guild' end}}
        U3.refresh(2000); drain()
        U3.refresh(2001); drain()
        local function v(x) if x == nil then return '-' end; if type(x) == 'number' then return string.format('%.4g', x) end; return tostring(x) end
        local function tint(c) return c and (v(c.R) .. '/' .. v(c.G) .. '/' .. v(c.B)) or '-' end
        local out = {}
        for j, w in ipairs(made) do
            if w.kind == 'Swatch' then
                local parts = {}
                for k = j + 1, #made do
                    local x = made[k]
                    if x.kind == 'SizeBox' and x.state.WidthOverride == 54 then break end
                    if x.kind == 'Image' then parts[#parts + 1] = x end
                end
                local line = {tint(w.state.Color), v(w.state.RenderOpacity)}
                for _, x in ipairs(parts) do
                    line[#line + 1] = v(x.state.Visibility) .. ':' .. v(x.state.RenderOpacity) .. ':' .. tint(x.state.ColorAndOpacity) .. ':' .. (x.state.BrushFromTexture and 'b' or '-')
                end
                out[#out + 1] = table.concat(line, ' ')
            end
        end
        local size = cardSlot.state.Size
        out[#out + 1] = 'card ' .. v(size.X) .. 'x' .. v(size.Y) .. ' at ' .. v(cardSlot.state.Position.X)
        -- each kind in the order made (the order between kinds is the build's own business)
        for _, kind in ipairs({'Slider', 'CanvasPanel', 'VerticalBox', 'HorizontalBox', 'Image'}) do
            local after = false
            for _, w in ipairs(made) do
                if w.kind == 'Slider' then after = true end
                if w.kind == kind and kind == 'Slider' then out[#out + 1] = 'slider ' .. v(w.state.ValueInt) .. ' ' .. w.BP_PalTextBlock_Value.state.Text.text
                elseif w.kind == kind and kind ~= 'Image' then out[#out + 1] = kind .. ' ' .. v(w.state.Visibility) .. ' ' .. v(w.state.RenderOpacity)
                elseif w.kind == kind and after and w.state.ColorAndOpacity and (w.state.ColorAndOpacity.G == 0.486 or w.state.ColorAndOpacity.G == 0.231) then
                    out[#out + 1] = 'look image ' .. v(w.state.Visibility) .. ' ' .. tint(w.state.ColorAndOpacity) end
            end
        end
        for _, w in ipairs(made) do if w.kind == 'Text' and w.state.Text then out[#out + 1] = 'text ' .. w.state.Text.text end end
        local snapshot = table.concat(out, '\n')
        if os.getenv('GG_PRINT_SNAPSHOT') then print(snapshot) end
        local GOLDEN = [[
0.1246/1/0.8863 1 1:-:1/0.486/0:-
0.3231/0.1022/0.3916 1 1:-:1/0.486/0:-
0.5776/0.1022/0.1946 1 1:-:1/0.486/0:-
1/0.02315/0.01033 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
1/0.1441/0 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
1/0.3613/0 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
1/0.807/0.01033 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
0.6361/0.8795/0.4836 0.5 1:-:1/0.486/0:- 4:-:0.8906/0.8871/0.8813:b
0.01033/1/0.04231 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
0.04231/1/0.4342 1 4:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
0.06848/0.4793/1 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
0.5776/0.8714/1 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
0.02315/0.107/1 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
0.1022/0.04231/1 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
0.3231/0.06848/1 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
0.5271/0.02315/1 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
1/0.02315/0.6867 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
1/0.1946/0.4793 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
1/1/1 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
0.6867/0.5776/1 1 1:-:1/0.486/0:- 1:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3
0.02/0.025/0.03 1
0.02/0.025/0.03 1 1:-:1/0.486/0:-
0.02/0.025/0.03 1 1:-:1/0.486/0:- 4:1:0.04231/1/0.4342:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:-
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:-
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:-
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:-
0.02/0.025/0.03 1 4:-:1/0.486/0:- 4:1:0.04231/1/0.4342:b 1:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
0.02/0.025/0.03 0.3 1:-:1/0.486/0:- 1:0.5:0.6/0.6/0.6:- 4:-:0.8906/0.8871/0.8813:b
card 388x767.6 at -484
slider 7 30 m
slider 7 80 m
slider 0 20 %
slider 1 40 %
CanvasPanel 4 -
VerticalBox - -
VerticalBox 0 -
VerticalBox 0 -
VerticalBox 4 -
HorizontalBox - -
HorizontalBox - -
HorizontalBox - -
HorizontalBox - -
HorizontalBox - -
HorizontalBox - -
HorizontalBox - -
HorizontalBox - -
HorizontalBox - -
HorizontalBox - -
HorizontalBox - -
HorizontalBox - 1
HorizontalBox - -
HorizontalBox - -
look image 1 1/0.486/0
look image 3 0.196/0.231/0.239
look image 4 1/0.486/0
look image 3 0.196/0.231/0.239
text Base Color: Mint
text Glyph: Guild
text <
text 1 / 3
text >
text 30 m
text Size
text 80 m
text Height
text 20 %
text Brightness
text 40 %
text Opacity
text On
text Off
text Faces you]]
        assert(snapshot == GOLDEN, 'the painted card differs from the one built in one piece')
        ui.colors.of = function() return paletteIndex, 0x3FFFF end
        glyphServer, glyphRecord, icons = nil, nil, {}
    end
    -- (perf audit, 14 Dec) A card with every picture set asks for none: the 1 s pass leaves a cell that has its brush alone,
    -- no picture asked and no texture name read (it asked all 38 and read 38 names every second while the menu was open).
    -- The first page's 17 pictures (Off has none) are the card's until another page is turned to.
    do
        made = {}
        local U8 = dofile(root .. 'src/color_ui.lua')(withUtil(ui))
        glyphServer, glyphRecord = 'band', {shape = 1, mask = 0x3FFFFFFFFF, band = true}
        local names = 0
        icons = {}
        for i = 1, 38 do icons[i] = {GetFullName = function() names = names + 1; return 'Texture ' .. i end} end
        U8.refresh(2500); drain()
        U8.refresh(2501); drain()
        local mine, set = {}, 0
        for i = 1, 38 do mine[icons[i]] = true end
        for _, w in ipairs(made) do if w.kind == 'Image' and mine[w.state.BrushFromTexture] then set = set + 1 end end
        assert(set == 17, 'every picture of the page set: ' .. set)
        iconCalls, names = 0, 0
        U8.refresh(2502); drain()
        assert(iconCalls == 0 and names == 0, 'a full card asks nothing: ' .. iconCalls .. ' asks, ' .. names .. ' names')
        glyphServer, glyphRecord, icons = nil, nil, {}
    end
    -- (perf audit, 14 Dec) The grid on its way: a 1 s paint in between neither starts it again nor doubles a row; a card made
    -- anew (its panel gone) stops the old one's rows, and the new card grows its own; the swatch class gone on a tick holds the
    -- rows until the 1 s refresh has it again, then the rest come, none twice.
    do
        local function swatchCount() local n = 0; for _, w in ipairs(made) do if w.kind == 'Swatch' then n = n + 1 end end; return n end
        local function panelOf() local last; for _, w in ipairs(made) do if w.kind == 'CanvasPanel' then last = w end end; return last end
        glyphServer, glyphRecord = 'band', {shape = 2, mask = 0x3, band = true}
        made = {}
        local U4 = dofile(root .. 'src/color_ui.lua')(withUtil(ui))
        U4.refresh(3000)
        drain(nil, 2)
        assert(swatchCount() == 20 + 2 + 12, 'the page buttons and two rows in two ticks: ' .. swatchCount())
        U4.refresh(3001)                      -- the 1 s pass while the rows come
        assert(#queue == 1, 'one chain, not a second: ' .. #queue)
        drain()
        assert(swatchCount() == 40, 'every cell of the page once: ' .. swatchCount())
        -- a card made anew while its rows come
        made = {}
        local U5 = dofile(root .. 'src/color_ui.lua')(withUtil(ui))
        U5.refresh(3100)
        drain(nil, 1)
        local old = panelOf()
        old.alive = false                     -- the card is gone (a new screen, a reload)
        drain()
        assert(swatchCount() == 20 + 8, 'the old card grows no further: ' .. swatchCount())
        U5.refresh(3101)                      -- the next paint makes the card anew, and its grid
        drain()
        assert(panelOf() ~= old and swatchCount() == 28 + 40, 'the new card in full: ' .. swatchCount())
        -- the swatch class gone on a tick
        made = {}
        local U6 = dofile(root .. 'src/color_ui.lua')(withUtil(ui))
        U6.refresh(3200)
        drain(nil, 2)
        local swatchClass = ui.widgets.have('/Game/Pal/Blueprint/UI/UserInterface/InGame/Construction/WBP_IngameConstruction_Paint_ColorPreset.WBP_IngameConstruction_Paint_ColorPreset_C')
        assert(swatchClass, 'the swatch class is kept')
        swatchClass.alive = false
        drain()
        assert(swatchCount() == 20 + 2 + 12 and #queue == 0, 'two rows, then held: ' .. swatchCount())
        U6.refresh(3201)                      -- loads the class again; its paint goes on from the third row
        drain()
        assert(swatchCount() == 40, 'the rest, none twice: ' .. swatchCount())
        local rows = 0
        for _, w in ipairs(made) do if w.kind == 'HorizontalBox' then rows = rows + 1 end end
        assert(rows == 4 + 1 + 3 + 5 + 1, 'four colour rows, the page line, three glyph rows, the five look lines and the faces pair: ' .. rows)
        -- The perf lines (written only when the mod folder holds perf.txt, src/perf.lua): the game's OnSetup opens a new card,
        -- 20 of the game's widgets in that call, the start and done lines around it; the grid's last tick says rows and ticks.
        local perfLines = {}
        ui.perf = {start = function(label) perfLines[#perfLines + 1] = label .. ' start'; return 0 end,
            done = function(label, mark, detail) perfLines[#perfLines + 1] = label .. ' done (' .. tostring(detail) .. ')' end,
            line = function(text) perfLines[#perfLines + 1] = text end}
        made = {}
        local U7 = dofile(root .. 'src/color_ui.lua')(withUtil(ui))
        ui.perf = nil
        U7.installHooks()
        creates = 0
        hooks['/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C:OnSetup']({get = function() return screen end})
        assert(creates == 20 and swatchCount() == 20, 'the opening call makes the 20 colours only: ' .. creates)
        assert(perfLines[1] == 'card open start' and perfLines[2] == 'card open done (colours 20)', table.concat(perfLines, ' | '))
        drain()
        assert(perfLines[3] == 'card glyph rows done (rows 3, ticks 4)' and #perfLines == 3, table.concat(perfLines, ' | '))
        hooks['/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C:OnSetup']({get = function() return screen end})
        assert(perfLines[5] == 'card open done (painted)', 'an opening on a card already made: ' .. tostring(perfLines[5]))
        glyphServer, glyphRecord = nil, nil
    end
    -- (15 Dec) A server on another Growing Grounds (src/version_record.lua): at each opening of the card, its colour title says
    -- so for 6 s, then names the colour again; a server older than the version record says it is older; the same version says
    -- nothing. An opening is the screen starting to show, or the game's own OnSetup call.
    do
        local serverVersion, asked = '0.2.6-beta', 0
        ui.version = '0.2.8-beta'
        ui.versionRecord = {serverOf = function(p) asked = asked + 1; assert(p == palbox); return serverVersion end,
            same = function(a, b) return a == b end}
        -- a card of its own (the blocks above made others on the same screen): its title is the first text it makes
        made = {}
        local UV = dofile(root .. 'src/color_ui.lua')(withUtil(ui))
        local function title() return texts()[1].state.Text.text end
        local function reopen(at)
            screen.IsActivated = function() return false end
            UV.refresh(at - 0.5)
            screen.IsActivated = function() return true end
            UV.refresh(at)
        end
        reopen(350)
        assert(title() == 'Server: Growing Grounds 0.2.6-beta, yours 0.2.8-beta: update to match', tostring(title()))
        assert(asked == 1, 'read once at the opening')
        UV.refresh(355);assert(title():find('^Server:'), 'the line holds under 6 s')
        assert(asked == 1, 'not read again while the card stays open')
        UV.refresh(357);assert(title():find('^Base Color: '), 'then the colour again: ' .. title())
        serverVersion = false
        reopen(360);assert(title() == 'Server: an older Growing Grounds, yours 0.2.8-beta: update to match', tostring(title()))
        serverVersion = '0.2.8-beta'
        reopen(370);assert(title():find('^Base Color: '), 'the same version: no line')
        serverVersion = nil
        reopen(380);assert(title():find('^Base Color: '), 'nothing tells: no line')
        -- the player's switch (config.lua versionWarning, the Mod Settings tab): off, no line and nothing asked
        serverVersion = '0.2.6-beta'; ui.config.versionWarning = false
        local before = asked
        reopen(385);assert(title():find('^Base Color: '), 'versionWarning off: no line')
        assert(asked == before, 'nor the server asked')
        ui.config.versionWarning = nil
        -- the game's own opening call is an opening too
        serverVersion = '0.2.6-beta'
        UV.installHooks()
        hooks['/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C:OnSetup']({get = function() return screen end})
        assert(title():find('^Server: Growing Grounds 0.2.6%-beta'), 'OnSetup: ' .. tostring(title()))
        -- the line in every culture: the two versions in versionOther, the player's in versionOlder
        local CT = dofile(root .. 'src/color_texts.lua')
        for _, culture in ipairs(CT.cultures) do
            local w = CT.get(culture)
            local _, two = w.versionOther:gsub('%%s', '')
            local _, one = w.versionOlder:gsub('%%s', '')
            assert(two == 2 and one == 1 and w.versionOther:find('Growing Grounds', 1, true) and w.versionOlder:find('Growing Grounds', 1, true), culture)
            assert(not w.versionOther:gsub('%%s', ''):find('%', 1, true) and not w.versionOlder:gsub('%%s', ''):find('%', 1, true), culture .. ': no other %')
        end
        ui.versionRecord, ui.version = nil, nil
    end
    -- The record goes (glyphs off on the server): collapsed, the card back to today's height.
    glyphRecord = nil
    U.refresh(400)
    assert(section.state.Visibility == 1 and base.state.Size.Y == plain, 'no record: collapsed and the old height')
    -- The title screen (a 0.2.7 player's "stutter about every second, gone with base colours off", 16 Dec 2026): no base
    -- screen is built, so a look for its hooks finds nothing, and in the game each look is a full search of its objects
    -- (14 to 18 ms in the test copy). The refresh looks at its first call and every 30 s after, not every second; once the
    -- game announces the class (main.lua calls installHooks), the hooks go in and nothing is looked up again.
    do
        local looks, loaded = 0, false
        -- its own widget kit (hook registry): the card's tests above hooked the screen in theirs
        local title = setmetatable({widgets = false, objects = {
            all = function() return {} end,
            tracked = ui.objects.tracked,
            find = function(path)
                if path:find('WBP_IngameMenu_Mission_C:', 1, true) then
                    looks = looks + 1
                    if not loaded then return nil end
                end
                return ui.objects.find(path)
            end}}, {__index = ui})
        title.util = dofile(root .. 'src/util.lua')(title)
        local T = dofile(root .. 'src/color_ui.lua')(title)
        for s = 0, 29 do T.refresh(1000 + s) end
        assert(looks == 2, 'one look in the first 30 s on the title (OnSetup and Construct), not one a second: ' .. looks)
        T.refresh(1030)
        assert(looks == 4, 'the next look 30 s later: ' .. looks)
        loaded = true
        T.installHooks()   -- the game announces the screen's class
        assert(looks == 6, 'the announcement looks at once: ' .. looks)
        for s = 31, 40 do T.refresh(1000 + s) end
        assert(looks == 6, 'hooked: nothing is looked up again: ' .. looks)
    end
    -- Optional Customize Base pages use this same card and swatch hook.
    do
        local shapeTexts = dofile(root .. 'src/shape_ui_texts.lua')
        ui.footprint = dofile(root .. 'src/footprint.lua')
        for _, culture in ipairs(dofile(root .. 'src/color_texts.lua').cultures) do
            local text = shapeTexts.get(culture)
            assert(culture == 'en' or text ~= shapeTexts.get('en'))
            for key in pairs(shapeTexts.get('en')) do assert(type(text[key]) == 'string', culture .. ' ' .. key) end
            assert(string.format(text.legend, 35):find('35'))
        end
        local active, available, allowed = true, false, true
        local current = {shape = 'circle', angle = 0, sizing = 'equal'}
        local calls, cancels, saves, reject = 0, 0, 0, false
        local coins,price=1200,1000
        screen.IsActivated = function() return active end
        paletteIndex, glyphRecord = 0, {shape = 1, mask = 1}
        ui.shapes = {
            cost = dofile(root..'src/shape_payment.lua')(ui).cost,
            balance = function() return coins end,
            options = function(base)
                assert(base:GetId().A == 1)
                if available then
                    return {shape = current.shape, angle = current.angle, sizing = current.sizing, radius = 3500, canEdit = allowed, price=price}
                end
            end,
            preview = function(base, choice)
                assert(base:GetId().A == 1 and allowed)
                calls = calls + 1
                if reject then return false, 'Too close' end
                return true, 'Safe to apply'
            end,
            apply = function(base, choice, quote)
                assert(quote==price)
                assert(base:GetId().A == 1 and allowed)
                if reject then return false, 'Blocked' end
                saves, current = saves + 1, choice
                return true
            end,
            cancel = function() cancels = cancels + 1 end,
        }
        local panel = dofile(root .. 'src/color_ui.lua')(ui)
        panel.refresh(600)
        drain()
        local card = panel.screens[screen:GetFullName()]
        assert(not card.custom and card.slot.state.Size.Y == panel.cardH(true, true), 'legacy card if unavailable')
        available = true
        panel.refresh(601)
        local P = card.custom
        local function click(id)
            local result = panel.click(P.buttons[id].swatch, 601)
            assert(card.slot.state.Size.Y <= panel.CAMP_INFO_H)
            return result
        end
        assert(P.tab == 'color' and not P.built and card.shown.colors)
        click('glyph')
        assert(card.shown.section == 0 and card.shown.look == 0 and not card.shown.colors)
        click('shape')
        assert(P.built and P.tab == 'shape' and card.shown.section == 1 and card.shown.look == 1)
        assert(P.caption.state.Text.text:find('3848 m²') and #P.lines == 32)
        click('right')
        assert(not P.draft and not click('apply') and saves == 0, 'rotation cannot change a circle')
        click('inside')
        assert(not P.draft and not click('apply') and saves == 0, 'circle sizing needs no reply')
        for _, name in ipairs(ui.footprint.names()) do
            click(name)
            assert((P.draft or current).shape == name)
        end
        click('square'); click('left'); click('inside')
        assert(P.draft.angle == 345 and P.caption.state.Text.text:find('2450 m²'))
        click('right'); click('right'); click('enclose')
        assert(P.draft.angle == 15 and P.caption.state.Text.text:find('4900 m²'))
        assert(P.status.state.Text.text == '1000 Gold Coins' and saves == 0)
        coins=400
        assert(not click('apply') and P.status.state.Text.text:find('Need 600 more') and saves==0)
        coins=1200
        assert(not click('apply') and not P.blocked and saves==0)
        price=1500
        assert(not click('apply') and not P.draft and saves==0)
        price=1000
        panel.refresh(601)
        click('square');click('right');click('enclose')
        reject = true
        assert(not click('apply') and P.status.state.Text.text == 'Blocked' and saves == 0)
        reject = false
        assert(click('apply') and saves == 1 and current.angle == 15 and current.sizing == 'enclose')
        assert(not click('apply') and saves == 1 and not P.draft)
        click('right')
        assert(P.status.state.Text.text=='Free')
        click('cancel')
        local hostApply = ui.shapes.apply
        ui.shapes.apply = function() return true, 'Waiting', true end
        click('oval')
        assert(click('apply') and P.pending and P.draft and P.original.shape == 'square')
        assert(not click('apply') and P.status.state.Text.text == 'Waiting')
        P.pending = 0
        panel.paint(card)
        assert(not P.pending and P.draft and P.original.shape == 'square')
        assert(click('apply'))
        current.shape = 'oval'
        panel.paint(card)
        assert(not P.pending and not P.draft and P.original.shape == 'oval')
        ui.shapes.apply = hostApply
        click('equal'); click('cancel')
        assert(not P.draft and current.sizing == 'enclose')
        reject = true
        click('triangle')
        assert(not P.draft and P.status.state.Text.text == 'Too close')
        reject = false
        click('rounded'); click('color')
        assert(not P.draft and P.tab == 'color')
        click('shape'); click('hexagon')
        allowed = false
        assert(not click('apply') and not P.draft and saves == 1)
        local before = calls
        click('triangle')
        assert(calls == before and P.status.state.Text.text == 'View only')
        allowed = true
        panel.refresh(602)
        click('square')
        local prior = cancels
        active = false
        panel.refresh(603)
        assert(cancels == prior+1 and not P.tab and not click('apply'))
        active, ui.config.baseColors = true, false
        panel.refresh(604)
        assert(P.tab == 'shape' and not card.shown.colors)
        click('triangle')
        available, ui.config.baseColors = false, nil
        panel.refresh(605)
        assert(not P.draft and card.shown.colors and card.shown.section == 0)
        ui.shapes, ui.footprint = nil, nil
    end
    -- A mod without glyphs at all: no section is built.
    ui.glyph = nil
    made = {}
    local U2 = dofile(root .. 'src/color_ui.lua')(withUtil(ui))
    U2.refresh(500)
    local n = 0
    for _, w in ipairs(made) do if w.kind == 'Swatch' then n = n + 1 end end
    assert(n == 20, 'without E.glyph only the 20 colour cells')
end
print('PASS: the card in 6 columns of 54, spaced evenly edge to edge (colours in rows of 6, 6, 6 and 2, the teal, Plum and Rose first; 39 glyph cells in display order, a page of 18 at a time with its page line, only the pages shown made; 767.6 at its tallest with five look lines); the glyph section follows the Palbox record: dimmed and framed, locked note, request, pictures from the refresh; Opacity asked whole, greyed on a 0.2.6 server')
