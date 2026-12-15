-- Monitoring Stand groups in the game's own work menu (PK, 2026-12-10): one more column after the combat
-- column, a header icon and, at the end of each Pal row, a cell showing the Pal's group. A click moves the
-- Pal to the next group and back to A: A to C at the Monitoring Stand, A to D at the High Quality one, A to
-- F at the Ancient one (the count rides the server's marker). The column shows only where the server
-- publishes groups (src/stand.lua), so a base without a stand keeps the vanilla menu. The cell is the
-- game's own work checkbox with its box hidden, the letter in Bold over the game's square, all at the
-- game's 32 x 32 and in the frame the game builds the row; its click
-- event is the one the game's checkboxes use, hooked and filtered to our cells. Gamepad focus does not
-- reach the cell (it is not in the row's checkbox map): mouse only.
return function(E)
    local U = {}
    local X = E.stand
    local K = E.widgets or dofile(E.root .. 'src/widgets.lua')(E)
    local folder = '/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/WorkSuitabilityPreference/'
    local menuPath = folder .. 'WBP_WorkSuitabilityPreferenceMenu.WBP_WorkSuitabilityPreferenceMenu_C'
    local rowPath = folder .. 'WBP_WorlSuitabilityPreference_PalList.WBP_WorlSuitabilityPreference_PalList_C'
    local iconPath = '/Game/Pal/Blueprint/UI/UserInterface/MainMenu/Pal/WBP_MainMenu_Pal_WorkIcon.WBP_MainMenu_Pal_WorkIcon_C'
    local cellPath, clicked = K.CELL, K.CLICKED
    local ICON = 'assets/stand-group.png'
    local BOX = 'assets/stand-group-box.png'  -- the game's work box without its X (T_prt_checkbox_filter_off)
    local SIZE = 32                      -- the game's cell and icon size (SizeBoxSize in both blueprints)
    -- The game draws its 24 x 24 box texture over the whole 32 x 32 cell (PalCheckBox fills a 32 x 32
    -- canvas slot); the square does the same, and the letter grows with it from the level's size.
    local GROW = SIZE / 24
    -- The game's font sets a capital low in its line box: centred by the box, the letter sat 4 px of 30
    -- below the square's middle on PK's capture (2026-12-10, size 19: "the letters need to be centered
    -- better"; .local/stand-groups-20261210/in-game/center-230739.png). It is lifted by this share of its size.
    local LIFT = 0.225
    local PENDING = 5                    -- seconds a clicked group shows before the server's own word
    -- ESlateVisibility and EHorizontalAlignment/EVerticalAlignment values.
    local Visible, Collapsed, Hidden, HitTestInvisible = 0, 1, 2, 3
    local Fill, Center = 0, 2
    local rows, cells, headers, pending = {}, {}, {}, {}
    local serial, texture, boxTexture, queued, said, ready, boldSaid = 0, nil, nil, false, nil, false, false
    local anyShown = false               -- a row of the open menu shows a group: the column and header show
    local clock = E.clock or os.time
    -- Timing lines, only when the mod folder holds perf.txt (src/perf.lua); none in a test that gives no E.perf.
    local function none() end
    local perf = E.perf or {start = none, done = none}

    local util = E.util
    local read, object = util.read, util.find
    local function same(a, b) return E.valid(a) and E.valid(b) and a:GetFullName() == b:GetFullName() end
    local function construct(class, outer, name)
        serial = serial + 1
        local widget = StaticConstructObject(object(class), outer, FName('GG_StandGroup_' .. name .. '_' .. serial))
        assert(E.valid(widget), 'Cannot create the group ' .. name)
        return widget
    end
    -- A fixed 32 x 32 box, as the game's WrapSizeBox gives its cells and icons.
    local function sizeBox(outer)
        local box = construct('/Script/UMG.SizeBox', outer, 'Box')
        box:SetWidthOverride(SIZE)
        box:SetHeightOverride(SIZE)
        return box
    end
    -- Our box stays the last child of the game's box; true when it already was.
    local function keepLast(parent, box)
        local count = parent:GetChildrenCount()
        if same(box:GetParent(), parent) and same(parent:GetChildAt(count - 1), box) then return true end
        box:RemoveFromParent()
        return false
    end

    -- The Pal of a row: its instance id and, when the client has it, its actor.
    local function palOf(r)
        if not E.valid(r.slot) then return end
        local handle = read(function() return r.slot:GetHandle() end)
        if not E.valid(handle) then return end
        local instance = read(function()
            local g = handle.ID.InstanceId
            return {A = g.A, B = g.B, C = g.C, D = g.D}
        end)
        return instance, read(function() return handle:TryGetIndividualActor() end)
    end
    -- The group the server published on the Pal's actor and its stand's group count, or nil.
    local function served(actor)
        local class = object('/Script/Engine.SceneComponent')
        if not E.valid(actor) or not E.valid(class) then return end
        for _, item in ipairs(read(function() return actor:K2_GetComponentsByClass(class) end) or {}) do
            local c = read(function() return item:get() end)
            if E.valid(c) then
                local index, count = X.componentGroup(c)
                if index then return index, count end
            end
        end
    end

    -- The cell at the end of a row, after the combat checkbox.
    function U.addCell(row)
        local parent = read(function() return row.HorizontalBox_CheckBox end)
        if not E.valid(parent) or parent:GetChildrenCount() == 0 then return false end   -- the game's cells first
        local name = row:GetFullName()
        local r = rows[name] or {}
        rows[name] = r
        r.row = row
        if E.valid(r.box) and r.box:GetFullName() == r.path then
            if keepLast(parent, r.box) then return true end
        else
            local cell = object('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(row, object(cellPath), row:GetOwningPlayer())
            assert(E.valid(cell), 'Cannot create the group cell')
            cell:SetEnableClick(true)      -- the game's empty box, as for an unticked work type
            cell.IsEnableCheckBox = false  -- a click never ticks it; U.click handles it
            -- The game's box shows a tick when ticked and a red X when not (work forbidden); neither says a
            -- group (PK, 2026-12-10: "remove the X"), so it is hidden, after SetEnableClick shows it. Its square
            -- comes back below, without a mark ("with a square, the one used for the X or the checkmark but
            -- without the X or the checkmark"). The game's invisible button still takes the click.
            local tick = read(function() return cell.PalCheckBox end)
            if E.valid(tick) then tick:SetVisibility(Hidden) end
            local overlay = construct('/Script/UMG.Overlay', row.WidgetTree, 'Overlay')
            local frame = construct('/Script/UMG.Image', row.WidgetTree, 'Square')
            local label = construct('/Script/UMG.TextBlock', row.WidgetTree, 'Letter')
            if not E.valid(boxTexture) then
                boxTexture = object('/Script/Engine.Default__KismetRenderingLibrary'):ImportFileAsTexture2D(row, E.root .. BOX)
                assert(E.valid(boxTexture), 'Cannot load ' .. BOX)
            end
            frame:SetBrushFromTexture(boxTexture, true)
            frame:SetVisibility(HitTestInvisible)
            local box = sizeBox(row.WidgetTree)
            box:AddChild(overlay)
            local a = overlay:AddChildToOverlay(cell)
            a:SetHorizontalAlignment(Fill)
            a:SetVerticalAlignment(Fill)
            local f = overlay:AddChildToOverlay(frame)   -- the whole cell, as the game's box
            f:SetHorizontalAlignment(Fill)
            f:SetVerticalAlignment(Fill)
            local b = overlay:AddChildToOverlay(label)
            b:SetHorizontalAlignment(Center)
            b:SetVerticalAlignment(Center)
            label:SetVisibility(HitTestInvisible)
            -- The letter takes the face, colour and shadow of the row's level number, in Bold (PK, 2026-12-10:
            -- "more bold"; the level number is Medium, and the game's font has a Bold face its widgets use),
            -- grown with the square ("size is not the same": 24 to 32, about the height of the game's tick).
            local level = read(function() return row.Text_Pal_LevelValue end)
            if E.valid(level) then
                label:SetFont(level.Font)
                if not read(function()
                    local font = label.Font
                    font.TypefaceFontName = FName('Bold')
                    font.Size = math.floor(font.Size * GROW + 0.5)
                    label:SetFont(font)
                    return true
                end) and not boldSaid then
                    boldSaid = true
                    E.log('Monitoring Stand menu: the letter stays in the level\'s weight (Bold not set)')
                end
                local size = read(function() return label.Font.Size end)
                if type(size) == 'number' and size > 0 then label:SetRenderTranslation({X = 0, Y = -size * LIFT}) end
                label:SetColorAndOpacity(level.ColorAndOpacity)
                label:SetShadowColorAndOpacity(level.ShadowColorAndOpacity)
                label:SetShadowOffset(level.ShadowOffset)
            end
            cell:SetToolTipText(FText(E.texts().standGroupTip))
            box:SetVisibility(Collapsed)
            if r.cell then cells[r.cell] = nil end
            r.box, r.path, r.label, r.cellObject, r.cell = box, box:GetFullName(), label, cell, cell:GetFullName()
            r.visibility, r.text = Collapsed, nil
            cells[r.cell] = name
        end
        row:ArrangeHorizontalSlot_ForCheckBox(parent:AddChildToHorizontalBox(r.box))
        return true
    end
    function U.bind(row, slot)
        local name = row:GetFullName()
        rows[name] = rows[name] or {row = row}
        rows[name].slot = slot
        return U.addCell(row)
    end
    -- The header icon, after the combat icon.
    function U.addHeader(menu)
        local parent = read(function() return menu.HorizontalBox_WorkIcon end)
        if not E.valid(parent) or parent:GetChildrenCount() == 0 then return end
        local name = menu:GetFullName()
        local h = headers[name]
        if h and E.valid(h.box) and h.box:GetFullName() == h.path then
            if keepLast(parent, h.box) then return true end
        else
            local icon = object('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(menu, object(iconPath), menu:GetOwningPlayer())
            assert(E.valid(icon), 'Cannot create the group header icon')
            if not E.valid(texture) then
                texture = object('/Script/Engine.Default__KismetRenderingLibrary'):ImportFileAsTexture2D(menu, E.root .. ICON)
                assert(E.valid(texture), 'Cannot load ' .. ICON)
            end
            icon.WBP_IconPalWork.Icon:SetBrushFromTexture(texture, false)
            -- In colour: the widget starts black and white (its PalRetainerBox_Eff has MI_UIMonoColor), as the
            -- game greys a work type no Pal can do; IconOn clears that effect, as the game does for its own icons.
            icon:IconOn()
            icon:SetToolTipText(FText(E.texts().standGroupTip))
            local box = sizeBox(menu.WidgetTree)
            box:AddChild(icon)
            box:SetVisibility(Collapsed)
            h = {menu = menu, box = box, path = box:GetFullName(), visibility = Collapsed}
            headers[name] = h
        end
        menu:ArrangeHorizontalBoxSlot_ForSuitabilityIcon(parent:AddChildToHorizontalBox(h.box))
        return true
    end

    -- A row's group now and its stand's group count: the server's, or a click it has not answered yet
    -- (5 s at most).
    -- The player's own choice (Mod Settings menu, config.lua standBreaks): false shows no column, no header.
    local function columnOff() return E.config.standBreaks == false end
    local function current(r, now)
        if columnOff() then return nil end
        local instance, actor = palOf(r)
        local index, count = served(actor)
        local key = instance and X.key(instance)
        local wish = key and pending[key]
        if wish then
            if index == wish.index or now - wish.at > PENDING or now < wish.at then pending[key] = nil
            else index, count = wish.index, wish.count end
        end
        return index, instance, count
    end
    local function show(record, visibility)
        if record.visibility ~= visibility then
            record.box:SetVisibility(visibility)
            record.visibility = visibility
        end
    end
    local function live(r, name) return E.valid(r.row) and r.row:GetFullName() == name end
    local function built(record) return E.valid(record.box) and record.box:GetFullName() == record.path end
    -- One row as its group says: the letter, its permission, shown; without a group, hidden while
    -- another row shows one (the column stays straight), else collapsed (the vanilla menu).
    local function paint(r, index, any)
        show(r, index and Visible or (any and Hidden or Collapsed))
        if index and r.text ~= X.GROUPS[index] then
            r.label:SetText(FText(X.GROUPS[index]))
            r.text = X.GROUPS[index]
        end
        if index then
            local allowed = read(function() return r.row.bEnableOperation end) ~= false
            if r.allowed ~= allowed then r.cellObject:SetOperationPermission(allowed); r.allowed = allowed end
        end
    end
    local function paintHeaders(any)
        for name, h in pairs(headers) do
            if not E.valid(h.menu) or h.menu:GetFullName() ~= name then headers[name] = nil
            elseif built(h) then show(h, any and not columnOff() and Visible or Collapsed) end
        end
    end
    -- Every cell and header, from what the server published and what was just clicked. Called from hooks
    -- too, so it never registers one (JEU.md); U.refresh, the timer's entry, installs them first.
    local function paintAll(now)
        now = now or clock()
        local shown, any = {}, false
        local total, withPal, withActor, withGroup = 0, 0, 0, 0
        for name, r in pairs(rows) do
            if not live(r, name) then
                if r.cell then cells[r.cell] = nil end
                rows[name] = nil
            elseif built(r) then
                local index = current(r, now)
                shown[name] = index or false
                any = any or index ~= nil
                -- What the client sees of each row, said once per change: where a missing column stops.
                local instance, actor = palOf(r)
                total = total + 1
                if instance then withPal = withPal + 1 end
                if E.valid(actor) then withActor = withActor + 1 end
                if served(actor) then withGroup = withGroup + 1 end
            end
        end
        local summary = total > 0 and string.format('%d row(s), %d with a Pal, %d with its actor, %d with a group',
            total, withPal, withActor, withGroup) or nil
        if summary and summary ~= said then E.log('Monitoring Stand menu: ' .. summary) end
        said = summary or said
        anyShown = any
        for name, index in pairs(shown) do paint(rows[name], index, any) end
        paintHeaders(any)
    end
    -- The game announces the menu's class when it loads (main.lua, NotifyOnNewObject): the hooks go in then. Until then the
    -- 1 s timer looks the paths up only every 30 s (a miss is not cached, so each look is a full search of the game's
    -- objects): the fallback covers an announcement that never comes. Once announced, the timer retries until ready.
    local announced, nextLook = false, nil
    function U.announced()
        announced = true
        U.installHooks()
    end
    -- The 1 s timer: hooks for classes that appeared since, then every cell.
    function U.refresh(now)
        now = now or clock()
        -- A dedicated server never loads these classes: looking their paths up every second finds nothing.
        if E.runtime.dedicatedServer() ~= true and not ready and (announced or not nextLook or now >= nextLook) then
            nextLook = now + 30
            U.installHooks()
        end
        paintAll(now)
    end
    -- One row, at once, as the game binds it: the menu paints its first frame with the group in place.
    -- The first row with a group brings the column and header for every row (one whole refresh).
    function U.touch(row, now)
        local name = row:GetFullName()
        local r = rows[name]
        if not r or not live(r, name) or not built(r) then return end
        now = now or clock()
        local index = current(r, now)
        if index and not anyShown then return paintAll(now) end
        paint(r, index, anyShown and not columnOff())
    end
    -- A click on one of our cells: the next group, sent to the server, shown at once.
    function U.click(cell, now)
        local name = cells[cell:GetFullName()]
        local r = name and rows[name]
        if not r or not E.valid(r.row) then return false end
        if read(function() return r.row.bEnableOperation end) == false then return false end
        now = now or clock()
        local index, instance, count = current(r, now)
        if not index or not instance or not count then return false end
        local nextIndex = index % count + 1
        local controller = r.row:GetOwningPlayer()
        local net = controller.Transmitter:GetMapObject()
        net:RequestRepair_ToServer(X.encode(instance, nextIndex))
        pending[X.key(instance)] = {index = nextIndex, count = count, at = now}
        E.log(string.format('Monitoring Stand menu: group %s asked for a Pal (%d groups here)', X.GROUPS[nextIndex], count))
        paintAll(now)
        return true
    end

    -- The game adds its own cells and icons in these functions. A hook on a Blueprint function runs after
    -- its body (GG's World Settings and reward rows rely on it), so ours go in at once, in the same frame,
    -- and the menu paints with them (PK, 2026-12-10: the vanilla renders instantly, GG's part "loads up").
    -- Were the game's cells not there yet, the next tick tries again.
    local function now(label, fn)
        local ok, done = E.guard(label, fn)
        if ok and not done then ExecuteInGameThreadWithDelay(0, function() E.guard(label, fn) end) end
    end
    -- One whole refresh after a menu's rows are bound: the diagnostic line and anything a row missed.
    local function refreshSoon()
        if queued then return end
        queued = true
        ExecuteInGameThreadWithDelay(0, function() queued = false; E.guard('Monitoring Stand menu refresh', U.refresh) end)
    end
    -- The game opens the menu on a container in SetTargetContainer: it clears its list, then creates and
    -- binds every row inside that same call, and this hook runs after it. The rows in this menu's list are
    -- this opening's; any other (an earlier opening, another menu) is forgotten at once, though the
    -- engine has not collected it yet, so it never sets this menu's column. The column and header then
    -- follow this opening's rows, in the same frame.
    function U.forget(menu)
        local list = read(function() return menu.WBP_PalCommonScrollList_PalList.ScrollBox_0 end)
        for name, r in pairs(rows) do
            local parent = E.valid(r.row) and read(function() return r.row:GetParent() end)
            if not E.valid(parent) or (E.valid(list) and not same(parent, list)) then
                if r.cell then cells[r.cell] = nil end
                rows[name] = nil
            end
        end
        paintAll()
    end
    -- The callbacks are made once: the registry adds a function once, by identity.
    local function onTarget(context)
        local menu = context:get()
        E.guard('Monitoring Stand menu opening', function() U.forget(menu) end)
    end
    local function onHeader(context)
        local menu = context:get()
        now('Monitoring Stand group header', function()
            if not E.valid(menu) or not U.addHeader(menu) then return false end
            paintHeaders(anyShown)
            return true
        end)
    end
    local function onCheckBox(context)
        local row = context:get()
        now('Monitoring Stand group cell', function()
            if not E.valid(row) or not U.addCell(row) then return false end
            U.touch(row)
            return true
        end)
    end
    local function onBind(context, slot)
        local row, value = context:get(), slot:get()
        now('Monitoring Stand group cell', function()
            if not E.valid(row) or not U.bind(row, value) then return false end
            U.touch(row)
            return true
        end)
        refreshSoon()
    end
    local function onClick(context)
        local cell = context:get()
        E.guard('Monitoring Stand group click', function() if cells[cell:GetFullName()] then U.click(cell) end end)
    end
    -- 'perf stand hooks start' and 'perf stand hooks done (lookups before announce N)', once a run: around the call that
    -- hooks the menu (from the announcement, or from the 30 s look that finds the class without one). N counts the class
    -- lookups the timer made before the announcement.
    local early, timed = 0, false
    local function timing()
        if ready or timed then return end
        timed = true
        return perf.start('stand hooks')
    end
    local function doneTiming(mark)
        if mark then perf.done('stand hooks', mark, 'lookups before announce ' .. early) end
    end
    -- One lookup per class (the menu, the row, the cell), kept by the object cache once found; a class in memory has its
    -- functions, so each hook goes in without its own lookup (src/widgets.lua). The cell's click may be in already: the
    -- colour card hooks the same class, and our function is then only added to its list.
    function U.installHooks()
        local mark = announced and timing()
        local function present(path)
            if not announced then early = early + 1 end
            return E.valid(object(path))
        end
        if not present(menuPath) then return doneTiming(mark) end
        mark = mark or timing()
        K.hook(menuPath .. ':SetTargetContainer', onTarget, nil, true)
        local header = K.hook(menuPath .. ':SetupSuitabilityIcon', onHeader, nil, true)
        local bind = false
        if present(rowPath) then
            K.hook(rowPath .. ':SetupCheckBox', onCheckBox, nil, true)
            bind = K.hook(rowPath .. ':BindFromSlot', onBind, nil, true)
        end
        local click = (K.hooked(cellPath .. clicked) or present(cellPath)) and K.hook(cellPath .. clicked, onClick, nil, true)
        if not ready and header and bind and click then
            ready = true
            E.log('Monitoring Stand menu: hooks ready')
        end
        doneTiming(mark)
    end
    U.menuPath = menuPath
    return U
end
