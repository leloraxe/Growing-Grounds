return function(E, Runtime)
    local UI = {}
    local rowPath = '/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Task/WBP_IngameMenu_MissionLevelEffect.WBP_IngameMenu_MissionLevelEffect_C'
    local screenPath = '/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C'
    local attached, owned, columns, lastWritten = {}, {}, {}, {}
    local constructHookInstalled = false
    local screenHooks = {}
    -- Engine enum values: ESlateVisibility and EVerticalAlignment/EHorizontalAlignment.
    local SelfHitTestInvisible, Hidden, Collapsed, Center = 4, 2, 1, 2
    local object = E.util.find
    local function text(value) return FText(value) end
    -- label names the row in the log; text is its title's key in the game's language.
    local specs = {
        {key='range', label='Base Range Bonus', text='rangeRow', icon='base-range.png'},
        {key='palbox', label='Palbox Boxes', text='palboxRow', icon='palbox-bonus.png'},
        -- Whole percent like the range row: the value text carries the sign-free '%'.
        {key='torch', label='Torch Burn Time', text='torchRow', icon='torch-bonus.png', suffix='%'},
        {key='structure', label='Structure Health', text='structureRow', icon='structure-health.png', suffix='%'},
        -- Last, side by side: both start after a base level, so they appear together on the bottom row
        -- (PK, 2026-12-10: "move chest slots bonus and EXP to the bottom row").
        {key='chest', label='Bonus Chest Slots', text='chestRow', icon='chest-bonus.png'},
        {key='palExp', label='Pal EXP Bonus', text='palExpRow', icon='pal-exp-bonus.png', suffix='%'},
    }
    -- Grid rows of two cells: Pals | bases, range | Palbox, torches | structures, chests | Pal EXP.
    local gridBoxes = 4
    -- Grid order: two native rows, then ours; two cells per row.
    local order={'pal','base'}
    for _,spec in ipairs(specs) do order[#order+1]=spec.key end
    local suffixes={}
    for _,spec in ipairs(specs) do suffixes[spec.key]=spec.suffix or '' end
    local function gain(value) return string.format('%.0f', value - 100) end
    local valueGutter = 4 -- clearance between a value and the chevrons
    -- Grid geometry, in the reward canvas' units (the same frame as the 4-task list above it).
    local rowGap, columnGap = 6, 12 -- below each grid row (the native pitch is 32 + 4), and between the two columns
    -- The whole reward section is wider than the game's 656, into the margin of the panel behind it (about
    -- 758 units wide, measured on a capture): 728 leaves 15 units of panel on each side. The section's slot is
    -- anchored at the centre with alignment 0.5 (CanvasPanelSlot_7 of WBP_IngameMenu_Mission), so a larger
    -- size stays centred; the title, the LineU/LineD separators and the grid stack stretch with it.
    local rewardWidth = 728
    local rowInset = 24 -- the native line sits 12 in from each side of its cell
    local titleGap = 12 -- fixed clearance between a title and its values
    local titleScaleMin = 0.25 -- the one title scale never goes below this, whatever the language
    local taskClearance, titleLift, titleFallback = 4, 4, 21 -- margin, title offset, title height
    -- The level-up screen's task rows: VerticalBox_1 stacks up to four from -212, each 72 high plus 4 padding.
    local taskNames = {'WBP_IngameMenu_MissionList', 'WBP_IngameMenu_MissionList_1', 'WBP_IngameMenu_MissionList_2', 'WBP_IngameMenu_MissionList_3'}
    local taskTop, taskRow, taskPadding = -212, 72, 4
    local taskBottom = taskTop + #taskNames * (taskRow + taskPadding) -- 4th task slot: 92
    -- The reward section's native frame (CampInfo canvas: Top 148, 656 x 152; inner box 138 high).
    local nativeTop, nativeHeight, nativeInner = 148, 152, 138
    local nativeArea = 108 -- the game's room for rewards: three rows of 32 + 4
    local sizeBoxClass, canvasClass = '/Script/UMG.SizeBox', '/Script/UMG.CanvasPanel'
    local userScale = 7 -- EStretch::UserSpecified (6 is ScaleBySafeZone, which ignores the scale)
    -- The nearest widget of a class at or above a widget.
    local function climb(widget, class)
        local node = widget
        while E.valid(node) and not node:IsA(class) do node = node:GetParent() end
        return node
    end
    local function slotState(child)
        local slot = child.Slot
        local p, s = slot.Padding, slot.Size
        return {padding={Left=p.Left,Top=p.Top,Right=p.Right,Bottom=p.Bottom},size={Value=s.Value,SizeRule=s.SizeRule},
            horizontal=slot.HorizontalAlignment,vertical=slot.VerticalAlignment}
    end
    local function applySlot(slot, state)
        slot:SetPadding(state.padding)
        slot:SetSize(state.size)
        slot:SetHorizontalAlignment(state.horizontal)
        slot:SetVerticalAlignment(state.vertical)
    end
    -- The parts of a restyled row, read back from its tree so a reload finds them again.
    local function parts(row)
        local values = row.Image_Arrow:GetParent()
        local box = climb(values, sizeBoxClass)
        return {line=box:GetParent(), values=values, box=box}
    end
    -- Native row: CanvasPanel > HorizontalBox [icon, title, Fill spacer, current, arrow, next].
    -- Restyled in place, once, to the same line [icon, title (Fill), gap, values (Auto, at the right edge)]:
    -- the row widget, its Base plate, SetEffectInfo and the game's own references stay valid.
    local function restyle(row)
        local arrow, title = row.Image_Arrow, row.Text_Efefct
        if arrow:GetParent():GetFullName():find('GG_Values', 1, true) then return end
        local line = title:GetParent()
        assert(line:IsA('/Script/UMG.HorizontalBox'), 'Reward title is not in its native line')
        local canvas = line:GetParent()
        assert(E.valid(canvas) and canvas:IsA(canvasClass), 'Reward line is not on its native canvas')
        local current, following = climb(row.Text_Num_Pre, sizeBoxClass), climb(row.Text_Num_Aft, sizeBoxClass)
        assert(E.valid(current) and E.valid(following), 'Reward values are missing their boxes')
        local function make(class, name)
            local widget = StaticConstructObject(object(class), row.WidgetTree, FName(name))
            assert(E.valid(widget), 'Cannot create ' .. name)
            return widget
        end
        local titleFit = make('/Script/UMG.ScaleBox', 'GG_TitleFit')
        local values, box = make('/Script/UMG.HorizontalBox', 'GG_Values'), make(sizeBoxClass, 'GG_ValuesBox')
        -- Values keep their native slots (padding, alignment) in a group of their own.
        local moved = {}
        for _, child in ipairs({current, arrow, following}) do moved[#moved+1] = {child=child, state=slotState(child)} end
        for index = line:GetChildrenCount() - 1, 0, -1 do
            local child = line:GetChildAt(index)
            if child:IsA('/Script/UMG.Spacer') then child:RemoveFromParent() end
        end
        for _, item in ipairs(moved) do item.child:RemoveFromParent() end
        title:RemoveFromParent()
        -- Every title takes the one scale of the grid (fitHeight): left aligned, 1 until measured.
        titleFit:SetStretch(userScale)
        titleFit:SetUserSpecifiedScale(1)
        local titleSlot = titleFit:AddChild(title)
        titleSlot:SetHorizontalAlignment(1) -- HAlign_Left
        titleSlot:SetVerticalAlignment(Center)
        local lineSlot = line:AddChildToHorizontalBox(titleFit)
        lineSlot:SetSize({Value=1,SizeRule=1})
        lineSlot:SetHorizontalAlignment(0)
        lineSlot:SetVerticalAlignment(Center)
        for _, item in ipairs(moved) do applySlot(values:AddChildToHorizontalBox(item.child), item.state) end
        -- The values never scale: their box is as wide as they are (fitValues sets the number boxes).
        local boxSlot = box:AddChild(values)
        boxSlot:SetHorizontalAlignment(1)
        boxSlot:SetVerticalAlignment(Center)
        -- Auto width, flush with the right edge of the cell.
        local valuesSlot = line:AddChildToHorizontalBox(box)
        valuesSlot:SetSize({Value=1,SizeRule=0})
        valuesSlot:SetHorizontalAlignment(3) -- HAlign_Right
        valuesSlot:SetVerticalAlignment(Center)
    end
    local function wrapValue(row, field)
        local main = row[field]
        local box = main:GetParent()
        local group = StaticConstructObject(object('/Script/UMG.HorizontalBox'), row.WidgetTree, FName('GG_' .. field .. '_Group'))
        local unit = StaticConstructObject(object('/Script/UMG.TextBlock'), row.WidgetTree, FName('GG_' .. field .. '_Percent'))
        assert(E.valid(group) and E.valid(unit), 'Cannot create inline range labels')
        main:RemoveFromParent()
        group:AddChildToHorizontalBox(main):SetVerticalAlignment(Center)
        group:AddChildToHorizontalBox(unit):SetVerticalAlignment(Center)
        local outerSlot = box:AddChild(group)
        outerSlot:SetHorizontalAlignment(Center)
        outerSlot:SetVerticalAlignment(Center)
        unit:SetVisibility(SelfHitTestInvisible)
    end
    local function paintSuffix(main, index, scale, value)
        -- Copy the native face, weight and shadow; change only size and tint.
        local suffix = main:GetParent():GetChildAt(index)
        suffix:SetFont(main.Font)
        suffix.Font.Size = math.max(1, math.floor(main.Font.Size * scale + 0.5))
        suffix:SetFont(suffix.Font)
        suffix:SetShadowColorAndOpacity(main.ShadowColorAndOpacity)
        suffix:SetShadowOffset(main.ShadowOffset)
        suffix:SetColorAndOpacity(main.ColorAndOpacity)
        suffix:SetRenderOpacity(main.RenderOpacity)
        suffix:SetText(text(value))
    end
    -- One width for every value box of the grid: the widest natural current or next text of the rows
    -- shown, plus a small gutter on each side, so the arrows line up in both columns and the numbers
    -- keep their native size. Returns false until every shown value is measurable; nothing is written before.
    local function fitValues(shown, state)
        local widest = 0
        for _, reward in ipairs(shown) do
            for _, field in ipairs({'Text_Num_Pre','Text_Num_Aft'}) do
                local main = reward[field]
                -- A hidden or empty next value takes no part in the width.
                if field=='Text_Num_Pre' or (not state.atMaximum and main:GetText():ToString() ~= '') then
                    local holder = main:GetParent()
                    -- A range value is a group of digits and percent; the others are the text itself.
                    local sizes = {main:GetDesiredSize()}
                    if not holder:IsA(sizeBoxClass) then
                        sizes = {holder:GetDesiredSize(), main:GetDesiredSize(), holder:GetChildAt(1):GetDesiredSize()}
                    end
                    -- A closed/unconstructed Slate tree can report zero even
                    -- for nonempty text. Never commit those sizes.
                    for _, size in ipairs(sizes) do
                        if not (size.X>0 and size.X<math.huge and size.Y>0 and size.Y<math.huge) then return false end
                    end
                    widest = math.max(widest, sizes[1].X)
                end
            end
        end
        local width = math.ceil(widest + 2 * valueGutter)
        for _, reward in ipairs(shown) do
            for _, field in ipairs({'Text_Num_Pre','Text_Num_Aft'}) do
                local box = climb(reward[field], sizeBoxClass)
                if box.WidthOverride ~= width then box:SetWidthOverride(width) end
            end
        end
        return true, width
    end
    -- Bottom of the last task row that takes room (visible or hidden, not collapsed), in the section's frame.
    -- Rows are read from the widgets: their visibility and, when nonzero, their desired height; a zero
    -- measurement is never used (the native 72 stands in). Any row that cannot be read gives the bound
    -- of the native 4th slot, which is always safe.
    local function taskBound(screen)
        local bottom = taskTop
        for _, name in ipairs(taskNames) do
            local task = screen[name]
            if not E.valid(task) then return taskBottom end
            local ok, visibility = pcall(function() return task:GetVisibility() end)
            if not ok or type(visibility) ~= 'number' then return taskBottom end
            if visibility ~= Collapsed then
                local height = taskRow
                local measured, size = pcall(function() return task:GetDesiredSize() end)
                if measured and type(size) == 'table' and type(size.Y) == 'number' and size.Y > 0 and size.Y < math.huge then height = size.Y end
                bottom = bottom + height + taskPadding
            end
        end
        return bottom
    end
    -- Sizes the values and the section for the rows in `shown` (two per grid row).
    -- Returns false until every needed size is measurable; nothing is written before.
    local function fitHeight(screen, grid, shown, tasksBottom, valueWidth)
        local inner = grid.vertical:GetParent()
        if not E.valid(inner) then return true end
        local section = inner:GetParent()
        if not E.valid(section) or not E.valid(section.Slot) or not section.Slot:IsA('/Script/UMG.CanvasPanelSlot') then return true end
        if not grid.position then
            local p, size = section.Slot:GetPosition(), section.Slot:GetSize()
            -- A grid left by an earlier run sits in a section that run already moved: its slot is no
            -- baseline. The native frame is the game's own (the bottom edge never moves), so use it.
            if grid.adopted then
                grid.position, grid.size = {X=p.X,Y=nativeTop}, {X=size.X,Y=nativeHeight}
            else
                grid.position, grid.size = {X=p.X,Y=p.Y}, {X=size.X,Y=size.Y}
            end
            if E.valid(inner.Slot) and inner.Slot:IsA('/Script/UMG.CanvasPanelSlot') then
                local box = inner.Slot:GetSize()
                grid.inner = {X=box.X,Y=grid.adopted and nativeInner or box.Y}
            end
        end
        local function sized(size) return size and size.Y>0 and size.Y<math.huge end
        local frame = rewardWidth
        local line, icon, cells = 0, 0, {}
        for _, row in ipairs(shown) do
            local part = parts(row)
            local lineSize, first = part.line:GetDesiredSize(), part.line:GetChildAt(0)
            local iconSize = first:GetDesiredSize()
            if not (sized(lineSize) and sized(iconSize) and iconSize.X>0 and iconSize.X<math.huge) then return false end
            line = math.max(line, lineSize.Y)
            icon = math.max(icon, iconSize.X + first.Slot.Padding.Right)
            -- What a cell's values take besides their two boxes: the arrow and the native slot paddings.
            local arrow, fixed = row.Image_Arrow:GetDesiredSize(), 0
            for index = 0, part.values:GetChildrenCount() - 1 do
                local pad = part.values:GetChildAt(index).Slot.Padding
                fixed = fixed + pad.Left + pad.Right
            end
            local titleWide = row.Text_Efefct:GetDesiredSize()
            cells[#cells+1] = {row=row, part=part, title=type(titleWide)=='table' and titleWide.X or 0,
                fixed=fixed + (type(arrow)=='table' and arrow.X or 0)}
        end
        local title = screen.Text_CampLevelEffect
        local titleHeight = titleFallback
        if E.valid(title) then
            local size = title:GetDesiredSize()
            if sized(size) then titleHeight = size.Y end
        end
        -- One title scale for the whole grid: the scale the tightest cell needs to fit its title between the
        -- icon and the values, with a fixed gap, never above 1. Every title takes it, so the sizes agree.
        -- A title that cannot be measured sets no limit; without value widths the scale is left as it was.
        if valueWidth then
            local room = (frame - columnGap) / 2 - rowInset - icon
            local scale = 1
            for _, cell in ipairs(cells) do
                if cell.title > 0 and cell.title < math.huge then
                    scale = math.min(scale, (room - titleGap - 2 * valueWidth - cell.fixed) / cell.title)
                end
            end
            scale = math.floor(math.max(titleScaleMin, scale) * 1000) / 1000
            for _, cell in ipairs(cells) do
                local fit = cell.row.Text_Efefct:GetParent()
                if fit.Stretch ~= userScale then fit:SetStretch(userScale) end
                if math.abs((fit.UserSpecifiedScale or 0) - scale) > 0.0001 then fit:SetUserSpecifiedScale(scale) end
                local slot = cell.part.box.Slot
                if slot.Padding.Left ~= titleGap then slot:SetPadding({Left=titleGap,Top=0,Right=0,Bottom=0}) end
            end
        end
        -- Rows keep the native height, three grid rows the game's own room. The section rises only
        -- as a guard (a taller measured row), and then only until its title clears the last task row shown.
        local maxExtra = math.max(0, grid.position.Y - (tasksBottom + taskClearance + titleLift + titleHeight))
        local gridRows = math.max(1, math.ceil(#shown / 2))
        local total = gridRows * (line + rowGap)
        local extra = math.max(0, math.min(total - nativeArea, maxExtra))
        -- The bottom-anchored separator and button stay put as the section grows upward.
        local y = grid.position.Y - extra
        if section.Slot:GetPosition().Y ~= y then section.Slot:SetPosition({X=grid.position.X,Y=y}) end
        local have = section.Slot:GetSize()
        if have.X ~= frame or have.Y ~= grid.size.Y + extra then section.Slot:SetSize({X=frame,Y=grid.size.Y + extra}) end
        -- The grid takes the section's full width, the separator's, centred by its own slot anchor.
        if grid.inner then
            local want = {X=frame, Y=grid.inner.Y + extra}
            local innerHave = inner.Slot:GetSize()
            if innerHave.X ~= want.X or innerHave.Y ~= want.Y then inner.Slot:SetSize(want) end
        end
        grid.frame = frame
        return true
    end
    -- Two cells per HorizontalBox, boxes in order: the rows that are shown fill the cells
    -- first, disabled rows follow collapsed (kept alive, so the game and we still find them).
    local function arrange(grid, rows, enabled)
        local shown, parked = {}, {}
        for _, key in ipairs(order) do
            local row = rows[key]
            if E.valid(row) then
                if enabled[key] then shown[#shown+1] = row else parked[#parked+1] = row end
            end
        end
        local names = {}
        for _, row in ipairs(shown) do names[#names+1] = row:GetFullName() end
        names[#names+1] = '|'
        for _, row in ipairs(parked) do names[#names+1] = row:GetFullName() end
        local layout = table.concat(names, ',')
        if grid.layout ~= layout then
            for _, box in ipairs(grid.boxes) do
                local children = {}
                for index = 0, box:GetChildrenCount() - 1 do children[#children+1] = box:GetChildAt(index) end
                for _, child in ipairs(children) do child:RemoveFromParent() end
            end
            -- Half the column gap on the inner side of each cell; the outer sides meet the separators.
            local function cell(box, widget, column)
                local slot = box:AddChildToHorizontalBox(widget)
                slot:SetSize({Value=1,SizeRule=1})
                slot:SetPadding({Left=column == 1 and 0 or columnGap / 2,Top=0,Right=column == 1 and columnGap / 2 or 0,Bottom=0})
                slot:SetHorizontalAlignment(0)
                slot:SetVerticalAlignment(0)
            end
            for index, box in ipairs(grid.boxes) do
                local first = 2 * index - 1
                local count = math.max(0, math.min(2, #shown - first + 1))
                for place = first, first + count - 1 do cell(box, shown[place], place - first + 1) end
                -- An odd last row keeps its half width next to an invisible filler.
                cell(box, grid.gaps[index], 2)
                grid.gaps[index]:SetVisibility(count == 1 and Hidden or Collapsed)
                if index == #grid.boxes then for _, row in ipairs(parked) do cell(box, row, 2) end end
                box:SetVisibility(count > 0 and SelfHitTestInvisible or Collapsed)
            end
            grid.layout = layout
        end
        return shown
    end
    local function paintRange(row, state, title)
        local before = math.floor(state.currentPercent + 0.5)
        row:SetEffectInfo(before, state.nextPercent or before, state.atMaximum, state.canLevelup)
        row.Image_Icon:SetBrushFromTexture(row.Texture, false)
        row.Text_Efefct:SetText(text(title))
        row.Text_Num_Pre:SetText(text(gain(state.currentPercent)))
        local showNext=not state.atMaximum and state.nextPercent~=nil
        row.Text_Num_Aft:SetText(text(state.nextPercent and gain(state.nextPercent) or ''))
        paintSuffix(row.Text_Num_Pre, 1, 2/3, '%')
        paintSuffix(row.Text_Num_Aft, 1, 2/3, state.nextPercent and '%' or '')
        -- Hidden preserves the game's two value columns while replication catches up.
        row.Image_Arrow:SetVisibility(showNext and SelfHitTestInvisible or Hidden)
        row.SizeBox_Aft:SetVisibility(showNext and SelfHitTestInvisible or Hidden)
        row:ForceLayoutPrepass()
        -- Construct can rebuild Slate outside UI.update. Its post-hook uses
        -- this same current painter; the next visible update must remeasure.
        lastWritten[row:GetFullName()] = nil
    end
    local function paint(row, entry)
        local state=entry.state
        if entry.kind=='range' then paintRange(row,state,entry.title);return end
        local suffix=suffixes[entry.kind]
        local current,nextValue=state[entry.kind..'Current'],state[entry.kind..'Next']
        row:SetEffectInfo(current,nextValue or current,state.atMaximum,state.canLevelup)
        row.Image_Icon:SetBrushFromTexture(row.Texture,false)
        row.Text_Efefct:SetText(text(entry.title))
        row.Text_Num_Pre:SetText(text(current..suffix))
        row.Text_Num_Aft:SetText(text(nextValue and nextValue..suffix or ''))
        local showNext=not state.atMaximum and nextValue~=nil
        row.Image_Arrow:SetVisibility(showNext and SelfHitTestInvisible or Hidden)
        row.SizeBox_Aft:SetVisibility(showNext and SelfHitTestInvisible or Hidden)
        lastWritten[row:GetFullName()]=nil
    end
    local function installConstructHook()
        if constructHookInstalled then return end
        -- Blueprint Construct runs again when Slate rebuilds the row. Its
        -- defaults are InfoMsgId=None and Texture=null. Repair only our rows
        -- in a post-hook, after the game's own initialization has completed.
        RegisterHook(rowPath .. ':Construct', function(context)
            E.guard('reward reconstruction', function()
                local row = context:get()
                if not E.valid(row) then return end
                local state = owned[row:GetFullName()]
                if state and (state.kind=='range' or state.state[state.kind..'Current']~=nil) then paint(row, state) end
            end)
        end)
        constructHookInstalled = true
    end
    -- GG row `key` of this screen, wherever the grid currently holds it.
    local function findRow(grid, name)
        if not name then return end
        for _, box in ipairs(grid.boxes) do
            for index = 0, box:GetChildrenCount() - 1 do
                local child = box:GetChildAt(index)
                if child:GetFullName() == name then return child end
            end
        end
    end
    -- The game's own vertical box, also when the rows already sit in a grid of ours.
    local function verticalOf(example)
        local box = example:GetParent()
        if E.valid(box) and box:GetFullName():find('GG_RewardRow', 1, true) then box = box:GetParent() end
        return box
    end
    -- Four GG rows of two cells replace the vertical list of rewards in the game's own box.
    -- A grid left in the tree by an earlier run of this script is adopted, not duplicated.
    local function buildGrid(screen, vertical, example)
        local grid = {vertical=vertical, boxes={}, gaps={}, visible={},
        }
        for index = 0, vertical:GetChildrenCount() - 1 do
            local child = vertical:GetChildAt(index)
            local number = tonumber(child:GetFullName():match('GG_RewardRow(%d)$'))
            if number and number >= 1 and number <= gridBoxes then grid.boxes[number] = child end
        end
        local adopted = #grid.boxes == gridBoxes
        grid.adopted = adopted
        if not adopted then grid.boxes = {} end
        for index = 1, gridBoxes do
            if adopted then
                for place = 0, grid.boxes[index]:GetChildrenCount() - 1 do
                    local child = grid.boxes[index]:GetChildAt(place)
                    if child:GetFullName():match('GG_RewardGap%d$') then grid.gaps[index] = child end
                end
            else
                grid.boxes[index] = StaticConstructObject(object('/Script/UMG.HorizontalBox'), screen.WidgetTree, FName('GG_RewardRow' .. index))
            end
            if not grid.gaps[index] then
                grid.gaps[index] = StaticConstructObject(object('/Script/UMG.Spacer'), screen.WidgetTree, FName('GG_RewardGap' .. index))
            end
            assert(E.valid(grid.boxes[index]) and E.valid(grid.gaps[index]), 'Cannot create the reward grid')
        end
        for _, native in ipairs({screen.WBP_IngameMenu_MissionLevelEffect, example}) do
            if E.valid(native) then restyle(native) end
        end
        for _, box in ipairs(grid.boxes) do
            if not adopted then vertical:AddChildToVerticalBox(box):SetPadding({Left=0,Top=0,Right=0,Bottom=rowGap})
            elseif box.Slot.Padding.Bottom ~= rowGap then box.Slot:SetPadding({Left=0,Top=0,Right=0,Bottom=rowGap}) end
        end
        return grid
    end
    -- opening: called from the screen's own opening (OnSetup, Construct), which may run before CommonUI
    -- activates it; every other caller paints only an open screen.
    function UI.update(screen, opening)
        if not E.valid(screen) or not (opening or screen:IsActivated()) then return end
        local model=screen:GetBaseCampModel()
        if not E.valid(model) or not model:IsAvailable() then return end
        local example=screen.WBP_IngameMenu_MissionLevelEffect_1
        if not E.valid(example) then return end
        local key=screen:GetFullName()
        local known=columns[key]
        -- Once placed, the native rows live in the grid; the game's own box is remembered.
        local parent=known and known.vertical or verticalOf(example)
        if not E.valid(parent) then return end
        local state=Runtime.snapshot(model)
        -- Preserve the last coherent rewards while the server's three fields
        -- arrive separately. A missing packet is not a disabled chest bonus.
        if state.previewPending then return end
        local needsLayout=false
        if not known then
            columns[key]=buildGrid(screen,parent,example)
            attached[key]={}
            needsLayout=true
        end
        local grid=columns[key]
        if not grid.layout then needsLayout=true end
        -- The task list can change under the open screen (a level-up): fit again when its bottom moves.
        local tasksBottom=taskBound(screen)
        if grid.taskBound~=tasksBottom then needsLayout=true end
        -- The grid follows the section's width: fit again when the game's frame changes.
        local section=grid.vertical:GetParent()
        section=E.valid(section) and section:GetParent()
        local frame=section and E.valid(section) and E.valid(section.Slot) and section.Slot:IsA('/Script/UMG.CanvasPanelSlot')
            and section.Slot:GetSize().X or nil
        if frame and grid.frame~=frame then needsLayout=true end
        local texts=E.texts()
        state.canLevelup=screen.CanLevelup
        local rows,signatures={pal=screen.WBP_IngameMenu_MissionLevelEffect,base=example},{}
        -- A bonus that has not started yet stays hidden (PK, 2026-12-10: "mask them until level 9"):
        -- chest slots, Pal EXP, torches and structure health show from the level whose upgrade gives the
        -- first one, 0 -> 1. The Palbox row holds a total of boxes, not a bonus: it starts when the total
        -- first grows. At Palbox start level 1 it is always there, as before the start levels, and so is a
        -- fixed capacity (starting = maximum boxes), which a start level cannot delay.
        local function started(current,nextValue) return current~=nil and not (current==0 and (nextValue or 0)==0) end
        local first=state.palboxFirst
        local palbox=state.palboxCurrent~=nil and (state.palboxStartLevel==nil or state.palboxStartLevel<=1
            or (first~=nil and first==state.palboxLast)
            or started(state.palboxCurrent-(first or 0),(state.palboxNext or 0)-(first or 0)))
        local enabled={pal=true,base=true,range=state.rangeEnabled~=false,chest=started(state.chestCurrent,state.chestNext),
            palbox=palbox,torch=started(state.torchCurrent,state.torchNext),palExp=started(state.palExpCurrent,state.palExpNext),
            structure=started(state.structureCurrent,state.structureNext)}
        for _,spec in ipairs(specs) do
            local row=findRow(grid,attached[key][spec.key])
            if not E.valid(row) then
                local old=attached[key][spec.key]
                if old then owned[old],lastWritten[old]=nil,nil end
                attached[key][spec.key]=nil
            end
            if enabled[spec.key] and not E.valid(row) then
                local class=object(rowPath)
                if not E.valid(class) then return end
                installConstructHook()
                row=object('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(screen,class,screen:GetOwningPlayer())
                assert(E.valid(row),'Reward widget creation failed')
                local texture=object('/Script/Engine.Default__KismetRenderingLibrary'):ImportFileAsTexture2D(screen,E.root..'assets/'..spec.icon)
                assert(E.valid(texture),'Cannot load reward icon: '..spec.icon)
                row.Texture=texture
                if spec.key=='range' then
                    wrapValue(row,'Text_Num_Pre');wrapValue(row,'Text_Num_Aft')
                end
                restyle(row)
                attached[key][spec.key]=row:GetFullName()
                owned[row:GetFullName()]={kind=spec.key,state=state,title=texts[spec.text]}
                -- Placed by arrange below, once it has its visibility and values.
                grid.boxes[#grid.boxes]:AddChildToHorizontalBox(row)
                needsLayout=true
                E.log(spec.label..' row added')
            end
            if E.valid(row) then
                rows[spec.key]=row
                local name=row:GetFullName()
                owned[name]={kind=spec.key,state=state,title=texts[spec.text]}
                if grid.visible[spec.key]~=enabled[spec.key] then
                    row:SetVisibility(enabled[spec.key] and SelfHitTestInvisible or Collapsed)
                    grid.visible[spec.key]=enabled[spec.key]
                    lastWritten[name]=nil
                    needsLayout=true
                end
                if enabled[spec.key] then
                    local signature=spec.key=='range'
                        and table.concat({state.currentPercent,tostring(state.nextPercent),
                            tostring(state.atMaximum),tostring(state.canLevelup)},':')
                        or table.concat({state[spec.key..'Current'],tostring(state[spec.key..'Next']),tostring(state.atMaximum),tostring(state.canLevelup)},':')
                    signatures[name]=signature
                    if lastWritten[name]~=signature or row.Text_Efefct:GetText():ToString()~=texts[spec.text] then
                        paint(row,owned[name]);needsLayout=true
                    end
                end
            elseif grid.visible[spec.key] then
                -- Native reconstruction removed this row while its bonus was
                -- disabled. It no longer occupies any cell.
                grid.visible[spec.key]=false
                needsLayout=true
            end
        end
        -- The game's own titles follow its language too: the one title scale is fitted again when they change.
        local function title(row) return E.valid(row) and E.valid(row.Text_Efefct) and row.Text_Efefct:GetText():ToString() or '' end
        local nativeTitles=title(rows.pal)..'|'..title(rows.base)
        if grid.nativeTitles~=nativeTitles then needsLayout=true end
        if needsLayout then
            local shown=arrange(grid,rows,enabled)
            screen:ForceLayoutPrepass()
            grid.taskBound=taskBound(screen)
            local measured,valueWidth=fitValues(shown,state)
            local fitted=fitHeight(screen,grid,shown,grid.taskBound,valueWidth)
            if measured and fitted then
                grid.nativeTitles=nativeTitles
                for name,signature in pairs(signatures) do lastWritten[name]=signature end
            end
        end
    end
    -- The screen's own calls, so the grid is drawn in the frame the game fills its rewards (PK, 2026-12-10:
    -- GG's part "loads up" where the vanilla renders instantly). A hook on a Blueprint function runs after
    -- its body. OnSetup runs at every opening (a pooled screen too) and fills the rewards; Construct runs
    -- when its Slate is built, so the grid is measured on the first opening; UpdateCampInfo (each second
    -- while open, the tasks and CanLevelup) and OnUpdateCampStatus (a level change) keep it in step. The
    -- last two also reach a closed pooled screen: they paint only an open one. The 5 s refresh and the
    -- deferred refresh stay as reconcilers. The colour card listens to OnSetup and Construct too: the hook
    -- registry (src/widgets.lua) hooks each path once for both, so each function here is made once.
    local K = E.widgets or dofile(E.root .. 'src/widgets.lua')(E)
    local onScreen = {}
    for event, opening in pairs({OnSetup=true, Construct=true, UpdateCampInfo=false, OnUpdateCampStatus=false}) do
        onScreen[event] = function(context)
            local screen = context:get()
            E.guard('reward row', function() UI.update(screen, opening) end)
        end
    end
    function UI.installHooks()
        if not E.valid(object(screenPath)) then return end
        for event, fn in pairs(onScreen) do
            local path = screenPath .. ':' .. event
            -- The screen's class is in memory, so are its functions: each is looked up once, by RegisterHook.
            if not screenHooks[path] and K.hook(path, fn, nil, true) then screenHooks[path] = true end
        end
    end
    -- The game announces the screen's class when it builds one (main.lua, the object notification): the hooks go in then.
    -- Until then the refresh looks the class up at its first call and every 30 s after (a miss is not cached, so each look
    -- is a full search of the game's objects): the fallback covers an announcement that never comes. Once announced, each
    -- refresh tries again until the four hooks are in; then it looks nothing up.
    local clock = E.clock or os.time
    local announced, nextLook = false, nil
    local function hooksIn()
        for event in pairs(onScreen) do if not screenHooks[screenPath .. ':' .. event] then return false end end
        return true
    end
    function UI.announced()
        announced = true
        UI.installHooks()
    end
    function UI.refresh(now)
        -- a server never loads the screen
        if E.runtime.dedicatedServer() ~= true and not hooksIn() then
            now = now or clock()
            if announced or not nextLook or now >= nextLook then
                nextLook = now + 30
                UI.installHooks()
            end
        end
        local live = {}
        local screens=E.objects.all('WBP_IngameMenu_Mission_C')
        for _, screen in ipairs(screens) do
            if E.valid(screen) then
                live[screen:GetFullName()] = true
                E.guard('reward row', function() UI.update(screen) end)
            end
        end
        for key in pairs(columns) do
            if not live[key] then
                for _,name in pairs(attached[key] or {}) do owned[name],lastWritten[name]=nil,nil end
                attached[key], columns[key] = nil, nil
            end
        end
    end
    return UI
end
