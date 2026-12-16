local root=assert(arg[1])
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local make=dofile(root..'src/chest_ui.lua')
local created,writes,logs,errors,capacityReads,visibilityWrites=0,0,{},{},0,0
local failAttach=false
local foodClass,foodModelClass
local function copy(v)
    if type(v)~='table' then return v end
    local result={};for k,x in pairs(v) do result[k]=copy(x) end;return result
end
local function slot(parent,child)
    local s={parent=parent,child=child,Padding={Left=0,Top=0,Right=0,Bottom=0},HorizontalAlignment=0,VerticalAlignment=0}
    for _,name in ipairs({'Padding','HorizontalAlignment','VerticalAlignment','Size','Anchors','Alignment','Position','AutoSize'}) do
        s['Set'..name]=function(self,value) self[name]=copy(value) end
    end
    return s
end
local function widget(name,class)
    local w={name=name,class=class,alive=true,children={},visibility=4}
    function w:IsValid() return self.alive end
    function w:GetFullName() return self.name end
    function w:IsA(c) return self.class==c end
    function w:GetParent() return self.parent end
    function w:RemoveFromParent()
        if self.parent then
            for i,c in ipairs(self.parent.children) do if c==self then table.remove(self.parent.children,i);break end end
        end
        self.parent=nil
    end
    function w:AddChild(child)
        if failAttach and self.class=='/Script/UMG.CanvasPanel' then error('simulated attach failure') end
        child:RemoveFromParent();child.parent=self;self.children[#self.children+1]=child
        child.Slot=slot(self,child);return child.Slot
    end
    w.AddChildToOverlay=w.AddChild;w.AddChildToCanvas=w.AddChild
    function w:SetFont(font) self.Font=copy(font) end
    function w:SetText(value) self.text=value;writes=writes+1 end
    function w:SetVisibility(value) self.visibility=value;visibilityWrites=visibilityWrites+1 end
    function w:ForceLayoutPrepass() end
    -- Slate reports zero for a Collapsed widget; text is about 5.5 units a character.
    function w:GetDesiredSize()
        if self.visibility==1 then return {X=0,Y=0} end
        if self.desiredX then return {X=self.desiredX,Y=20} end
        if self.text then return {X=utf8.len(self.text)*5.5,Y=15} end
        return {X=0,Y=0}
    end
    for _,field in ipairs({'ColorAndOpacity','ShadowColorAndOpacity','ShadowOffset'}) do
        w['Set'..field]=function(self,value) self[field]=copy(value) end
    end
    return w
end
FName=function(v) return v end;FText=function(v) return v end
StaticConstructObject=function(class,_,name) created=created+1;return widget('Created'..created..'.'..name,class) end
local function container(number,total)
    local c=widget('Container'..number,'container');c.total=total
    function c:Num() return self.total end
    function c:GetId() return {ID={A=number,B=0,C=0,D=0}} end
    return c
end
local function chest(name,native,total,foodBox)
    local screen=widget(name,'screen');screen.active=true
    function screen:IsActivated() return self.active end
    local view=widget(name..'.View','view');screen.WBP_IngameMenu_Chest=view
    view.WidgetTree={};view.TargetContainer=container(1,total);view['Display Slot Num Default']=-1
    screen.TargetContainerId=view.TargetContainer:GetId()
    local component=widget(name..'.Parameter','native');component.SlotNum=native
    local actor=widget(name..'.Actor','actor')
    -- A food box actor carries the food box component only, as in the game.
    function actor:K2_GetComponentsByClass(class)
        capacityReads=capacityReads+1
        if (class==foodClass)==(foodBox==true) then return {{get=function() return component end}} end
        return {}
    end
    local model=widget(name..'.Model',foodBox and foodModelClass or 'model')
    function model:GetActor() return actor end
    local param=widget(name..'.Param','param');param.MapObjectConcreteModel=model
    function screen:GetParam() return param end
    local overlay=widget(name..'.Overlay','/Script/UMG.Overlay')
    local grid=widget(name..'.Grid','grid');grid.isGrid=true
    overlay:AddChild(grid):SetPadding({Left=0,Top=-5,Right=0,Bottom=-20})
    view.WBP_PalItemScrollList=grid
    -- Native header: the title in a SizeBox on a canvas, beside the buttons.
    local header=widget(name..'.Header','/Script/UMG.CanvasPanel')
    local box=widget(name..'.TitleBox','/Script/UMG.SizeBox');header:AddChild(box)
    view.Text_TargetContainerName=widget(name..'.Title','text');box:AddChild(view.Text_TargetContainerName)
    view.Text_TargetContainerName.Font={Size=20,TypefaceFontName='Regular'}
    view.Text_TargetContainerName.desiredX=138 -- "Refined Metal Chest"
    view.Text_TargetContainerName.ShadowOffset={X=1,Y=1}
    view.Text_TargetContainerName.ShadowColorAndOpacity={R=0,G=0,B=0,A=1}
    return screen,view,overlay,grid,header
end
local screens,tracked,scans={},nil,0
local culture='en'
local texts=dofile(root..'src/texts.lua')
local guildSettings=widget('GameSettings','settings');guildSettings.GuildChestSlotNum=54
local nativeClass=widget('ChestParameters','class')
foodClass=widget('FoodBoxParameters','class')
foodModelClass=widget('FoodBoxModel','class')
local guildModelClass=widget('GuildChestModel','class')
local utility={GetGameSetting=function() return guildSettings end}
local screenClass=widget('ItemChestScreenClass','class')
local hooks={}
RegisterHook=function(path,fn) assert(not hooks[path],'hooked twice: '..path);hooks[path]=fn end
local function call(path,screen) hooks[path]({get=function() return screen end}) end
local queue={}
ExecuteInGameThreadWithDelay=function(_,fn) queue[#queue+1]=fn end
local function tick() local q=queue;queue={};for _,fn in ipairs(q) do fn() end end
local onServer=false
local config={}
local E={config=config,runtime={dedicatedServer=function() return onServer end},valid=function(o) return o and o:IsValid() end,texts=function() return texts.get(culture) end,
    log=function(s) logs[#logs+1]=s end,guard=function(_,fn) local ok,err=pcall(fn);if not ok then errors[#errors+1]=err end;return ok end,
    objects={find=function(s)
        if s=='/Script/Pal.PalMapObjectItemChestParameterComponent' then return nativeClass end
        if s=='/Script/Pal.PalMapObjectFoodBoxParameterComponent' then return foodClass end
        if s=='/Script/Pal.PalMapObjectPalFoodBoxModel' then return foodModelClass end
        if s=='/Script/Pal.PalMapObjectGuildChestModel' then return guildModelClass end
        if s=='/Script/Pal.Default__PalUtility' then return utility end
        if s=='/Game/Pal/Blueprint/UI/MapObject/ItemChest/WBP_ItemChest.WBP_ItemChest_C' then return screenClass end
        return s
    end,all=function(name) assert(name=='WBP_ItemChest_C');scans=scans+1;return screens end,
        tracked=function(name) assert(name=='WBP_ItemChest_C');return tracked end}}
local C=make(withUtil(E))
C.check();assert(scans==0,'frequent observer cannot start discovery')
do -- a dedicated server never loads the chest screen: its refresh looks no hook path up there
    local finds,find=0,E.objects.find
    E.objects.find=function(s) if s:find('WBP_ItemChest.WBP_ItemChest_C',1,true) then finds=finds+1 end;return find(s) end
    local fresh=make(withUtil(E))
    local held=screens;screens={}
    onServer=true;fresh.refresh();assert(finds==0,'a dedicated server looks up no chest screen path')
    local register=RegisterHook;RegisterHook=function() end
    onServer=nil;fresh.refresh();assert(finds>0,'before the world\'s clock exists the answer is unknown: the hook is still tried')
    RegisterHook=register;onServer=false;E.objects.find=find;screens=held;scans=0
end
-- Until the game announces the chest screen's class, the refresh looks it up at its first call and every 30 s after (a miss
-- is a full search each time): 120 refreshes a second apart make 4 lookups. The announcement installs the three hooks at once;
-- once they are in, the refresh looks nothing up. Without an announcement the 30 s look still installs them.
do
    local P='/Game/Pal/Blueprint/UI/MapObject/ItemChest/WBP_ItemChest.WBP_ItemChest_C'
    local events={'Setup','OnReadyItemContainer','OnClose'}
    local absent,finds,find=true,0,E.objects.find
    E.objects.find=function(s) if s==P then finds=finds+1;if absent then return nil end end;return find(s) end
    local held=screens;screens={}
    local register,regs=RegisterHook,{}
    RegisterHook=function(p) regs[p]=(regs[p] or 0)+1 end
    local announced=make(withUtil(E))
    for t=1,120 do announced.refresh(t) end
    assert(finds==4,'a class not yet announced: a look every 30 s only; looked up '..finds..' times')
    assert(next(regs)==nil,'nothing hooked before the class exists')
    absent=false;announced.announced()
    for _,e in ipairs(events) do assert(regs[P..':'..e]==1,'the announcement hooks '..e) end
    local hooked=finds
    for t=121,130 do announced.refresh(t) end
    assert(finds==hooked,'once the three hooks are in, the refresh looks nothing up')
    regs={};absent=true;finds=0
    local silent=make(withUtil(E))
    for t=1,40 do silent.refresh(t) end
    absent=false
    for t=41,60 do silent.refresh(t) end
    assert(next(regs)==nil and finds==2,'between two looks nothing is tried: '..finds)
    silent.refresh(61)
    for _,e in ipairs(events) do assert(regs[P..':'..e]==1,'the fallback look hooks '..e) end
    RegisterHook=register;E.objects.find=find;screens=held;scans=0
end
local screen,view,overlay,grid,header=chest('Chest',24,34)
screens={screen};C.refresh();tracked=screens
assert(#errors==0,table.concat(errors,';'))
assert(created==1 and #header.children==2,'one label joins the header canvas')
local label=header.children[2]
assert(label.text=='+10 slots' and label.Font.Size==15 and view.Text_TargetContainerName.Font.Size==20)
assert(label.Slot.Position.X==333 and label.Slot.Alignment.X==1 and label.Slot.Anchors.Minimum.Y==0.5 and label.Slot.AutoSize==true,
    'label ends before the native buttons, on the title line')
assert(grid:GetParent()==overlay and #overlay.children==1 and grid.Slot.Padding.Top==-5 and grid.Slot.Padding.Bottom==-20,
    'the item grid keeps its native parent and slot: the label does not push it')
for _=1,100 do C.check() end
assert(created==1 and writes==1 and scans==1,'stable open chest never repaints, rebuilds or globally scans')
assert(capacityReads==1,'native actor parameters are read once per opened container')
view.TargetContainer.total=39;C.check()
assert(label.text=='+15 slots','retained overflow uses actual slots, not a policy estimate')
culture='fr';C.check();assert(label.text=='+15 emplacements')
screen.active=false;C.check();assert(label.visibility==1)
local hiddenWrites=visibilityWrites
for _=1,100 do C.check() end
assert(visibilityWrites==hiddenWrites,'closed chest makes no further visibility writes')
screen.active=true;C.check();assert(label.visibility==4 and created==1,'reopen reuses the label')
-- New target with a still-old container must not show stale counts.
screen.TargetContainerId={ID={A=2,B=0,C=0,D=0}};C.check();assert(label.visibility==1)
view.TargetContainer=container(2,64);view.TargetContainer.bIsGuildChestContainer=true;C.check()
assert(label.text=='+10 emplacements' and label.visibility==4,'Guild Chest uses its native size once')
for i,value in ipairs({0,-1,1.5,math.huge,'54'}) do
    guildSettings.GuildChestSlotNum=value
    view.TargetContainer=container(10+i,64);view.TargetContainer.bIsGuildChestContainer=true
    screen.TargetContainerId=view.TargetContainer:GetId()
    C.check();assert(label.visibility==1)
end
guildSettings.GuildChestSlotNum=54;view.TargetContainer.total=54;C.check();assert(label.visibility==1,'no extra slots hides the annotation')
view.TargetContainer.total=53;C.check();assert(label.visibility==1,'incoherent shrink is not a negative bonus')
view.TargetContainer.total=64;C.check()
assert(label.visibility==4,'the label shows')
-- the player's switch (config.lua chestLabel, the Mod Settings tab): hidden at the next check, back when on
config.chestLabel=false;C.check();assert(label.visibility==1,'chestLabel off: hidden')
config.chestLabel=nil;C.check();assert(label.visibility==4,'chestLabel on again: shown')
local beforeDestroyed=writes
screen.alive=false;C.check();assert(label.visibility==1 and writes==beforeDestroyed,'destroyed screen is forgotten')
local failed,fview,fparent,fgrid,fheader=chest('Failed',10,20)
screens={failed};failAttach=true;C.refresh()
assert(#errors==1 and #fheader.children==1 and fgrid:GetParent()==fparent and fgrid.Slot.Padding.Top==-5,
    'attachment failure leaves the header and the grid as they were')
failAttach=false;C.refresh();assert(#fheader.children==2 and fheader.children[2].text=='+10 emplacements','later attempt can recover')
local orphan=chest('Orphan',10,20);orphan.WBP_IngameMenu_Chest.Text_TargetContainerName:GetParent():RemoveFromParent()
screens={orphan};C.refresh();assert(#errors==2 and errors[2]:find('Unexpected chest header',1,true),'an unknown header layout is reported, not guessed')
assert(view.TargetContainer.total==64,'presentation never changes capacity')
local refined=chest('Refined',40,50)
local native,bonus=C.values(refined)
assert(native==40 and bonus==10,'native Refined Metal Chest regression: UI default -1, parameter40, actual50')
local function logged(text) for _,line in ipairs(logs) do if line==text then return true end end end
assert(logged('chest capacity label: 24 + 10 slots (title 138, label 50)'),'the first label logs both measured widths')
-- A long translated name (Portuguese wall shelf, about 290 units) would run under the label.
local shelf,sview,_,_,sheader=chest('Shelf',10,19)
sview.Text_TargetContainerName.desiredX=290
screens={shelf};tracked=screens;C.refresh()
local slabel=sheader.children[2]
assert(slabel.visibility==1 and slabel.text=='+9 emplacements','a label that would touch the name stays hidden')
assert(logged('chest capacity label hidden: title 290 + label 83 wider than 317'))
local quietText,quietVisibility=writes,visibilityWrites
for _=1,100 do C.check() end
assert(writes==quietText and visibilityWrites==quietVisibility,'a hidden long-name label is not measured again while open')
-- Same count, other chest with a short name: measured again, while Hidden rather than Collapsed.
sview.TargetContainer=container(30,19);shelf.TargetContainerId=sview.TargetContainer:GetId()
sview.Text_TargetContainerName.desiredX=138;C.check()
assert(slabel.visibility==4 and logged('chest capacity label: 10 + 9 slots (title 138, label 83)'),
    'switching chests remeasures even when the count is unchanged')
-- Slate has not laid the title out yet: keep the approved label rather than lose it.
sview.TargetContainer=container(31,19);shelf.TargetContainerId=sview.TargetContainer:GetId()
sview.Text_TargetContainerName.desiredX=0;C.check()
assert(slabel.visibility==4 and logged('chest capacity label: 10 + 9 slots (width unmeasured)'))
-- Feed Box / Cold Food Box: native size from the food box component; label only when enlarged.
do
    culture='en'
    local box,bview,_,_,bheader=chest('Cold Food Box',30,48,true)
    screens={box};tracked=screens;C.refresh()
    assert(#errors==2,table.concat(errors,';'))
    local boxLabel=bheader.children[2]
    assert(boxLabel and boxLabel.text=='+18 slots' and boxLabel.visibility==4,'an enlarged food box shows its extra slots')
    assert(logged('chest capacity label: 30 + 18 slots (title 138, label 50)'))
    local native,bonus=C.values(box)
    assert(native==30 and bonus==18)
    bview.TargetContainer.total=30;C.check()
    assert(boxLabel.visibility==1,'a native food box has no label')
    local plain=chest('Feed Box',30,30,true)
    assert(C.values(plain)==nil,'a native food box has no extra slots to report')
    -- Neither component gives a positive integer: no label, no error.
    local broken,_,_,_,brokenHeader=chest('Broken Box',0,40,true)
    screens={broken};tracked=screens;C.refresh()
    assert(#errors==2 and #brokenHeader.children==1 and C.values(broken)==nil,'an unreadable native size shows nothing')
    local missing=chest('No Component Box',30,40,true)
    missing:GetParam().MapObjectConcreteModel:GetActor().K2_GetComponentsByClass=function() return {} end
    assert(C.values(missing)==nil,'an actor with neither component shows nothing')
    -- A food box actor that also carries a chest component: the box's type decides, as on the server.
    local both=chest('Both Box',30,48,true)
    local decoy=widget('Both Box.ChestParameter','native');decoy.SlotNum=20
    local real=widget('Both Box.FoodParameter','native');real.SlotNum=30
    both:GetParam().MapObjectConcreteModel:GetActor().K2_GetComponentsByClass=function(_,class)
        if class==nativeClass then return {{get=function() return decoy end}} end
        if class==foodClass then return {{get=function() return real end}} end
        return {}
    end
    local n2,b2=C.values(both)
    assert(n2==30 and b2==18,'a food box reads its own component even beside a chest component')
    -- A chest whose actor also carries a food box component keeps reading the chest component.
    local mixed=chest('Mixed Chest',24,34)
    local mdecoy=widget('Mixed Chest.FoodParameter','native');mdecoy.SlotNum=40
    local mreal=widget('Mixed Chest.ChestParameter','native');mreal.SlotNum=24
    mixed:GetParam().MapObjectConcreteModel:GetActor().K2_GetComponentsByClass=function(_,class)
        if class==foodClass then return {{get=function() return mdecoy end}} end
        if class==nativeClass then return {{get=function() return mreal end}} end
        return {}
    end
    local n3,b3=C.values(mixed)
    assert(n3==24 and b3==10,'a chest reads the chest component even beside a food box component')
    assert(bview.TargetContainer.total==30,'presentation never changes capacity')
end
-- Guild Chest on a client of a dedicated server: the container's guild flag is set where the
-- container is created and is not replicated, and the Guild Chest actor carries no chest
-- parameter component. The model of the open chest says what it is.
do
    culture='en'
    local before=#errors
    local guild,gview,_,_,gheader=chest('Guild Chest',54,64)
    local gmodel=guild:GetParam().MapObjectConcreteModel
    gmodel.class=guildModelClass
    gmodel:GetActor().K2_GetComponentsByClass=function() return {} end
    assert(gview.TargetContainer.bIsGuildChestContainer==nil,'the client never receives the guild flag')
    screens={guild};tracked=screens;C.refresh()
    assert(#errors==before,table.concat(errors,';'))
    local glabel=gheader.children[2]
    assert(glabel and glabel.text=='+10 slots' and glabel.visibility==4,
        'a client of a dedicated server sees the Guild Chest bonus')
    assert(logged('chest capacity label: 54 + 10 slots (title 138, label 50)'))
    local native,bonus=C.values(guild)
    assert(native==54 and bonus==10)
    gview.TargetContainer.total=54;C.check()
    assert(glabel.visibility==1,'a native Guild Chest has no label')
    -- The guild size is the game's setting, never a chest component the actor might carry.
    local decoy=chest('Guild Chest With Component',24,64)
    decoy:GetParam().MapObjectConcreteModel.class=guildModelClass
    local n2,b2=C.values(decoy)
    assert(n2==54 and b2==10,'the Guild Chest model reads the guild setting')
end
print('PASS: extra count before the native buttons, grid untouched, long names hidden, Guild Chest on host and client, late replication, overflow, no idle writes/scans, cleanup and failed attach')

-- The game's own opening draws the label in the same frame, before CommonUI activates the screen.
do
    culture='en'
    local before=#errors
    local P='/Game/Pal/Blueprint/UI/MapObject/ItemChest/WBP_ItemChest.WBP_ItemChest_C'
    C.installHooks();C.installHooks()
    assert(hooks[P..':Setup'] and hooks[P..':OnReadyItemContainer'] and hooks[P..':OnClose'] and not hooks[P..':Construct'],
        'Setup, its ready event and OnClose, once; not Construct')
    local opened,oview,_,_,oheader=chest('Opened',24,34)
    opened.active=false
    screens={opened};tracked=screens
    call(P..':Setup',opened)
    local olabel=oheader.children[2]
    assert(olabel and olabel.text=='+10 slots' and olabel.visibility==4,'drawn by the opening itself, not yet activated')
    local w=writes;call(P..':OnReadyItemContainer',opened);assert(writes==w,'the ready event after Setup repaints nothing')
    opened.active=true
    call(P..':OnClose',opened);assert(olabel.visibility==1,'closing hides it at once')
    -- The cached screen opens another chest: its Setup brings the new count.
    oview.TargetContainer=container(3,40);opened.TargetContainerId=oview.TargetContainer:GetId()
    call(P..':Setup',opened);assert(olabel.text=='+16 slots' and olabel.visibility==4,'the next chest, at once')
    assert(#queue==0,'a measured opening asks for nothing more')
    -- An opening before Slate lays the header out (a host's own chest): kept hidden, not drawn
    -- unmeasured over the name, and measured on the next frame.
    local early,eview,_,_,eheader=chest('Early',24,34)
    eview.Text_TargetContainerName.desiredX=0
    screens={early};tracked=screens
    call(P..':Setup',early)
    local elabel=eheader.children[2]
    assert(elabel.visibility==2 and #queue==1,'hidden until laid out, looked at again next frame')
    eview.Text_TargetContainerName.desiredX=138;tick()
    assert(elabel.visibility==4 and logs[#logs]=='chest capacity label: 24 + 10 slots (title 138, label 50)','measured and drawn on the next frame')
    -- Still not laid out on the next frame: drawn unmeasured as the look always did, said once, measured later.
    local late,lview,_,_,lheader=chest('Late',24,34)
    lview.Text_TargetContainerName.desiredX=0
    screens={late};tracked=screens
    call(P..':Setup',late);tick()
    local llabel=lheader.children[2]
    assert(llabel.visibility==4 and logged('chest capacity label: 24 + 10 slots (width unmeasured)'),'drawn unmeasured')
    local count=#logs;C.check();assert(#logs==count,'not said again while unmeasured')
    lview.Text_TargetContainerName.desiredX=138;C.check()
    assert(logs[#logs]=='chest capacity label: 24 + 10 slots (title 138, label 50)','measured on a later look')
    local w2=writes;C.check();assert(writes==w2 and #queue==0,'then idle')
    assert(#errors==before,table.concat(errors,';'))
end
print('PASS: chest label drawn by the screen\'s own Setup before activation, hidden on close, next chest at once, a host\'s unlaid header waits one frame')
