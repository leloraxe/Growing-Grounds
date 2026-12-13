-- Base colour picker (PK, 2026-12-12: "to switch color, it will be within the main UI on a corner somewhere"): a card
-- at the top-left corner of the base screen's frame (WBP_IngameMenu_Mission, opened at the Palbox), just outside it.
-- A title line, then the game's teal and the 17 colours as the game's own paint swatches
-- (WBP_IngameConstruction_Paint_ColorPreset, its paint menu's colour button) in a 6 x 3 grid. The base's colour has an
-- orange frame; a colour its guild has not researched is dimmed, and clicking it names the research on the title line.
-- Values come from the base's Palbox record (src/colors.lua); a click asks the server (op 0x20) and shows the new
-- colour at once, until the record agrees (5 s at most). Without a record (a server without colours, a Palbox out of
-- reach) the corner stays empty. Drawn in the frame the game fills the screen (post-hooks on OnSetup and Construct);
-- the swatch class is loaded by the 1 s timer, never inside a hook. Mouse only: the gamepad keeps the game's own
-- navigation.
-- Under the colours, the same grid for the base's glyph (src/glyph.lua): Off and the 16 shapes, each swatch wearing the
-- shape's picture in the base colour; a shape the guild has not earned is dimmed and names its deed when clicked. The
-- section shows only when the Palbox carries a glyph record; without one the card keeps its colour-only height.
-- Under the glyph grid, when the base has a glyph (a shape above 0), the glyph's look (PK, 12 Dec: "those settings needs to be
-- part of the palbox ... i want players to modify it and other players see their menacing base"): four lines, label left and
-- control right. Size, Height and Brightness are the game's stepped slider (WBP_OptionSettings_ListContentSlider, as the stand
-- panel makes it standalone: an integer slider over the steps' places, our text "12 m" on it), Faces you an On / Off pair in the
-- game's selector style. A slider sends ONE request when let go (OnMouseCaptureEnd), a switch when clicked (op 0x23, the whole
-- look); the value asked shows at once until the record agrees (PENDING). The card grows wider and taller to hold them, and
-- keeps its colour-only or colour-and-glyph size without them. Mouse only; our sliders are told apart by full name.
-- A locked colour or glyph (PK, 12 Dec, on his server: "OHH THEY ARE LOCKED, okay add a greyer icon and even a lock on
-- them, same for the colors") is greyed and wears the game's own lock (T_icon_pal_lock_0) in its lower right corner. A
-- title too long for the card (a deed line in some languages) is shrunk to its width instead of being cut.
return function(E)
    local U = {}
    local C = E.colors
    local ui = '/Game/Pal/Blueprint/UI/UserInterface/'
    local screenPath = ui .. 'IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C'
    local swatchPath = ui .. 'InGame/Construction/WBP_IngameConstruction_Paint_ColorPreset.WBP_IngameConstruction_Paint_ColorPreset_C'
    local sliderPath = ui .. 'MainMenu/Option/WBP_OptionSettings_ListContentSlider.WBP_OptionSettings_ListContentSlider_C'
    local cellPath = ui .. 'IngameMenu/WorkSuitabilityPreference/WBP_WorkSuitabilityPreference_CheckBox_0.WBP_WorkSuitabilityPreference_CheckBox_0_C'
    local released = ':BndEvt__WBP_IngameConstruction_Paint_ColorPreset_WBP_PalInvisibleButton_K2Node_ComponentBoundEvent_0_OnButtonReleased__DelegateSignature'
    local capEnd = ':BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_2_OnMouseCaptureEndEvent__DelegateSignature'
    local capBegin = ':BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_1_OnMouseCaptureBeginEvent__DelegateSignature'
    local moved = ':BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_0_OnFloatValueChangedEvent__DelegateSignature'
    local clicked = ':BndEvt__WBP_WorkSuitabilityPreference_CheckBox_0_WBP_PalInvisibleButton_0_K2Node_ComponentBoundEvent_0_CommonButtonBaseClicked__DelegateSignature'
    U.screenPath, U.swatchPath = screenPath, swatchPath
    -- A card of its own just left of the base screen's frame, its top on the frame's top: inside the frame the game's
    -- circuit lines run across the free corner and the task box sits under it (seen in game, 12 Dec). The card wears
    -- the frame's own background (its blur, its MI_UI_Menu_BGGrd_1 brush at 0.85, its four corner dots).
    local SWATCH, GAP, COLUMNS = 36, 4, 6     -- the game's paint swatch size; 6 x 3 cells
    -- The frame's tint reaches 40 past CampInfo and so does the card's (BLEED): 16 between the two tints.
    local PAD, TITLE_GAP, BLEED = 18, 8, 40
    local OUTSIDE = BLEED + 16 + BLEED
    local CELL = SWATCH + 4                   -- the orange frame is 2 wide on each side
    local CARD_W = PAD * 2 + COLUMNS * CELL + (COLUMNS - 1) * GAP
    local CARD_H = PAD * 2 + 22 + TITLE_GAP + 3 * CELL + 2 * GAP
    -- The look lines (src/glyph.lua G.STEPS): label | control, as the stand panel's rows (its slider box is 240 x 42 once its bar
    -- is narrowed by 220, its selector cells CELL + 4 tall).
    local LINE_H, LINE_GAP, LABEL_W, LABEL_GAP, SLIDER_W, SLIDER_H, SLIDER_SHRINK = 44, 4, 104, 8, 240, 42, 220
    local LOOK_W = LABEL_W + LABEL_GAP + SLIDER_W
    local WIDE_W = PAD * 2 + LOOK_W
    local DARK = {R = 0.196, G = 0.231, B = 0.239, A = 1}    -- the selector cell's back (the stand panel's)
    local FIELDS = {'size', 'height', 'brightness'}
    local FIELD_WORDS = {size = 'lookSize', height = 'lookHeight', brightness = 'lookBrightness'}
    -- The glyph section under the colours: a second title line and 17 cells (Off + 16 shapes) in the same grid.
    local SECTION_GAP = 10
    local SECTION_H = SECTION_GAP + 22 + TITLE_GAP + 3 * CELL + 2 * GAP
    local LOOK_H = SECTION_GAP + 4 * LINE_H + 3 * LINE_GAP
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
    local Right, Bottom, Left = 3, 3, 1                      -- EHorizontalAlignment / EVerticalAlignment
    local ScaleToFitX, DownOnly = 3, 1                       -- EStretch, EStretchDirection
    local PENDING, NOTE = 5, 6               -- seconds a clicked colour (or glyph, or look) and a locked note show
    local DRAG_STALE = 30                    -- seconds after which a slider that never reported its let-go is no longer "held"
    local ORANGE = {R = 1, G = 0.486, B = 0, A = 1}   -- the game's selection frame (#FF7C00)
    local Visible, Collapsed, Hidden, SelfHitTestInvisible = 0, 1, 2, 4
    local Fill, Center = 0, 2
    local handle, lockHandle, hooks, screens, swatches = nil, nil, {}, {}, {}
    local handles, controls = {}, {}     -- the slider and cell classes by path; our sliders and cells by full name
    local serial = 0
    local tag = string.format('%x%04x', os.time() % 0x10000, math.random(0, 0xFFFF))
    local clock = E.clock or os.time
    local said = {}

    local function read(fn)
        local ok, value = pcall(fn)
        if ok then return value end
    end
    local function once(key, message)
        if not said[key] then said[key] = true; E.log(message) end
    end
    local function fullName(w) return E.valid(w) and read(function() return w:GetFullName() end) end
    local function object(path) return E.objects.find(path) end
    local function words()
        return E.colorTexts(E.culture and read(E.culture) or 'en')
    end
    -- The game's slider and selector cell classes: kept with their full names, loaded by the timer, checked before each use.
    local function have(path)
        local h = handles[path]
        if h and E.valid(h.object) and read(function() return h.object:GetFullName() end) == h.name then return h.object end
    end
    -- A world's switch (World Settings; E.worldOn is main.lua's: the world's line, else config.lua's; on a guest config.lua's only, the server's switch being its records).
    local function colorsOn()
        if E.worldOn then return E.worldOn('baseColors') end
        return E.config.baseColors ~= false
    end
    local function class()
        if handle and E.valid(handle.object) and read(function() return handle.object:GetFullName() end) == handle.name then return handle.object end
    end
    local function lockTexture()
        if lockHandle and E.valid(lockHandle.object) and read(function() return lockHandle.object:GetFullName() end) == lockHandle.name then return lockHandle.object end
    end
    -- From the timer only: LoadAsset gives the class (and the lock) in memory or loads it.
    function U.load()
        if not class() then
            local h = LoadAsset(swatchPath)
            handle = E.valid(h) and {object = h, name = read(function() return h:GetFullName() end)} or nil
        end
        if E.glyph and E.glyph.STEPS then
            for _, path in ipairs({sliderPath, cellPath}) do
                if not have(path) then
                    local h = read(function() return LoadAsset(path) end)
                    handles[path] = E.valid(h) and {object = h, name = read(function() return h:GetFullName() end)} or nil
                end
            end
        end
        if not lockTexture() then
            local h = read(function() return LoadAsset(LOCK) end)
            lockHandle = E.valid(h) and {object = h, name = read(function() return h:GetFullName() end)} or nil
            if not lockHandle then once('no lock', 'base colours: the game\'s lock icon did not load; locked cells are greyed only') end
        end
    end
    local function make(S, path, name)
        serial = serial + 1
        local w = StaticConstructObject(object(path), S.screen.WidgetTree, FName('GG_Colors_' .. tag .. '_' .. name .. '_' .. serial))
        assert(E.valid(w), 'Cannot create ' .. name)
        return w
    end
    local function native(S, name) return make(S, '/Script/UMG.' .. name, name) end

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
        return S.palbox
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
    local function build(S)
        local screen = S.screen
        local campInfo = campInfoOf(screen)
        local example = read(function() return screen.WBP_IngameMenu_MissionLevelEffect_1.Text_Efefct end)
        if not E.valid(campInfo) or not E.valid(example) then once('no camp info', 'base colours: the base screen\'s centre panel was not found; no picker'); return false end
        -- What an earlier Lua load left here (a reload keeps the pooled screen): taken away, never doubled.
        for i = (read(function() return campInfo:GetChildrenCount() end) or 0) - 1, 0, -1 do
            local c = read(function() return campInfo:GetChildAt(i) end)
            local n = E.valid(c) and read(function() return c:GetFName():ToString() end) or ''
            if n:find('^GG_Colors_') then c:RemoveFromParent() end
        end
        local panel = native(S, 'VerticalBox')
        -- A line of text dressed as the game's own (the first title, and the glyph section's).
        local function newTitle(name)
            serial = serial + 1
            local w = StaticConstructObject(example:GetClass(), screen.WidgetTree, FName('GG_Colors_' .. tag .. '_' .. name .. '_' .. serial))
            assert(E.valid(w), 'Cannot create the ' .. name)
            w:SetFont(example.Font)
            read(function() w:SetColorAndOpacity(example.ColorAndOpacity) end)
            read(function() w.FontSizeOverride_VeryLarge = example.FontSizeOverride_VeryLarge end)
            w:SetText(FText(''))
            return w
        end
        -- A title line in a box as wide as the grid: a longer line is scaled down to that width (PK's capture, 12 Dec:
        -- "Have a second player in your guild to unlock it" was cut at the card's edge), a short one keeps its size.
        local function titleBox(w, width)
            local size = native(S, 'SizeBox')
            size:SetWidthOverride(width or COLUMNS * CELL + (COLUMNS - 1) * GAP)
            local scale = native(S, 'ScaleBox')
            scale:SetStretch(ScaleToFitX)
            scale:SetStretchDirection(DownOnly)
            local slot = scale:AddChild(w)
            read(function() slot:SetHorizontalAlignment(Left) end)
            size:AddChild(scale)
            return size
        end
        local title = newTitle('Title')
        panel:AddChildToVerticalBox(titleBox(title)):SetPadding({Left = 0, Top = 0, Right = 0, Bottom = TITLE_GAP})
        -- One cell of a grid: the game's swatch in an overlay with the orange frame under it (and, for a glyph, the
        -- shape's picture on top). Returns the item and the overlay; the caller registers the swatch.
        local function cell(color, withImage, lockable)
            local swatch = object('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(screen, class(), screen:GetOwningPlayer())
            assert(E.valid(swatch), 'Cannot create a swatch')
            swatch:SetColor(color)
            local frame = native(S, 'Image')
            frame:SetColorAndOpacity(ORANGE)
            frame:SetVisibility(Collapsed)
            local overlay = native(S, 'Overlay')
            local f = overlay:AddChildToOverlay(frame); f:SetHorizontalAlignment(Fill); f:SetVerticalAlignment(Fill)
            local s = overlay:AddChildToOverlay(swatch); s:SetPadding({Left = 2, Top = 2, Right = 2, Bottom = 2})
            local image
            if withImage then
                -- Collapsed until the 1 s timer has set a picture: an Image without one draws a plain white box.
                image = native(S, 'Image')
                image:SetVisibility(Collapsed)
                read(function() image.Brush.ImageSize = {X = SWATCH, Y = SWATCH} end)
                local i = overlay:AddChildToOverlay(image)
                i:SetHorizontalAlignment(Fill); i:SetVerticalAlignment(Fill)
                i:SetPadding({Left = 2, Top = 2, Right = 2, Bottom = 2})
            end
            local lock
            if lockable then
                -- collapsed until the timer has set the game's lock on it, and while the cell is free
                lock = native(S, 'Image')
                lock:SetVisibility(Collapsed)
                lock:SetColorAndOpacity(LOCK_TINT)
                local l = overlay:AddChildToOverlay(lock)
                l:SetHorizontalAlignment(Right); l:SetVerticalAlignment(Bottom)
                l:SetPadding({Left = 0, Top = 0, Right = 1, Bottom = 1})
            end
            return {swatch = swatch, frame = frame, image = image, lock = lock}, overlay
        end
        -- Cells 0..last in rows of COLUMNS under `parent`; make(index) gives (item, overlay).
        local function grid(parent, last, make)
            local line
            for index = 0, last do
                if index % COLUMNS == 0 then
                    line = native(S, 'HorizontalBox')
                    parent:AddChildToVerticalBox(line):SetPadding({Left = 0, Top = 0, Right = 0, Bottom = GAP})
                end
                local _, overlay = make(index)
                line:AddChildToHorizontalBox(overlay):SetPadding({Left = 0, Top = 0, Right = (index % COLUMNS) < COLUMNS - 1 and GAP or 0, Bottom = 0})
            end
        end
        S.items, S.glyphItems = {}, nil
        grid(panel, #C.COLORS, function(index)
            local l = C.linear(index)
            local item, overlay = cell({R = l[1], G = l[2], B = l[3], A = 1}, false, index > 0)
            S.items[index] = item
            swatches[fullName(item.swatch)] = {screen = S.name, index = index}
            return item, overlay
        end)
        -- The glyph section, built only where the mod has glyphs; shown when the Palbox carries a record.
        S.section, S.glyphTitle = nil, nil
        if E.glyph and E.glyph.LIST then
            local section = native(S, 'VerticalBox')
            panel:AddChildToVerticalBox(section):SetPadding({Left = 0, Top = SECTION_GAP, Right = 0, Bottom = 0})
            S.glyphTitle = newTitle('GlyphTitle')
            section:AddChildToVerticalBox(titleBox(S.glyphTitle)):SetPadding({Left = 0, Top = 0, Right = 0, Bottom = TITLE_GAP})
            S.glyphItems = {}
            grid(section, #E.glyph.LIST, function(index)
                local item, overlay = cell(GLASS, index > 0, index > 1)
                S.glyphItems[index] = item
                swatches[fullName(item.swatch)] = {screen = S.name, index = index, kind = 'glyph'}
                return item, overlay
            end)
            section:SetVisibility(Collapsed)
            S.section = section
        end
        -- The look lines, built only where the mod has them and the game's slider and cell classes are in memory; shown when the
        -- base has a glyph (a shape above 0).
        S.lookPanel, S.lookItems = nil, nil
        if E.glyph and E.glyph.STEPS and have(sliderPath) and have(cellPath) then
            local look = native(S, 'VerticalBox')
            panel:AddChildToVerticalBox(look):SetPadding({Left = 0, Top = SECTION_GAP, Right = 0, Bottom = 0})
            S.lookItems = {}
            local lib = object('/Script/UMG.Default__WidgetBlueprintLibrary')
            local function line(name, control, last)
                local row = native(S, 'HorizontalBox')
                local label = newTitle('Look' .. name)
                local l = row:AddChildToHorizontalBox(titleBox(label, LABEL_W))
                l:SetVerticalAlignment(Center); l:SetPadding({Left = 0, Top = 0, Right = LABEL_GAP, Bottom = 0})
                local c = row:AddChildToHorizontalBox(control)
                c:SetVerticalAlignment(Center); c:SetHorizontalAlignment(Right)
                look:AddChildToVerticalBox(row):SetPadding({Left = 0, Top = 0, Right = 0, Bottom = last and 0 or LINE_GAP})
                return label
            end
            for _, field in ipairs(FIELDS) do
                local steps = E.glyph.STEPS[field]
                local w = lib:Create(screen, have(sliderPath), screen:GetOwningPlayer())
                assert(E.valid(w), 'Cannot create the ' .. field .. ' slider')
                w:SetValueInt(0, 0, #steps - 1)
                -- Its bar is three fixed slots: narrowed to fit the line (as the stand panel does).
                for _, part in ipairs({w.Slider, w.ProgressBar, read(function() return w.Slider:GetParent() end)}) do
                    local slot = E.valid(part) and read(function() return part.Slot end)
                    if E.valid(slot) then
                        read(function() local size = slot:GetSize(); slot:SetSize({X = size.X - SLIDER_SHRINK, Y = size.Y}) end)
                    end
                end
                read(function() w.BP_PalTextBlock_Value:SetFont(example.Font) end)
                local box = native(S, 'SizeBox')
                box:SetWidthOverride(SLIDER_W); box:SetHeightOverride(SLIDER_H)
                box:AddChild(w)
                local item = {slider = w, field = field, steps = steps}
                item.label = line(field, box)
                S.lookItems[field] = item
                controls[fullName(w)] = {screen = S.name, kind = 'slider', field = field, item = item}
            end
            -- Faces you: two selector cells (the stand panel's idiom), the chosen one framed in orange.
            local pair = native(S, 'HorizontalBox')
            local face = {}
            for i, value in ipairs({true, false}) do
                local cell = lib:Create(screen, have(cellPath), screen:GetOwningPlayer())
                assert(E.valid(cell), 'Cannot create a switch cell')
                cell:SetEnableClick(true)
                cell.IsEnableCheckBox = false     -- a click never ticks it; the handler sets the state
                local tick = read(function() return cell.PalCheckBox end)
                if E.valid(tick) then tick:SetVisibility(Hidden) end
                local overlay = native(S, 'Overlay')
                local frame, back = native(S, 'Image'), native(S, 'Image')
                frame:SetColorAndOpacity(ORANGE); back:SetColorAndOpacity(DARK)
                frame:SetVisibility(Collapsed); back:SetVisibility(3)
                local f = overlay:AddChildToOverlay(frame); f:SetHorizontalAlignment(Fill); f:SetVerticalAlignment(Fill)
                local b = overlay:AddChildToOverlay(back); b:SetHorizontalAlignment(Fill); b:SetVerticalAlignment(Fill)
                b:SetPadding({Left = 2, Top = 2, Right = 2, Bottom = 2})
                local label = newTitle(value and 'FaceOn' or 'FaceOff')
                label:SetVisibility(3)
                local t = overlay:AddChildToOverlay(label); t:SetHorizontalAlignment(Center); t:SetVerticalAlignment(Center)
                local c = overlay:AddChildToOverlay(cell); c:SetHorizontalAlignment(Fill); c:SetVerticalAlignment(Fill)
                local box = native(S, 'SizeBox')
                box:SetWidthOverride(60); box:SetHeightOverride(LINE_H)
                box:AddChild(overlay)
                pair:AddChildToHorizontalBox(box):SetPadding({Left = i == 1 and 0 or 4, Top = 0, Right = 0, Bottom = 0})
                face[value] = {frame = frame, label = label}
                controls[fullName(cell)] = {screen = S.name, kind = 'face', value = value}
            end
            S.lookItems.face = face
            S.lookItems.faceLabel = line('Face', pair, true)
            look:SetVisibility(Collapsed)
            S.lookPanel = look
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
            dot:SetColorAndOpacity({R = 0.890625, G = 0.887069, B = 0.881348, A = 1})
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
        slot:SetSize({X = CARD_W, Y = CARD_H})
        slot:SetPosition({X = -OUTSIDE - CARD_W, Y = 0})
        S.panel, S.panelName, S.title, S.slot, S.shown = card, fullName(card), title, slot, {}
        return true
    end
    local function set(S, key, value, apply)
        if S.shown[key] ~= value then apply(value); S.shown[key] = value end
    end
    -- The colour shown: a click waiting for the server, else the record's.
    -- `field` is 'wish' for the colour and 'glyphWish' for the glyph.
    local function chosen(S, field, index, now)
        local w = S[field]
        if w and w.key == S.key then
            if w.index == index or now - w.at > PENDING then S[field] = nil else return w.index end
        end
        return index
    end
    function U.paint(S, now)
        now = now or clock()
        local palbox = baseOf(S)
        local index, mask = nil, nil
        if colorsOn() and E.valid(palbox) then index, mask = C.of(palbox) end
        if not index then
            if E.valid(S.panel) then set(S, 'panel', Collapsed, function(v) S.panel:SetVisibility(v) end) end
            return
        end
        if not (E.valid(S.panel) and fullName(S.panel) == S.panelName) then
            if not class() or not build(S) then return end
        end
        set(S, 'panel', SelfHitTestInvisible, function(v) S.panel:SetVisibility(v) end)
        local t = words()
        local shown = chosen(S, 'wish', index, now)
        local line = string.format(t.named, t.names[shown + 1])
        if S.note and S.note.key == S.key and now - S.note.at <= NOTE then line = S.note.text else S.note = nil end
        set(S, 'title', line, function(v) S.title:SetText(FText(v)) end)
        for i, item in pairs(S.items) do
            set(S, 'frame' .. i, i == shown, function(v) item.frame:SetVisibility(v and SelfHitTestInvisible or Collapsed) end)
            local free = C.unlocked(mask, i) and true or false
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
        -- The glyph section: with a record, the second title and the cells; without one, collapsed and the colour-only height.
        local shape, gmask, record = nil, nil, nil
        if S.section and E.glyph and E.valid(palbox) and read(E.glyph.enabled) then shape, gmask, record = E.glyph.of(palbox) end
        -- the look lines come with a glyph: the card is wider and taller then
        local looks = shape ~= nil and shape > 0 and S.lookPanel ~= nil
        local width, height = looks and WIDE_W or CARD_W, CARD_H + (shape and SECTION_H or 0) + (looks and LOOK_H or 0)
        set(S, 'size', width .. 'x' .. height, function()
            S.slot:SetSize({X = width, Y = height})
            S.slot:SetPosition({X = -OUTSIDE - width, Y = 0})   -- the card's right edge stays where it was
        end)
        if S.section then set(S, 'section', shape and Visible or Collapsed, function(v) S.section:SetVisibility(v) end) end
        if S.lookPanel then set(S, 'look', looks and Visible or Collapsed, function(v) S.lookPanel:SetVisibility(v) end) end
        if not shape then return end
        local gshown = chosen(S, 'glyphWish', shape, now)
        local gline = string.format(t.glyphNamed, gshown == 0 and t.glyphOff or t.glyphs[gshown])
        if S.glyphNote and S.glyphNote.key == S.key and now - S.glyphNote.at <= NOTE then gline = S.glyphNote.text else S.glyphNote = nil end
        set(S, 'glyphTitle', gline, function(v) S.glyphTitle:SetText(FText(v)) end)
        -- The pictures wear the colour shown on the card; a locked one is grey. The picture sits over the swatch (a sibling
        -- in its overlay), so it is dimmed with it: a locked glyph read as earned (PK, 12 Dec: "all my glyph are unlocked").
        for i = 0, #S.glyphItems do
            local item = S.glyphItems[i]
            local free = E.glyph.unlocked(gmask, i) and true or false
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
                set(S, 'glock' .. i, not free and item.lockName ~= nil, function(v) item.lock:SetVisibility(v and SelfHitTestInvisible or Collapsed) end)
            end
        end
        if looks then U.paintLook(S, record or E.glyph.defaultLook(), t, now) end
    end
    -- What a slider shows for one of its steps: "12 m", "25 m", "100 %".
    local function shown(field, value) return field == 'brightness' and (value .. ' %') or (value .. ' m') end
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
    -- mouse is left alone (its let-go sends it).
    function U.paintLook(S, record, t, now)
        local look = chosenLook(S, record, now)
        local texts = E.texts and E.texts() or {on = 'On', off = 'Off'}
        for _, field in ipairs(FIELDS) do
            local item = S.lookItems[field]
            local info = controls[fullName(item.slider)]
            set(S, 'lw' .. field, t[FIELD_WORDS[field]], function(v) item.label:SetText(FText(v)) end)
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
    -- A look asked of the server: the whole look in one message, shown at once until the record agrees.
    local function askLook(S, look, now)
        local net = S.screen:GetOwningPlayer().Transmitter:GetMapObject()
        net:RequestRepair_ToServer(E.glyph.encodeLook(S.fingerprint, E.glyph.lookCode(look)))
        S.lookWish = {key = S.key, look = look, at = now}
        E.log(string.format('base glyphs: asked for the look %s m across, %s m up, %s %%, faces you: %s', tostring(look.size),
            tostring(look.height), tostring(look.brightness), tostring(look.face)))
        U.paint(S, now)
        return true
    end
    -- The look on the card now (wish included) and what the record says, for a change made on a control.
    local function lookNow(S, now)
        local palbox = baseOf(S)
        local shape, record = nil, nil
        if E.glyph and E.valid(palbox) and read(E.glyph.enabled) then shape, _, record = E.glyph.of(palbox) end
        if not shape or shape == 0 or not S.fingerprint then return end
        return chosenLook(S, record or E.glyph.defaultLook(), now)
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
        local look = lookNow(S, now)
        if not look then return false end
        local value = info.item.steps[at + 1]
        if look[info.field] == value then return false end
        local ask = {size = look.size, height = look.height, brightness = look.brightness, face = look.face}
        ask[info.field] = value
        return askLook(S, ask, now)
    end
    -- On or Off clicked.
    function U.clickFace(cell, now)
        local info, S = ours(cell, 'face')
        if not info then return false end
        now = now or clock()
        local look = lookNow(S, now)
        if not look or look.face == info.value then return false end
        return askLook(S, {size = look.size, height = look.height, brightness = look.brightness, face = info.value}, now)
    end
    -- A glyph cell let go: name the deed when it is not earned, else ask the server for it.
    local function clickGlyph(S, info, now)
        local palbox = baseOf(S)
        local shape, mask = nil, nil
        if E.glyph and E.valid(palbox) then shape, mask = E.glyph.of(palbox) end
        if not shape or not S.fingerprint then return false end
        local t = words()
        if not E.glyph.unlocked(mask, info.index) then
            S.glyphNote = {key = S.key, at = now, text = string.format(t.glyphLocked, t.glyphDeeds[info.index])}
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
    -- A swatch let go: ask the server, or name the research when the guild has not done it.
    function U.click(swatch, now)
        local info = swatches[fullName(swatch)]
        local S = info and screens[info.screen]
        if not S or not E.valid(S.screen) or fullName(S.screen) ~= S.name then return false end
        now = now or clock()
        if info.kind == 'glyph' then return clickGlyph(S, info, now) end
        local palbox = baseOf(S)
        local index, mask = nil, nil
        if E.valid(palbox) then index, mask = C.of(palbox) end
        if not index or not S.fingerprint then return false end
        local t = words()
        if not C.unlocked(mask, info.index) then
            S.note = {key = S.key, at = now, text = string.format(t.locked, t.names[info.index + 1])}
            U.paint(S, now)
            return false
        end
        if chosen(S, 'wish', index, now) == info.index then return false end
        local net = S.screen:GetOwningPlayer().Transmitter:GetMapObject()
        net:RequestRepair_ToServer(C.encode(S.fingerprint, info.index))
        S.wish, S.note = {key = S.key, index = info.index, at = now}, nil
        E.log('base colours: asked for ' .. (info.index == 0 and 'the game\'s teal' or C.COLORS[info.index].name))
        U.paint(S, now)
        return true
    end

    local function screenState(screen)
        local name = fullName(screen)
        if not name then return end
        local S = screens[name]
        if not S or not E.valid(S.screen) then S = {screen = screen, name = name, shown = {}}; screens[name] = S end
        return S
    end
    local function hook(path, callback)
        if hooks[path] or not E.valid(object(path)) then return end
        RegisterHook(path, callback)
        hooks[path] = true
    end
    -- The screen's own calls (as src/ui.lua): OnSetup at every opening, Construct when its Slate is built.
    function U.installHooks()
        for _, event in ipairs({'OnSetup', 'Construct'}) do
            hook(screenPath .. ':' .. event, function(context)
                local screen = context:get()
                E.guard('base colour picker', function()
                    local S = screenState(screen)
                    if S then U.paint(S) end
                end)
            end)
        end
        if class() then
            hook(swatchPath .. released, function(context)
                local swatch = context:get()
                -- The game's paint menu uses the same class: only this picker's swatches answer.
                E.guard('base colour click', function() if swatches[fullName(swatch)] then U.click(swatch) end end)
            end)
        end
        -- The look lines' slider and cell: World Settings and the stand panel hook the same classes (UE4SS keeps every callback),
        -- so each answers only its own widgets, told apart by full name.
        if have(sliderPath) then
            for event, act in pairs({[capBegin] = U.grab, [moved] = U.moved, [capEnd] = U.release}) do
                hook(sliderPath .. event, function(context)
                    local slider = context:get()
                    E.guard('base glyph look slider', function() act(slider) end)
                end)
            end
        end
        if have(cellPath) then
            hook(cellPath .. clicked, function(context)
                local cell = context:get()
                E.guard('base glyph look switch', function() U.clickFace(cell) end)
            end)
        end
    end
    -- The glyph pictures, from the 1 s timer only (an import is never done inside a hook): each cell's brush is set once
    -- its texture exists, and again if the texture's full name changes (it was imported anew).
    local function setIcons(S, context)
        if not (S.glyphItems and E.glyph and E.glyph.icon and E.valid(S.screen)) then return end
        -- only once the section shows: a client with glyphs off, or on a server without them, never imports the pictures
        if not (S.shown and S.shown.section == Visible) then return end
        for i = 1, #S.glyphItems do
            local item = S.glyphItems[i]
            local texture = read(function() return E.glyph.icon(i, context) end)
            local name = fullName(texture)
            if name and item.iconName ~= name and E.valid(item.image) then
                -- the name is kept only once the brush is set: a failed call is tried again next second, and the
                -- Image stays collapsed meanwhile (one without a brush draws a white box)
                if read(function() item.image:SetBrushFromTexture(texture, false); return true end) then
                    item.iconName = name
                    read(function() item.image.Brush.ImageSize = {X = SWATCH, Y = SWATCH} end)   -- the slot sizes it anyway
                end
            end
        end
    end
    -- The game's lock on every lockable cell, from the 1 s timer: set once the texture is in, again if it was loaded anew.
    local function setLocks(S)
        local texture = lockTexture()
        local name = texture and lockHandle.name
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
    local dedicated
    function U.refresh(now)
        local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
        local context = list and list[1]
        if dedicated == nil then
            if not E.valid(context) then return end
            dedicated = read(function() return E.runtime.isDedicated(context) end) == true
        end
        if dedicated or not colorsOn() then return end
        U.load()
        U.installHooks()
        now = now or clock()
        for _, screen in ipairs(E.objects.all('WBP_IngameMenu_Mission_C')) do
            local S = screenState(screen)
            if S and read(function() return screen:IsActivated() end) then
                E.guard('base glyph icons', function() setIcons(S, context) end)
                E.guard('base colour locks', function() setLocks(S) end)
                E.guard('base colour picker', function() U.paint(S, now) end)
            end
        end
        for name, S in pairs(screens) do
            if not E.valid(S.screen) or fullName(S.screen) ~= name then screens[name] = nil end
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
