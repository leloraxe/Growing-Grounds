-- The EXP bonus of base Pals on a fake game: no save, no game files.
local root=assert(arg[1],'pass mod root with trailing slash')
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local Range=dofile(root..'src/range.lua')
local errors,logs={},{}
local serial=0
local function obj(name,t)
    serial=serial+1;t=t or {};t.alive=true;t.name=name..serial
    function t:IsValid()return self.alive end
    function t:GetFullName()return self.name end
    return t
end
-- A Pal's individual parameter: SaveParameter.Exp is the stored total, GetExp reads it.
local function pal(exp,extra)
    serial=serial+1
    local param=obj('param',{SaveParameter={Exp=exp},max=false})
    function param:GetExp()return self.SaveParameter.Exp end
    function param:IsLevelMax()return self.max end
    local handle=obj('handle',{ID={InstanceId={A=serial,B=0,C=0,D=7}},param=param})
    function handle:TryGetIndividualParameter()return self.param end
    for k,v in pairs(extra or {}) do param[k]=v end
    return {Handle=handle},param
end
local function base(level,slots,extra)
    local b=obj('base',{level=level,authority=true,WorkerDirector={CharacterContainer={SlotArray=slots}}})
    function b:GetLevel()return self.level end
    function b:IsAvailable()return self.available~=false end
    for k,v in pairs(extra or {}) do b[k]=v end
    return b
end
local lists={}
local E={range=Range,config={resetToVanilla=false}}
E.valid=function(o)return o and o:IsValid()end
E.guard=function(_,fn)local ok,err=pcall(fn);if not ok then errors[#errors+1]=err end;return ok end
E.log=function(m)logs[#logs+1]=m end
local cap,start=70,1
E.runtime={isAuthority=function(b)return b.authority~=false end,levels=function()return 35 end,
    policy=function()return {maxPalExpBonusPercent=cap,palExpStartLevel=start} end}
E.objects={all=function(name)return lists[name] or {} end}
local hooks={}
RegisterHook=function(path,pre,post)hooks[path]=pre end
local function new()return dofile(root..'src/pal_exp.lua')(withUtil(E))end
local X=new()
local clock=1000
local function pass(seconds)clock=clock+(seconds or 5);X.refresh(clock)end

-- Level 35 at the default cap: +70%. The first pass is the baseline and grants nothing.
local s1,p1=pal(1000)
local s2,p2=pal(5000)
local b35=base(35,{s1,s2})
lists.PalBaseCampModel={b35}
pass()
assert(p1:GetExp()==1000 and p2:GetExp()==5000,'the first sight of a Pal is its baseline')
-- A natural gain of 100 earns 70 more, written into the saved EXP.
p1.SaveParameter.Exp=1100;pass()
assert(p1:GetExp()==1170 and p2:GetExp()==5000,'+100 earns +70, and only for the Pal that gained')
-- The granted EXP is not itself a gain: nothing compounds.
pass();pass()
assert(p1:GetExp()==1170,'the bonus never earns a bonus')
-- +1 a minute, the natural trickle: fractions carry, 0.7 a gain.
for _=1,10 do p2.SaveParameter.Exp=p2:GetExp()+1;pass() end
assert(p2:GetExp()==5000+10+7,'ten +1 gains earn 7 in all, carried over, got '..p2:GetExp())
print('PASS: baseline first, +70% of each gain at level 35, no compounding, fractions carry')

-- The bonus follows the base level and its start level (the defaults: +150% from level 10):
-- level 10 gives nothing, level 11 gives +6%, level 12 gives +12%.
cap,start=150,10
local s3,p3=pal(0)
local s4,p4=pal(0)
local s5,p5=pal(0)
lists.PalBaseCampModel={base(10,{s5}),base(11,{s3}),base(12,{s4})}
pass();p3.SaveParameter.Exp=100;p4.SaveParameter.Exp=100;p5.SaveParameter.Exp=100;pass()
assert(p5:GetExp()==100 and p3:GetExp()==106 and p4:GetExp()==112,'nothing at level 10, +6% at level 11, +12% at level 12')
-- Off when the cap is 0, and on reset to vanilla; earned EXP stays.
cap=0;p3.SaveParameter.Exp=200;pass();assert(p3:GetExp()==200,'cap 0 grants nothing');cap=150
E.config.resetToVanilla=true;p3.SaveParameter.Exp=300;pass();assert(p3:GetExp()==300,'reset grants nothing')
E.config.resetToVanilla=false
p3.SaveParameter.Exp=400;pass();assert(p3:GetExp()==406,'back on: the next gain earns again, the time off does not')
cap,start=70,1
print('PASS: the bonus starts after its start level, +6% per level, cap 0 and reset grant nothing, earned EXP stays')

-- Never the player's or a party Pal: only the slots of a base this machine owns.
local s5,p5=pal(0)
local s6,p6=pal(0)
local s7,p7=pal(0)
local client=base(35,{s5},{authority=false})
local raid=base(35,{s6},{bTemporary=true})
local gone=base(35,{s7},{available=false})
lists.PalBaseCampModel={client,raid,gone}
pass();p5.SaveParameter.Exp=100;p6.SaveParameter.Exp=100;p7.SaveParameter.Exp=100;pass()
assert(p5:GetExp()==100 and p6:GetExp()==100 and p7:GetExp()==100,'a client, a raid arena and an unavailable base are left alone')
-- A Pal at the maximum level is left alone.
local s8,p8=pal(0,{max=true})
lists.PalBaseCampModel={base(35,{s8})}
pass();p8.SaveParameter.Exp=100;pass()
assert(p8:GetExp()==100,'a Pal at its maximum level gets nothing')
print('PASS: clients, raid arenas, unavailable bases and maximum-level Pals are untouched')

-- A Pal that leaves every base is forgotten: what it earns away (party) is not counted on its return.
local s9,p9=pal(1000)
local home=base(35,{s9})
lists.PalBaseCampModel={home}
pass()
home.WorkerDirector.CharacterContainer.SlotArray={};pass()
p9.SaveParameter.Exp=5000 -- EXP earned in the party
home.WorkerDirector.CharacterContainer.SlotArray={s9};pass()
assert(p9:GetExp()==5000,'back at the base: a new baseline, no bonus for party EXP')
p9.SaveParameter.Exp=5100;pass();assert(p9:GetExp()==5170)
-- A Pal moved between two bases keeps its record and takes the new base's level.
local other=base(2,{}) -- +4% at level 2 with start level 1, the 0.2.4 rule (+2% a level from level 1)
lists.PalBaseCampModel={home,other}
home.WorkerDirector.CharacterContainer.SlotArray={};other.WorkerDirector.CharacterContainer.SlotArray={s9}
p9.SaveParameter.Exp=5270;pass()
assert(p9:GetExp()==5274,'moved to a level-2 base in one pass: +4% of its gain')
-- EXP that went down (a reset or a load) is a new baseline, never a negative grant.
p9.SaveParameter.Exp=10;pass();assert(p9:GetExp()==10)
p9.SaveParameter.Exp=60;pass();assert(p9:GetExp()==62)
print('PASS: a Pal leaving the bases is forgotten, moves take the new level, a drop is a new baseline')

-- Passes come at most every 4 seconds, whatever calls refresh.
local s10,p10=pal(0)
lists.PalBaseCampModel={base(35,{s10})}
pass();p10.SaveParameter.Exp=100
X.refresh(clock+1);X.refresh(clock+3)
assert(p10:GetExp()==100,'no pass within 4 seconds of the previous one')
X.refresh(clock+4);clock=clock+4
assert(p10:GetExp()==170,'a pass after 4 seconds')
-- A clock set back does not stop the passes.
X.refresh(clock-3600);clock=clock-3600
p10.SaveParameter.Exp=270;pass();assert(p10:GetExp()==340)
print('PASS: at most one pass every 4 seconds; a clock set back still passes')

-- A write that does not stick is reported once and the bonus stops, without an error loop.
local stuck=pal(0)
local s11,p11=pal(0)
p11.GetExp=function(self)return self.frozen or self.SaveParameter.Exp end
lists.PalBaseCampModel={base(35,{s11})}
pass();p11.SaveParameter.Exp=100;p11.frozen=100;pass()
local reported=0
for _,line in ipairs(logs) do if line:find('did not stick',1,true) then reported=reported+1 end end
assert(reported==1,'one log line for a write that did not stick')
p11.frozen=nil;p11.SaveParameter.Exp=200;pass()
assert(p11:GetExp()==200,'no further writes after a failed one')
for _=1,3 do pass() end
reported=0
for _,line in ipairs(logs) do if line:find('did not stick',1,true) then reported=reported+1 end end
assert(reported==1 and #errors==0,'still one line, no errors')
print('PASS: a write that does not stick is reported once and stops the bonus')

-- A report line at most every 5 minutes, only when EXP was granted.
X=new();logs={}
local s12,p12=pal(0)
lists.PalBaseCampModel={base(35,{s12})}
pass()
for _=1,5 do p12.SaveParameter.Exp=p12:GetExp()+100;pass() end
assert(#logs==0,'no report before 5 minutes')
for _=1,60 do pass() end
assert(#logs==1 and logs[1]=='Pal EXP bonus: +350 EXP over 5 grant(s) to base Pals',tostring(logs[1]))
for _=1,70 do pass() end
assert(#logs==1,'no report when nothing was granted')
assert(#errors==0,table.concat(errors,' | '))
print('PASS: one report line per 5 minutes with EXP granted, none otherwise')

-- An item used on a base Pal is not base work: its EXP gets no bonus, the Pal's next gains do.
X=new();logs={}
local USE='/Script/Pal.PalItemUseProcessor:UseItemToCharacter_ServerInternal'
assert(hooks[USE],'the item use is hooked on the server function')
local function target(handle)return {get=function()return {InstanceId=handle.ID.InstanceId} end} end
local s13,p13=pal(0)
local s14,p14=pal(0)
lists.PalBaseCampModel={base(35,{s13,s14})}
pass()
hooks[USE](nil,nil,target(s13.Handle))
p13.SaveParameter.Exp=1000;p14.SaveParameter.Exp=100;pass()
assert(p13:GetExp()==1000,'an EXP item gives what the game gives, got '..p13:GetExp())
assert(p14:GetExp()==170,'another Pal keeps its bonus meanwhile')
assert(logs[1]=='Pal EXP bonus: +1000 EXP after an item use, left without bonus',tostring(logs[1]))
-- After the hold, the Pal's own gains earn again, counted from the EXP the item left.
pass();pass()
p13.SaveParameter.Exp=1100;pass()
assert(p13:GetExp()==1170,'after the hold +100 earns +70, got '..p13:GetExp())
-- The hold lasts 10 seconds: gains in that time earn nothing, the first pass after it earns again.
X.onItemUse(target(s13.Handle),clock)
p13.SaveParameter.Exp=p13:GetExp()+1;pass()
p13.SaveParameter.Exp=p13:GetExp()+1;pass()
assert(p13:GetExp()==1172,'two +1 gains within the hold earn nothing, got '..p13:GetExp())
pass();p13.SaveParameter.Exp=1272;pass()
assert(p13:GetExp()==1342,'past the hold +100 earns +70, got '..p13:GetExp())

-- A use the passes have not reached yet still holds at least one pass, even late.
hooks[USE](nil,nil,target(s13.Handle))
clock=clock+60;p13.SaveParameter.Exp=2342;X.refresh(clock)
assert(p13:GetExp()==2342,'a late pass still takes the item gain as baseline')
p13.SaveParameter.Exp=2442;pass();assert(p13:GetExp()==2512,'then the bonus is back')
-- A clock set back does not hold a Pal for ever.
hooks[USE](nil,nil,target(s13.Handle))
X.refresh(clock-3600);clock=clock-3600
p13.SaveParameter.Exp=2612;pass();assert(p13:GetExp()==2682,'a clock set back ends the hold')
-- A party Pal (never at a base) is forgotten; a junk target is ignored without an error.
local s15=pal(0)
hooks[USE](nil,nil,target(s15.Handle));pass();pass();pass()
hooks[USE](nil,nil,'junk');hooks[USE](nil,nil,nil);pass()
assert(#errors==0,table.concat(errors,' | '))
print('PASS: an item used on a base Pal earns no bonus; its later gains and other Pals do')
