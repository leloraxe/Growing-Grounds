-- Base colour picker (PK, 2026-12-12: "to switch color, it will be within the main UI on a corner somewhere"): a card
-- at the top-left corner of the base screen's frame (WBP_IngameMenu_Mission, opened at the Palbox), just outside it.
-- A title line, then the game's teal and the 19 colours as the game's own paint swatches
-- (WBP_IngameConstruction_Paint_ColorPreset, its paint menu's colour button) in rows of 6 cells of 54, spaced evenly from the
-- card's left edge to its right (PK, 15 Dec: bigger cells, "flush ... space out even from left to right, aligned left"; "we
-- jump one line if needed"): the teal, then the free Plum and Rose beside it in the top row (PK, 14 Dec), then the 17
-- researched colours, the last row of two on the first columns (COLOR_ORDER). The base's colour has an orange frame; a colour its guild has not researched is
-- dimmed, and clicking it names the research on the title line.
-- Values come from the base's Palbox record (src/colors.lua); a click asks the server (op 0x20) and shows the new
-- colour at once, until the record agrees (5 s at most). Without a record (a server without colours, a Palbox out of
-- reach) the corner stays empty. Drawn in the frame the game fills the screen (post-hooks on OnSetup and Construct): the
-- card and its 20 colours there, a glyph page a row a tick after it and the look lines on one more tick (PK, 14 Dec: "lets
-- audit to increase the performance when i openup": the opening frame made 65 of the game's widgets, now 20; and 15 Dec, the
-- glyphs in pages: 18 cells made at an opening instead of 39). The swatch class is loaded by
-- the 1 s timer, never inside a hook. Mouse only: the gamepad keeps the game's own
-- navigation.
-- Under the colours, the same grid for the base's glyph (src/glyph.lua): Off and the 38 shapes (39 cells), each swatch wearing
-- the shape's picture in the base colour; a shape the guild has not earned is dimmed and names its deed when clicked. In
-- pages of three rows (PK, 15 Dec: "make it so its paginated on the UI"): a page line under them, previous and next buttons
-- and the page's number; each opening shows the page with the base's glyph, and a page is made only once it is shown.
-- Shown in this order (U.glyphOrder): Off, the free ones (camp, star, heart, leaf, bolt), the guild, the 7 towers, the 7
-- arenas, then the 18 earned by the newer deeds in G.LIST order. Cells are placed in display order; every number on the wire
-- stays the G.LIST / C.COLORS index. The section shows only when the Palbox carries a glyph record; without one the card
-- keeps its colour-only height.
-- Under the glyph grid, when the base has a glyph (a shape above 0), the glyph's look (PK, 12 Dec: "those settings needs to be
-- part of the palbox ... i want players to modify it and other players see their menacing base"): five lines, label left and
-- control right. Size, Height, Brightness and Opacity (PK, 13 Dec: "Add a transparence slider") are the game's stepped slider
-- (WBP_OptionSettings_ListContentSlider, as the stand panel makes it standalone: an integer slider over the steps' places, our
-- text "12 m" on it), Faces you an On / Off pair in the game's selector style. A slider sends ONE request when let go (OnMouseCaptureEnd), a switch when clicked (op 0x23, the whole
-- look); the value asked shows at once until the record agrees (PENDING). The card grows taller to hold them (its width is
-- theirs already), and keeps its colour-only or colour-and-glyph height without them. Mouse only; our sliders are told apart by full name.
-- A locked colour or glyph (PK, 12 Dec, on his server: "OHH THEY ARE LOCKED, okay add a greyer icon and even a lock on
-- them, same for the colors") is greyed and wears the game's own lock (T_icon_pal_lock_0) in its lower right corner. A
-- title too long for the card (a deed line in some languages) is shrunk to its width instead of being cut.
-- A 0.2.6 server (review, 13 Dec): it knows neither the free colours, the glyphs past 16 nor the opacity. Where the Palbox
-- carries only its 0.2.6 glyph record (E.glyph.server), those cells and the Opacity line are greyed without the lock and a
-- click (a let-go) says the server needs a newer Growing Grounds, nothing sent; a look asked there goes without its opacity. Where no glyph record tells (glyphs off on that server), a free colour is asked
-- for, and the same line shows if the server never answers.
return function(E)
    local U = {}
    local C = E.colors
    local K = E.widgets or dofile(E.root .. 'src/widgets.lua')(E)
    local ui = '/Game/Pal/Blueprint/UI/UserInterface/'
    local screenPath = ui .. 'IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C'
    local swatchPath = ui .. 'InGame/Construction/WBP_IngameConstruction_Paint_ColorPreset.WBP_IngameConstruction_Paint_ColorPreset_C'
    local sliderPath, cellPath = K.SLIDER, K.CELL
    local released = ':BndEvt__WBP_IngameConstruction_Paint_ColorPreset_WBP_PalInvisibleButton_K2Node_ComponentBoundEvent_0_OnButtonReleased__DelegateSignature'
    -- A card of its own just left of the base screen's frame, its top on the frame's top: inside the frame the game's
    -- circuit lines run across the free corner and the task box sits under it (seen in game, 12 Dec). The card wears
    -- the frame's own background (its blur, its MI_UI_Menu_BGGrd_1 brush at 0.85, its four corner dots).
    -- The game's paint swatch is 36. Bigger cells, fewer at a time (PK, 15 Dec: "raise the size again of both colors and glyph
    -- so the load is lessen on pressing V", "flush ... space out even from left to right, aligned left", "we jump one line if
    -- needed"): each cell a fixed 54 box (the swatch 50 inside the frame's 2; was 46), 6 to a row, the rows exactly as wide as
    -- the look lines (352): the first cell on the left edge, the last on the right, the space between them even (5.6), and the
    -- rows that far apart too. A short last row keeps the same columns from the left. The colours take four rows (6, 6, 6, 2);
    -- the glyphs come a page of three rows at a time. The tallest card (colours, a glyph page with its page line, five look
    -- lines) must fit CampInfo's 772 (U.cardH): 767.6. The look rows are 42, the slider box's own height; a title sits 6 above
    -- its grid; the card's bottom padding is 10.
    local SWATCH, COLUMNS = 50, 6
    -- The frame's tint reaches 40 past CampInfo and so does the card's (BLEED): 16 between the two tints.
    local PAD, PAD_BOTTOM, TITLE_GAP, BLEED = 18, 10, 6, 40
    local OUTSIDE = BLEED + 16 + BLEED
    local CELL = SWATCH + 4                   -- the orange frame is 2 wide on each side
    local TITLE_H = 22                        -- a title line
    -- The look lines (src/glyph.lua G.STEPS): label | control, as the stand panel's rows (its slider box is 240 x 42 once its bar
    -- is narrowed by 220); every row as tall as that box, the faces row's cells too.
    local LINE_H, LINE_GAP, LABEL_W, LABEL_GAP = K.SLIDER_H, 4, 104, 8
    local LOOK_W = LABEL_W + LABEL_GAP + K.SLIDER_W
    local GRID_W = LOOK_W                     -- every grid row and title is as wide as a look line
    local GAP = (GRID_W - COLUMNS * CELL) / (COLUMNS - 1)
    local WIDE_W = PAD * 2 + LOOK_W
    local CARD_W = WIDE_W                     -- one width, with or without the look lines
    -- A grid of `count` cells in rows of COLUMNS: the rows' height with the gaps between them.
    local function gridH(count)
        local rows = math.ceil(count / COLUMNS)
        return rows * CELL + (rows - 1) * GAP
    end
    -- A glyph page: PAGE_ROWS rows; its place keeps their height on a shorter last page, so nothing under it moves. With more
    -- than one page, a line under it: the previous and next buttons under the first and last columns, the page between them.
    local PAGE_ROWS = 3
    local PAGE = PAGE_ROWS * COLUMNS
    local PAGER_H = 26
    local FIELDS = {'size', 'height', 'brightness', 'opacity'}
    local FIELD_WORDS = {size = 'lookSize', height = 'lookHeight', brightness = 'lookBrightness', opacity = 'lookOpacity'}
    local NEWER = {opacity = true}   -- a look field a 0.2.6 server cannot keep
    -- The glyph section under the colours: a second title line and the cells (Off + the shapes) a page at a time.
    local SECTION_GAP = 10
    local function pageCount() return math.max(1, math.ceil((#E.glyph.LIST + 1) / PAGE)) end
    -- The card's height, summed over what it shows: its padding and the colour section (title and grid), then the glyph
    -- section (title, a page's rows, the page line when there are pages), then the look lines (one per slider and the faces line).
    local function cardH(withGlyphs, withLook)
        local h = PAD + PAD_BOTTOM + TITLE_H + TITLE_GAP + gridH(#C.COLORS + 1)
        if withGlyphs then
            h = h + SECTION_GAP + TITLE_H + TITLE_GAP + gridH(math.min(PAGE, #E.glyph.LIST + 1))
            if pageCount() > 1 then h = h + GAP + PAGER_H end
        end
        if withLook then h = h + SECTION_GAP + (#FIELDS + 1) * LINE_H + #FIELDS * LINE_GAP end
        return h
    end
    U.cardH, U.CAMP_INFO_H = cardH, 772   -- CampInfo, the base screen's centre canvas: 744 x 772
    U.CARD_W, U.WIDE_W, U.CELL, U.GAP, U.COLUMNS, U.PAGE = CARD_W, WIDE_W, CELL, GAP, COLUMNS, PAGE
    -- The colours in display order (PK, 14 Dec): the free ones side by side in the top row beside the teal ("your freebies, put
    -- it at the top beside the base glyph"; before that the left-hand column under it), the researched ones after them in their
    -- own order. Twenty in rows of 6: the last row holds two, on the first two columns (no cell is made past them). A list that
    -- does not hold every colour once (C.COLORS changed) falls back to C.COLORS order.
    local COLOR_ORDER = {0, 18, 19, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17}
    local function inOrder(order, count)
        if #order ~= count + 1 then return false end
        local seen = {}
        for _, i in ipairs(order) do
            if type(i) ~= 'number' or i < 0 or i > count or seen[i] then return false end
            seen[i] = true
        end
        return true
    end
    function U.colorOrder()
        if inOrder(COLOR_ORDER, #C.COLORS) then return COLOR_ORDER end
        local natural = {}
        for i = 0, #C.COLORS do natural[#natural + 1] = i end
        return natural
    end
    -- The glyphs in display order (PK, 13 Dec): Off, the free ones, the guild, the towers, the arenas, then the rest in
    -- G.LIST order. Ids, so a list without one of them (a test's) still gets every shape once.
    local GLYPH_HEAD = {'camp', 'star', 'heart', 'leaf', 'bolt', 'guild'}
    function U.glyphOrder()
        local list = E.glyph and E.glyph.LIST or {}
        local byId, order, placed = {}, {0}, {}
        for i, s in ipairs(list) do byId[s.id] = i end
        local function put(i) if i and not placed[i] then placed[i] = true; order[#order + 1] = i end end
        for _, id in ipairs(GLYPH_HEAD) do put(byId[id]) end
        for _, prefix in ipairs({'^tower_', '^arena_'}) do
            for i, s in ipairs(list) do if s.id:find(prefix) then put(i) end end
        end
        for i = 1, #list do put(i) end
        return order
    end
    local GLASS = {R = 0.02, G = 0.025, B = 0.03, A = 1}   -- a glyph cell's dark glass
    -- The game's lock (108 x 128, white: tinted like the card's corner dots), drawn 14 x 17 in a locked cell's corner. A
    -- texture held only by our images is unloaded on the way back to the title (JEU.md): kept with its full name, checked
    -- before each use, loaded again by the 1 s timer when it no longer reads the same.
    local LOCK = '/Game/Pal/Texture/UI/Common/T_icon_pal_lock_0.T_icon_pal_lock_0'
    local LOCK_W, LOCK_H = 14, 17
    local LOCK_TINT = {R = 0.890625, G = 0.887069, B = 0.881348, A = 1}
    local GREY = {R = 0.6, G = 0.6, B = 0.6, A = 1}          -- a locked glyph's picture
    local GREYED = 0.6                                       -- how far a locked colour goes toward its own grey
    local LOCKED_COLOR, LOCKED_CELL, LOCKED_PICTURE = 0.5, 0.3, 0.5   -- render opacities of a locked cell's parts
    local Right, Bottom, Left = K.Right, K.Bottom, K.Left
    local ScaleToFitX, DownOnly = 3, 1                       -- EStretch, EStretchDirection
    local PENDING, NOTE = 5, 6               -- seconds a clicked colour (or glyph, or look) and a locked note show
    local DRAG_STALE = 30                    -- seconds after which a slider that never reported its let-go is no longer "held"
    local ORANGE = K.ORANGE
    local Visible, Collapsed, SelfHitTestInvisible, HitTestInvisible = K.Visible, K.Collapsed, K.SelfHitTestInvisible, K.HitTestInvisible
    local Fill, Center = K.Fill, K.Center
    local screens, swatches = {}, {}
    U.screens = screens   -- the tests read a card's state (its cells by glyph, its pages) here; nothing else writes it
    local controls = {}                  -- our sliders and cells by full name
    local m = K.maker('GG_Colors_')
    local native, have = m.native, K.have
    local clock = E.clock or os.time
    local util = E.util
    local read, object = util.read, util.find
    local once = util.newOnce()
    -- Timing lines, only when the mod folder holds perf.txt (src/perf.lua); none in a test that gives no E.perf.
    local function none() end
    local perf = E.perf or {start = none, done = none, line = none}

    local function fullName(w) return E.valid(w) and read(function() return w:GetFullName() end) end
    local function words()
        return E.colorTexts(E.culture and read(E.culture) or 'en')
    end
    -- The switch (config.lua's, which the Mod Settings tab writes; E.worldOn is main.lua's; on a guest the server's switch is its records).
    local function colorsOn()
        if E.worldOn then return E.worldOn('baseColors') end
        return E.config.baseColors ~= false
    end
    -- Is this Palbox served by a 0.2.6 server (only the 0.2.6 glyph record)? nil when nothing tells.
    local function oldServer(palbox)
        local glyph = E.glyph
        return glyph ~= nil and glyph.server ~= nil and read(function() return glyph.server(palbox) end) == 'legacy'
    end
    -- A colour a 0.2.6 server cannot serve: a free one but the teal.
    local function newColor(i) return i > 0 and C.isFree(i) end
    -- A glyph a 0.2.6 server cannot serve: past its 16.
    local function newGlyph(i) return i > ((E.glyph and E.glyph.LEGACY_SHAPES) or 16) end
    -- A glyph every guild has (camp, star, heart, leaf, bolt): no lock is made for it.
    local function freeGlyph(i)
        local free = (E.glyph and E.glyph.FREE) or 1
        return i > 0 and (free >> (i - 1)) & 1 == 1
    end
    -- The line for a server that runs another Growing Grounds than this machine (src/version_record.lua), read when the card
    -- opens: its version and this one's, or this one's alone when the server is older than the version record. nil when the
    -- versions are the same or nothing tells (no version record module), or the player turned it off (config.lua
    -- versionWarning, the Mod Settings tab, PK 16 Dec 2026).
    local function versionNote(palbox)
        local V = E.versionRecord
        if not V or E.config.versionWarning == false then return end
        local server = read(function() return V.serverOf(palbox) end)
        local t = words()
        if server == false then return string.format(t.versionOlder, E.version) end
        if server and not V.same(server, E.version) then return string.format(t.versionOther, server, E.version) end
    end
    -- The note for something only a newer server gives.
    local function serverNote(S, name, now) return {key = S.key, at = now, text = string.format(words().serverOld, name)} end
    -- The swatch class and the lock texture are kept by the widget kit, as the slider and cell classes: checked before each use.
    local function class() return (have(swatchPath)) end
    -- From the timer only: LoadAsset gives the class (and the lock) in memory or loads it.
    function U.load()
        K.load(swatchPath)
        if E.glyph and E.glyph.STEPS then K.loadControls() end
        if not K.load(LOCK) then once('no lock', 'base colours: the game\'s lock icon did not load; locked cells are greyed only') end
    end

    -- The screen's base: its key, its fingerprint and its Palbox.
    local function baseOf(S)
        local model = read(function() return S.screen:GetBaseCampModel() end)
        if not E.valid(model) then return end
        local id = read(function() local g = model:GetId(); return {A = g.A, B = g.B, C = g.C, D = g.D} end)
        if not id then return end
        local key = E.stand.key(id)
        if S.key ~= key or not E.valid(S.palbox) then
            S.key, S.fingerprint = key, E.stand.fingerprint(id)
            S.palbox = (read(function() return E.preview.palboxes() end) or {})[key]
        end
        return S.palbox, model
    end

    -- CampInfo, the screen's centre canvas (744 x 772), is not a variable of the screen: found by climbing from a reward
    -- row, which src/ui.lua may have moved into its own grid inside the same canvas.
    local function campInfoOf(screen)
        local w = read(function() return screen.WBP_IngameMenu_MissionLevelEffect_1 end)
        for _ = 1, 12 do
            w = E.valid(w) and read(function() return w:GetParent() end)
            if not E.valid(w) then return end
            if read(function() return w:GetFName():ToString() end) == 'CampInfo' then return w end
        end
    end
    -- A line of text dressed as the game's own (the first title, the glyph section's, the look labels): its font, colour and
    -- size are those of the reward row's text the build found (S.example).
    local function newTitle(S, name)
        local example = S.example
        local w = m.make(S, example:GetClass(), name)
        w:SetFont(example.Font)
        read(function() w:SetColorAndOpacity(example.ColorAndOpacity) end)
        read(function() w.FontSizeOverride_VeryLarge = example.FontSizeOverride_VeryLarge end)
        w:SetText(FText(''))
        return w
    end
    -- A title line in a box as wide as the grid: a longer line is scaled down to that width (PK's capture, 12 Dec:
    -- "Have a second player in your guild to unlock it" was cut at the card's edge), a short one keeps its size.
    local function titleBox(S, w, width)
        local size = native(S, 'SizeBox')
        size:SetWidthOverride(width or GRID_W)
        local scale = native(S, 'ScaleBox')
        scale:SetStretch(ScaleToFitX)
        scale:SetStretchDirection(DownOnly)
        local slot = scale:AddChild(w)
        read(function() slot:SetHorizontalAlignment(Left) end)
        size:AddChild(scale)
        return size
    end
    -- The optional pages reuse the paint swatches and their release hook.
    local menu
    if E.shapes and E.footprint then
        local function register(S, id)
            local button = m.create(S, class())
            assert(E.valid(button), 'Cannot create a customization button')
            swatches[fullName(button)] = {screen = S.name, kind = 'custom', id = id, root = S.header}
            return button
        end
        menu = dofile(E.root .. 'src/shape_ui.lua')(E, m, newTitle, titleBox, register, GRID_W)
    end
    -- One cell of a grid: the game's swatch in an overlay with the orange frame under it (and, for a glyph, the
    -- shape's picture on top), in a box of CELL x CELL: every cell is that size whatever the swatch's own (36) and
    -- whether its picture is in yet, and the swatch fills it inside the frame's 2. Returns the item and the box; the
    -- caller registers the swatch. The frame, the picture and the lock are shown or collapsed by the paint that follows in
    -- the same call (U.paint, before any frame is drawn), and so is a colour swatch's colour: paint alone writes them, once.
    -- `glass` is a glyph cell's dark swatch, which paint never changes.
    local function cell(S, swatchClass, glass, withImage, lockable)
        local swatch = m.create(S, swatchClass)
        assert(E.valid(swatch), 'Cannot create a swatch')
        if glass then swatch:SetColor(glass) end
        local frame = native(S, 'Image')
        frame:SetColorAndOpacity(ORANGE)
        local overlay = native(S, 'Overlay')
        local f = overlay:AddChildToOverlay(frame); f:SetHorizontalAlignment(Fill); f:SetVerticalAlignment(Fill)
        local s = overlay:AddChildToOverlay(swatch); s:SetPadding({Left = 2, Top = 2, Right = 2, Bottom = 2})
        s:SetHorizontalAlignment(Fill); s:SetVerticalAlignment(Fill)
        local image, imageSlot
        if withImage then
            -- Collapsed by paint until the 1 s timer has set a picture: an Image without one draws a plain white box.
            image = native(S, 'Image')
            read(function() image.Brush.ImageSize = {X = SWATCH, Y = SWATCH} end)
            imageSlot = overlay:AddChildToOverlay(image)
            imageSlot:SetHorizontalAlignment(Fill); imageSlot:SetVerticalAlignment(Fill)
            imageSlot:SetPadding({Left = 2, Top = 2, Right = 2, Bottom = 2})
        end
        local lock
        if lockable then
            -- collapsed by paint until the timer has set the game's lock on it, and while the cell is free
            lock = native(S, 'Image')
            lock:SetColorAndOpacity(LOCK_TINT)
            local l = overlay:AddChildToOverlay(lock)
            l:SetHorizontalAlignment(Right); l:SetVerticalAlignment(Bottom)
            l:SetPadding({Left = 0, Top = 0, Right = 1, Bottom = 1})
        end
        return {swatch = swatch, frame = frame, image = image, imageSlot = imageSlot, lock = lock}, m.sized(S, overlay, CELL, CELL)
    end
    -- One row of a grid under `parent`: the cells of `order` (indices, in display order) from place `first`, at most COLUMNS;
    -- make(index) gives (item, cell box).
    local function gridRow(S, parent, order, first, make)
        local line = native(S, 'HorizontalBox')
        -- the gap between rows only: none after the last (gridH counts none)
        parent:AddChildToVerticalBox(line):SetPadding({Left = 0, Top = first == 1 and 0 or GAP, Right = 0, Bottom = 0})
        for at = first, math.min(first + COLUMNS - 1, #order) do
            local place = at - 1
            local _, box = make(order[at])
            line:AddChildToHorizontalBox(box):SetPadding({Left = 0, Top = 0, Right = (place % COLUMNS) < COLUMNS - 1 and GAP or 0, Bottom = 0})
        end
    end
    -- The look lines into S.lookBox (made empty by the build): one per slider and the faces line.
    local function buildLook(S)
        local look, example = S.lookBox, S.example
        S.lookItems = {}
        local function line(name, control, last)
            local row = native(S, 'HorizontalBox')
            local label = newTitle(S, 'Look' .. name)
            local l = row:AddChildToHorizontalBox(titleBox(S, label, LABEL_W))
            l:SetVerticalAlignment(Center); l:SetPadding({Left = 0, Top = 0, Right = LABEL_GAP, Bottom = 0})
            local c = row:AddChildToHorizontalBox(control)
            c:SetVerticalAlignment(Center); c:SetHorizontalAlignment(Right)
            look:AddChildToVerticalBox(row):SetPadding({Left = 0, Top = 0, Right = 0, Bottom = last and 0 or LINE_GAP})
            return label, row
        end
        for _, field in ipairs(FIELDS) do
            local steps = E.glyph.STEPS[field]
            local w, box = m.slider(S, 0, #steps - 1, example.Font)
            local item = {slider = w, field = field, steps = steps}
            item.label, item.row = line(field, box)
            S.lookItems[field] = item
            controls[fullName(w)] = {screen = S.name, kind = 'slider', field = field, item = item}
        end
        -- Faces you: two selector cells (the stand panel's idiom), the chosen one framed in orange.
        local pair = native(S, 'HorizontalBox')
        local face = {}
        for i, value in ipairs({true, false}) do
            local cell = m.cell(S)
            local label = newTitle(S, value and 'FaceOn' or 'FaceOff')
            local box, frame = m.selector(S, cell, label, 60, LINE_H)
            pair:AddChildToHorizontalBox(box):SetPadding({Left = i == 1 and 0 or 4, Top = 0, Right = 0, Bottom = 0})
            face[value] = {frame = frame, label = label}
            controls[fullName(cell)] = {screen = S.name, kind = 'face', value = value}
        end
        S.lookItems.face = face
        S.lookItems.faceLabel = line('Face', pair, true)
        S.lookPanel = look
    end
    local function build(S)
        local screen = S.screen
        -- the widget classes this build makes, each looked up once (src/widgets.lua), and the swatch class checked once
        S.classes = {}
        local swatchClass = class()
        local campInfo = campInfoOf(screen)
        local example = read(function() return screen.WBP_IngameMenu_MissionLevelEffect_1.Text_Efefct end)
        if not E.valid(campInfo) or not E.valid(example) then once('no camp info', 'base colours: the base screen\'s centre panel was not found; no picker'); return false end
        S.example = example
        -- What an earlier Lua load left here (a reload keeps the pooled screen): taken away, never doubled.
        for i = (read(function() return campInfo:GetChildrenCount() end) or 0) - 1, 0, -1 do
            local c = read(function() return campInfo:GetChildAt(i) end)
            local n = E.valid(c) and read(function() return c:GetFName():ToString() end) or ''
            if n:find('^GG_Colors_') then c:RemoveFromParent() end
        end
        local panel = native(S, 'VerticalBox')
        local colors = panel
        if menu then
            menu.close(S)
            S.custom = nil
            S.header, colors, S.shapeBox = native(S, 'VerticalBox'), native(S, 'VerticalBox'), native(S, 'VerticalBox')
            S.header:SetVisibility(Collapsed)
            S.shapeBox:SetVisibility(Collapsed)
            S.colors = colors
            panel:AddChildToVerticalBox(S.header):SetPadding({Top = 0, Left = 0, Right = 0, Bottom = 8})
            panel:AddChildToVerticalBox(colors)
            panel:AddChildToVerticalBox(S.shapeBox)
        end
        local title = newTitle(S, 'Title')
        colors:AddChildToVerticalBox(titleBox(S, title)):SetPadding({Left = 0, Top = 0, Right = 0, Bottom = TITLE_GAP})
        S.items = {}
        local order = U.colorOrder()
        local function colourCell(index)
            local item, box = cell(S, swatchClass, nil, false, not C.isFree(index))   -- the teal and the free colours never lock; paint sets the colour
            S.items[index] = item
            swatches[fullName(item.swatch)] = {screen = S.name, index = index}
            return item, box
        end
        for first = 1, #order, COLUMNS do gridRow(S, colors, order, first, colourCell) end
        S.colourCount = #order
        -- The glyph section, its title and its place only: a page's cells are made a row a tick once a paint sees the Palbox's
        -- glyph record (growGlyphs), never on a Palbox without one, and a page only when it is shown (the one with the base's
        -- glyph at each opening, then the ones the player turns to). Collapsed until a page is in; shown when the Palbox carries
        -- a record.
        S.section, S.glyphTitle, S.glyphItems, S.glyphOrder, S.glyphStage = nil, nil, nil, nil, nil
        S.glyphReady, S.glyphRows, S.glyphTicks = nil, 0, 0
        S.pages, S.page, S.pageShown, S.pageStack, S.pagerLine, S.pager = nil, nil, nil, nil, nil, nil
        if E.glyph and E.glyph.LIST then
            local section = native(S, 'VerticalBox')
            panel:AddChildToVerticalBox(section):SetPadding({Left = 0, Top = SECTION_GAP, Right = 0, Bottom = 0})
            S.glyphTitle = newTitle(S, 'GlyphTitle')
            section:AddChildToVerticalBox(titleBox(S, S.glyphTitle)):SetPadding({Left = 0, Top = 0, Right = 0, Bottom = TITLE_GAP})
            S.glyphItems, S.glyphOrder, S.pages = {}, U.glyphOrder(), {}
            for first = 1, #S.glyphOrder, PAGE do
                local slice = {}
                for at = first, math.min(first + PAGE - 1, #S.glyphOrder) do slice[#slice + 1] = S.glyphOrder[at] end
                S.pages[#S.pages + 1] = {order = slice, next = 1}
            end
            -- the pages' place: one page's height whatever the page holds, each page in it, only the one shown visible
            S.pageStack = native(S, 'Overlay')
            section:AddChildToVerticalBox(m.sized(S, S.pageStack, GRID_W, gridH(math.min(PAGE, #S.glyphOrder))))
            if #S.pages > 1 then
                -- the page line, its buttons made with the first row
                S.pagerLine = native(S, 'HorizontalBox')
                section:AddChildToVerticalBox(S.pagerLine):SetPadding({Left = 0, Top = GAP, Right = 0, Bottom = 0})
            end
            section:SetVisibility(Collapsed)
            S.section = section
        end
        -- The look lines' place, where the mod has them and the game's slider and cell classes are in memory: filled on the tick
        -- after the glyph grid's last row (buildLook); shown when the base has a glyph (a shape above 0). The card's size counts
        -- them from the start, so it does not jump.
        S.lookBox, S.lookPanel, S.lookItems = nil, nil, nil
        if S.section and E.glyph.STEPS and have(sliderPath) and have(cellPath) then
            local look = native(S, 'VerticalBox')
            panel:AddChildToVerticalBox(look):SetPadding({Left = 0, Top = SECTION_GAP, Right = 0, Bottom = 0})
            look:SetVisibility(Collapsed)
            S.lookBox = look
        end
        local card = native(S, 'CanvasPanel')
        local function fill(widget, bleed)
            local f = card:AddChildToCanvas(widget)
            f:SetAnchors({Minimum = {X = 0, Y = 0}, Maximum = {X = 1, Y = 1}})
            f:SetOffsets({Left = -bleed, Top = -bleed, Right = -bleed, Bottom = -bleed})
        end
        local blur = native(S, 'BackgroundBlur')
        read(function() blur:SetBlurStrength(8) end)
        fill(blur, 0)
        local material, opacity = nil, 0.85
        for i = 0, (read(function() return campInfo:GetChildrenCount() end) or 0) - 1 do
            local c = read(function() return campInfo:GetChildAt(i) end)
            if E.valid(c) and read(function() return c:GetFName():ToString() end) == 'InfoBase' then
                material = read(function() return c.Brush.ResourceObject end)
                opacity = read(function() return c:GetRenderOpacity() end) or opacity
            end
        end
        if E.valid(material) then
            local back = native(S, 'Image')
            read(function() back:SetBrushFromMaterial(material) end)
            -- The frame's tint (PK, 2026-12-12: "it lacks the tint, you added the blur but not the tint from the main UI"):
            -- the game draws InfoBase's gradient material as a Box, margins 0.5, image 200 x 150 (WBP_IngameMenu_Mission,
            -- read from the game's files), so its dark tint fills the middle and only the edges fade. Drawn as a plain
            -- Image the gradient was stretched over the whole card. Set before the card is shown, so Slate builds it so.
            read(function()
                back.Brush.DrawAs = 1                                   -- ESlateBrushDrawType::Box
                back.Brush.Margin = {Left = 0.5, Top = 0.5, Right = 0.5, Bottom = 0.5}
                back.Brush.ImageSize = {X = 200, Y = 150}
            end)
            back:SetRenderOpacity(opacity)
            back:SetVisibility(SelfHitTestInvisible)
            -- As in the game's frame: the blur fills the card, the tint reaches BLEED past it, so the tint's soft edge
            -- lies outside the blur (PK, 12 Dec: a tint fading inside the blur left a pale blurred ring).
            fill(back, BLEED)
        end
        for _, corner in ipairs({{0, 0}, {1, 0}, {0, 1}, {1, 1}}) do
            local dot = native(S, 'Image')
            dot:SetColorAndOpacity(LOCK_TINT)
            dot:SetVisibility(SelfHitTestInvisible)
            local d = card:AddChildToCanvas(dot)
            d:SetAnchors({Minimum = {X = corner[1], Y = corner[2]}, Maximum = {X = corner[1], Y = corner[2]}})
            d:SetAlignment({X = corner[1], Y = corner[2]})
            d:SetSize({X = 12, Y = 4})
            d:SetPosition({X = 0, Y = 0})
        end
        local content = card:AddChildToCanvas(panel)
        content:SetAnchors({Minimum = {X = 0, Y = 0}, Maximum = {X = 0, Y = 0}})
        content:SetAutoSize(true)
        content:SetPosition({X = PAD, Y = PAD})
        local slot = campInfo:AddChildToCanvas(card)
        slot:SetAnchors({Minimum = {X = 0, Y = 0}, Maximum = {X = 0, Y = 0}})
        slot:SetAlignment({X = 0, Y = 0})
        slot:SetSize({X = CARD_W, Y = cardH(false, false)})
        slot:SetPosition({X = -OUTSIDE - CARD_W, Y = 0})
        S.panel, S.panelName, S.title, S.slot, S.shown = card, fullName(card), title, slot, {}
        return true
    end
    -- The page line: a previous and a next button (a glass swatch with an arrow, a cell wide, under the first and last columns)
    -- and the page between them. Registered with the swatches as kind 'page': a click turns the page on this machine only.
    local function buildPager(S, swatchClass)
        local function button(dir, text)
            local swatch = m.create(S, swatchClass)
            assert(E.valid(swatch), 'Cannot create a swatch')
            swatch:SetColor(GLASS)
            local label = newTitle(S, dir < 0 and 'PagePrevious' or 'PageNext')
            label:SetText(FText(text))
            label:SetVisibility(HitTestInvisible)
            local overlay = native(S, 'Overlay')
            local o = overlay:AddChildToOverlay(swatch); o:SetHorizontalAlignment(Fill); o:SetVerticalAlignment(Fill)
            local l = overlay:AddChildToOverlay(label); l:SetHorizontalAlignment(Center); l:SetVerticalAlignment(Center)
            swatches[fullName(swatch)] = {screen = S.name, kind = 'page', dir = dir}
            return {swatch = swatch, label = label}, m.sized(S, overlay, CELL, PAGER_H)
        end
        local previous, previousBox = button(-1, '<')
        local count = newTitle(S, 'PageCount')
        local countBox = m.sized(S, count, GRID_W - 2 * CELL, PAGER_H)
        read(function() count.Slot:SetHorizontalAlignment(Center); count.Slot:SetVerticalAlignment(Center) end)
        local next, nextBox = button(1, '>')
        S.pagerLine:AddChildToHorizontalBox(previousBox)
        S.pagerLine:AddChildToHorizontalBox(countBox)
        S.pagerLine:AddChildToHorizontalBox(nextBox)
        S.pager = {previous = previous, next = next, count = count}
    end
    -- What is left to make on this card: the page to show, then the look lines (once a page is in).
    local function pending(S)
        local page = S.pages and S.pages[S.page or 1]
        if page and not page.ready then return true end
        return (S.glyphReady and S.lookBox ~= nil and S.lookPanel == nil) and true or false
    end
    -- The page holding a glyph (by its place in the display order); the first for one not in it.
    local function pageOf(S, index)
        for at, i in ipairs(S.glyphOrder or {}) do
            if i == index then return math.ceil(at / PAGE) end
        end
        return 1
    end
    -- The glyph page a row a tick, then the look lines on the next (ExecuteInGameThreadWithDelay 0 runs at the start of a later
    -- frame): the opening frame makes the 20 colour cells only. Started by a paint that sees a glyph record on this card and
    -- something left to make (pending); each tick checks the card is still this build's. A tick that finds the swatch class
    -- gone stops: the 1 s refresh loads it again and its paint goes on from the next row. A piece that fails has the next paint
    -- build the card anew. growStep: nil to stop, true when a page or the look lines came in, false otherwise.
    local growGlyphs
    local function growStep(S, panelName)
        if screens[S.name] ~= S or S.panelName ~= panelName or not E.valid(S.panel) or fullName(S.panel) ~= panelName then return end
        S.glyphTicks = S.glyphTicks + 1
        local page = S.pages[S.page or 1]
        if not page.ready then
            local swatchClass = class()
            if not swatchClass then S.glyphStage = nil; return end
            if S.pagerLine and not S.pager then buildPager(S, swatchClass) end
            if not page.box then
                page.box = native(S, 'VerticalBox')
                page.box:SetVisibility(Collapsed)
                local slot = S.pageStack:AddChildToOverlay(page.box)
                slot:SetHorizontalAlignment(Fill); slot:SetVerticalAlignment(Fill)   -- its rows start at the top
            end
            gridRow(S, page.box, page.order, page.next, function(index)
                local item, box = cell(S, swatchClass, GLASS, index > 0, not freeGlyph(index) and index > 0)   -- Off and the free ones never lock
                S.glyphItems[index] = item
                swatches[fullName(item.swatch)] = {screen = S.name, index = index, kind = 'glyph'}
                return item, box
            end)
            page.next = page.next + COLUMNS
            S.glyphRows = S.glyphRows + 1
            if page.next > #page.order then
                page.ready, S.glyphReady = true, true
                return true   -- the page can show
            end
            return false
        end
        if S.lookBox and not S.lookPanel then
            -- the reward row's text the titles are dressed as, read again: a handle is checked before each use
            if not E.valid(S.example) then S.example = read(function() return S.screen.WBP_IngameMenu_MissionLevelEffect_1.Text_Efefct end) end
            -- classes or text gone: no look lines, as a build without them
            if have(sliderPath) and have(cellPath) and E.valid(S.example) then buildLook(S) else S.lookBox = nil end
            return true
        end
        return false
    end
    growGlyphs = function(S)
        S.glyphStage = 'growing'
        local panelName = S.panelName
        ExecuteInGameThreadWithDelay(0, function()
            local done, show = false, false
            E.guard('base glyph grid', function() show = growStep(S, panelName); done = true end)
            if not done then
                if S.panelName == panelName then S.panelName = nil end
                return
            end
            if show == nil then return end   -- another card now, or the swatch class gone (its stage cleared)
            if pending(S) then growGlyphs(S) else S.glyphStage = 'ready' end
            if show then E.guard('base colour picker', function() U.paint(S) end) end
            if show and S.glyphStage == 'ready' then
                perf.line(string.format('card glyph rows done (rows %d, ticks %d)', S.glyphRows, S.glyphTicks))
            end
        end)
    end
    local function set(S, key, value, apply)
        if S.shown[key] ~= value then apply(value); S.shown[key] = value end
    end
    -- The colour shown: a click waiting for the server, else the record's.
    -- `field` is 'wish' for the colour and 'glyphWish' for the glyph.
    -- A wish that carries a note (a free colour asked of a server nothing told the version of) leaves it when it runs out
    -- unanswered.
    local function chosen(S, field, index, now)
        local w = S[field]
        if w and w.key == S.key then
            if w.index == index or now - w.at > PENDING then
                S[field] = nil
                if w.index ~= index and w.note then S.note = {key = S.key, at = now, text = w.note} end
            else return w.index end
        end
        return index
    end
    function U.paint(S, now)
        now = now or clock()
        local palbox, base = baseOf(S)
        local options = menu and menu.options(base)
        local index, mask = nil, nil
        if colorsOn() and E.valid(palbox) then index, mask = C.of(palbox) end
        if not index and not options then
            if menu then menu.close(S) end
            if E.valid(S.panel) then set(S, 'panel', Collapsed, function(v) S.panel:SetVisibility(v) end) end
            return
        end
        if not (E.valid(S.panel) and fullName(S.panel) == S.panelName) then
            if not class() or not build(S) then return end
        end
        set(S, 'panel', SelfHitTestInvisible, function(v) S.panel:SetVisibility(v) end)
        -- An opening of the card: a server on another version says so on the title for a few seconds (NOTE), every opening.
        if S.opened then
            S.page = nil   -- the page with the base's glyph, below
            local note = index and versionNote(palbox)
            if note then S.note = {key = S.key, at = now, text = note} end
        end
        local t = words()
        local shown
        if index then
            shown = chosen(S, 'wish', index, now)
            local line = string.format(t.named, t.names[shown + 1])
            if S.note and S.note.key == S.key and now - S.note.at <= NOTE then line = S.note.text else S.note = nil end
            set(S, 'title', line, function(v) S.title:SetText(FText(v)) end)
            local old = oldServer(palbox)
            for i, item in pairs(S.items) do
                set(S, 'frame' .. i, i == shown, function(v) item.frame:SetVisibility(v and SelfHitTestInvisible or Collapsed) end)
                -- a free colour on a 0.2.6 server: greyed (it makes no lock)
                local free = (C.unlocked(mask, i) and not (old and newColor(i))) and true or false
                set(S, 'dim' .. i, free, function(v)
                    -- a locked colour: toward its own grey, so the hue still reads, and dimmed
                    local l = C.linear(i)
                    local g, k = 0.2126 * l[1] + 0.7152 * l[2] + 0.0722 * l[3], v and 0 or GREYED
                    item.swatch:SetColor({R = l[1] + (g - l[1]) * k, G = l[2] + (g - l[2]) * k, B = l[3] + (g - l[3]) * k, A = 1})
                    item.swatch:SetRenderOpacity(v and 1 or LOCKED_COLOR)
                end)
                if item.lock then
                    set(S, 'lock' .. i, not free and item.lockName ~= nil, function(v) item.lock:SetVisibility(v and SelfHitTestInvisible or Collapsed) end)
                end
            end
        end
        -- The glyph section: with a record, the second title and the cells; without one, collapsed and the colour-only height.
        local shape, gmask, record, band = nil, nil, nil, nil
        if index and S.section and E.glyph and E.valid(palbox) and read(E.glyph.enabled) then shape, gmask, record, band = E.glyph.of(palbox) end
        -- with a record, the page to show (at each opening the one holding the glyph shown) is made a row a tick (growGlyphs);
        -- a card without one never makes any
        local gshown = shape ~= nil and chosen(S, 'glyphWish', shape, now) or nil
        if shape ~= nil and S.pages then
            S.page = S.page or pageOf(S, gshown)
            if S.glyphStage ~= 'growing' and pending(S) then growGlyphs(S) end
        end
        -- the look lines come with a glyph: the card is wider and taller then, from the first paint that sees the record (its
        -- grid and look lines still on their way, so the card does not jump when they come in)
        local looks = shape ~= nil and shape > 0 and S.lookBox ~= nil
        local width, height = CARD_W, cardH(shape ~= nil, looks)
        local tab = menu and menu.paint(S, options, index ~= nil, shape ~= nil)
        S.opened = nil
        if menu then
            set(S, 'colors', not tab or tab == 'color', function(v) S.colors:SetVisibility(v and SelfHitTestInvisible or Collapsed) end)
            if tab == 'color' then height = cardH(false, false) + menu.header
            elseif tab == 'glyph' then height = height - cardH(false, false) + PAD + PAD_BOTTOM + menu.header
            elseif tab == 'shape' then height = PAD + PAD_BOTTOM + menu.header + menu.height end
        end
        local glyphPage = not tab or tab == 'glyph'
        set(S, 'size', width .. 'x' .. height, function()
            S.slot:SetSize({X = width, Y = height})
            S.slot:SetPosition({X = -OUTSIDE - width, Y = 0})   -- the card's right edge stays where it was
        end)
        if S.section then set(S, 'section', glyphPage and shape and S.glyphReady and Visible or Collapsed, function(v) S.section:SetVisibility(v) end) end
        if S.lookBox then set(S, 'look', glyphPage and looks and S.lookPanel and Visible or Collapsed, function(v) S.lookBox:SetVisibility(v) end) end
        if not (shape and S.glyphReady) then return end
        -- the page shown: the one asked for once it is in, else the one shown before; the page line names it, its ends dimmed
        if S.pages[S.page] and S.pages[S.page].ready then S.pageShown = S.page end
        for n, page in ipairs(S.pages) do
            if page.box then set(S, 'page' .. n, n == S.pageShown, function(v) page.box:SetVisibility(v and SelfHitTestInvisible or Collapsed) end) end
        end
        if S.pager then
            local count = #S.pages
            set(S, 'pageCount', S.pageShown .. ' / ' .. count, function(v) S.pager.count:SetText(FText(v)) end)
            for _, b in ipairs({{S.pager.previous, S.pageShown > 1, 'pagePrevious'}, {S.pager.next, S.pageShown < count, 'pageNext'}}) do
                set(S, b[3], b[2], function(v)
                    b[1].swatch:SetRenderOpacity(v and 1 or LOCKED_CELL)
                    b[1].label:SetRenderOpacity(v and 1 or LOCKED_CELL)
                end)
            end
        end
        local gline = string.format(t.glyphNamed, gshown == 0 and t.glyphOff or t.glyphs[gshown])
        if S.glyphNote and S.glyphNote.key == S.key and now - S.glyphNote.at <= NOTE then gline = S.glyphNote.text else S.glyphNote = nil end
        set(S, 'glyphTitle', gline, function(v) S.glyphTitle:SetText(FText(v)) end)
        -- The pictures wear the colour shown on the card; a locked one is grey. The picture sits over the swatch (a sibling
        -- in its overlay), so it is dimmed with it: a locked glyph read as earned (PK, 12 Dec: "all my glyph are unlocked").
        for i, item in pairs(S.glyphItems) do
            -- past 16 on a 0.2.6 server (its record only): greyed without the lock, whatever the guild did
            local old = band == false and newGlyph(i)
            local free = (E.glyph.unlocked(gmask, i) and not old) and true or false
            set(S, 'gframe' .. i, i == gshown, function(v) item.frame:SetVisibility(v and SelfHitTestInvisible or Collapsed) end)
            set(S, 'gdim' .. i, free, function(v)
                item.swatch:SetRenderOpacity(v and 1 or LOCKED_CELL)
                if item.image then item.image:SetRenderOpacity(v and 1 or LOCKED_PICTURE) end
            end)
            if item.image then
                set(S, 'gtint' .. i, free and shown or -1, function(v)
                    local l = v >= 0 and C.linear(v)
                    item.image:SetColorAndOpacity(l and {R = l[1], G = l[2], B = l[3], A = 1} or GREY)
                end)
                set(S, 'gicon' .. i, item.iconName ~= nil, function(v) item.image:SetVisibility(v and SelfHitTestInvisible or Collapsed) end)
            end
            if item.lock then
                set(S, 'glock' .. i, not free and not old and item.lockName ~= nil, function(v) item.lock:SetVisibility(v and SelfHitTestInvisible or Collapsed) end)
            end
        end
        if looks and S.lookPanel then U.paintLook(S, record or E.glyph.defaultLook(), t, now, band) end
    end
    -- What a slider shows for one of its steps: "12 m", "25 m", "100 %".
    local function shown(field, value) return (field == 'brightness' or field == 'opacity') and (value .. ' %') or (value .. ' m') end
    -- The look shown: a click or a let-go slider waiting for the server, else the record's.
    local function chosenLook(S, look, now)
        local w = S.lookWish
        if w and w.key == S.key then
            if E.glyph.sameLook(w.look, look) or now - w.at > PENDING then S.lookWish = nil else return w.look end
        end
        return look
    end
    -- A slider's place now (0-based): its value as the game keeps it (a double, a tenth on the mouse's way), rounded and held to the steps.
    local function placeOf(slider, steps)
        local v = read(function() return slider.CurrentValue end)
        if type(v) ~= 'number' or v ~= v then return end
        return math.max(0, math.min(#steps - 1, math.floor(v + 0.5)))
    end
    -- The handle put on its step and our text over the plain number the game writes after every move (SetValueInt broadcasts
    -- nothing, so this never calls itself back).
    local function put(item, at)
        item.slider:SetValueInt(at, 0, #item.steps - 1)
        item.slider.BP_PalTextBlock_Value:SetText(FText(shown(item.field, item.steps[at + 1])))
    end
    -- The look lines: labels in the player's language, each slider on its step, the chosen On / Off framed. A slider held by the
    -- mouse is left alone (its let-go sends it). band false (a 0.2.6 server): the Opacity line greyed.
    function U.paintLook(S, record, t, now, band)
        local look = chosenLook(S, record, now)
        local texts = E.texts and E.texts() or {on = 'On', off = 'Off'}
        for _, field in ipairs(FIELDS) do
            local item = S.lookItems[field]
            local info = controls[fullName(item.slider)]
            set(S, 'lw' .. field, t[FIELD_WORDS[field]], function(v) item.label:SetText(FText(v)) end)
            if NEWER[field] then
                set(S, 'lold' .. field, band == false, function(v) item.row:SetRenderOpacity(v and LOCKED_COLOR or 1) end)
            end
            local held = info and info.dragging and now - info.dragging < DRAG_STALE
            if not held then
                set(S, 'lv' .. field, look[field], function(v) put(item, E.glyph.stepIndex(field, v)) end)
            end
        end
        set(S, 'lwface', t.lookFace, function(v) S.lookItems.faceLabel:SetText(FText(v)) end)
        for value, cell in pairs(S.lookItems.face) do
            set(S, 'fl' .. tostring(value), value and texts.on or texts.off, function(v) cell.label:SetText(FText(v)) end)
            set(S, 'ff' .. tostring(value), look.face == value, function(v) cell.frame:SetVisibility(v and SelfHitTestInvisible or Collapsed) end)
        end
    end
    -- A look asked of the server: the whole look in one message, shown at once until the record agrees. Only an Opacity change
    -- carries the opacity: any other change goes without it and the server keeps the base's own (src/glyph.lua, op 0x23), so a
    -- base that never chose one keeps following the default (60 %, PK, 15 Dec 2026) instead of being pinned at the value the
    -- card shows. band false (a 0.2.6 server, whose op 0x23 refuses a number with an opacity): every look without it.
    local function askLook(S, look, now, band, field)
        local code = E.glyph.lookCode(look)
        if (band == false or field ~= 'opacity') and E.glyph.legacyCode then code = E.glyph.legacyCode(code) end
        local net = S.screen:GetOwningPlayer().Transmitter:GetMapObject()
        net:RequestRepair_ToServer(E.glyph.encodeLook(S.fingerprint, code))
        S.lookWish = {key = S.key, look = look, at = now}
        E.log(string.format('base glyphs: asked for the look %s m across, %s m up, %s %%, faces you: %s, opacity %s %%', tostring(look.size),
            tostring(look.height), tostring(look.brightness), tostring(look.face), tostring(look.opacity)))
        U.paint(S, now)
        return true
    end
    -- The look on the card now (wish included) and what the record says, for a change made on a control; and whether the
    -- record is the band one (false: a 0.2.6 server).
    local function lookNow(S, now)
        local palbox = baseOf(S)
        local shape, record, band = nil, nil, nil
        if E.glyph and E.valid(palbox) and read(E.glyph.enabled) then shape, _, record, band = E.glyph.of(palbox) end
        if not shape or shape == 0 or not S.fingerprint then return end
        return chosenLook(S, record or E.glyph.defaultLook(), now), band
    end
    local function copyLook(look)
        return {size = look.size, height = look.height, brightness = look.brightness, face = look.face, opacity = look.opacity}
    end
    local function ours(object, kind)
        local info = controls[fullName(object)]
        local S = info and info.kind == kind and screens[info.screen]
        if S and E.valid(S.screen) and fullName(S.screen) == S.name then return info, S end
    end
    -- A slider moved (the mouse's drag, or keys on its inner slider): on its step, with our text.
    function U.moved(slider)
        local info = ours(slider, 'slider')
        if not info then return end
        local at = placeOf(slider, info.item.steps)
        if at then put(info.item, at) end
    end
    function U.grab(slider)
        local info = ours(slider, 'slider')
        if info then info.dragging = clock() end
    end
    -- A slider let go: put on its step; one request when the value is not the one shown.
    function U.release(slider, now)
        local info, S = ours(slider, 'slider')
        if not info then return false end
        info.dragging = nil
        now = now or clock()
        local at = placeOf(slider, info.item.steps)
        if not at then return false end
        put(info.item, at)
        local look, band = lookNow(S, now)
        if not look then return false end
        local value = info.item.steps[at + 1]
        if look[info.field] == value then return false end
        if NEWER[info.field] and band == false then
            -- a 0.2.6 server keeps no opacity: back on the step shown, and the note on the glyph title
            put(info.item, E.glyph.stepIndex(info.field, look[info.field]))
            S.glyphNote = serverNote(S, words()[FIELD_WORDS[info.field]], now)
            U.paint(S, now)
            return false
        end
        local ask = copyLook(look)
        ask[info.field] = value
        return askLook(S, ask, now, band, info.field)
    end
    -- On or Off clicked.
    function U.clickFace(cell, now)
        local info, S = ours(cell, 'face')
        if not info then return false end
        now = now or clock()
        local look, band = lookNow(S, now)
        if not look or look.face == info.value then return false end
        local ask = copyLook(look)
        ask.face = info.value
        return askLook(S, ask, now, band, 'face')
    end
    -- A glyph cell let go: name the deed when it is not earned, else ask the server for it.
    local function clickGlyph(S, info, now)
        local palbox = baseOf(S)
        local shape, mask, _, band = nil, nil, nil, nil
        if E.glyph and E.valid(palbox) then shape, mask, _, band = E.glyph.of(palbox) end
        if not shape or not S.fingerprint then return false end
        local t = words()
        local deed = t.glyphDeeds[info.index]
        -- past 16 on a 0.2.6 server, or a shape with no deed line (a free one) its record does not open: the server is older
        if (band == false and newGlyph(info.index)) or (not E.glyph.unlocked(mask, info.index) and (deed or '') == '') then
            S.glyphNote = serverNote(S, t.glyphs[info.index], now)
            U.paint(S, now)
            return false
        end
        if not E.glyph.unlocked(mask, info.index) then
            S.glyphNote = {key = S.key, at = now, text = string.format(t.glyphLocked, deed)}
            U.paint(S, now)
            return false
        end
        if chosen(S, 'glyphWish', shape, now) == info.index then return false end
        local net = S.screen:GetOwningPlayer().Transmitter:GetMapObject()
        net:RequestRepair_ToServer(E.glyph.encode(S.fingerprint, info.index))
        S.glyphWish, S.glyphNote = {key = S.key, index = info.index, at = now}, nil
        E.log('base glyphs: asked for ' .. (info.index == 0 and 'no glyph' or E.glyph.LIST[info.index].id))
        U.paint(S, now)
        return true
    end
    -- A page button: the page before or after, on this card only (nothing asked of the server); none past either end.
    local function clickPage(S, info, now)
        local to = (S.page or 1) + info.dir
        if not S.pages or to < 1 or to > #S.pages then return false end
        S.page = to
        U.paint(S, now)
        return false
    end
    -- A swatch let go: ask the server, or name the research when the guild has not done it.
    function U.click(swatch, now)
        local info = swatches[fullName(swatch)]
        local S = info and screens[info.screen]
        if not S or not E.valid(S.screen) or fullName(S.screen) ~= S.name then return false end
        now = now or clock()
        if info.kind == 'custom' then
            if info.root ~= S.header or not E.valid(S.panel) or fullName(S.panel) ~= S.panelName
                or not read(function() return S.screen:IsActivated() end) then return false end
            local _, base = baseOf(S)
            local applied = menu.click(S, base, info.id)
            U.paint(S, now)
            return applied
        end
        if info.kind == 'page' then return clickPage(S, info, now) end
        if info.kind == 'glyph' then return clickGlyph(S, info, now) end
        local palbox = baseOf(S)
        local index, mask = nil, nil
        if E.valid(palbox) then index, mask = C.of(palbox) end
        if not index or not S.fingerprint then return false end
        local t = words()
        local fresh = newColor(info.index)
        if fresh and oldServer(palbox) then
            S.note = serverNote(S, t.names[info.index + 1], now)
            U.paint(S, now)
            return false
        end
        if not C.unlocked(mask, info.index) then
            S.note = {key = S.key, at = now, text = string.format(t.locked, t.names[info.index + 1])}
            U.paint(S, now)
            return false
        end
        if chosen(S, 'wish', index, now) == info.index then return false end
        local net = S.screen:GetOwningPlayer().Transmitter:GetMapObject()
        net:RequestRepair_ToServer(C.encode(S.fingerprint, info.index))
        -- a free colour with no glyph record to tell the server's version: if it never answers, it is older
        local note = fresh and not (E.glyph and E.glyph.server and read(function() return E.glyph.server(palbox) end)) and
            string.format(t.serverOld, t.names[info.index + 1]) or nil
        S.wish, S.note = {key = S.key, index = info.index, at = now, note = note}, nil
        E.log('base colours: asked for ' .. (info.index == 0 and 'the game\'s teal' or C.COLORS[info.index].name))
        U.paint(S, now)
        return true
    end

    local function screenState(screen)
        local name = fullName(screen)
        if not name then return end
        local S = screens[name]
        if not S or not E.valid(S.screen) then
            if menu and S then menu.close(S) end
            S = {screen = screen, name = name, shown = {}}
            screens[name] = S
        end
        return S
    end
    -- The callbacks are made once: the registry adds a function once, by identity.
    -- The screen's own calls (as src/ui.lua): OnSetup at every opening, Construct when its Slate is built.
    local function onScreen(context)
        local screen = context:get()
        local mark = perf.start('card open')
        local colours = nil   -- the colour cells, when this call made the card
        E.guard('base colour picker', function()
            local S = screenState(screen)
            if not S then return end
            local before = S.panelName
            S.opened = true
            U.paint(S)
            if S.panelName ~= nil and S.panelName ~= before then colours = S.colourCount end
        end)
        if mark then perf.done('card open', mark, colours and ('colours ' .. colours) or 'painted') end
    end
    -- The game's paint menu uses the same swatch class: only this picker's swatches answer.
    local function onSwatch(context)
        local swatch = context:get()
        E.guard('base colour click', function() if swatches[fullName(swatch)] then U.click(swatch) end end)
    end
    -- The look lines' slider and cell: World Settings and the stand panel hook the same classes, so each answers only its own
    -- widgets, told apart by full name.
    local function sliderHook(act)
        return function(context)
            local slider = context:get()
            E.guard('base glyph look slider', function() act(slider) end)
        end
    end
    local onGrab = sliderHook(function(slider) U.grab(slider) end)
    local onMove = sliderHook(function(slider) U.moved(slider) end)
    local onRelease = sliderHook(function(slider) U.release(slider) end)
    local function onFace(context)
        local cell = context:get()
        E.guard('base glyph look switch', function() U.clickFace(cell) end)
    end
    function U.installHooks()
        for _, event in ipairs({'OnSetup', 'Construct'}) do K.hook(screenPath .. ':' .. event, onScreen) end
        if class() then K.hook(swatchPath .. released, onSwatch) end
        if have(sliderPath) then
            K.hook(sliderPath .. K.CAPTURE_BEGIN, onGrab)
            K.hook(sliderPath .. K.MOVED, onMove)
            K.hook(sliderPath .. K.CAPTURE_END, onRelease)
        end
        if have(cellPath) then K.hook(cellPath .. K.CLICKED, onFace) end
    end
    -- The base screen's two hooks go in when the game announces its class (main.lua's object notification calls installHooks).
    -- Until a screen is built, a look for them finds nothing, and each look is a full search of the game's objects: 14 to 18 ms,
    -- which the 1 s refresh made every second on the title screen (test copy, 16 Dec 2026: the "stutter about every second,
    -- gone with base colours off" a 0.2.7 player reported). So, as the reward row does (src/ui.lua): the refresh looks at its
    -- first call and every 30 s after, and at once while a screen is built and its hooks are not in yet.
    local nextLook
    local function screenHooked() return K.hooked(screenPath .. ':OnSetup') and K.hooked(screenPath .. ':Construct') end
    -- The glyph pictures, from the 1 s timer only (an import is never done inside a hook): each cell's brush is set once
    -- its texture exists. The picture is the 128 px card copy (E.glyph.icon), so all of them come in one pass: the
    -- pass imports at most one per glyph (#S.glyphOrder). A cell that has its brush is left alone: the brush holds its
    -- texture, and a rebuilt card starts with no iconName, so it is filled again.
    local function setIcons(S, context)
        if not (S.glyphItems and E.glyph and E.glyph.icon and E.valid(S.screen)) then return end
        -- only once the section shows: a client with glyphs off, or on a server without them, never imports the pictures
        if not (S.shown and S.shown.section == Visible) then return end
        local budget = #(S.glyphOrder or {})
        -- the timing lines are written only while a picture is still to come, not on every second after
        local pending = false
        for _, i in ipairs(S.glyphOrder or {}) do
            local item = i > 0 and S.glyphItems[i]
            if item and not (item.iconName and E.valid(item.image)) then pending = true end
        end
        local mark, imports = pending and perf.start('icons'), 0
        for _, i in ipairs(S.glyphOrder or {}) do
            local item = i > 0 and S.glyphItems[i]
            if item and not (item.iconName and E.valid(item.image)) then
                local texture, tried
                read(function() texture, tried = E.glyph.icon(i, context, budget <= 0) end)
                if tried then budget = budget - 1; imports = imports + 1 end
                local name = fullName(texture)
                if name and E.valid(item.image) then
                    -- the name is kept only once the brush is set: a failed call is tried again next second, and the
                    -- Image stays collapsed meanwhile (one without a brush draws a white box)
                    if read(function() item.image:SetBrushFromTexture(texture, false); return true end) then
                        item.iconName = name
                        read(function() item.image.Brush.ImageSize = {X = SWATCH, Y = SWATCH} end)   -- the slot sizes it anyway
                        -- a game picture fills its square: drawn at its share (E.glyph.fit), centred, as big as GG's own
                        local inset = 2 + SWATCH * (1 - (E.glyph.fit and E.glyph.fit(i) or 1)) / 2
                        if item.imageSlot then
                            read(function() item.imageSlot:SetPadding({Left = inset, Top = inset, Right = inset, Bottom = inset}) end)
                        end
                    end
                end
            end
        end
        if imports > 0 then perf.done('icons', mark, 'imports ' .. imports) end
    end
    -- The game's lock on every lockable cell, from the 1 s timer: set once the texture is in, again if it was loaded anew.
    local function setLocks(S)
        local texture, name = have(LOCK)
        if not name then return end
        for _, list in ipairs({S.items or {}, S.glyphItems or {}}) do
            for _, item in pairs(list) do
                if item.lock and item.lockName ~= name and E.valid(item.lock) then
                    if read(function() item.lock:SetBrushFromTexture(texture, false); return true end) then
                        item.lockName = name
                        read(function() item.lock.Brush.ImageSize = {X = LOCK_W, Y = LOCK_H} end)
                    end
                end
            end
        end
    end
    function U.refresh(now)
        local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
        local context = list and list[1]
        local dedicated = E.runtime.dedicatedServer()
        if dedicated == nil then return end   -- not known yet: wait
        if dedicated or (not menu and not colorsOn()) then return end
        U.load()
        now = now or clock()
        local built = E.objects.all('WBP_IngameMenu_Mission_C')
        if screenHooked() or #built > 0 or not nextLook or now >= nextLook then
            if not screenHooked() then nextLook = now + 30 end
            U.installHooks()
        end
        local present = menu and {}
        for _, screen in ipairs(built) do
            local S = screenState(screen)
            if present and S then present[S] = true end
            local active = S and read(function() return screen:IsActivated() end) and true or false
            -- an opening the screen's own calls did not tell (OnSetup was refused at first on 1.1): seen as it starts to show
            if S then
                if menu and not active then menu.close(S) end
                if active and not S.active and not (S.custom and S.custom.tab) then S.opened = true end
                S.active = active
            end
            if active then
                E.guard('base glyph icons', function() setIcons(S, context) end)
                E.guard('base colour locks', function() setLocks(S) end)
                E.guard('base colour picker', function() U.paint(S, now) end)
            end
        end
        for name, S in pairs(screens) do
            if not E.valid(S.screen) or fullName(S.screen) ~= name then
                if menu then menu.close(S) end
                screens[name] = nil
            elseif menu and not present[S] then
                menu.close(S)
                S.active = false
            end
        end
        for name, info in pairs(swatches) do
            if not screens[info.screen] then swatches[name] = nil end
        end
        for name, info in pairs(controls) do
            if not screens[info.screen] then controls[name] = nil end
        end
    end
    return U
end
