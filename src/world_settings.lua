-- Native rows in World Settings. Drafts live only in this menu; saving follows
-- the game's successful-save event, never a slider movement or closing/cancel.
return function(E)
    local W = {}
    local K = E.widgets or dofile(E.root .. 'src/widgets.lua')(E)
    local menuPath = '/Game/Pal/Blueprint/UI/UserInterface/Title/WBP_Title_WorldSettings.WBP_Title_WorldSettings_C'
    local rowPath = '/Game/Pal/Blueprint/UI/UserInterface/Title/WBP_Title_WorldSettings_ListContent.WBP_Title_WorldSettings_ListContent_C'
    local outerPath = '/Game/Pal/Blueprint/UI/Title/WBP_WorldSetting.WBP_WorldSetting_C'
    local screens, owned, sliders = {}, {}, {}
    local fields = E.range.settingFields()
    local object = E.util.find
    local function stringValue(value)
        return type(value)=='string' and value or value:ToString()
    end
    -- A row's value reads in the player's language when the row names a text (PK, 2026-12-11: "+25 slots").
    local function shown(spec, value, texts)
        local shape=spec.displayText and texts[spec.displayText] or spec.display
        return value==0 and texts.off or (spec.flag and texts.on or shape and string.format(shape,value) or tostring(value))
    end
    local function paint(row, spec, value)
        local texts=E.texts()
        row.Text_OptionTitle:SetText(FText(texts[spec.title]))
        row:SetToolTipText(FText(texts[spec.tip]))
        if value~=nil then
            row.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value:SetText(FText(shown(spec,value,texts)))
        end
    end
    local function findChild(panel, path)
        if not path then return end
        for i=0,panel:GetChildrenCount()-1 do
            local child = panel:GetChildAt(i)
            if E.valid(child) and child:GetFullName()==path then return child end
        end
    end
    local function forgetRow(path)
        local entry=path and owned[path]
        if not entry then return end
        sliders[entry.slider]=nil
        owned[path]=nil
    end
    -- GG's rows stay after the game's own. A native row taken out and added back loses what the
    -- menu filled in when it opened: Random Pal Mode came back blank and a new world was saved
    -- without its randomizer (5 Dec. 2026). The panel can only append, so no native row is ever
    -- moved; only GG's own rows are put back in order, at the end, when one was recreated.
    local function positionGroup(menu,state,panel)
        if state.positioned then return end
        local group={}
        for _,spec in ipairs(fields) do
            group[#group+1]=assert(findChild(panel,state.rows[spec.key]),'Missing mod setting row')
        end
        local first
        for i=0,panel:GetChildrenCount()-1 do
            if panel:GetChildAt(i):GetFullName()==group[1]:GetFullName() then first=i;break end
        end
        local inOrder=first~=nil
        for i,row in ipairs(group) do
            if not inOrder then break end
            local child=panel:GetChildAt(first+i-1)
            if not E.valid(child) or child:GetFullName()~=row:GetFullName() then inOrder=false end
        end
        if not inOrder then
            for _,row in ipairs(group) do row:RemoveFromParent() end
            for _,row in ipairs(group) do panel:AddChild(row):SetPadding({Left=8,Top=4,Right=5,Bottom=0}) end
        end
        state.positioned=true
    end
    local markTexture
    local function mark(row)
        local renderer=object('/Script/Engine.Default__KismetRenderingLibrary')
        if not E.valid(renderer) then return end
        if not E.valid(markTexture) then
            markTexture=renderer:ImportFileAsTexture2D(row,E.root..'assets/gg-mark.png')
            assert(E.valid(markTexture),'Cannot load Growing Grounds settings mark')
        end
        local title=row.Text_OptionTitle
        local column=title:GetParent()
        local canvas=column:GetParent()
        assert(E.valid(canvas) and canvas:IsA('/Script/UMG.CanvasPanel'),'Unexpected settings title layout')
        local size=title.Font.Size
        assert(type(size)=='number' and size>0,'Settings title font size unavailable')
        local image=StaticConstructObject(object('/Script/UMG.Image'),row.WidgetTree,FName('GG_SettingsMark'))
        assert(E.valid(image),'Cannot create settings mark')
        image:SetBrushFromTexture(markTexture,false)
        image:SetVisibility(4) -- SelfHitTestInvisible: preserve native mouse/keyboard input.
        local position=column.Slot:GetPosition()
        local slot=canvas:AddChildToCanvas(image)
        slot:SetAnchors({Minimum={X=0,Y=0.5},Maximum={X=0,Y=0.5}})
        slot:SetAlignment({X=0,Y=0.5})
        slot:SetPosition({X=position.X,Y=0})
        slot:SetSize({X=size,Y=size})
        column.Slot:SetPosition({X=position.X+size*1.3,Y=position.Y})
    end
    -- GG's values carry a unit ("+18 slots", "64 boxes", "+18 emplacements") and start where the game's short ones do, so
    -- they ran over the slider (PK, 2026-12-15: "the text here should probably be offset slighly to the left so if doesnt
    -- overlap the slider"). Once the rows are laid out, the widest value each row can show in this language is measured,
    -- and every GG value text moves left by the same amount, just clear of the slider: one column, the game's rows
    -- untouched. The row's value text and slider sit in one CanvasPanel (WBP_OptionSettings_ListContentSlider); a layout
    -- other than two slots on the same left anchor moves nothing and says so once.
    local GAP, FIT_DELAY, FIT_TRIES = 8, 100, 20
    local function later(ms, fn)
        if type(ExecuteInGameThreadWithDelay)=='function' then
            ExecuteInGameThreadWithDelay(ms, function() E.guard('World Settings value column', fn) end)
        end
    end
    local function leftEdge(slot, width)
        return slot:GetPosition().X - slot:GetAlignment().X * width
    end
    -- The shift in canvas units, or nil while a row is not laid out yet (no width), or false for a layout not as expected.
    function W.valueShift(state)
        local texts, need = E.texts(), 0
        for _, spec in ipairs(fields) do
            local entry = owned[state.rows[spec.key] or '']
            local row = entry and entry.row
            if not E.valid(row) then return nil end
            local box = row.WBP_OptionSettings_ListContentSlider
            local text, slider = box.BP_PalTextBlock_Value, box.Slider
            local tslot, sslot = text.Slot, slider.Slot
            if not (E.valid(tslot) and E.valid(sslot) and tslot:IsA('/Script/UMG.CanvasPanelSlot') and sslot:IsA('/Script/UMG.CanvasPanelSlot'))
                or tslot:GetAnchors().Minimum.X ~= sslot:GetAnchors().Minimum.X then
                return false
            end
            local sliderLeft = leftEdge(sslot, sslot:GetSize().X)
            for _, value in ipairs({spec.min, spec.max, state.draft[spec.key]}) do
                text:SetText(FText(shown(spec, value, texts)))
                text:ForceLayoutPrepass()
                local width = text:GetDesiredSize().X
                if not (width > 0) then paint(row, spec, state.draft[spec.key]); return nil end
                need = math.max(need, leftEdge(tslot, width) + width + GAP - sliderLeft)
            end
            paint(row, spec, state.draft[spec.key])
        end
        return math.max(0, need)
    end
    local function fitValues(state, tries)
        if state.fitted or not E.valid(state.menu) or screens[state.menu:GetFullName()] ~= state or state.initializing then
            state.fitting = false
            return
        end
        local shift = W.valueShift(state)
        if shift == nil then
            if tries > 1 then later(FIT_DELAY, function() fitValues(state, tries - 1) end) else state.fitting = false end
            return
        end
        state.fitted, state.fitting = true, false
        if shift == false then
            E.log('World Settings: value texts left in place (the row layout is not the one expected)')
            return
        end
        for _, spec in ipairs(fields) do
            owned[state.rows[spec.key]].row.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value:SetRenderTranslation({X = -shift, Y = 0})
        end
        E.log(string.format('World Settings: value texts %.0f px left, clear of the sliders', shift))
    end
    function W.attach(menu, state)
        -- Keep the draft pending even when native assets are not ready yet.
        -- W.refresh retries it after each ordinary reconciliation.
        state.initializing = true
        local panel, example = menu.ScrollBox_DifficultySetting, menu.WorldSettings_BaseCampWorkerNum
        if not E.valid(panel) or not E.valid(example) then return end
        local class = object(rowPath)
        if not E.valid(class) then return end
        for _, spec in ipairs(fields) do
            local row = findChild(panel, state.rows[spec.key])
            if not E.valid(row) then
                state.positioned, state.fitted = false, false
                forgetRow(state.rows[spec.key])
                row = object('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(menu,class,menu:GetOwningPlayer())
                assert(E.valid(row), 'Cannot create World Settings row')
                E.guard('World Settings mark',function() mark(row) end)
                row.OptionType = example.OptionType
                row.IsOverrideSliderStep, row.OverrideSliderStepValue = true, spec.step
                local path = row:GetFullName()
                state.rows[spec.key] = path
                local slider=row.WBP_OptionSettings_ListContentSlider:GetFullName()
                owned[path] = {screen=menu:GetFullName(), row=row, spec=spec, slider=slider}
                sliders[slider]=path
                -- Append one compact mod group in the custom settings list.
                -- Avoid reconstructing/reordering native rows with pending edits.
                local slot = panel:AddChild(row)
                slot:SetPadding({Left=8,Top=4,Right=5,Bottom=0})
            end
            row:SetupIntValue(state.draft[spec.key],spec.min,spec.max)
            paint(row,spec,state.draft[spec.key])
        end
        positionGroup(menu,state,panel)
        state.initializing = false
        if not state.fitted and not state.fitting then
            state.fitting = true
            later(FIT_DELAY, function() fitValues(state, FIT_TRIES) end)
        end
    end
    function W.setup(menu, world, isNew)
        local name = menu:GetFullName()
        local old = screens[name]
        local id = E.settings.key(world)
        if not id and not isNew then
            screens[name] = nil
            error('Cannot identify selected world; no Growing Grounds settings will be saved')
        end
        local state = {menu=menu,world=id,isNew=isNew,draft=E.settings.get(id),rows=old and old.rows or {},
            previousWorld=E.worldId(),dirty=false}
        screens[name] = state
        W.attach(menu,state)
        E.log(state.initializing and 'World Settings: waiting for native widgets'
            or 'World Settings: range growth/cap, chest cap/start level, Palbox start/total/start level, torch cap/start level, Pal EXP cap/start level, structure health cap/start level and base colours/glyphs sliders ready')
    end
    function W.change(row, value)
        local entry = owned[row:GetFullName()]
        if not entry then return end
        local state = screens[entry.screen]
        if not state or state.initializing then return end
        -- Snap the native float directly to this setting's step. Rounding to
        -- an integer first would move the six-slot midpoint (20.6 -> 24).
        if type(value)=='number' and value==value and math.abs(value)<math.huge then
            local step=entry.spec.step
            value=math.floor(value/step+0.5)*step
        end
        local candidate={}
        for k,v in pairs(state.draft) do candidate[k]=v end
        candidate[entry.spec.key]=value
        -- Moving the start above the end raises the end; lowering the end
        -- lowers the start. Keep both visible sliders consistent with the draft.
        if entry.spec.key=='startingPalboxBoxes' and type(value)=='number' and value==value then
            candidate.maxPalboxBoxes=math.max(state.draft.maxPalboxBoxes,value)
        end
        local normalized = E.range.settings(candidate)[entry.spec.key]
        normalized = math.max(entry.spec.min,math.min(entry.spec.max,math.floor(normalized+0.5)))
        if state.draft[entry.spec.key]==normalized then
            paint(row,entry.spec,normalized)
            return
        end
        state.draft[entry.spec.key] = normalized
        state.dirty = true
        local menu = state.menu
        assert(E.valid(menu) and menu:GetFullName()==entry.screen, 'Settings menu closed')
        menu.IsEditedSettingFlag = true
        menu.IsEditedInCustomSetting = true
        state.draft=E.range.settings(candidate)
        W.attach(menu,state)
    end
    function W.sliderUpdated(slider)
        local path=sliders[slider:GetFullName()]
        local entry=path and owned[path]
        local state=entry and screens[entry.screen]
        local row=entry and entry.row
        if state and not state.initializing and E.valid(row) and row:GetFullName()==path then
            paint(row,entry.spec,state.draft[entry.spec.key])
        end
    end
    function W.saved(outer, success)
        if not success then return end
        local menu = outer.WBP_Title_WorldSettings
        if not E.valid(menu) then return end
        local state = screens[menu:GetFullName()]
        if state and state.world and state.dirty then
            E.settings.save(state.world,state.draft)
            state.dirty = false
            E.log('World Settings saved for selected world')
        end
    end
    function W.newGame(outer)
        local menu = outer.WBP_Title_WorldSettings
        if not E.valid(menu) then return end
        local state = screens[menu:GetFullName()]
        if state and state.isNew then
            -- Retain values until the game has assigned the NEW world's GUID.
            W.pendingNew = {draft=E.range.settings(state.draft), previous=state.previousWorld}
        end
    end
    -- The callbacks are made once: the registry adds a function once, by identity.
    local function onSetup(context,_,isNew,_,directory)
        E.guard('world settings setup',function()
            W.setup(context:get(),stringValue(directory:get()),isNew:get())
        end)
    end
    local function onChange(context,value)
        E.guard('world setting change',function() W.change(context:get(),value:get()) end)
    end
    local function onRowConstruct(context)
        local row = context:get()
        if not E.valid(row) then return end
        local entry = owned[row:GetFullName()]
        if entry then E.guard('world setting label',function()
            local state=screens[entry.screen]
            if state then paint(row,entry.spec,state.draft[entry.spec.key]) end
        end) end
    end
    local function onSlider(context)
        E.guard('world setting display',function() W.sliderUpdated(context:get()) end)
    end
    local function onSaved(context,success)
        E.guard('world settings save',function() W.saved(context:get(),success:get()) end)
    end
    local function onNewGame(context)
        E.guard('new world settings',function() W.newGame(context:get()) end)
    end
    function W.installHooks()
        K.hook(menuPath..':Setup',onSetup)
        K.hook(rowPath..':BndEvt__WBP_Title_WorldSettings_ListContent_WBP_OptionSettings_ListContentSlider_K2Node_ComponentBoundEvent_8_OnValueChanged__DelegateSignature',
            onChange)
        K.hook(rowPath..':Construct',onRowConstruct)
        -- The native slider rewrites its number AFTER notifying the parent row.
        -- Restore our suffix/Off label once that mouse or keyboard update ends.
        for _,event in ipairs({':AddConstantValue',':AddPercent',K.MOVED}) do
            K.hook(K.SLIDER..event,onSlider)
        end
        K.hook(outerPath..':OnCompletedSaveSetting',onSaved)
        K.hook(outerPath..':StartNewGame',onNewGame)
    end
    function W.refresh()
        -- No hooks on a dedicated server (the screens never load there); the saves below still run.
        if E.runtime.dedicatedServer() ~= true then W.installHooks() end
        if W.pendingNew then
            local id = E.worldId()
            if id and id ~= W.pendingNew.previous then
                E.settings.save(id,W.pendingNew.draft)
                W.pendingNew = nil
                E.log('Growing Grounds settings saved for new world')
            end
        end
        for name,state in pairs(screens) do
            local menu = state.menu
            if not E.valid(menu) or menu:GetFullName()~=name then
                for _,path in pairs(state.rows) do
                    forgetRow(path)
                end
                screens[name]=nil
            elseif state.initializing then
                -- An asset can be unavailable on the first construction frame.
                W.attach(menu,state)
            end
        end
    end
    return W
end
