-- Base colours (PK, 2026-12-12: "the colorfull base update ... research for specific colors ... customise his palbox
-- texture emmesive colors and the rays from it"; then "Yes exact throught real research and also add way more colors").
-- Each base wears one of 17 colours or the game's teal. Each colour is a research row of the game's own lab, at the end
-- of one work tree; the guild researches it, every base of that guild may then wear it. Seen in a test copy of PK's world
-- (.local/colorful-base-20261212/probe/RESULT.txt): a row added before the world loads shows in the lab, starts, and
-- stays finished after a restart; added after, the guild never lists it. With GG removed the world loads, an unfinished
-- colour reads "None" in the lab and a finished one is dropped at the next save.
--  * Rows, every machine: GG_Color_<Name> in DT_LabResearchDataTable, its two texts in DT_LabResearchText.
--  * Server: what each base wears, in base-look.txt (never in the save); a player asks through the game's
--    RequestRepair_ToServer (op 0x20, routed by src/stand.lua's one hook); the server answers on one hidden replicated
--    component of the base's Palbox: RelativeLocation {X = colour, Y = the guild's researched colours, Z = RECORD}.
--  * Every machine but a dedicated server: paints each Palbox that carries a record (glow textures, screen tint, dock
--    sphere glow, the build-mode boundary curtain) and tints GG's own level-up effects (E.colors.tint, src/ribbon.lua).
--    Two switches (PK, 2026-12-12): the world's (World Settings "Base colours", config.lua baseColors when the world has no
--    line) decides whether colours exist at all (served, shown, asked for; the lab rows follow config.lua alone and stay listed,
--    C.rowsIn tells the lab's label); the player's showBaseColors (Mod Settings) only shows every Palbox in the
--    game's teal on THIS machine: records are still served, and the card still sets the base's colour.
-- Textures: one grey palette PNG per map (assets/colors, tools/base_colors.py); a colour rewrites the 768-byte palette,
-- is written once to cache/ and imported. Prism (hue along the map) ships its own three PNGs.
return function(E)
    local C = {}
    local MARK, OP = 0x47475300, 0x20
    local RECORD = 13000001        -- no decoder of an older build reads this Z (src/preview.lua, src/stand.lua)
    local STATE = (E.root or '') .. 'base-look.txt'
    local fs = E.fs or {open = io.open, rename = os.rename, remove = os.remove}
    local LAB = '/Game/Pal/DataTable/Lab/DT_LabResearchDataTable.DT_LabResearchDataTable'
    local LAB_TEXT = '/Game/Pal/DataTable/Text/DT_LabResearchText.DT_LabResearchText'
    -- The two tables that hold a lab research's work band (both hold the same row names; seen in game, 13:47 13 Dec).
    local ASSIGN = {'/Game/Pal/DataTable/MapObject/DT_MapObjectAssignData.DT_MapObjectAssignData',
        '/Game/Pal/DataTable/MapObject/DT_MapObjectAssignData_Common.DT_MapObjectAssignData_Common'}
    local RANK = 8   -- the work suitability cap in 1.0 is 10: condensing and Applied Technique books reach 8
    -- Every field of such a row but WorkableTribeIDs (an array, taken apart below), as read in game.
    local ASSIGN_FIELDS = {'GenusCategory', 'ElementType', 'WorkSuitability', 'WorkSuitabilityRank', 'bPlayerWorkable',
        'bBaseCampWorkerWorkable', 'WorkableSizeMin', 'WorkableSizeMax', 'WorkType', 'WorkActionType', 'WorkerMaxNum',
        'AffectSanityValue', 'AffectFullStomachValue', 'MultiWorkSuitability1', 'MultiWorkType1', 'MultiWorkActionType1',
        'MultiRequiredRank1', 'MultiWorkSuitability2', 'MultiWorkType2', 'MultiWorkActionType2', 'MultiRequiredRank2'}
    local PARTS, MANUSCRIPTS = {'PalCrystal_Ex', 20}, {'AncientParts3', 50}
    -- name, glow hex (sRGB), parent row, rank row, work (its tree's dearest research), two materials.
    -- The lab draws each tree from the data: columns in depth-first table order, a node in its parent's column, one
    -- band below the parent when it shares its rank; two children split the column and push left (seen in game, PK,
    -- 12 Dec). So no split: a tree's primary colour hangs under the last research of its first column (the band below
    -- Lv.7, far left), its second under the last of its second column; the far right column stays free for the symbol
    -- (PK: "primary color on the far left, then the second ... and at far right, the last research is the symbol").
    -- The rank row is the tree's rank-7 research (its first column's last). Its AssignDefineId names the work band a Pal
    -- must fit to research (Lab_Fire_7: Kindling at level 7). A colour asks one more: GG adds a copy of that band at
    -- rank 8 per tree (GG_Lab_Fire_8, C.addRows) and every colour of the tree uses it (PK, 12 Dec: researching a colour
    -- should bring the grind, on the Pal's working level, not its actual level). A tree whose band lists tribes keeps
    -- rank 7.
    C.COLORS = {
        {name = 'Red', hex = 'FF2A1A', parent = 'EmitFlame1_6', rank = 'EmitFlame1_6', work = 10000000, materials = {{'Ruby', 20}, {'PalAwakening_Material_Fire', 10}}},
        {name = 'Orange', hex = 'FF6A00', parent = 'EmitFlame4_4', rank = 'EmitFlame1_6', work = 10000000, materials = {{'PalAwakening_Material_Fire', 20}, {'Thermal_Core', 20}}},
        {name = 'Amber', hex = 'FFA200', parent = 'Deforest1_6', rank = 'Deforest1_6', work = 3000000, materials = {{'PalAwakening_Material_Ground', 20}, {'Wood_Ancient', 100}}},
        {name = 'Yellow', hex = 'FFE81A', parent = 'GenerateEnergy1_6', rank = 'GenerateEnergy1_6', work = 10000000, materials = {{'PalAwakening_Material_Electric', 20}, {'Bio_Battery', 30}}},
        {name = 'Lime', hex = 'A8FF1A', parent = 'Seeding2_6', rank = 'Seeding1_6', work = 3000000, materials = {{'PalAwakening_Material_Grass', 20}, {'PalItem_PlantSlime', 50}}},
        {name = 'Green', hex = '1AFF3A', parent = 'Seeding1_6', rank = 'Seeding1_6', work = 3000000, materials = {{'Eemerald', 10}, {'PalAwakening_Material_Grass', 10}}},
        {name = 'Mint', hex = '3AFFB0', parent = 'Deforest2_6', rank = 'Deforest1_6', work = 3000000, materials = {{'Wood_WorldTree', 100}, {'PalAwakening_Material_Grass', 10}}},
        {name = 'Sky', hex = '4AB8FF', parent = 'Cool1_6', rank = 'Cool1_6', work = 300000, materials = {{'PalAwakening_Material_Ice', 20}, {'Bio_Coolant', 30}}},
        {name = 'Ice', hex = 'C8F0FF', parent = 'Cool4_3', rank = 'Cool1_6', work = 300000, materials = {{'Quartz', 100}, {'PalAwakening_Material_Ice', 10}}},
        {name = 'Blue', hex = '2A5CFF', parent = 'Watering1_6', rank = 'Watering1_6', work = 3000000, materials = {{'Sapphire', 20}, {'PalAwakening_Material_Water', 10}}},
        {name = 'Indigo', hex = '5A3AFF', parent = 'Watering4_2', rank = 'Watering1_6', work = 3000000, materials = {{'PalAwakening_Material_Water', 20}, {'NightStone', 50}}},
        {name = 'Violet', hex = '9A4AFF', parent = 'Handcraft4_4', rank = 'Handcraft1_6', work = 10000000, materials = {{'NightStone', 100}, {'PalAwakening_Material_Dark', 10}}},
        {name = 'Purple', hex = 'C02AFF', parent = 'Handcraft1_6', rank = 'Handcraft1_6', work = 10000000, materials = {{'PalAwakening_Material_Dark', 20}, {'PalDarkParts', 50}}},
        {name = 'Magenta', hex = 'FF2AD8', parent = 'Medicine3_3', rank = 'Medicine1_6', work = 10000000, materials = {{'PalAwakening_Material_Dragon', 20}, {'PalItem_ToSell_03', 10}}},
        {name = 'Pink', hex = 'FF7AB8', parent = 'Medicine1_6', rank = 'Medicine1_6', work = 10000000, materials = {{'Poppy', 100}, {'PalAwakening_Material_Neutral', 10}}},
        {name = 'White', hex = 'FFFFFF', parent = 'Mining1_6', rank = 'Mining1_6', work = 3000000, materials = {{'Diamond', 10}, {'PalAwakening_Material_Neutral', 10}}},
        {name = 'Prism', hex = 'D8C8FF', parent = 'Mining4_3', rank = 'Mining1_6', work = 5000000, prism = true,
            materials = {{'RainbowCrystal', 200}, {'Diamond', 20}, {'AncientParts2', 10}, {'AncientParts3', 70}}},
    }
    C.MARK, C.OP, C.RECORD = MARK, OP, RECORD
    local COUNT = #C.COLORS
    -- The game's own look (probe keep, 12 Dec): the teal maps and the screen's tint.
    C.TEAL = {hex = '5AE8DC'}
    local GAME = {
        base = '/Game/Pal/Model/Other/PalBox/Material/T_PalBoxBase_E.T_PalBoxBase_E',
        screen = '/Game/Pal/Model/Other/PalBox/Material/T_PalBoxScreen_E.T_PalBoxScreen_E',
        sphere = '/Game/Pal/Model/Other/PalSphereLight/T_PalSphere_E.T_PalSphere_E',
        screenTint = {R = 0.09, G = 0.36, B = 0.35, A = 1},
        curtain = {R = 0, G = 0.65, B = 2.5, A = 1},
    }

    local function read(fn)
        local ok, value = pcall(fn)
        if ok then return value end
    end
    local function int(v) return type(v) == 'number' and math.tointeger(v) or nil end
    local function u32(v) v = math.tointeger(v); return v and (v & 0xFFFFFFFF) end
    local function signed(v) v = v & 0xFFFFFFFF; return v >= 0x80000000 and v - 0x100000000 or v end
    local function guid(g) return table.concat({g.A, g.B, g.C, g.D}, ':') end

    -- Colour values -----------------------------------------------------------------------------------
    function C.id(index) return 'GG_Color_' .. C.COLORS[index].name end
    function C.index(name)
        for i, c in ipairs(C.COLORS) do if c.name == name then return i end end
    end
    -- The glow colour as 0..1 sRGB, its brightest channel at 1.
    function C.srgb(index)
        local hex = index == 0 and C.TEAL.hex or C.COLORS[index].hex
        local r, g, b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
        local top = math.max(r, g, b)
        return {r / top, g / top, b / top}
    end
    -- The same colour in linear light, for material and widget colours, its brightest channel at 1.
    function C.linear(index)
        local s = C.srgb(index)
        local l = {}
        for k = 1, 3 do
            local v = s[k]
            l[k] = v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
        end
        return l
    end
    local function scaled(l, by, white)
        white = white or 0
        return {R = (l[1] * (1 - white) + white) * by, G = (l[2] * (1 - white) + white) * by, B = (l[3] * (1 - white) + white) * by, A = 1}
    end
    -- The screen's tint: the game's teal is its glow at 0.36 (probe keep: 0.09, 0.36, 0.35).
    function C.screenTint(index)
        if index == 0 then return GAME.screenTint end
        local l = C.linear(index)
        local t = scaled(l, 0.36)
        t.R, t.G, t.B = math.max(t.R, 0.03), math.max(t.G, 0.03), math.max(t.B, 0.03)
        return t
    end
    function C.curtain(index) return index == 0 and GAME.curtain or scaled(C.linear(index), 2.5) end
    -- GG's own glow (src/ribbon.lua): nil keeps its teal. layer 0 is the bright core, 1 the trail; ground the wave.
    function C.glow(index, layer, ground)
        if not index or index == 0 then return end
        local l = C.linear(index)
        if ground then return scaled(l, 4.0), scaled(l, 2.5) end
        if layer == 0 then return scaled(l, 3.5, 0.2), scaled(l, 2.5) end
        return scaled(l, 3.0), scaled(l, 2.5)
    end

    -- Palette PNGs ------------------------------------------------------------------------------------
    local crcTable
    function C.crc32(s)
        if not crcTable then
            crcTable = {}
            for i = 0, 255 do
                local c = i
                for _ = 1, 8 do c = (c & 1) == 1 and (0xEDB88320 ~ (c >> 1)) or (c >> 1) end
                crcTable[i] = c
            end
        end
        local c = 0xFFFFFFFF
        for i = 1, #s do c = crcTable[(c ~ s:byte(i)) & 0xFF] ~ (c >> 8) end
        return c ~ 0xFFFFFFFF
    end
    -- 256 entries: entry i is brightness i in the colour, as tools/base_colors.py and the game's yellow maps do.
    function C.palette(index)
        local s = C.srgb(index)
        local out = {}
        for i = 0, 255 do
            out[#out + 1] = string.char(math.floor(i * s[1] + 0.5), math.floor(i * s[2] + 0.5), math.floor(i * s[3] + 0.5))
        end
        return table.concat(out)
    end
    -- The PNG with its PLTE chunk's data replaced (same length) and its CRC made again; nil if it has no such chunk.
    function C.repaint(png, palette)
        if png:sub(1, 8) ~= '\137PNG\r\n\26\n' then return end
        local at = 9
        while at + 8 <= #png do
            local length, kind = string.unpack('>I4', png, at), png:sub(at + 4, at + 7)
            if kind == 'PLTE' then
                if length ~= #palette then return end
                return png:sub(1, at + 7) .. palette .. string.pack('>I4', C.crc32('PLTE' .. palette)) .. png:sub(at + 12 + length)
            end
            if kind == 'IDAT' or kind == 'IEND' then return end
            at = at + 12 + length
        end
    end

    -- Requests and records ----------------------------------------------------------------------------
    function C.encode(fingerprint, index)
        assert(int(index) and index >= 0 and index <= COUNT, 'colour 0..' .. COUNT)
        return {A = MARK + OP, B = signed(fingerprint), C = index, D = 0}
    end
    -- {fingerprint, index}; nil for anything not a colour request; nil plus a word for a bad one.
    function C.decode(g)
        local a = u32(read(function() return g.A end))
        if a ~= MARK + OP then return end
        local b, c, d = u32(read(function() return g.B end)), u32(read(function() return g.C end)), u32(read(function() return g.D end))
        if not (b and c and d) then return nil, 'unreadable' end
        if c > COUNT or d ~= 0 then return nil, 'out of range' end
        return {fingerprint = b, index = c}
    end
    function C.record(index, mask) return {X = index, Y = mask, Z = RECORD} end
    -- colour, mask from a location; nil for any other location.
    function C.readRecord(at)
        if type(at) ~= 'table' and type(at) ~= 'userdata' then return end
        local x, y, z = int(read(function() return at.X end)), int(read(function() return at.Y end)), int(read(function() return at.Z end))
        if z ~= RECORD or not x or not y or x < 0 or x > COUNT or y < 0 or y >= (1 << COUNT) then return end
        return x, y
    end
    function C.unlocked(mask, index) return index == 0 or (mask >> (index - 1)) & 1 == 1 end
    -- A guild's researched colours from its lab's entries: a list of {id, work, required}.
    function C.mask(entries)
        local byId = {}
        for i = 1, COUNT do byId[C.id(i)] = i end
        local mask = 0
        for _, e in ipairs(entries or {}) do
            local i = byId[e.id]
            if i and e.required and e.required > 0 and e.work and e.work >= e.required then mask = mask | (1 << (i - 1)) end
        end
        return mask
    end

    -- Lab rows -----------------------------------------------------------------------------------------
    -- The wanted row, from its parent and its rank row (rows of the game's table): the tree and its research space come
    -- from the parent, the rank band from the rank row (or from `define`, GG's rank-8 copy of it, when the tree has one),
    -- the rest from C.COLORS. The soft class path is the parent's own value, never rebuilt in Lua.
    function C.row(index, parent, rank, define)
        local c = C.COLORS[index]
        rank = rank or parent
        local key = c.name:upper()
        local row = {
            TextId = FName('NAME_GG_COLOR_' .. key), LabCategoryWorkSuitability = parent.LabCategoryWorkSuitability,
            LabCategorySubType = 29, AssignDefineId = define and FName(define) or rank.AssignDefineId, RequiredWorkAmount = c.work,
            ResearchSpaceBlueprintClassName = parent.ResearchSpaceBlueprintClassName, ResearchSpaceClassPath = parent.ResearchSpaceClassPath,
            RequiredResearchId = FName(c.parent), EffectType = 0, EffectValue = 0, EffectOptionWorkSuitability = 0, EffectOptionItemType = 0,
            EffectDescriptionTextIdOverwrite = FName('DESC_GG_COLOR_' .. key), bIsEssential = false,
        }
        local list = {}
        for _, m in ipairs(c.materials) do list[#list + 1] = m end
        if #list < 4 then list[#list + 1] = PARTS end
        if #list < 4 then list[#list + 1] = MANUSCRIPTS end
        for k = 1, 4 do
            row['Material' .. k .. '_Id'] = FName(list[k] and list[k][1] or 'None')
            row['Material' .. k .. '_Count'] = list[k] and list[k][2] or 0
        end
        return row
    end
    local function plain(v)
        local kind = type(v)
        if kind == 'userdata' or (kind == 'table' and v.ToString) then return read(function() return v:ToString() end) end
        return v
    end
    local function same(a, b)
        a, b = plain(a), plain(b)
        if type(a) == 'number' and type(b) == 'number' then return math.abs(a - b) <= 1e-4 * math.max(1, math.abs(b)) end
        return a == b
    end
    local rowsDone, textsFor = false, nil
    local said = {}
    local function once(key, message)
        if not said[key] then said[key] = true; E.log(message) end
    end
    local function texts()
        local culture = 'en'
        if E.culture then culture = read(E.culture) or 'en' end
        return E.colorTexts(culture), culture
    end
    -- A row put in a table, then every field written again where it does not read back: AddRow drops the enum fields
    -- on this loader (WorkType, LabCategorySubType). `skip` names the fields that cannot be compared.
    local function settle(tbl, id, wanted, skip)
        if not tbl:FindRow(id) then tbl:AddRow(id, wanted) end
        local back = tbl:FindRow(id)
        if not back then error('not there when read again') end
        for key, value in pairs(wanted) do
            if not (skip and skip[key]) then
                if not same(back[key], value) then back[key] = value end
                if not same(back[key], value) then error(key .. ' does not read back') end
            end
        end
        return back
    end
    local function tribes(row)
        return read(function() return row.WorkableTribeIDs:GetArrayNum() end)
    end
    -- GG's rank-8 copy of each tree's rank-7 work band, in both assign tables: source define -> GG define, or false for a
    -- tree whose band lists tribes or whose band could not be made (a copy could not keep the tribes; either way that tree
    -- keeps rank 7). A tree that fails costs only that tree its rank 8: the others still go in. Returns the map and, when
    -- any tree failed, a word for it; nil and a word when an assign table is not loaded yet.
    local function addAssign(lab)
        local tables = {}
        for k, path in ipairs(ASSIGN) do
            tables[k] = E.objects.find(path)
            if not E.valid(tables[k]) then return nil, 'assign table ' .. path:match('[^.]+$') .. ' not loaded' end
        end
        local made, wrong = {}, {}
        for i = 1, COUNT do
            local source
            local ok, err = pcall(function()
                local rank = lab:FindRow(C.COLORS[i].rank)
                if not rank then error('no rank row ' .. C.COLORS[i].rank) end
                source = plain(rank.AssignDefineId)
            end)
            if not ok then
                wrong[#wrong + 1] = tostring(err)
            elseif type(source) ~= 'string' or not source:match('^(.+)_%d+$') then
                wrong[#wrong + 1] = 'no define name on ' .. C.COLORS[i].rank
            elseif made[source] == nil then
                local base = source:match('^(.+)_%d+$')
                local id = 'GG_' .. base .. '_' .. RANK
                ok, err = pcall(function()
                    local sources = {}
                    for k, tbl in ipairs(tables) do
                        sources[k] = tbl:FindRow(source)
                        if not sources[k] then error('no define ' .. source .. ' in the assign tables') end
                        local n = tribes(sources[k])
                        if n == nil then error(source .. ' tribes unreadable') end
                        if n > 0 then made[source] = false end
                    end
                    if made[source] == false then
                        once('assign ' .. source, 'base colours: ' .. source .. ' lists tribes: its colours keep that work rank')
                        return
                    end
                    for k, tbl in ipairs(tables) do
                        local wanted = {WorkableTribeIDs = {}}
                        for _, key in ipairs(ASSIGN_FIELDS) do wanted[key] = sources[k][key] end
                        wanted.WorkSuitabilityRank = RANK
                        local back = settle(tbl, id, wanted, {WorkableTribeIDs = true})
                        local n = tribes(back)
                        if n and n > 0 then error(id .. ' has tribes') end
                    end
                    made[source] = id
                end)
                if not ok then
                    made[source] = false   -- not tried again by the tree's other colours; the 1 s timer tries the whole again
                    wrong[#wrong + 1] = source .. ': ' .. tostring(err)
                end
            end
        end
        if #wrong > 0 then return made, table.concat(wrong, '; ') end
        return made
    end
    -- Every row, written and read back field by field (Pak of Two's add-then-settle). true once all read back. The work
    -- bands go in first: a research row names its band. A band that is not there yet never holds a row back: the row goes
    -- in on its tree's own rank-7 band (the game drops a finished research whose row is missing at the next save), and
    -- the next call, with the band in, writes the row again on rank 8 (settle sees the define differ).
    function C.addRows()
        if rowsDone then return true end
        local lab, words = E.objects.find(LAB), E.objects.find(LAB_TEXT)
        if not E.valid(lab) or not E.valid(words) then return false end
        local defines, why = addAssign(lab)
        defines = defines or {}
        local wrong = {}
        for i = 1, COUNT do
            local id = C.id(i)
            local ok, err = pcall(function()
                local parent, rank = lab:FindRow(C.COLORS[i].parent), lab:FindRow(C.COLORS[i].rank)
                if not parent then error('no parent row ' .. C.COLORS[i].parent) end
                if not rank then error('no rank row ' .. C.COLORS[i].rank) end
                local wanted = C.row(i, parent, rank, defines[plain(rank.AssignDefineId)] or nil)
                settle(lab, id, wanted, {ResearchSpaceClassPath = true})   -- a soft path reads back as an address only (probe, 12 Dec)
            end)
            if not ok then wrong[#wrong + 1] = id .. ': ' .. tostring(err) end
        end
        if #wrong > 0 then
            once('rows ' .. wrong[1], 'base colours: lab rows not added yet: ' .. table.concat(wrong, '; '))
            return false
        end
        C.writeTexts()
        if why then
            once('assign ' .. why, 'base colours: work bands not added yet: ' .. why .. ' (rows keep rank 7 until they are)')
            return false
        end
        rowsDone = true
        E.log('base colours: ' .. COUNT .. ' colour research rows in the lab')
        return true
    end
    -- The rows' names and descriptions in the game's language; again when it changes.
    -- True once every colour row is in the lab: the lab's Lv.8 label follows this (src/lab_band.lua), never the world's switch.
    function C.rowsIn() return rowsDone end
    function C.writeTexts()
        local words = E.objects.find(LAB_TEXT)
        if not E.valid(words) then return end
        local t, culture = texts()
        if textsFor == culture then return end
        for i, c in ipairs(C.COLORS) do
            local key = c.name:upper()
            local name = t.names[i + 1]
            for _, line in ipairs({{'NAME_GG_COLOR_' .. key, string.format(t.named, name)},
                    {'DESC_GG_COLOR_' .. key, string.format(t.desc, name)}}) do
                local row = words:FindRow(line[1])
                if row then row.TextData = FText(line[2]) else words:AddRow(line[1], {TextData = FText(line[2])}) end
            end
        end
        textsFor = culture
    end

    -- Server state --------------------------------------------------------------------------------------
    local chosen, dirty = {}, false   -- base key -> colour index (0 is not written)
    function C.load()
        local file = fs.open(STATE, 'r') or fs.open(STATE .. '.bak', 'r')
        if not file then return end
        for line in file:lines() do
            local key, value = line:match('^color ([%-%d:]+) (%d+)$')
            value = tonumber(value)
            if key and value and value >= 1 and value <= COUNT then chosen[key] = value end
        end
        file:close()
    end
    function C.save()
        if not dirty then return true end
        local lines = {'; Growing Grounds: the colour each base wears (base colours). Keep while the mod runs.'}
        local keys = {}
        for key in pairs(chosen) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do lines[#lines + 1] = 'color ' .. key .. ' ' .. chosen[key] end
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
    function C.colorOf(key) return chosen[key] or 0 end
    -- true, changed; false when it could not be kept (nothing changed then).
    function C.set(key, index)
        local prior = chosen[key]
        local value = index ~= 0 and index or nil
        if prior == value then return true, false end
        chosen[key] = value
        dirty = true
        if C.save() then return true, true end
        chosen[key] = prior
        return false
    end
    C.chosen = chosen

    -- Server: guilds, labs, records ---------------------------------------------------------------------
    -- The world's switch (World Settings; E.worldOn is main.lua's: the world's line, else config.lua's; on a guest config.lua's only, the server's switch being its records).
    local function worldOn()
        if E.worldOn then return E.worldOn('baseColors') end
        return E.config.baseColors ~= false
    end
    local function enabled() return worldOn() and not E.config.resetToVanilla end
    local function entries(guild)
        local list = {}
        local lab = read(function() return guild.Lab end)
        if not E.valid(lab) then return list end
        read(function()
            lab.ResearchRepInfoArray.Items:ForEach(function(_, item)
                local e = item:get()
                local id = e.ResearchId:ToString()
                if id:sub(1, 9) == 'GG_Color_' then list[#list + 1] = {id = id, work = e.WorkAmount, required = e.RequiredWorkAmount} end
            end)
        end)
        return list
    end
    function C.guildMask(guild) return C.mask(entries(guild)) end
    local function guilds()
        local out = {}
        for _, g in ipairs(E.objects.all('PalGroupGuild')) do
            local id = read(function() return guid(g:GetId()) end)
            if id then out[id] = g end
        end
        return out
    end
    local function ownBases()
        local out = {}
        for _, base in ipairs(E.objects.all('PalBaseCampModel')) do
            if E.valid(base) and read(function() return base:IsAvailable() and not base.bTemporary end) and E.runtime.isAuthority(base) then
                local id = read(function() local g = base:GetId(); return {A = g.A, B = g.B, C = g.C, D = g.D} end)
                if id then out[guid(id)] = {base = base, fingerprint = u32(id.A) ~ u32(id.B) ~ u32(id.C) ~ u32(id.D)} end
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
    -- Make one base's record say {colour, mask}; created once, then moved in place.
    local function show(key, palbox, index, mask)
        local want = C.record(index, mask)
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
    C.boards = boards
    -- Every 5 s on the machine that owns bases (dedicated server, host, solo): each base's record is what it wears
    -- and what its guild has researched. A colour its guild no longer has (a row removed by hand) is still shown:
    -- the server only refuses new requests.
    function C.serve()
        if not enabled() then
            for key in pairs(boards) do hide(key) end
            return
        end
        local own = ownBases()
        if next(own) == nil and next(boards) == nil then return end   -- a client owns no base
        local palboxes = E.preview.palboxes()
        local byGuild, masks = guilds(), {}
        local seen = {}
        for key, entry in pairs(own) do
            local palbox = palboxes[key]
            if E.valid(palbox) and read(function() return palbox.bReplicates end) then
                local gid = read(function() return guid(entry.base:GetGroupIdBelongTo()) end)
                if gid and masks[gid] == nil then masks[gid] = byGuild[gid] and C.guildMask(byGuild[gid]) or 0 end
                seen[key] = true
                E.guard('base colour record', function() show(key, palbox, C.colorOf(key), masks[gid] or 0) end)
            end
        end
        for key in pairs(boards) do if not seen[key] then hide(key) end end
    end
    -- A colour request (op 0x20). nil when the message is not one; else true when a base took the colour.
    function C.onRequest(component, g, now)
        local d, why = C.decode(g)
        if not d and not why then return nil end
        local guildId, guild = E.stand.senderGuild(component)
        if not guildId then once('request guild', 'base colours: a request without a readable guild was refused'); return false end
        if not d then E.log('base colours: a request from guild ' .. guildId .. ' was refused: ' .. why); return false end
        if not enabled() then E.log('base colours: a request was refused: colours are off on this server'); return false end
        local key, matches = nil, 0
        for k, entry in pairs(ownBases()) do
            if entry.fingerprint == d.fingerprint and read(function() return guid(entry.base:GetGroupIdBelongTo()) end) == guildId then
                key, matches = k, matches + 1
            end
        end
        if matches ~= 1 then
            E.log('base colours: a request from guild ' .. guildId .. ' was refused: ' .. (matches == 0 and 'not a base of this guild' or 'several bases match'))
            return false
        end
        local mask = C.guildMask(guild)
        if not C.unlocked(mask, d.index) then
            E.log('base colours: guild ' .. guildId .. ' asked for ' .. C.COLORS[d.index].name .. ', not researched; refused')
            return false
        end
        local ok, changed = C.set(key, d.index)
        if not ok then return false end
        if changed then
            local palbox = E.preview.palboxes()[key]
            if E.valid(palbox) then E.guard('base colour record', function() show(key, palbox, d.index, mask) end) end
            E.log('base colours: base ' .. key .. ' now wears ' .. (d.index == 0 and 'the game\'s teal' or C.COLORS[d.index].name))
        end
        return true
    end

    -- Every machine but a dedicated server: paint ------------------------------------------------------
    local textures = {}   -- name -> {object, path}
    local function have(name)
        local h = textures[name]
        if h and E.valid(h.object) and read(function() return h.object:GetFullName() end) == h.path then return h.object end
    end
    local function keep(name, object)
        if E.valid(object) then textures[name] = {object = object, path = object:GetFullName()} end
        return object
    end
    local source = {}
    local function readFile(path)
        local file = io.open(path, 'rb')
        if not file then return end
        local data = file:read('a')
        file:close()
        return data
    end
    -- The texture of one map in one colour: the game's own for teal, else made once in memory, written to a passing
    -- file, imported and the file removed (the import reads it at once). A texture nothing holds any more is
    -- collected by the engine; its handle then reads stale and the colour is made again.
    function C.texture(map, index, context)
        if index == 0 then return E.objects.find(GAME[map]) end
        local name = map .. '-' .. index
        local t = have(name)
        if t then return t end
        local path = E.root .. 'assets/colors/prism-' .. map .. '.png'
        local passing = not C.COLORS[index].prism
        if passing then
            source[map] = source[map] or readFile(E.root .. 'assets/colors/palbox-' .. map .. '.png')
            local png = source[map] and C.repaint(source[map], C.palette(index))
            if not png then once('png ' .. map, 'base colours: assets/colors/palbox-' .. map .. '.png is missing or not a palette PNG'); return end
            path = E.root .. 'assets/colors/import-' .. map .. '.png'
            local file = io.open(path, 'wb')
            if not file then once('import file', 'base colours: cannot write ' .. path); return end
            file:write(png)
            file:close()
        end
        local lib = E.objects.find('/Script/Engine.Default__KismetRenderingLibrary')
        local texture = read(function() return lib:ImportFileAsTexture2D(context, path) end)
        if passing then os.remove(path) end
        if not E.valid(texture) then once('import ' .. name, 'base colours: the ' .. map .. ' map in ' .. C.COLORS[index].name .. ' did not import'); return end
        return keep(name, texture)
    end
    local painted = {}   -- Palbox full name -> {index, materials} as last painted
    local function materialsOf(palbox)
        local mesh, sphere = read(function() return palbox.PCStaticMesh end), read(function() return palbox.PalSphereLight end)
        local m = {
            screen = E.valid(mesh) and read(function() return mesh:GetMaterial(0) end),
            base = E.valid(mesh) and read(function() return mesh:GetMaterial(1) end),
            sphere = E.valid(sphere) and read(function() return sphere:GetMaterial(0) end),
        }
        local names = {}
        for _, k in ipairs({'screen', 'base', 'sphere'}) do names[#names + 1] = E.valid(m[k]) and read(function() return m[k]:GetFullName() end) or '-' end
        return m, table.concat(names, '|')
    end
    local function dynamic(material)
        return E.valid(material) and read(function() return material:IsA('/Script/Engine.MaterialInstanceDynamic') end)
    end
    -- One Palbox in one colour. The live materials are the game's own dynamic instances (probe, 12 Dec); a material
    -- that is not dynamic (not seen) is left alone.
    function C.paint(palbox, index)
        local m, names = materialsOf(palbox)
        local emissive = FName('Emissive Texture')
        for _, map in ipairs({'screen', 'base', 'sphere'}) do
            if dynamic(m[map]) then
                local t = C.texture(map, index, palbox)
                if E.valid(t) then m[map]:SetTextureParameterValue(emissive, t) end
            end
        end
        if dynamic(m.screen) then m.screen:SetVectorParameterValue(FName('BaseColor'), C.screenTint(index)) end
        for _, part in ipairs({'AreaRange', 'AreaRange1'}) do
            local c = read(function() return palbox[part] end)
            if E.valid(c) then
                local mid = read(function() return c:GetMaterial(0) end)
                if not dynamic(mid) then mid = read(function() return c:CreateDynamicMaterialInstance(0, mid, FName('None')) end) end
                if dynamic(mid) then mid:SetVectorParameterValue(FName('Color'), C.curtain(index)) end
            end
        end
        return names
    end
    -- The record a Palbox carries, kept by path; a Palbox without one is looked at again every 5 s, not every tick.
    local function recordOf(palbox, p, now)
        if p.record and E.valid(p.record) and read(function() return p.record:GetFullName() end) == p.recordPath then return p.record end
        p.record, p.recordPath = nil, nil
        if p.searched and now - p.searched < 5 then return end
        p.searched = now
        local found = findRecord(palbox)
        if found then p.record, p.recordPath = found, found:GetFullName() end
        return found
    end
    local colorsByActor = {}
    C.colorsByActor = colorsByActor
    -- The colour a Palbox wears, as last read (for GG's own effects): nil when none or the game's teal.
    function C.tint(actor)
        local name = E.valid(actor) and read(function() return actor:GetFullName() end)
        local index = name and colorsByActor[name]
        if index and index > 0 then return index end
    end
    local dedicated
    function C.paintPass()
        if dedicated == nil then
            local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
            local context = list and list[1]
            if not E.valid(context) then return end
            dedicated = read(function() return E.runtime.isDedicated(context) end) == true
        end
        if dedicated then return end
        local live = {}
        local now = os.time()
        -- the world's switch and this player's own: either one off, every Palbox is the game's teal on this machine
        local shown = worldOn() and E.config.showBaseColors ~= false
        local boxes, names = E.objects.all('BP_BuildObject_PalBoxV2_C')
        for i, palbox in ipairs(boxes) do
            local name = names and names[i] or read(function() return palbox:GetFullName() end)
            if name then
                live[name] = true
                painted[name] = painted[name] or {}
                local p = painted[name]
                local component = recordOf(palbox, p, now)
                local index, mask = nil, nil
                if component then index, mask = C.readRecord(read(function() return component.RelativeLocation end)) end
                if index and not shown then index = 0 end
                -- A Palbox once painted whose record is gone goes back to the game's teal; one never painted is left
                -- alone (a server without colours, or a record not arrived yet).
                if not index and p.index and p.index ~= 0 then index = 0 end
                colorsByActor[name] = index
                p.mask = mask
                if index and (index ~= p.index or select(2, materialsOf(palbox)) ~= p.names) then
                    E.guard('base colour paint', function()
                        p.names = C.paint(palbox, index)
                        if p.index ~= index then
                            E.log('base colours: a Palbox now wears ' .. (index == 0 and 'the game\'s teal' or C.COLORS[index].name))
                        end
                        p.index = index
                    end)
                end
            end
        end
        for name in pairs(painted) do
            if not live[name] then painted[name], colorsByActor[name] = nil, nil end
        end
    end
    -- What the base screen's picker reads: colour and mask of one Palbox as the last tick saw them; nil without a record.
    function C.of(palbox)
        local name = E.valid(palbox) and read(function() return palbox:GetFullName() end)
        local p = name and painted[name]
        if p and p.record and E.valid(p.record) and read(function() return p.record:GetFullName() end) == p.recordPath then
            return C.readRecord(read(function() return p.record.RelativeLocation end))
        end
    end

    E.guard('base colours state', C.load)
    return C
end
