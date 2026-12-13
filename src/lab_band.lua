-- The lab's colour band label (PK, 2026-12-12, on the lab in the test copy: "it misses the Lv. 8"). The colour researches need a
-- Pal at work level 8 (GG_Lab_<band>_8 rows, src/colors.lua), but the game's research tree draws seven labels (Lv.1 .. Lv.7),
-- so the band the colours sit in had none. This puts an eighth label there, the game's own label class, under Lv.7.
--  * The screen is WBP_Research_Tree_C. Its Blueprint function TreeConstruct builds a tree: the game sets the seven labels
--    (SetLevelHeight(Level, BlockHeight, Type), Level 0-based) and may run it again on the same widget when the player
--    switches category (probe, 12 Dec 15:50: two runs, types 11 then 10). The single callback of a Blueprint RegisterHook runs after the
--    game's function (JEU.md; the UE4SS build in use calls only the first function given, so a second one is never run), so it fires after the seven are set.
--  * After each TreeConstruct the tree has exactly one eighth label, the 8th child of its VerticalBox_Lv: made the first time,
--    found there on every later run (the box is the memory: nothing is kept between runs, so nothing can go stale across a
--    world change), and set again with SetLevelHeight(7, 1, ResearchType) each time, so a switch of category follows. It is
--    shown while the colour rows are in the lab (E.colors.rowsIn; main.lua puts them there whenever config.lua's baseColors is on,
--    resetToVanilla or not, and never takes them out: the label follows the rows, not a world's switch, so it never stands empty
--    beside them) and collapsed otherwise.
--  * One row is right: the colour band holds only the colour leaves (src/colors.lua, layout comment), so it is one band tall.
--  * Every machine but a dedicated server (which has no screens). JEU.md: no RegisterHook or LoadAsset inside a Blueprint hook,
--    so the hook goes in from a timer, a few tries only (a RegisterHook that fails under pcall leaves the loader a reference),
--    once the tree's class exists (the engine announces its first object); the widget work runs a moment after the hook, never
--    in it, with the tree checked again by IsValid and full name. No /Game lookup is made: the label's class is the tree's own
--    Lv.7's class. The class default object is never touched (its panels are nil; it shows in FindAllOf).
return function(E)
    local M = {}
    local TREE = '/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Research/WBP_Research_Tree.WBP_Research_Tree_C'
    local HOOK = TREE .. ':TreeConstruct'
    local WIDGETS = '/Script/UMG.Default__WidgetBlueprintLibrary'
    local COLLAPSED, SHOWN = 1, 4          -- ESlateVisibility: Collapsed, SelfHitTestInvisible (a label takes no clicks)
    local LEVEL, HEIGHT = 7, 1             -- the eighth label: level 7 (0-based), one row
    local TRIES, TRY_MS, WAIT_MS, WORK_MS = 6, 500, 100, 50
    local hooked, tries, given, trying = false, 0, false, false

    -- The label follows the rows: shown while the colour rows are in the lab (src/colors.lua rowsIn), whatever a world's switch says.
    local function enabled()
        if E.colors and E.colors.rowsIn then return E.colors.rowsIn() == true end
        return E.config.baseColors ~= false
    end
    local function later(ms, fn) ExecuteInGameThreadWithDelay(ms, function() E.guard('lab band timer', fn) end) end
    local function read(fn)
        local ok, value = pcall(fn)
        if ok then return value end
    end
    local function dedicated(context)
        if not (E.runtime and E.runtime.isDedicated) then return false end
        local ok, answer = pcall(E.runtime.isDedicated, context)
        return ok and answer == true
    end
    -- A live tree widget, never the class default object (full name and flags both).
    local function nameOf(tree)
        if not E.valid(tree) then return end
        local name = read(function() return tree:GetFullName() end)
        if type(name) ~= 'string' or not name:find('^WBP_Research_Tree_C ') or name:find('Default__', 1, true) then return end
        if read(function() return tree:HasAnyFlags(0x30) end) == true then return end
        return name
    end

    -- The eighth label of a tree: made once, found on every later run, set for the tree's type, shown or collapsed.
    function M.apply(tree)
        local lv7 = tree.WBP_Research_TreeLv_7
        if not E.valid(lv7) then error('the tree has no Lv.7 label') end
        local box = lv7:GetParent()
        if not (E.valid(box) and box:GetFName():ToString() == 'VerticalBox_Lv') then error('Lv.7 is not in VerticalBox_Lv') end
        local class = lv7:GetClass()
        local count = box:GetChildrenCount()
        local band
        if count >= LEVEL + 1 then
            band = box:GetChildAt(LEVEL)
            -- something else in that place is not ours to set
            if not (E.valid(band) and band:GetClass():GetFullName() == class:GetFullName()) then error('the 8th child of VerticalBox_Lv is not a level label') end
        elseif enabled() then
            -- the tree's own player (as color_ui and stand_panel do): on a listen-server host FindFirstOf may return a guest's
            -- controller, and a widget cannot be made for a controller that is not local
            local controller = read(function() return tree:GetOwningPlayer() end)
            if not E.valid(controller) then controller = FindFirstOf('PalPlayerController') end
            band = E.objects.find(WIDGETS):Create(tree, class, controller)
            if not E.valid(band) then error('the eighth label was not made') end
            local slot = box:AddChildToVerticalBox(band)
            local from = lv7.Slot
            -- the slot the game gave Lv.7, so the label stands as the seven do; each copy on its own, a miss keeps the rest
            E.guard('lab band slot padding', function() slot:SetPadding(from.Padding) end)
            E.guard('lab band slot size', function() slot:SetSize(from.Size) end)
            E.guard('lab band slot horizontal', function() slot:SetHorizontalAlignment(from.HorizontalAlignment) end)
            E.guard('lab band slot vertical', function() slot:SetVerticalAlignment(from.VerticalAlignment) end)
        else
            return                         -- colours off and no label made: nothing to hide
        end
        local kind = tree.ResearchType
        if type(kind) ~= 'number' then error('the tree has no research type') end
        band:SetLevelHeight(LEVEL, HEIGHT, kind)
        -- The background tile (PK, 2026-12-12: "its missing the small little background on the left"): the game gives each
        -- label's Image_Base its gold, a step stronger at each level (alpha 31/255 at Lv.1 up to 127/255 at Lv.7, probe of
        -- 15:54), and SetLevelHeight leaves it clear. The eighth takes Lv.7's colour and one more step, read from Lv.6 and
        -- Lv.7 on every run, so a mod that recolours the seven is followed when it runs first. A miss leaves the label bare.
        E.guard('lab band background', function()
            local c7, c6 = lv7.Image_Base.ColorAndOpacity, tree.WBP_Research_TreeLv_6.Image_Base.ColorAndOpacity
            band.Image_Base:SetColorAndOpacity({R = c7.R, G = c7.G, B = c7.B, A = math.min(1, c7.A + (c7.A - c6.A))})
        end)
        band:SetVisibility(enabled() and SHOWN or COLLAPSED)
    end

    -- Once the game has set its labels: look again a moment later, from a timer, with the tree checked before use.
    local function onConstruct(context)
        local tree = context:get()
        local name = nameOf(tree)
        if not name then return end
        later(WORK_MS, function()
            if nameOf(tree) == name then E.guard('lab band', function() M.apply(tree) end) end
        end)
    end

    -- A few tries, never inside a hook (JEU.md). The tree that announced the class is done at once when the hook is in:
    -- its TreeConstruct has already run, so the hook would never see it.
    local function try(tree, name)
        if hooked or given then return end
        tries = tries + 1
        local ok, err = pcall(RegisterHook, HOOK, onConstruct)
        if ok then
            hooked, trying = true, false
            E.log('lab band: the research tree\'s eighth label is in')
            -- The game makes a lab screen in advance at world load, before its labels exist (test copy, 12 Dec 21:04: "the
            -- tree has no Lv.7 label"): such a tree is left for the hook, which sees its TreeConstruct.
            if nameOf(tree) == name and E.valid(read(function() return tree.WBP_Research_TreeLv_7 end)) then
                E.guard('lab band', function() M.apply(tree) end)
            end
        elseif tries >= TRIES then
            given, trying = true, false
            E.log('lab band: the research tree\'s hook is not available, given up after ' .. tries .. ' tries: ' .. tostring(err))
        else
            later(TRY_MS, function() try(tree, name) end)
        end
    end

    -- Once, from main.lua. The tree's class is loaded when the lab is first opened: its first object starts the tries.
    function M.install()
        NotifyOnNewObject(TREE, function(tree)
            if hooked or given or trying then return end   -- one run of tries at a time
            if dedicated(tree) then return end
            local name = nameOf(tree)
            if not name then return end
            trying = true
            later(WAIT_MS, function() try(tree, name) end)
        end)
    end
    M.HOOK, M.TREE = HOOK, TREE
    return M
end
