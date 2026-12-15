-- What the screens of ours share: one registry for the game's hooks, and the game widgets two panels both dress (the
-- colour card and the stand panel): the game's slider and work-cell classes, the selector cell, the narrowed slider.
-- Loaded by whichever module needs it first (idempotent); main.lua may load it earlier.
return function(E)
    if E.widgets then return E.widgets end
    local K = {}
    local ui = '/Game/Pal/Blueprint/UI/UserInterface/'
    K.SLIDER = ui .. 'MainMenu/Option/WBP_OptionSettings_ListContentSlider.WBP_OptionSettings_ListContentSlider_C'
    K.CELL = ui .. 'IngameMenu/WorkSuitabilityPreference/WBP_WorkSuitabilityPreference_CheckBox_0.WBP_WorkSuitabilityPreference_CheckBox_0_C'
    -- The events of those two classes (a function name each, after the class and a colon).
    K.CAPTURE_END = ':BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_2_OnMouseCaptureEndEvent__DelegateSignature'
    K.CAPTURE_BEGIN = ':BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_1_OnMouseCaptureBeginEvent__DelegateSignature'
    K.MOVED = ':BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_0_OnFloatValueChangedEvent__DelegateSignature'
    K.CLICKED = ':BndEvt__WBP_WorkSuitabilityPreference_CheckBox_0_WBP_PalInvisibleButton_0_K2Node_ComponentBoundEvent_0_CommonButtonBaseClicked__DelegateSignature'
    -- ESlateVisibility, EHorizontalAlignment / EVerticalAlignment.
    K.Visible, K.Collapsed, K.Hidden, K.HitTestInvisible, K.SelfHitTestInvisible = 0, 1, 2, 3, 4
    K.Fill, K.Left, K.Center, K.Right, K.Bottom = 0, 1, 2, 3, 3
    K.ORANGE = {R = 1, G = 0.486, B = 0, A = 1}                -- the game's selection frame (#FF7C00)
    K.DARK = {R = 0.196, G = 0.231, B = 0.239, A = 1}          -- a selector cell's back
    -- The game's slider: its bar is three fixed slots (380 / 408 / 380 wide), narrowed by 220 into a 240 x 42 box.
    K.SLIDER_W, K.SLIDER_H, K.SLIDER_SHRINK = 240, 42, 220

    local util = E.util
    local read, object = util.read, util.find

    -- Hooks ----------------------------------------------------------------------------------------------------------
    -- One RegisterHook per path and one dispatcher that calls every function added for it, in the order added: UE4SS keeps
    -- every callback, so two modules on one game event used to mean two registrations and two full-name lookups per event.
    -- Each function keeps its own filter (its widgets, told apart by full name). Like every callback it is a post-hook, and it
    -- is added from a timer or an object notification, never inside a Blueprint hook (JEU.md: no RegisterHook inside one).
    local entries = {}
    local failed = {}
    local REFUSALS = 30   -- tries of a found function RegisterHook refuses, about 30 s of 1 s passes (the one seen lasted 0.3 s)
    local function entryOf(path)
        local e = entries[path]
        if e then return e end
        e = {fns = {}, tries = 0, refused = 0}
        -- Made once per path: a RegisterHook that fails leaves the loader a reference to its callback, so a retry gives
        -- the same one.
        e.dispatch = function(...)
            for _, fn in ipairs(e.fns) do
                local ok, err = pcall(fn, ...)
                if not ok then
                    local text = path:match('[^.:]+$') .. ': ' .. tostring(err)
                    if not failed[text] then failed[text] = true; E.log('hook ' .. text) end
                end
            end
        end
        entries[path] = e
        return e
    end
    -- fn is added to the path's list (once, by identity: pass the same function each time). Then the path is hooked if it is
    -- not yet. Without `limit` the function must already be in memory (found by its path) and RegisterHook is tried (under
    -- pcall) once it is; with `limit`, RegisterHook is tried under pcall, at most `limit` times for the path over the whole run (it looks the
    -- function up itself, 17 ms a /Game path). With `classKnown` the caller has found the function's class in memory: its
    -- functions are there too, so RegisterHook goes in at once (under pcall, as often as asked) and the function is looked up
    -- once, by RegisterHook, not twice (about 20 ms a /Game path in a loaded world). True once hooked; else false and the
    -- error of the last try.
    function K.hook(path, fn, limit, classKnown)
        local e = entryOf(path)
        local known = false
        for _, f in ipairs(e.fns) do if f == fn then known = true; break end end
        if not known then e.fns[#e.fns + 1] = fn end
        if e.hooked then return true end
        if limit then
            if e.tries >= limit then return false, e.err end
            e.tries = e.tries + 1
            local ok, err = pcall(RegisterHook, path, e.dispatch)
            e.hooked, e.err = ok or nil, not ok and err or nil
            return e.hooked == true, e.err
        end
        if classKnown then
            local ok, err = pcall(RegisterHook, path, e.dispatch)
            e.hooked, e.err = ok or nil, not ok and err or nil
            return e.hooked == true, e.err
        end
        if not E.valid(object(path)) then return false end
        -- Found is not always hookable: while its class is still loading, a Blueprint function can be found with no code bound
        -- yet ("UFunction::Func: 0x0"), and RegisterHook refuses it; 0.3 s later the same function goes in (PK's client on
        -- Palworld 1.1, 15 Dec 2026, WBP_IngameMenu_Mission_C:OnSetup). So it goes in under pcall like the other two ways, its
        -- refusal logged once per path, and the caller's next call tries again, REFUSALS times at most once found: each refused
        -- try leaves the loader a reference (JEU.md), so a lasting refusal stops, and says so once.
        if e.refused >= REFUSALS then return false, e.err end
        local ok, err = pcall(RegisterHook, path, e.dispatch)
        e.hooked, e.err = ok or nil, not ok and err or nil
        if not ok then
            e.refused = e.refused + 1
            if e.refused == 1 then E.log('hook not yet in, tried again later: ' .. path .. ': ' .. tostring(err)) end
            if e.refused == REFUSALS then E.log('hook given up after ' .. REFUSALS .. ' refusals: ' .. path) end
        end
        return e.hooked == true, e.err
    end
    function K.hooked(path) return entries[path] ~= nil and entries[path].hooked == true end

    -- Kept classes ---------------------------------------------------------------------------------------------------
    -- An asset kept with its full name: from one world to the next IsValid says true again for some freed objects whose
    -- memory now holds others (JEU.md), and a Create on such a pointer crashes beyond pcall. Each is checked before every
    -- use and loaded again once gone (the engine drops what nothing holds). Loading is for a timer, never a hook.
    local handles = {}
    function K.have(path)
        local h = handles[path]
        if h and E.valid(h.object) and read(function() return h.object:GetFullName() end) == h.name then return h.object, h.name end
    end
    -- LoadAsset gives the one in memory or loads it (0.2 ms); StaticFindObject on a /Game path costs 17 to 27 ms (JEU.md).
    function K.load(path)
        if not K.have(path) then
            local h = read(function() return LoadAsset(path) end)
            handles[path] = E.valid(h) and {object = h, name = read(function() return h:GetFullName() end)} or nil
        end
        return K.have(path)
    end
    -- The slider and the work cell of the game's option and work screens, kept for both panels.
    function K.loadControls()
        K.load(K.SLIDER); K.load(K.CELL)
    end

    -- Builders -------------------------------------------------------------------------------------------------------
    -- Widgets named GG_<prefix>_<tag>_<name>_<n>, made in a screen's widget tree. The tag is this load's: after a Lua reload
    -- the serials restart, and a name already used in a widget tree would make the engine re-create that live widget in place.
    function K.maker(prefix)
        local m = {}
        local serial = 0
        m.tag = string.format('%x%04x', os.time() % 0x10000, math.random(0, 0xFFFF))
        function m.name(name)
            serial = serial + 1
            return prefix .. m.tag .. '_' .. name .. '_' .. serial
        end
        function m.make(S, class, name)
            local w = StaticConstructObject(class, S.screen.WidgetTree, FName(m.name(name)))
            assert(E.valid(w), 'Cannot create ' .. name)
            return w
        end
        -- A class by path. A caller that keeps S.classes (emptied at each build) looks each class up once per build, not once per
        -- widget: objects.find compares a full name on every call. Without it, as before: a lookup each time.
        local function classOf(S, path)
            local cache = S.classes
            if not cache then return object(path) end
            local c = cache[path]
            if c == nil then
                c = object(path)
                if E.valid(c) then cache[path] = c end
            end
            return c
        end
        function m.native(S, name) return m.make(S, classOf(S, '/Script/UMG.' .. name), name) end
        -- A child in a box of the given width and height (either may be nil).
        function m.sized(S, child, w, h)
            local box = m.native(S, 'SizeBox')
            if w then box:SetWidthOverride(w) end
            if h then box:SetHeightOverride(h) end
            box:AddChild(child)
            return box
        end
        -- One of the game's own widgets, made for the screen.
        function m.create(S, class)
            return classOf(S, '/Script/UMG.Default__WidgetBlueprintLibrary'):Create(S.screen, class, S.screen:GetOwningPlayer())
        end
        -- The game's work cell as a plain button: a click never ticks it, the handler sets the state. Not registered.
        function m.cell(S)
            local cell = m.create(S, K.have(K.CELL))
            assert(E.valid(cell), 'Cannot create a cell')
            cell:SetEnableClick(true)
            cell.IsEnableCheckBox = false
            return cell
        end
        -- The selector: the game's cell (from m.cell) under a dark back and the given label, an orange frame under both,
        -- all in a box of this width and height. Returns the box and the frame (shown to mark the chosen one).
        function m.selector(S, cell, label, width, height)
            local tick = read(function() return cell.PalCheckBox end)
            if E.valid(tick) then tick:SetVisibility(K.Hidden) end
            local overlay = m.native(S, 'Overlay')
            local frame, back = m.native(S, 'Image'), m.native(S, 'Image')
            frame:SetColorAndOpacity(K.ORANGE); back:SetColorAndOpacity(K.DARK)
            frame:SetVisibility(K.Collapsed); back:SetVisibility(K.HitTestInvisible)
            local f = overlay:AddChildToOverlay(frame); f:SetHorizontalAlignment(K.Fill); f:SetVerticalAlignment(K.Fill)
            local b = overlay:AddChildToOverlay(back); b:SetHorizontalAlignment(K.Fill); b:SetVerticalAlignment(K.Fill)
            b:SetPadding({Left = 2, Top = 2, Right = 2, Bottom = 2})
            label:SetVisibility(K.HitTestInvisible)
            local t = overlay:AddChildToOverlay(label); t:SetHorizontalAlignment(K.Center); t:SetVerticalAlignment(K.Center)
            local c = overlay:AddChildToOverlay(cell); c:SetHorizontalAlignment(K.Fill); c:SetVerticalAlignment(K.Fill)
            return m.sized(S, overlay, width, height), frame
        end
        -- The game's stepped slider on a whole-number range, its bar narrowed to fit a line, its number in this font, in a
        -- box of the size the panels use. Returns the slider and the box.
        function m.slider(S, low, high, font)
            local w = m.create(S, K.have(K.SLIDER))
            assert(E.valid(w), 'Cannot create a slider')
            w:SetValueInt(low, low, high)
            for _, part in ipairs({w.Slider, w.ProgressBar, read(function() return w.Slider:GetParent() end)}) do
                local slot = E.valid(part) and read(function() return part.Slot end)
                if E.valid(slot) then
                    read(function() local size = slot:GetSize(); slot:SetSize({X = size.X - K.SLIDER_SHRINK, Y = size.Y}) end)
                end
            end
            read(function() w.BP_PalTextBlock_Value:SetFont(font) end)
            return w, m.sized(S, w, K.SLIDER_W, K.SLIDER_H)
        end
        return m
    end

    E.widgets, E.hook = K, K.hook
    return K
end
