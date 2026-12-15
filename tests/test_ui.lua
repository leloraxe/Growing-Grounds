local root = assert(arg[1])
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
-- EStretch in the game's enum order: None, Fill, ScaleToFit, ScaleToFitX, ScaleToFitY, ScaleToFill, ScaleBySafeZone, UserSpecified, UserSpecifiedWithClipping.
local EStretch={None=0,Fill=1,ScaleToFit=2,ScaleToFitX=3,ScaleToFitY=4,ScaleToFill=5,ScaleBySafeZone=6,UserSpecified=7,UserSpecifiedWithClipping=8}
local function obj(t) t.IsValid=function() return true end; return t end
local widgetId=0
local function widget(t)
    t=t or {}
    widgetId=widgetId+1
    local id=widgetId
    t.GetFullName=t.GetFullName or function() return 'widget-'..id end
    t.GetParent=function(self) return self.parent end
    t.IsA=function(self,path) return self.class==path end
    t.SetVisibility=function(self,v) self.visibility=v end
    t.RemoveFromParent=function(self)
        if self.parent then
            for i,child in ipairs(self.parent.children) do
                if child==self then table.remove(self.parent.children,i);break end
            end
            self.parent=nil
        end
    end
    return obj(t)
end
local function label()
    return widget({value='',Font={Size=20,FontObject='native-font',TypefaceFontName='native-face'},
        ColorAndOpacity={SpecifiedColor={R=1,G=1,B=1,A=1},ColorUseRule=0},RenderOpacity=1,
        ShadowColorAndOpacity={R=0,G=0,B=0,A=1},ShadowOffset={X=1,Y=1},
        SetText=function(self,v) self.value=v end,
        GetText=function(self) return {ToString=function() return self.value end} end,
        SetFont=function(self,v) local f={};for k,x in pairs(v) do f[k]=x end;self.Font=f end,
        SetColorAndOpacity=function(self,v) self.color=v;self.ColorAndOpacity=v end,
        SetRenderOpacity=function(self,v) self.RenderOpacity=v end,
        SetShadowColorAndOpacity=function(self,v) self.ShadowColorAndOpacity=v end,
        SetShadowOffset=function(self,v) self.ShadowOffset=v end,
        GetDesiredSize=function(self)
            if self.unmeasurable then return {X=0,Y=0} end
            -- The percent glyph need not have the same width as a digit.
            return {X=self.value=='%' and self.Font.Size*0.75 or utf8.len(self.value)*self.Font.Size*0.5,Y=self.Font.Size}
        end})
end
local function panel(width,class,name)
    local p=widget({children={},WidthOverride=width,class=class or '/Script/UMG.HorizontalBox',
        GetFullName=name and function() return 'Tree.'..name end or nil})
    p.GetChildrenCount=function(self) return #self.children end
    p.GetChildAt=function(self,i)
        local child=self.children[i+1]
        -- UE4SS can return a fresh Lua handle for the same UObject.
        if child and child.freshHandle then return setmetatable({},{__index=child,__newindex=child}) end
        return child
    end
    p.AddChild=function(self,child)
        child:RemoveFromParent();child.parent=self;self.children[#self.children+1]=child
        child.Slot={Padding={Left=0,Right=0,Top=0,Bottom=0},Size={Value=1,SizeRule=0},
            HorizontalAlignment=0,VerticalAlignment=0,
            SetPadding=function(slot,v) slot.padding=v;slot.Padding=v end,
            SetSize=function(slot,v) slot.Size=v end,
            SetVerticalAlignment=function(slot,v) slot.vertical=v;slot.VerticalAlignment=v end,
            SetHorizontalAlignment=function(slot,v) slot.horizontal=v;slot.HorizontalAlignment=v end,
            SetAnchors=function(slot,v) slot.anchors=v end,SetAlignment=function(slot,v) slot.alignment=v end,
            SetOffsets=function(slot,v) slot.offsets=v end,SetAutoSize=function(slot,v) slot.autoSize=v end}
        if self.onAdd then self.onAdd(self,child) end
        return child.Slot
    end
    p.AddChildToHorizontalBox=p.AddChild
    p.AddChildToVerticalBox=p.AddChild
    p.AddChildToCanvas=p.AddChild
    p.SetWidthOverride=function(self,v) self.WidthOverride=v end
    p.SetHeightOverride=function(self,v) self.HeightOverride=v end
    p.SetMaxDesiredWidth=function(self,v) self.MaxDesiredWidth=v end
    -- Horizontal boxes sum widths and take the tallest child; vertical boxes the opposite. Collapsed
    -- children take no room; SizeBox overrides win over the content.
    p.GetDesiredSize=function(self)
        local vertical=self.class=='/Script/UMG.VerticalBox'
        local x,y=0,0
        for _,child in ipairs(self.children) do
            if child.visibility~=1 then
                local size,slot=child:GetDesiredSize(),child.Slot
                local padX,padY=slot.Padding.Left+slot.Padding.Right,slot.Padding.Top+slot.Padding.Bottom
                if vertical then y=y+size.Y+padY;x=math.max(x,size.X+padX)
                else x=x+size.X+padX;y=math.max(y,size.Y+padY) end
            end
        end
        local width=self.WidthOverride or x
        if self.MaxDesiredWidth then width=math.min(width,self.MaxDesiredWidth) end
        return {X=width,Y=self.HeightOverride or y}
    end
    return p
end
local hook,created,writes,prepasses=nil,0,0,0
local parent=panel(nil,'/Script/UMG.VerticalBox','VerticalBox_0')
local function canvasSlot(position,size)
    return obj({position=position,size=size,
        GetSize=function(self) return self.size end, SetSize=function(self,s) self.size=s end,
        IsA=function(_,p) return p=='/Script/UMG.CanvasPanelSlot' end,
        GetPosition=function(self) return self.position end,
        SetPosition=function(self,p) self.position=p end})
end
-- LevelEffect canvas (Top 148, 656x152) > VerticalBox_2 (Top 8, 588x138) > VerticalBox_0.
local rewardSection=widget({Slot=canvasSlot({X=0,Y=148},{X=656,Y=152})})
local rowStack=widget({parent=rewardSection,Slot=canvasSlot({X=0,Y=8},{X=588,Y=138})})
parent.parent=rowStack
local texture=obj({})
local function row(name)
    local pre,aft=label(),label()
    local preBox,aftBox=panel(72,'/Script/UMG.SizeBox'),panel(72,'/Script/UMG.SizeBox')
    preBox:AddChild(pre);aftBox:AddChild(aft)
    -- Native reward hierarchy from WBP_IngameMenu_MissionLevelEffect: CanvasPanel_0 > HorizontalBox_0 =
    -- icon (24 + 12 padding), auto title, fill spacer, values (72), arrow (24 x 32).
    local canvas=panel(nil,'/Script/UMG.CanvasPanel')
    local content=panel()
    canvas:AddChild(content)
    local icon=panel(24,'/Script/UMG.SizeBox')
    icon:AddChild(widget({GetDesiredSize=function() return {X=24,Y=24} end}))
    content:AddChild(icon):SetPadding({Left=0,Right=12,Top=0,Bottom=0})
    local title=label();title.freshHandle=true;content:AddChild(title):SetVerticalAlignment(2)
    local spacer=widget({class='/Script/UMG.Spacer',GetDesiredSize=function() return {X=0,Y=0} end})
    content:AddChild(spacer):SetSize({Value=1,SizeRule=1})
    content:AddChild(preBox):SetPadding({Left=0,Right=0,Top=1,Bottom=0})
    local arrow=widget({GetDesiredSize=function(self) return {X=24,Y=self.height or 32} end})
    content:AddChild(arrow):SetVerticalAlignment(2)
    content:AddChild(aftBox):SetPadding({Left=0,Right=0,Top=1,Bottom=0})
    return widget({GetFullName=function() return name end,WidgetTree=obj({}),
        Text_Efefct=title,Text_Num_Pre=pre,Text_Num_Aft=aft,content=content,canvas=canvas,
        Image_Icon=widget({SetBrushFromTexture=function(self,v) self.texture=v end}),
        Image_Arrow=arrow,SizeBox_Aft=aftBox,
        GetDesiredSize=function(self)
            local y=0
            for _,child in ipairs(canvas.children) do y=math.max(y,child:GetDesiredSize().Y) end
            return {X=588,Y=y}
        end,
        ForceLayoutPrepass=function() prepasses=prepasses+1 end,
        SetEffectInfo=function(self,_,_,_,canLevelup)
            writes=writes+1
            self.Text_Num_Aft:SetColorAndOpacity({SpecifiedColor={R=0.2,G=0.8,B=1,A=1},ColorUseRule=0})
            self.Text_Num_Aft.RenderOpacity=canLevelup and 1 or 0.5
        end})
end
local function reconstruct(w)
    w.Text_Efefct:SetText('None')
    w.Image_Icon:SetBrushFromTexture(w.Texture)
    hook({get=function() return w end})
end
-- A row's first attachment to a live tree is when the game runs its Construct.
local function onAdd(box,w)
    if w.Text_Efefct and not w.attached then
        w.attached=true
        assert(w.Texture==texture, 'texture must exist before first Construct')
        reconstruct(w)
    end
end
local nativePal,nativeBase=row('vanilla-pal'),row('vanilla-base')
nativePal.attached,nativeBase.attached=true,true
nativePal.Text_Num_Pre:SetText('22');nativePal.Text_Num_Aft:SetText('23')
nativeBase.Text_Num_Pre:SetText('2');nativeBase.Text_Num_Aft:SetText('2')
parent:AddChild(nativePal);parent:AddChild(nativeBase)
local model=obj({IsAvailable=function() return true end})
-- The four task rows of the level-up screen (VerticalBox_1): all visible unless a test says otherwise.
local taskRows={}
for i=1,4 do
    taskRows[i]=widget({height=72,visibility=4,GetVisibility=function(self) return self.visibility end,
        GetDesiredSize=function(self) return {X=588,Y=self.height} end})
end
local screen=obj({WBP_IngameMenu_MissionList=taskRows[1],WBP_IngameMenu_MissionList_1=taskRows[2],
    WBP_IngameMenu_MissionList_2=taskRows[3],WBP_IngameMenu_MissionList_3=taskRows[4],CanLevelup=false,active=true,IsActivated=function(self) return self.active end,
    ForceLayoutPrepass=function() end,GetFullName=function() return 'screen' end,
    GetBaseCampModel=function() return model end,GetOwningPlayer=function() return obj({}) end,
    WidgetTree=obj({}),Text_CampLevelEffect=label(),
    WBP_IngameMenu_MissionLevelEffect=nativePal,WBP_IngameMenu_MissionLevelEffect_1=nativeBase})
local library={Create=function() created=created+1;return row('row'..created) end}
StaticFindObject=function(path)
    if path:find('WidgetBlueprintLibrary',1,true) then return library end
    if path:find('KismetRenderingLibrary',1,true) then return {ImportFileAsTexture2D=function() return texture end} end
    return obj({path=path})
end
local constructed,titleBoxes,stacks,grids=0,0,0,0
StaticConstructObject=function(class,outer,name)
    assert(outer:IsValid())
    local path=class.path
    if path=='/Script/UMG.ScaleBox' then
        assert(name=='GG_TitleFit','values never scale: no fit box around them')
        if name=='GG_TitleFit' then titleBoxes=titleBoxes+1 end
        local box=panel(nil,path,name)
        box.SetStretch=function(self,v) self.stretch=v;self.Stretch=v end
        box.SetUserSpecifiedScale=function(self,v) self.UserSpecifiedScale=v end
        -- The engine reads UserSpecifiedScale only in UserSpecified mode; any other mode scales by 1 (safe zone on PC).
        box.Effective=function(self) if self.Stretch==EStretch.UserSpecified then return self.UserSpecifiedScale end return 1 end
        return box
    end
    if name=='GG_ValuesBox' then assert(path=='/Script/UMG.SizeBox');stacks=stacks+1;return panel(nil,path,name) end
    assert(name~='GG_Stack','one line per cell: no stack')
    if name=='GG_Values' then assert(path=='/Script/UMG.HorizontalBox');return panel(nil,path,name) end
    if name:match('^GG_RewardRow%d$') then
        assert(path=='/Script/UMG.HorizontalBox');grids=grids+1
        local box=panel(nil,path,name);box.onAdd=onAdd;return box
    end
    if name:match('^GG_RewardGap%d$') then
        assert(path=='/Script/UMG.Spacer')
        return widget({GetFullName=function() return 'Tree.'..name end,class=path,
            GetDesiredSize=function() return {X=0,Y=0} end})
    end
    assert(name:match('GG_Text_Num_') and not name:find('Metres',1,true) and not name:find('Balance',1,true),'no metres label, no balancing spacer')
    constructed=constructed+1
    if path=='/Script/UMG.HorizontalBox' then return panel() end
    if path=='/Script/UMG.Spacer' then
        return widget({size={X=0,Y=0},SetSize=function(self,v) self.size=v end,
            GetDesiredSize=function(self) return self.size end})
    end
    assert(path=='/Script/UMG.TextBlock');return label()
end
local hooks={}
RegisterHook=function(path,fn)
    assert(not hooks[path],'duplicate hook '..path);hooks[path]=fn
    if path:find('MissionLevelEffect_C:Construct',1,true) then hook=fn end
end
FText=function(v) return v end
FName=function(v) return v end
FindAllOf=function() return {screen} end
local snapshot={currentPercent=145,nextPercent=150,radius=5075,baseline=3500,atMaximum=false}
local E={root=root,log=function() end,guard=function(_,fn) fn() end,valid=function(o) return o and o:IsValid() end}
E.objects={find=function(p) return StaticFindObject(p) end,all=function(n) return FindAllOf and FindAllOf(n) or {} end,first=function(n) return FindFirstOf and FindFirstOf(n) end}
local onServer=false
local Runtime={snapshot=function() return snapshot end}
E.runtime={dedicatedServer=function() return onServer end}
local Texts=dofile(root..'src/texts.lua')
local language='en'
E.texts=function() return Texts.get(language) end
local UI=dofile(root..'src/ui.lua')(withUtil(E),Runtime)
-- Reward rows in grid order (native, ours shown, then ours parked); fillers are skipped.
local function gridRows()
    local list={}
    for _,box in ipairs(parent.children) do
        for _,child in ipairs(box.children) do if child.Text_Efefct then list[#list+1]=child end end
    end
    return list
end
-- The rows on screen: a parked (collapsed) row keeps its last scale and takes no part in the layout.
local function liveRows()
    local list={}
    for _,reward in ipairs(gridRows()) do if reward.visibility~=1 then list[#list+1]=reward end end
    return list
end
local function current() return gridRows()[3] end -- the range row, first of ours
local function rowTitled(title)
    -- The newest match.
    local list=gridRows()
    for i=#list,1,-1 do if list[i].Text_Efefct.value==title then return list[i] end end
end
local function shownCount()
    local count=0
    for _,reward in ipairs(gridRows()) do if reward.visibility~=1 then count=count+1 end end
    return count
end
local function unit(w,field) return w[field]:GetParent():GetChildAt(1) end
local function assertCentred(w)
    -- Digits and the smaller '%' sit as one group, centred in their box; no metres annotation remains.
    for _,field in ipairs({'Text_Num_Pre','Text_Num_Aft'}) do
        local group=w[field]:GetParent()
        assert(#group.children==2 and group.children[1]==w[field],'a range value is its digits and the percent, nothing else')
        local width=group:GetParent().WidthOverride
        assert(group:GetParent().class=='/Script/UMG.SizeBox' and group.Slot.HorizontalAlignment==2,'the group is centred in its box')
        assert(width-group:GetDesiredSize().X>=2*4,'reserve clearance before the chevrons')
        assert(group.children[2].Slot.VerticalAlignment==2 and group.children[1].Slot.VerticalAlignment==2,'digits and percent share the vertical centre')
    end
end
-- Reuse the native-widget doubles for cross-module scenarios without executing
-- this suite or replacing the production painter with a stub.
if ...=='fixture' then
    return {env=E,runtime=Runtime,ui=UI,screen=screen,model=model,parent=parent,rows=gridRows,
        reconstruct=reconstruct,setLanguage=function(value) language=value end,
        counters=function() return created,writes,prepasses end}
end
do
    local finds,find=0,E.objects.find
    E.objects.find=function(p) if p:find('WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C',1,true) then finds=finds+1 end;return find(p) end
    local fresh=dofile(root..'src/ui.lua')(withUtil(E),Runtime)
    local scan=FindAllOf;FindAllOf=function() return {} end   -- no screen to paint: only the hook lookup is asked about
    onServer=true;fresh.refresh();assert(finds==0,'a dedicated server looks up no screen path')
    local register=RegisterHook;RegisterHook=function() end
    onServer=nil;fresh.refresh();assert(finds>0,'before the world\'s clock exists the answer is unknown: the hook is still tried')
    RegisterHook=register;FindAllOf=scan;onServer=false;E.objects.find=find
end
-- The screen's hooks: one lookup of its class, none of its four functions (RegisterHook looks each up itself), one
-- RegisterHook per function.
do
    local looked,find={},E.objects.find
    E.objects.find=function(p) looked[p]=(looked[p] or 0)+1;return find(p) end
    local kept=E.widgets;E.widgets=nil;dofile(root..'src/widgets.lua')(withUtil(E))   -- its own registry: nothing hooked yet
    local fresh=dofile(root..'src/ui.lua')(withUtil(E),Runtime)
    local scan=FindAllOf;FindAllOf=function() return {} end
    local register,regs=RegisterHook,{}
    RegisterHook=function(p) regs[p]=(regs[p] or 0)+1 end
    local screenPath='/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C'
    fresh.refresh()
    assert(looked[screenPath]==1,'one lookup of the screen\'s class')
    for _,event in ipairs({'OnSetup','Construct','UpdateCampInfo','OnUpdateCampStatus'}) do
        local p=screenPath..':'..event
        assert(regs[p]==1,'hooked once: '..event)
        assert(looked[p]==nil,'no lookup of the function path: '..event)
    end
    RegisterHook=register;FindAllOf=scan;E.objects.find=find;E.widgets,E.hook=kept,kept.hook
end
-- Until the game announces the screen's class, the refresh looks it up at its first call and every 30 s after (a miss is a
-- full search each time): 120 refreshes a second apart make 4 lookups, not 120. The announcement installs the four hooks at
-- once; once they are in, the refresh looks nothing up. Without an announcement the 30 s look still installs them.
do
    local screenPath='/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C'
    local events={'OnSetup','Construct','UpdateCampInfo','OnUpdateCampStatus'}
    local absent,finds,find=true,0,E.objects.find
    E.objects.find=function(p)
        if p==screenPath then finds=finds+1;if absent then return nil end end
        return find(p)
    end
    local scan=FindAllOf;FindAllOf=function() return {} end
    local register,regs=RegisterHook,{}
    RegisterHook=function(p) regs[p]=(regs[p] or 0)+1 end
    local function fresh()
        local kept=E.widgets;E.widgets=nil;dofile(root..'src/widgets.lua')(withUtil(E))
        local made=dofile(root..'src/ui.lua')(withUtil(E),Runtime)
        E.widgets,E.hook=kept,kept.hook
        return made
    end
    local announced=fresh()
    for t=1,120 do announced.refresh(t) end
    assert(finds==4,'a class not yet announced: a look every 30 s only; looked up '..finds..' times')
    assert(next(regs)==nil,'nothing hooked before the class exists')
    absent=false;announced.announced()
    for _,e in ipairs(events) do assert(regs[screenPath..':'..e]==1,'the announcement hooks '..e) end
    local hooked=finds
    for t=121,130 do announced.refresh(t) end
    assert(finds==hooked,'once the four hooks are in, the refresh looks nothing up')
    -- no announcement: the class is in memory at 40 s, the look at 61 s hooks it
    regs={};absent=true;finds=0
    local silent=fresh()
    for t=1,40 do silent.refresh(t) end
    absent=false
    for t=41,60 do silent.refresh(t) end
    assert(next(regs)==nil and finds==2,'between two looks nothing is tried: '..finds)
    silent.refresh(61)
    for _,e in ipairs(events) do assert(regs[screenPath..':'..e]==1,'the fallback look hooks '..e) end
    RegisterHook=register;FindAllOf=scan;E.objects.find=find
end
UI.refresh()
assert(created==1 and #gridRows()==3 and constructed==4, 'exactly one row and two number/percent groups')
assert(#parent.children==4 and grids==4 and stacks==3,'four grid boxes in the game box; native and range rows restyled once each')
local w=current()
assert(w.Text_Efefct.value=='Base Range Bonus' and w.Image_Icon.texture==texture)
assert(w.Text_Num_Pre.value=='45' and w.Text_Num_Aft.value=='50')
for _,field in ipairs({'Text_Num_Pre','Text_Num_Aft'}) do
    local u=unit(w,field)
    assert(u.value=='%' and u.Font.Size==13 and w[field].Font.Size==20,
        'percent suffix uses two-thirds size without changing the native number font')
    assert(u.Font.FontObject=='native-font' and u.Font.TypefaceFontName=='native-face')
    assert(u.color==w[field].ColorAndOpacity and u.RenderOpacity==w[field].RenderOpacity,
        'percent suffix follows native current/preview color and opacity')
    assert(not u.Slot.padding, 'no added gap between digits and percent')
    local width=w[field]:GetParent():GetParent().WidthOverride
    assert(width>=w[field]:GetParent():GetDesiredSize().X, 'the value must fit its measured width')
    assert(nativePal[field]:GetParent().WidthOverride==width,'the rows of the grid share one value width')
    assert(nativeBase[field]:GetParent().WidthOverride==width,'every value box of the grid has the same width')
end
assertCentred(w)
-- Every row is a cell of a two-column grid, one line: icon, then the title (Fill, shrinks), then the values
-- (current, arrow, next) at the right edge. When both do not fit, the title and the values share the room in
-- proportion to their natural widths and scale by the same ratio. Model the native allocation: Auto children keep their desired
-- width, Fill children share the rest, clamped at zero. DPI does not change the allocation.
local columnGapUnits,rowGapUnits,sectionWidth,rowHeight=12,6,728,32
local function lineOf(reward) return reward.Text_Efefct:GetParent():GetParent() end
local function arrowLeft(reward)
    local values=reward.Image_Arrow:GetParent()
    local x=0
    for _,child in ipairs(values.children) do
        x=x+child.Slot.Padding.Left
        if child==reward.Image_Arrow then return x end
        x=x+child:GetDesiredSize().X+child.Slot.Padding.Right
    end
end
-- The section is widened from the game's 656 to 728 (the panel behind it is about 758 wide), centred by the
-- slot's own anchor and alignment 0.5: the width changes, the X position does not.
local function assertSectionWidth(width)
    assert(rewardSection.Slot.size.X==width and rewardSection.Slot.position.X==0 and rowStack.Slot.size.X==width,
        'the whole section is '..width..' wide, centred, and the grid stack stretches with it')
end
-- The one width of every value box: the widest natural current/next text shown, plus 4 on each side.
local function expectedValueWidth()
    local widest=0
    for _,reward in ipairs(gridRows()) do
        if reward.visibility~=1 then
            for _,field in ipairs({'Text_Num_Pre','Text_Num_Aft'}) do
                local text=reward[field]
                if field=='Text_Num_Pre' or (not snapshot.atMaximum and text.value~='') then
                    local holder=text:GetParent()
                    widest=math.max(widest,holder.class=='/Script/UMG.SizeBox' and text:GetDesiredSize().X or holder:GetDesiredSize().X)
                end
            end
        end
    end
    return math.ceil(widest+8)
end
-- The one title scale of the grid: the tightest cell's room beside its icon, the 12 gap and its values, never
-- above 1, never below 0.25, rounded down to a thousandth. Natural widths come from the doubles.
local titleGapUnits,titleScaleMin=12,0.25
local function expectedTitleScale(width)
    local sharedWidth,scale=expectedValueWidth(),1
    for _,reward in ipairs(gridRows()) do
        if reward.visibility~=1 then
            local line=lineOf(reward)
            local icon=line.children[1]
            local room=(width-columnGapUnits)/2-24-(icon:GetDesiredSize().X+icon.Slot.Padding.Right)
            local area=room-titleGapUnits-(2*sharedWidth+reward.Image_Arrow:GetDesiredSize().X)
            scale=math.min(scale,area/reward.Text_Efefct:GetDesiredSize().X)
        end
    end
    return math.floor(math.max(titleScaleMin,scale)*1000)/1000
end
local worst={title=1,byWidth={}}
local function assertRewardLayout(rows,width,dpi)
    assertSectionWidth(width)
    local sharedWidth,arrowAt,scaleAt=expectedValueWidth(),nil,expectedTitleScale(width)
    for _,reward in ipairs(rows) do
        local line=lineOf(reward)
        local icon,titleFit,box=line.children[1],line.children[2],line.children[3]
        assert(line.class=='/Script/UMG.HorizontalBox' and #line.children==3 and line.parent==reward.canvas
            and titleFit==reward.Text_Efefct:GetParent() and box.class=='/Script/UMG.SizeBox'
            and box:GetParent()==line,'one line: icon, title, values')
        assert(#reward.canvas.children==1,'no second line, no stack')
        local usable=(width-columnGapUnits)/2-24
        -- Title: the fitted title takes the Fill space between the icon and the values.
        assert(titleFit.class=='/Script/UMG.ScaleBox' and titleFit.stretch==EStretch.UserSpecified,'titles take a user-specified scale')
        assert(math.abs(titleFit:Effective()-scaleAt)<0.0001,'every title takes the one scale of the grid: '..scaleAt)
        assert(box.Slot.Padding.Left>=12,'at least 12 units between the title and its values')
        assert(reward.Text_Efefct.Slot.horizontal==1 and reward.Text_Efefct.Slot.vertical==2,'titles stay left aligned and vertically centred')
        assert(titleFit.Slot.Size.SizeRule==1,'the title owns the free space of the line')
        assert(box.Slot.Size.SizeRule==0 and box.Slot.HorizontalAlignment==3 and box.Slot.VerticalAlignment==2,'the values are Auto width, flush right')
        -- Values: current, arrow, next at their native padding. Numbers never scale: no fit box, native size,
        -- one box width for the whole grid.
        local values=reward.Image_Arrow:GetParent()
        assert(values:GetParent()==box,'nothing scales the values')
        assert(#values.children==3 and values.children[2]==reward.Image_Arrow and values.children[1].Slot.Padding.Top==1
            and values.children[3].Slot.Padding.Top==1,'native number slot padding survives the move')
        for _,field in ipairs({'Text_Num_Pre','Text_Num_Aft'}) do assert(reward[field].Font.Size==20,'numbers keep their native size') end
        assert(values.children[1].WidthOverride==sharedWidth and values.children[3].WidthOverride==sharedWidth,
            'every value box of the grid has the one shared width')
        local iconWidth=icon:GetDesiredSize().X+icon.Slot.Padding.Right
        local natural,given=values:GetDesiredSize().X,box:GetDesiredSize().X
        assert(given==natural and natural==2*sharedWidth+24,'the values take their natural width')
        local room,titleWide=usable-iconWidth,reward.Text_Efefct:GetDesiredSize().X
        local area=room-given-box.Slot.Padding.Left
        local titleScale=titleFit:Effective()
        assert(titleScale==titleScaleMin or titleWide*titleScale<=area+0.001,'the title never overflows its room')
        assert(reward.Text_Efefct.Font.Size==20,'fitting leaves the native font unchanged')
        worst.title=math.min(worst.title,titleScale)
        local w=worst.byWidth[width] or {title=1,english=1};worst.byWidth[width]=w
        w.title=math.min(w.title,titleScale)
        -- Native height: the cell is as tall as the game's own row.
        assert(line:GetDesiredSize().Y==math.max(rowHeight,nativePal.Image_Arrow.height or 0)
            and reward:GetDesiredSize().Y==line:GetDesiredSize().Y,'cells keep the native row height')
        -- One shared width lines the arrows up down both grid columns.
        local arrow=arrowLeft(reward)*dpi
        if arrowAt then assert(math.abs(arrow-arrowAt)<0.001,'arrows share one offset in both columns') end
        arrowAt=arrowAt or arrow
    end
end
assertSectionWidth(sectionWidth) -- the first refresh widened the game's 656
-- Section arithmetic of the model: the game's room for three rows is 108 (3 x (32 + 4)). A row of the native
-- height needs no rise; a taller measured row may raise the section, never past the title clearing the last
-- task row shown.
local naturalLine,titleHeight=32,20
local taskCount=4 -- task rows shown on the fake screen
local function tasksBottom(n) return -212+76*n end
local function modelOf(count,tasks,line)
    local maxExtra=math.max(0,148-(tasksBottom(tasks or taskCount)+4+4+titleHeight))
    local gridRows=math.max(1,math.ceil(count/2))
    return {maxExtra=maxExtra,extra=math.max(0,math.min(gridRows*((line or math.max(naturalLine,nativePal.Image_Arrow.height or 0))+6)-108,maxExtra))}
end
local function expectedExtra(count,tasks,line) return modelOf(count,tasks,line).extra end
local function setTasks(n)
    taskCount=n
    for i,task in ipairs(taskRows) do task.visibility=i<=n and 4 or 1 end
end
nativePal.Text_Efefct:SetText('Nombre max de Pals actifs à la base')
nativeBase.Text_Efefct:SetText('Nombre de bases pouvant être construites')
UI.refresh() -- the game's own titles are fitted too
for _,width in ipairs({728}) do
    for _,dpi in ipairs({2/3,1,4/3}) do assertRewardLayout({nativePal,nativeBase},width,dpi) end
end
local titleCount=titleBoxes
for i=1,25 do UI.refresh() end
assert(titleBoxes==titleCount,'idle refresh must not wrap titles again')
print('PASS: long titles fit without shifting native arrows; allocation at three widths and DPI scales, no idle wrapping')
local initialWidth=nativePal.SizeBox_Aft.WidthOverride
local steady,layouts=writes,prepasses
for i=1,25 do UI.refresh() end
assert(created==1 and constructed==4 and writes==steady and prepasses==layouts, 'steady UI must not rebuild, repaint or measure')
for i=1,10 do
    reconstruct(w)
    assert(w.Text_Efefct.value=='Base Range Bonus' and w.Image_Icon.texture==texture)
    assert(w.Text_Num_Pre.value=='45' and unit(w,'Text_Num_Pre').value=='%')
    assertCentred(w)
end
reconstruct(nativePal)
assert(nativePal.Text_Efefct.value=='None' and nativePal.Text_Num_Pre.Font.Size==20,
    'do not replace native content, fonts or Construct behavior')
UI.refresh()
steady,layouts=writes,prepasses
-- Closing/reconstructing Slate must not consume zero measurements.
local beforeClosedWidth=nativePal.SizeBox_Aft.WidthOverride
screen.active=false
for _,field in ipairs({'Text_Num_Pre','Text_Num_Aft'}) do
    w[field].unmeasurable=true;unit(w,field).unmeasurable=true
end
UI.refresh()
assert(writes==steady and prepasses==layouts,'closed-screen refresh does no layout work')
assert(nativePal.SizeBox_Aft.WidthOverride==beforeClosedWidth)
-- The opening frame can also be unmeasurable. Keep all previous sizes until
-- BOTH current/next measurements are ready, then retry without a value change.
screen.active=true;reconstruct(w);UI.refresh()
assert(nativePal.SizeBox_Aft.WidthOverride==beforeClosedWidth)
for _,field in ipairs({'Text_Num_Pre','Text_Num_Aft'}) do
    w[field].unmeasurable=false;unit(w,field).unmeasurable=false
end
-- Retry pending layout with a wider first value and an unmeasurable second.
unit(w,'Text_Num_Aft').unmeasurable=true
local getSize=unit(w,'Text_Num_Pre').GetDesiredSize
unit(w,'Text_Num_Pre').GetDesiredSize=function() return {X=90,Y=13} end
UI.refresh()
assert(nativePal.SizeBox_Aft.WidthOverride==beforeClosedWidth,
    'partial measurements must not change the widths before the second value is ready')
unit(w,'Text_Num_Pre').GetDesiredSize=getSize
unit(w,'Text_Num_Aft').unmeasurable=false
UI.refresh()
assert(nativePal.SizeBox_Aft.WidthOverride==beforeClosedWidth and current()==w and created==1)
assertCentred(w)
steady,layouts=writes,prepasses;UI.refresh()
assert(writes==steady and prepasses==layouts,'successful deferred measurement returns to idle')
snapshot.currentPercent=5080/3500*100;snapshot.nextPercent=146.25
UI.refresh()
assert(w.Text_Num_Pre.value=='45' and w.Text_Num_Aft.value=='46')
assertCentred(w)
-- Native columns stay as wide as ever when the values are short.
snapshot.currentPercent=100;snapshot.nextPercent=100
UI.refresh()
assert(nativePal.SizeBox_Aft.WidthOverride==expectedValueWidth() and expectedValueWidth()<72,'short values shrink the shared width')
assertCentred(w)
snapshot.currentPercent=100;snapshot.nextPercent=105
UI.refresh()
assert(w.Text_Num_Pre.value=='0' and w.Text_Num_Aft.value=='5')
assertCentred(w)
snapshot.currentPercent=105;snapshot.nextPercent=110
UI.refresh()
assert(w.Text_Num_Pre.value=='5' and w.Text_Num_Aft.value=='10')
snapshot.currentPercent=395;snapshot.nextPercent=400
UI.refresh()
assert(w.Text_Num_Pre.value=='295' and w.Text_Num_Aft.value=='300')
assertCentred(w)
snapshot.nextPercent=nil
UI.refresh()
assert(w.Text_Num_Aft.value=='' and unit(w,'Text_Num_Aft').value=='')
assert(w.Image_Arrow.visibility==2 and w.SizeBox_Aft.visibility==2, 'missing preview hides both next values without collapsing the grid')
snapshot.nextPercent=145;screen.CanLevelup=true
UI.refresh();assert(w.Image_Arrow.visibility==4 and w.SizeBox_Aft.visibility==4)
assert(unit(w,'Text_Num_Aft').value=='%' and unit(w,'Text_Num_Aft').RenderOpacity==1)
assert(unit(w,'Text_Num_Aft').color==w.Text_Num_Aft.ColorAndOpacity,'the ready next percent inherits the native upgrade colour')
screen.CanLevelup=false;UI.refresh()
snapshot.atMaximum=true
UI.refresh();assert(w.SizeBox_Aft.visibility==2)
w:RemoveFromParent()
UI.refresh()
assert(created==2 and #gridRows()==3 and current().Text_Efefct.value=='Base Range Bonus', 'rebuild only a missing mod row')
snapshot.atMaximum=false;snapshot.chestCurrent=9;snapshot.chestNext=10
UI.refresh()
local chest=gridRows()[4]
assert(created==3 and constructed==8 and chest.Text_Efefct.value=='Bonus Chest Slots')
assert(chest.Text_Num_Pre.value=='9' and chest.Text_Num_Aft.value=='10')
assert(rewardSection.Slot.position.Y+rewardSection.Slot.size.Y==300,'bottom separator stays fixed')
assert(rewardSection.Slot.position.Y==148-expectedExtra(4),'four rows are two grid rows: native height, no rise')
assert(chest.Image_Icon.texture==texture and chest.SizeBox_Aft.WidthOverride==nativeBase.SizeBox_Aft.WidthOverride)
for _,width in ipairs({728}) do
    for _,dpi in ipairs({2/3,1,4/3}) do
        assertRewardLayout({nativePal,nativeBase,current(),chest},width,dpi)
    end
end
-- Reproduce upgrade -> close -> reopen before the preview packet. Keep both
-- complete rewards, then replace them together when metadata catches up.
local retained=current()
local beforeUpgradeY=rewardSection.Slot.position.Y
local pendingSnapshot={}
for k,v in pairs(snapshot) do pendingSnapshot[k]=v end
snapshot=pendingSnapshot -- Runtime.snapshot returns a new value, not a mutable singleton.
snapshot.previewPending=true;snapshot.nextPercent=nil;snapshot.chestCurrent=nil;snapshot.chestNext=nil
UI.refresh();screen.active=false;UI.refresh();screen.active=true
reconstruct(retained);reconstruct(chest);UI.refresh()
assert(chest.visibility==4 and chest.Text_Num_Pre.value=='9' and chest.Text_Num_Aft.value=='10',
    'a missing preview must not collapse or blank the chest reward on reopening')
assert(retained.SizeBox_Aft.visibility==4 and rewardSection.Slot.position.Y==beforeUpgradeY,
    'pending replication preserves the last complete range and section layout')
snapshot.previewPending=false;snapshot.currentPercent=150;snapshot.nextPercent=155;snapshot.radius=5250
snapshot.chestCurrent=10;snapshot.chestNext=11
UI.refresh()
assert(current()==retained and chest==gridRows()[4] and created==3,'upgrade reuses existing reward widgets')
assert(retained.Text_Num_Pre.value=='50' and retained.Text_Num_Aft.value=='55')
assert(chest.Text_Num_Pre.value=='10' and chest.Text_Num_Aft.value=='11','both new rewards appear together')
-- Slots are spread over the levels, so an upgrade can keep the same number.
-- Show both values and the arrow, as the game does for an unchanged reward.
snapshot.chestCurrent=1;snapshot.chestNext=1;UI.refresh()
assert(chest.Text_Num_Pre.value=='1' and chest.Text_Num_Aft.value=='1')
assert(chest.Image_Arrow.visibility==4 and chest.SizeBox_Aft.visibility==4,'an unchanged next value stays visible')
snapshot.chestNext=2;UI.refresh()
assert(chest.Text_Num_Pre.value=='1' and chest.Text_Num_Aft.value=='2','the following level shows its new slot')
-- Hidden until the bonus starts (PK, 2026-12-10: "mask them until level 9, which shows 0 > 1").
snapshot.chestCurrent=0;snapshot.chestNext=0;UI.refresh()
assert(chest.visibility==1,'a bonus that has not started yet hides its row')
snapshot.chestCurrent=0;snapshot.chestNext=1;UI.refresh()
assert(chest.visibility==4 and chest.Text_Num_Pre.value=='0' and chest.Text_Num_Aft.value=='1',
    'the level before the first slot shows 0 -> 1')
snapshot.chestCurrent=20;snapshot.chestNext=20;UI.refresh()
assert(chest.Text_Num_Pre.value=='20' and chest.Text_Num_Aft.value=='20','cap stops slot growth')
snapshot.atMaximum=true;UI.refresh();assert(chest.SizeBox_Aft.visibility==2)
snapshot.rangeEnabled=false;snapshot.chestCurrent=nil;snapshot.chestNext=nil
UI.refresh()
assert(current().visibility==1 and chest.visibility==1,'disabled bonuses collapse their reward rows')
assert(rewardSection.Slot.position.Y==148,'disabled bonuses restore the original section position')
assert(nativeBase.SizeBox_Aft.WidthOverride==expectedValueWidth(),'natives alone are as wide as their own values')
reconstruct(chest)
snapshot.rangeEnabled=true;snapshot.chestCurrent=9;snapshot.chestNext=10;snapshot.atMaximum=false
UI.refresh()
assert(current().visibility==4 and chest.visibility==4 and created==3,'reenable without duplicating widgets')
reconstruct(chest);assert(chest.Text_Efefct.value=='Bonus Chest Slots' and chest.Text_Num_Aft.value=='10')
FindAllOf=function() return {} end
UI.refresh();reconstruct(current())
assert(current().Text_Efefct.value=='None', 'release ownership after the screen disappears')
print('PASS: centred digits with percent suffix, native unit styling, gain-only values, no metres, native/minimum-fit arrow positions, font isolation, shared columns, reconstruction, stable refresh, max/missing preview, tree cleanup')

FindAllOf=function() return {screen} end
UI.refresh()

-- Row titles follow the game's language, also when it changes while the screen
-- is open; the log keeps its English names.
local logged={}
E.log=function(message) logged[#logged+1]=message end
local rangeRow,chestRow=rowTitled('Base Range Bonus'),rowTitled('Bonus Chest Slots')
assert(rangeRow and chestRow and rangeRow~=chestRow)
language='fr';UI.refresh()
assert(rangeRow.Text_Efefct.value=='Bonus de rayon de la base' and chestRow.Text_Efefct.value=='Emplacements de coffre bonus',
    'a language changed in the options repaints both titles')
local quiet,measured=writes,prepasses
UI.refresh();UI.refresh()
assert(writes==quiet and prepasses==measured,'a translated title is not repainted on every refresh')
reconstruct(rangeRow);reconstruct(chestRow)
assert(rangeRow.Text_Efefct.value=='Bonus de rayon de la base' and chestRow.Text_Efefct.value=='Emplacements de coffre bonus',
    'a rebuilt row keeps the current language')
language='ja';UI.refresh()
assert(rangeRow.Text_Efefct.value==Texts.get('ja').rangeRow and chestRow.Text_Efefct.value==Texts.get('ja').chestRow)
assertRewardLayout({nativePal,nativeBase,rangeRow,chestRow},728,2/3)
language='en';UI.refresh()
assert(rangeRow.Text_Efefct.value=='Base Range Bonus' and chestRow.Text_Efefct.value=='Bonus Chest Slots')
FindAllOf=function() return {} end
UI.refresh()
FindAllOf=function() return {screen} end
language='de';UI.refresh()
local born,bornChest=rowTitled(Texts.get('de').rangeRow),rowTitled(Texts.get('de').chestRow)
assert(born and bornChest and born~=rangeRow and bornChest~=chestRow,'new rows are born in the current language')
local english=0
for _,message in ipairs(logged) do
    if message=='Base Range Bonus row added' or message=='Bonus Chest Slots row added' then english=english+1 end
    assert(not message:find('Lagerradius',1,true),'log lines stay in English')
end
assert(english==2,'the log names the two rows in English whatever the language')
print('PASS: reward row titles follow the game language at once, stay steady, survive a rebuild; the log stays English')

-- The third bonus is a full page count with the same fixed numeric columns.
snapshot.palboxCurrent=31;snapshot.palboxNext=32;snapshot.atMaximum=false
UI.refresh()
local palbox=rowTitled(Texts.get(language).palboxRow)
assert(palbox and palbox.Text_Num_Pre.value=='31' and palbox.Text_Num_Aft.value=='32')
assert(rewardSection.Slot.position.Y+rewardSection.Slot.size.Y==300,'fifth row keeps the separator fixed')
assert(rewardSection.Slot.position.Y==148-expectedExtra(5),'five rows are three grid rows: they fit the native room, no rise')
for _,culture in ipairs({'en','fr','de','ja'}) do
    language=culture;UI.refresh()
    assert(palbox.Text_Efefct.value==Texts.get(culture).palboxRow)
    for _,width in ipairs({728}) do
        for _,dpi in ipairs({2/3,1,4/3}) do
            assertRewardLayout({nativePal,nativeBase,born,bornChest,palbox},width,dpi)
        end
    end
end
snapshot.palboxCurrent=32;snapshot.palboxNext=32;UI.refresh()
assert(palbox.Text_Num_Pre.value=='32' and palbox.Text_Num_Aft.value=='32' and palbox.Image_Arrow.visibility==4)
reconstruct(palbox);assert(palbox.Text_Num_Aft.value=='32')
snapshot.palboxCurrent=nil;snapshot.palboxNext=nil;UI.refresh();assert(palbox.visibility==1)
reconstruct(palbox)
snapshot.palboxCurrent=0;snapshot.palboxNext=1;UI.refresh()
assert(palbox.visibility==4 and palbox.Text_Num_Pre.value=='0' and palbox.Text_Num_Aft.value=='1')
print('PASS: fifth reward row layout, Palbox plateau, localization, disable/enable and reconstruction')

-- A native reconstruction can remove a row just as the server disables it.
-- It no longer contributes to layout or receives Construct repairs.
local enabledY=rewardSection.Slot.position.Y
bornChest:RemoveFromParent()
snapshot.chestCurrent=nil;snapshot.chestNext=nil
snapshot.palboxCurrent=1 -- another visible value changes in the same refresh
UI.refresh()
assert(rewardSection.Slot.position.Y==148-expectedExtra(shownCount()),'missing disabled row releases its height')
reconstruct(bornChest)
assert(bornChest.Text_Efefct.value=='None','a detached disabled row loses ownership')
local countBefore=created
snapshot.chestCurrent=9;snapshot.chestNext=10;UI.refresh()
assert(created==countBefore+1 and rewardSection.Slot.position.Y==enabledY,
    'reenabling reconstructs exactly one chest row and restores the section height')
print('PASS: detached disabled reward releases layout and ownership before reenable')

-- The fourth bonus is a whole percent like the range row, without its metres.
language='en';UI.refresh()
snapshot.atMaximum=false;snapshot.torchCurrent=340;snapshot.torchNext=350
local before=created
UI.refresh()
local torch=rowTitled(Texts.get('en').torchRow)
assert(torch and created==before+1 and torch.Image_Icon.texture==texture)
assert(torch.visibility==4 and torch.Text_Num_Pre.value=='340%' and torch.Text_Num_Aft.value=='350%','torch shows percentages')
assert(rewardSection.Slot.position.Y+rewardSection.Slot.size.Y==300,'torch row keeps the separator fixed')
assert(torch.SizeBox_Aft.WidthOverride==nativeBase.SizeBox_Aft.WidthOverride,'torch shares the value columns')
for _,culture in ipairs({'en','fr','de','ja'}) do
    language=culture;UI.refresh()
    assert(torch.Text_Efefct.value==Texts.get(culture).torchRow)
    for _,width in ipairs({728}) do
        for _,dpi in ipairs({2/3,1,4/3}) do assertRewardLayout({nativePal,nativeBase,torch},width,dpi) end
    end
end
language='en';UI.refresh()
snapshot.torchCurrent=350;snapshot.torchNext=350;UI.refresh()
assert(torch.Text_Num_Pre.value=='350%' and torch.Text_Num_Aft.value=='350%' and torch.Image_Arrow.visibility==4,'plateau keeps both values')
snapshot.torchCurrent=10;snapshot.torchNext=20;UI.refresh()
assert(torch.Text_Num_Pre.value=='10%' and torch.Text_Num_Aft.value=='20%','level 1 starts at the first step')
snapshot.torchNext=nil;UI.refresh()
assert(torch.Text_Num_Aft.value=='' and torch.Image_Arrow.visibility==2 and torch.SizeBox_Aft.visibility==2,'a missing next value hides its column')
snapshot.torchNext=20;snapshot.atMaximum=true;UI.refresh()
assert(torch.SizeBox_Aft.visibility==2,'at the maximum the next column is hidden');snapshot.atMaximum=false
reconstruct(torch)
assert(torch.Text_Efefct.value==Texts.get('en').torchRow and torch.Text_Num_Pre.value=='10%' and torch.Image_Icon.texture==texture,'a rebuilt torch row keeps its value')
snapshot.torchCurrent=nil;snapshot.torchNext=nil;UI.refresh()
assert(torch.visibility==1,'no torch value (off, old server, pending) hides the row')
reconstruct(torch)
snapshot.torchCurrent=0;snapshot.torchNext=10;UI.refresh()
assert(torch.visibility==4 and torch.Text_Num_Pre.value=='0%' and torch.Text_Num_Aft.value=='10%')
-- A native reconstruction can remove the row just as the server switches the torch off.
local torchY=rewardSection.Slot.position.Y
torch:RemoveFromParent()
snapshot.torchCurrent=nil;snapshot.torchNext=nil;UI.refresh()
assert(rewardSection.Slot.position.Y==148-expectedExtra(shownCount()),'a missing disabled torch row releases its height')
reconstruct(torch)
assert(torch.Text_Efefct.value=='None','a detached disabled torch row loses ownership')
before=created;snapshot.torchCurrent=10;snapshot.torchNext=20;UI.refresh()
assert(created==before+1 and rewardSection.Slot.position.Y==torchY,'reenabling reconstructs one torch row and restores the height')
print('PASS: torch row percentages, plateau, maximum, localization, disable/enable and reconstruction')

-- The fifth bonus, Pal EXP, is a whole percent like the torch, in its own fourth grid row.
language='en';snapshot.atMaximum=false;snapshot.palExpCurrent=22;snapshot.palExpNext=24
before=created;UI.refresh()
local palExp=rowTitled(Texts.get('en').palExpRow)
assert(palExp and created==before+1 and palExp.Image_Icon.texture==texture)
assert(palExp.visibility==4 and palExp.Text_Num_Pre.value=='22%' and palExp.Text_Num_Aft.value=='24%','Pal EXP shows percentages')
assert(rewardSection.Slot.position.Y+rewardSection.Slot.size.Y==300,'Pal EXP row keeps the separator fixed')
assert(palExp.SizeBox_Aft.WidthOverride==nativeBase.SizeBox_Aft.WidthOverride,'Pal EXP shares the value columns')
for _,culture in ipairs({'en','fr','de','ja'}) do
    language=culture;UI.refresh()
    assert(palExp.Text_Efefct.value==Texts.get(culture).palExpRow)
    for _,dpi in ipairs({2/3,1,4/3}) do assertRewardLayout({nativePal,nativeBase,palExp},728,dpi) end
end
language='en';UI.refresh()
snapshot.palExpCurrent=70;snapshot.palExpNext=70;snapshot.atMaximum=true;UI.refresh()
assert(palExp.Text_Num_Pre.value=='70%' and palExp.SizeBox_Aft.visibility==2,'at the maximum the next column is hidden')
snapshot.atMaximum=false
reconstruct(palExp)
assert(palExp.Text_Efefct.value==Texts.get('en').palExpRow and palExp.Text_Num_Pre.value=='70%','a rebuilt Pal EXP row keeps its value')
snapshot.palExpCurrent=nil;snapshot.palExpNext=nil;UI.refresh()
assert(palExp.visibility==1,'no Pal EXP value (off, old server, pending) hides the row')
snapshot.palExpCurrent=2;snapshot.palExpNext=4;UI.refresh()
assert(palExp.visibility==4 and palExp.Text_Num_Pre.value=='2%' and palExp.Text_Num_Aft.value=='4%','level 1 starts at +2%')
snapshot.palExpCurrent=nil;snapshot.palExpNext=nil;UI.refresh()
print('PASS: Pal EXP row percentages, maximum, localization, disable/enable and reconstruction')

-- The grid: four GG boxes of two Fill cells in the game's box, order Pal | Bases, Range | Palbox,
-- Torch | Structure, Chest | Pal EXP (the two that start late, last and side by side); disabled rows
-- reflow; the section never rises above the 4th task slot.
local function setRows(range,chest,palbox,torchOn,expOn,structureOn)
    snapshot.atMaximum=false
    snapshot.palExpCurrent=expOn and 22 or nil;snapshot.palExpNext=expOn and 24 or nil
    snapshot.structureCurrent=structureOn and 110 or nil;snapshot.structureNext=structureOn and 120 or nil
    snapshot.rangeEnabled=range
    snapshot.chestCurrent=chest and 9 or nil;snapshot.chestNext=chest and 10 or nil
    snapshot.palboxCurrent=palbox and 31 or nil;snapshot.palboxNext=palbox and 32 or nil
    snapshot.torchCurrent=torchOn and 340 or nil;snapshot.torchNext=torchOn and 350 or nil
    UI.refresh()
end
local function assertSection(count)
    local y=rewardSection.Slot.position.Y
    assert(y+rewardSection.Slot.size.Y==300,'bottom stays at +300 with the separator and button')
    assert(rowStack.Slot.size.Y==138+(148-y) and rowStack.Slot.size.X==rewardSection.Slot.size.X,'the inner box grows with the section')
    assert(y==148-expectedExtra(count),'rise matches the budget for '..count..' rows and '..taskCount..' tasks')
    assert(y-4-titleHeight>=tasksBottom(taskCount),'title clears '..taskCount..' tasks, top '..(y-4-titleHeight))
    if taskCount==4 then assert(y-4-titleHeight>=92+4,'the title keeps a margin below the 4th task slot') end
end
local function titlesOf(list) local out={};for _,r in ipairs(list) do out[#out+1]=r.Text_Efefct.value end;return out end
language='en';setRows(true,true,true,true)
local all=gridRows()
assert(#all==7 and all[7].visibility==1 and all[1]==nativePal and all[2]==nativeBase,'natives come first; the parked Pal EXP row is last')
local en=Texts.get('en')
assert(all[3].Text_Efefct.value==en.rangeRow and all[4].Text_Efefct.value==en.palboxRow
    and all[5].Text_Efefct.value==en.torchRow and all[6].Text_Efefct.value==en.chestRow,'declared order')
assert(#parent.children==4 and parent.children[1]:GetFullName()=='Tree.GG_RewardRow1'
    and parent.children[4]:GetFullName()=='Tree.GG_RewardRow4','four GG rows in the game box')
assert(parent.children[4].visibility==1,'six rows leave the fourth grid row collapsed')
for index=1,3 do
    local box=parent.children[index]
    assert(box.visibility==4 and parent.children[index].Slot.Padding.Bottom==rowGapUnits,'rows are 32 high with 6 below')
    local cells={}
    for _,child in ipairs(box.children) do
        assert(child.Slot.Size.SizeRule==1 and child.Slot.Size.Value==1,'every cell is Fill 1')
        if child.Text_Efefct then cells[#cells+1]=child end
    end
    assert(box.children[1].Slot.Padding.Left==0 and box.children[1].Slot.Padding.Right==columnGapUnits/2
        and box.children[2].Slot.Padding.Left==columnGapUnits/2 and box.children[2].Slot.Padding.Right==0,
        'a 12 gap between the columns, none at the outer edges')
    assert(#cells==2 and cells[1]==all[2*index-1] and cells[2]==all[2*index],'two cells per grid row, in order')
    assert(box.children[3].visibility==1,'no filler is needed when both cells are used')
end
assertSection(6)
for _,culture in ipairs({'en','fr','ja','de'}) do
    language=culture;UI.refresh()
    for _,width in ipairs({728}) do
        for _,dpi in ipairs({2/3,1,4/3}) do assertRewardLayout(liveRows(),width,dpi) end
    end
end
language='en';UI.refresh()
-- Idle: no rebuild, repaint, measurement or move.
local function shape()
    local out={}
    for _,box in ipairs(parent.children) do
        local names={}
        for _,child in ipairs(box.children) do names[#names+1]=child:GetFullName() end
        out[#out+1]=box.visibility..':'..table.concat(names,',')
    end
    return table.concat(out,'|')
end
local before,steadyWrites,steadyPrepasses,steadyStacks,steadyTitles=shape(),writes,prepasses,stacks,titleBoxes
local steadyCreated,steadyGrids=created,grids
for i=1,25 do UI.refresh() end
assert(shape()==before and writes==steadyWrites and prepasses==steadyPrepasses and stacks==steadyStacks
    and titleBoxes==steadyTitles and created==steadyCreated and grids==steadyGrids,'idle refresh is a no-op')
-- A rebuilt row keeps its cell and its restyle.
for _,reward in ipairs(gridRows()) do reconstruct(reward) end
assert(shape()==before and stacks==steadyStacks,'Construct repairs leave the cells where they are')
UI.refresh()
assert(shape()==before,'repainting after Construct does not move cells')
-- Disabled rows reflow: 0..4 of ours enabled, every subset size, no holes.
local subsets={{false,false,false,false},{true,false,false,false},{false,false,true,false},{false,true,true,false},
    {true,true,true,false},{true,true,false,true},{false,true,true,true},{true,true,true,true},
    {false,false,false,false,true},{true,false,true,false,true},{true,true,true,false,true},{true,true,true,true,true}}
for _,subset in ipairs(subsets) do
    setRows(subset[1],subset[2],subset[3],subset[4],subset[5])
    local count=2
    for _,on in ipairs(subset) do if on then count=count+1 end end
    local rows=gridRows()
    local live={}
    for _,reward in ipairs(rows) do if reward.visibility~=1 then live[#live+1]=reward end end
    assert(#live==count and rows[1]==nativePal and rows[2]==nativeBase,'natives plus the enabled rows are shown')
    for place,reward in ipairs(live) do assert(rows[place]==reward,'shown rows come first: no hole') end
    for index,box in ipairs(parent.children) do
        local first=2*index-1
        local used=math.max(0,math.min(2,count-first+1))
        assert((box.visibility==4)==(used>0),'an empty grid row collapses')
        if used>0 then
            for slot=1,used do assert(box.children[slot]==live[first+slot-1],'cells fill left to right') end
            local gap=box.children[used+1]
            assert(gap:GetFullName()=='Tree.GG_RewardGap'..index and gap.visibility==(used==1 and 2 or 1),
                'an odd last row keeps half width beside a filler')
        end
    end
    assertSection(count)
    for _,width in ipairs({728}) do assertRewardLayout(live,width,1) end
end
-- Nothing of ours enabled (or reset to vanilla): natives alone, two cells of the first row.
setRows(false,false,false,false)
assert(rewardSection.Slot.position.Y==148 and rewardSection.Slot.size.Y==152 and rowStack.Slot.size.Y==138,'native section geometry')
for _,reward in ipairs(gridRows()) do
    if reward~=nativePal and reward~=nativeBase then assert(reward.visibility==1,'our rows are collapsed') end
end
assert(parent.children[2].visibility==1 and parent.children[3].visibility==1 and parent.children[4].visibility==1,'unused grid rows take no room')
-- A zero measurement is never committed: nothing moves until the line can be measured.
setRows(false,false,false,false)
local anyLine=lineOf(nativePal)
local real=anyLine.GetDesiredSize
anyLine.GetDesiredSize=function() return {X=0,Y=0} end
rewardSection.Slot.size.X=700 -- the game resets the section's width
setRows(true,true,true,true)
assert(rewardSection.Slot.position.Y==148 and rewardSection.Slot.size.X==700 and rowStack.Slot.size.X==728,
    'an unmeasurable line leaves the section and grid width untouched')
anyLine.GetDesiredSize=real
snapshot.chestCurrent=10;snapshot.chestNext=11;UI.refresh()
assertSectionWidth(sectionWidth)
assertSection(6)
print('PASS: 2 x 3 grid in declared order (chest and Pal EXP last), reflow of 2..6 rows, section clears 0..4 tasks, one width x three DPI x en/fr/ja/de, idle and Construct leave cells, no zero commit')

-- No metres anywhere in the grid: every value text of every shown row is a number or a percentage.
setRows(true,true,true,true)
for _,reward in ipairs(gridRows()) do
    local function walk(node)
        if node.value then assert(not node.value:find('%dm$') and not node.value:find('m$'),'no metres in the grid: '..node.value) end
        for _,child in ipairs(node.children or {}) do walk(child) end
    end
    walk(reward.Image_Arrow:GetParent())
end
-- The title scale is recomputed when the rows shown change and when the language changes.
local function titleScaleNow() return lineOf(nativePal).children[2]:Effective() end
local sectionWidth=rewardSection.Slot.size.X
local scaleAll=titleScaleNow()
assert(scaleAll==expectedTitleScale(sectionWidth) and scaleAll<1,'six rows need smaller titles')
setRows(false,false,false,false)
assert(titleScaleNow()>scaleAll and titleScaleNow()==expectedTitleScale(sectionWidth),'fewer, shorter rows leave room for larger titles')
setRows(true,true,true,true)
assert(titleScaleNow()==scaleAll,'the same rows give the same scale again')
local frenchPal,frenchBase=nativePal.Text_Efefct.value,nativeBase.Text_Efefct.value
nativePal.Text_Efefct:SetText('Pals');nativeBase.Text_Efefct:SetText('Bases')
language='de';UI.refresh()
local germanScale=titleScaleNow()
assert(germanScale==expectedTitleScale(sectionWidth),'a new language is fitted at once')
language='en';UI.refresh()
local englishScale=titleScaleNow()
assert(englishScale==expectedTitleScale(sectionWidth) and germanScale<englishScale,
    'a longer language gives a smaller scale, to every title at once')
for _,reward in ipairs(gridRows()) do assert(lineOf(reward).children[2]:Effective()==englishScale,'one scale for every title') end
nativePal.Text_Efefct:SetText(frenchPal);nativeBase.Text_Efefct:SetText(frenchBase)
UI.refresh()
-- Task rows. Cells have the native height 32 and 6 below: three grid rows need 114, six more than the game's
-- own room of 108, so the section rises 6 with 0..4 tasks shown (the clearance budget of four tasks is 28).
-- The clearance logic stays as a guard for a taller measured row.
local function tallRows(height) nativePal.Image_Arrow.height=height end
local function assertNativeCells(rows)
    for _,reward in ipairs(rows) do
        assert(reward.visibility==1 or reward:GetDesiredSize().Y==rowHeight,'cells keep the native height 32')
    end
end
snapshot.atMaximum=false
setRows(true,true,true,true)
for tasks=0,4 do
    setTasks(tasks);UI.refresh()
    assert(shownCount()==6,'six rows shown')
    assertNativeCells(gridRows());assertSection(6)
    assert(expectedExtra(6,tasks)==6 and rewardSection.Slot.position.Y==142 and rewardSection.Slot.size.Y==158 and rowStack.Slot.size.Y==144,
        tasks..' tasks: three grid rows of 38 raise the section by 6, well within the clearance')
    for _,width in ipairs({728}) do
        for _,dpi in ipairs({2/3,1,4/3}) do assertRewardLayout(liveRows(),width,dpi) end
    end
end
-- Guard: a taller measured row (here 44) raises the section only until its title clears the shown tasks.
tallRows(44)
for tasks=0,4 do
    setTasks(tasks);UI.refresh()
    assertSection(6)
    assert(rewardSection.Slot.position.Y==148-expectedExtra(6,tasks,44),tasks..' tasks: tall rows rise within the budget')
end
assert(expectedExtra(6,4,44)>0,'the guard is exercised')
setTasks(4);setRows(true,true,false,false)
assertSection(4)
setRows(true,true,true,true)
-- Levelling up changes the task count under the open screen: the next refresh refits, nothing else moved.
setTasks(3);UI.refresh()
local threeY=rewardSection.Slot.position.Y
assert(threeY==148-expectedExtra(6,3,44))
setTasks(4);UI.refresh()
assert(rewardSection.Slot.position.Y==148-expectedExtra(6,4,44) and rewardSection.Slot.position.Y>threeY,
    'a fourth task refits the section')
setTasks(2);UI.refresh()
assert(rewardSection.Slot.position.Y==148-expectedExtra(6,2),'fewer tasks refit as well')
-- A collapsed row in the middle takes no room: the bound is the sum of the rows that are there.
taskRows[2].visibility=1;taskRows[4].visibility=1;taskRows[1].visibility=4;taskRows[3].visibility=4;taskCount=2
UI.refresh();assertSection(6)
-- Hidden rows keep their room; a measured height replaces 72, and a zero measurement is never used.
-- With four tasks the bound is tight (6 rows alone would rise 66, four task slots allow less), so each rule below moves the result.
assert(expectedExtra(6,4)<expectedExtra(6,3),'four tasks bound tighter than three')
setTasks(3);taskRows[4].visibility=2;taskCount=4
UI.refresh();assertSection(6)
assert(rewardSection.Slot.position.Y==148-expectedExtra(6,4),'a Hidden 4th row keeps its room')
taskRows[4].height=0;UI.refresh()
assertSection(6)
assert(rewardSection.Slot.position.Y==148-expectedExtra(6,4),'a zero height on the 4th row falls back to 72')
taskRows[4].height=72;taskRows[4].visibility=4;taskRows[1].height=90
UI.refresh()
assert(rewardSection.Slot.position.Y-8-titleHeight>=-212+94+76*3,'a measured taller first row moves the bound of four tasks')
taskRows[1].height=72
taskRows[2].visibility=2;taskRows[4].visibility=1;taskCount=3
UI.refresh();assertSection(6)
taskRows[3].height=0;UI.refresh()
assertSection(6)
assert(rewardSection.Slot.position.Y==148-expectedExtra(6,3),'a zero task height falls back to the native row height')
taskRows[3].height=72
taskRows[1].height=90
UI.refresh()
local tallBound=-212+(90+4)+76*2
local tallMax=math.max(0,148-(tallBound+4+4+titleHeight))
assert(rewardSection.Slot.size.Y==152+math.max(0,math.min(3*(44+6)-108,tallMax)),'a measured taller row moves the bound')
assert(rewardSection.Slot.position.Y-8-titleHeight>=tallBound,'title clears a task row taller than 72')
taskRows[1].height=72
-- A row that cannot be read gives the native 4th-slot bound, so the section stays clear of every possible task.
local saved=screen.WBP_IngameMenu_MissionList_2
for _,broken in ipairs({'absent','unreadable'}) do
    setTasks(1);UI.refresh()
    assert(rewardSection.Slot.position.Y==148-expectedExtra(6,1),'one task, readable')
    if broken=='absent' then screen.WBP_IngameMenu_MissionList_2=nil
    else taskRows[3].GetVisibility=function() error('no property') end end
    UI.refresh()
    assert(rewardSection.Slot.position.Y==148-expectedExtra(6,4),broken..' task row: the 4th-slot bound applies')
    assert(rewardSection.Slot.position.Y-4-titleHeight>=92+4)
    screen.WBP_IngameMenu_MissionList_2=saved
    taskRows[3].GetVisibility=function(self) return self.visibility end
end
-- Idle with a stable task list changes and measures nothing.
setTasks(3);UI.refresh()
local idleShape,idleWrites,idlePrepasses=shape(),writes,prepasses
local idleY,idleW=rewardSection.Slot.position.Y,nativePal.SizeBox_Aft.WidthOverride
for i=1,25 do UI.refresh() end
assert(shape()==idleShape and writes==idleWrites and prepasses==idlePrepasses
    and rewardSection.Slot.position.Y==idleY and nativePal.SizeBox_Aft.WidthOverride==idleW,'idle refresh with tasks is a no-op')
print('PASS: native-height cells never raise the section (0..4 tasks); the clearance guard holds for tall rows (hidden, collapsed, tall, unreadable), refit when the task count changes, idle no-op')

-- Seven rows are four grid rows of 38: 152, 44 more than the game's 108. DT_BaseCampTask shows at most three
-- tasks, whose budget (104) holds the rise; four task slots (28) would clamp it, a case the game never shows.
tallRows(nil);taskRows[1].height=72
for index=1,4 do taskRows[index].visibility=4;taskRows[index].height=72 end
setRows(true,true,true,true,true)
assert(shownCount()==7 and gridRows()[7].Text_Efefct.value==Texts.get(language).palExpRow,'Pal EXP is the seventh cell')
assert(parent.children[4].visibility==4 and parent.children[4].children[2].visibility==2,'the fourth grid row holds Pal EXP beside a filler')
for tasks=0,3 do
    setTasks(tasks);UI.refresh()
    assertSection(7)
    assert(expectedExtra(7,tasks)==44 and rewardSection.Slot.position.Y==104,tasks..' tasks: four grid rows raise the section by 44')
    for _,dpi in ipairs({2/3,1,4/3}) do assertRewardLayout(liveRows(),728,dpi) end
end
setTasks(4);UI.refresh();assertSection(7)
assert(expectedExtra(7,4)==28,'four task slots would clamp the rise at 28')
setTasks(3);setRows(true,true,true,true,false);assertSection(6)
print('PASS: seven rows fill a fourth grid row and rise 44 within the clearance of 0..3 tasks')

-- Eight rows fill the fourth grid row: Chest | Pal EXP, no filler; the rise stays 44.
setRows(true,true,true,true,true,true)
assert(shownCount()==8,'eight rows shown')
local eight=liveRows()
assert(eight[6].Text_Efefct.value==Texts.get(language).structureRow and eight[7].Text_Efefct.value==Texts.get(language).chestRow
    and eight[8].Text_Efefct.value==Texts.get(language).palExpRow,'Structure Health, then Chest and Pal EXP, last')
assert(eight[6].Text_Num_Pre.value=='110%' and eight[6].Text_Num_Aft.value=='120%','structure health shows percentages')
assert(parent.children[4].visibility==4 and parent.children[4].children[3].visibility==1,'the fourth grid row is full: no filler')
for tasks=0,3 do
    setTasks(tasks);UI.refresh()
    assertSection(8)
    assert(expectedExtra(8,tasks)==44 and rewardSection.Slot.position.Y==104,tasks..' tasks: eight rows rise 44 like seven')
    for _,dpi in ipairs({2/3,1,4/3}) do assertRewardLayout(liveRows(),728,dpi) end
end
for _,culture in ipairs({'fr','de','ja'}) do
    language=culture;UI.refresh()
    assert(liveRows()[8].Text_Efefct.value==Texts.get(culture).palExpRow)
    assertRewardLayout(liveRows(),728,1)
end
language='en';setTasks(3);setRows(true,true,true,true,false,false);assertSection(6)
print('PASS: eight rows fill the fourth grid row, Chest beside Pal EXP, rise 44 within 0..3 tasks, in four languages')

-- A grid left in the tree by an earlier run is adopted; the section returns to its native frame.
-- A script reload starts a fresh mod environment: the hook registry (src/widgets.lua) is made again too.
hook=nil;for path in pairs(hooks) do hooks[path]=nil end;E.widgets,E.hook=nil,nil
UI=dofile(root..'src/ui.lua')(withUtil(E),Runtime)
setTasks(3)
assert(rewardSection.Slot.position.Y<148,'the section is risen when the script reloads')
UI.refresh()
assert(grids==4,'the grid is adopted, not duplicated')
assert(rewardSection.Slot.position.Y==148-expectedExtra(6,3),'adopted: same fit as before the reload')
setRows(false,false,false,false)
assert(rewardSection.Slot.position.Y==148 and rewardSection.Slot.size.Y==152 and rowStack.Slot.size.Y==138,
    'an adopted grid returns the section to the native frame')
setRows(true,true,true,true)
assert(rewardSection.Slot.position.Y==148-expectedExtra(6,3) and rewardSection.Slot.size.Y==152+expectedExtra(6,3)
    and rowStack.Slot.size.Y==138+expectedExtra(6,3),'and fits again from the same baseline')
local adoptedWrites,adoptedPrepasses=writes,prepasses
for i=1,25 do UI.refresh() end
assert(writes==adoptedWrites and prepasses==adoptedPrepasses,'idle after adoption is a no-op')
tallRows(32)
print('PASS: an adopted grid keeps the native baseline and returns to native, then fits again')

-- The screen's own calls paint the grid in the frame the game fills it: OnSetup and Construct even
-- before CommonUI activates the screen; UpdateCampInfo and OnUpdateCampStatus only on an open screen.
do
    local P='/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C'
    UI.refresh()
    assert(hooks[P..':OnSetup'] and hooks[P..':Construct'] and hooks[P..':UpdateCampInfo'] and hooks[P..':OnUpdateCampStatus'],
        'the screen\'s four calls are hooked')
    local function fire(event) hooks[P..':'..event]({get=function() return screen end}) end
    local shown=#liveRows()
    screen.active=false
    snapshot.torchCurrent=nil;snapshot.torchNext=nil
    fire('UpdateCampInfo');fire('OnUpdateCampStatus')
    assert(#liveRows()==shown,'a closed pooled screen is left alone')
    fire('OnSetup')
    assert(#liveRows()==shown-1,'the opening paints before activation')
    snapshot.torchCurrent=340;snapshot.torchNext=350
    fire('Construct')
    assert(#liveRows()==shown,'and Construct too')
    screen.active=true
    snapshot.torchCurrent=nil;snapshot.torchNext=nil
    fire('UpdateCampInfo')
    assert(#liveRows()==shown-1,'the game\'s own update keeps the grid in step while open')
    snapshot.torchCurrent=340;snapshot.torchNext=350;fire('OnUpdateCampStatus')
    assert(#liveRows()==shown,'and so does a level change')
end
print('PASS: the mission screen\'s own calls paint the grid in the same frame; a closed screen is left alone')
-- With the test doubles' generous glyph widths (10 per character at size 20, the worst of en/fr/ja/de) the
-- one title scale is set by the tightest cell; narrower frames shrink it more.
io.write('title scale floor by width:');for _,width in ipairs({728}) do io.write(' ',width,'=',string.format('%.3f',worst.byWidth[width].title)) end;print()
assert(worst.byWidth[728].title>=0.3,'titles stay readable at 728')
