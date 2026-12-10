-- Monitoring Stand settings on a fake game: no save, no game files.
local root=assert(arg[1],'pass mod root with trailing slash')
local errors,logs={},{}
local serial=0
local function obj(name,t)
    serial=serial+1;t=t or {};t.alive=true;t.name=name..serial
    function t:IsValid()return self.alive end
    function t:GetFullName()return self.name end
    return t
end
-- A TArray: Empty() and element-by-element writes, as UE4SS gives them.
local function tarray(values)
    local t={}
    for i,v in ipairs(values or {}) do t[i]=v end
    t.Empty=function(self)for i=#self,1,-1 do self[i]=nil end end
    return t
end
local function list(l)local out={};for i=1,#l do out[i]=l[i] end;return table.concat(out,',')end
-- A base worker: fight switch, own work list, SAN.
local function worker(allow,off,sanity)
    serial=serial+1
    local param=obj('param',{sanity=sanity or 100,SaveParameter={WorkSuitabilityOptionInfo={bAllowBaseCampBattle=allow,
        OffWorkSuitabilityList=tarray(off)}}})
    function param:GetSanityValue()return self.sanity end
    local handle=obj('handle',{ID={InstanceId={A=serial,B=0,C=-5,D=7}},param=param})
    function handle:TryGetIndividualParameter()return self.param end
    return {Handle=handle},param
end
local function base(slots,extra)
    serial=serial+1
    local b=obj('base',{key={A=serial,B=1,C=2,D=3},authority=true,AreaRange=3500,Transform={Translation={X=0,Y=0,Z=0}},
        WorkerDirector={CharacterContainer={SlotArray=slots}},bTemporary=false})
    function b:GetId()return self.key end
    function b:IsAvailable()return self.available~=false end
    for k,v in pairs(extra or {}) do b[k]=v end
    return b
end
local function stand(b,id)
    local m=obj('stand',{b=b,id=id or 'BaseCampWorkHard'})
    function m:GetBaseCampIdBelongTo()return self.b.key end
    function m:TryGetMapObjectId()local id=self.id;return {ToString=function()return id end}end
    return m
end
-- A character near the base: kind wild, human, worker, player, otomo; distance in metres.
local function character(kind,level,metres,lucky)
    local param={level=level,lucky=lucky}
    function param:GetLevel()return self.level end
    function param:IsRarePal()return self.lucky==true end
    local comp={param=param,dead=false}
    function comp:GetIndividualParameter()return self.param end
    function comp:IsDead()return self.dead end
    function comp:IsDying()return false end
    local c=obj('character',{kind=kind,at={X=metres*100,Y=0,Z=0},CharacterParameterComponent=comp})
    function c:K2_GetActorLocation()return self.at end
    return c
end
local utility=obj('utility')
function utility:IsPlayerOrOtomo(c)return c.kind=='player' or c.kind=='otomo' end
function utility:IsBaseCampPal(c)return c.kind=='worker' end
function utility:IsPalMonster(c)return c.kind=='wild' end
function utility:GetGameSetting()return {BaseCampPalCombatRange_AddCampRange=2000} end
local clockHour=13
local timeManager=obj('time')
function timeManager:GetCurrentPalWorldTime_Hour()return clockHour end
local function incident(target,kind)
    local i=obj('incident',{InvaderType=kind or 1,target=target})
    function i:GetTargetCampModel()return self.target end
    return i
end
-- A filesystem in memory: stand-state.txt and its .tmp/.bak.
local files,failWrites={},false
local memfs={}
function memfs.open(path,mode)
    if mode=='w' then
        if failWrites then return nil end
        local buf={}
        return {write=function(_,s)buf[#buf+1]=s;return true end,close=function()files[path]=table.concat(buf);return true end}
    end
    local data=files[path]
    if not data then return nil end
    return {lines=function()return data:gmatch('[^\n]+')end,close=function()end}
end
function memfs.rename(a,b)if not files[a] then return nil end;files[b]=files[a];files[a]=nil;return true end
function memfs.remove(a)files[a]=nil;return true end
local lists={}
local E={root='MEM/',fs=memfs,config={resetToVanilla=false}}
E.valid=function(o)return o~=nil and o:IsValid()end
E.guard=function(_,fn)local ok,err=pcall(fn);if not ok then errors[#errors+1]=err end;return ok end
E.log=function(m)logs[#logs+1]=m end
E.runtime={isAuthority=function(b)return b.authority~=false end}
E.objects={all=function(name)return lists[name] or {} end,first=function(name)return (lists[name] or {})[1] end,
    find=function()return utility end}
local function new()return dofile(root..'src/stand.lua')(E)end
local X=new()
local clock=1000
local function pass()clock=clock+5;X.refresh(clock)end

-- Settings: defaults and checks.
local s=X.settings({})
assert(s.minFightLevel==1 and s.ignoreLucky==true and s.restSanity==30 and next(s.breakHours)==nil,'defaults')
s=X.settings({standMinFightLevel=500,standRestSanity=120,standIgnoreLuckyPals=false,standBreakHours={0,1,24,25,3.5,'x'}})
assert(s.minFightLevel==99 and s.restSanity==95 and s.ignoreLucky==false,'limits')
assert(s.breakHours[1] and s.breakHours[24] and not s.breakHours[0] and not s.breakHours[25] and not s.breakHours[3.5],'hours 1..24 only')
assert(X.settings({standMinFightLevel=-3}).minFightLevel==1 and X.settings({standMinFightLevel='x'}).minFightLevel==1,'bad level')
assert(X.slot(0)==24 and X.slot(13)==13 and X.slot(23)==23 and X.slot(24)==24,'midnight is 24:00')
assert(X.tierOf('BaseCampWorkHard')==1 and X.tierOf('BaseCampWorkHard_02')==2 and X.tierOf('BaseCampWorkHard_03')==3,'tiers')
assert(X.tierOf('PalBoxV2')==0 and X.tierOf(nil)==0,'not a stand')
s=X.settings({standMinFightLevel=10})
assert(X.ignored(s,5,false) and not X.ignored(s,10,false) and X.ignored(s,30,true),'under the level, or Lucky')
assert(not X.ignored(X.settings({standIgnoreLuckyPals=false}),30,true),'Lucky fought when the option is off')
s=X.settings({standBreakHours={12},standGroupBreakHours={A={3},B={4}}})
assert(X.workOff(s,0,12,'A',100,nil)==false,'no stand, no break')
assert(X.workOff(s,1,12,'A',100,nil)==true and X.workOff(s,1,13,'A',100,nil)==false,'base break hours')
assert(X.workOff(s,1,13,'A',10,nil)==false,'no SAN rest at the wooden stand')
local off,rest=X.workOff(s,2,13,'A',29,nil);assert(off and rest,'under 30: rest')
off,rest=X.workOff(s,2,13,'A',45,true);assert(off and rest,'resting until 60')
off,rest=X.workOff(s,2,13,'A',60,true);assert(not off and not rest,'back at 60')
assert(X.workOff(s,2,3,'A',100,nil)==false and X.workOff(s,3,3,'A',100,nil)==true,'group hours at the ancient stand only')
assert(X.workOff(s,3,4,'A',100,nil)==false and X.workOff(s,3,4,'B',100,nil)==true,'each group its own hours')
assert(X.workOff(X.settings({standRestSanity=0}),3,13,'A',5,nil)==false,'0 turns the SAN rest off')

-- Fight filter: a wooden stand; workers' own switches on, on, off (the SmallYeti of the test).
local w1,p1=worker(true);local w2,p2=worker(true);local w3,p3=worker(false)
local b1=base({w1,w2,w3})
lists.PalBaseCampModel={b1}
lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(b1)}
lists.PalTimeManager={timeManager}
local function allows()return tostring(p1.SaveParameter.WorkSuitabilityOptionInfo.bAllowBaseCampBattle)..','..
    tostring(p2.SaveParameter.WorkSuitabilityOptionInfo.bAllowBaseCampBattle)..','..tostring(p3.SaveParameter.WorkSuitabilityOptionInfo.bAllowBaseCampBattle)end
E.config={resetToVanilla=false,standMinFightLevel=10}
local low=character('wild',5,30)
lists.PalCharacter={low,character('worker',40,10),character('player',60,5),character('otomo',50,6)}
pass()
assert(allows()=='false,false,false','a level 5 alone: the base holds its fight, got '..allows())
local kept={}
for v in files['MEM/stand-state.txt']:gmatch('fight [%-%d:]+ (%d)') do kept[#kept+1]=v end
table.sort(kept)
assert(table.concat(kept)=='011','own values on disk: on, on, off; got '..table.concat(kept))
-- A level 20 walks in: every Pal's own switch is back, the SmallYeti's off as before.
local high=character('wild',20,40)
lists.PalCharacter={low,high};pass()
assert(allows()=='true,true,false','a foe worth fighting: own switches back, got '..allows())
assert(not files['MEM/stand-state.txt']:find('fight',1,true),'nothing kept once back')
-- Lucky Pals are left alone by default, at any level.
lists.PalCharacter={character('wild',40,20,true)};pass()
assert(allows()=='false,false,false','a Lucky Pal: hold, got '..allows())
-- A raid on this base is always fought; a negotiator's visit is not a raid.
lists.PalInvaderIncidentBase={incident(b1,1)};pass()
assert(allows()=='true,true,false','a raid: fight, got '..allows())
lists.PalInvaderIncidentBase={incident(b1,2)};pass()
assert(allows()=='false,false,false','a negotiator is no raid, got '..allows())
-- A raid whose target cannot be read stops the filter everywhere.
local blind=incident(nil,1);function blind:GetTargetCampModel()error('unreadable')end
lists.PalInvaderIncidentBase={blind};pass()
assert(allows()=='true,true,false','an unreadable raid: fight, got '..allows())
lists.PalInvaderIncidentBase={}
-- A human, out of reach, dead: humans are foes; the reach is the radius + 20 m; the dead do not count.
lists.PalCharacter={low,character('human',1,30)};pass()
assert(allows()=='true,true,false','a human is a foe, got '..allows())
lists.PalCharacter={character('wild',5,56)};pass()
assert(allows()=='true,true,false','56 m is out of reach (35 + 20), got '..allows())
local dead=character('wild',40,10);dead.CharacterParameterComponent.dead=true
lists.PalCharacter={low,dead};pass()
assert(allows()=='false,false,false','a dead foe does not count, got '..allows())
-- resetToVanilla puts everything back and holds nothing.
E.config.resetToVanilla=true;pass()
assert(allows()=='true,true,false','reset: own switches back, got '..allows())
E.config.resetToVanilla=false
-- No stand, or another machine's base: nothing changes.
lists.PalMapObjectBaseCampPassiveWorkHardModel={};pass()
assert(allows()=='true,true,false','no stand: untouched')
lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(b1)};b1.authority=false;pass()
assert(allows()=='true,true,false','not ours: untouched')
b1.authority=true
-- A switch is never changed when its own value cannot be kept on disk.
failWrites=true;lists.PalCharacter={low};pass()
assert(allows()=='true,true,false','no disk, no change, got '..allows())
failWrites=false;pass()
assert(allows()=='false,false,false','disk back: hold')
lists.PalCharacter={};pass()
assert(allows()=='true,true,false','no wild Pal: own switches')

-- Breaks: the base's hours; own work lists kept and put back exactly.
local w4,p4=worker(true,{3,5});local w5,p5=worker(true,{})
local b2=base({w4,w5})
lists.PalBaseCampModel={b1,b2}
lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(b1),stand(b2)}
local function offs(p)return list(p.SaveParameter.WorkSuitabilityOptionInfo.OffWorkSuitabilityList)end
E.config={resetToVanilla=false,standBreakHours={12}}
clockHour=12;pass()
assert(offs(p4)=='1,2,3,4,5,6,7,8,9,10,11,12,13,14' and offs(p5)==offs(p4),'break: every work type off')
assert(files['MEM/stand-state.txt']:find(' 3,5',1,true),'own list kept on disk')
clockHour=13;pass()
assert(offs(p4)=='3,5' and offs(p5)=='','after the break: own lists back, got '..offs(p4)..' / '..offs(p5))
-- A restart during a break: the next instance puts the own lists back from the file.
clockHour=12;pass()
X=new();clockHour=13;pass()
assert(offs(p4)=='3,5' and offs(p5)=='','after a restart: own lists back from disk')
-- Midnight is 24:00.
E.config.standBreakHours={24};clockHour=0;pass()
assert(offs(p5)=='1,2,3,4,5,6,7,8,9,10,11,12,13,14','24 is midnight to 1:00')
clockHour=1;pass()
assert(offs(p5)=='','1:00 is not 24')
-- SAN rest at the iron stand: under 30 it rests, back to work at 60.
E.config={resetToVanilla=false}
lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(b1),stand(b2,'BaseCampWorkHard_02')}
p4.sanity=25;pass()
assert(offs(p4)=='1,2,3,4,5,6,7,8,9,10,11,12,13,14' and offs(p5)=='','SAN 25: rests, the other works')
p4.sanity=50;pass();assert(offs(p4)~='3,5','still resting at 50')
p4.sanity=60;pass();assert(offs(p4)=='3,5','back at 60')
-- A Pal taken out of its base during a rest gets its own list back at once.
p4.sanity=10;pass();b2.WorkerDirector.CharacterContainer.SlotArray={w5};pass()
assert(offs(p4)=='3,5','a Pal gone from the base: own list back, got '..offs(p4))
-- A base whose stand went away while the server was down: its Pals get their lists back.
b2.WorkerDirector.CharacterContainer.SlotArray={w4,w5};p4.sanity=10;pass()
assert(offs(p4)~='3,5','resting again')
lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(b1)};X=new();pass()
assert(offs(p4)=='3,5','no stand any more: own list back, got '..offs(p4))
assert(not files['MEM/stand-state.txt']:find('work',1,true),'nothing kept at the end')
-- The log tells changes, once a minute per base at most.
local fightLines=0
for _,l in ipairs(logs) do if l:find('fight',1,true) then fightLines=fightLines+1 end end
assert(fightLines>=2 and fightLines<20,'a few log lines, got '..fightLines)
assert(#errors==0,table.concat(errors,' | '))
print('PASS: Monitoring Stand: fight filter, raids, breaks, SAN rest, groups, own values kept and put back')

-- World settings (2026-12-10): a world's own stand values win over config.lua; 0/1 is Off/On.
do
    E.config={resetToVanilla=false,standMinFightLevel=10,standRestSanity=40}
    E.policy=function()return {standMinFightLevel=20,standIgnoreLuckyPals=0,standRestSanity=0}end
    local c=X.current()
    assert(c.minFightLevel==20 and c.ignoreLucky==false and c.restSanity==0,'the world values win')
    E.policy=function()return {standIgnoreLuckyPals=1}end
    c=X.current();assert(c.minFightLevel==10 and c.ignoreLucky==true and c.restSanity==40,'missing world values: config.lua')
    E.policy=function()error('no world yet')end
    c=X.current();assert(c.minFightLevel==10 and c.restSanity==40,'an unreadable world: config.lua')
    E.policy=nil
end
print('PASS: stand settings: world values over config.lua, 0/1 toggles, unreadable world falls back')
