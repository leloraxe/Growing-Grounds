-- Monitoring Stand screen (WBP_IngameMenu_Monitoring), as PK approved on a mockup (2026-12-11): the game's
-- four pace buttons in a 2 x 2 grid on the left, its "Demand ... work" line and its effects table under
-- them, all the game's own widgets at their own sizes, only moved; and a scrolling column on the right
-- with the base's settings, one line each: the lowest wild Pal level to fight, Lucky Pals, the SAN to rest
-- under (the iron stand and up), and the work hours of the whole base or of one group, as 24 game work
-- cells (tick = work, X = break, the game's own meaning).
-- Values come from the four hidden records the server keeps on the base's Palbox (src/stand.lua,
-- X.readRecords); a change goes to the server as one setting message on the same RPC as the groups
-- (X.encodeSetting) and shows at once, from the client's pending wish, until the records agree (5 s at most).
-- Without a readable head record (an older server, or a Palbox out of relevancy) the whole screen stays
-- vanilla. The panel is drawn in the frame the game fills the screen (post-hooks on OnSetup and Construct);
-- the game's slider and work cell are not in memory when the screen opens, so the 1 s timer loads them
-- (LoadAsset never runs inside a hook) and a hook that finds one missing draws on the next tick.
-- Gamepad: the pace buttons keep the game's own navigation; GG's controls are built for the mouse. A focused
-- slider moved by keys still sends its value (P.keyed), and a focused cell answers its button as a click.
return function(E)
    local P = {}
    local X = E.stand
    local ui = '/Game/Pal/Blueprint/UI/UserInterface/'
    local screenPath = ui .. 'IngameMenu/Monitoring/WBP_IngameMenu_Monitoring.WBP_IngameMenu_Monitoring_C'
    local sliderPath = ui .. 'MainMenu/Option/WBP_OptionSettings_ListContentSlider.WBP_OptionSettings_ListContentSlider_C'
    local cellPath = ui .. 'IngameMenu/WorkSuitabilityPreference/WBP_WorkSuitabilityPreference_CheckBox_0.WBP_WorkSuitabilityPreference_CheckBox_0_C'
    local released = ':BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_2_OnMouseCaptureEndEvent__DelegateSignature'
    local grabbed = ':BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_1_OnMouseCaptureBeginEvent__DelegateSignature'
    local stepped = ':BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_0_OnFloatValueChangedEvent__DelegateSignature'
    local clicked = ':BndEvt__WBP_WorkSuitabilityPreference_CheckBox_0_WBP_PalInvisibleButton_0_K2Node_ComponentBoundEvent_0_CommonButtonBaseClicked__DelegateSignature'
    P.menuPath, P.sliderPath, P.cellPath = screenPath, sliderPath, cellPath
    -- Sizes, in the screen's own units (window coordinates: x right, y down from the window's top left).
    local WIN_W, WIN_H, WIN_H0 = 1040, 888, 660     -- the window grows by 228 px; nothing shrinks
    local CONTENT_H = 816                            -- its content frame, 588 in the game
    local ROW_X, ROW_Y, GAP, BUTTON_H = 24, 106, 24, 240   -- the first row in the content frame; the gap clears "(Current setting)"
    local LEFT_CENTER = 278                          -- the middle of the 472 px grid, window x
    local INFO_Y, TABLE_GAP = 678, 12                -- the "Demand" line, then the table, window y
    local RIGHT_X, RIGHT_W, TITLE_Y, LIST_Y = 540, 464, 128, 162
    local CELL, CELL_GAP, SLIDER_W, SLIDER_SHRINK = 32, 4, 240, 220
    local PENDING = 5                                -- seconds a clicked value shows before the server's own word
    local ORANGE = {R = 1, G = 0.486, B = 0, A = 1}  -- the game's selection frame (#FF7C00)
    local DARK = {R = 0.196, G = 0.231, B = 0.239, A = 1}
    local Visible, Collapsed, Hidden, SelfHitTestInvisible = 0, 1, 2, 4
    local Fill, Center, Right = 0, 2, 3               -- EHorizontalAlignment / EVerticalAlignment
    local handles, hooks, screens, cells, sliders, wishes = {}, {}, {}, {}, {}, {}
    local serial, said = 0, {}
    -- Widget names carry this load's tag: after a Lua reload the serials restart, and a name already used in a
    -- screen's widget tree would make the engine re-create that live widget in place.
    local tag = string.format('%x%04x', os.time() % 0x10000, math.random(0, 0xFFFF))
    local clock = E.clock or os.time

    local function read(fn)
        local ok, value = pcall(fn)
        if ok then return value end
    end
    local function once(key, message)
        if not said[key] then said[key] = true; E.log(message) end
    end
    local function nameOf(w) return w and read(function() return w:GetFName():ToString() end) end
    local function fullName(w) return E.valid(w) and read(function() return w:GetFullName() end) end
    local function live(S) return E.valid(S.screen) and fullName(S.screen) == S.name end
    local function object(path) return E.objects.find(path) end
    local function make(S, class, name)
        serial = serial + 1
        local w = StaticConstructObject(class, S.screen.WidgetTree, FName('GG_StandPanel_' .. tag .. '_' .. name .. '_' .. serial))
        assert(E.valid(w), 'Cannot create ' .. name)
        return w
    end
    local function native(S, name) return make(S, object('/Script/UMG.' .. name), name) end
    local probe

    -- The game's slider and work cell, kept as handles; each is checked before every use and asked for again
    -- once gone (the engine drops a class nothing holds). Only from a timer: never from a hook.
    -- A handle is kept with its full name: from one world to the next, IsValid says true again for some freed
    -- objects whose memory now holds others (JEU.md), and a Create on such a pointer crashes beyond pcall.
    local function have(path)
        local h = handles[path]
        if h and E.valid(h.object) and read(function() return h.object:GetFullName() end) == h.name then return h.object end
    end
    function P.load()
        for _, path in ipairs({sliderPath, cellPath}) do
            if not have(path) then
                -- LoadAsset gives the one in memory or loads it (0.2 ms); StaticFindObject on a /Game path
                -- costs 17 to 27 ms (JEU.md).
                local h = LoadAsset(path)
                handles[path] = E.valid(h) and {object = h, name = read(function() return h:GetFullName() end)} or nil
            end
        end
    end

    -- The screen's base ---------------------------------------------------------------------------
    local function baseOf(S)
        local model = read(function() return S.screen.PalWorkHardModel end)
        if not E.valid(model) then return end
        local id = read(function() local g = model:GetBaseCampIdBelongTo(); return {A = g.A, B = g.B, C = g.C, D = g.D} end)
        if not id then return end
        return model, X.key(id), X.fingerprint(id)
    end
    -- What the Palbox's records tell now: the settings, or nil and a word.
    local function records(S)
        local sceneClass = object('/Script/Engine.SceneComponent')
        if not E.valid(S.palbox) and S.key then
            local boxes = read(function() return E.preview.palboxes() end) or {}
            S.palbox = boxes[S.key]
        end
        if not E.valid(S.palbox) or not E.valid(sceneClass) then S.last = nil; return nil, 'palbox' end
        local list = {}
        for _, item in ipairs(read(function() return S.palbox:K2_GetComponentsByClass(sceneClass) end) or {}) do
            local c = read(function() return item:get() end)
            if E.valid(c) then list[#list + 1] = read(function() return c.RelativeLocation end) end
        end
        local s, why = X.readRecords(list)
        if s then S.last = s
        elseif why == 'head' then S.last = nil end   -- the server stopped serving this base: nothing to keep
        return s or S.last, why
    end

    -- The layout: the game's widgets, moved --------------------------------------------------------
    local function slotOf(w) return read(function() return w.Slot end) end
    local function remember(S, slot)
        -- Plain copies: a struct UE4SS returns is not kept for minutes (src/ui.lua does the same).
        local function xy(v) return v ~= nil and {X = v.X, Y = v.Y} or nil end
        local a = slot:GetAnchors()
        S.saved[#S.saved + 1] = {slot = slot,
            anchors = a ~= nil and {Minimum = xy(a.Minimum), Maximum = xy(a.Maximum)} or nil,
            alignment = xy(slot:GetAlignment()), position = xy(slot:GetPosition()), size = xy(slot:GetSize()),
            auto = slot:GetAutoSize() and true or false}
    end
    local function pin(slot, x, y, ax)
        slot:SetAutoSize(true)
        slot:SetAnchors({Minimum = {X = 0, Y = 0}, Maximum = {X = 0, Y = 0}})
        slot:SetAlignment({X = ax or 0, Y = 0})
        slot:SetPosition({X = x, Y = y})
    end
    local function buttons(S)
        local s = S.screen
        -- The screen's own variables (bpdump of WBP_IngameMenu_Monitoring_C; tests/fixtures/game_widgets.lua). A
        -- name the class lacks gives a dead object in UE4SS, not nil: seen in game on 2026-12-11 with WorkInfo.
        return {s.WBP_IngameMenu_Monitoring_WorkButton, s.WBP_IngameMenu_Monitoring_WorkButton1,
            s.WBP_IngameMenu_Monitoring_WorkButton2, s.WBP_IngameMenu_Monitoring_WorkButton3}
    end
    local function inRow2(b)
        local p = read(function() return b:GetParent() end)
        return E.valid(p) and (nameOf(p) or ''):find('^GG_PaceRow2') ~= nil
    end
    -- Done only when the layout reached its end and both buttons still sit in the second row: a layout stopped
    -- part way, or one the game undid, is done again (every step of it is safe to repeat).
    local function laidOut(S)
        local list = buttons(S)
        return S.laidOut == true and inRow2(list[3]) and inRow2(list[4])
    end
    -- The game's own selection after a button was rebuilt by its move (Destruct collapses it, Construct does
    -- not bring it back): only once the model gave the screen its level.
    local function reselect(S)
        if not E.valid(read(function() return S.screen.PalWorkHardModel end)) then return end
        local level = S.screen.WorkHardLevel
        for _, b in ipairs(buttons(S)) do b:ActiveSelect(b.WorkHardLevel == level) end
    end
    function P.layout(S)
        if laidOut(S) then return false end
        local screen = S.screen
        local list = buttons(S)
        local row0 = list[1]:GetParent()
        local content = row0:GetParent()
        local window = content:GetParent()
        local info, effects, close = screen.BP_PalRichTextBlock_WorkInfo, screen.WBP_IngameMenu_Monitoring_WorkInfo:GetParent(), screen.WBP_Menu_btn
        local slots = {window, content, row0, info, effects, close}
        for i, w in ipairs(slots) do slots[i] = assert(slotOf(w), 'Monitoring Stand: no slot to move') end
        -- The game's own values are kept the first time only, for P.restore.
        if not S.remembered then
            S.saved, S.remembered = {}, true
            for _, slot in ipairs(slots) do remember(S, slot) end
        end
        -- The second row: this screen's own, or one an earlier load left in its content frame (found by name, never
        -- created twice), or a new one. Kept at once, so a failure further down is finished by the next try.
        local row2 = E.valid(S.row2) and S.row2 or nil
        if not row2 then
            for i = 0, (read(function() return content:GetChildrenCount() end) or 0) - 1 do
                local c = read(function() return content:GetChildAt(i) end)
                if E.valid(c) and (nameOf(c) or ''):find('^GG_PaceRow2') then row2 = c; break end
            end
        end
        local rowSlot = row2 and slotOf(row2)
        if not row2 then
            row2 = StaticConstructObject(object('/Script/UMG.HorizontalBox'), screen.WidgetTree, FName('GG_PaceRow2_' .. tag))
            assert(E.valid(row2), 'Cannot create the second pace row')
            rowSlot = content:AddChildToCanvas(row2)
        end
        S.row2 = row2
        row2:SetVisibility(SelfHitTestInvisible)   -- P.restore collapsed it on a vanilla base
        slots[1]:SetSize({X = WIN_W, Y = WIN_H})
        slots[2]:SetSize({X = 1004, Y = CONTENT_H})
        -- The close button is centred: it follows the window's top edge.
        slots[6]:SetPosition({X = slots[6]:GetPosition().X, Y = -WIN_H / 2})
        pin(slots[3], ROW_X, ROW_Y)
        pin(rowSlot, ROW_X, ROW_Y + BUTTON_H + GAP)
        for i = 3, 4 do
            if not inRow2(list[i]) then
                list[i]:RemoveFromParent()
                row2:AddChildToHorizontalBox(list[i]):SetPadding({Left = 12, Top = 0, Right = 12, Bottom = 0})
            end
        end
        pin(slots[4], LEFT_CENTER, INFO_Y, 0.5)
        pin(slots[5], LEFT_CENTER, INFO_Y + 25 + TABLE_GAP, 0.5)
        reselect(S)
        S.laidOut, S.probe = true, true   -- the next tick logs what the game made of the moved buttons
        return true
    end
    -- Back to the game's own screen: a pooled screen reopened on a base the server does not serve.
    function P.restore(S)
        if not S.remembered then return end   -- never laid out: nothing of ours to undo
        local list = buttons(S)
        S.laidOut = false
        local row0 = list[1]:GetParent()
        for i = 3, 4 do
            if inRow2(list[i]) then
                list[i]:RemoveFromParent()
                row0:AddChildToHorizontalBox(list[i]):SetPadding({Left = 12, Top = 0, Right = 12, Bottom = 0})
            end
        end
        for _, r in ipairs(S.saved or {}) do
            r.slot:SetAnchors(r.anchors); r.slot:SetAlignment(r.alignment)
            r.slot:SetPosition(r.position); r.slot:SetSize(r.size); r.slot:SetAutoSize(r.auto)
        end
        if E.valid(S.row2) then S.row2:SetVisibility(Collapsed) end
        if E.valid(S.list) then S.list:SetVisibility(Collapsed) end
        if E.valid(S.title) then S.title:SetVisibility(Collapsed) end
        reselect(S)
    end

    -- The right column -----------------------------------------------------------------------------
    local function text(S, words, wrap)
        local t = StaticConstructObject(S.textClass, S.screen.WidgetTree, FName('GG_StandPanel_' .. tag .. '_Text_' .. serial))
        serial = serial + 1
        if not E.valid(t) then t = native(S, 'TextBlock') end
        t:SetFont(S.font)
        if S.color then t:SetColorAndOpacity(S.color) end
        -- The game's large-text option rides on the class's own override, copied from the pace name.
        read(function() t.FontSizeOverride_VeryLarge = S.largeSize end)
        t:SetText(FText(words or ''))
        if wrap and not read(function() t:SetAutoWrapText(true); return true end) then read(function() t.AutoWrapText = true end) end
        return t
    end
    local function sized(S, child, w, h)
        local box = native(S, 'SizeBox')
        if w then box:SetWidthOverride(w) end
        if h then box:SetHeightOverride(h) end
        box:AddChild(child)
        return box
    end
    -- One line: the label takes what the control leaves, the control sits at the right.
    local function row(S, words, control, pad)
        local line = native(S, 'HorizontalBox')
        local l = line:AddChildToHorizontalBox(text(S, words, true))
        l:SetSize({Value = 1, SizeRule = 1}); l:SetVerticalAlignment(Center)
        if control then
            local c = line:AddChildToHorizontalBox(control)
            c:SetVerticalAlignment(Center); c:SetHorizontalAlignment(Right)
        end
        S.list:AddChild(line):SetPadding({Left = 0, Top = 0, Right = 8, Bottom = pad or 8})
        return line
    end
    local function newCell(S, kind, info)
        local cell = object('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(S.screen, have(cellPath), S.screen:GetOwningPlayer())
        assert(E.valid(cell), 'Cannot create the panel cell')
        cell:SetEnableClick(true)
        cell.IsEnableCheckBox = false     -- a click never ticks it; the handler sets the state
        info.screen, info.kind = S.name, kind
        cells[fullName(cell)] = info
        return cell
    end
    local function slider(S, field, low, high)
        local w = object('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(S.screen, have(sliderPath), S.screen:GetOwningPlayer())
        assert(E.valid(w), 'Cannot create the panel slider')
        w:SetValueInt(low, low, high)
        -- Its bar is three fixed slots (380 / 408 / 380 wide): narrowed to fit the column.
        for _, part in ipairs({w.Slider, w.ProgressBar, read(function() return w.Slider:GetParent() end)}) do
            local slot = E.valid(part) and slotOf(part)
            if E.valid(slot) then
                read(function() local size = slot:GetSize(); slot:SetSize({X = size.X - SLIDER_SHRINK, Y = size.Y}) end)
            end
        end
        read(function() w.BP_PalTextBlock_Value:SetFont(S.font) end)
        sliders[fullName(w)] = {screen = S.name, field = field, low = low, high = high}
        return w
    end
    local function selector(S, index, words, width)
        local cell = newCell(S, 'group', {index = index})
        local tick = read(function() return cell.PalCheckBox end)
        if E.valid(tick) then tick:SetVisibility(Hidden) end
        local overlay = native(S, 'Overlay')
        local frame, back = native(S, 'Image'), native(S, 'Image')
        frame:SetColorAndOpacity(ORANGE); back:SetColorAndOpacity(DARK)
        frame:SetVisibility(Collapsed); back:SetVisibility(3)
        local f = overlay:AddChildToOverlay(frame); f:SetHorizontalAlignment(Fill); f:SetVerticalAlignment(Fill)
        local b = overlay:AddChildToOverlay(back); b:SetHorizontalAlignment(Fill); b:SetVerticalAlignment(Fill)
        b:SetPadding({Left = 2, Top = 2, Right = 2, Bottom = 2})
        local label = text(S, words)
        label:SetVisibility(3)
        local t = overlay:AddChildToOverlay(label); t:SetHorizontalAlignment(Center); t:SetVerticalAlignment(Center)
        local c = overlay:AddChildToOverlay(cell); c:SetHorizontalAlignment(Fill); c:SetVerticalAlignment(Fill)
        local box = sized(S, overlay, width, CELL + 4)
        return box, {frame = frame, box = box, label = label, index = index, shown = Visible}
    end
    local function hourColumn(S, clock)
        local column = native(S, 'VerticalBox')
        local mark = ({[0] = true, [6] = true, [11] = true, [12] = true, [18] = true, [23] = true})[clock]
        local n = text(S, mark and tostring(clock) or '')
        column:AddChildToVerticalBox(sized(S, n, CELL, nil)):SetHorizontalAlignment(Center)
        local cell = newCell(S, 'hour', {clock = clock})
        column:AddChildToVerticalBox(sized(S, cell, CELL, CELL))
        return column, cell
    end
    -- Everything the panel needs is in memory; else nil and what is missing.
    local function ready(S)
        if not have(sliderPath) then return nil, 'slider class' end
        if not have(cellPath) then return nil, 'cell class' end
    end
    local construct
    -- All or nothing: a build that fails part way takes its title and list away again and says why, and the next
    -- tick (or opening) builds it whole; a half-built column is never taken for a finished one.
    function P.build(S)
        if E.valid(S.list) and fullName(S.list) == S.listName then return true end
        local missing = select(2, ready(S))
        if missing then return false, missing end
        local ok, err = pcall(construct, S)
        if not ok then
            for _, w in ipairs({S.list, S.title}) do
                if E.valid(w) then read(function() w:RemoveFromParent() end) end
            end
            S.list, S.title, S.items, S.listName, S.shown = nil, nil, nil, nil, nil
            -- The timer tries again, three times per opening at most; then the next opening does.
            S.failures = (S.failures or 0) + 1
            S.waiting = S.failures < 3 and 'build' or nil
            error(err, 0)
        end
        S.listName, S.shown = fullName(S.list), {}
        return true
    end
    construct = function(S)
        local screen = S.screen
        local work = screen.WBP_IngameMenu_Monitoring_WorkButton.Text_Work
        S.textClass, S.font = work:GetClass(), work.Font
        S.color = read(function() return work.ColorAndOpacity end)
        S.largeSize = read(function() return work.FontSizeOverride_VeryLarge end)
        local window = (S.row2 or screen.WBP_IngameMenu_Monitoring_WorkButton2:GetParent()):GetParent():GetParent()
        -- What an earlier Lua load left in this window (a reload keeps the screen): taken away, never doubled.
        for i = (read(function() return window:GetChildrenCount() end) or 0) - 1, 0, -1 do
            local c = read(function() return window:GetChildAt(i) end)
            if E.valid(c) and (nameOf(c) or ''):find('^GG_StandPanel_') then c:RemoveFromParent() end
        end
        local texts = E.texts()
        S.title = text(S, texts.standPanelTitle)
        local ts = window:AddChildToCanvas(S.title)
        ts:SetAutoSize(true); ts:SetAnchors({Minimum = {X = 0, Y = 0}, Maximum = {X = 0, Y = 0}}); ts:SetPosition({X = RIGHT_X, Y = TITLE_Y})
        S.list = native(S, 'ScrollBox')
        local ls = window:AddChildToCanvas(S.list)
        ls:SetAnchors({Minimum = {X = 0, Y = 0}, Maximum = {X = 0, Y = 0}}); ls:SetAlignment({X = 0, Y = 0})
        ls:SetPosition({X = RIGHT_X, Y = LIST_Y}); ls:SetSize({X = RIGHT_W, Y = WIN_H - LIST_Y - 28})
        S.items = {hours = {}, groups = {}}
        S.items.level = slider(S, 'minFightLevel', 1, 99)
        row(S, texts.standFightLevel, sized(S, S.items.level, SLIDER_W, 42), 4)
        S.items.lucky = newCell(S, 'lucky', {})
        row(S, texts.standFightLucky, sized(S, S.items.lucky, CELL, CELL))
        S.items.rest = slider(S, 'restSanity', 0, 95)
        S.items.restLine = row(S, texts.standRestSanity, sized(S, S.items.rest, SLIDER_W, 42), 4)
        -- Work hours: "All" then the letters, the group cells beside the label.
        local strip = native(S, 'HorizontalBox')
        for i = 0, 6 do
            local box, item = selector(S, i, i == 0 and texts.standGroupAll or X.GROUPS[i], i == 0 and 44 or 36)
            strip:AddChildToHorizontalBox(box):SetPadding({Left = 2, Top = 0, Right = 2, Bottom = 0})
            S.items.groups[i] = item
        end
        -- The break part (work hours, their group letters, the hour cells and the legend) is what the player's
        -- standBreaks choice hides with the work menu's group column (PK, 2026-12-11: "if this is disable, the
        -- whole break feature is also masked").
        S.items.breaks = {row(S, texts.standWorkHours, strip)}
        for r = 0, 1 do
            local line = native(S, 'HorizontalBox')
            for c = 0, 11 do
                local column, cell = hourColumn(S, r * 12 + c)
                line:AddChildToHorizontalBox(column):SetPadding({Left = 0, Top = 0, Right = c < 11 and CELL_GAP or 0, Bottom = 0})
                S.items.hours[r * 12 + c] = cell
            end
            S.list:AddChild(line):SetPadding({Left = 0, Top = 0, Right = 8, Bottom = 6})
            S.items.breaks[#S.items.breaks + 1] = line
        end
        S.items.legend = text(S, '', true)
        S.items.breaks[#S.items.breaks + 1] = S.items.legend
        S.list:AddChild(S.items.legend):SetPadding({Left = 0, Top = 6, Right = 8, Bottom = 0})
    end

    -- Values: the records, the client's own pending wishes --------------------------------------------
    local function valueOf(s, field, letter)
        if field == 'breakHours' then return X.mask(s.breakHours) end
        if field == 'groupHours' then return X.mask(s.groupHours[letter]) end
        return s[field]
    end
    -- What a setting shows: its pending wish while the server has not agreed (5 s at most), else the record.
    local function view(S, s, field, letter, now)
        local id = S.key .. ':' .. field .. (letter or '')
        local recorded = valueOf(s, field, letter)
        local wish = wishes[id]
        if wish then
            if wish.value == recorded or now - wish.at > PENDING or now < wish.at then wishes[id] = nil
            else return wish.value end
        end
        return recorded
    end
    local function allowed(S)
        local model = read(function() return S.screen.PalWorkHardModel end)
        return not E.valid(model) or read(function() return model:HasBasePalOperationPermissionByLocalPlayer() end) ~= false
    end
    local function set(S, key, value, apply)
        if S.shown[key] ~= value then apply(value); S.shown[key] = value end
    end
    function P.paint(S, now)
        if not S.items or not E.valid(S.list) then return end
        now = now or clock()
        local s = S.last
        if not s then return end
        local count = X.groupCount(s.tier)
        local texts = E.texts()
        set(S, 'opacity', allowed(S) and 1 or 0.3, function(v) S.list:SetRenderOpacity(v) end)
        local level, rest = view(S, s, 'minFightLevel', nil, now), view(S, s, 'restSanity', nil, now)
        set(S, 'level', level, function(v) S.items.level:SetValueInt(v, 1, 99) end)
        set(S, 'rest', rest, function(v) S.items.rest:SetValueInt(v, 0, 95) end)
        local lucky = not view(S, s, 'ignoreLucky', nil, now)
        set(S, 'lucky', lucky, function(v) S.items.lucky:SetCheckedState(v) end)
        -- Rest below SAN only where the best stand is the iron one or the ancient one.
        set(S, 'restLine', s.tier >= 2, function(v) S.items.restLine:SetVisibility(v and Visible or Collapsed) end)
        local letter = S.group and X.GROUPS[S.group]
        if S.group and S.group > count then S.group, letter = nil, nil end
        for i = 0, 6 do
            local item = S.items.groups[i]
            local vis = i <= count and Visible or Collapsed
            set(S, 'group' .. i, vis, function(v) item.box:SetVisibility(v) end)
            set(S, 'frame' .. i, (S.group or 0) == i, function(v) item.frame:SetVisibility(v and Visible or Collapsed) end)
        end
        local mask = S.group and view(S, s, 'groupHours', letter, now) or view(S, s, 'breakHours', nil, now)
        for clockHour = 0, 23 do
            local bit = X.slot(clockHour) - 1
            set(S, 'hour' .. clockHour, (mask >> bit) & 1 == 0, function(v) S.items.hours[clockHour]:SetCheckedState(v) end)
        end
        -- The player's own choice (Mod Settings menu, config.lua standBreaks): false hides the break part; the
        -- base's hours still apply on the server.
        set(S, 'breaks', E.config.standBreaks ~= false, function(v)
            for _, w in ipairs(S.items.breaks) do w:SetVisibility(v and Visible or Collapsed) end
        end)
        local range = count > 1 and ('A-' .. X.GROUPS[count]) or 'A'
        set(S, 'legend', range, function(v) S.items.legend:SetText(FText(string.format(texts.standLegend, v))) end)
    end

    -- Sending -----------------------------------------------------------------------------------------
    local function change(S, field, value, letter, now)
        if not allowed(S) then return false end
        local group = letter and X.GROUPS[letter] and letter or nil
        local message = X.encodeSetting(field, S.fp, value, group)
        local net = S.screen:GetOwningPlayer().Transmitter:GetMapObject()
        net:RequestRepair_ToServer(message)
        wishes[S.key .. ':' .. field .. (group and X.GROUPS[group] or '')] = {value = value, at = now}
        E.log(string.format('Monitoring Stand panel: %s%s asked: %s', field, group and (' ' .. X.GROUPS[group]) or '', tostring(value)))
        P.paint(S, now)
        return true
    end
    local function ofCell(cell)
        local info = cells[fullName(cell)]
        local S = info and screens[info.screen]
        if S and live(S) and S.last then return info, S end
    end
    function P.click(cell, now)
        local info, S = ofCell(cell)
        if not info then return false end
        now = now or clock()
        local s = S.last
        if info.kind == 'group' then
            S.group = info.index > 0 and info.index or nil
            P.paint(S, now)
            return true
        elseif info.kind == 'lucky' then
            return change(S, 'ignoreLucky', view(S, s, 'ignoreLucky', nil, now) == false, nil, now)
        end
        -- An hour: its bit comes from what the panel shows now, the pending wish included.
        local bit = 1 << (X.slot(info.clock) - 1)
        if S.group then
            local letter = X.GROUPS[S.group]
            return change(S, 'groupHours', view(S, s, 'groupHours', letter, now) ~ bit, S.group, now)
        end
        return change(S, 'breakHours', view(S, s, 'breakHours', nil, now) ~ bit, nil, now)
    end
    -- A slider let go: one message, with the number it shows.
    function P.release(slider, now)
        local info = sliders[fullName(slider)]
        if info then info.dragging, info.keyed = false, nil end
        local S = info and screens[info.screen]
        if not S or not live(S) or not S.last then return false end
        local value = read(function() return slider.CurrentValue end)
        if type(value) ~= 'number' then return false end
        value = math.max(info.low, math.min(info.high, math.floor(value + 0.5)))
        -- The game's number rounds half to even (12.5 shows 12): the bar, the number and what is sent agree.
        read(function() slider:SetValueInt(value, info.low, info.high) end)
        if value == S.shown[info.field == 'minFightLevel' and 'level' or 'rest'] then return false end   -- nothing moved
        S.shown[info.field == 'minFightLevel' and 'level' or 'rest'] = value
        return change(S, info.field, value, nil, now or clock())
    end

    -- The mouse took the slider: its steps wait for the release.
    function P.grab(slider)
        local info = sliders[fullName(slider)]
        if info then info.dragging = true end
    end
    -- The slider moved without the mouse (keys or a gamepad on a focused slider): the next tick sends it, so a
    -- held key sends once, when it stops.
    function P.moved(slider, now)
        local info = sliders[fullName(slider)]
        if info and not info.dragging then info.keyed = {slider = slider} end
    end
    -- Ticks, not seconds (the game's clock here is whole seconds): a slider is sent at the second tick without a
    -- new step, 1 to 2 s after the last one, once.
    local function sendKeyed(now)
        for _, info in pairs(sliders) do
            local k = info.keyed
            if k and k.seen then
                info.keyed = nil
                if E.valid(k.slider) then P.release(k.slider, now) end
            elseif k then
                k.seen = true
            end
        end
    end

    -- The screen's calls ---------------------------------------------------------------------------------
    local function record(screen)
        local name = fullName(screen)
        local S = screens[name]
        if not S then S = {screen = screen, name = name, events = {}, opened = 0, saved = {}}; screens[name] = S end
        return S
    end
    -- The panel for this opening: layout, then the controls and their values. A part not in memory leaves
    -- the controls to the next tick (P.refresh), the game's own screen already moved.
    local function draw(S, now)
        local ok, why = P.build(S)
        if not ok then
            S.waiting = why
            once('wait ' .. why, 'Monitoring Stand panel: the game\'s ' .. why .. ' is not in memory yet; the controls follow on the next tick')
            -- The next tick may load it (a timer, never this hook); the 1 s refresh is the fallback.
            if not S.scheduled then
                S.scheduled = true
                ExecuteInGameThreadWithDelay(0, function()
                    S.scheduled = false
                    E.guard('Monitoring Stand panel next tick', function() P.refresh() end)
                end)
            end
            return false
        end
        S.waiting = nil
        S.list:SetVisibility(Visible); S.title:SetVisibility(Visible)
        P.paint(S, now)
        return true
    end
    -- At every opening, a pooled screen included.
    function P.setup(screen)
        if not E.valid(screen) then return end
        local S = record(screen)
        -- The player's own choice (Mod Settings menu, config.lua standPanel): the game's own screen, and any layout an earlier
        -- opening made undone. Read at each opening, so a change shows at the next one.
        if E.config.standPanel == false then
            S.vanilla, S.events = true, {}
            once('panel off', 'Monitoring Stand panel: turned off in the Mod Settings menu (standPanel = false): the screen stays the game\'s own')
            P.restore(S)
            return
        end
        local model, key, fp = baseOf(S)
        S.model, S.key, S.fp, S.group, S.opened, S.failures = model, key, fp, nil, S.opened + 1, 0
        if S.key ~= S.lastKey then S.palbox, S.last, S.lastKey, S.shown = nil, nil, S.key, {} end
        local s, why = records(S)
        local seen = table.concat(S.events, ',')
        S.events = {}
        E.log(string.format('Monitoring Stand panel: opening %d, calls since the last: %s; slider class %s, cell class %s; records: %s (tier %s)',
            S.opened, seen == '' and 'none' or seen, have(sliderPath) and 'in memory' or 'missing',
            have(cellPath) and 'in memory' or 'missing', s and 'readable' or tostring(why), s and s.tier or '-'))
        if not model or not fp or not s then
            S.vanilla = true
            once('vanilla', 'Monitoring Stand panel: no readable settings record for this base (an older server, or its Palbox is out of range): the screen stays the game\'s own')
            P.restore(S)
            return
        end
        S.vanilla, P.served = false, true
        P.layout(S)
        draw(S, clock())
    end
    -- Construct builds the screen's Slate, before its first OnSetup; it has no base yet, so it moves the game's
    -- widgets only where an earlier opening saw the server's records (P.served), and OnSetup decides.
    function P.construct(screen)
        if not E.valid(screen) then return end
        local S = record(screen)
        S.events[#S.events + 1] = 'Construct'
        -- Only a screen this opening did not find vanilla: OnSetup may have run first (the order is open).
        if P.served and not S.vanilla and E.config.standPanel ~= false then P.layout(S) end
    end
    function P.sawSetup(screen)
        local S = record(screen)
        S.events[#S.events + 1] = 'OnSetup'
    end

    local function hook(path, callback)
        if hooks[path] or not E.valid(object(path)) then return end
        RegisterHook(path, callback)
        hooks[path] = true
    end
    -- The slider's and the cell's hooks, once the timer has loaded them (never inside a hook).
    local function installControls()
        if have(cellPath) then
            hook(cellPath .. clicked, function(context)
                local cell = context:get()
                E.guard('Monitoring Stand panel click', function() if cells[fullName(cell)] then P.click(cell) end end)
            end)
        end
        if have(sliderPath) then
            -- World Settings hooks the same class: each hook acts only on this panel's own sliders.
            hook(sliderPath .. released, function(context)
                local slider = context:get()
                E.guard('Monitoring Stand panel slider', function() if sliders[fullName(slider)] then P.release(slider) end end)
            end)
            hook(sliderPath .. grabbed, function(context)
                local slider = context:get()
                E.guard('Monitoring Stand panel slider', function() if sliders[fullName(slider)] then P.grab(slider) end end)
            end)
            hook(sliderPath .. stepped, function(context)
                local slider = context:get()
                E.guard('Monitoring Stand panel slider', function() if sliders[fullName(slider)] then P.moved(slider) end end)
            end)
        end
    end
    -- The screen's own two hooks go in once its class exists (NotifyOnNewObject, as for the group menu).
    function P.installHooks()
        hook(screenPath .. ':Construct', function(context)
            local screen = context:get()
            E.guard('Monitoring Stand panel Construct', function() P.construct(screen) end)
        end)
        hook(screenPath .. ':OnSetup', function(context)
            local screen = context:get()
            E.guard('Monitoring Stand panel OnSetup', function() P.sawSetup(screen); P.setup(screen) end)
        end)
    end
    -- One line, the tick after a layout: what the game made of the moved buttons (its Destruct collapses a moved
    -- button's selection; reselect puts it back, unless the Destruct comes later) and how it gives its pace. If
    -- no button shows the selection though the model is there, it is put back here, and the line says so.
    function probe(S, active)
        S.probe = false
        local parts, selected = {}, 0
        for _, b in ipairs(buttons(S)) do
            local v = read(function() return b.Select:GetVisibility() end)
            if v ~= nil and v ~= Collapsed and v ~= Hidden then selected = selected + 1 end
            parts[#parts + 1] = string.format('%s in %s, mark %s', tostring(read(function() return b.WorkHardLevel end)),
                tostring(nameOf(read(function() return b:GetParent() end))), tostring(v))
        end
        local level = read(function() return S.screen.WorkHardLevel end)
        local fixed = selected == 0 and E.valid(read(function() return S.screen.PalWorkHardModel end))
        if fixed then reselect(S) end
        E.log(string.format('Monitoring Stand panel: buttons after the move: %s; screen pace %s (%s); activated %s%s',
            table.concat(parts, '; '), tostring(level), type(level), tostring(active), fixed and '; no mark shown: selection put back' or ''))
    end
    -- Every second (and once after a hook found a part missing): load the classes, hook them, draw what waits,
    -- keep the values in step with the records.
    function P.refresh(now)
        -- A dedicated server never draws this screen: it neither loads nor holds the UI classes. The engine is
        -- asked once, through the world's clock (a tracked object, no global search); not known yet, wait.
        if P.dedicated == nil then
            if not (E.runtime and E.runtime.isDedicated) then P.dedicated = false
            else
                local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
                local context = list and list[1]
                if not E.valid(context) then return end
                P.dedicated = read(function() return E.runtime.isDedicated(context) end) == true
            end
        end
        if P.dedicated then return end
        P.load()
        installControls()
        now = now or clock()
        sendKeyed(now)
        for name, S in pairs(screens) do
            if not live(S) then screens[name] = nil
            elseif not S.vanilla and S.key and read(function() return S.screen:IsVisible() end) ~= false then
                -- A closed screen stays alive and Visible (the HUD keeps it): CommonUI deactivates it, and then
                -- its Palbox is no longer read every second. Controls still waiting are drawn all the same.
                local active = read(function() return S.screen:IsActivated() end)
                if S.probe and not S.waiting then probe(S, active) end
                if active == false and not S.waiting then
                    once('closed', 'Monitoring Stand panel: a closed screen reads as deactivated; its records are read again at its next opening')
                else
                    -- One screen's failure is its own: logged, and the other screens still get their tick.
                    E.guard('Monitoring Stand panel tick', function()
                        local s = records(S)
                        if s then P.served = true end
                        if s and S.waiting then draw(S, now)
                        elseif s then P.paint(S, now) end
                    end)
                end
            end
        end
    end
    return P
end
