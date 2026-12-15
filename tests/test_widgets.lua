-- The shared hook registry (src/widgets.lua): one RegisterHook per path, one dispatcher over every function added.
local root=assert(arg[1],'pass mod root with trailing slash')
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local logs,registered,registerFails,found={}, {}, 0, {}
function RegisterHook(path,fn,extra)
    assert(extra==nil,'one callback only (a post-hook)')
    if registerFails>0 then registerFails=registerFails-1;error('not there yet',0) end
    registered[#registered+1]={path=path,fn=fn}
end
local E={root=root,valid=function(o) return o and o:IsValid() end,log=function(m) logs[#logs+1]=m end}
E.objects={find=function(path) return found[path] and {IsValid=function() return true end} or nil end}
local K=dofile(root..'src/widgets.lua')(withUtil(E))
assert(E.widgets==K and E.hook==K.hook,'the kit is on the env')
assert(dofile(root..'src/widgets.lua')(withUtil(E))==K,'loading it again gives the same kit')

local A,B='/Game/A.A_C:Event','/Game/B.B_C:Event'
local seen={}
local function first(...) seen[#seen+1]={'first',...} end
local function second(...) seen[#seen+1]={'second',...} end

-- a class not in memory: nothing is registered, the answer is no, and asking again later works
assert(K.hook(A,first)==false and #registered==0 and not K.hooked(A),'no class, no RegisterHook')
found[A]=true
assert(K.hook(A,first)==true and #registered==1 and K.hooked(A),'in memory: hooked')
-- a second module on the same path: no second registration, the same dispatcher calls both, in the order added
assert(K.hook(A,second)==true and #registered==1,'one RegisterHook per path')
assert(K.hook(A,first)==true and K.hook(A,second)==true and #registered==1,'a function is added once, by identity')
registered[1].fn('ctx',7)
assert(#seen==2 and seen[1][1]=='first' and seen[2][1]=='second','in the order added, once each')
assert(seen[1][2]=='ctx' and seen[1][3]==7 and seen[2][3]==7,'every function gets the event\'s arguments')

-- a function that fails is logged once and does not stop the next one
seen={}
local function broken() error('boom',0) end
found[B]=true
K.hook(B,broken);K.hook(B,second)
registered[2].fn('x');registered[2].fn('y')
assert(#seen==2 and seen[1][1]=='second','the next function still runs')
local n=0 for _,l in ipairs(logs) do if l:find('boom',1,true) then n=n+1 end end
assert(n==1,'the failure is logged once: '..n)

-- bounded tries (no class lookup): the same callback each time, then given up
local C='/Game/C.C_C:Event'
registerFails=2
local ok,err=K.hook(C,first,3)
assert(ok==false and err=='not there yet' and #registered==2,'first try fails')
assert(K.hook(C,first,3)==false)
assert(K.hook(C,first,3)==true and #registered==3 and K.hooked(C),'third try goes in')
local D='/Game/D.D_C:Event'
registerFails=100
for _=1,5 do K.hook(D,first,3) end
assert(registerFails==97,'three tries only, then none: '..registerFails)
registerFails=0
assert(K.hook(D,first,3)==false and not K.hooked(D),'given up stays given up')

-- a limit of 0 (a module that rides another's hook: src/lab_colors.lua): its function is added, no RegisterHook is tried; the
-- caller that does hook the path then runs it too
local Z='/Game/Z.Z_C:Event'
local before0=#registered
assert(K.hook(Z,first,0)==false and #registered==before0 and not K.hooked(Z),'limit 0: added, nothing tried')
assert(K.hook(Z,first,0)==false and #registered==before0,'and again')
assert(K.hook(Z,second,6)==true and #registered==before0+1,'another caller hooks the path: one RegisterHook')
local n0=#seen;registered[#registered].fn('tree')
assert(#seen==n0+2 and seen[n0+1][1]=='first' and seen[n0+2][1]=='second' and seen[n0+1][2]=='tree','the limit-0 function is called, first (added first)')

-- the class is known (its caller found it in memory): RegisterHook at once, and the function path is never looked up, so the
-- engine searches for it once (inside RegisterHook), not twice; the default mode above still looks it up first
do
    local looked,find={},E.objects.find
    E.objects.find=function(path) looked[path]=(looked[path] or 0)+1;return find(path) end
    local F,G='/Game/F.F_C:Event','/Game/G.G_C:Event'
    local before=#registered
    assert(K.hook(F,first,nil,true)==true and #registered==before+1 and registered[#registered].path==F and K.hooked(F),
        'a known class: hooked at once')
    assert(K.hook(F,second,nil,true)==true and #registered==before+1,'still one RegisterHook per path')
    assert(looked[F]==nil,'the function path is not looked up: '..tostring(looked[F]))
    -- a function the known class does not have: RegisterHook's error is answered, not raised, and a later call tries again
    registerFails=1
    local ok2,err2=K.hook(G,first,nil,true)
    assert(ok2==false and err2=='not there yet' and not K.hooked(G),'a failed registration says so')
    assert(K.hook(G,first,nil,true)==true and K.hooked(G) and looked[G]==nil,'the next call goes in, still without a lookup')
    -- the default mode: one lookup of the function path before its RegisterHook, as before
    local H='/Game/H.H_C:Event'
    assert(K.hook(H,first)==false and looked[H]==1,'default mode looks the path up')
    E.objects.find=find
end

-- the default mode, found but refused (Palworld 1.1, 15 Dec 2026: a Blueprint function found while its class still loads has no
-- code bound yet and RegisterHook refuses it, "UFunction::Func: 0x0"): answered, not raised, logged once, then in on a later call
do
    local M='/Game/M.M_C:OnSetup'
    found[M]=true
    local before,logged=#registered,#logs
    registerFails=2
    local ok3,err3=K.hook(M,first)
    assert(ok3==false and err3=='not there yet' and not K.hooked(M) and #registered==before,'a refusal is answered, not raised')
    assert(#logs==logged+1 and logs[#logs]:find(M,1,true) and logs[#logs]:find('not there yet',1,true),'and logged with its path and error')
    assert(K.hook(M,first)==false and #logs==logged+1,'a second refusal: no second line')
    assert(K.hook(M,first)==true and K.hooked(M) and #registered==before+1 and registered[#registered].path==M,'the next call goes in, once')
    assert(K.hook(M,second)==true and #registered==before+1,'and stays one RegisterHook for the path')
    -- a lasting refusal: 30 tries once found, then none, and one line saying so
    local N='/Game/N.N_C:OnSetup'
    found[N]=true
    logged=#logs
    registerFails=100
    for _=1,40 do assert(K.hook(N,first)==false) end
    assert(registerFails==70,'30 tries, then none: '..(100-registerFails))
    assert(#logs==logged+2 and logs[#logs]:find('given up',1,true) and logs[#logs]:find(N,1,true),'two lines: the first refusal, then given up')
    registerFails=0
    assert(K.hook(N,first)==false and not K.hooked(N),'given up stays given up')
end


-- The kept classes: loaded once, checked by full name before each use, loaded again when gone ----------------------------------
do
    local loads,assets={}, {}
    local function asset(name) return {alive=true,IsValid=function(self) return self.alive end,GetFullName=function() return name end} end
    function LoadAsset(path) loads[#loads+1]=path;return assets[path] end
    assert(K.have(K.SLIDER)==nil and K.load(K.SLIDER)==nil,'an asset that does not load is not kept')
    assets[K.SLIDER]=asset('SliderClass')
    local obj,name=K.load(K.SLIDER)
    assert(obj==assets[K.SLIDER] and name=='SliderClass' and K.have(K.SLIDER)==obj)
    local before=#loads
    K.load(K.SLIDER);assert(#loads==before,'a kept class is not loaded again')
    assets[K.SLIDER].alive=false
    assert(K.have(K.SLIDER)==nil,'a dead object is not handed out')
    assets[K.SLIDER]=asset('SliderClass2');K.load(K.SLIDER)
    assert(#loads==before+1 and K.have(K.SLIDER).GetFullName()=='SliderClass2','loaded again once gone')
    local same=asset('SliderClass2');assets[K.CELL]=same;K.loadControls()
    assert(K.have(K.CELL)==same,'loadControls keeps the slider and the cell')
    local renamed=assets[K.CELL];renamed.GetFullName=function() return 'someone else' end
    assert(K.have(K.CELL)==nil,'an object whose full name changed (freed and reused) is not handed out')
end

-- The builders on fake widgets ------------------------------------------------------------------------------------------------
do
    local made={}
    local function widget(kind)
        local w={kind=kind,calls={},children={},alive=true}
        function w:IsValid() return self.alive end
        setmetatable(w,{__index=function(t,k)
            if type(k)=='string' and k:match('^%u') then return function(self,...) self.calls[#self.calls+1]={k,...};return self end end
        end})
        made[#made+1]=w;return w
    end
    local names={}
    function FName(v) names[#names+1]=v;return v end
    function StaticConstructObject(class,_,name) local w=widget(class.kind);w.name=name;return w end
    local lib={Create=function(_,_,class) return widget(class.kind) end}
    E.objects={find=function(path)
        if path:find('WidgetBlueprintLibrary') then return lib end
        return {kind=path:match('[^.]+$')}
    end}
    local m=K.maker('GG_Test_')
    local S={screen={WidgetTree={},GetOwningPlayer=function() end}}
    local a,b=m.native(S,'Image'),m.native(S,'Image')
    assert(a.name~=b.name and a.name:find('^GG_Test_'..m.tag..'_Image_%d+$'),'names carry the prefix, this load\'s tag and a serial: '..a.name)
    assert(K.maker('GG_Test_').tag~=nil)
    local box=m.sized(S,a,240,42)
    local function has(w,name,v) for _,c in ipairs(w.calls) do if c[1]==name and (v==nil or c[2]==v) then return true end end end
    assert(has(box,'SetWidthOverride',240) and has(box,'SetHeightOverride',42) and has(box,'AddChild'),'a sized box')
    local bare=m.sized(S,a,nil,nil);assert(not has(bare,'SetWidthOverride'),'a missing size sets nothing')

    -- the cell: the game's work cell as a plain button
    assets=nil
    local cellClass={kind='Cell',alive=true,IsValid=function() return true end,GetFullName=function() return 'CellClass' end}
    function LoadAsset() return cellClass end
    K.loadControls()
    local cell=m.cell(S)
    assert(has(cell,'SetEnableClick',true) and cell.IsEnableCheckBox==false,'clickable, never ticked by a click')

    -- the selector: orange frame under a dark back, the label over it, the cell on top, the tick hidden
    local tick=widget('Tick');cell.PalCheckBox=tick
    local label=widget('Text')
    local sel,frame=m.selector(S,cell,label,44,36)
    assert(has(tick,'SetVisibility',K.Hidden),'the cell\'s own tick is hidden')
    assert(has(frame,'SetColorAndOpacity',K.ORANGE) and has(frame,'SetVisibility',K.Collapsed),'the frame waits collapsed in orange')
    assert(has(label,'SetVisibility',K.HitTestInvisible),'the label takes no clicks')
    assert(has(sel,'SetWidthOverride',44) and has(sel,'SetHeightOverride',36),'in a box of the asked size')

    -- the slider: the game's, on its range, narrowed by 220, its number in the given font, in a 240 x 42 box
    function LoadAsset(path) return path==K.SLIDER and {kind='Slider',alive=true,IsValid=function() return true end,GetFullName=function() return 'SliderClass3' end} or cellClass end
    assets={};K.have(K.SLIDER);K.load(K.SLIDER)
    lib.Create=function(_,_,class)
        local w=widget(class.kind)
        local function part(width) local p=widget('Part');p.Slot={IsValid=function() return true end,size={X=width,Y=10},GetSize=function(self) return self.size end,SetSize=function(self,v) self.size=v end};return p end
        w.Slider,w.ProgressBar=part(380),part(408);w.Slider.GetParent=function() return part(380) end
        w.BP_PalTextBlock_Value=widget('Text')
        return w
    end
    local font={}
    local w,wbox=m.slider(S,1,99,font)
    assert(has(w,'SetValueInt',1) and w.Slider.Slot.size.X==160 and w.ProgressBar.Slot.size.X==188,'its bar is narrowed by 220')
    assert(has(w.BP_PalTextBlock_Value,'SetFont') and has(wbox,'SetWidthOverride',240) and has(wbox,'SetHeightOverride',42))
end
print('PASS: the hook registry and the widget kit: one registration per path, kept classes, selector and slider builders')
