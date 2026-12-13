-- What the screens of ours share: one registry for the game's hooks (and, below it, the game widgets two panels both dress).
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
    local function object(path) return E.objects.find(path) end

    -- Hooks ----------------------------------------------------------------------------------------------------------
    -- One RegisterHook per path and one dispatcher that calls every function added for it, in the order added: UE4SS keeps
    -- every callback, so two modules on one game event used to mean two registrations and two full-name lookups per event.
    -- Each function keeps its own filter (its widgets, told apart by full name). Like every callback it is a post-hook, and it
    -- is added from a timer or an object notification, never inside a Blueprint hook (JEU.md: no RegisterHook inside one).
    local entries = {}
    local failed = {}
    local function entryOf(path)
        local e = entries[path]
        if e then return e end
        e = {fns = {}, tries = 0}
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
    -- not yet. Without `limit` the function must already be in memory (found by its path) and RegisterHook is called once it
    -- is; with `limit`, RegisterHook is tried under pcall, at most `limit` times for the path over the whole run (it looks the
    -- function up itself, 17 ms a /Game path). True once hooked; else false and the error of the last try.
    function K.hook(path, fn, limit)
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
        if not E.valid(object(path)) then return false end
        RegisterHook(path, e.dispatch)
        e.hooked = true
        return true
    end
    function K.hooked(path) return entries[path] ~= nil and entries[path].hooked == true end

    E.widgets, E.hook = K, K.hook
    return K
end
