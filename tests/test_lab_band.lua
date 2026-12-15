local say=print -- the harness takes print over (the loader logs through it)
-- The lab's eighth label (src/lab_band.lua; PK, 2026-12-12: "it misses the Lv. 8"), through the real module on a fake of what the
-- 12 Dec probe saw in the test copy (runs/lv-hook.lua, runs/lv8-try.lua): the tree widget with its ResearchType and seven labels
-- in VerticalBox_Lv, each label's slot, the game's widget library, the engine's timers, hooks and new-object notices.
local root=arg[1] or './'
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local TREE='/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Research/WBP_Research_Tree.WBP_Research_Tree_C'
local HOOK=TREE..':TreeConstruct'
local LV='WBP_Research_TreeLv_C'

local logs,timers,hooks,notices,registerFails,registerCalls={}, {}, {}, {}, 0, 0
local function logged(text) local n=0 for _,l in ipairs(logs) do if l:find(text,1,true) then n=n+1 end end return n end
-- The engine's timer: run the queued callbacks in the order of their delays.
ExecuteInGameThreadWithDelay=function(ms,fn) timers[#timers+1]={ms=ms,fn=fn} end
local function runTimers()
    local ran=0
    while #timers>0 do
        local best=1
        for i,t in ipairs(timers) do if t.ms<timers[best].ms then best=i end end
        local t=table.remove(timers,best);t.fn();ran=ran+1
    end
    return ran
end
NotifyOnNewObject=function(path,fn) notices[path]=fn end
RegisterHook=function(path,pre,post)
    registerCalls=registerCalls+1
    if registerFails>0 then registerFails=registerFails-1;error('the function is not there yet: '..path,0) end
    -- UE4SS calls only the first function given for a Blueprint function (and it runs after the game's own): a second one is dead
    assert(type(pre)=='function' and post==nil,'one callback only')
    hooks[path]=pre
end

local counter=0
local function obj(t)
    counter=counter+1;t.alive=true;t.address=counter
    function t:IsValid() return self.alive end
    function t:GetFullName() return self.full end
    function t:GetFName() local s=self.name;return {ToString=function() return s end} end
    function t:HasAnyFlags(f) return self.flags and (self.flags&f)~=0 or false end
    function t:SetVisibility(v) self.visibility=v end
    function t:GetClass() return self.class end
    function t:GetParent() return self.parent end
    return t
end
local labelClass=obj{full='WidgetBlueprintGeneratedClass /Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Research/WBP_Research_TreeLv.'..LV}
local otherClass=obj{full='WidgetBlueprintGeneratedClass /Game/Pal/Other.WBP_Other_C'}
local function newLabel(slot)
    local l=obj{class=labelClass,full=LV..' /Engine/Transient.Lv_'..(counter+1),name='Lv_'..(counter+1),Slot=slot,levels={}}
    function l:SetLevelHeight(level,height,kind) self.levels[#self.levels+1]={level,height,kind} end
    -- the background tile, clear until the tree colours it (as the game's SetLevelHeight leaves it)
    l.Image_Base={ColorAndOpacity={R=0,G=0,B=0,A=0}}
    function l.Image_Base:SetColorAndOpacity(c) self.ColorAndOpacity=c end
    return l
end
local function newSlot(box,label)
    local s={Padding={Left=0,Top=0,Right=0,Bottom=0},Size={Value=1,SizeRule=1},HorizontalAlignment=2,VerticalAlignment=1,set={}}
    for _,k in ipairs({'Padding','Size','HorizontalAlignment','VerticalAlignment'}) do
        s['Set'..k]=function(self,v) self.set[k]=v end
    end
    return s
end
local function newBox()
    local box=obj{name='VerticalBox_Lv',full='VerticalBox /Engine/Transient.VerticalBox_Lv',children={}}
    function box:GetChildrenCount() return #self.children end
    function box:GetChildAt(i) return self.children[i+1] end
    function box:AddChildToVerticalBox(w) local s=newSlot();w.Slot=s;w.parent=self;self.children[#self.children+1]=w;self.added=(self.added or 0)+1;return s end
    return box
end
local number=0
local function newTree(kind)
    number=number+1
    local tree=obj{full='WBP_Research_Tree_C /Engine/Transient.WBP_Research_Tree_C_'..number,name='WBP_Research_Tree_C_'..number,ResearchType=kind}
    local box=newBox();tree.box=box
    for i=1,7 do
        local l=newLabel();box:AddChildToVerticalBox(l)
        l.Slot.Padding={Left=i,Top=2,Right=3,Bottom=4}
        -- the game's gold, stronger at each level (Lv.6 111/255, Lv.7 127/255, read in game on 12 Dec)
        l.Image_Base.ColorAndOpacity={R=1,G=0.86,B=0.2,A=({31,46,61,77,92,111,127})[i]/255}
        tree['WBP_Research_TreeLv_'..i]=l
    end
    function tree:get() return self end
    function tree:GetOwningPlayer() return self.owner end
    return tree
end
local libCalls={}
local controller=obj{full='PalPlayerController /Engine/Transient.PC',name='PC'}
FindFirstOf=function(name) assert(name=='PalPlayerController','only the player controller is asked for');return controller end
local library=obj{full='WidgetBlueprintLibrary /Script/UMG.Default__WidgetBlueprintLibrary',name='Default__WidgetBlueprintLibrary'}
function library:Create(owner,class,player) libCalls[#libCalls+1]={owner,class,player};return newLabel() end

local config={}
local dedicatedAnswer=false
local E={config=config,valid=function(o) return o and o:IsValid() end,
    log=function(m) logs[#logs+1]=m end,
    runtime={dedicatedServer=function() return dedicatedAnswer end},
    objects={find=function(path) assert(path=='/Script/UMG.Default__WidgetBlueprintLibrary','no /Game path is looked up: '..path);return library end}}
E.guard=function(label,fn)
    local ok,err=pcall(fn)
    if not ok then
        E.said=E.said or {}
        local key=label..': '..tostring(err)
        if not E.said[key] then E.said[key]=true;E.log(key) end
    end
    return ok,err
end
local function fresh()
    logs,timers,hooks,notices={}, {}, {}, {}
    registerFails,registerCalls,libCalls,E.said=0,0,{},nil
    config.baseColors=nil;config.resetToVanilla=false
    dedicatedAnswer=false
    E.root,E.widgets=root,nil   -- a new registry for each run: its tries count
    return dofile(root..'src/lab_band.lua')(withUtil(E))
end
-- The game builds a tree (the class announces its first object), the hook goes in, then the game runs TreeConstruct.
local function arrive(tree) notices[TREE](tree);runTimers() end
local function construct(tree) assert(hooks[HOOK],'the hook is in');hooks[HOOK](tree);return runTimers() end

-- 1. The hook goes in from a timer, a few tries, then is given up with one log -------------------------------------------------
do
    local M=fresh();M.install()
    assert(notices[TREE] and registerCalls==0,'nothing is hooked at load: the class may not exist yet')
    registerFails=100
    local tree=newTree(10)
    notices[TREE](tree);notices[TREE](newTree(11))   -- a second tree in the meantime does not start a second run of tries
    assert(registerCalls==0 and #timers==1,'the first try waits for a timer, never inside the notice')
    runTimers()
    assert(registerCalls==6,'six tries, got '..registerCalls)
    assert(logged('given up after 6 tries')==1 and #logs==1,'one log for giving up')
    notices[TREE](newTree(10));runTimers()
    assert(registerCalls==6 and #timers==0,'after giving up it does not try again')
    say('PASS: the hook goes in from a timer, six tries at most, then given up with one log')
end

-- 2. First TreeConstruct: one label, level 7, height 1, the tree's type, Lv.7's slot -------------------------------------------
do
    local M=fresh();M.install()
    local tree=newTree(10)
    arrive(tree)    -- the tree that announced the class is done at once (its TreeConstruct ran before the hook was in)
    assert(hooks[HOOK] and logged('is in')==1,'the hook is in')
    local box=tree.box
    assert(#box.children==8 and box.added==8,'the tree has the eighth label')
    local band=box.children[8]
    assert(#libCalls==1 and libCalls[1][1]==tree and libCalls[1][2]==labelClass and libCalls[1][3]==controller,'made by the library, owned by the tree, of the Lv.7 class')
    -- The tree's own player is the owner when it has one, not whichever controller FindFirstOf meets first (a guest's, on a host).
    local mine=obj{full='PalPlayerController /Engine/Transient.PC_mine',name='PC_mine'}
    local owned=newTree(10);owned.owner=mine;construct(owned)
    assert(libCalls[#libCalls][3]==mine,'the label is owned by the tree\'s own player')
    libCalls[#libCalls]=nil
    assert(#band.levels==1 and band.levels[1][1]==7 and band.levels[1][2]==1 and band.levels[1][3]==10,'level 7, one row, the tree\'s type')
    local lv7=tree.WBP_Research_TreeLv_7
    assert(band.Slot.set.Padding==lv7.Slot.Padding and band.Slot.set.Size==lv7.Slot.Size,'padding and size copied from Lv.7')
    assert(band.Slot.set.HorizontalAlignment==2 and band.Slot.set.VerticalAlignment==1,'alignments copied from Lv.7')
    assert(band.visibility==4,'shown while the colours are in the lab')
    local bg=band.Image_Base.ColorAndOpacity
    assert(bg.R==1 and bg.G==0.86 and bg.B==0.2 and math.abs(bg.A-143/255)<1e-9,'the background: Lv.7\'s gold, one step stronger')
    -- a mod that recolours the seven first (Palished) is followed on the next run
    tree.WBP_Research_TreeLv_6.Image_Base.ColorAndOpacity={R=0.3,G=0.5,B=1,A=0.4}
    tree.WBP_Research_TreeLv_7.Image_Base.ColorAndOpacity={R=0.3,G=0.5,B=1,A=0.5}
    construct(tree);bg=band.Image_Base.ColorAndOpacity
    assert(bg.R==0.3 and bg.B==1 and math.abs(bg.A-0.6)<1e-9,'the background follows Lv.7\'s colour and step')
    band.levels[#band.levels]=nil
    -- The game's own TreeConstruct on the same tree for another category: no second label, the icon follows the type.
    tree.ResearchType=11
    construct(tree)
    assert(#box.children==8 and box.added==8 and #libCalls==1,'no second label')
    assert(#band.levels==2 and band.levels[2][1]==7 and band.levels[2][2]==1 and band.levels[2][3]==11,'set again for the new type')
    construct(tree);assert(#box.children==8,'still one on a third run')
    -- Another tree widget (the lab opened again) gets its own.
    local other=newTree(12);construct(other)
    assert(#other.box.children==8 and other.box.children[8].levels[1][3]==12 and #libCalls==2,'a new tree widget gets its own label')
    assert(logged('lab band')==1,'nothing but the hook line was said')
    say('PASS: the first TreeConstruct adds one label (level 7, height 1, the tree\'s type, Lv.7\'s slot); a second one adds none and updates the type')
end

-- 3. A dead tree, a tree renamed under the same address, and a tree that is not one --------------------------------------------
do
    local M=fresh();M.install();arrive(newTree(10));assert(#libCalls==1)
    local tree=newTree(10)
    hooks[HOOK](tree);tree.alive=false;runTimers()
    assert(#tree.box.children==7 and #libCalls==1,'a tree that died before the delay is left alone')
    local moved=newTree(10)
    hooks[HOOK](moved);moved.full='WBP_Research_Tree_C /Engine/Transient.WBP_Research_Tree_C_other';runTimers()
    assert(#moved.box.children==7 and #libCalls==1,'a handle that now reads another object is left alone')
    local lost=newTree(10)
    hooks[HOOK](lost);lost.WBP_Research_TreeLv_7.alive=false;runTimers()
    assert(#lost.box.children==7 and #libCalls==1 and logged('the tree has no Lv.7 label')==1,'a tree without its Lv.7 is said once, nothing made')
    hooks[HOOK](lost);runTimers();assert(logged('the tree has no Lv.7 label')==1,'the same failure is not said again')
    local wrong=newTree(10);wrong.box.children[7].parent=obj{name='Other',full='Other /x'}
    hooks[HOOK](wrong);runTimers();assert(#wrong.box.children==7 and logged('is not in VerticalBox_Lv')==1,'Lv.7 elsewhere than VerticalBox_Lv: not touched')
    local busy=newTree(10);local stranger=obj{class=otherClass,full='WBP_Other_C /x',name='S'};busy.box:AddChildToVerticalBox(stranger)
    hooks[HOOK](busy);runTimers()
    assert(#busy.box.children==8 and busy.box.children[8]==stranger and logged('is not a level label')==1,'an eighth child that is not a level label is left as it is')
    say('PASS: a dead or changed tree does nothing; a tree of another shape is said once and left alone')
end

-- 4. Colours off ---------------------------------------------------------------------------------------------------------------
do
    local M=fresh();M.install()
    local tree=newTree(10);arrive(tree)
    local band=tree.box.children[8];assert(band.visibility==4)
    config.baseColors=false;construct(tree)
    assert(band.visibility==1 and #tree.box.children==8,'colours off: the label is collapsed, still the only one')
    -- resetToVanilla leaves the colour rows in the lab (main.lua gates them on baseColors and the lock only), so the label stays with them
    config.baseColors=nil;config.resetToVanilla=true;construct(tree)
    assert(band.visibility==4,'reset to vanilla: the rows are still there, so the label is too')
    config.resetToVanilla=false;construct(tree)
    assert(band.visibility==4 and #tree.box.children==8,'colours on again: shown again')
    local off=newTree(10);config.baseColors=false;construct(off)
    assert(#off.box.children==7 and #libCalls==1,'colours off from the start: no label is made')
    -- the label follows the ROWS (E.colors.rowsIn), never the world's "Base colours" switch: main.lua adds the rows by config.lua's
    -- baseColors (and the lock) and takes them out only for a world whose Colour research is Off, so a world with Base colours Off
    -- still lists the research and keeps its label beside it (section 8: and a guild lab that lists a colour)
    config.baseColors=nil
    local rows,world=true,true
    E.colors={rowsIn=function() return rows end}
    E.worldOn=function(key) assert(key=='baseColors');return world end
    construct(tree);assert(band.visibility==4,'rows in: shown')
    world=false;construct(tree);assert(band.visibility==4 and #tree.box.children==8,'the world says Off but the rows are in the lab: the label stays with them')
    rows=false;construct(tree);assert(band.visibility==1 and #tree.box.children==8,'no rows: collapsed, whatever the world or config.lua says')
    world=true;config.baseColors=true;construct(tree);assert(band.visibility==1,'the world says on but no rows are in: collapsed')
    rows=true;world=false;config.baseColors=false;construct(tree);assert(band.visibility==4,'rows in: shown, config.lua or the world notwithstanding')
    local fresh8=newTree(10);rows=false;world=true;construct(fresh8)
    assert(#fresh8.box.children==7,'no rows and no label made, the world saying on')
    E.colors=nil;E.worldOn=nil;config.baseColors=nil
    say('PASS: colours off collapse the label (never a second one); with them off from the start none is made; the label follows the rows, not the world\'s switch')
end

-- 5. A dedicated server registers nothing; the class default object is ignored --------------------------------------------------
do
    local M=fresh();M.install()
    dedicatedAnswer=true
    notices[TREE](newTree(10));runTimers()
    assert(registerCalls==0 and not hooks[HOOK] and #logs==0,'a dedicated server hooks nothing')
    dedicatedAnswer=false
    local cdo=newTree(10);cdo.full='WBP_Research_Tree_C /Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Research/WBP_Research_Tree.Default__WBP_Research_Tree_C'
    cdo.WBP_Research_TreeLv_7=nil;cdo.box=nil
    notices[TREE](cdo);runTimers()
    assert(registerCalls==0,'the class default object starts nothing')
    local flagged=newTree(10);flagged.flags=0x10
    notices[TREE](flagged);runTimers()
    assert(registerCalls==0 and #flagged.box.children==7,'an object flagged as a default object starts nothing')
    arrive(newTree(10));assert(registerCalls==1 and hooks[HOOK],'a real tree does')
    hooks[HOOK](cdo);hooks[HOOK](flagged);runTimers()
    assert(#libCalls==1 and #flagged.box.children==7 and #logs==1,'the hook ignores the default object as well, with nothing said')
    say('PASS: a dedicated server registers nothing; the class default object is never touched')
end

-- 6. A failure is said once, the screen goes on -------------------------------------------------------------------------------
do
    local M=fresh();M.install();arrive(newTree(10))
    function library:Create() error('no widget',0) end
    local tree=newTree(10)
    for _=1,3 do hooks[HOOK](tree);runTimers() end
    assert(logged('lab band: no widget')==1 and #tree.box.children==7,'a failing step is said once')
    library.Create=nil
    function library:Create(owner,class,player) libCalls[#libCalls+1]={owner,class,player};return newLabel() end
    local slotTree=newTree(10)
    local lv7=slotTree.WBP_Research_TreeLv_7;lv7.Slot.Padding=nil
    local made=slotTree.box
    function made:AddChildToVerticalBox(w) local s=newSlot();s.SetPadding=function() error('no padding',0) end;w.Slot=s;w.parent=self;self.children[#self.children+1]=w;return s end
    hooks[HOOK](slotTree);runTimers()
    local band=made.children[8]
    assert(band and band.Slot.set.Size and band.Slot.set.VerticalAlignment and #band.levels==1 and band.visibility==4 and logged('no padding')==1,'a slot copy that fails does not stop the others or the label')
    say('PASS: a failing step is logged once and the rest goes on')
end

-- 7. The lab screen the game makes in advance at world load has no labels yet: left to the hook, no error line --------------
do
    local M=fresh();M.install()
    local early=newTree(10)
    for i=1,7 do early['WBP_Research_TreeLv_'..i]=nil end;early.box.children={}
    arrive(early)
    assert(hooks[HOOK] and logged('is in')==1 and #logs==1,'the hook is in and nothing else is said: '..table.concat(logs,' | '))
    assert(#early.box.children==0,'nothing is added to a screen without its labels')
    local later=newTree(11);construct(later)
    assert(#later.box.children==8,'the next tree the game builds gets its label')
    say('PASS: a lab screen made in advance, without labels, is left to the hook with no error line')
end

-- 8. The label needs the colour nodes too (PK, 13 Dec: the lock can be Off in World Settings, which takes the researches out of the lab) --
-- A guest keeps its own rows (config.lua) while its server may have the lock Off: its guild's lab then lists no GG_Color_ entry, and an
-- Lv.8 label over an empty band would look broken. Read from PalGuildLab's ResearchRepInfoArray, in M.apply (a timer, never the hook).
do
    local function lab(ids)
        local items={}
        for i,id in ipairs(ids) do items[i]={get=function() return {ResearchId={ToString=function() return id end}} end} end
        local l=obj{full='PalGuildLab /Engine/Transient.Lab_'..(counter+1),name='Lab'}
        l.ResearchRepInfoArray={Items={ForEach=function(_,fn) for i,item in ipairs(items) do fn(i,item) end end}}
        return l
    end
    local vanilla={'Handcraft1_1','Handcraft1_2','EmitFlame1_6'}
    local withColours={'Handcraft1_1','GG_Color_Red','GG_Color_Blue'}
    local labs={}
    local asked=0
    E.objects.all=function(name) assert(name=='PalGuildLab','only the guild labs are asked for');asked=asked+1;return labs end
    E.colors={rowsIn=function() return true end}
    local M=fresh();M.install()
    local tree=newTree(10);arrive(tree)
    local band=tree.box.children[8]
    -- the labs read, none lists a colour (the server has the lock Off): the rows are in this table but the label is collapsed
    labs={lab(vanilla)};construct(tree)
    assert(band.visibility==1 and #tree.box.children==8,'rows in, no guild lab lists a colour: collapsed')
    local nodes=newTree(11);construct(nodes)
    assert(#nodes.box.children==7,'and no label is made for a tree that would stand empty')
    -- one lab lists a colour entry: shown (any guild's lab counts)
    labs={lab(vanilla),lab(withColours)};construct(tree)
    assert(band.visibility==4,'a guild lab lists a GG_Color_ entry: shown')
    construct(nodes);assert(#nodes.box.children==8 and nodes.box.children[8].visibility==4,'a tree made now gets its label')
    -- the rows are not in this machine's table: collapsed whatever the lab lists
    E.colors.rowsIn=function() return false end
    construct(tree);assert(band.visibility==1,'no rows in this table: collapsed, the lab listing a colour notwithstanding')
    E.colors.rowsIn=function() return true end
    -- no PalGuildLab can be read: the rows alone decide, as before
    labs={};construct(tree);assert(band.visibility==4,'no guild lab at all: the rows alone (in): shown')
    local empty=lab({});labs={empty};construct(tree);assert(band.visibility==4,'a lab whose list is not filled yet counts as unreadable')
    local broken=lab(withColours);broken.ResearchRepInfoArray=nil;labs={broken};construct(tree);assert(band.visibility==4,'a lab that cannot be read is skipped: the rows decide')
    local dead=lab(vanilla);dead.alive=false;labs={dead};construct(tree);assert(band.visibility==4,'a dead lab handle is skipped')
    labs={broken,lab(vanilla)};construct(tree);assert(band.visibility==1,'one unreadable lab beside one that reads and lists none: collapsed')
    E.objects.all=function() error('no search here',0) end
    construct(tree);assert(band.visibility==4,'the search itself failing: the rows alone decide')
    E.objects.all=nil;construct(tree);assert(band.visibility==4,'no search at all: the rows alone decide (as in the sections above)')
    -- the labs are read from the timer after TreeConstruct, never inside the hook
    E.objects.all=function() asked=asked+1;return {lab(vanilla)} end
    asked=0;hooks[HOOK](newTree(10));assert(asked==0,'nothing is read inside the hook');runTimers()
    assert(asked>=1,'read from the timer')
    E.objects.all=nil;E.colors=nil
    say('PASS: the Lv.8 label needs the rows AND a guild lab that lists a colour; with no lab readable the rows alone decide')
end

-- 9. The lab colours are told once the label is set (src/lab_colors.lua paints it in that same call) -----------------------------
do
    local M=fresh();M.install()
    assert(M.onApplied,'the listener is offered');M.onApplied(nil)
    local told,seenAt={}, {}
    M.onApplied(function(tree) told[#told+1]=tree;local b=tree.box.children[8];seenAt[#seenAt+1]=b and {visible=b.visibility,levels=#b.levels} end)
    local tree=newTree(10);arrive(tree)
    assert(#told==1 and told[1]==tree,'told for the tree that announced the class, from the direct path')
    assert(seenAt[1] and seenAt[1].visible==4 and seenAt[1].levels==1,'told after the label is set and shown')
    construct(tree);assert(#told==2 and told[2]==tree and seenAt[2].levels==2,'told after each apply of the timer too')
    -- colours off, no label made: told all the same (the lab colours give the game's look back)
    local off=newTree(10);config.baseColors=false;construct(off)
    assert(#off.box.children==7 and #told==3 and told[3]==off,'told when no label is made')
    config.baseColors=nil
    -- never for a tree that went stale, changed or has no labels
    local n=#told
    local dead=newTree(10);hooks[HOOK](dead);dead.alive=false;runTimers()
    local moved=newTree(10);hooks[HOOK](moved);moved.full='WBP_Research_Tree_C /Engine/Transient.WBP_Research_Tree_C_other';runTimers()
    local lost=newTree(10);hooks[HOOK](lost);lost.WBP_Research_TreeLv_7.alive=false;runTimers()
    assert(#told==n,'not told for a dead, renamed or labelless tree')
    -- a listener that fails does not stop the screen
    M.onApplied(function() error('boom',0) end);construct(tree)
    assert(logged('lab colours after the eighth label: boom')==1 and #tree.box.children==8,'a failing listener is said once')
    -- no listener: nothing changes
    M.onApplied(nil);construct(tree);assert(#tree.box.children==8)
    say('PASS: the lab colours are told once per apply, after the label is set, also with none made; never for a stale tree')
end
