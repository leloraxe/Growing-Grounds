-- Base colours (src/colors.lua, src/color_texts.lua) on fakes: no game, files only in a scratch table.
local root = assert(arg[1], 'pass the mod root with trailing slash')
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
    runtime = {isAuthority = function() return true end, isDedicated = function() return false end},
    colorTexts = dofile(root .. 'src/color_texts.lua').get,
}
local C = dofile(root .. 'src/colors.lua')(E)

-- The list: 17 colours, names unique, a hex each, a tree each, at most four materials once padded.
assert(#C.COLORS == 17, 'way more colours: 17 and the teal')
local seen = {}
-- Each tree's first-column and second-column last research (depth-first in table order, DT_LabResearchDataTable dump of
-- 12 Dec): the primary colour under the first (far left), the second under the second; the far right stays free.
local first = {EmitFlame1_6 = 1, Deforest1_6 = 1, GenerateEnergy1_6 = 1, Seeding1_6 = 1, Cool1_6 = 1, Watering1_6 = 1,
    Handcraft1_6 = 1, Medicine1_6 = 1, Mining1_6 = 1}
local secondColumn = {EmitFlame4_4 = 'EmitFlame1_6', Deforest2_6 = 'Deforest1_6', Seeding2_6 = 'Seeding1_6', Cool4_3 = 'Cool1_6',
    Watering4_2 = 'Watering1_6', Handcraft4_4 = 'Handcraft1_6', Medicine3_3 = 'Medicine1_6', Mining4_3 = 'Mining1_6'}
local trees, used = {}, {}
for i, c in ipairs(C.COLORS) do
    assert(not seen[c.name] and c.hex:match('^%x%x%x%x%x%x$'), c.name)
    seen[c.name] = true
    assert(first[c.rank], c.name .. ': the rank row is a tree\'s rank-7 first-column research')
    assert(c.parent == c.rank or secondColumn[c.parent] == c.rank, c.name .. ': under its tree\'s first or second column')
    assert(not used[c.parent], c.name .. ': one colour per parent, so no column splits')
    used[c.parent] = true
    trees[c.rank] = true
    assert(#c.materials >= 2 and #c.materials <= 4 and c.work >= 300000, c.name)
    assert(C.index(c.name) == i and C.id(i) == 'GG_Color_' .. c.name)
end
local n = 0
for _ in pairs(trees) do n = n + 1 end
assert(n == 9, 'every one of the nine lab trees gives a colour')
for rank in pairs(first) do assert(used[rank], rank .. ': every tree has its primary colour on the far left') end
print('PASS: 17 colours, a primary under each tree\'s first column and a second under its second; no split')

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
local bad, why = C.decode({A = 0x47475320, B = 1, C = 18, D = 0})
assert(bad == nil and why == 'out of range')
assert(not pcall(C.encode, 1, 18), 'only 0..17 can be sent')
local r = C.record(3, 5)
local index, mask = C.readRecord(r)
assert(index == 3 and mask == 5)
assert(C.readRecord({X = 3, Y = 5, Z = 12000000}) == nil and C.readRecord({X = 18, Y = 0, Z = C.RECORD}) == nil
    and C.readRecord({X = 1, Y = 1 << 17, Z = C.RECORD}) == nil, 'only this record, in range')
assert(C.unlocked(0, 0) and not C.unlocked(0, 1) and C.unlocked(1, 1) and C.unlocked(1 << 16, 17))
assert(C.mask({{id = 'GG_Color_Red', work = 10, required = 10}, {id = 'GG_Color_Blue', work = 9, required = 10},
    {id = 'Handcraft1_2', work = 5, required = 5}, {id = 'GG_Color_Prism', work = 5000000, required = 5000000}}) == (1 | (1 << 16)),
    'finished colours only, game rows ignored')
-- No older decoder takes the colour record (src/stand.lua's records sit at 12 000 000 .. 12 000 511).
local Stand = dofile(root .. 'src/stand.lua')({root = '/nonexistent/', fs = fs, config = config, valid = valid, log = E.log,
    guard = function(_, fn) return pcall(fn) end, objects = E.objects})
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
assert(row.RequiredResearchId.name == 'EmitFlame1_6' and row.RequiredWorkAmount == 10000000 and row.LabCategorySubType == 29 and row.EffectType == 0)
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
    local lab = {FindRow = function(_, k) return labRows[k] end, AddRow = function(_, k, v)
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
    local C2 = dofile(root .. 'src/colors.lua')(E2)
    assert(C2.addRows() == false and labRows.GG_Color_Red.AssignDefineId.name == 'Lab_EmitFlame_7' and labRows.GG_Color_Green.AssignDefineId.name == 'Lab_Seeding_7',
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
    assert(C2.addRows() == true and C2.addRows() == true, logs[#logs])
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
    for i, c in ipairs(C.COLORS) do
        local want = c.rank:find('^Medicine') and 'Lab_Medicine_7' or 'GG_Lab_' .. c.rank:gsub('1_6$', '') .. '_8'
        assert(labRows[C.id(i)].AssignDefineId.name == want, c.name .. ' researches at ' .. want)
    end
    local tribeLogs = 0
    for _, m in ipairs(logs) do if m:find('lists tribes', 1, true) then tribeLogs = tribeLogs + 1 end end
    assert(tribeLogs == 1, 'the tree with tribes is said once')
    assert(labRows.GG_Color_Red.LabCategorySubType == 29, 'a field AddRow dropped is written again')
    assert(textRows.NAME_GG_COLOR_RED.TextData.text == 'Couleur de la base : Rouge', 'texts in the game\'s language')
    assert(textRows.DESC_GG_COLOR_PRISM.TextData.text:find('Prisme', 1, true))
    E2.culture = function() return 'de' end
    C2.writeTexts()
    assert(textRows.NAME_GG_COLOR_RED.TextData.text == 'Lagerfarbe: Rot', 'a language change rewrites them')
end
print('PASS: a rank-8 work band per tree in both assign tables, the 17 rows point at it and read back; their words follow the game\'s language')

-- Words: every culture names the teal and the 17 colours, and each line holds one %s.
local ColorTexts = dofile(root .. 'src/color_texts.lua')
for _, culture in ipairs(ColorTexts.cultures) do
    local w = ColorTexts.get(culture)
    assert(#w.names == 18, culture .. ' names')
    for _, key in ipairs({'named', 'desc', 'locked'}) do
        local _, count = w[key]:gsub('%%s', '')
        assert(count == 1 and not w[key]:gsub('%%s', ''):find('%', 1, true), culture .. ' ' .. key)
    end
end
assert(ColorTexts.get('xx') == ColorTexts.get('en'))
print('PASS: the teal and 17 colours named in all 17 cultures')

-- State: kept per base, the teal not written, a bad line skipped.
assert(C.set('1:2:3:4', 3) and C.colorOf('1:2:3:4') == 3)
assert(files[root .. 'base-look.txt']:find('color 1:2:3:4 3', 1, true))
assert(select(2, C.set('1:2:3:4', 3)) == false, 'the same colour changes nothing')
C.set('1:2:3:4', 0)
assert(not files[root .. 'base-look.txt']:find('1:2:3:4', 1, true), 'teal is the absence of a line')
files[root .. 'base-look.txt'] = 'color -5:6:7:8 17\ncolor 1:1:1:1 99\njunk\n'
local C3 = dofile(root .. 'src/colors.lua')(E)
assert(C3.colorOf('-5:6:7:8') == 17 and C3.colorOf('1:1:1:1') == 0)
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
    all.PalBaseCampModel = {base}
    local records = {}
    local palbox = {bReplicates = true, FlushNetDormancy = function() end, ForceNetUpdate = function() end, GetFullName = function() return 'Palbox' end,
        K2_GetComponentsByClass = function() return {} end}
    E.preview = {palboxes = function() return {['1:2:3:4'] = palbox} end, attach = function(_, at, check)
        local c = {RelativeLocation = {X = at.X, Y = at.Y, Z = at.Z}, GetFullName = function() return 'Record' end}
        c.K2_SetRelativeLocation = function(self, l) self.RelativeLocation = {X = l.X, Y = l.Y, Z = l.Z} end
        assert(check(c)); records[#records + 1] = c; return c
    end}
    E.stand = {senderGuild = function() return '9:9:9:9', guild end}
    local fp = 1 ~ 2 ~ 3 ~ 4
    assert(C.onRequest({}, {A = 0x47475310, B = 1, C = 1, D = 0}) == nil, 'a stand setting is left to the stand')
    assert(C.onRequest({}, C.encode(fp, 10)) == false, 'Blue is not finished: refused')
    assert(C.onRequest({}, C.encode(fp ~ 1, 1)) == false, 'another base: refused')
    assert(C.onRequest({}, C.encode(fp, 1)) == true and C.colorOf('1:2:3:4') == 1, 'Red is finished: kept')
    assert(#records == 1 and records[1].RelativeLocation.X == 1 and records[1].RelativeLocation.Y == 1, 'the record shows Red and the guild\'s mask')
    config.resetToVanilla = true
    assert(C.onRequest({}, C.encode(fp, 0)) == false and C.colorOf('1:2:3:4') == 1, 'reset to vanilla: refused')
    config.resetToVanilla = false
    assert(C.onRequest({}, C.encode(fp, 0)) == true and C.colorOf('1:2:3:4') == 0, 'the teal is always allowed')
    assert(records[1].RelativeLocation.X == 0, 'the record moved in place')
end
print('PASS: a request needs the sender\'s guild to own the base and to have finished the colour\'s research')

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
end
print('PASS: a Palbox with a record wears its colour, back to the game\'s maps for the teal')
