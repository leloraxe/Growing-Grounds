-- Extra slots of the open chest, from its native UI/container data. Presentation
-- only: no inventory writes, policy guesses or new replication requests.
return function(E)
    local C,attached,capacities={},{},{}
    -- Right edge of the label in the header canvas: the end of the 315-wide title
    -- zone (left 10), a few units before the native Take All button.
    local LABEL_RIGHT=333
    -- The title starts at 10. A long or translated chest name can reach the
    -- label: then the label stays hidden rather than drawn over the name.
    local TITLE_LEFT,GAP=10,6
    local function integer(n) return type(n)=='number' and n>0 and n<math.huge and n%1==0 end
    local function same(a,b) return E.valid(a) and E.valid(b) and a:GetFullName()==b:GetFullName() end
    local function hide(record)
        if record and not record.hidden and E.valid(record.label) then
            record.label:SetVisibility(1);record.hidden=true
        end
        if record then record.written=nil end
    end
    local function id(value) return E.util.guid(value.ID) end
    local function nativeCapacity(screen,container)
        local key=screen:GetFullName()
        local cached=capacities[key]
        if cached and same(cached.container,container) then return cached.native end
        local native
        -- The container's guild flag is set where the container is created and is not
        -- replicated: a client of a dedicated server reads false. There the model of the
        -- open chest says it, as the game's own chest screen asks it.
        local guild,model=container.bIsGuildChestContainer,nil
        if not guild then
            local param=screen:GetParam()
            model=E.valid(param) and param.MapObjectConcreteModel
            if not E.valid(model) then return end
            local class=E.objects.find('/Script/Pal.PalMapObjectGuildChestModel')
            guild=E.valid(class) and model:IsA(class)
        end
        if guild then
            local settings=E.objects.find('/Script/Pal.Default__PalUtility'):GetGameSetting(screen)
            if E.valid(settings) then native=settings.GuildChestSlotNum end
        else
            -- The UI's Display Slot Num Default can be -1 (use actual size).
            -- Read the same native actor parameter used by server storage.
            local actor=model:GetActor()
            if not E.valid(actor) then return end
            -- Same choice as server storage: a Feed Box or Cold Food Box keeps its native size on
            -- the food box component, every other chest on the chest component.
            local food=E.objects.find('/Script/Pal.PalMapObjectPalFoodBoxModel')
            local name=E.valid(food) and model:IsA(food) and 'PalMapObjectFoodBoxParameterComponent'
                or 'PalMapObjectItemChestParameterComponent'
            local class=E.objects.find('/Script/Pal.'..name)
            if not E.valid(class) then return end
            for _,entry in ipairs(actor:K2_GetComponentsByClass(class)) do
                local component=entry:get()
                if E.valid(component) and integer(component.SlotNum) then native=component.SlotNum;break end
            end
        end
        if not integer(native) then return end
        capacities[key]={container=container,native=native}
        return native
    end
    function C.values(screen)
        local view=screen.WBP_IngameMenu_Chest
        if not E.valid(view) then return end
        local container=view.TargetContainer
        if not E.valid(container) then return end
        -- During a switch, the previous container may still be on the widget.
        if id(container:GetId())~=id(screen.TargetContainerId) then return end
        local native=nativeCapacity(screen,container)
        if not native then return end
        local total=container:Num()
        if not integer(total) or total<=native then return end
        return native,total-native,view
    end
    local function attach(view)
        local title=view.Text_TargetContainerName
        assert(E.valid(title),'Chest title unavailable')
        -- The title sits in a SizeBox on the header canvas, beside the native buttons.
        -- The label joins that canvas: the item grid and its slot are never touched.
        local box=title:GetParent()
        local header=E.valid(box) and box:GetParent()
        assert(E.valid(header) and header:IsA('/Script/UMG.CanvasPanel'),'Unexpected chest header')
        local label=StaticConstructObject(E.objects.find('/Script/UMG.TextBlock'),view.WidgetTree,FName('GG_ChestBonus'))
        assert(E.valid(label),'Cannot create chest bonus label')
        label:SetFont(title.Font)
        label.Font.Size=math.max(1,math.floor(title.Font.Size*0.75+0.5))
        label:SetFont(label.Font)
        label:SetColorAndOpacity({SpecifiedColor={R=0.27,G=0.78,B=0.60,A=1},ColorUseRule=0})
        label:SetShadowColorAndOpacity(title.ShadowColorAndOpacity)
        label:SetShadowOffset(title.ShadowOffset)
        label:SetVisibility(2) -- shown only once measured
        local slot=header:AddChildToCanvas(label)
        slot:SetAnchors({Minimum={X=0,Y=0.5},Maximum={X=0,Y=0.5}})
        slot:SetAlignment({X=1,Y=0.5}) -- right-aligned, centred on the title line
        slot:SetPosition({X=LABEL_RIGHT,Y=0})
        slot:SetAutoSize(true)
        return {view=view,header=header,label=label}
    end
    -- Widths in header units after a prepass, or nil when Slate has not laid
    -- them out yet (a closed or unconstructed tree reports zero).
    local function widths(record)
        local title=record.view.Text_TargetContainerName
        if not E.valid(title) then return end
        record.header:ForceLayoutPrepass()
        local t,l=title:GetDesiredSize(),record.label:GetDesiredSize()
        local function sized(s) return s and s.X>0 and s.X<math.huge end
        if sized(t) and sized(l) then return t.X,l.X end
    end
    -- Returns true once the label is measured (or hidden for a long title): until then, the next look
    -- measures again. wait: an opening that may come before Slate lays the screen out (a host's own chest)
    -- keeps the label hidden instead of drawing it unmeasured over a long name; C.opened looks again on
    -- the next frame.
    local function paint(record,value,native,bonus,wait)
        record.label:SetText(FText(value))
        -- Hidden (not Collapsed) keeps the label in the layout, so it can be measured.
        record.label:SetVisibility(2)
        local title,label=widths(record)
        if title and TITLE_LEFT+title+GAP>LABEL_RIGHT-label then
            record.label:SetVisibility(1);record.hidden=true
            E.log(string.format('chest capacity label hidden: title %d + label %d wider than %d',
                math.floor(title+0.5),math.floor(label+0.5),LABEL_RIGHT-TITLE_LEFT-GAP))
            return true
        end
        record.waiting=not title and wait or nil
        if record.waiting then return false end
        record.label:SetVisibility(4);record.hidden=false
        if title or not record.unmeasuredSaid then
            E.log(string.format('chest capacity label: %d + %d slots (%s)',native,bonus,
                title and string.format('title %d, label %d',math.floor(title+0.5),math.floor(label+0.5)) or 'width unmeasured'))
        end
        record.unmeasuredSaid=not title
        return title~=nil
    end
    -- opening: called from the screen's own Setup, which can run before CommonUI activates it; every
    -- other caller paints only an open screen. wait: see paint.
    local function update(screen,opening,wait)
        local key=screen:GetFullName()
        local record=attached[key]
        -- the player's switch (config.lua chestLabel, the Mod Settings tab's "Chest bonus label", PK 16 Dec 2026): read live
        if E.config.chestLabel==false then hide(record);return end
        if not opening and not screen:IsActivated() then hide(record);return end
        local native,bonus,view=C.values(screen)
        if not native then hide(record);return end
        if record and (not same(record.view,view) or not E.valid(record.label)
                or not same(record.label:GetParent(),record.header)) then
            hide(record);attached[key]=nil;record=nil
        end
        if not record then record=attach(view);attached[key]=record end
        local value=string.format(E.texts().chestBonus,bonus)
        -- Another chest can show the same count under a longer name: measure again.
        local key=value..'|'..id(screen.TargetContainerId)
        if record.written~=key then
            if paint(record,value,native,bonus,wait) then record.written=key end
        end
    end
    local function visit(screens)
        local live={}
        for _,screen in ipairs(screens or {}) do
            if E.valid(screen) then
                local key=screen:GetFullName();live[key]=true
                if not E.guard('chest capacity label',function() update(screen) end) then hide(attached[key]) end
            end
        end
        for key,record in pairs(attached) do
            if not live[key] then hide(record);attached[key]=nil end
        end
        for key in pairs(capacities) do if not live[key] then capacities[key]=nil end end
    end
    -- The chest screen's own calls, so the label is drawn in the frame the game fills the chest (PK,
    -- 2026-12-10: GG's part "loads up" where the vanilla renders instantly). A hook on a Blueprint function
    -- runs after its body. Setup runs at every opening and every change of chest, once the container is
    -- ready, after the game set TargetContainerId, the grid and the title; OnReadyItemContainer runs it,
    -- through the engine, should a call from Blueprint code escape the hook. Not Construct: a pooled screen
    -- can rebuild before the next chest replicates and would show the previous count. OnClose hides the
    -- label. The 250 ms look stays as the reconciler, and measures a label drawn before Slate laid it out.
    local screenPath='/Game/Pal/Blueprint/UI/MapObject/ItemChest/WBP_ItemChest.WBP_ItemChest_C'
    local hooks={}
    function C.opened(screen)
        if not E.valid(screen) then return end
        local key=screen:GetFullName()
        if not E.guard('chest capacity label',function() update(screen,true,true) end) then hide(attached[key]);return end
        local record=attached[key]
        if record and record.waiting then
            -- Not laid out yet: the next frame measures it (or draws it unmeasured, as the look always did).
            ExecuteInGameThreadWithDelay(0,function()
                if E.valid(screen) and not E.guard('chest capacity label',function() update(screen) end) then hide(attached[key]) end
            end)
        end
    end
    function C.closed(screen)
        if E.valid(screen) then hide(attached[screen:GetFullName()]) end
    end
    function C.installHooks()
        if not E.valid(E.objects.find(screenPath)) then return end
        for event,fn in pairs({Setup=C.opened,OnReadyItemContainer=C.opened,OnClose=C.closed}) do
            local path=screenPath..':'..event
            if not hooks[path] then
                RegisterHook(path,function(context) local screen=context:get();fn(screen) end)
                hooks[path]=true
            end
        end
    end
    -- The game announces the chest screen's class when it builds one (main.lua, the object notification): the hooks go in
    -- then. Until then the refresh looks the class up at its first call and every 30 s after (a miss is not cached, so each
    -- look is a full search of the game's objects): the fallback covers an announcement that never comes. Once announced,
    -- each refresh tries again until the three hooks are in; then it looks nothing up.
    local events={'Setup','OnReadyItemContainer','OnClose'}
    local clock=E.clock or os.time
    local announced,nextLook=false,nil
    local function hooksIn()
        for _,event in ipairs(events) do if not hooks[screenPath..':'..event] then return false end end
        return true
    end
    function C.announced()
        announced=true
        C.installHooks()
    end
    function C.refresh(now)
        -- a server never loads the screen
        if E.runtime.dedicatedServer()~=true and not hooksIn() then
            now=now or clock()
            if announced or not nextLook or now>=nextLook then
                nextLook=now+30
                C.installHooks()
            end
        end
        visit(E.objects.all('WBP_ItemChest_C'))
    end
    function C.check()
        local screens=E.objects.tracked('WBP_ItemChest_C')
        if screens then visit(screens) end -- no global scan on the frequent observer
    end
    return C
end
