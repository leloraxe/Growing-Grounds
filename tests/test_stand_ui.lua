-- Monitoring Stand group column on a fake work menu: no game, no files.
local root=assert(arg[1],'pass mod root with trailing slash')
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local errors,logs,serial={},{},0
local function obj(name,t)
    serial=serial+1;t=t or {};t.alive=true;t.name=name..serial
    function t:IsValid()return self.alive end
    function t:GetFullName()return self.name end
    return t
end
-- Widgets: a parent, its children, the slot the parent gives back.
local function widget(name,t)
    local w=obj(name,t)
    function w:GetParent()return self.parent end
    function w:RemoveFromParent()
        local p=self.parent
        if not p then return end
        for i,c in ipairs(p.children) do if c==self then table.remove(p.children,i) break end end
        self.parent=nil
    end
    function w:SetVisibility(v)self.visibility=v end
    function w:SetToolTipText(t)self.tip=t end
    return w
end
local function slot()
    local s={}
    function s:SetHorizontalAlignment(v)self.h=v end
    function s:SetVerticalAlignment(v)self.v=v end
    return s
end
local function panel(name)
    local p=widget(name,{children={}})
    local function add(self,child)
        child:RemoveFromParent();self.children[#self.children+1]=child;child.parent=self
        child.slot=slot();return child.slot
    end
    p.AddChildToHorizontalBox,p.AddChildToOverlay,p.AddChild=add,add,add
    function p:GetChildrenCount()return #self.children end
    function p:GetChildAt(i)return self.children[i+1] end
    function p:ClearChildren()for i=#self.children,1,-1 do self.children[i].parent=nil;self.children[i]=nil end end
    return p
end
local function text(name)
    local t=widget(name)
    function t:SetFont(f)local c={};for k,v in pairs(f)do c[k]=v end;self.Font=c;self.font=c end
    function t:SetColorAndOpacity(c)self.color=c end
    function t:SetShadowColorAndOpacity()end
    function t:SetShadowOffset()end
    function t:SetRenderTranslation(v)self.translation={X=v.X,Y=v.Y} end
    function t:SetText(v)self.text=v;self.writes=(self.writes or 0)+1 end
    return t
end
local function sizeBox(name)
    local b=panel(name)
    function b:SetWidthOverride(v)self.width=v end
    function b:SetHeightOverride(v)self.height=v end
    return b
end
-- Globals UE4SS gives the mod.
local hooks,queue,inHook={},{},false
function RegisterHook(path,fn)assert(not inHook,'RegisterHook inside a hook: '..path);assert(not hooks[path],'hooked twice: '..path);hooks[path]=fn end
function ExecuteInGameThreadWithDelay(_,fn)queue[#queue+1]=fn end
function FName(v)return v end
function FText(v)return v end
local function tick()local q=queue;queue={};for _,fn in ipairs(q) do fn() end end
function StaticConstructObject(class,outer,name)
    assert(outer and outer.tree,'widgets live in a widget tree')
    assert(not outer.names[name],'a widget name is used once per tree: '..name);outer.names[name]=true
    if class.kind=='SizeBox' then return sizeBox(name) end
    if class.kind=='Overlay' then return panel(name) end
    if class.kind=='Image' then local i=widget(name);function i:SetBrushFromTexture(tx,match)self.texture,self.matched=tx,match end;return i end
    return text(name)
end
local folder='/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/WorkSuitabilityPreference/'
local cellPath=folder..'WBP_WorkSuitabilityPreference_CheckBox_0.WBP_WorkSuitabilityPreference_CheckBox_0_C'
local iconPath='/Game/Pal/Blueprint/UI/UserInterface/MainMenu/Pal/WBP_MainMenu_Pal_WorkIcon.WBP_MainMenu_Pal_WorkIcon_C'
local sent={}
local net=obj('net');function net:RequestRepair_ToServer(g)sent[#sent+1]=g end
local controller=obj('controller',{Transmitter=obj('transmitter',{GetMapObject=function()return net end})})
local library=obj('library')
local created={cells={},icons={}}
function library:Create(_,class)
    if class.path==cellPath then
        local c=widget('cell',{enabled=false})
        function c:SetEnableClick(v)self.enabled=v;self.IsEnableCheckBox=v end
        c.PalCheckBox=widget('tick',{visibility=3}) -- shown by SetEnableClick(true), HitTestInvisible
        function c:SetOperationPermission(v)self.permission=v end
        created.cells[#created.cells+1]=c
        return c
    end
    assert(class.path==iconPath,'unexpected widget class')
    local i=widget('icon')
    i.WBP_IconPalWork={Icon={SetBrushFromTexture=function(self,t)self.texture=t end}}
    i.mono=true -- the blueprint's retainer box draws it black and white
    function i:IconOn()self.mono=false end
    created.icons[#created.icons+1]=i
    return i
end
local imported={}
local rendering=obj('rendering');function rendering:ImportFileAsTexture2D(_,path)imported[#imported+1]=path;return obj('texture') end
local sceneClass=obj('SceneComponent')
local classes={}
local function class(path,kind)classes[path]=obj('class',{path=path,kind=kind});return classes[path] end
for _,p in ipairs({cellPath,iconPath,
    folder..'WBP_WorkSuitabilityPreferenceMenu.WBP_WorkSuitabilityPreferenceMenu_C',
    folder..'WBP_WorlSuitabilityPreference_PalList.WBP_WorlSuitabilityPreference_PalList_C',
    folder..'WBP_WorkSuitabilityPreferenceMenu.WBP_WorkSuitabilityPreferenceMenu_C:SetupSuitabilityIcon',
    folder..'WBP_WorkSuitabilityPreferenceMenu.WBP_WorkSuitabilityPreferenceMenu_C:SetTargetContainer',
    folder..'WBP_WorlSuitabilityPreference_PalList.WBP_WorlSuitabilityPreference_PalList_C:SetupCheckBox',
    folder..'WBP_WorlSuitabilityPreference_PalList.WBP_WorlSuitabilityPreference_PalList_C:BindFromSlot',
    cellPath..':BndEvt__WBP_WorkSuitabilityPreference_CheckBox_0_WBP_PalInvisibleButton_0_K2Node_ComponentBoundEvent_0_CommonButtonBaseClicked__DelegateSignature'}) do
    class(p)
end
class('/Script/UMG.SizeBox','SizeBox');class('/Script/UMG.Overlay','Overlay');class('/Script/UMG.TextBlock','TextBlock');class('/Script/UMG.Image','Image')
local loaded=true
local E={root='ROOT/',config={resetToVanilla=false},fs={open=function()return nil end}}
dofile(root..'src/widgets.lua')(withUtil(E))
E.valid=function(o)return type(o)=='table' and o:IsValid()end
E.guard=function(_,fn)local ok,err=pcall(fn);if not ok then errors[#errors+1]=err end;return ok,err end
E.log=function(m)logs[#logs+1]=m end
local onServer=false
E.runtime={isAuthority=function()return false end,dedicatedServer=function()return onServer end}
E.texts=function()return {standGroupTip='Break group tip'} end
E.objects={all=function()return {} end,first=function()end,find=function(path)
    if path=='/Script/UMG.Default__WidgetBlueprintLibrary' then return library end
    if path=='/Script/Engine.Default__KismetRenderingLibrary' then return rendering end
    if path=='/Script/Engine.SceneComponent' then return sceneClass end
    return loaded and classes[path] or nil
end}
local now=100
E.clock=function()return now end
E.preview={wire=dofile(root..'src/preview.lua')(withUtil({range=dofile(root..'src/range.lua')})).wire,palboxes=function() return {} end}   -- the constants the stand reads
E.stand=dofile(root..'src/stand.lua')(withUtil(E))
local X=E.stand
local U=dofile(root..'src/stand_ui.lua')(withUtil(E))
assert(U.menuPath==folder..'WBP_WorkSuitabilityPreferenceMenu.WBP_WorkSuitabilityPreferenceMenu_C')

-- A Pal and its actor; marker(index) puts the server's group on it.
local function pal(a,b,c)
    local actor=obj('actor',{components={}})
    function actor:K2_GetComponentsByClass(cls)
        assert(cls==sceneClass);local out={}
        for i,comp in ipairs(self.components) do out[i]={get=function()return comp end} end
        return out
    end
    local handle=obj('handle',{ID={InstanceId={A=a,B=b,C=c,D=4}},actor=actor})
    function handle:TryGetIndividualActor()return self.actor end
    local s=obj('slot',{handle=handle});function s:GetHandle()return self.handle end
    return s,actor
end
-- The server's marker: Y = the stand's group count (6 at the ancient stand by default), Z = magic + group.
local function marker(actor,index,count)
    actor.components={obj('component',{RelativeLocation={X=0,Y=count or 6,Z=X.GROUP_MAGIC+index}})}
end
-- A row as the game builds it: 15 native cells in HorizontalBox_CheckBox.
local function row()
    local tree={tree=true,names={}}
    local r=widget('row',{WidgetTree=tree,bEnableOperation=true,HorizontalBox_CheckBox=panel('cells'),
        Text_Pal_LevelValue=obj('level',{Font={Size=20},ColorAndOpacity='white',ShadowColorAndOpacity='shadow',ShadowOffset={X=1,Y=1}})})
    function r:GetOwningPlayer()return controller end
    function r:ArrangeHorizontalSlot_ForCheckBox(s)s.arranged=true end
    function r:SetupCheckBox()
        for i=1,15 do self.HorizontalBox_CheckBox:AddChildToHorizontalBox(widget('native'..i)) end
    end
    return r
end
local function menu()
    local m=widget('menu',{WidgetTree={tree=true,names={}},HorizontalBox_WorkIcon=panel('icons'),
        WBP_PalCommonScrollList_PalList={ScrollBox_0=panel('list')}})
    function m:GetOwningPlayer()return controller end
    function m:ArrangeHorizontalBoxSlot_ForSuitabilityIcon(s)s.arranged=true end
    for i=1,15 do m.HorizontalBox_WorkIcon:AddChildToHorizontalBox(widget('icon'..i)) end
    return m
end
local function call(path,...)
    local args={...}
    local wrapped={}
    for i,v in ipairs(args) do wrapped[i]={get=function()return v end} end
    inHook=true
    local ok,err=pcall(hooks[path],table.unpack(wrapped))
    inHook=false
    assert(ok,err)
end
local rowPath=folder..'WBP_WorlSuitabilityPreference_PalList.WBP_WorlSuitabilityPreference_PalList_C'
local menuPath=U.menuPath
local clickPath=cellPath..':BndEvt__WBP_WorkSuitabilityPreference_CheckBox_0_WBP_PalInvisibleButton_0_K2Node_ComponentBoundEvent_0_CommonButtonBaseClicked__DelegateSignature'

-- Hooks wait for the menu's class, then go in once.
loaded=false;U.installHooks();assert(next(hooks)==nil,'no class yet, no hook')
loaded=true
-- The cell's class comes later: the menu opens (a hook) before the timer sees it, and registers nothing then.
local cellClass=classes[cellPath];classes[cellPath]=nil
U.installHooks();assert(hooks[menuPath..':SetTargetContainer'] and not hooks[clickPath])
classes[cellPath]=cellClass
call(menuPath..':SetTargetContainer',obj('early menu',{}))
assert(not hooks[clickPath],'no hook goes in from inside the menu\'s opening')
U.refresh();U.installHooks()
assert(hooks[menuPath..':SetupSuitabilityIcon'] and hooks[rowPath..':SetupCheckBox'] and hooks[rowPath..':BindFromSlot'] and hooks[clickPath])
-- A dedicated server never loads these classes: the 1 s refresh looks no hook path up there (and still does elsewhere).
do
    local finds,find=0,E.objects.find
    E.objects.find=function(p) finds=finds+1;return find(p) end
    local kept=E.widgets;E.widgets=nil;dofile(root..'src/widgets.lua')(withUtil(E))   -- its own registry: nothing hooked yet
    local fresh=dofile(root..'src/stand_ui.lua')(withUtil(E))
    onServer=true;fresh.refresh();assert(finds==0,'a dedicated server looks up no hook path')
    local register=RegisterHook;RegisterHook=function() end
    onServer=nil;fresh.refresh();assert(finds>0,'before the world\'s clock exists the answer is unknown: hooks are still tried')
    RegisterHook=register;onServer=false;E.objects.find=find;E.widgets,E.hook=kept,kept.hook
end

-- Until the game announces the menu's class, the 1 s timer looks it up only every 30 s (a miss is a full search each time):
-- 120 ticks make 4 lookups of the menu's class alone, no function path, not 600. The announcement installs the hooks at once
-- with one lookup per class and none per function: each RegisterHook looks its function up itself, once. Then nothing looks.
local function standHooks() return {menuPath..':SetTargetContainer',menuPath..':SetupSuitabilityIcon',rowPath..':SetupCheckBox',
    rowPath..':BindFromSlot'} end
do
    local looked,finds,find={},0,E.objects.find
    E.objects.find=function(p) finds=finds+1;looked[p]=(looked[p] or 0)+1;return find(p) end
    local kept=E.widgets;E.widgets=nil;dofile(root..'src/widgets.lua')(withUtil(E))
    -- the timing lines (perf.txt): a start and a done around the announced hooks, once a run
    local perfLines={}
    E.perf={start=function(label) perfLines[#perfLines+1]=label..' start';return 1 end,
        done=function(label,_,detail) perfLines[#perfLines+1]=label..' done ('..detail..')' end}
    local fresh=dofile(root..'src/stand_ui.lua')(withUtil(E))
    E.perf=nil
    onServer=false;loaded=false
    local register,regs=RegisterHook,{}
    RegisterHook=function(p) regs[p]=(regs[p] or 0)+1 end
    for t=1,120 do fresh.refresh(t) end
    assert(finds<=4 and looked[menuPath]==finds,'a class not yet announced: the menu\'s class every 30 s only; looked up '..finds..' times')
    assert(next(regs)==nil,'nothing hooked before the class exists')
    assert(#perfLines==0,'no timing line for a look that finds nothing')
    loaded=true;looked={};local said=#logs
    fresh.announced()
    for _,p in ipairs(standHooks()) do
        assert(regs[p]==1,'the announcement hooks '..p..' once')
        assert(looked[p]==nil,'no lookup of the function path '..p)
    end
    assert(regs[clickPath]==1 and looked[clickPath]==nil,'the cell\'s click: hooked once, without its own lookup')
    assert(looked[menuPath]==1 and looked[rowPath]==1 and looked[cellPath]==1,'one lookup per class')
    local ready=0 for i=said+1,#logs do if logs[i]=='Monitoring Stand menu: hooks ready' then ready=ready+1 end end
    assert(ready==1,'hooks ready is said once: '..ready)
    local hooked=finds
    fresh.refresh(121);fresh.refresh(122);fresh.announced()
    assert(finds==hooked+2,'once ready, the timer looks nothing up (a later menu\'s announcement: the two kept classes, checked)')
    assert(#perfLines==2 and perfLines[1]=='stand hooks start' and perfLines[2]=='stand hooks done (lookups before announce 4)',
        'one timing pair: '..table.concat(perfLines,' | '))
    RegisterHook=register
    E.objects.find=find;E.widgets,E.hook=kept,kept.hook
end
-- The announcement never comes (a notification UE4SS could not register): once the class is in memory, the 30 s look still
-- installs the hooks.
do
    local kept=E.widgets;E.widgets=nil;dofile(root..'src/widgets.lua')(withUtil(E))
    local fresh=dofile(root..'src/stand_ui.lua')(withUtil(E))
    onServer=false;loaded=false
    local register,regs=RegisterHook,{}
    RegisterHook=function(p) regs[p]=(regs[p] or 0)+1 end
    for t=1,40 do fresh.refresh(t) end
    loaded=true
    for t=41,60 do fresh.refresh(t) end
    assert(next(regs)==nil,'between two looks nothing is tried')
    fresh.refresh(61)
    for _,p in ipairs(standHooks()) do assert(regs[p]==1,'the fallback look hooks '..p) end
    assert(regs[clickPath]==1,'and the cell\'s click')
    RegisterHook=register
    E.widgets,E.hook=kept,kept.hook
end

-- The header icon and the cells go after the game's own, at once (no tick), collapsed at first.
local m=menu()
call(menuPath..':SetupSuitabilityIcon',m)
local icons=m.HorizontalBox_WorkIcon.children
assert(#icons==16 and icons[16].slot.arranged and icons[16].width==32 and icons[16].height==32,'header icon last, 32 x 32')
assert(icons[16].visibility==1 and created.icons[1].WBP_IconPalWork.Icon.texture and imported[1]=='ROOT/assets/stand-group.png','collapsed, our icon')
assert(created.icons[1].tip=='Break group tip' and created.icons[1].mono==false,'its tip, in colour')
local r1,r2,r3=row(),row(),row()
local s1,a1=pal(-5,7,9);local s2,a2=pal(11,12,13);local s3=obj('empty slot',{GetHandle=function()return nil end})
for _,r in ipairs({r1,r2,r3}) do r:SetupCheckBox();call(rowPath..':SetupCheckBox',r) end
call(rowPath..':BindFromSlot',r1,s1);call(rowPath..':BindFromSlot',r2,s2);call(rowPath..':BindFromSlot',r3,s3)
local function ours(r)return r.HorizontalBox_CheckBox.children[16] end
assert(#r1.HorizontalBox_CheckBox.children==16 and ours(r1).slot.arranged,'one cell after the 15 native ones, before any tick')
tick()
local cell=created.cells[1]
assert(cell.enabled and cell.IsEnableCheckBox==false and cell.PalCheckBox.visibility==2 and cell.tip=='Break group tip','no box, neither tick nor X, with its tip')
local overlay=ours(r1).children[1]
local square,letter=overlay.children[2],overlay.children[3]
assert(overlay.children[1]==cell and square.texture and square.visibility==3 and square.slot.h==0 and square.slot.v==0,
    'the game square over the whole 32 x 32 cell, as the game draws its box, click-through')
assert(imported[2]=='ROOT/assets/stand-group-box.png' and #imported==2,'the square loaded once')
assert(letter.visibility==3 and letter.slot.h==2,'letter centred over the square, click-through')
assert(letter.font.Size==27 and letter.font.TypefaceFontName=='Bold' and letter.color=='white','letter styled like the level, in Bold, grown 32/24 with the square')
assert(letter.translation and letter.translation.X==0 and math.abs(letter.translation.Y+27*0.225)<1e-9,'the capital lifted to the square\'s middle')
assert(ours(r1).visibility==1 and ours(r2).visibility==1 and m.HorizontalBox_WorkIcon.children[16].visibility==1,'nothing published: vanilla menu')
-- The game sets the cells up again: ours goes back to the end, never twice.
r1.HorizontalBox_CheckBox:ClearChildren();r1:SetupCheckBox();call(rowPath..':SetupCheckBox',r1);tick()
assert(#r1.HorizontalBox_CheckBox.children==16 and #created.cells==3,'same cell, back at the end')
call(rowPath..':SetupCheckBox',r1);tick()
assert(#r1.HorizontalBox_CheckBox.children==16,'already last: unchanged')
print('PASS: stand menu: hooks once, header icon and cells after the game\'s own, collapsed until the server publishes')

-- The server's groups show; a row without a Pal keeps its place empty.
marker(a1,2);marker(a2,1);U.refresh()
assert(ours(r1).visibility==0 and ours(r1).children[1].children[3].text=='B','B shown')
assert(ours(r2).visibility==0 and ours(r2).children[1].children[3].text=='A','A shown')
assert(ours(r3).visibility==2,'an empty slot keeps its space hidden')
assert(m.HorizontalBox_WorkIcon.children[16].visibility==0,'the header shows with the column')
local writes=ours(r1).children[1].children[3].writes;now=101;U.refresh()
assert(ours(r1).children[1].children[3].writes==writes,'no rewrite when nothing changed')
local function logged(text) for _,l in ipairs(logs) do if l:find(text,1,true) then return true end end end
assert(logged('Monitoring Stand menu: hooks ready'),'the hooks say they are in place')
assert(logged('Monitoring Stand menu: 3 row(s), 2 with a Pal, 2 with its actor, 2 with a group'),'what the client sees, once')
local count0=#logs;U.refresh();assert(#logs==count0,'said once per change')
print('PASS: stand menu: published groups shown, empty slots keep the column straight, no idle rewrites, one diagnostic line per change')

-- A click: the next group goes to the server and shows at once.
call(clickPath,cell)
assert(#sent==1 and sent[1].A==X.MARK+3 and sent[1].B==-5 and sent[1].C==7 and sent[1].D==9,'C requested for this Pal')
assert(ours(r1).children[1].children[3].text=='C','shown at once')
now=104;U.refresh();assert(ours(r1).children[1].children[3].text=='C','still C while the server answers')
call(clickPath,cell);assert(sent[2].A==X.MARK+4,'a second click: D')
now=110;U.refresh();assert(ours(r1).children[1].children[3].text=='B','no answer in 5 s: the server\'s B again')
marker(a1,6);call(clickPath,cell);assert(sent[3].A==X.MARK+1,'F wraps to A')
marker(a1,1);U.refresh();assert(ours(r1).children[1].children[3].text=='A','the server agrees')
-- Another checkbox of the game is not ours; a row the player may not change sends nothing.
call(clickPath,widget('native checkbox'));assert(#sent==3,'the game\'s own checkboxes are left alone')
r2.bEnableOperation=false;U.refresh()
assert(created.cells[2].permission==false,'a locked row dims its cell')
call(clickPath,created.cells[2]);assert(#sent==3,'and sends nothing')
print('PASS: stand menu: click cycles A to F, sends the right Pal, shows at once, falls back, respects locked rows')

-- Fewer groups at a lesser stand: the click cycles within the count the server published.
now=120;marker(a1,3,3);U.refresh();assert(ours(r1).children[1].children[3].text=='C','C at the Monitoring Stand')
call(clickPath,cell);assert(sent[4].A==X.MARK+1,'C wraps to A there (A to C)')
now=130;marker(a1,3,4);U.refresh();call(clickPath,cell);assert(sent[5].A==X.MARK+4,'C goes on to D at the High Quality one')
now=131;call(clickPath,cell);assert(sent[6].A==X.MARK+1,'D wraps to A: the pending click keeps its count')
now=140;marker(a1,1);U.refresh();assert(ours(r1).children[1].children[3].text=='A')
-- A marker of another shape is not a group.
a1.components={obj('component',{RelativeLocation={X=0,Y=5,Z=X.GROUP_MAGIC+1}})};U.refresh()
assert(ours(r1).visibility==2,'a count of 5 is no stand: no group shown')
a1.components={obj('component',{RelativeLocation={X=0,Y=3,Z=X.GROUP_MAGIC+4}})};U.refresh()
assert(ours(r1).visibility==2,'group D of three: no group shown')
marker(a1,1);U.refresh()
print('PASS: stand menu: A to C and A to D cycle within the server\'s count; malformed markers ignored')

-- Binding a whole menu refreshes once, after the binds.
do
    local probe=0;local realRefresh=U.refresh
    U.refresh=function(...)probe=probe+1;return realRefresh(...)end
    local extra={}
    for i=1,5 do local r=row();r:SetupCheckBox();call(rowPath..':SetupCheckBox',r);extra[i]=r end
    tick()
    for i=1,5 do call(rowPath..':BindFromSlot',extra[i],(pal(100+i,0,0))) end
    tick();U.refresh=realRefresh
    assert(probe==1,'one refresh for five binds, got '..probe)
end
-- The game's SetTargetContainer, in its order: clear the list, then create, add and bind each row, all
-- inside the call; our hook on it runs last.
local function open(m,slots,during)
    local list=m.WBP_PalCommonScrollList_PalList.ScrollBox_0
    list:ClearChildren()
    local made={}
    for i,s in ipairs(slots) do
        local r=row();r:SetupCheckBox();call(rowPath..':SetupCheckBox',r)
        list:AddChild(r);call(rowPath..':BindFromSlot',r,s)
        made[i]=r
        if during then during(i,r) end
    end
    call(menuPath..':SetTargetContainer',m)
    return made
end
-- The menu opened again on a base without groups: the earlier rows no longer set the column.
local fresh=open(m,{s3})[1]
assert(ours(fresh).visibility==1 and m.HorizontalBox_WorkIcon.children[16].visibility==1,'a menu without groups stays vanilla at once, earlier rows forgotten')
tick();assert(ours(fresh).visibility==1 and m.HorizontalBox_WorkIcon.children[16].visibility==1)
call(clickPath,cell);assert(#sent==6,'a forgotten row sends nothing')
print('PASS: stand menu: one refresh per opening, a reopened menu forgets the earlier rows')

-- A menu opened on a stand: each row shows its group as the game binds it, and the game's call ending
-- keeps this opening's rows (the same frame, no tick).
do
    local m2=menu();call(menuPath..':SetupSuitabilityIcon',m2)
    local h2=m2.HorizontalBox_WorkIcon.children[16]
    assert(h2 and h2.visibility==1,'header in place at once, collapsed before any group')
    local sp=pal(201,0,0)
    local sg,ag=pal(202,0,0);marker(ag,2,3)
    local made=open(m2,{sp,sg},function(i,r)
        if i==1 then assert(ours(r).visibility==1,'no group yet in this menu: collapsed') end
        if i==2 then assert(ours(r).visibility==0 and ours(r).children[1].children[3].text=='B','its group as the game binds the row') end
    end)
    local plain,grouped=made[1],made[2]
    assert(ours(grouped).visibility==0 and ours(plain).visibility==2 and h2.visibility==0,
        'after the game\'s call: the letter, the column kept straight and the header, in the same frame')
    local before=#sent
    call(clickPath,ours(grouped).children[1].children[1])
    assert(#sent==before+1 and sent[#sent].A==X.MARK+3,'a click on this opening\'s cell reaches the server')
    tick()
    assert(ours(grouped).visibility==0 and ours(plain).visibility==2 and h2.visibility==0,'the next tick agrees')
end
print('PASS: stand menu: groups, column and header in the frame the game binds the rows')

-- The player turned the column off in the Mod Settings menu (config.lua standBreaks = false): no cell and no header show, at
-- once in a menu being opened and at the next tick in one open; a click sends nothing; on again, the groups show again.
do
    local m3=menu();call(menuPath..':SetupSuitabilityIcon',m3)
    local h3=m3.HorizontalBox_WorkIcon.children[16]
    local sp3=pal(301,0,0)
    local sg3,ag3=pal(302,0,0);marker(ag3,2,3)
    E.config.standBreaks=false
    local made=open(m3,{sp3,sg3})
    local plain3,grouped3=made[1],made[2]
    assert(ours(grouped3).visibility==1 and ours(plain3).visibility==1 and h3.visibility==1,'off: no letter, no kept space, no header, in the frame the rows are bound')
    local sentBefore=#sent
    call(clickPath,ours(grouped3).children[1].children[1]);assert(#sent==sentBefore,'off: a click sends nothing')
    tick();U.refresh()
    assert(ours(grouped3).visibility==1 and ours(plain3).visibility==1 and h3.visibility==1,'off: the next tick agrees')
    E.config.standBreaks=nil
    U.refresh()
    assert(ours(grouped3).visibility==0 and ours(plain3).visibility==2 and h3.visibility==0,'no line in config.lua: the column shows again')
    assert(#errors==0,table.concat(errors,' | '))
end
print('PASS: standBreaks = false shows no column and no header, and a click sends nothing; on again, it shows')

-- Closed menus: gone rows and headers are forgotten.
r1.alive=false;m.alive=false;U.refresh()
local sentBefore=#sent
call(clickPath,cell);assert(#sent==sentBefore,'a cell of a closed menu sends nothing')
assert(#errors==0,table.concat(errors,' | '))
print('PASS: stand menu: closed rows and menus forgotten, no errors')
