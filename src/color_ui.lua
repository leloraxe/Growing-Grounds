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
return function(E)
    local U = {}
    local C = E.colors
    local ui = '/Game/Pal/Blueprint/UI/UserInterface/'
    local screenPath = ui .. 'IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C'
    local swatchPath = ui .. 'InGame/Construction/WBP_IngameConstruction_Paint_ColorPreset.WBP_IngameConstruction_Paint_ColorPreset_C'
    local released = ':BndEvt__WBP_IngameConstruction_Paint_ColorPreset_WBP_PalInvisibleButton_K2Node_ComponentBoundEvent_0_OnButtonReleased__DelegateSignature'
    U.screenPath, U.swatchPath = screenPath, swatchPath
    -- A card of its own just left of the base screen's frame, its top on the frame's top: inside the frame the game's
    -- circuit lines run across the free corner and the task box sits under it (seen in game, 12 Dec). The card wears
    -- the frame's own background (its blur, its MI_UI_Menu_BGGrd_1 brush at 0.85, its four corner dots).
    local SWATCH, GAP, COLUMNS = 36, 4, 6     -- the game's paint swatch size; 6 x 3 cells
    local PAD, TITLE_GAP, OUTSIDE = 18, 8, 56 -- card padding; the frame's background reaches 40 past CampInfo, + 16
    local CELL = SWATCH + 4                   -- the orange frame is 2 wide on each side
    local CARD_W = PAD * 2 + COLUMNS * CELL + (COLUMNS - 1) * GAP
    local CARD_H = PAD * 2 + 22 + TITLE_GAP + 3 * CELL + 2 * GAP
    local PENDING, NOTE = 5, 6               -- seconds a clicked colour and a locked note show
    local ORANGE = {R = 1, G = 0.486, B = 0, A = 1}   -- the game's selection frame (#FF7C00)
    local Visible, Collapsed, Hidden, SelfHitTestInvisible = 0, 1, 2, 4
    local Fill = 0
    local handle, hooks, screens, swatches = nil, {}, {}, {}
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
    local function class()
        if handle and E.valid(handle.object) and read(function() return handle.object:GetFullName() end) == handle.name then return handle.object end
    end
    -- From the timer only: LoadAsset gives the class in memory or loads it.
    function U.load()
        if class() then return end
        local h = LoadAsset(swatchPath)
        handle = E.valid(h) and {object = h, name = read(function() return h:GetFullName() end)} or nil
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
        local title = StaticConstructObject(example:GetClass(), screen.WidgetTree, FName('GG_Colors_' .. tag .. '_Title_' .. serial))
        serial = serial + 1
        assert(E.valid(title), 'Cannot create the title')
        title:SetFont(example.Font)
        read(function() title:SetColorAndOpacity(example.ColorAndOpacity) end)
        read(function() title.FontSizeOverride_VeryLarge = example.FontSizeOverride_VeryLarge end)
        title:SetText(FText(''))
        panel:AddChildToVerticalBox(title):SetPadding({Left = 0, Top = 0, Right = 0, Bottom = TITLE_GAP})
        S.items = {}
        local line
        for index = 0, #C.COLORS do
            if index % COLUMNS == 0 then
                line = native(S, 'HorizontalBox')
                panel:AddChildToVerticalBox(line):SetPadding({Left = 0, Top = 0, Right = 0, Bottom = GAP})
            end
            local swatch = object('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(screen, class(), screen:GetOwningPlayer())
            assert(E.valid(swatch), 'Cannot create a swatch')
            local l = C.linear(index)
            swatch:SetColor({R = l[1], G = l[2], B = l[3], A = 1})
            local frame = native(S, 'Image')
            frame:SetColorAndOpacity(ORANGE)
            frame:SetVisibility(Collapsed)
            local overlay = native(S, 'Overlay')
            local f = overlay:AddChildToOverlay(frame); f:SetHorizontalAlignment(Fill); f:SetVerticalAlignment(Fill)
            local s = overlay:AddChildToOverlay(swatch); s:SetPadding({Left = 2, Top = 2, Right = 2, Bottom = 2})
            line:AddChildToHorizontalBox(overlay):SetPadding({Left = 0, Top = 0, Right = (index % COLUMNS) < COLUMNS - 1 and GAP or 0, Bottom = 0})
            S.items[index] = {swatch = swatch, frame = frame}
            swatches[fullName(swatch)] = {screen = S.name, index = index}
        end
        local card = native(S, 'CanvasPanel')
        local function fill(widget)
            local f = card:AddChildToCanvas(widget)
            f:SetAnchors({Minimum = {X = 0, Y = 0}, Maximum = {X = 1, Y = 1}})
            f:SetOffsets({Left = 0, Top = 0, Right = 0, Bottom = 0})
        end
        local blur = native(S, 'BackgroundBlur')
        read(function() blur:SetBlurStrength(8) end)
        fill(blur)
        local material = nil
        for i = 0, (read(function() return campInfo:GetChildrenCount() end) or 0) - 1 do
            local c = read(function() return campInfo:GetChildAt(i) end)
            if E.valid(c) and read(function() return c:GetFName():ToString() end) == 'InfoBase' then
                material = read(function() return c.Brush.ResourceObject end)
            end
        end
        if E.valid(material) then
            local back = native(S, 'Image')
            read(function() back:SetBrushFromMaterial(material) end)
            back:SetRenderOpacity(0.85)
            back:SetVisibility(SelfHitTestInvisible)
            fill(back)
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
        S.panel, S.panelName, S.title, S.shown = card, fullName(card), title, {}
        return true
    end
    local function set(S, key, value, apply)
        if S.shown[key] ~= value then apply(value); S.shown[key] = value end
    end
    -- The colour shown: a click waiting for the server, else the record's.
    local function chosen(S, index, now)
        local w = S.wish
        if w and w.key == S.key then
            if w.index == index or now - w.at > PENDING then S.wish = nil else return w.index end
        end
        return index
    end
    function U.paint(S, now)
        now = now or clock()
        local palbox = baseOf(S)
        local index, mask = nil, nil
        if E.config.baseColors ~= false and E.valid(palbox) then index, mask = C.of(palbox) end
        if not index then
            if E.valid(S.panel) then set(S, 'panel', Collapsed, function(v) S.panel:SetVisibility(v) end) end
            return
        end
        if not (E.valid(S.panel) and fullName(S.panel) == S.panelName) then
            if not class() or not build(S) then return end
        end
        set(S, 'panel', SelfHitTestInvisible, function(v) S.panel:SetVisibility(v) end)
        local t = words()
        local shown = chosen(S, index, now)
        local line = string.format(t.named, t.names[shown + 1])
        if S.note and S.note.key == S.key and now - S.note.at <= NOTE then line = S.note.text else S.note = nil end
        set(S, 'title', line, function(v) S.title:SetText(FText(v)) end)
        for i, item in pairs(S.items) do
            set(S, 'frame' .. i, i == shown, function(v) item.frame:SetVisibility(v and SelfHitTestInvisible or Collapsed) end)
            set(S, 'dim' .. i, C.unlocked(mask, i), function(v) item.swatch:SetRenderOpacity(v and 1 or 0.3) end)
        end
    end
    -- A swatch let go: ask the server, or name the research when the guild has not done it.
    function U.click(swatch, now)
        local info = swatches[fullName(swatch)]
        local S = info and screens[info.screen]
        if not S or not E.valid(S.screen) or fullName(S.screen) ~= S.name then return false end
        now = now or clock()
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
        if chosen(S, index, now) == info.index then return false end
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
    end
    local dedicated
    function U.refresh(now)
        if dedicated == nil then
            local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
            local context = list and list[1]
            if not E.valid(context) then return end
            dedicated = read(function() return E.runtime.isDedicated(context) end) == true
        end
        if dedicated or E.config.baseColors == false then return end
        U.load()
        U.installHooks()
        now = now or clock()
        for _, screen in ipairs(E.objects.all('WBP_IngameMenu_Mission_C')) do
            local S = screenState(screen)
            if S and read(function() return screen:IsActivated() end) then
                E.guard('base colour picker', function() U.paint(S, now) end)
            end
        end
        for name, S in pairs(screens) do
            if not E.valid(S.screen) or fullName(S.screen) ~= name then screens[name] = nil end
        end
        for name, info in pairs(swatches) do
            if not screens[info.screen] then swatches[name] = nil end
        end
    end
    return U
end
