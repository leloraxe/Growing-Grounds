-- Base glyph (PK, 2026-12-12, "Yes, build it"): a flat picture turning slowly 25 m over a base's Palbox, tinted with the base's
-- colour. A guild earns glyphs by deeds (a second player or base, a tower boss, a solo arena rank, and since 13 Dec 2026 eighteen more,
-- G.readDeeds); five are free (camp, star, leaf, heart, bolt). Each base picks one in the colour card, or none. Seen in the test copy (12 Dec, "Way better"): a two-sided quad drawn with the engine's widget material.
--  * Server: what each base shows, and what each guild has earned, in base-glyph.txt (never in the save). A player asks through
--    the game's RequestRepair_ToServer (op 0x22, routed by src/stand.lua's one hook); the server answers on two hidden
--    replicated components of the base's Palbox (G.bandRecord, G.record): RelativeLocation {X = shape + 64 * look, Y = the
--    earned mask's 24 low bits, Z = BAND + the mask's bits from 24 up}, room for 40 shapes; and beside it the 0.2.6 record
--    {X = shape + 32 * look, Y = the mask's 16 low bits, Z = RECORD}, where a shape past 16 is sent as 0 and the look without
--    its opacity (G.legacyCode), so a 0.2.6 client still draws glyphs 1..16, solid.
--  * Every machine but a dedicated server: draws one actor per Palbox that carries a record with a shape above 0, from the
--    band record, or from the 0.2.6 record when there is none (a 0.2.6 server).
-- Their own records and their own file, so the colours' (13 000 001) and the dock sphere's (13 000 002) are not touched, and
-- an older build never reads the band (tests/test_glyph.lua).
--  * The look of each glyph is the BASE's (PK, 2026-12-12: "those settings needs to be part of the palbox ... i want players to
--    modify it and other players see their menacing base"): size, height, brightness, face-you and (PK, 13 Dec 2026: "Add a
--    transparence slider") opacity, set in the colour card
--    (src/color_ui.lua) by the base's guild and carried by the same records (X = shape + 64 or 32 * look, see G.lookCode), so every
--    machine draws the base as its guild chose. A request of op 0x23 sets the look and keeps the shape; 0x22 sets the shape
--    and keeps the look. A record without a look reads as the default look (16 m, 35 m, 100 %, facing the player, 60 % opacity).
--    Face-you is the engine's own MaterialBillboardComponent (no Lua per frame, JEU.md); where it cannot be made the glyph keeps
--    its slow turn and says so once. A size or face change rebuilds the actor; height, brightness and opacity change it in place.
--  * Close up, a glyph fades (PK, 2026-12-13): by this machine's camera, on this machine only (G.alpha, G.fadePass). The fade
--    and the base's opacity multiply into the tint's alpha; the brightness stays the tint's colour.
--  * Each player's two switches (config.lua showBaseGlyphs, Settings > Mod Settings) only decide whether THIS machine draws
--    glyphs: they never stop it serving records. The world's switches (World Settings, src/settings.lua; config.lua is the
--    value of a world with none saved) are baseGlyphs and baseColors: glyphs need both.
return function(E)
    local G = {}
    local WIRE = E.preview.wire   -- every op and record Z of GG, in src/preview.lua
    local MARK, OP, LOOK_OP = WIRE.MARK, WIRE.glyph.op, WIRE.glyph.lookOp   -- 0x22 asks for a shape, 0x23 for the look
    local RECORD = WIRE.glyph.z    -- the 0.2.6 record: no decoder of an older build but 0.2.6's glyph reads this Z
    local BAND, BAND_TOP = WIRE.glyph.band, WIRE.glyph.bandTop   -- the record for more shapes: no decoder of 0.2.6 reads these
    local STATE = (E.root or '') .. 'base-glyph.txt'
    local clock = E.clock or os.time

    -- The glyphs. The order is sent over the network as X and written in no file (the file keeps the id): append only once released.
    local LIST = {
        {id = 'camp', deed = 'free'},
        {id = 'guild', game = 'T_prt_option_symbol', fit = 0.77, deed = 'guild'},
        {id = 'tower_grass', game = 'T_prt_bossbattle_symbol_0', fit = 0.77, deed = 'tower', key = 'GrassBoss'},
        {id = 'tower_forest', game = 'T_prt_bossbattle_symbol_1', fit = 0.77, deed = 'tower', key = 'ForestBoss'},
        {id = 'tower_desert', game = 'T_prt_bossbattle_symbol_2', fit = 0.77, deed = 'tower', key = 'DesertBoss'},
        {id = 'tower_electric', game = 'T_prt_bossbattle_symbol_3', fit = 0.77, deed = 'tower', key = 'ElectricBoss'},
        {id = 'tower_snow', game = 'T_prt_bossbattle_symbol_4', fit = 0.77, deed = 'tower', key = 'SnowBoss'},
        {id = 'tower_sakurajima', game = 'T_prt_bossbattle_symbol_5', fit = 0.77, deed = 'tower', key = 'SakurajimaBoss'},
        {id = 'tower_viking', game = 'T_prt_bossbattle_symbol_6', fit = 0.77, deed = 'tower', key = 'VikingBoss'},
        {id = 'arena_bronze', deed = 'arena', rank = 0, name = 'bronze'},
        {id = 'arena_silver', deed = 'arena', rank = 1, name = 'silver'},
        {id = 'arena_gold', deed = 'arena', rank = 2, name = 'gold'},
        {id = 'arena_platinum', deed = 'arena', rank = 3, name = 'platinum'},
        {id = 'arena_diamond', deed = 'arena', rank = 4, name = 'diamond'},
        {id = 'arena_master', deed = 'arena', rank = 5, name = 'master'},
        {id = 'arena_legend', deed = 'arena', rank = 6, name = 'legend'},
        -- 0.2.7 (PK, 13 Dec 2026): 18 more earned by a deed each, read where the bases are; star, leaf, heart, bolt free like the
        -- camp. A record deed: a map of the player's RecordData whose item opens it (value true, or a count of 1 and more for
        -- count), by its key's lowercase text: exact (key), containing (contains), one of (keys), or any key.
        {id = 'swords', deed = 'record', map = 'FindAreaFlag', contains = 'arena'},
        {id = 'wreath', deed = 'tower', key = 'WorldTreeBoss'},
        {id = 'skull', game = 'SkillIcon/T_icon_skill_pal_PoisonMaster', fit = 0.82, deed = 'record', map = 'RaidBossDefeatCount', count = true},
        {id = 'shield', game = 'SkillIcon/T_icon_skill_pal_ResistExplosion', fit = 0.82, deed = 'raided'},
        {id = 'claws', game = 'SkillIcon/T_icon_skill_pal_AttackCombat', fit = 0.82, deed = 'carry', item = 'PredatorCrystal'},
        {id = 'strike', game = 'SkillIcon/T_icon_skill_pal_001', fit = 0.82, deed = 'record', map = 'NormalBossDefeatFlag'},
        {id = 'swirl', game = 'SkillIcon/T_icon_skill_pal_AllDifferentElement', fit = 0.82, deed = 'record', map = 'FindAreaFlag', contains = 'undergroundcave'},
        {id = 'chest', game = 'SkillIcon/T_icon_skill_pal_Picking', fit = 0.82, deed = 'record', map = 'ItemPickupObtainForInstanceFlag'},
        {id = 'keyhole', deed = 'record', map = 'NormalBossDefeatFlag', keys = 'chained'},
        {id = 'nest', game = 'SkillIcon/T_icon_skill_pal_GetEgg', fit = 0.82, deed = 'building', build = 'BreedFarm'},
        {id = 'wheat', game = 'SkillIcon/T_icon_skill_pal_Harvest', fit = 0.82, deed = 'building', build = 'FarmBlockV2_wheet'},
        {id = 'revive', game = 'SkillIcon/T_icon_skill_pal_Revive', fit = 0.82, deed = 'carry', item = 'PalRevive'},
        {id = 'handshake', game = 'SkillIcon/T_icon_skill_pal_002', fit = 0.82, deed = 'record', map = 'NpcItemTradeFlag'},
        {id = 'moon_eye', game = 'SkillIcon/T_icon_skill_pal_NightVision', fit = 0.82, deed = 'record', map = 'NormalBossDefeatFlag', keys = 'night'},
        {id = 'beam_star', game = 'SkillIcon/T_icon_skill_pal_WeaponMaster_Laser', fit = 0.82, deed = 'record', map = 'RelicObtainForInstanceFlag_SphereHoming'},
        {id = 'snowflake', deed = 'record', map = 'FindAreaFlag', contains = 'frost'},
        {id = 'star', deed = 'free'},
        {id = 'bulb', deed = 'research'},
        {id = 'feather', deed = 'record', map = 'RelicObtainForInstanceFlag_GliderSpeed'},
        {id = 'leaf', deed = 'free'},
        {id = 'heart', deed = 'free'},
        {id = 'bolt', deed = 'free'},
    }
    -- The alphas a keyed deed names: NormalBossDefeatFlag keys, lowercased. Chained: the 18 ImprisonmentBoss spawners of
    -- DT_PalWildSpawner (Reprisal/.local/alpha-study-20261205/tables); night: the two alphas that come out only at night.
    local KEYS = {chained = {}, night = {}}
    for _, k in ipairs({'5_2_island_iceblock_FBOSS_1', '81_1_forest_FBOSS_1', '81_1_forest_FBOSS_2', '81_1_forest_FBOSS_3',
        '81_1_forest_FBOSS_4', '81_1_forest_FBOSS_5', '81_1_grass_FBOSS_6', '81_1_grass_FBOSS_9', '81_1_grass_FBOSS_10',
        '81_1_grass_FBOSS_15', '81_1_grass_FBOSS_20', '81_1_grass_FBOSS_28', '81_1_grass_FBOSS_FlameBuffalo', '81_5_Yamijima_FBOSS_8',
        '81_5_Yamijima_FBOSS_9', '81_5_Yamijima_FBOSS_11', '81_5_Yamijima_FBOSS_16', 'skyisland_8_09_D_forest_FBOSS_2'}) do
        KEYS.chained[k:lower()] = true
    end
    for _, k in ipairs({'sakura_purple_D_LilyQueen_Dark', 'yamijima_plateau_pink_G_BOSS_2'}) do KEYS.night[k:lower()] = true end
    local COUNT = #LIST
    local SHAPE, FREE = {}, 0
    -- The record maps, each read once a pass for the shapes it opens: {name, shapes, named (a key's text decides)}.
    local MAPS, MAP = {}, {}
    for i, s in ipairs(LIST) do
        SHAPE[s.id] = i
        if s.deed == 'free' then FREE = FREE | (1 << (i - 1)) end
        if s.deed == 'tower' then s.map, s.exact = 'TowerBossDefeatFlag', 'boss_battle_name_' .. s.key:lower() end
        if type(s.keys) == 'string' then s.keys = KEYS[s.keys] end
        if s.map then
            if not MAP[s.map] then MAP[s.map] = {name = s.map, shapes = {}}; MAPS[#MAPS + 1] = MAP[s.map] end
            local m = MAP[s.map]
            m.shapes[#m.shapes + 1] = i
            if s.exact or s.contains or s.keys then m.named = true end
        end
    end
    G.FREE = FREE
    G.LEGACY_SHAPES = 16   -- the shapes a 0.2.6 server serves (its record, below)
    G.LIST, G.RECORD, G.BAND, G.MARK, G.OP, G.LOOK_OP = LIST, RECORD, BAND, MARK, OP, LOOK_OP

    -- The drawing, as proven in the test copy (12 Dec).
    local SPIN, BRIGHT = 20, 1.6
    local WIDGET = '/Engine/EngineMaterials/Widget3DPassThrough_Translucent.Widget3DPassThrough_Translucent'
    local ACTOR = '/Script/Engine.StaticMeshActor'
    local MESH = '/Script/ProceduralMeshComponent.ProceduralMeshComponent'
    local SPINNER = '/Script/Engine.RotatingMovementComponent'
    local BILLBOARD = '/Script/Engine.MaterialBillboardComponent'   -- faces the camera by itself, on the render side
    local RENDER = '/Script/Engine.Default__KismetRenderingLibrary'
    local STATICS = '/Script/Engine.Default__GameplayStatics'   -- the local camera, for the close-range fade
    local PALBOX = 'BP_BuildObject_PalBoxV2_C'
    -- Close-range fade (PK, 2026-12-13: "I'd make it fade yes", a fade rather than a shrink): a landmark from afar, it fades as
    -- this machine's camera nears it, so it does not fill the screen when you fly through it or stand under a low one. By the
    -- camera's distance to the glyph's centre in glyph widths: full at FADE_FAR widths and beyond, FADE_FLOOR at FADE_NEAR and
    -- closer, a straight line between, in steps of 1/FADE_STEPS (the material is written only when the step changes).
    local FADE_NEAR, FADE_FAR, FADE_FLOOR, FADE_STEPS = 1, 2.5, 0.25, 20
    local ARENA_LOG = 'base glyph: arena record key \'%s\' = %s'
    local KEY_LOG = 'base glyph: %s record key \'%s\' is true and names no glyph (the first such key; the others are not logged)'
    local COLOR_PREFIX = 'GG_Color_'   -- GG's colour research (src/colors.lua C.id): not a deed of the lab
    -- The costly deed reads (review, 13 Dec): a lab walked whole and finding nothing rests LAB_REST seconds. The map objects are
    -- not walked here: structure_health.lua hands them over (G.visitModel).
    local LAB_REST = 60
    local labRest = {}   -- guild key -> clock time its lab may be walked again

    local util = E.util
    local read, int, u32, signed, guid = util.read, util.int, util.u32, util.signed, util.guid
    local once = util.newOnce()
    -- A world's switch (World Settings; E.worldOn is main.lua's: the world's line, else config.lua's; on a guest config.lua's only, the server's switch being its records).
    local function worldOn(key)
        if E.worldOn then return E.worldOn(key) end
        return E.config[key] ~= false
    end
    local function enabled()
        return worldOn('baseGlyphs') and worldOn('baseColors') and not E.config.resetToVanilla
    end
    G.enabled = enabled
    function G.path(id) return E.root .. 'assets/glyphs/' .. id .. '.png' end
    -- The small copy the base colour card shows (tools/make_card_glyphs.sh): 128 px, the same picture.
    function G.cardPath(id) return E.root .. 'assets/glyphs/card/' .. id .. '.png' end
    -- A glyph whose picture the game already has, white with alpha (its `game` field, under /Game/Pal/Texture/UI/InGame/;
    -- PK, 16 Dec 2026: use what Palworld exposes instead of shipping copies): the world glyph, the card and the map badge
    -- all draw that texture, loaded with LoadAsset. GG's own processed copies of these 20 (white fill, soft glow) are in
    -- git at 99de0df (assets/glyphs and assets/glyphs/card), no longer shipped. GG's pictures leave a margin (the drawing
    -- spans about 0.73 of the square); the game's fill theirs to the edge, so each is drawn at its `fit` of the square,
    -- the share that gives it the size its GG copy had, within 3 % (PK, 16 Dec: "match them"): 0.77 for the guild knot and
    -- the crests, 0.82 for the skill icons, one share a family so a change within it swaps the picture on the same actor.
    -- G.fit: that share, 1 for the others.
    local GAME_ROOT = '/Game/Pal/Texture/UI/InGame/'
    local gameOf = {}
    for _, g in ipairs(LIST) do
        if g.game then
            local name = g.game:match('([^/]+)$')
            gameOf[g.id] = GAME_ROOT .. g.game .. '.' .. name
        end
    end
    function G.gamePath(id) return gameOf[id] end
    function G.fit(shape) return (int(shape) and LIST[shape] and LIST[shape].fit) or 1 end

    -- The look of a base's glyph: metres across, metres from the Palbox to its centre, percent of the approved brightness, and
    -- whether it faces the player. The steps are the card's sliders (jumps, not a smooth line; PK, 2026-12-12). Size: bigger by
    -- default, a higher floor and a higher top (PK, 2026-12-13); Height: higher by default and a higher top, same floor (PK,
    -- 2026-12-13, after his first try in game). Still eight steps each, so a look's number keeps its form. The file keeps
    -- metres: a base saved under the old steps (6 or 8 m, 30 or 40 m up) comes back on the nearest new one.
    -- Opacity (PK, 13 Dec 2026: "Add a transparence slider"): percent of solid, multiplied into the glyph's alpha with the
    -- close-range fade. 60 is the default (PK, 15 Dec 2026: "opacity should be at maybe 60% by default [...] opacity at 100% is
    -- ugly but ultimately its a players choces"); before the slider a glyph was drawn solid.
    G.STEPS = {
        size = {10, 12, 14, 16, 18, 20, 25, 30},
        height = {10, 15, 20, 25, 35, 45, 60, 80},
        brightness = {20, 40, 60, 80, 100, 120},    -- no Off: the glyph grid's Off already hides a base's glyph
        opacity = {20, 40, 60, 80, 100},            -- no 0, for the same reason
    }
    G.DEFAULT = {size = 16, height = 35, brightness = 100, face = true, opacity = 60}
    local FIELDS = {'size', 'height', 'brightness'}
    -- One number for the whole look, in the record's X above the shape and in op 0x23's C. Mixed radix: a slider's digit is 0
    -- for "the default" and 1..n for its step, the face's is 0 default, 1 on, 2 off. So an old record (no look: 0) reads as
    -- the default look, and a default that changes one day moves the bases that never chose. The opacity's digit came last
    -- (0.2.7), above the face: a number under LEGACY_LOOKS is a 0.2.6 look (opacity digit 0: the default opacity; a 0.2.6
    -- build draws every glyph solid), and a look's number modulo LEGACY_LOOKS is the same look without its opacity, which a
    -- 0.2.6 build reads.
    local RADIX = {size = #G.STEPS.size + 1, height = #G.STEPS.height + 1, brightness = #G.STEPS.brightness + 1,
        opacity = #G.STEPS.opacity + 1}
    local LEGACY_LOOKS = RADIX.size * RADIX.height * RADIX.brightness * 3   -- 1701: every look of 0.2.6 (op 0x23 there refuses more)
    local LOOKS = LEGACY_LOOKS * RADIX.opacity                               -- 10 206 looks
    -- The two records (PK, 13 Dec 2026). Every number stays under 2^24, so the engine's floats keep it whole.
    local LEGACY_SHAPES, LEGACY_X, LEGACY_MASK = G.LEGACY_SHAPES, 32, 0xFFFF   -- 0.2.6: X = shape + 32 * look, Y = the mask's 16 low bits
    local BAND_X, LOW_BITS = 64, 24                               -- X = shape + 64 * look (shapes 0..63), Y = 24 low bits, Z = BAND + the rest
    local LOW_MASK = (1 << LOW_BITS) - 1
    assert(COUNT < BAND_X and BAND_X * LOOKS < 2 ^ 24 and BAND + (((1 << COUNT) - 1) >> LOW_BITS) <= BAND_TOP and BAND_TOP < 2 ^ 24,
        'the glyph list fits the band record, every number under 2^24')
    G.LOOKS, G.LEGACY_LOOKS = LOOKS, LEGACY_LOOKS
    -- The 0-based place of a value in its steps: the nearest step (a tie goes to the lower), the default's place for anything
    -- that is not a number.
    function G.stepIndex(key, v)
        local steps = G.STEPS[key]
        if type(v) == 'number' and v == v then
            v = math.max(steps[1], math.min(steps[#steps], v))
            local at, best
            for i, s in ipairs(steps) do
                local d = math.abs(s - v)
                if not best or d < best then at, best = i, d end
            end
            return at - 1
        end
        for i, s in ipairs(steps) do if s == G.DEFAULT[key] then return i - 1 end end
    end
    function G.step(key, v) return G.STEPS[key][G.stepIndex(key, v) + 1] end
    function G.defaultLook()
        return {size = G.DEFAULT.size, height = G.DEFAULT.height, brightness = G.DEFAULT.brightness, face = G.DEFAULT.face,
            opacity = G.DEFAULT.opacity}
    end
    -- The number of a look {size, height, brightness, face, opacity}: each value on its nearest step; a field that is not there
    -- (nil) is the default (digit 0). Never fails: a look is always on the steps.
    function G.lookCode(look)
        look = type(look) == 'table' and look or {}
        local code, scale = 0, 1
        for _, key in ipairs(FIELDS) do
            local digit = look[key] ~= nil and G.stepIndex(key, look[key]) + 1 or 0
            code = code + digit * scale
            scale = scale * RADIX[key]
        end
        local face = look.face == nil and 0 or (look.face == true and 1 or 2)
        local opacity = look.opacity ~= nil and G.stepIndex('opacity', look.opacity) + 1 or 0
        return code + face * scale + opacity * LEGACY_LOOKS
    end
    -- The same look as a 0.2.6 build numbers it: without its opacity (that build draws it solid).
    function G.legacyCode(code) return code % LEGACY_LOOKS end
    -- The look a number says, every field filled; nil for a number that is no look.
    function G.readLook(code)
        code = int(code)
        if not code or code < 0 or code >= LOOKS then return end
        local look = G.defaultLook()
        for _, key in ipairs(FIELDS) do
            local digit = code % RADIX[key]
            code = code // RADIX[key]
            if digit > 0 then look[key] = G.STEPS[key][digit] end
        end
        local face = code % 3
        if face == 1 then look.face = true elseif face == 2 then look.face = false end
        local opacity = code // 3
        if opacity > 0 then look.opacity = G.STEPS.opacity[opacity] end
        return look
    end
    function G.sameLook(a, b)
        return a.size == b.size and a.height == b.height and a.brightness == b.brightness and a.face == b.face
            and a.opacity == b.opacity
    end
    -- The look in the game's centimetres, as drawn. The glyph's bottom edge never comes under 6 m above the Palbox.
    function G.metrics(look)
        return {size = look.size * 100, height = math.max(look.height, look.size / 2 + 6) * 100,
            brightness = look.brightness, face = look.face == true, opacity = look.opacity or G.DEFAULT.opacity}
    end

    -- The record and the requests ---------------------------------------------------------------------
    -- look: the number of G.lookCode (0 or none: the default look).
    -- The 0.2.6 record, still written beside the band one so a 0.2.6 client draws glyphs 1..16: a later shape is sent as no
    -- glyph, the mask as its 16 low bits, the look without its opacity (a 0.2.6 client draws it solid).
    function G.record(shape, mask, look)
        return {X = (shape <= LEGACY_SHAPES and shape or 0) + LEGACY_X * G.legacyCode(look or 0), Y = mask & LEGACY_MASK, Z = RECORD}
    end
    -- The band record: any shape under 64 and a mask of up to 40 bits (the 24 low ones in Y, the rest in Z above BAND).
    function G.bandRecord(shape, mask, look)
        return {X = shape + BAND_X * (look or 0), Y = mask & LOW_MASK, Z = BAND + (mask >> LOW_BITS)}
    end
    local function whole(at)
        if type(at) ~= 'table' and type(at) ~= 'userdata' then return end
        return int(read(function() return at.X end)), int(read(function() return at.Y end)), int(read(function() return at.Z end))
    end
    -- shape, mask, look (a table, every field filled) from a 0.2.6 record; nil for any other location (any other Z, a
    -- fraction, a shape past 16, a mask of 16 bits or more, a look out of range: a 0.2.6 look, no opacity). X = shape alone,
    -- as the first glyph build wrote it, is the default look.
    function G.readLegacy(at)
        local x, y, z = whole(at)
        if z ~= RECORD or not x or not y or x < 0 or y < 0 or y > LEGACY_MASK or x // LEGACY_X >= LEGACY_LOOKS then return end
        local shape, look = x % LEGACY_X, G.readLook(x // LEGACY_X)
        if shape > LEGACY_SHAPES or not look then return end
        return shape, y, look
    end
    -- The same from a band record: nil for a Z outside the band, a fraction, Y of 2^24 or more, a shape past count (the
    -- list's length unless given), a mask bit past it, a look out of range.
    function G.readBand(at, count)
        count = count or COUNT
        local x, y, z = whole(at)
        if not (x and y and z) or z < BAND or z > BAND_TOP or x < 0 or y < 0 or y > LOW_MASK then return end
        local shape, look = x % BAND_X, G.readLook(x // BAND_X)
        local mask = y | ((z - BAND) << LOW_BITS)
        if shape > count or not look or mask >= (1 << count) then return end
        return shape, mask, look
    end
    -- Either record, by its Z.
    function G.readRecord(at, count)
        local shape, mask, look = G.readBand(at, count)
        if shape then return shape, mask, look end
        return G.readLegacy(at)
    end
    -- Shape 0 (no glyph) is always free; shape n needs bit n - 1 of the mask.
    function G.unlocked(mask, shape)
        if shape == 0 then return true end
        return type(mask) == 'number' and shape >= 1 and shape <= COUNT and (mask >> (shape - 1)) & 1 == 1
    end
    function G.encode(fingerprint, shape)
        assert(int(shape) and shape >= 0 and shape <= COUNT, 'glyph 0..' .. COUNT)
        return {A = MARK + OP, B = signed(fingerprint), C = shape, D = 0}
    end
    -- Op 0x23: the look of a base, as G.lookCode numbers it (the whole look in one message).
    function G.encodeLook(fingerprint, look)
        assert(int(look) and look >= 0 and look < LOOKS, 'look 0..' .. (LOOKS - 1))
        return {A = MARK + LOOK_OP, B = signed(fingerprint), C = look, D = 0}
    end
    -- {op, fingerprint, shape} for 0x22, {op, fingerprint, look} for 0x23; nil for anything not a glyph request; nil plus a word
    -- for a bad one.
    function G.decode(g)
        local a = u32(read(function() return g.A end))
        local op = a == MARK + OP and OP or a == MARK + LOOK_OP and LOOK_OP
        if not op then return end
        local b, c, d = u32(read(function() return g.B end)), u32(read(function() return g.C end)), u32(read(function() return g.D end))
        if not (b and c and d) then return nil, 'unreadable' end
        if d ~= 0 then return nil, 'out of range' end
        if op == LOOK_OP then
            if c >= LOOKS then return nil, 'out of range' end
            return {op = op, fingerprint = b, look = c}
        end
        if c > COUNT then return nil, 'out of range' end
        return {op = op, fingerprint = b, shape = c}
    end

    -- Server state ----------------------------------------------------------------------------------------
    -- base key -> shape; base key -> look number (G.lookCode, never 0); guild key -> {shape = true}. A base with no glyph and the
    -- default look is in none of them. The file writes a look as its values (12.25.100.1: metres across, metres up, percent,
    -- faces the player; then .60, the opacity in percent, only when the base chose one) so it does not depend on the order of
    -- the steps; a line without one is the default look, a look of four values has the default opacity. A base that never
    -- chose an opacity keeps four values, so a 0.2.6 build, which skips a line of five, still reads it, and a default that
    -- changes moves it (PK, 15 Dec 2026: solid to 60 %); a chosen one, solid included, is written and kept.
    local chosen, looks, unlocks, dirty = {}, {}, {}, false
    G.chosen = chosen
    local function lookText(code)
        local look = G.readLook(code)
        local text = string.format('%d.%d.%d.%d', look.size, look.height, look.brightness, look.face and 1 or 0)
        if code >= LEGACY_LOOKS then text = text .. '.' .. look.opacity end
        return text
    end
    local function lookFromText(text)
        local size, height, brightness, face, opacity = text:match('^(%d+)%.(%d+)%.(%d+)%.([01])%.(%d+)$')
        if not size then size, height, brightness, face = text:match('^(%d+)%.(%d+)%.(%d+)%.([01])$') end
        if not size then return end
        local code = G.lookCode({size = tonumber(size), height = tonumber(height), brightness = tonumber(brightness), face = face == '1',
            opacity = opacity and tonumber(opacity) or nil})
        return code ~= 0 and code or nil
    end
    function G.load()
        local file = util.openState(E.fs, STATE)
        if not file then return end
        for line in file:lines() do
            -- "glyph <base> <id>" (no look: the default one) or "glyph <base> <id> <look>" (four values, or five with the
            -- opacity); anything else is skipped
            local key, id, look = line:match('^glyph ([%-%d:]+) ([%w_]+) (%d+%.%d+%.%d+%.[01]%.%d+)$')
            if not key then key, id, look = line:match('^glyph ([%-%d:]+) ([%w_]+) (%d+%.%d+%.%d+%.[01])$') end
            if not key then key, id = line:match('^glyph ([%-%d:]+) ([%w_]+)$') end
            if key and (SHAPE[id] or id == 'off') then
                if SHAPE[id] then chosen[key] = SHAPE[id] end
                looks[key] = look and lookFromText(look) or nil
            end
            key, id = line:match('^unlock ([%-%d:]+) ([%w_]+)$')
            if key and SHAPE[id] then
                unlocks[key] = unlocks[key] or {}
                unlocks[key][SHAPE[id]] = true
            end
        end
        file:close()
    end
    -- The ids are written, not their places in the list, so the file does not depend on the table's order.
    function G.save()
        if not dirty then return true end
        local lines = {'; Growing Grounds: base glyphs (the pick and the look of each base, the glyphs each guild has earned). Keep while the mod runs.'}
        local keys, seen = {}, {}
        for _, list in ipairs({chosen, looks}) do
            for key in pairs(list) do
                if not seen[key] then seen[key] = true; keys[#keys + 1] = key end
            end
        end
        table.sort(keys)
        for _, key in ipairs(keys) do
            -- a base set to Off that kept a look is "off": the look waits for its next glyph
            local line = 'glyph ' .. key .. ' ' .. (chosen[key] and LIST[chosen[key]].id or 'off')
            if looks[key] then line = line .. ' ' .. lookText(looks[key]) end
            lines[#lines + 1] = line
        end
        keys = {}
        for key in pairs(unlocks) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do
            for shape = 2, COUNT do
                if unlocks[key][shape] and LIST[shape].deed ~= 'free' then lines[#lines + 1] = 'unlock ' .. key .. ' ' .. LIST[shape].id end
            end
        end
        if not util.writeState(E.fs, STATE, lines) then return false end
        dirty = false
        return true
    end
    function G.shapeOf(key) return chosen[key] or 0 end
    -- The look number of a base (0: the default look).
    function G.lookOf(key) return looks[key] or 0 end
    -- true, changed; false when it could not be kept (nothing changed then).
    function G.set(key, shape)
        local prior = chosen[key]
        local value = shape ~= 0 and shape or nil
        if prior == value then return true, false end
        chosen[key] = value
        dirty = true
        if G.save() then return true, true end
        chosen[key] = prior
        return false
    end
    -- The same for the look (a number of G.lookCode); the shape is not touched.
    function G.setLook(key, look)
        local prior = looks[key]
        local value = look ~= 0 and look or nil
        if prior == value then return true, false end
        looks[key] = value
        dirty = true
        if G.save() then return true, true end
        looks[key] = prior
        return false
    end
    -- The glyphs a guild has: the free ones always, plus every one it earned (the latch: nothing here ever shrinks).
    function G.maskOf(guildKey)
        local mask = FREE   -- the camp, star, leaf, heart and bolt
        for shape in pairs(unlocks[guildKey] or {}) do mask = mask | (1 << (shape - 1)) end
        return mask
    end
    -- Open a shape for a guild, once. The file is written at the end of the pass (G.save is retried while it fails).
    function G.unlock(guildKey, shape)
        if not LIST[shape] or LIST[shape].deed == 'free' then return false end
        unlocks[guildKey] = unlocks[guildKey] or {}
        if unlocks[guildKey][shape] then return false end
        unlocks[guildKey][shape] = true
        dirty = true
        E.log('base glyph: guild ' .. guildKey .. ' earned ' .. LIST[shape].id)
        return true
    end

    -- The deeds ---------------------------------------------------------------------------------------------
    -- The text of a map key: a name (FName), a plain string, or an enum's number.
    local function keyText(k)
        if type(k) == 'string' then return k end
        if type(k) == 'number' then local n = int(k); return n and tostring(n) or tostring(k) end
        local text = read(function() return k:ToString() end)
        if type(text) == 'string' then return text end
    end
    -- The arena rank (0..6) a record key tells, or nil. Its text is not known (read on a server first): lowercased, with any
    -- prefix up to the last '::' or '.' removed, it is a rank's English name or number, or ends with '_' and one of them.
    function G.arenaRank(text)
        local t = tostring(text):lower():gsub('^.*::', ''):gsub('^.*%.', '')
        for _, s in ipairs(LIST) do
            if s.deed == 'arena' then
                local n = tostring(s.rank)
                if t == s.name or t == n or t:sub(-(#n + 1)) == '_' .. n or t:sub(-(#s.name + 1)) == '_' .. s.name then return s.rank end
            end
        end
    end
    -- Each item of a game map ({Items = {{Key, Value}, ...}}), at most 256, to fn(key text, value) until fn says true. Every
    -- read is guarded, and an item is read only when the one before did not stop the walk.
    local function eachItem(map, fn)
        local arr = read(function() return map.Items end)
        local n = arr ~= nil and int(read(function() return #arr end))
        for i = 1, math.min(n or 0, 256) do
            local item = read(function() return arr[i] end)
            if item ~= nil then
                local key = keyText(read(function() return item.Key end))
                if key and fn(key, read(function() return item.Value end)) then return end
            end
        end
    end
    local function guildKey(guild)
        if not E.valid(guild) then return end
        return read(function() return guid(guild:GetId()) end)
    end
    local function has(key, shape) return unlocks[key] ~= nil and unlocks[key][shape] == true end
    -- Is this member entry a guest? Role 4 is the game's Guest; an enum read as text ends with 'Guest'.
    local function isGuest(role)
        if type(role) == 'number' then return int(role) == 4 end
        if type(role) == 'string' then return role:lower():find('guest', 1, true) ~= nil end
        return nil   -- unreadable: not counted as a member
    end
    -- Does one item of a record map open this shape?
    local function opens(s, key, value)
        if s.count then local n = int(value); return n ~= nil and n >= 1 end
        if value ~= true then return false end
        local k = key:lower()
        if s.exact then return k == s.exact end
        if s.contains then return k:find(s.contains, 1, true) ~= nil end
        if s.keys then return s.keys[k] == true end
        return true
    end
    -- One record map for one guild: only the shapes it still lacks, and the walk stops once none is left. The first key that
    -- is true but names none of the map's keyed shapes is logged, once per map: it shows how the game spells that map's keys
    -- (one line per key printed 48 lines for the areas of one save, test copy 13 Dec).
    -- Once a map has logged its unknown key, its other keys are not looked at for the log (the line is written once anyway).
    local mapSaid, arenaSaid, itemNames = {}, {}, {}
    local function readMap(key, record, m)
        local want = {}
        for _, shape in ipairs(m.shapes) do if not has(key, shape) then want[#want + 1] = shape end end
        if #want == 0 then return end
        local map = read(function() return record[m.name] end)
        if map == nil then return end
        eachItem(map, function(k, v)
            for i = #want, 1, -1 do
                if opens(LIST[want[i]], k, v) then G.unlock(key, want[i]); table.remove(want, i) end
            end
            if m.named and v == true and not mapSaid[m.name] then
                local known = false
                for _, shape in ipairs(m.shapes) do
                    local s = LIST[shape]
                    if (s.exact or s.contains or s.keys) and opens(s, k, v) then known = true; break end
                end
                if not known then mapSaid[m.name] = true; once(m.name .. ' key', string.format(KEY_LOG, m.name, k)) end
            end
            return #want == 0
        end)
    end
    local function readArena(key, record)
        local want = 0
        for shape, s in ipairs(LIST) do if s.deed == 'arena' and not has(key, shape) then want = want + 1 end end
        if want == 0 then return end
        local arena = read(function() return record.ArenaSoloClearCount end)
        if arena == nil then return end
        eachItem(arena, function(k, v)
            local count = int(v)
            if not arenaSaid[k] then arenaSaid[k] = true; once('arena key ' .. k, string.format(ARENA_LOG, k, tostring(count or v))) end
            local rank = G.arenaRank(k)
            if rank == nil then
                once('arena unknown ' .. k, 'base glyph: arena record key \'' .. k .. '\' matches no rank; ignored')
            elseif count and count >= 1 then
                for shape, s in ipairs(LIST) do
                    if s.rank == rank and G.unlock(key, shape) then want = want - 1 end
                end
            end
            return want == 0
        end)
    end
    local function readPlayer(state)
        local key = guildKey(read(function() return state.GuildBelongTo end))
        if not key then return end
        local record = read(function() return state.RecordData end)
        if record ~= nil then
            for _, m in ipairs(MAPS) do readMap(key, record, m) end
            readArena(key, record)
        end
        -- carried items: one count each, only while the guild lacks its glyph
        local inventory
        for shape, s in ipairs(LIST) do
            if s.deed == 'carry' and not has(key, shape) then
                inventory = inventory or read(function() return state.InventoryData end) or false
                if not inventory then break end
                itemNames[s.item] = itemNames[s.item] or FName(s.item)
                local n = int(read(function() return inventory:CountItemNum(itemNames[s.item]) end))
                if n and n >= 1 then G.unlock(key, shape) end
            end
        end
    end
    -- The lab's first research that is not one of GG's colours and is finished: one walk of the guild's list, stopped there.
    -- A whole walk that finds none rests that guild's lab LAB_REST seconds (a research takes minutes; a guild that never
    -- researches is not walked every pass, 185 entries each time).
    local function researched(guild, key, now)
        if labRest[key] and now >= labRest[key] - LAB_REST and now < labRest[key] then return false end
        local lab = read(function() return guild.Lab end)
        if not E.valid(lab) then return false end
        local arr = read(function() return lab.ResearchRepInfoArray.Items end)
        local n = arr ~= nil and int(read(function() return #arr end))
        if not n or n <= 0 then return false end
        for i = 1, math.min(n, 256) do
            local e = read(function() return arr[i] end)
            local id = e ~= nil and keyText(read(function() return e.ResearchId end))
            if id and id:sub(1, #COLOR_PREFIX) ~= COLOR_PREFIX then
                local work, cost = read(function() return e.WorkAmount end), read(function() return e.RequiredWorkAmount end)
                if type(work) == 'number' and type(cost) == 'number' and cost > 0 and work >= cost then return true end
            end
        end
        labRest[key] = now + LAB_REST
        return false
    end
    -- labs: the guilds whose lab this pass has read (once each, however often a guild is listed). mine: the guilds of the
    -- bases this machine owns, each with its count of them; any other guild is not read (its glyph shows on no base here;
    -- the latch catches up once it has one).
    local function readGuild(guild, labs, mine, now)
        local key = guildKey(guild)
        if not key or not mine[key] then return end
        -- the guild knot by a second member (a guild of two bases has it from readDeeds already, nothing read)
        if not has(key, SHAPE.guild) then
            local map = read(function() return guild.PlayerInfoRepInfoArray end)
            local arr = map ~= nil and read(function() return map.Items end)
            local n = arr and int(read(function() return #arr end)) or 0
            local members = 0
            for i = 1, math.min(n, 256) do
                local role = read(function() return arr[i].PlayerInfo.Role end)
                if isGuest(role) == false then members = members + 1 end
                if members >= 2 then break end
            end
            if members >= 2 then G.unlock(key, SHAPE.guild) end
        end
        if not has(key, SHAPE.bulb) and not labs[key] then
            labs[key] = true
            if researched(guild, key, now) then G.unlock(key, SHAPE.bulb) end
        end
    end
    -- The guilds of own bases that still lack a shape (guild key -> true).
    local function lacking(own, shape)
        local out = {}
        for _, entry in pairs(own) do
            if entry.guild and not has(entry.guild, shape) then out[entry.guild] = true end
        end
        return out
    end
    -- A raid reaches a base: each raid's base, when it is one of this machine's and its guild lacks the shield.
    local function readRaids(own)
        if next(lacking(own, SHAPE.shield)) == nil then return end
        for _, info in ipairs(E.objects.all('PalInvaderInfo')) do
            if E.valid(info) then
                local base = read(function() return guid(info.BaseCampId) end)
                local entry = base and own[base]
                if entry and entry.guild then G.unlock(entry.guild, SHAPE.shield) end
            end
        end
    end
    local function grown(state)
        if type(state) == 'number' then local n = int(state); return n == 3 or n == 4 end   -- Growup, Harvestable
        local text = keyText(state)
        text = text and text:lower()
        return text ~= nil and (text:sub(-6) == 'growup' or text:sub(-11) == 'harvestable')
    end
    -- An egg on a Breeding Farm, wheat grown in a field. structure_health.lua walks every map object every 120 s and hands each
    -- one to G.visitModel: a farm of a deed that a guild of an own base still lacks becomes a candidate, and the 5 s pass reads
    -- only the candidates, for as long as a guild needs one. No walk of the world happens here.
    local farms, farmNames = {}, {}   -- candidates {object, full name, shape, build, key}; farmNames: full name -> true
    local wanted = nil                -- build id -> {shape, guilds}: the last pass's needs; nil before the first pass
    local BUILDS = {}                 -- build id -> shape, for the deeds read from buildings
    for shape, s in ipairs(LIST) do if s.deed == 'building' then BUILDS[s.build] = shape end end
    -- Called with each map object structure_health.lua visits: a farm that a guild here still needs is kept as a candidate.
    -- Returns true for a model whose build id, or a needed farm whose guild, is not set yet (just built): structure_health.lua's
    -- queued pass hands it over again at its next refreshes.
    function G.visitModel(object, name)
        if wanted and next(wanted) == nil then return end
        if farmNames[name] or not E.valid(object) then return end
        local build = keyText(read(function() return object.BuildObjectId end))
        if build == nil or build == '' or build == 'None' then return true end
        local shape = BUILDS[build]
        if not shape or (wanted and not wanted[build]) then return end
        local key = read(function() return guid(object.GroupIdBelongTo) end)
        if not key or key == '0:0:0:0' then return true end
        if wanted and not wanted[build].guilds[key] then return end
        farms[#farms + 1] = {object = object, name = name, shape = shape, build = build, key = key}
        farmNames[name] = true
    end
    local function readBuildings(own)
        local need = {}
        for shape, s in ipairs(LIST) do
            if s.deed == 'building' then
                local guilds = lacking(own, shape)
                if next(guilds) ~= nil then need[s.build] = {shape = shape, guilds = guilds} end
            end
        end
        wanted = need
        local kept, names = {}, {}
        for _, farm in ipairs(farms) do
            -- The same object, not only a valid handle: a dismantled farm's memory can go to another model, which reads valid
            -- (JEU.md); its full name tells (one read per candidate, a few candidates).
            local want = E.valid(farm.object) and read(function() return farm.object:GetFullName() end) == farm.name
                and need[farm.build]
            if want and want.guilds[farm.key] then
                local concrete = read(function() return farm.object:GetConcreteModel(false) end)
                local done = false
                if E.valid(concrete) then
                    if farm.shape == SHAPE.nest then
                        local n = int(read(function() return #concrete.SpawnedEggInstanceIds end))
                        done = n ~= nil and n >= 1
                    else
                        done = grown(read(function() return concrete.CurrentState end))
                    end
                end
                if done then
                    G.unlock(farm.key, farm.shape)
                    want.guilds[farm.key] = nil
                    if next(want.guilds) == nil then need[farm.build] = nil end
                else
                    kept[#kept + 1] = farm
                    names[farm.name] = true
                end
            end
        end
        farms, farmNames = kept, names
    end
    -- Every 5 s on the machine that owns bases: what the players of each guild have done. Never removes an unlock, and a
    -- deed a guild already has is not read again. own: E.preview.ownBases() of this pass.
    function G.readDeeds(own)
        own = own or E.preview.ownBases()
        local now = clock()
        for _, state in ipairs(E.objects.all('PalPlayerState')) do
            if E.valid(state) then E.guard('base glyph player deeds', function() readPlayer(state) end) end
        end
        local labs, mine = {}, {}
        for _, entry in pairs(own) do if entry.guild then mine[entry.guild] = (mine[entry.guild] or 0) + 1 end end
        -- The guild knot (PK, 14 Dec: "what if someone plays in solo?"): a second member, or a second base of the guild on this
        -- machine; the bases are this pass's own list, so the second base reads nothing more of the game.
        for key, bases in pairs(mine) do
            if bases >= 2 and not has(key, SHAPE.guild) then G.unlock(key, SHAPE.guild) end
        end
        if next(mine) ~= nil then
            for _, guild in ipairs(E.objects.all('PalGroupGuild')) do
                if E.valid(guild) then E.guard('base glyph guild deeds', function() readGuild(guild, labs, mine, now) end) end
            end
        end
        E.guard('base glyph raid deeds', function() readRaids(own) end)
        E.guard('base glyph building deeds', function() readBuildings(own) end)
        if dirty and not G.save() then once('save', 'base glyph: base-glyph.txt could not be written; tried again at the next pass') end
    end

    -- Server: the bases this machine owns, their records ----------------------------------------------------
    -- The records of each base this machine owns: two per Palbox (the 0.2.6 one and the band), each kept by a shared board
    -- (src/preview.lua).
    local board, band = E.preview.board(RECORD), E.preview.board(BAND)
    local boards = board.boards   -- base key -> {record, palbox}; the band's board has the same keys
    -- Make one base's records say {shape, mask, look}; created once, then moved in place. The 0.2.6 one first.
    -- noCreate: from the request hook, where nothing is constructed (JEU.md); a missing record is left to the next serve.
    local function show(key, palbox, shape, mask, noCreate)
        local look = G.lookOf(key)
        board.show(key, palbox, G.record(shape, mask, look), noCreate)
        band.show(key, palbox, G.bandRecord(shape, mask, look), noCreate)
    end
    local function hide(key) board.hide(key); band.hide(key) end
    G.boards, G.bandBoards = boards, band.boards
    -- Every 5 s on the machine that owns bases (dedicated server, host, solo): the deeds are read and latched, then every base's
    -- record is what it shows (X = 0 until a pick, so a client has the component from load) and what its guild has earned; a
    -- base that is gone loses its record; switched off, no record stays.
    function G.serve(own, palboxes)
        if not enabled() then
            for key in pairs(boards) do hide(key) end
            for key in pairs(band.boards) do hide(key) end
            return
        end
        own = own or E.preview.ownBases()   -- the refresh's own list when it passes one (main.lua), else read here
        if next(own) == nil and next(boards) == nil and next(band.boards) == nil then return end   -- a client owns no base
        E.guard('base glyph deeds', function() G.readDeeds(own) end)
        palboxes = palboxes or E.preview.palboxes()
        local seen = {}
        for key, entry in pairs(own) do
            local palbox = palboxes[key]
            if E.valid(palbox) and read(function() return palbox.bReplicates end) then
                seen[key] = true
                E.guard('base glyph record', function() show(key, palbox, G.shapeOf(key), G.maskOf(entry.guild or '')) end)
            end
        end
        for key in pairs(boards) do if not seen[key] then hide(key) end end
        for key in pairs(band.boards) do if not seen[key] then hide(key) end end
    end
    -- A glyph request (op 0x22: the shape; op 0x23: the look). nil when the message is not one; true when a base took it; false
    -- when it was refused. Both are checked alike: the sender's guild must own the base. 0x22 keeps the base's look, 0x23 its shape.
    function G.onRequest(component, g, now)
        local d, why = G.decode(g)
        if not d and not why then return nil end
        local stand = E.stand
        local guildId = stand and stand.senderGuild and stand.senderGuild(component)
        if not guildId then once('request guild', 'base glyph: a request without a readable guild was refused'); return false end
        if not d then
            once('request ' .. why, 'base glyph: a request from guild ' .. guildId .. ' was refused: ' .. why)
            return false
        end
        if not enabled() then
            once('request off', 'base glyph: a request was refused: glyphs are off on this server')
            return false
        end
        local key, matches = nil, 0
        for k, entry in pairs(E.preview.ownBases()) do
            if entry.fingerprint == d.fingerprint and entry.guild == guildId then key, matches = k, matches + 1 end
        end
        if matches ~= 1 then
            local reason = matches == 0 and 'not a base of this guild' or 'several bases match'
            once('request ' .. reason, 'base glyph: a request from guild ' .. guildId .. ' was refused: ' .. reason)
            return false
        end
        local mask = G.maskOf(guildId)
        local ok, changed, text
        if d.op == LOOK_OP then
            -- A number under LEGACY_LOOKS has no opacity digit: it comes from a client that cannot see the opacity (a 0.2.6
            -- build, or one that has not found the band record yet). It keeps the base's opacity instead of making it solid.
            local look = d.look
            if look < LEGACY_LOOKS then look = look + (G.lookOf(key) // LEGACY_LOOKS) * LEGACY_LOOKS end
            ok, changed = G.setLook(key, look)
            text = 'base glyph: base ' .. key .. ' now has the look ' .. lookText(look)
        else
            if not G.unlocked(mask, d.shape) then
                once('request locked ' .. d.shape, 'base glyph: guild ' .. guildId .. ' asked for ' .. LIST[d.shape].id .. ', not earned; refused')
                return false
            end
            ok, changed = G.set(key, d.shape)
            text = 'base glyph: base ' .. key .. ' now shows ' .. (d.shape == 0 and 'no glyph' or LIST[d.shape].id)
        end
        if not ok then
            once('request save', 'base glyph: base ' .. key .. ' not saved; the pick is left as it was')
            return false
        end
        if changed then
            local palbox = E.preview.palboxes()[key]
            if E.valid(palbox) then E.guard('base glyph record', function() show(key, palbox, G.shapeOf(key), mask, true) end) end
            E.log(text)
        end
        return true
    end

    -- Every machine but a dedicated server: draw ------------------------------------------------------------
    local handles = {}   -- path or id -> {object, name}
    local function have(name) return E.preview.held(handles[name]) end
    local function keep(name, object)
        handles[name] = E.preview.keep(object) or handles[name]
        return handles[name] and object
    end
    -- A class, the library or the material. From a timer only, never a hook: LoadAsset gives the one in memory or loads it.
    local function asset(path, load)
        local object = have(path)
        if object then return object end
        if load and type(LoadAsset) == 'function' then object = read(function() return LoadAsset(path) end) end
        if not E.valid(object) then object = E.objects.find(path) end
        return keep(path, object)
    end
    local failedAt = {}
    -- The picture of one glyph, imported once from its file and kept with its full name (a texture nothing holds any more
    -- is collected by the engine: its handle reads stale and it is imported again). A failed import waits 30 s, the card
    -- copy and the world picture each on their own. noImport: only one already in. allow: asked before an import, which
    -- waits while it says no (a first sight's step, drawOne). Returns the texture and whether an import was tried now.
    local function textureOf(id, context, noImport, card, allow)
        local game = gameOf[id]
        if game then   -- the game's own picture: one texture for the world glyph, the card and the badge
            local texture = have(game)
            if texture then return texture, false end
            if noImport or (failedAt[game] and clock() - failedAt[game] < 30) then return nil, false end
            if allow and not allow() then return nil, false end
            texture = asset(game, true)
            if not E.valid(texture) then
                failedAt[game] = clock()
                once('game ' .. id, 'base glyph: the game\'s picture ' .. game .. ' did not load')
                return nil, true
            end
            return texture, true
        end
        local name = (card and 'card ' or 'texture ') .. id
        local texture = have(name)
        if texture then return texture, false end
        if noImport or (failedAt[name] and clock() - failedAt[name] < 30) then return nil, false end
        local lib = asset(RENDER)
        if not (lib and E.valid(context)) then return nil, false end
        if allow and not allow() then return nil, false end
        texture = read(function() return lib:ImportFileAsTexture2D(context, card and G.cardPath(id) or G.path(id)) end)
        if not E.valid(texture) then
            failedAt[name] = clock()
            local file = (card and 'card/' or '') .. id .. '.png'
            once('import ' .. file, 'base glyph: ' .. file .. ' did not import (missing from assets/glyphs?)')
            return nil, true
        end
        return keep(name, texture), true
    end
    -- The picture for the card (src/color_ui.lua asks from its 1 s timer): nil until imported, and for Off; and whether an
    -- import was tried now (the card spreads them over its passes). noImport: only a picture already in.
    function G.icon(shape, context, noImport)
        if not (int(shape) and LIST[shape]) then return end
        return textureOf(LIST[shape].id, context, noImport, true)
    end

    local draws = {}   -- Palbox full name -> {record, recordPath, band, actor, actorName, mid, midName, shape, tint, at, look, color, fade, opacity}
    -- The draw state of a Palbox whose glyph record the last pass found and that still reads the same; nil otherwise.
    local function recorded(palbox)
        local name = E.valid(palbox) and read(function() return palbox:GetFullName() end)
        local p = name and draws[name]
        if p and p.record and E.valid(p.record) and read(function() return p.record:GetFullName() end) == p.recordPath then return p end
    end
    -- shape, mask, look of one Palbox as its record says now, and whether that is the band record (false: only the 0.2.6
    -- record, a 0.2.6 server, which serves shapes 1..16 alone); nil without a record (or with glyphs off). The base screen
    -- reads this.
    function G.of(palbox)
        if not enabled() then return end
        local p = recorded(palbox)
        if not p then return end
        local shape, mask, look = G.readRecord(read(function() return p.record.RelativeLocation end))
        if shape then return shape, mask, look, p.band == true end
    end
    -- What serves a Palbox, whatever this machine's glyph switches: 'band' (a server of 0.2.7 or later), 'legacy' (only the
    -- 0.2.6 record: a 0.2.6 server, which knows neither the free colours nor the glyphs past 16), nil (no glyph record:
    -- glyphs off on that server, or not arrived yet). The colour card reads it for the free colours.
    function G.server(palbox)
        local p = recorded(palbox)
        if p then return p.band and 'band' or 'legacy' end
    end

    local function actorLive(p)
        return p.actor and E.valid(p.actor) and read(function() return p.actor:GetFullName() end) == p.actorName
    end
    local function destroy(p)
        if actorLive(p) then pcall(function() p.actor:K2_DestroyActor() end) end
        p.actor, p.actorName, p.mid, p.midName, p.shape, p.tint, p.at, p.look = nil, nil, nil, nil, nil, nil, nil, nil
        p.color, p.fade, p.opacity = nil, nil, nil
    end
    local function luminance(r, g, b) return 0.2126 * r + 0.7152 * g + 0.0722 * b end   -- Rec. 709, on linear colour
    -- The base's colour as the material's tint: linear, its brightest channel at 1, times BRIGHT (the approved look), times the
    -- base's brightness. PK, 2026-12-12: "careful in case it's too bright": the luminance never goes over the teal's at that
    -- brightness (the teal is the default colour and shows as it always did), so white, yellow and light green come down to
    -- the teal's and red, blue and purple stay. Index 0 (or none) is the teal.
    local function tintOf(palbox, percent)
        -- this player's "Show base colours" Off: every Palbox is the game's teal on this machine, the glyph's tint with it
        local index = (E.config.showBaseColors ~= false) and E.colors and E.colors.of and read(function() return (E.colors.of(palbox)) end) or 0
        local l = read(function() return E.colors.linear(index) end) or read(function() return E.colors.linear(0) end) or {1, 1, 1}
        local teal = read(function() return E.colors.linear(0) end) or {1, 1, 1}
        local k = BRIGHT * (percent or 100) / 100
        local r, g, b = l[1] * k, l[2] * k, l[3] * k
        local cap, now = luminance(teal[1], teal[2], teal[3]) * k, luminance(r, g, b)
        if now > cap * (1 + 1e-9) then local down = cap / now; r, g, b = r * down, g * down, b * down end
        return {R = r, G = g, B = b, A = 1}
    end
    local function tintKey(t) return string.format('%.4f,%.4f,%.4f', t.R, t.G, t.B) end
    -- The fade's step at a distance from a glyph of a size (both in centimetres); 1 when either is not a usable number.
    local function fadeAt(distance, size)
        if type(distance) ~= 'number' or type(size) ~= 'number' or distance ~= distance or not (size > 0) then return 1 end
        local t = (distance / size - FADE_NEAR) / (FADE_FAR - FADE_NEAR)
        if t ~= t then return 1 end
        t = math.max(0, math.min(1, t))
        return math.floor((FADE_FLOOR + (1 - FADE_FLOOR) * t) * FADE_STEPS + 0.5) / FADE_STEPS
    end
    -- The alpha drawn: the fade times the base's opacity (percent; none or not a number: solid).
    local function product(fade, opacity)
        if type(opacity) ~= 'number' or opacity ~= opacity then return fade end
        return fade * opacity / 100
    end
    -- The glyph's alpha at a distance from a glyph of a size, at the base's opacity (percent, 100 when not given).
    function G.alpha(distance, size, opacity) return product(fadeAt(distance, size), opacity) end
    local function distance(a, b)
        local x, y, z = a.X - b.X, a.Y - b.Y, a.Z - b.Z
        return math.sqrt(x * x + y * y + z * z)
    end
    -- Where this machine's camera is, as a plain table; nil when there is none yet (loading, a dedicated server). Asked for
    -- fresh each time and never kept: a handle kept across a world load can point at the dying world's camera (JEU.md), and
    -- only a glyph that is drawn asks (the fast pass with a glyph on screen, the 1 s pass when it makes one).
    local function camera(context)
        if not E.valid(context) then return end
        local statics = E.objects.find(STATICS)
        if not E.valid(statics) then return end
        local manager = read(function() return statics:GetPlayerCameraManager(context, 0) end)
        if not E.valid(manager) then return end
        local at = read(function()
            local v = manager:GetCameraLocation()
            return {X = v.X, Y = v.Y, Z = v.Z}
        end)
        if at and type(at.X) == 'number' and type(at.Y) == 'number' and type(at.Z) == 'number' then return at end
    end
    G.camera = camera
    -- The glyph's tint at its alpha (the colour and brightness are the tint's; the fade and the opacity are its alpha only).
    local function faded(tint, alpha) return {R = tint.R, G = tint.G, B = tint.B, A = alpha} end
    local IDENTITY = {Rotation = {X = 0, Y = 0, Z = 0, W = 1}, Translation = {X = 0, Y = 0, Z = 0}, Scale3D = {X = 1, Y = 1, Z = 1}}
    local function above(palbox, look)
        local at = palbox:K2_GetActorLocation()
        return {X = at.X, Y = at.Y, Z = at.Z + look.height}
    end
    -- The material's four parameters: the picture, the tint, a transparent back, the picture's own opacity.
    local function dress(mid, texture, tint)
        if not E.valid(mid) then error('the material was not made') end
        mid:SetTextureParameterValue(FName('SlateUI'), texture)
        mid:SetVectorParameterValue(FName('TintColorAndOpacity'), tint)
        mid:SetVectorParameterValue(FName('BackColor'), {R = 0, G = 0, B = 0, A = 0})   -- never the tint: it washed every see-through part
        mid:SetScalarParameterValue(FName('OpacityFromTexture'), 1)
    end
    -- Turning: a flat quad, both faces, drawn with the widget material; the actor turns by itself (no Lua per frame).
    local function quadOn(actor, texture, tint, material, classes, look)
        actor.StaticMeshComponent:SetMobility(2)
        local q = actor:AddComponentByClass(classes.mesh, false, IDENTITY, false)
        local h = look.size / 2
        local v = {{X = 0, Y = -h, Z = -h}, {X = 0, Y = h, Z = -h}, {X = 0, Y = h, Z = h}, {X = 0, Y = -h, Z = h}}
        local n = {{X = 1, Y = 0, Z = 0}, {X = 1, Y = 0, Z = 0}, {X = 1, Y = 0, Z = 0}, {X = 1, Y = 0, Z = 0}}
        local uv = {{X = 1, Y = 1}, {X = 0, Y = 1}, {X = 0, Y = 0}, {X = 1, Y = 0}}
        q:CreateMeshSection(0, v, {0, 2, 1, 0, 3, 2, 0, 1, 2, 0, 2, 3}, n, uv, {}, {}, false)   -- both faces
        q:SetCastShadow(false); q:SetCollisionEnabled(0)
        local mid = q:CreateDynamicMaterialInstance(0, material, FName('None'))
        dress(mid, texture, tint)
        local rot = actor:AddComponentByClass(classes.spinner, false, IDENTITY, false)
        rot.RotationRate = {Pitch = 0, Yaw = SPIN, Roll = 0}
        return mid
    end
    -- Facing the player: the engine's material billboard (read in UE 5.1.1: the quad is rebuilt every frame on the render side
    -- facing the camera, pitch too; the size is its half width, and scale does not change it, so the actor stays at scale 1).
    local function billboardOn(actor, texture, tint, material, classes, look)
        actor.StaticMeshComponent:SetMobility(2)
        local bb = actor:AddComponentByClass(classes.billboard, false, IDENTITY, false)
        if not E.valid(bb) then error('the billboard component was not made') end
        local half = look.size / 2
        local added, err = pcall(bb.AddElement, bb, material, nil, false, half, half, nil)
        if not added then   -- nil refused for the two curves: the null object instead
            if type(CreateInvalidObject) ~= 'function' then error(err, 0) end
            local none = CreateInvalidObject()
            bb:AddElement(material, none, false, half, half, none)
        end
        if #bb.Elements ~= 1 then error('the billboard has ' .. tostring(#bb.Elements) .. ' elements, not 1') end
        local mid = bb:CreateDynamicMaterialInstance(0, material, FName('None'))   -- replaces element 0's material
        dress(mid, texture, tint)
        bb:SetCastShadow(false); bb:SetCollisionEnabled(0)
        return mid
    end
    -- One actor over the Palbox, at the look's size and height: a billboard when it should face the player, else (or where the
    -- billboard cannot be made, said once) the turning quad. Returns the actor, its material, where it stands, and whether it
    -- faces the player.
    local function build(palbox, texture, tint, material, classes, look)
        local at = above(palbox, look)
        local function spawn()
            local actor = palbox:GetWorld():SpawnActor(classes.actor, at, {Pitch = 0, Yaw = 0, Roll = 0})
            if not E.valid(actor) then error('the actor was not made') end
            return actor
        end
        local function dressed(how)
            local actor = spawn()
            local ok, mid = pcall(how, actor, texture, tint, material, classes, look)
            if ok then return actor, mid end
            pcall(function() actor:K2_DestroyActor() end)
            return nil, mid
        end
        if look.face then
            if classes.billboard then
                local actor, mid = dressed(billboardOn)
                if actor then return actor, mid, at, true end
                once('billboard', 'base glyph: face-you could not be made (' .. tostring(mid) .. '); the glyph turns slowly instead')
            else
                once('billboard', 'base glyph: face-you could not be made (no MaterialBillboardComponent class); the glyph turns slowly instead')
            end
        end
        local actor, mid = dressed(quadOn)
        if not actor then error(mid, 0) end
        return actor, mid, at, false
    end
    local function classesAndMaterial()
        local classes = {actor = asset(ACTOR), mesh = asset(MESH), spinner = asset(SPINNER), billboard = asset(BILLBOARD)}
        local material = asset(WIDGET, true)
        if classes.actor and classes.mesh and classes.spinner and material then return classes, material end
    end
    -- Returns true when the Palbox shows what it was asked (none for shape 0). budget: its first sight (main.lua's 1 s pass,
    -- src/util.lua): the picture's import and the actor's making are one step, which waits for its turn.
    -- At 'base ready' (main.lua), under the loading screen: the rendering library, the four classes, the widget material and
    -- the camera's library,
    -- looked up by name once a world (G.forget lets them go), so a Palbox's first sight finds them in hand. Nothing is
    -- loaded here: a load at that moment once hung a world load (src/dock_sphere.lua, SETTLE); a material not in memory
    -- yet is loaded at the first sight, as before.
    function G.prewarm()
        if E.runtime.dedicatedServer() ~= false or not enabled() or E.config.showBaseGlyphs == false then return end
        for _, path in ipairs({RENDER, ACTOR, MESH, SPINNER, BILLBOARD, WIDGET}) do asset(path) end
        E.objects.find(STATICS)   -- the camera's library, asked when a glyph is made at its fade (src/objects.lua keeps it)
    end
    local function drawOne(palbox, p, shape, look, context, camNow, budget, name)
        if shape == 0 then
            if p.actor then destroy(p) end
            return true
        end
        local granted = not budget
        local function allow()
            if not granted then granted = budget.take('glyph', name) end
            return granted
        end
        look = G.metrics(look)
        -- the square the picture is drawn on: the look's size at the picture's share (G.fit), on the same centre; the fade
        -- still counts in the look's size, as for every glyph
        local drawn = {}
        for k, v in pairs(look) do drawn[k] = v end
        drawn.size = look.size * G.fit(shape)
        local tint = tintOf(palbox, look.brightness)
        local key = tintKey(tint)
        if p.actor and not (actorLive(p) and p.mid and E.valid(p.mid) and read(function() return p.mid:GetFullName() end) == p.midName) then
            destroy(p)   -- gone or renamed: made again below
        end
        -- the size and the way it faces are made into the actor: a new one (only when the base's look changed)
        if p.actor and (p.look.size ~= look.size or p.look.drawn ~= drawn.size or p.look.face ~= look.face) then destroy(p) end
        local texture = (textureOf(LIST[shape].id, context, nil, nil, allow))
        if not texture then return end   -- not imported yet: a glyph already drawn keeps its picture, none is made without one
        if not p.actor then
            if not allow() then return end   -- the material's load and the spawn: the step of this pass is another's
            local classes, material = classesAndMaterial()
            if not classes then
                once('assets', 'base glyph: the actor classes or the widget material are not loaded yet; tried again next second')
                return
            end
            -- made at its fade already, so a glyph rebuilt close by (a size change at the Palbox) never shows at full first
            local fade, cam = 1, camNow and camNow()
            if cam then
                local over = read(function() return above(palbox, look) end)
                fade = over and fadeAt(distance(cam, over), look.size) or 1
            end
            local ok, actor, mid, at, faces = pcall(build, palbox, texture, faded(tint, product(fade, look.opacity)), material, classes, drawn)
            if not ok then
                once('build ' .. tostring(actor), 'base glyph: drawing a glyph failed: ' .. tostring(actor) .. '; tried again next second')
                return
            end
            local actorName, midName = read(function() return actor:GetFullName() end), read(function() return mid:GetFullName() end)
            if not (actorName and midName) then
                -- an actor this pass cannot name again could never be found to be destroyed: gone at once, made next second
                pcall(function() actor:K2_DestroyActor() end)
                once('unnamed', 'base glyph: a new glyph could not be named; made again next second')
                return
            end
            p.actor, p.actorName, p.mid, p.midName = actor, actorName, mid, midName
            p.shape, p.tint, p.at, p.look = shape, key, at, {size = look.size, drawn = drawn.size, face = look.face}   -- face as asked: a fallback is not retried each second
            p.color, p.fade, p.opacity = tint, fade, look.opacity
            once('drawn ' .. shape, 'base glyph: a Palbox now shows ' .. LIST[shape].id)
            if faces then once('faces', 'base glyph: a glyph made as a billboard (it faces the player)') end
            return true
        end
        if p.shape ~= shape then
            p.mid:SetTextureParameterValue(FName('SlateUI'), texture)
            p.shape = shape
        end
        if p.tint ~= key or p.opacity ~= look.opacity then
            p.mid:SetVectorParameterValue(FName('TintColorAndOpacity'), faded(tint, product(p.fade or 1, look.opacity)))   -- the fade is kept
            p.tint, p.color, p.opacity = key, tint, look.opacity
        end
        local want = above(palbox, look)
        if math.abs(want.X - p.at.X) > 1 or math.abs(want.Y - p.at.Y) > 1 or math.abs(want.Z - p.at.Z) > 1 then
            p.actor:K2_SetActorLocation(want, false, {}, true)
            p.at = want
        end
        return true
    end
    -- Glyphs an earlier Lua state drew (a mod reload keeps the world): nothing here knows them, so the first pass of this
    -- state takes away every quad of that make (a procedural mesh in the widget material on an actor that also turns, or a
    -- material billboard in it).
    -- On a map change they went with the old world. Once per Lua state; GG has no other procedural mesh.
    local swept = false
    local function sweep()
        swept = true
        local found = 0
        for _, q in ipairs(read(function() return FindAllOf('ProceduralMeshComponent') end) or {}) do
            local actor = E.valid(q) and read(function() return q:GetOwner() end)
            local base = actor and read(function() return q:GetMaterial(0):GetBaseMaterial():GetFullName() end)
            local turns = actor and E.valid(actor) and read(function()
                local list = actor:K2_GetComponentsByClass(asset(SPINNER))
                return list and #list > 0
            end)
            if base and base:find('Widget3DPassThrough_Translucent', 1, true) and turns then
                if pcall(function() actor:K2_DestroyActor() end) then found = found + 1 end
            end
        end
        -- and the ones that face the player: a material billboard in the widget material (GG has no other)
        for _, bb in ipairs(read(function() return FindAllOf('MaterialBillboardComponent') end) or {}) do
            local actor = E.valid(bb) and read(function() return bb:GetOwner() end)
            local base = actor and read(function() return bb:GetMaterial(0):GetBaseMaterial():GetFullName() end)
            if base and base:find('Widget3DPassThrough_Translucent', 1, true) and E.valid(actor) then
                if pcall(function() actor:K2_DestroyActor() end) then found = found + 1 end
            end
        end
        if found > 0 then E.log('base glyph: ' .. found .. ' glyph(s) left by an earlier load taken away') end
    end
    G.sweep = sweep
    -- Every second, every machine but a dedicated server (which has nothing to draw on): one actor over each Palbox whose
    -- record says a shape. Runs from a timer: the actor, the texture and the material are made here, never in a hook.
    -- walk: the second's one walk of the Palboxes (E.preview.walk), shared with the dock and colour passes.
    -- budget: the pass's first-sight steps (src/util.lua), shared with them; a Palbox set up (p.ready: its record read and
    -- its glyph drawn as asked) draws at once, as before.
    function G.drawPass(walk, budget)
        if E.runtime.dedicatedServer() ~= false or not walk then return end   -- a dedicated server, or not known yet: wait
        local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
        local context = list and list[1]
        if not E.valid(context) then return end
        if not swept and asset(SPINNER) then E.guard('base glyph sweep', sweep) end
        local off = E.config.showBaseGlyphs == false   -- this player's switch: none drawn on this machine, those made are taken away
        local on = enabled()                            -- once a pass: the world's switches are read from a file
        local cam, asked = nil, false                   -- the camera, asked for once a pass and only to make a glyph at its fade
        local function camNow()
            if not asked then asked, cam = true, camera(context) end
            return cam
        end
        for _, box in ipairs(walk) do
            local palbox, name = box.palbox, box.name
            draws[name] = draws[name] or {}
            local p = draws[name]
            E.guard('base glyph draw', function()
                -- the band record first; the 0.2.6 one on a Palbox that has none (a 0.2.6 server)
                local component, skipped, path = E.preview.recordOf(box, BAND)
                if component then p.band = true
                elseif skipped and p.band and p.actor and on and not off then return   -- its band search was skipped: kept
                else
                    p.band = nil
                    component, skipped, path = E.preview.recordOf(box, RECORD)
                end
                p.record, p.recordPath = component, path
                local shape, _, look = nil, nil, nil
                if component then shape, _, look = G.readRecord(read(function() return component.RelativeLocation end)) end
                shape = shape or 0
                if not on or off then shape = 0
                -- the search was skipped, not empty: a Palbox that had its record keeps its glyph until the next search
                elseif skipped and p.actor then return end
                if drawOne(palbox, p, shape, look or G.defaultLook(), context, camNow, not p.ready and budget or nil, name) and component then
                    p.ready = true
                end
            end)
        end
        for name, p in pairs(draws) do
            if not walk.live[name] then destroy(p); draws[name] = nil end
        end
    end
    -- Every 100 ms (main.lua's one fast loop, shared with the dock sphere's watch), every machine that draws glyphs: each glyph's
    -- opacity by this camera's distance. Nothing is searched or made here: the glyphs the 1 s pass drew, one camera read, and a
    -- write only for a glyph whose step changed. No glyph drawn (a dedicated server, or none on the map): nothing is read.
    function G.fadePass()
        local any = false
        for _, p in pairs(draws) do
            if p.actor and p.mid and p.color and p.look and p.at then any = true; break end
        end
        if not any then return end
        local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
        local cam = camera(list and list[1])
        if not cam then return end
        for _, p in pairs(draws) do
            if p.actor and p.mid and p.color and p.look and p.at then
                local fade = fadeAt(distance(cam, p.at), p.look.size)
                if fade ~= p.fade and E.valid(p.mid) then
                    local mid, alpha = p.mid, product(fade, p.opacity)
                    if pcall(function() mid:SetVectorParameterValue(FName('TintColorAndOpacity'), faded(p.color, alpha)) end) then p.fade = fade end
                end
            end
        end
    end
    -- A new world: the old one's objects may read valid again at other places (JEU.md), so nothing of them is kept. Its actors
    -- went with it; none is destroyed from here.
    function G.forget()
        for key in pairs(labRest) do labRest[key] = nil end
        farms, farmNames, wanted = {}, {}, nil
        for key in pairs(boards) do boards[key] = nil end
        for key in pairs(band.boards) do band.boards[key] = nil end
        for name in pairs(draws) do draws[name] = nil end
        for path in pairs(handles) do handles[path] = nil end
        E.preview.forgetRecords()   -- the records every client pass kept, shared
    end

    E.guard('base glyph state', G.load)
    return G
end
