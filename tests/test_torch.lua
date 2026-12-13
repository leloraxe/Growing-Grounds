-- The torch burn-time bonus on a fake game: no save, no game files.
local root=assert(arg[1],'pass mod root with trailing slash')
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local Range=dofile(root..'src/range.lua')
local errors,logs,calls={}, {}, {base=0}
local serial=0
local function obj(name,t)
    serial=serial+1;t=t or {};t.alive=true;t.name=name..serial
    function t:IsValid()return self.alive end
    function t:GetFullName()return self.name end
    function t:IsAvailable()return self.available~=false end
    return t
end
local function base(level,extra)
    local b=obj('base',{level=level,authority=true})
    function b:GetLevel()return self.level end
    for k,v in pairs(extra or {}) do b[k]=v end
    return b
end
-- A torch model with its actor's TorchParameter (native) and the model's own field.
local function torch(owner,native,lit)
    local component=obj('component',{IgnitionMinutes=native})
    local actor=obj('actor',{TorchParameter=component})
    local switch={state=lit and 0 or 1}
    function switch:GetSwitchState()return self.state end
    local model=obj('torch',{owner=owner,IgnitionMinutes=native,authority=true,
        ExtinctionDateTime={Ticks=lit and 279339160000000 or 0},switch=switch})
    function model:GetBaseCampModelBelongTo()calls.base=calls.base+1;return self.owner end
    function model:GetActor()return actor end
    function model:GetSwitchModule()return self.switch end
    return model,component
end
local classes={['/Script/Pal.PalMapObjectTorchModel']=obj('torchclass')}
local lists={}
local hooks={}
RegisterHook=function(path,fn)hooks[path]=fn end
local E={range=Range,config={resetToVanilla=false}}
E.valid=function(o)return o and o:IsValid()end
E.guard=function(_,fn)local ok,err=pcall(fn);if not ok then errors[#errors+1]=err end;return ok end
E.log=function(m)logs[#logs+1]=m end
local cap=350
E.runtime={isAuthority=function(b)return b.authority~=false end,levels=function()return 35 end,
    policy=function()return {maxTorchBonusPercent=cap} end}
E.objects={find=function(path)return classes[path] end,all=function(name)return lists[name] or {} end}
local function new()return dofile(root..'src/torch.lua')(withUtil(E))end
local T=new()
local IGN='/Script/Pal.PalMapObjectTorchModel:RequestTriggerIgnition_ToServer'
local BOOT='/Script/Pal.PalMapObjectTorchModel:OnWorkBootUp_ServerInternal'
assert(hooks[IGN] and hooks[BOOT],'both ignition paths are hooked')
local function fire(path,model)hooks[path]({get=function()return model end})end
local function set(...)lists.PalMapObjectTorchModel={...}
    local bases={}
    for _,m in ipairs({...}) do if m.owner then bases[m.owner]=true end end
    lists.PalBaseCampModel={}
    for b in pairs(bases) do lists.PalBaseCampModel[#lists.PalBaseCampModel+1]=b end
end

-- Level 34 of 35 at the default cap: +340%, so 240 minutes become 1056.
local b34,b1=base(34),base(1)
local a=torch(b34,240)
local c=torch(b1,240)
local outside=torch(nil,240)
local temp=torch(base(10,{bTemporary=true}),240)
local gone=torch(base(10,{available=false}),240)
set(a,c,outside,temp,gone)
T.refresh()
assert(#errors==0,table.concat(errors,'\n'))
assert(a.IgnitionMinutes==1056,'level 34: +340%')
assert(c.IgnitionMinutes==264,'level 1: +10%')
assert(Range.torchBonus(1,350,35)==10)
assert(outside.IgnitionMinutes==240 and temp.IgnitionMinutes==240 and gone.IgnitionMinutes==240,
    'torches outside a valid, available, non-temporary base keep native burn time')
assert(a.ExtinctionDateTime.Ticks==0,'an unlit torch has no deadline to move')

-- A level-up recomputes from the native value, never from the written one.
b34.level=35;T.refresh()
assert(a.IgnitionMinutes==1080,'last level: x4.5')
b34.level=34;T.refresh();assert(a.IgnitionMinutes==1056,'a level change is followed, never compounded')

-- The proved path: the pre-hook writes the burn time the game is about to use,
-- even if the sweep has not run since the level changed.
b34.level=35;a.IgnitionMinutes=240;fire(IGN,a);assert(a.IgnitionMinutes==1080,'pre-hook on a player ignition')
a.IgnitionMinutes=240;fire(BOOT,a);assert(a.IgnitionMinutes==1080,'pre-hook on a Pal ignition')
fire(IGN,a);assert(a.IgnitionMinutes==1080,'idempotent: a second ignition does not compound')
b34.level=34;fire(IGN,a);assert(a.IgnitionMinutes==1056,'the hook follows the level as it is now')
fire(IGN,outside);assert(outside.IgnitionMinutes==240,'the hook leaves a torch outside a base native')
assert(#errors==0,table.concat(errors,'\n'))

-- No steady scans: an unchanged world touches nothing.
local before,written=calls.base,#logs
for _=1,5 do T.refresh() end
assert(calls.base==before,'a stable refresh does not walk the torches again')
assert(#logs==written,'a stable refresh logs nothing')
-- A new torch, a new level or a new cap is a change.
local fresh=torch(b34,240);set(a,c,outside,temp,gone,fresh);T.refresh()
assert(fresh.IgnitionMinutes==1056,'a new torch is picked up')

-- A client never writes.
local clientBase=base(34,{authority=false})
local d=torch(clientBase,240);d.authority=false
set(d);T=new();T.refresh();assert(d.IgnitionMinutes==240,'only the server changes burn time')
fire(IGN,d)
assert(d.IgnitionMinutes==240,'the hook never writes on a client')

-- A torch that leaves its base goes back to native; the hook then keeps it native.
T=new();set(a);a.IgnitionMinutes=240;a.owner=b34;T.refresh();assert(a.IgnitionMinutes==1056)
a.owner=nil;set(a);T.refresh();assert(a.IgnitionMinutes==240,'a torch outside every base gets native burn time back')
a.owner=b34;set(a);T.refresh();assert(a.IgnitionMinutes==1056)

-- Cap 0 switches the bonus off and gives native time back; reset does too.
cap=0;T.refresh();assert(a.IgnitionMinutes==240,'cap 0 = native')
fire(IGN,a);assert(a.IgnitionMinutes==240)
cap=350;T.refresh();assert(a.IgnitionMinutes==1056)
E.config.resetToVanilla=true;T.refresh();assert(a.IgnitionMinutes==240,'resetToVanilla = native')
E.config.resetToVanilla=false;T.refresh();assert(a.IgnitionMinutes==1056)

-- Native comes from the actor's component, which is never written.
local e,component=torch(b34,240);set(e);T=new();T.refresh()
assert(component.IgnitionMinutes==240 and e.IgnitionMinutes==1056,'the component is read, never written')
e.IgnitionMinutes=7777;b34.level=35;T.refresh();assert(e.IgnitionMinutes==1080,'native is not read back from the model')
b34.level=34

-- A save-load: a torch lit with a native deadline is extended once, to the bonus time.
local lit=torch(b34,240,true);set(lit);T=new()
local deadline=lit.ExtinctionDateTime.Ticks
T.refresh()
assert(lit.ExtinctionDateTime.Ticks==deadline+(1056-240)*600000000,'a loaded lit torch gets the extra minutes in ticks')
b34.level=35;T.refresh()
assert(lit.ExtinctionDateTime.Ticks==deadline+(1056-240)*600000000,'the extension is applied once per torch')
b34.level=34
-- Not for an unlit torch, one lit through the hook, cap 0, or outside a base.
local unlit=torch(b34,240);local hooked=torch(b34,240,true);local bare=torch(nil,240,true)
set(unlit,hooked,bare);T=new()
fire(IGN,hooked);local hookedTicks=hooked.ExtinctionDateTime.Ticks
T.refresh()
-- The game lights it later; the level change makes the next sweep run carry again.
unlit.switch.state=0;unlit.ExtinctionDateTime.Ticks=5;b34.level=35;T.refresh()
assert(unlit.ExtinctionDateTime.Ticks==5,'a torch seen unlit is lit later by the game, not by a load')
assert(hooked.ExtinctionDateTime.Ticks==hookedTicks,'a torch lit through the hook is not extended again')
assert(bare.ExtinctionDateTime.Ticks==279339160000000,'no extension outside a base')
b34.level=34
cap=0;local zero=torch(b34,240,true);set(zero);T=new();T.refresh()
assert(zero.ExtinctionDateTime.Ticks==279339160000000,'cap 0 leaves a lit torch alone');cap=350

-- A start level: nothing up to it, then an even climb; start 1 is the rule above, level by level.
do
    local start
    E.runtime.policy=function() return {maxTorchBonusPercent=cap,torchStartLevel=start} end
    for _,case in ipairs({{1,1},{1,35},{5,5},{5,6},{5,20},{5,35},{34,34},{34,35}}) do
        start=case[1]
        local lit=base(case[2]);local one=torch(lit,240)
        set(one);T=new();T.refresh()
        assert(one.IgnitionMinutes==math.floor(240*(100+Range.torchBonus(case[2],350,35,case[1]))/100+0.5),'torch start '..case[1]..' level '..case[2])
    end
    start=5
    local early,late=base(5),base(6)
    local x,y=torch(early,240),torch(late,240)
    set(x,y);T=new();T.refresh()
    assert(x.IgnitionMinutes==240 and y.IgnitionMinutes==269,'no bonus at the start level itself, the first one after it')
    E.runtime.policy=function()return {maxTorchBonusPercent=cap} end
end

-- A write that does not stick is reported, not trusted.
local stuck=torch(b34,240)
setmetatable(stuck,{__index=function(_,k)if k=='IgnitionMinutes' then return 240 end end,__newindex=function(t,k,v)
    if k~='IgnitionMinutes' then rawset(t,k,v) end end})
stuck.IgnitionMinutes=nil
set(stuck);T=new();errors={};T.refresh()
assert(#errors==1 and errors[1]:find('did not stick',1,true),'a lost write is an error')

-- No torch class in this build: native burn time, one line in the log.
errors={};logs={}
classes['/Script/Pal.PalMapObjectTorchModel']=nil
set(a);T=new()
T.refresh();T.refresh()
assert(#errors==0 and #logs==1 and logs[1]:find('not found',1,true))
print('torch ok')
