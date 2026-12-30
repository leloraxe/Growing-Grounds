-- Base colours (PK, 2026-12-12: "the colorfull base update ... research for specific colors ... customise his palbox
-- texture emmesive colors and the rays from it"; then "Yes exact throught real research and also add way more colors").
-- Each base wears one of 19 colours or the game's teal. 17 are research rows of the game's own lab, at the end of one
-- work tree; the guild researches one, every base of that guild may then wear it. The last two (Plum, Rose; PK, 13 Dec;
-- a third left out, it read as a darker Yellow on the Palbox) are free from the start, like the teal: no lab row, no
-- cost, open to every guild (C.COLORS free = true). Seen in a test copy of PK's world
-- (.local/colorful-base-20261212/probe/RESULT.txt): a row added before the world loads shows in the lab, starts, and
-- stays finished after a restart; added after, the guild never lists it. With GG removed the world loads, an unfinished
-- colour reads "None" in the lab and a finished one is dropped at the next save.
--  * Rows, every machine: GG_Color_<Name> in DT_LabResearchDataTable, its two texts in DT_LabResearchText.
--  * Server: what each base wears, in base-look.txt (never in the save); a player asks through the game's
--    RequestRepair_ToServer (op 0x20, routed by src/stand.lua's one hook); the server answers on one hidden replicated
--    component of the base's Palbox: RelativeLocation {X = colour, Y = the guild's researched colours, Z = RECORD}. Y holds
--    the 17 researched colours' bits only, never a free colour's (they need none), also with the lock Off: a 0.2.6 client
--    (17 colours) then still reads every base that wears a researched colour; one that wears a free colour shows the teal
--    there, since its reader refuses X above 17.
--  * Every machine but a dedicated server: paints each Palbox that carries a record (glow textures, screen tint, dock
--    sphere glow, the build-mode boundary curtain) and tints GG's own level-up effects (E.colors.tint, src/ribbon.lua).
--    Switches: "Base colours" (PK, 2026-12-12; config.lua baseColors, set in the Mod Settings tab since 16 Dec, a World
--    Settings row before) decides whether colours exist at all (served, shown, asked for); "Colour research" (PK, 2026-12-13: "an
--    option in the world settings to desactivated the lock, which also effectivly remove them from the research facility") decides
--    whether each colour must be researched: Off, the server serves the mask of every colour to every guild and accepts any
--    colour (a record of that mask is what a 0.2.6 client already reads as "all researched"), and the 17 rows leave the lab
--    (C.removeRows, called by main.lua from the map pre-hook only, for a world known to have it Off; a world whose lock is On is never
--    loaded without them, because the game drops a finished colour whose row is absent at the next save). C.rowsIn tells the
--    lab's label whether the rows are in this machine's table; the player's showBaseColors (Mod Settings) only shows every
--    Palbox in the game's teal on THIS machine: records are still served, and the card still sets the base's colour.
-- Textures: one grey palette PNG per map (assets/colors, tools/base_colors.py); a colour rewrites the 768-byte palette,
-- is written once to cache/ and imported. Prism (hue along the map) ships its own three PNGs.
return function(E)
    local C = {}
    local WIRE = E.preview.wire   -- every op and record Z of GG, in src/preview.lua
    local MARK, OP, RECORD = WIRE.MARK, WIRE.color.op, WIRE.color.z   -- no decoder of an older build reads this Z
    local STATE = (E.root or '') .. 'base-look.txt'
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
    -- name, glow hex (sRGB), parent row, rank row, work (twice its tree's dearest research: PK, 13 Dec, "from 10m to 20m"),
    -- two materials.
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
    -- Plum and Rose (PK, 13 Dec; Rose in place of Rust, whose full glow looked like the Orange; a third left out,
    -- its card cell empty: it read as a darker Yellow on the Palbox) are free: no row, no tree, no work, no materials,
    -- and they glow at their own shade (C.srgb). They come after every researched colour, so a researched colour's mask
    -- bit and wire number are the 0.2.6 ones.
    C.COLORS = {
        {name = 'Red', hex = 'FF2A1A', parent = 'EmitFlame1_6', rank = 'EmitFlame1_6', work = 20000000, materials = {{'Ruby', 20}, {'PalAwakening_Material_Fire', 10}}},
        {name = 'Orange', hex = 'FF6A00', parent = 'EmitFlame4_4', rank = 'EmitFlame1_6', work = 20000000, materials = {{'PalAwakening_Material_Fire', 20}, {'Thermal_Core', 20}}},
        {name = 'Amber', hex = 'FFA200', parent = 'Deforest1_6', rank = 'Deforest1_6', work = 6000000, materials = {{'PalAwakening_Material_Ground', 20}, {'Wood_Ancient', 100}}},
        {name = 'Yellow', hex = 'FFE81A', parent = 'GenerateEnergy1_6', rank = 'GenerateEnergy1_6', work = 20000000, materials = {{'PalAwakening_Material_Electric', 20}, {'Bio_Battery', 30}}},
        {name = 'Lime', hex = 'A8FF1A', parent = 'Seeding2_6', rank = 'Seeding1_6', work = 6000000, materials = {{'PalAwakening_Material_Grass', 20}, {'PalItem_PlantSlime', 50}}},
        {name = 'Green', hex = '1AFF3A', parent = 'Seeding1_6', rank = 'Seeding1_6', work = 6000000, materials = {{'Eemerald', 10}, {'PalAwakening_Material_Grass', 10}}},
        {name = 'Mint', hex = '3AFFB0', parent = 'Deforest2_6', rank = 'Deforest1_6', work = 6000000, materials = {{'Wood_WorldTree', 100}, {'PalAwakening_Material_Grass', 10}}},
        {name = 'Sky', hex = '4AB8FF', parent = 'Cool1_6', rank = 'Cool1_6', work = 600000, materials = {{'PalAwakening_Material_Ice', 20}, {'Bio_Coolant', 30}}},
        {name = 'Ice', hex = 'C8F0FF', parent = 'Cool4_3', rank = 'Cool1_6', work = 600000, materials = {{'Quartz', 100}, {'PalAwakening_Material_Ice', 10}}},
        {name = 'Blue', hex = '2A5CFF', parent = 'Watering1_6', rank = 'Watering1_6', work = 6000000, materials = {{'Sapphire', 20}, {'PalAwakening_Material_Water', 10}}},
        {name = 'Indigo', hex = '5A3AFF', parent = 'Watering4_2', rank = 'Watering1_6', work = 6000000, materials = {{'PalAwakening_Material_Water', 20}, {'NightStone', 50}}},
        {name = 'Violet', hex = '9A4AFF', parent = 'Handcraft4_4', rank = 'Handcraft1_6', work = 20000000, materials = {{'NightStone', 100}, {'PalAwakening_Material_Dark', 10}}},
        {name = 'Purple', hex = 'C02AFF', parent = 'Handcraft1_6', rank = 'Handcraft1_6', work = 20000000, materials = {{'PalAwakening_Material_Dark', 20}, {'PalDarkParts', 50}}},
        {name = 'Magenta', hex = 'FF2AD8', parent = 'Medicine3_3', rank = 'Medicine1_6', work = 20000000, materials = {{'PalAwakening_Material_Dragon', 20}, {'PalItem_ToSell_03', 10}}},
        {name = 'Pink', hex = 'FF7AB8', parent = 'Medicine1_6', rank = 'Medicine1_6', work = 20000000, materials = {{'Poppy', 100}, {'PalAwakening_Material_Neutral', 10}}},
        {name = 'White', hex = 'FFFFFF', parent = 'Mining1_6', rank = 'Mining1_6', work = 6000000, materials = {{'Diamond', 10}, {'PalAwakening_Material_Neutral', 10}}},
        {name = 'Prism', hex = 'D8C8FF', parent = 'Mining4_3', rank = 'Mining1_6', work = 10000000, prism = true,
            materials = {{'RainbowCrystal', 200}, {'Diamond', 20}, {'AncientParts2', 10}, {'AncientParts3', 70}}},
        {name = 'Plum', hex = '9A5AA8', free = true},
        {name = 'Rose', hex = 'C85A7A', free = true},
    }
    C.MARK, C.OP, C.RECORD = MARK, OP, RECORD
    local COUNT = #C.COLORS
    -- The researched colours: 1..RESEARCHED, each with its lab row and its mask bit (index - 1); every free one after them.
    local RESEARCHED = 0
    for i, c in ipairs(C.COLORS) do
        if not c.free then
            assert(RESEARCHED == i - 1, 'a researched colour after a free one')
            RESEARCHED = i
        end
    end
    C.RESEARCHED = RESEARCHED
    function C.isFree(index) return index == 0 or (C.COLORS[index] ~= nil and C.COLORS[index].free == true) end
    -- The game's own look (probe keep, 12 Dec): the teal maps and the screen's tint.
    C.TEAL = {hex = '5AE8DC'}
    local GAME = {
        base = '/Game/Pal/Model/Other/PalBox/Material/T_PalBoxBase_E.T_PalBoxBase_E',
        screen = '/Game/Pal/Model/Other/PalBox/Material/T_PalBoxScreen_E.T_PalBoxScreen_E',
        sphere = '/Game/Pal/Model/Other/PalSphereLight/T_PalSphere_E.T_PalSphere_E',
        screenTint = {R = 0.09, G = 0.36, B = 0.35, A = 1},
        curtain = {R = 0, G = 0.65, B = 2.5, A = 1},
    }

    local util = E.util
    local read, int, u32, signed, guid = util.read, util.int, util.u32, util.signed, util.guid
    local once = util.newOnce()

    -- Colour values -----------------------------------------------------------------------------------
    function C.id(index) return 'GG_Color_' .. C.COLORS[index].name end
    function C.index(name)
        for i, c in ipairs(C.COLORS) do if c.name == name then return i end end
    end
    -- The glow colour as 0..1 sRGB, its brightest channel at 1. A free colour keeps its own shade: raised to full brightness,
    -- these soft colours glowed as Orange and Pink (test copy, 13 Dec); PK took the dim glow ("Okay! Rose!").
    function C.srgb(index)
        local c = index ~= 0 and C.COLORS[index]
        local hex = c and c.hex or C.TEAL.hex
        local r, g, b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
        if c and c.free then return {r, g, b} end
        local top = math.max(r, g, b)
        return {r / top, g / top, b / top}
    end
    -- The same colour in linear light, for material and widget colours (a free colour at its own shade).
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
        if z ~= RECORD or not x or not y or x < 0 or x > COUNT or y < 0 or y >= (1 << RESEARCHED) then return end
        return x, y
    end
    -- The teal and the free colours are open to every guild; a researched one needs its bit.
    function C.unlocked(mask, index)
        if C.isFree(index) then return true end
        return type(mask) == 'number' and index >= 1 and index <= RESEARCHED and (mask >> (index - 1)) & 1 == 1
    end
    -- A guild's researched colours from its lab's entries: a list of {id, work, required}. Researched colours only.
    function C.mask(entries)
        local byId = {}
        for i = 1, RESEARCHED do byId[C.id(i)] = i end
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
    -- Ascension requests just its Handiwork source. Keep the color bands at rank 8.
    local function addAssign(lab, project)
        local definitions=project and {project} or C.COLORS
        local targetRank=project and project.level or RANK
        local tables = {}
        for k, path in ipairs(ASSIGN) do
            tables[k] = E.objects.find(path)
            if not E.valid(tables[k]) then return nil, 'assign table ' .. path:match('[^.]+$') .. ' not loaded' end
        end
        local made, wrong = {}, {}
        for i = 1, project and 1 or RESEARCHED do
            local source
            local ok, err = pcall(function()
                local rank = lab:FindRow(definitions[i].rank)
                if not rank then error('no rank row ' .. definitions[i].rank) end
                source = plain(rank.AssignDefineId)
            end)
            if not ok then
                wrong[#wrong + 1] = tostring(err)
            elseif type(source) ~= 'string' or not source:match('^(.+)_%d+$') then
                wrong[#wrong + 1] = 'no define name on ' .. definitions[i].rank
            elseif made[source] == nil then
                local base = source:match('^(.+)_%d+$')
                local id = 'GG_' .. base .. '_' .. targetRank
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
                        wanted.WorkSuitabilityRank = targetRank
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
    -- Both research extensions share the same work bands and UE4SS enum fixup.
    C.lab = {data = LAB, text = LAB_TEXT, bands = addAssign, settle = settle}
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
        for i = 1, RESEARCHED do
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
        E.log('base colours: ' .. RESEARCHED .. ' colour research rows in the lab')
        return true
    end
    -- The rows' names and descriptions in the game's language; again when it changes.
    -- True once every colour row is in this machine's table: the lab's Lv.8 label follows this (src/lab_band.lua), together
    -- with what the guild's lab actually lists.
    function C.rowsIn() return rowsDone end
    -- Take the 17 colour rows out of the lab's table (the world about to load has "Colour research" Off). Called by main.lua from
    -- the map pre-hook only, never from a Blueprint hook, and no row wrapper is kept between calls: a wrapper is dead once its
    -- row is removed (UE4SS API notes) and RemoveRow, like FindRow, takes a Lua string, never an FName (JEU.md). The call's
    -- return value is not trusted: each row is read again with FindRow and must be nil. The work bands (GG_Lab_<tree>_8) and the
    -- NAME_/DESC_ text rows stay: only the colour rows name the bands, so without them they are inert. rowsIn() reads false
    -- afterwards, so a later world with the lock On adds the rows again (C.addRows). true when every row is gone (or the table is
    -- not loaded, so there is nothing of ours in it); false when one could not be taken out: said once, the colours are still
    -- free (serve and request follow the switch), only the lab keeps the researches until the game restarts.
    function C.removeRows()
        local lab = E.objects.find(LAB)
        if not E.valid(lab) then rowsDone = false; return true end
        local gone, wrong = 0, {}
        for i = 1, RESEARCHED do
            local id = C.id(i)
            local ok, err = pcall(function()
                if lab:FindRow(id) then lab:RemoveRow(id) end
                if lab:FindRow(id) then error('still there after RemoveRow') end
            end)
            if ok then gone = gone + 1 else wrong[#wrong + 1] = id .. ': ' .. tostring(err) end
        end
        if #wrong > 0 then
            once('remove rows', 'base colours: colour researches could not be taken out of the lab; restart the game to take them out')
            once('remove detail', 'base colours: ' .. wrong[1])
            if gone > 0 then rowsDone = false end   -- some rows are gone: the whole is not in any more, a later add completes it
            return false
        end
        if rowsDone then E.log('base colours: ' .. RESEARCHED .. ' colour research rows taken out of the lab (Colour research is Off)') end
        rowsDone = false
        return true
    end
    function C.writeTexts()
        local words = E.objects.find(LAB_TEXT)
        if not E.valid(words) then return end
        local t, culture = texts()
        if textsFor == culture then return end
        for i = 1, RESEARCHED do   -- a free colour has no research row, so no row text
            local key = C.COLORS[i].name:upper()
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
        local file = util.openState(E.fs, STATE)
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
        if not util.writeState(E.fs, STATE, lines) then return false end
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
    -- The switches (config.lua's, which the Mod Settings tab writes; E.worldOn is main.lua's; on a guest the server's switch is its records).
    local function worldOn(key)
        if E.worldOn then return E.worldOn(key) end
        return E.config[key] ~= false
    end
    local function enabled() return worldOn('baseColors') and not E.config.resetToVanilla end
    -- The colour lock off ("Colour research", the Mod Settings tab): every colour is free to pick. Asked each time, never kept.
    -- ALL is every researched colour's bit (the free ones carry none): the 0.2.6 "all researched" mask, unchanged.
    local ALL = (1 << RESEARCHED) - 1
    local function free() return not worldOn('colorResearch') end
    C.ALL = ALL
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
    -- The record of each base this machine owns: one per Palbox, kept by the shared board (src/preview.lua).
    local board = E.preview.board(RECORD)
    local boards = board.boards   -- base key -> {record, palbox}
    -- Make one base's record say {colour, mask}; created once, then moved in place.
    -- noCreate: from the request hook, where nothing is constructed (JEU.md); a missing record is left to the next serve.
    local function show(key, palbox, index, mask, noCreate) board.show(key, palbox, C.record(index, mask), noCreate) end
    local hide = board.hide
    C.boards = boards
    -- Every 5 s on the machine that owns bases (dedicated server, host, solo): each base's record is what it wears
    -- and what its guild has researched. A colour its guild no longer has (a row removed by hand) is still shown:
    -- the server only refuses new requests.
    function C.serve(own, palboxes)
        if not enabled() then
            for key in pairs(boards) do hide(key) end
            return
        end
        own = own or E.preview.ownBases()   -- the refresh's own lists when it passes them (main.lua)
        if next(own) == nil and next(boards) == nil then return end   -- a client owns no base
        palboxes = palboxes or E.preview.palboxes()
        local byGuild, masks = guilds(), {}
        local walked = {}   -- guild id -> its researches as the costs pass left them: the masks are read from these
        if E.colorCosts and next(own) ~= nil then   -- the guilds whose bases this machine owns: costs raised, finished kept
            local mine = {}
            for _, entry in pairs(own) do if entry.guild and byGuild[entry.guild] then mine[entry.guild] = byGuild[entry.guild] end end
            E.guard('colour costs', function() walked = E.colorCosts.pass(mine) or {} end)
        end
        local isFree = free()   -- no lock: every guild's mask is every colour
        local seen = {}
        for key, entry in pairs(own) do
            local palbox = palboxes[key]
            if E.valid(palbox) and read(function() return palbox.bReplicates end) then
                local gid = entry.guild
                if gid and masks[gid] == nil then
                    local list = walked[gid]
                    masks[gid] = isFree and ALL or list and C.mask(list) or byGuild[gid] and C.guildMask(byGuild[gid]) or 0
                end
                seen[key] = true
                E.guard('base colour record', function() show(key, palbox, C.colorOf(key), masks[gid] or (isFree and ALL or 0)) end)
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
        for k, entry in pairs(E.preview.ownBases()) do
            if entry.fingerprint == d.fingerprint and entry.guild == guildId then
                key, matches = k, matches + 1
            end
        end
        if matches ~= 1 then
            E.log('base colours: a request from guild ' .. guildId .. ' was refused: ' .. (matches == 0 and 'not a base of this guild' or 'several bases match'))
            return false
        end
        local mask = free() and ALL or C.guildMask(guild)
        if not C.unlocked(mask, d.index) then
            E.log('base colours: guild ' .. guildId .. ' asked for ' .. C.COLORS[d.index].name .. ', not researched; refused')
            return false
        end
        local ok, changed = C.set(key, d.index)
        if not ok then return false end
        if changed then
            local palbox = E.preview.palboxes()[key]
            if E.valid(palbox) then E.guard('base colour record', function() show(key, palbox, d.index, mask, true) end) end
            E.log('base colours: base ' .. key .. ' now wears ' .. (d.index == 0 and 'the game\'s teal' or C.COLORS[d.index].name))
        end
        return true
    end

    -- Every machine but a dedicated server: paint ------------------------------------------------------
    local RENDER = '/Script/Engine.Default__KismetRenderingLibrary'
    local textures = {}   -- name -> {object, path}
    local function have(name) return E.preview.held(textures[name]) end
    local function keep(name, object)
        textures[name] = E.preview.keep(object) or textures[name]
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
    -- collected by the engine; its handle then reads stale and the colour is made again. allow: asked before the making
    -- (a first sight's step, C.paint); while it says no, nothing is made and the second value is true (wait).
    function C.texture(map, index, context, allow)
        if index == 0 then return E.objects.find(GAME[map]) end
        local name = map .. '-' .. index
        local t = have(name)
        if t then return t end
        if allow and not allow() then return nil, true end
        local path = E.root .. 'assets/colors/prism-' .. map .. '.jpg'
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
        local lib = E.objects.find(RENDER)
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
    -- At 'base ready' (main.lua), under the loading screen: the rendering library and the game's three teal maps, looked
    -- up by name (src/objects.lua keeps them while they read the same), so a Palbox's first sight finds them in hand.
    function C.prewarm()
        if E.runtime.dedicatedServer() ~= false or not enabled() then return end
        E.objects.find(RENDER)
        for _, map in ipairs({'screen', 'base', 'sphere'}) do E.objects.find(GAME[map]) end
    end
    -- One Palbox in one colour. The live materials are the game's own dynamic instances (probe, 12 Dec); a material
    -- that is not dynamic (not seen) is left alone. budget: its first sight (main.lua's 1 s pass, src/util.lua): each map
    -- to make is one step, set as soon as it is in; the teal's maps are the game's, set at once. Returns the materials'
    -- names, and true while a map waits for its step.
    function C.paint(palbox, index, budget, name)
        local m, names = materialsOf(palbox)
        local emissive = FName('Emissive Texture')
        local allow = budget and function() return budget.take('colour', name) end
        local waits = false
        for _, map in ipairs({'screen', 'base', 'sphere'}) do
            if dynamic(m[map]) then
                local t, wait = C.texture(map, index, palbox, allow)
                if E.valid(t) then m[map]:SetTextureParameterValue(emissive, t) end
                waits = waits or wait == true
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
        return names, waits
    end
    local colorsByActor = {}
    -- The colour a Palbox wears, as last read (for GG's own effects): nil when none or the game's teal.
    function C.tint(actor)
        local name = E.valid(actor) and read(function() return actor:GetFullName() end)
        local index = name and colorsByActor[name]
        if index and index > 0 then return index end
    end
    -- walk: the second's one walk of the Palboxes (E.preview.walk), shared with the dock and glyph passes.
    -- budget: the pass's first-sight steps (src/util.lua), shared with them; a Palbox painted before (p.index) is painted
    -- at once, as before.
    function C.paintPass(walk, budget)
        if E.runtime.dedicatedServer() ~= false or not walk then return end   -- a dedicated server, or not known yet: wait
        -- the world's switch and this player's own: either one off, every Palbox is the game's teal on this machine
        local shown = worldOn('baseColors') and E.config.showBaseColors ~= false
        for _, box in ipairs(walk) do
            local palbox, name = box.palbox, box.name
            painted[name] = painted[name] or {}
            local p = painted[name]
            local component, _, path = E.preview.recordOf(box, RECORD)
            p.record, p.recordPath = component, path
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
                    local waits
                    p.names, waits = C.paint(palbox, index, p.index == nil and budget or nil, name)
                    if waits then return end   -- a map waits for its step: painted again next second, said once done
                    if p.index ~= index then
                        E.log('base colours: a Palbox now wears ' .. (index == 0 and 'the game\'s teal' or C.COLORS[index].name))
                    end
                    p.index = index
                end)
            end
        end
        for name in pairs(painted) do
            if not walk.live[name] then painted[name], colorsByActor[name] = nil, nil end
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
