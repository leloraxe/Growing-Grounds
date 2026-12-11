-- Monitoring Stand screen panel on a fake screen: no game, no files.
local root=assert(arg[1],'pass mod root with trailing slash')
local logs,errors,serial={},{},0
local inHook=false
-- Objects, widgets and slots. A slot or widget answers Set<X>(v) and Get<X>() from a table; the tests read it.
local function obj(name,t)
    serial=serial+1;t=t or {};t.alive=true;t.name=name..serial;t.v=t.v or {}
    function t:IsValid()return self.alive end
    function t:GetFullName()return self.name end
    return setmetatable(t,{__index=function(_,k)
        local set=type(k)=='string' and k:match('^Set(.+)$')
        if set then return function(self,v)self.v[set]=v end end
        local get=type(k)=='string' and k:match('^Get(.+)$')
        if get then return function(self)return self.v[get] end end
    end})
end
local function slot(v)return obj('slot',{v=v or {}})end
local function widget(name,t)
    local w=obj(name,t)
    function w:GetFName()local n=self.fname or self.name;return {ToString=function()return n end} end
    function w:GetParent()return self.parent end
    function w:IsVisible()return true end
    function w:RemoveFromParent()
        local p=self.parent
        if not p then return end
        for i,c in ipairs(p.children) do if c==self then table.remove(p.children,i) break end end
        self.parent=nil
        if self.onDestruct then self.onDestruct(self) end
    end
    return w
end
local function panel(name,t)
    local p=widget(name,t);p.children={}
    local function add(self,child)
        child:RemoveFromParent();self.children[#self.children+1]=child;child.parent=self
        child.Slot=child.Slot or slot();return child.Slot
    end
    p.AddChildToCanvas,p.AddChildToHorizontalBox,p.AddChildToVerticalBox,p.AddChildToOverlay,p.AddChild=add,add,add,add,add
    function p:GetChildrenCount()return #self.children end
    function p:GetChildAt(i)return self.children[i+1] end
    return p
end
-- Globals UE4SS gives the mod.
local hooks,queue,loadCalls={},{},{}
function RegisterHook(path,fn)assert(not inHook,'RegisterHook inside a hook: '..path);assert(not hooks[path],'hooked twice: '..path);hooks[path]=fn end
function ExecuteInGameThreadWithDelay(_,fn)queue[#queue+1]=fn end
local function tick()local q=queue;queue={};for _,fn in ipairs(q) do fn() end end
function FName(v)return v end
function FText(v)return v end
local classes,loaded={}, {}
local function class(path,kind)classes[path]=obj('class',{path=path,kind=kind});return classes[path] end
function LoadAsset(path)assert(not inHook,'LoadAsset inside a hook: '..path);loadCalls[#loadCalls+1]=path;loaded[path]=true;return classes[path] end
function StaticFindObject(path)assert(not classes[path],'StaticFindObject on a control class (17-27 ms): use LoadAsset\'s own return');return loaded[path] and classes[path] or nil end
function StaticConstructObject(cls,outer,name)
    assert(outer and outer.tree,'widgets live in the screen\'s widget tree')
    outer.names=outer.names or {}
    assert(not outer.names[name],'a widget name is used once per tree: '..name);outer.names[name]=true
    local kind=cls.kind
    if kind=='Text' or kind=='TextBlock' then return widget(name,{text=true,fname=name}) end
    return panel(name,{fname=name})
end
local function fire(path,...)
    local fn=assert(hooks[path],'no hook: '..path)
    inHook=true;local ok,err=pcall(fn,...);inHook=false
    assert(ok,err)
end
local function context(o)return {get=function()return o end} end

local screenPath='/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Monitoring/WBP_IngameMenu_Monitoring.WBP_IngameMenu_Monitoring_C'
local sliderPath='/Game/Pal/Blueprint/UI/UserInterface/MainMenu/Option/WBP_OptionSettings_ListContentSlider.WBP_OptionSettings_ListContentSlider_C'
local cellPath='/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/WorkSuitabilityPreference/WBP_WorkSuitabilityPreference_CheckBox_0.WBP_WorkSuitabilityPreference_CheckBox_0_C'
local released=':BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_2_OnMouseCaptureEndEvent__DelegateSignature'
local clicked=':BndEvt__WBP_WorkSuitabilityPreference_CheckBox_0_WBP_PalInvisibleButton_0_K2Node_ComponentBoundEvent_0_CommonButtonBaseClicked__DelegateSignature'
class(screenPath);class(sliderPath);class(cellPath)
for _,kind in ipairs({'HorizontalBox','VerticalBox','Overlay','Image','SizeBox','ScrollBox','TextBlock'}) do class('/Script/UMG.'..kind,kind) end
local textClass=obj('textclass',{kind='Text'})
local sceneClass=obj('SceneComponent')
local library=obj('library')
local created={cells={},sliders={}}
function library:Create(outer,cls)
    assert(cls and cls.alive,'a class that is in memory')
    if cls.path==cellPath then
        local c=widget('cell',{PalCheckBox=widget('tick')})
        function c:SetCheckedState(v)self.checked=v end
        function c:SetEnableClick(v)self.enabled=v end
        created.cells[#created.cells+1]=c
        return c
    end
    assert(cls.path==sliderPath,'unexpected class')
    local w=widget('slider',{CurrentValue=0})
    w.Slider=widget('bar',{Slot=slot({Size={X=408,Y=30}})})
    w.ProgressBar=widget('progress',{Slot=slot({Size={X=380,Y=4}})})
    local canvas=panel('barCanvas',{Slot=slot({Size={X=380,Y=4}})})
    canvas.children[1]=w.Slider;w.Slider.parent=canvas
    w.BP_PalTextBlock_Value=widget('value')
    function w:SetValueInt(v,low,high)self.value,self.low,self.high=v,low,high end
    created.sliders[#created.sliders+1]=w
    return w
end
local E={root='ROOT/',config={resetToVanilla=false},fs={open=function()return nil end}}
E.valid=function(o)return type(o)=='table' and o:IsValid()end
E.guard=function(_,fn)local ok,err=pcall(fn);if not ok then errors[#errors+1]=err end;return ok,err end
E.log=function(m)logs[#logs+1]=m end
E.runtime={isAuthority=function()return false end}
E.texts=function()return {standPanelTitle='This base',standFightLevel='Fight level',standFightLucky='Fight Lucky',standRestSanity='Rest SAN',
    standWorkHours='Work hours',standGroupAll='All',standLegend='legend %s'} end
E.objects={all=function()return {} end,first=function()end,find=function(path)
    if path=='/Script/UMG.Default__WidgetBlueprintLibrary' then return library end
    if path=='/Script/Engine.SceneComponent' then return sceneClass end
    local owner=path:match('^(.-):')
    if owner then return (owner==screenPath or loaded[owner]) and obj('function',{}) or nil end
    return classes[path]
end}
local now=100
E.clock=function()return now end
local boxes={}
E.preview={palboxes=function()return boxes end}
E.stand=dofile(root..'src/stand.lua')(E)
local X=E.stand
local P=dofile(root..'src/stand_panel.lua')(E)
assert(P.menuPath==screenPath)

-- The base and its Palbox with the four records the server keeps.
local baseId={A=11,B=-22,C=33,D=-44}
local key=X.key(baseId)
local fingerprint=X.fingerprint(baseId)
local palbox=obj('palbox')
local parts={}
function palbox:K2_GetComponentsByClass(cls)
    assert(cls==sceneClass)
    local out={}
    for i,c in ipairs(parts) do out[i]={get=function()return c end} end
    return out
end
local function setting(t)
    local s=X.settings({})
    for k,v in pairs(t or {}) do s[k]=v end
    return s
end
local function hourSet(...)local s={};for _,h in ipairs({...}) do s[h]=true end return s end
-- UE4SS hands back structs, not tables: a proxy stands in.
local function serve(s,tier,rev,count)
    local list=X.records(s,tier,rev or 0)
    parts={}
    for i=1,count or 4 do
        local at=list[i]
        parts[i]={RelativeLocation=setmetatable({},{__index=function(_,k)return at[k] end}),alive=true,IsValid=function()return true end,
            GetFullName=function()return 'part'..i end}
    end
end
boxes[key]=palbox

-- The game's screen.
local sent={}
local net=obj('net');function net:RequestRepair_ToServer(g)sent[#sent+1]=g end
local controller=obj('controller',{Transmitter=obj('transmitter',{GetMapObject=function()return net end})})
local permission=true
local function newScreen()
    local screen=widget('screen',{WidgetTree={tree=true,alive=true}})
    local window=panel('window',{Slot=slot({Size={X=1040,Y=660}})})
    local content=panel('content',{Slot=slot({Size={X=1004,Y=588},Position={X=0,Y=20}})})
    window:AddChildToCanvas(content);content.Slot.v.Size={X=1004,Y=588}
    local row0=panel('row0',{Slot=slot({Anchors={Minimum={X=.5,Y=.5},Maximum={X=.5,Y=.5}},Alignment={X=.5,Y=.5},Position={X=0,Y=-68},Size={X=676,Y=240},AutoSize=true})})
    content:AddChildToCanvas(row0);row0.Slot.v={Anchors={Minimum={X=.5,Y=.5},Maximum={X=.5,Y=.5}},Alignment={X=.5,Y=.5},Position={X=0,Y=-68},Size={X=676,Y=240},AutoSize=true}
    screen.buttons={}
    local function button(level,field)
        local b=widget('button'..level,{WorkHardLevel=level,Text_Work=widget('workText',{Font={Size=14},ColorAndOpacity={R=1},FontSizeOverride_VeryLarge=18})})
        function b.Text_Work:GetClass()return textClass end
        function b:ActiveSelect(v)self.selected=v end
        b.onDestruct=function(self)self.selected=nil end   -- a moved button is rebuilt: its selection is lost
        row0:AddChildToHorizontalBox(b)
        screen[field]=b;screen.buttons[level+1]=b
    end
    button(0,'WBP_IngameMenu_Monitoring_WorkButton');button(1,'WorkButton1');button(2,'WorkButton2');button(3,'WorkButton3')
    screen.BP_PalRichTextBlock_WorkInfo=widget('info')
    window:AddChildToCanvas(screen.BP_PalRichTextBlock_WorkInfo)
    local effects=panel('effects');window:AddChildToCanvas(effects)
    screen.WorkInfo=widget('workInfo');effects:AddChild(screen.WorkInfo)
    screen.WBP_Menu_btn=widget('close');window:AddChildToCanvas(screen.WBP_Menu_btn);screen.WBP_Menu_btn.Slot.v.Position={X=532,Y=-330}
    screen.window,screen.content,screen.row0,screen.effects=window,content,row0,effects
    function screen:GetOwningPlayer()return controller end
    local model=obj('model',{WorkHardLevel=1})
    function model:GetBaseCampIdBelongTo()return baseId end
    function model:HasBasePalOperationPermissionByLocalPlayer()return permission end
    screen.PalWorkHardModel=model
    screen.WorkHardLevel=1
    return screen
end
local function find(widgetRoot,pred,out)
    out=out or {}
    for _,c in ipairs(widgetRoot.children or {}) do
        if pred(c) then out[#out+1]=c end
        find(c,pred,out)
    end
    return out
end
local function lastLog(part)for i=#logs,1,-1 do if logs[i]:find(part,1,true) then return logs[i] end end end
local function count(part)local n=0;for _,l in ipairs(logs) do if l:find(part,1,true) then n=n+1 end end return n end

-- The screen's hooks go in once its class exists; the controls' hooks only once the timer loaded them.
P.installHooks()
assert(hooks[screenPath..':Construct'] and hooks[screenPath..':OnSetup'],'Construct and OnSetup are hooked')
assert(not hooks[cellPath..clicked] and not hooks[sliderPath..released],'no control hook before its class is loaded')
assert(#loadCalls==0,'nothing is loaded at hook time')
print('PASS: the screen is hooked on its class; the controls wait for the timer')

-- Opening 1 with the game's slider and cell not in memory: the game's widgets move at once, the controls draw next tick.
local screen=newScreen()
serve(setting({minFightLevel=12,restSanity=40,breakHours=hourSet(24,1,13),ignoreLucky=false}),2,5)
fire(screenPath..':Construct',context(screen))
assert(screen.window.Slot.v.Size.Y==660,'Construct alone changes nothing before the server has been seen')
fire(screenPath..':OnSetup',context(screen))
assert(#loadCalls==0,'no LoadAsset inside a hook')
assert(screen.window.Slot.v.Size.X==1040 and screen.window.Slot.v.Size.Y==888,'the window grows')
assert(screen.content.Slot.v.Size.Y==816,'its content grows')
assert(screen.WBP_Menu_btn.Slot.v.Position.Y==-444,'the close button follows the top edge')
assert(count('is not in memory yet')==1,'the missing class is said once')
assert(lastLog('opening 1'):find('Construct,OnSetup',1,true),'order of the calls is logged')
assert(lastLog('opening 1'):find('slider class missing, cell class missing',1,true),'classes in memory are logged')
assert(lastLog('opening 1'):find('records: readable (tier 2)',1,true),'records state is logged')
assert(#find(screen.window,function(c)return c.text end)==0,'no control before the classes are there')
print('PASS: first opening without the classes: layout now, no load in the hook, once in the log')

-- The next tick loads them (a timer), hooks the controls and draws.
tick()
assert(#loadCalls==2,'the next tick loads the slider and the cell')
assert(hooks[cellPath..clicked] and hooks[sliderPath..released],'the control hooks go in from the timer')
local function slider(i)return created.sliders[i]end
assert(#created.sliders==2 and slider(1).value==12 and slider(2).value==40,'values come from the records')
assert(slider(1).Slider.Slot.v.Size.X==408-220 and slider(1).ProgressBar.Slot.v.Size.X==380-220 and slider(1).Slider.parent.Slot.v.Size.X==380-220,'the bars are narrowed to the column')
-- No step size: the game's SetValueInt puts it back to 1 at every paint, and a mouse drag ignores it.
assert(slider(2).Slider.v.StepSize==nil,'no step size of ours')
-- Buttons: 2 x 2, selection back after the move, Normal stays the focus target.
local b=screen.buttons
assert(b[1].parent==screen.row0 and b[2].parent==screen.row0 and b[3].parent~=screen.row0 and b[3].parent==b[4].parent and b[3].parent.fname=='GG_PaceRow2','two buttons per row')
local row2=b[3].parent
assert(row2.children[1]==b[3] and row2.children[2]==b[4] and screen.row0.children[2]==b[2],'Hard, Super Hard on the second row; Normal still in the first')
assert(row2.Slot.v.Position.Y-screen.row0.Slot.v.Position.Y>=240+24 and row2.Slot.v.Position.Y-screen.row0.Slot.v.Position.Y<=240+28,'a 24 to 28 px gap between the rows')
assert(b[1].selected==false and b[2].selected==true and b[3].selected==false and b[4].selected==false,'the selection is back after the move')
assert(b[3].Slot.v.Padding.Left==12 and b[3].Slot.v.Padding.Right==12,'the game\'s padding')
assert(screen.BP_PalRichTextBlock_WorkInfo.Slot.v.Position.X==278 and screen.effects.Slot.v.Position.Y>screen.BP_PalRichTextBlock_WorkInfo.Slot.v.Position.Y,'the line, then the table, under the grid')
print('PASS: buttons in 2 x 2 with the selection reapplied; window and column grown; values from records')

-- Hours: clock hour h is stored hour h (0 -> 24), a tick = work, X = break.
-- cells: [1] lucky, [2..8] group cells All..F, [9..32] hours 0..23
local luckyCell=created.cells[1]
assert(luckyCell.checked==true,'ignoreLucky=false shows a tick: they fight Lucky Pals')
local function hour(h)return created.cells[9+h]end
assert(hour(0).checked==false and hour(1).checked==false and hour(13).checked==false,'stored hours 24, 1 and 13 are breaks: clock 0, 1, 13 show X')
assert(hour(2).checked==true and hour(12).checked==true and hour(23).checked==true,'other hours show a tick')
-- Tiers: tier 2 shows A to D with the SAN line.
local function vis(w)return w.v.Visibility end
print('PASS: hour cells use the stored hours (0 is 24), ticks and X')

local function groupBoxes()
    local out={}
    for i=2,8 do out[#out+1]=created.cells[i].parent.parent end
    return out
end
local sizeBoxes=groupBoxes()
assert(vis(sizeBoxes[1])==1 or vis(sizeBoxes[1])==0,'group selector exists')
-- the group cells A..D visible, E, F collapsed at tier 2 (box = the SizeBox above the overlay)
assert(vis(sizeBoxes[2])==0 and vis(sizeBoxes[5])==0 and vis(sizeBoxes[6])==1 and vis(sizeBoxes[7])==1,'tier 2: All, A to D shown; E and F collapsed')
-- the SAN line is the 3rd line of the list
local restLine=created.sliders[2].parent.parent
assert(vis(restLine)==0,'tier 2 shows the SAN line')
assert(vis(sizeBoxes[1])==0,'All is shown')
local legend=find(screen.window,function(c)return c.v.Text and c.v.Text:find('legend',1,true)end)[1]
assert(legend.v.Text=='legend A-D','the legend names the tier\'s letters')
print('PASS: tier 2 shows the SAN line and groups A to D')

-- Opening 2 on a pooled screen: OnSetup alone, nothing doubled; a rebuilt screen is moved again.
local children=#screen.window.children
fire(screenPath..':OnSetup',context(screen))
assert(#screen.window.children==children and #find(screen.window,function(c)return c.fname==nil and c.name:find('^row2')end)==0,'a second OnSetup adds nothing')
assert(lastLog('opening 2'):find('calls since the last: OnSetup',1,true),'the pooled opening is told apart')
assert(lastLog('opening 2'):find('slider class in memory, cell class in memory',1,true))
-- Construct ran again and put Hard and Super Hard back (the game rebuilt its row): the layout is redone, once.
for i=3,4 do screen.row0:AddChildToHorizontalBox(b[i]) end
b[2].selected=nil
fire(screenPath..':OnSetup',context(screen))
assert(b[3].parent==row2 and b[4].parent==row2 and #screen.window.children==children,'the row is moved again into the same second row')
assert(b[2].selected==true,'and the selection with it')
assert(#created.cells==32 and #created.sliders==2,'no control is built twice')
print('PASS: layout applied once and again on a pooled reopening')

-- Sending: one message per setting, shown at once.
local function lastSent()return sent[#sent] end
local function decoded()local d,why=X.decodeSetting(lastSent());assert(d,why);return d end
fire(cellPath..clicked,context(luckyCell))
assert(#sent==1,'one click, one message')
local d=decoded()
assert(d.field=='ignoreLucky' and d.value==1 and d.fingerprint==fingerprint,'ticked -> unticked: they ignore Lucky Pals (ignoreLucky = true), for this base')
assert(luckyCell.checked==false,'the new state shows at once')
fire(cellPath..clicked,context(luckyCell))
d=decoded();assert(d.field=='ignoreLucky' and d.value==0 and luckyCell.checked==true,'and back to the game\'s own behaviour')
-- Sliders: no message during the drag, one on release.
local n=#sent
slider(1).CurrentValue=37.4
assert(#sent==n,'nothing is sent while dragging')
fire(sliderPath..released,context(slider(1)))
assert(#sent==n+1,'one message on release')
d=decoded();assert(d.field=='minFightLevel' and d.value==37 and d.fingerprint==fingerprint,'the rounded value')
assert(slider(1).value==37,'the slider shows what was sent')
-- A half step: the game's number rounds half to even (12.5 shows 12); the slider is set to what is sent.
slider(1).CurrentValue=12.5;fire(sliderPath..released,context(slider(1)))
d=decoded();assert(d.value==13 and slider(1).value==13,'12.5 sends 13 and shows 13')
slider(1).CurrentValue=37;fire(sliderPath..released,context(slider(1)));d=decoded();assert(d.value==37)
slider(2).CurrentValue=65
fire(sliderPath..released,context(slider(2)))
d=decoded();assert(d.field=='restSanity' and d.value==65,'SAN')
assert(#sent==n+4)
-- The server's records agree: the wish is gone; before that it was shown.
now=101
serve(setting({minFightLevel=37,restSanity=65,breakHours=hourSet(24,1,13),ignoreLucky=false}),2,6)
P.refresh(now)
assert(luckyCell.checked==true,'back from the records')
print('PASS: every control sends its own message and shows the pending value; sliders send once, on release')

-- Hours: All edits the base's break hours; two quick clicks both survive.
n=#sent
fire(cellPath..clicked,context(hour(3)))
fire(cellPath..clicked,context(hour(5)))
assert(#sent==n+2,'two clicks, two messages')
local first=X.decodeSetting(sent[n+1])
local second=X.decodeSetting(sent[n+2])
assert(first.field=='breakHours' and X.mask(X.hourSet(first.value))==X.mask(hourSet(24,1,13,3)),'first click adds stored hour 3 to the published hours')
assert(second.value==X.mask(hourSet(24,1,13,3,5)),'the second builds on the pending view, not the last record')
assert(hour(3).checked==false and hour(5).checked==false,'both show X at once')
-- Records still old (the first changed message not served yet), a click on hour 0 is stored hour 24: toggles off.
fire(cellPath..clicked,context(hour(0)))
assert(X.decodeSetting(sent[#sent]).value==X.mask(hourSet(1,13,3,5)),'clock hour 0 is stored hour 24')
assert(hour(0).checked==true,'ticked again')
-- After 5 s without an answer, the record wins again.
now=110
P.refresh(now)
assert(hour(3).checked==true and hour(5).checked==true and hour(0).checked==false,'an unanswered wish expires after 5 s')
-- A group: letter B edits that group's hours.
local groupCellB=created.cells[4]   -- All, A, B
fire(cellPath..clicked,context(groupCellB))
n=#sent
fire(cellPath..clicked,context(hour(7)))
d=decoded()
assert(d.field=='groupHours' and d.group==2 and d.value==X.mask(hourSet(7)),'group B hours')
assert(#sent==n+1)
assert(hour(7).checked==false,'the group view shows its own hours')
assert(hour(3).checked==true,'not the base\'s')
fire(cellPath..clicked,context(created.cells[2]))   -- All
assert(hour(7).checked==true,'All is back to the base hours')
-- The frame follows the selection.
local frame=created.cells[2].parent.children[1]
assert(frame.v.Visibility==0 and created.cells[4].parent.children[1].v.Visibility==1,'the orange frame is on the selected cell')
print('PASS: hours: All and groups, stored hours, two quick clicks both survive, wishes expire')

-- Foreign objects: another slider or cell (World Settings, the group menu) is ignored.
n=#sent
local stranger=widget('stranger',{CurrentValue=50})
fire(sliderPath..released,context(stranger))
fire(cellPath..clicked,context(widget('foreignCell')))
assert(#sent==n,'only our own controls send')
for path in pairs(hooks) do
    assert(not path:find('AddConstantValue',1,true) and not path:find('AddPercent',1,true) and not path:find('OnFloatValueChanged',1,true),
        'the World Settings slider hooks are left alone: '..path)
end
print('PASS: World Settings hooks untouched; foreign controls ignored')

-- Without permission: 0.3, nothing sent.
permission=false
P.refresh(now)
local scroll=find(screen.window,function(c)return c.v.RenderOpacity~=nil end)[1]
assert(scroll.v.RenderOpacity==0.3,'no permission: the controls are drawn at 0.3')
n=#sent
fire(cellPath..clicked,context(luckyCell));fire(cellPath..clicked,context(hour(2)))
fire(sliderPath..released,context(slider(1)))
assert(#sent==n,'and send nothing')
permission=true
P.refresh(now)
assert(scroll.v.RenderOpacity==1,'with permission: full opacity')
print('PASS: no permission: opacity 0.3, nothing sent')

-- Tier 1: no SAN line, groups A to C.
local function reopen(tier,s)
    local sc=newScreen()
    serve(s or setting(),tier,1)
    fire(screenPath..':OnSetup',context(sc))
    return sc
end
local cellsBefore=#created.cells
local screen1=reopen(1)
assert(#created.cells==cellsBefore+32,'a second screen gets its own controls')
local g=created.cells
local base=cellsBefore
local sans=created.sliders[4]
local line=sans.parent.parent
assert(line.v.Visibility==1,'tier 1 has no SAN line')
local gbox=function(i)return g[base+2+i].parent.parent end   -- group cell i (0 = All)
assert(gbox(3).v.Visibility==0 and gbox(4).v.Visibility==1 and gbox(6).v.Visibility==1,'tier 1: A to C')
local legend1=find(screen1.window,function(c)return c.v.Text and c.v.Text:find('legend',1,true)end)[1]
assert(legend1.v.Text=='legend A-C')
local screen3=reopen(3)
local sans3=created.sliders[6]
assert(sans3.parent.parent.v.Visibility==0,'tier 3 has the SAN line')
assert(g[#g-24].parent.parent.v.Visibility==0,'tier 3: all six letters')
local legend3=find(screen3.window,function(c)return c.v.Text and c.v.Text:find('legend',1,true)end)[1]
assert(legend3.v.Text=='legend A-F')
print('PASS: tier 1 has no SAN line and A to C; tier 3 has A to F')

-- No head record: the whole screen stays the game's own, and it is said once.
local plain=newScreen()
serve(setting(),2,1,3)   -- the head is there but a record is missing: not coherent, but the head is
parts={}
fire(screenPath..':OnSetup',context(plain))
assert(plain.window.Slot.v.Size.Y==660 and plain.buttons[3].parent==plain.row0 and #plain.window.children==4,'no layout change, no column')
assert(plain.buttons[1].selected==nil,'nothing of ours touched the buttons')
assert(count('no readable settings record')==1,'said once')
boxes[key]=nil
local plain2=newScreen()
fire(screenPath..':OnSetup',context(plain2))
assert(plain2.window.Slot.v.Size.Y==660 and count('no readable settings record')==1,'no Palbox in range: the same, and said once')
boxes[key]=palbox
-- A pooled screen laid out for one base and reopened on a base the server does not serve goes back to the game's own.
serve(setting(),2,1)
fire(screenPath..':OnSetup',context(plain))
assert(plain.window.Slot.v.Size.Y==888 and plain.buttons[3].parent~=plain.row0)
parts={}
plain.row0.Slot.v.Position={X=0,Y=0}
fire(screenPath..':OnSetup',context(plain))
assert(plain.buttons[3].parent==plain.row0 and plain.window.Slot.v.Size.Y==660,'a base without records puts the game\'s screen back')
print('PASS: without a head record the whole screen stays vanilla')

-- A class that went away is loaded again from the timer.
loaded[cellPath]=nil;classes[cellPath].alive=false
local before=#loadCalls
classes[cellPath]=obj('class',{path=cellPath})
P.refresh(now)
assert(#loadCalls==before+1 and loadCalls[#loadCalls]==cellPath,'a vanished class is asked for again, from the timer')
assert(#errors==0,'no hook raised: '..tostring(errors[1]))
print('PASS: a vanished class is loaded again')

-- A pooled screen put back to the game's own (a vanilla base), then reopened on a served base: both rows show.
serve(setting(),2,1)
fire(screenPath..':OnSetup',context(plain))
local again=plain.buttons[3].parent
assert(plain.window.Slot.v.Size.Y==888 and again.fname=='GG_PaceRow2' and again.v.Visibility~=1,'the second row is visible again')
-- OnSetup before Construct on a vanilla base, once some base was served: Construct leaves it vanilla.
parts={}
local late=newScreen()
fire(screenPath..':OnSetup',context(late))
fire(screenPath..':Construct',context(late))
assert(late.window.Slot.v.Size.Y==660 and late.buttons[3].parent==late.row0,'Construct after a vanilla OnSetup changes nothing')
serve(setting(),2,1)
assert(#errors==0,'no hook raised: '..tostring(errors[1]))
print('PASS: a restored screen lays out whole again, and Construct after a vanilla OnSetup stays vanilla')

-- A dedicated server: the panel neither loads nor holds the UI classes.
do
    local clock=obj('clock',{});P.dedicated=nil
    E.runtime.isDedicated=function(c)assert(c==clock);return true end
    E.objects.tracked=function(n)return n=='PalTimeManager' and {clock} or nil end
    loaded[cellPath]=nil;classes[cellPath].alive=false
    local before=#loadCalls
    P.refresh(now);P.refresh(now)
    assert(#loadCalls==before and P.dedicated==true,'a dedicated server loads no UI class')
    E.runtime.isDedicated=nil;E.objects.tracked=nil;P.dedicated=nil
end
print('PASS: a dedicated server loads no UI class')
