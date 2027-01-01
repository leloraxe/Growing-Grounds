-- Monitoring Stand settings on a fake game: no save, no game files.
local root=assert(arg[1],'pass mod root with trailing slash')
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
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
-- In game a RelativeLocation is a UE4SS struct, a userdata: the records' stand-in is one too (a file handle
-- given its own metatable), so code that only reads tables fails here as it would in game.
local structs=setmetatable({},{__mode='k'})
local structMeta={__index=function(u,k) local t=structs[u]; return t and t[k] end}
local function struct(t) local u=assert(io.tmpfile()); debug.setmetatable(u,structMeta); structs[u]=t; return u end
local E={root='MEM/',fs=memfs,config={resetToVanilla=false}}
E.valid=function(o)return o~=nil and o:IsValid()end
E.guard=function(_,fn)local ok,err=pcall(fn);if not ok then errors[#errors+1]=err end;return ok end
E.log=function(m)logs[#logs+1]=m end
E.runtime={isAuthority=function(b)return b.authority~=false end}
E.preview={wire=dofile(root..'src/preview.lua')(withUtil({range=dofile(root..'src/range.lua')})).wire,palboxes=function() return {} end}   -- the constants the stand reads
-- tracked() as src/objects.lua's: nothing until all() has seeded the set; trackedCalls counts the reads.
local seededSets,trackedCalls={},{}
E.objects={all=function(name)seededSets[name]=true;return lists[name] or {} end,
    tracked=function(name)trackedCalls[name]=(trackedCalls[name] or 0)+1;if not seededSets[name] then return nil end;return lists[name] or {} end,first=function(name)return (lists[name] or {})[1] end,
    find=function()return utility end}
local function new()return dofile(root..'src/stand.lua')(withUtil(E))end
local X=new()
local clock=1000
local function pass()clock=clock+5;X.refresh(clock)end

-- Settings: defaults and checks.
local s=X.settings({})
assert(s.minFightLevel==1 and s.ignoreLucky==false and s.restSanity==30 and next(s.breakHours)==nil,'defaults: the game\'s own values')
assert(X.settings({standIgnoreLuckyPals=true}).ignoreLucky and X.settings({standIgnoreLuckyPals=1}).ignoreLucky,'Lucky Pals left alone when set')
s=X.settings({standMinFightLevel=500,standRestSanity=120,standIgnoreLuckyPals=false,standBreakHours={0,1,24,25,3.5,'x'}})
assert(s.minFightLevel==99 and s.restSanity==95 and s.ignoreLucky==false,'limits')
assert(s.breakHours[1] and s.breakHours[24] and not s.breakHours[0] and not s.breakHours[25] and not s.breakHours[3.5],'hours 1..24 only')
assert(X.settings({standMinFightLevel=-3}).minFightLevel==1 and X.settings({standMinFightLevel='x'}).minFightLevel==1,'bad level')
assert(X.slot(0)==24 and X.slot(13)==13 and X.slot(23)==23 and X.slot(24)==24,'midnight is 24:00')
assert(X.tierOf('BaseCampWorkHard')==1 and X.tierOf('BaseCampWorkHard02')==2 and X.tierOf('BaseCampWorkHard03')==3,'tiers, as the game names them')
assert(X.tierOf('BaseCampWorkHard02')==2 and X.tierOf('BaseCampWorkHard03')==3,'the blueprint spelling too')
assert(X.tierOf('PalBoxV2')==0 and X.tierOf(nil)==0 and X.tierOf('EnemyCamp_BaseCampWorkHard')==0,'not a stand of a base')
s=X.settings({standMinFightLevel=10,standIgnoreLuckyPals=true})
assert(X.ignored(s,5,false) and not X.ignored(s,10,false) and X.ignored(s,30,true),'under the level, or Lucky')
assert(not X.ignored(X.settings({}),30,true) and not X.ignored(X.settings({}),1,false),'by default every wild Pal is fought')
assert(not X.ignored(X.settings({standIgnoreLuckyPals=false}),30,true),'Lucky fought when the option is off')
s=X.settings({standBreakHours={12},standGroupBreakHours={A={3},B={4}}})
assert(X.workOff(s,0,12,'A',100,nil)==false,'no stand, no break')
assert(X.workOff(s,1,12,'A',100,nil)==true and X.workOff(s,1,13,'A',100,nil)==false,'base break hours')
assert(X.workOff(s,1,13,'A',10,nil)==false,'no SAN rest at the wooden stand')
local off,rest=X.workOff(s,2,13,'A',29,nil);assert(off and rest,'under 30: rest')
off,rest=X.workOff(s,2,13,'A',45,true);assert(off and rest,'resting until 60')
off,rest=X.workOff(s,2,13,'A',60,true);assert(not off and not rest,'back at 60')
assert(X.workOff(s,1,3,'A',100,nil)==true and X.workOff(s,2,3,'A',100,nil)==true and X.workOff(s,3,3,'A',100,nil)==true,'group hours at every stand')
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
assert(table.concat(kept)=='11','own values on disk: on, on; a Pal whose own switch is off has nothing to hold; got '..table.concat(kept))
-- A level 20 walks in: every Pal's own switch is back, the SmallYeti's off as before.
local high=character('wild',20,40)
lists.PalCharacter={low,high};pass()
assert(allows()=='true,true,false','a foe worth fighting: own switches back, got '..allows())
assert(not files['MEM/stand-state.txt']:find('fight',1,true),'nothing kept once back')
-- Lucky Pals are fought by default, as in the game; left alone at any level once set.
lists.PalCharacter={character('wild',40,20,true)};pass()
assert(allows()=='true,true,false','a Lucky Pal by default: fight, got '..allows())
E.config.standIgnoreLuckyPals=true;pass()
assert(allows()=='false,false,false','a Lucky Pal once set: hold, got '..allows())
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

-- The fight pass's cost: 3 stand bases, 250 characters. A base left at the default filter (every wild Pal fought) is not
-- walked at all; the others share one list of characters and their places, read once per pass.
do
    local keepFiles={};for k,v in pairs(files) do keepFiles[k]=v end
    local keepConfig,keepBases,keepStands,keepAll,keepSetting=E.config,lists.PalBaseCampModel,lists.PalMapObjectBaseCampPassiveWorkHardModel,E.objects.all,utility.GetGameSetting
    local ps,bs,stands={},{},{}
    for i=1,3 do local w,p=worker(true);ps[i]=p;bs[i]=base({w});stands[i]=stand(bs[i]) end
    lists.PalBaseCampModel=bs;lists.PalMapObjectBaseCampPassiveWorkHardModel=stands
    local reads,scans,settings=0,0,0
    local chars={}
    for i=1,250 do
        local c=character('wild',5,i==1 and 30 or 1000);local at=c.K2_GetActorLocation
        c.K2_GetActorLocation=function(self)reads=reads+1;return at(self)end
        chars[i]=c
    end
    lists.PalCharacter=chars
    E.objects.all=function(name)if name=='PalCharacter' then scans=scans+1 end;return lists[name] or {} end
    utility.GetGameSetting=function()settings=settings+1;return {BaseCampPalCombatRange_AddCampRange=2000} end
    local function key(b)return table.concat({b.key.A,b.key.B,b.key.C,b.key.D},':') end
    local function fresh(config,state)
        E.config=config;files['MEM/stand-state.txt']=state
        local Y=new();reads,scans,settings=0,0,0
        clock=clock+5;Y.fightPass(clock)
    end
    local function holds()local out={};for i=1,3 do out[i]=tostring(ps[i].SaveParameter.WorkSuitabilityOptionInfo.bAllowBaseCampBattle) end;return table.concat(out,',') end
    fresh({resetToVanilla=false},nil)
    assert(holds()=='true,true,true' and reads==0 and scans==0 and settings==0,'the default filter at every base: no walk, no setting read; got '..reads..','..scans..','..settings)
    fresh({resetToVanilla=false,standMinFightLevel=10},nil)
    assert(holds()=='false,false,false','a level filter at every base: the level 5 Pal is ignored by all three')
    assert(scans==1 and reads==250 and settings==3,'one list and one place each for all three bases, not three walks; got '..reads..','..scans..','..settings)
    for i=1,3 do ps[i].SaveParameter.WorkSuitabilityOptionInfo.bAllowBaseCampBattle=true end
    fresh({resetToVanilla=false},'level '..key(bs[2])..' 10\n')
    assert(holds()=='true,false,true','only the base whose players set a level holds its fight')
    assert(scans==1 and reads==250 and settings==1,'the one filtered base reads once; got '..reads..','..scans..','..settings)
    for i=1,3 do ps[i].SaveParameter.WorkSuitabilityOptionInfo.bAllowBaseCampBattle=true end
    fresh({resetToVanilla=false},'lucky '..key(bs[3])..' 1\n')
    assert(holds()=='true,true,true' and scans==1 and settings==1,'Lucky ignored at a base with no Lucky Pal near: the walk is made, nothing held')
    E.config,lists.PalBaseCampModel,lists.PalMapObjectBaseCampPassiveWorkHardModel,E.objects.all,utility.GetGameSetting=keepConfig,keepBases,keepStands,keepAll,keepSetting
    files={};for k,v in pairs(keepFiles) do files[k]=v end
    lists.PalCharacter={}
end

-- Smart defence (PK, 2026-12-13): the choice itself, on plain tables.
do
    local lv={minFightLevel=10,ignoreLucky=false}
    local function ws(spec)local out={};for i,t in ipairs(spec)do out[i]={id='w'..i,own=t.own~=false,x=t.m and t.m*100,y=0,z=0,actor=t.actor or ('a'..i),
        name='W'..i,target=t.target,hitBy=t.hitBy}end;return out end
    local function ids(allowed,n)local out={};for i=1,n do out[i]=allowed['w'..i] and '1' or '0' end;return table.concat(out)end
    local function foe(t)t.key=t.key or 'f';t.name=t.name or 'Foe';t.level=t.level or 20;t.y=0;t.z=0;t.x=(t.m or 30)*100;return t end
    local sticky={}
    -- At or above the level, nobody concerned yet: the 2 nearest to the foe, whatever their order in the list.
    local workers=ws{{m=5},{m=25},{m=10},{m=28},{m=20}}
    local allowed,report=X.allowed(workers,{foe{}},lv,sticky)
    assert(ids(allowed,5)=='01010','25 m and 28 m: w2 and w4; got '..ids(allowed,5))
    assert(X.describe(report)=='Foe lv 20 (above the level): nobody fight back, helpers W4, W2','the log line; got '..tostring(X.describe(report)))
    -- A Pal already on the foe (its combat action targets it), nobody concerned: it is the first helper, the next is
    -- the nearest to the foe.
    sticky={}
    workers=ws{{m=5},{m=10,target='f'},{m=16},{m=20},{m=25}}
    allowed,report=X.allowed(workers,{foe{}},lv,sticky)
    assert(ids(allowed,5)=='01001','w2 (on it) and w5 (nearest to the foe); got '..ids(allowed,5))
    assert(X.describe(report)=='Foe lv 20 (above the level): nobody fight back, helpers W2, W5','got '..tostring(X.describe(report)))
    -- The foe targets a Pal: that Pal is concerned, the 2 helpers are the nearest to IT, not to the foe.
    sticky={}
    workers=ws{{m=5},{m=10,actor='hit'},{m=16},{m=20},{m=25}}
    allowed,report=X.allowed(workers,{foe{target='hit'}},lv,sticky)
    assert(ids(allowed,5)=='11100','a Pal the foe targets is concerned; got '..ids(allowed,5))
    assert(X.describe(report)=='Foe lv 20 (above the level): W2 fight back, helpers W1, W3','got '..tostring(X.describe(report)))
    -- No target read: the Pal it hit is concerned; one already on it comes before a nearer one.
    sticky={}
    workers=ws{{m=5},{m=10,target='f'},{m=16,hitBy='iid'},{m=20},{m=25}}
    allowed,report=X.allowed(workers,{foe{iid='iid'}},lv,sticky)
    assert(ids(allowed,5)=='01110' and report.foes[1].concerned[1]=='W3','w3 hit, w2 on it, w4 nearest to w3; got '..ids(allowed,5))
    -- Four Pals already on a foe above the level: the Pal it fights and 2 of them, the other 2 are switched off.
    sticky={}
    workers=ws{{m=10,actor='hit'},{m=12,target='f'},{m=14,target='f'},{m=16,target='f'},{m=18,target='f'},{m=29}}
    allowed=X.allowed(workers,{foe{target='hit'}},lv,sticky)
    assert(ids(allowed,6)=='111000','target + 2 of the 4 on it, nearest to the target; got '..ids(allowed,6))
    -- The same under the level: the Pal it fights back alone; the 4 that jumped on it are switched off.
    allowed=X.allowed(workers,{foe{target='hit',level=5}},lv,{})
    assert(ids(allowed,6)=='100000','under the level: the target alone; got '..ids(allowed,6))
    sticky={}
    workers=ws{{m=0},{m=1},{m=2},{m=3},{m=29,hitBy='iid'}}
    allowed,report=X.allowed(workers,{foe{iid='iid'}},lv,sticky)
    assert(ids(allowed,5)=='00111' and report.foes[1].concerned[1]=='W5','no target: the Pal that was hit is concerned; got '..ids(allowed,5))
    sticky={}
    workers=ws{{m=0},{m=1},{m=2},{m=3},{m=29}}
    workers[2].id='the-hitter'
    allowed=X.allowed(workers,{foe{hitBy='the-hitter'}},lv,sticky)
    assert(allowed['the-hitter'] and allowed.w5 and not allowed.w1 and not allowed.w3 and not allowed.w4,'the Pal that last hit the foe is its first helper, then the nearest to the foe; got '..ids(allowed,5))
    -- Helpers are chosen once and kept while the foe stays in reach, released when it leaves.
    sticky={}
    workers=ws{{m=5},{m=10},{m=16},{m=20},{m=25}}
    allowed=X.allowed(workers,{foe{}},lv,sticky)
    assert(ids(allowed,5)=='00011','w4 and w5; got '..ids(allowed,5))
    workers=ws{{m=29.9},{m=10},{m=16},{m=20},{m=25}}   -- w1 runs next to the foe
    allowed=X.allowed(workers,{foe{}},lv,sticky)
    assert(ids(allowed,5)=='00011','kept: w1 is closer now and is not taken; got '..ids(allowed,5))
    workers[4].own=false   -- a helper whose own switch went off is replaced, the other stays
    allowed=X.allowed(workers,{foe{}},lv,sticky)
    assert(ids(allowed,5)=='10011','w4 (own off: keeps it) leaves, w1 comes; got '..ids(allowed,5))
    assert(next(sticky)=='f','kept for foe f')
    allowed=X.allowed(workers,{},lv,sticky)
    assert(ids(allowed,5)=='11111' and next(sticky)==nil,'no foe: everyone, helpers released')
    allowed=X.allowed(workers,{foe{}},lv,sticky)
    assert(ids(allowed,5)=='10011','chosen anew: w1 (now next to it) and w5, w4 keeps its own; got '..ids(allowed,5))
    -- A Pal whose own switch is off is never a helper, and never turned on.
    sticky={}
    workers=ws{{m=5},{m=10},{m=20},{m=28,own=false}}
    allowed,report=X.allowed(workers,{foe{}},lv,sticky)
    assert(ids(allowed,4)=='0111','helpers w3, w2; w4 keeps its own (off); got '..ids(allowed,4))
    assert(table.concat(report.foes[1].helpers,',')=='W3,W2','w4 is no helper')
    -- Under the level (or Lucky while Lucky Pals are ignored): nobody helps; the concerned Pal fights back alone.
    sticky={}
    workers=ws{{m=5},{m=10,actor='hit'},{m=16},{m=28}}
    allowed,report=X.allowed(workers,{foe{level=5,target='hit'}},lv,sticky)
    assert(ids(allowed,4)=='0100','under the level: only the concerned Pal; got '..ids(allowed,4))
    assert(X.describe(report)=='Foe lv 5 (under the level): W2 fight back, helpers none','got '..tostring(X.describe(report)))
    assert(next(sticky)==nil,'no helpers kept under the level')
    allowed=X.allowed(ws{{m=5},{m=28}},{foe{level=5}},lv,{})
    assert(ids(allowed,2)=='00','under the level and nobody concerned: nobody')
    allowed=X.allowed(ws{{m=5},{m=28,target='f'}},{foe{level=5}},lv,{})
    assert(ids(allowed,2)=='00','under the level, a Pal that attacks it unhit is switched off')
    allowed=X.allowed(ws{{m=5},{m=28,actor='hit'}},{foe{level=40,lucky=true,target='hit'}},{minFightLevel=10,ignoreLucky=true},{})
    assert(ids(allowed,2)=='01','a Lucky Pal while Lucky Pals are ignored: like under the level')
    allowed=X.allowed(ws{{m=5},{m=28}},{foe{level=40,lucky=true}},lv,{})
    assert(ids(allowed,2)=='11','a Lucky Pal while they are not ignored: above the level, the 2 helpers (here, both)')
    -- Whole base: anything that is not an ordinary wild Pal, or cannot be read.
    for _,case in ipairs{{whole='a human or other non-Pal'},{key=false,level=20},{level='x'},{whole='boss RAID_Anubis'}} do
        local f=foe(case.key==false and {key=false} or case);if case.key==false then f.key=nil end
        allowed,report=X.allowed(ws{{m=5},{m=10},{m=16},{m=28}},{foe{level=5},f},lv,{})
        assert(ids(allowed,4)=='1111' and report.whole,'whole base for '..tostring(case.whole or 'unreadable')..'; got '..ids(allowed,4))
        assert(X.describe(report):find('^whole base fights %(.+%)$'),'the log line; got '..tostring(X.describe(report)))
    end
    -- Two foes: the union of what each allows.
    sticky={}
    workers=ws{{m=-28},{m=-20},{m=-5},{m=5},{m=20},{m=28}}
    allowed,report=X.allowed(workers,{foe{key='east'},foe{key='west',m=-30},foe{key='slime',level=3,m=0}},lv,sticky)
    assert(ids(allowed,6)=='110011','2 helpers at each end, none for the slime nobody fights; got '..ids(allowed,6))
    -- the slime goes for w3: it fights back alone
    allowed=X.allowed(workers,{foe{key='east'},foe{key='west',m=-30},foe{key='slime',level=3,m=0,target='a3'}},lv,sticky)
    assert(ids(allowed,6)=='111011','the union with the Pal on the small one; got '..ids(allowed,6))
    -- Not smart (level 1, only "ignore Lucky"): the old base-wide rule.
    allowed=X.allowed(ws{{m=5},{m=10,own=false}},{foe{level=40,lucky=true}},{minFightLevel=1,ignoreLucky=true},{})
    assert(ids(allowed,2)=='01','only ignored Pals: all hold (the Pal that is off has nothing to hold)')
    allowed=X.allowed(ws{{m=5},{m=10}},{foe{level=40,lucky=true},foe{key='g',level=40}},{minFightLevel=1,ignoreLucky=true},{})
    assert(ids(allowed,2)=='11','any other foe: everyone')
    -- A worker whose place cannot be read ranks last; the 2 helpers are still found.
    sticky={}
    workers=ws{{},{},{},{m=1}}
    allowed=X.allowed(workers,{foe{}},lv,sticky)
    assert(ids(allowed,4)=='1001','two helpers: the one place that is read first, then the first by id; got '..ids(allowed,4))
end

-- Smart defence, in the pass: fakes with an actor, a place, an AI action and a damage component per Pal.
do
    local keepConfig,keepLists={},{}
    for k,v in pairs(lists) do keepLists[k]=v end
    local function brain(a)   -- the controller's action component, as the engine hands it (no action: nothing valid)
        function a:GetController()return {AIActionComponent={GetCurrentAction_BP=function()return a.action end}}end
        return a
    end
    local function fights(a,target)a.action=obj('PalAIActionCombat_Standard',{TargetActor=target})end
    local actorReads=0
    local function arena(owns,metres)
        local slots,params,actors={},{},{}
        for i,own in ipairs(owns)do
            local slot,param=worker(own);slots[i]=slot;params[i]=param
            local a=brain(obj('worker',{at={X=metres[i]*100,Y=0,Z=0}}))
            function a:K2_GetActorLocation()return self.at end
            slot.Handle.TryGetIndividualActor=function()actorReads=actorReads+1;return a end
            actors[i]=a
        end
        local b=base(slots)
        lists.PalBaseCampModel={b};lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(b)};lists.PalInvaderIncidentBase={}
        return b,params,actors
    end
    local function sw(params)local out={};for i,p in ipairs(params)do out[i]=p.SaveParameter.WorkSuitabilityOptionInfo.bAllowBaseCampBattle and '1' or '0' end;return table.concat(out)end
    local function wild(level,metres,cid)
        local c=brain(character('wild',level,metres))
        local param=c.CharacterParameterComponent:GetIndividualParameter()
        param.SaveParameter={CharacterID={ToString=function()return cid or 'Anubis' end}}
        c.CharacterParameterComponent.IndividualHandle={ID={InstanceId={A=level,B=metres,C=1,D=2}}}   -- as the earlier probes read it
        return c
    end
    local function fightOnly()clock=clock+5;X.fightPass(clock)end
    local function start(config)files={};E.config=config;X=new();logs={}end
    local LEVEL10={resetToVanilla=false,standMinFightLevel=10}
    local function smartLines()local out={};for _,l in ipairs(logs)do if l:find('smart defence',1,true)then out[#out+1]=l end end;return out end

    do
        local b, ps = arena({true,true,true},{5,10,15})
        local square = dofile(root..'src/footprint.lua').new('square',3500,'inside')
        local foe, calls = wild(20,48), 0
        E.shapes = {hasCustom=function() return true end, visible=function(model) assert(model==b); calls=calls+1; return square end}
        lists.PalCharacter = {foe,character('player',60,5)}
        start(LEVEL10); pass()
        assert(sw(ps)=='111' and calls==1,'outside square plus combat margin')
        foe.at.X=4400; fightOnly()
        assert(sw(ps)=='011' and calls==2,'inside combat margin')
        foe.at.Z=5600; fightOnly()
        assert(sw(ps)=='111','vertical limit')
        E.shapes=nil
    end

    -- At or above the level, nobody concerned: the 2 nearest to the foe help, everyone else holds.
    local _,ps,as=arena({true,true,true,true,true,true},{5,10,15,20,25,28})
    local foe=wild(20,30)
    lists.PalCharacter={foe,character('player',60,5)}
    lists.PalCharacter={};start(LEVEL10);pass()
    assert(sw(ps)=='111111' and #smartLines()==0,'nothing in reach: own values, nothing logged')
    lists.PalCharacter={foe,character('player',60,5)};pass()
    assert(sw(ps)=='000011','the 2 nearest to the foe; got '..sw(ps))
    local lines=smartLines()
    assert(#lines==1 and lines[1]:find('smart defence: character%d+ lv 20 %(above the level%): nobody fight back, helpers worker%d+, worker%d+'),
        'one line: '..tostring(lines[1]))
    pass();pass()
    assert(#smartLines()==1,'no new line while the set stays the same')
    -- A third Pal jumps on the foe: the 2 chosen helpers stay, it is switched off (2 helpers at most).
    fights(as[3],foe)
    pass()
    assert(sw(ps)=='000011' and #smartLines()==1,'a third attacker gets no switch; got '..sw(ps))
    -- The foe goes for that Pal: it fights back, the helpers stay.
    fights(foe,as[3])
    pass()
    assert(sw(ps)=='001011' and #smartLines()==2,'the concerned Pal keeps its value, the helpers stay; got '..sw(ps))
    -- The foe leaves: every Pal has its own value back, and the file keeps nothing.
    lists.PalCharacter={};as[3].action=nil;foe.action=nil;pass()
    assert(sw(ps)=='111111' and not files['MEM/stand-state.txt']:find('fight',1,true),'back; got '..sw(ps))
    assert(smartLines()[3]:find('no foe in reach',1,true),'the end is logged')
    -- It comes back: the helpers are chosen anew.
    lists.PalCharacter={foe};pass()
    assert(sw(ps)=='000011','chosen again; got '..sw(ps))
    -- A restart in the middle: the next instance puts every Pal's own value back from the file.
    lists.PalCharacter={};X=new();pass()
    assert(sw(ps)=='111111','after a restart: own values back from disk; got '..sw(ps))
    -- The foe hits a far Pal: that Pal fights, with the helpers kept.
    lists.PalCharacter={foe};pass()
    assert(sw(ps)=='000011')
    foe.action=obj('PalAIActionCombat_Standard',{TargetActor=as[1]})
    pass()
    assert(sw(ps)=='100011','the Pal the foe targets keeps its value; got '..sw(ps))
    foe.action=nil;lists.PalCharacter={}

    -- Under the level: the hit Pal fights back alone.
    _,ps,as=arena({true,true,true,true},{5,10,20,28})
    local slime=wild(5,30)
    lists.PalCharacter={slime};start(LEVEL10);pass()
    assert(sw(ps)=='0000','under the level, nobody hit: nobody; got '..sw(ps))
    assert(smartLines()[1]:find('(under the level): nobody fight back, helpers none',1,true),'line: '..tostring(smartLines()[1]))
    fights(as[3],slime);pass()
    assert(sw(ps)=='0000','a Pal that attacks it unhit is switched off; got '..sw(ps))
    fights(slime,as[3]);pass()
    assert(sw(ps)=='0010','the slime goes for w3: it fights back alone; got '..sw(ps))
    as[3].action=nil;slime.action=nil
    -- A Pal whose own switch is off is never a helper and never turned on; nothing of it is kept on disk.
    _,ps,as=arena({true,true,true,false},{5,10,20,28})
    lists.PalCharacter={wild(20,30)};start(LEVEL10);pass()
    assert(sw(ps)=='0110','w3 and w2 help; w4 (own off) neither helps nor changes; got '..sw(ps))
    assert(not files['MEM/stand-state.txt']:find(' 0\n',1,true),'its own off is not kept')
    -- Two foes: the union.
    _,ps,as=arena({true,true,true,true,true,true},{-28,-20,-5,5,20,28})
    lists.PalCharacter={wild(20,30),wild(21,-30)};start(LEVEL10);pass()
    assert(sw(ps)=='110011','two foes, two helpers at each; got '..sw(ps))
    -- A raid at this base, a human, a boss, a character that cannot be read, a level that cannot be read: the whole base.
    local b0
    b0,ps,as=arena({true,true,true,true},{5,10,20,28})
    lists.PalCharacter={wild(20,30)};start(LEVEL10);pass()
    assert(sw(ps)=='0011','one ordinary foe: capped; got '..sw(ps))
    lists.PalInvaderIncidentBase={incident(b0,1)};pass()
    assert(sw(ps)=='1111','a raid: whole base; got '..sw(ps))
    lists.PalInvaderIncidentBase={};pass()
    assert(sw(ps)=='0011','the raid is over')
    lists.PalCharacter={wild(20,30),character('human',1,25)};pass()
    assert(sw(ps)=='1111','a human: whole base; got '..sw(ps))
    assert(smartLines()[#smartLines()]:find('whole base fights (a human or other non-Pal)',1,true),'reason in the log: '..smartLines()[#smartLines()])
    for _,cid in ipairs{'RAID_Anubis','BOSS_Anubis'} do
        lists.PalCharacter={wild(20,30,cid)};pass()
        assert(sw(ps)=='1111','a boss ('..cid..'): whole base; got '..sw(ps))
    end
    local summoned=wild(20,30);summoned.StaticCharacterParameterComponent={SpawnedCharacterType=6}
    lists.PalCharacter={summoned};pass()
    assert(sw(ps)=='1111','a raid boss by its spawn type: whole base; got '..sw(ps))
    local broken=character('broken',20,30);function utility:IsPlayerOrOtomo(c)if c.kind=='broken' then error('stale') end;return c.kind=='player' or c.kind=='otomo' end
    lists.PalCharacter={broken};pass()
    assert(sw(ps)=='1111','a character that cannot be read: whole base; got '..sw(ps))
    function utility:IsPlayerOrOtomo(c)return c.kind=='player' or c.kind=='otomo' end
    local blind=wild(20,30);blind.CharacterParameterComponent.param.GetLevel=function()return nil end
    lists.PalCharacter={blind};pass()
    assert(sw(ps)=='1111','a level that cannot be read: whole base; got '..sw(ps))
    lists.PalCharacter={wild(20,30)};pass()
    assert(sw(ps)=='0011','an ordinary one again: capped')
    -- Reads that fail never throw: actors that are gone, a controller that errors, a damage component that is missing.
    for _,a in ipairs(as) do a.GetController=function()error('stale')end end
    as[1].alive=false
    pass()
    assert(sw(ps)=='0011','stale reads degrade to the helpers already kept; got '..sw(ps))
    assert(#errors==0,table.concat(errors,' | '))

    -- (the work pass reads the Pals' actors for the groups, so the reads are counted on the fight pass alone)
    -- The default (level 1): nothing is read, nothing changes. Only "ignore Lucky Pals" set: the old rule, nothing read either.
    _,ps,as=arena({true,true,true},{5,10,20})
    lists.PalCharacter={wild(20,30),wild(3,25)};actorReads=0
    start({resetToVanilla=false});fightOnly()
    assert(sw(ps)=='111' and actorReads==0,'the default: nothing changes, no worker read; got '..sw(ps)..','..actorReads)
    assert(#smartLines()==0,'and nothing to say')
    local lucky=wild(40,30);lucky.CharacterParameterComponent.param.lucky=true
    lists.PalCharacter={lucky};start({resetToVanilla=false,standIgnoreLuckyPals=true});fightOnly()
    assert(sw(ps)=='000' and actorReads==0,'only Lucky ignored: the base holds; got '..sw(ps)..','..actorReads)
    lists.PalCharacter={lucky,wild(20,30)};fightOnly()
    assert(sw(ps)=='111' and actorReads==0,'any other foe: every Pal its own value; got '..sw(ps))
    -- resetToVanilla puts everything back.
    lists.PalCharacter={wild(20,30)};start(LEVEL10);pass()
    E.config={resetToVanilla=true};pass()
    assert(sw(ps)=='111','reset: own values back; got '..sw(ps))
    assert(#errors==0,table.concat(errors,' | '))

    for k in pairs(lists) do lists[k]=nil end
    for k,v in pairs(keepLists) do lists[k]=v end
    files={};X=new();logs={}
end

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
lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(b1),stand(b2,'BaseCampWorkHard02')}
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
for _,l in ipairs(logs) do if l:find('fight',1,true) and not l:find('smart defence',1,true) then fightLines=fightLines+1 end end
assert(fightLines>=2 and fightLines<20,'a few log lines, got '..fightLines)
assert(#errors==0,table.concat(errors,' | '))
print('PASS: Monitoring Stand: fight filter, raids, breaks, SAN rest, groups, own values kept and put back')

-- Groups (2026-12-10): the wire, the guild check, the store and the marker on each Pal.
do
    -- The wire: A = mark + group, B..D = instance A..C; signed ids compare as unsigned.
    local g=X.encode({A=-5,B=7,C=-2147483648,D=9},3)
    assert(g.A==0x47475303 and g.B==-5 and g.C==7 and g.D==-2147483648,'encode')
    local index,inst=X.decode(g)
    assert(index==3 and inst[1]==0xFFFFFFFB and inst[2]==7 and inst[3]==0x80000000,'decode')
    assert(X.decode({A=0x47475354,B=1,C=2,D=3})==nil,'the probe mark is no group')
    assert(X.decode({A=0x47475300,B=1,C=2,D=3})==nil and X.decode({A=0x47475307,B=1,C=2,D=3})==nil,'groups 1..6 only')
    assert(X.decode({A=0x47475301,B=1,C=nil,D=3})==nil and X.decode({A=12,B=1,C=2,D=3})==nil,'not ours')
    assert(X.decode({A=0x47475301+0x100000000,B=1,C=2,D=3})==1,'a 64-bit view of the same 32 bits')
    -- A Pal's actor: components as UE4SS gives them, a replicated actor.
    local function actor()
        local a=obj('actor',{bReplicates=true,components={},flushes=0,updates=0})
        function a:K2_GetComponentsByClass()local out={};for i,c in ipairs(self.components) do out[i]={get=function()return c end} end;return out end
        function a:FlushNetDormancy()self.flushes=self.flushes+1 end
        function a:ForceNetUpdate()self.updates=self.updates+1 end
        function a:AddComponentByClass()
            local owner=self
            local c=obj('component',{RelativeLocation={X=0,Y=0,Z=0},replicated=false})
            function c:SetMobility()end;function c:SetComponentTickEnabled()end;function c:SetVisibility()end;function c:SetHiddenInGame()end
            function c:K2_SetRelativeLocation(l)self.RelativeLocation={X=l.X,Y=l.Y,Z=l.Z}end
            function c:SetIsReplicated(v)self.replicated=v end
            function c:GetOwner()return owner end
            function c:K2_DestroyComponent()self.alive=false
                for i,x in ipairs(owner.components) do if x==self then table.remove(owner.components,i) break end end end
            self.components[#self.components+1]=c
            return c
        end
        return a
    end
    local function palWorker()
        local w,p=worker(true)
        w.Handle.actor=actor()
        function w.Handle:TryGetIndividualActor()return self.actor end
        return w,p
    end
    local guildA,guildB={A=71,B=0,C=0,D=1},{A=72,B=0,C=0,D=1}
    local function sender(guild)
        local id=guild
        local g=obj('guild');function g:GetId()return id end
        local controller=obj('controller',{PlayerState=obj('state',{GuildBelongTo=g})})
        local transmitter=obj('transmitter');function transmitter:GetOwner()return controller end
        local net=obj('net');function net:GetOwner()return transmitter end
        return net
    end
    local w6,p6=palWorker();local w7,p7=palWorker();local w8=palWorker()
    local ancient=base({w6,w7},{GetGroupIdBelongTo=function()return guildA end})
    local wooden=base({w8},{GetGroupIdBelongTo=function()return guildA end})
    lists.PalBaseCampModel={ancient,wooden}
    lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(ancient,'BaseCampWorkHard03'),stand(wooden)}
    lists.PalCharacter={};lists.PalInvaderIncidentBase={}
    E.config={resetToVanilla=false,standGroupBreakHours={C={13}}}
    clockHour=13;X=new();pass()
    local function shown(w)
        local c=w.Handle.actor.components[1]
        return c and X.componentGroup(c)
    end
    local function count(w)
        local c=w.Handle.actor.components[1]
        return c and select(2,X.componentGroup(c))
    end
    assert(shown(w6)==1 and shown(w7)==1 and shown(w8)==1,'every stand shows group A')
    assert(count(w6)==6 and count(w8)==3 and X.groupCount(2)==4 and X.groupCount(0)==0,'with its stand\'s count: A-F, A-C, A-D')
    local function said(text) for _,l in ipairs(logs) do if l:find(text,1,true) then return true end end end
    assert(said('stand tier 3, groups A to F, 2 Pal(s) marked') and said('stand tier 1, groups A to C, 1 Pal(s) marked'),'each base says its stand and markers')
    assert(w6.Handle.actor.components[1].replicated and #w6.Handle.actor.components==1,'one replicated marker')
    local function ask(net,w,index)
        local id=w.Handle.ID.InstanceId
        return X.request(net,X.encode({A=id.A,B=id.B,C=id.C,D=id.D},index),clock)
    end
    assert(ask(sender(guildA),w6,3)==true,'the base guild moves its Pal to C')
    assert(shown(w6)==3 and X.groupOf('',X.key(w6.Handle.ID.InstanceId))=='C','shown and kept at once')
    assert(files['MEM/stand-state.txt']:find('group '..X.key(w6.Handle.ID.InstanceId)..' C',1,true),'C on disk')
    assert(ask(sender(guildB),w7,2)==false and shown(w7)==1,'another guild cannot move it')
    assert(ask(sender(guildA),w8,4)==false and shown(w8)==1,'D is past the wooden stand\'s three groups')
    assert(ask(sender(guildA),w8,3)==true and shown(w8)==3,'C is within them')
    assert(ask(sender(guildA),w8,1)==true and shown(w8)==1,'and back to A')
    assert(X.request(obj('lonely net'),X.encode(w7.Handle.ID.InstanceId,2),clock)==false,'no readable guild: refused')
    pass()
    assert(offs(p6)=='1,2,3,4,5,6,7,8,9,10,11,12,13,14' and offs(p7)=='','group C takes its break at 13:00, A works')
    assert(#w6.Handle.actor.components==1,'the marker is reused, not added again')
    -- After a restart the group comes back from the file.
    X=new();clockHour=14;pass()
    assert(X.groupOf('',X.key(w6.Handle.ID.InstanceId))=='C' and shown(w6)==3,'C after a restart')
    assert(ask(sender(guildA),w6,1)==true and not files['MEM/stand-state.txt']:find('\ngroup ',1,true),'A is not written')
    -- A respawned actor gets a new marker.
    w6.Handle.actor=actor();pass();assert(shown(w6)==1,'a new actor gets its marker')
    -- A lesser stand: a group past its count counts as A, kept on disk for the better stand's return.
    assert(ask(sender(guildA),w7,5)==true and shown(w7)==5,'E at the ancient stand')
    lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(ancient,'BaseCampWorkHard02'),stand(wooden)};pass()
    local id7=X.key(w7.Handle.ID.InstanceId)
    assert(shown(w7)==1 and count(w7)==4 and X.groupOf('',id7,2)=='A','E counts as A at the High Quality stand')
    assert(X.groupOf('',id7)=='E' and #w7.Handle.actor.components==1,'kept on disk, the marker updated in place')
    assert(ask(sender(guildA),w7,5)==false and ask(sender(guildA),w7,4)==true and shown(w7)==4,'E refused there, D taken')
    assert(ask(sender(guildA),w7,5)==false,'still refused')
    lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(ancient,'BaseCampWorkHard03'),stand(wooden)};pass()
    assert(shown(w7)==4 and count(w7)==6,'the ancient stand back: D, out of six')
    -- A base that lost its stand: markers removed, no requests.
    lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(wooden)};pass()
    assert(#w6.Handle.actor.components==0 and #w7.Handle.actor.components==0,'no stand: markers removed')
    assert(ask(sender(guildA),w7,2)==false,'and no group requests there')
    -- resetToVanilla: no marker and no change.
    lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(ancient,'BaseCampWorkHard03'),stand(wooden)}
    E.config={resetToVanilla=true};pass()
    assert(#w7.Handle.actor.components==0 and ask(sender(guildA),w7,2)==false,'reset: no markers, no groups')
    E.config={resetToVanilla=false}
end
assert(#errors==0,table.concat(errors,' | '))
print('PASS: stand groups: wire, guild check, store on disk, markers with each stand\'s count (3, 4, 6), respawn, lesser stand, lost stand, reset')

-- Settings per base (2026-12-11): the wire, the guild and fingerprint checks, the store, the precedence,
-- two bases driving the passes apart, and the four records on each base's Palbox.
do
    local OPS=X.OPS
    local function said(text,from)for i=from or 1,#logs do if logs[i]:find(text,1,true) then return true end end end
    -- Wire: signed parts round trip; today's decoder reads none of these.
    local id={A=-5,B=7,C=-2147483648,D=-9}
    local fp=X.fingerprint(id)
    assert(fp==(0xFFFFFFFB~7~0x80000000~0xFFFFFFF7) and fp>=0x80000000 and fp>=0 and fp<=0xFFFFFFFF,'fingerprint: the four u32 parts xor-ed')
    assert(X.fingerprint({A=1,B=2,C=3})==nil,'an unreadable id has no fingerprint')
    assert(X.fingerprint({A=1+2^32,B=2,C=3,D=4})==(1~2~3~4),'a 64-bit view of the same parts')
    local samples={{'minFightLevel',99},{'minFightLevel',1},{'ignoreLucky',true},{'ignoreLucky',false},{'restSanity',0},{'restSanity',95},
        {'breakHours',0xFFFFFF},{'breakHours',0},{'breakHours',{[1]=true,[24]=true}},{'groupHours',0x123456,6},{'groupHours',0,1}}
    for _,sample in ipairs(samples) do
        local field,value,group=sample[1],sample[2],sample[3]
        local g=X.encodeSetting(field,fp,value,group)
        assert(g.A==X.MARK+OPS[field] and g.B<0 and g.D==(group or 0),'layout of '..field)
        local d=X.decodeSetting(g)
        local want=type(value)=='boolean' and (value and 1 or 0) or type(value)=='table' and X.mask(value) or value
        assert(d and d.field==field and d.fingerprint==fp and d.value==want and d.group==group,'round trip of '..field)
        assert(X.decode(g)==nil,'today\'s decode reads nothing of op '..field)
        local view={A=g.A+2^32,B=g.B,C=g.C,D=g.D}
        assert(X.decodeSetting(view) and X.decode(view)==nil,'a 64-bit view of the same parts')
    end
    for op=0x10,0x14 do assert(X.decode({A=X.MARK+op,B=1,C=2,D=3})==nil,'op '..op..' is no group') end
    assert(X.encodeSetting('breakHours',0xFFFFFFFF,5).B==-1,'the fingerprint goes signed')
    assert(not pcall(X.encodeSetting,'minFightLevel',1,100) and not pcall(X.encodeSetting,'minFightLevel',1,0)
        and not pcall(X.encodeSetting,'restSanity',1,96) and not pcall(X.encodeSetting,'breakHours',1,0x1000000)
        and not pcall(X.encodeSetting,'groupHours',1,0,7) and not pcall(X.encodeSetting,'groupHours',1,0)
        and not pcall(X.encodeSetting,'minFightLevel',1,5,1) and not pcall(X.encodeSetting,'nothing',1,5),'encode refuses what the server would')
    local function raw(op,c,d,b)return {A=X.MARK+op,B=b or 1,C=c,D=d or 0} end
    for _,bad in ipairs({raw(0x10,0),raw(0x10,100),raw(0x11,2),raw(0x12,96),raw(0x13,0x1000000),raw(0x13,-1),raw(0x14,0,0),
            raw(0x14,0,7),raw(0x10,5,1),raw(0x13,5,2)}) do
        local d,why=X.decodeSetting(bad)
        assert(d==nil and why,'out of range: op '..(bad.A&0xFF)..' value '..bad.C)
    end
    assert(X.decodeSetting(raw(0x16,1))==nil and select(2,X.decodeSetting(raw(0x16,1)))==nil and X.decodeSetting({A=0x47475354,B=1,C=2,D=3})==nil
        and X.decodeSetting({A=0x47475301,B=1,C=2,D=3})==nil and X.decodeSetting({A=12,B=1,C=2,D=3})==nil,'not ours, or a later op: ignored without a reason')
    assert(X.mask({[1]=true,[24]=true})==0x800001 and X.mask({})==0 and X.mask(nil)==0,'hour mask')
    local back=X.hourSet(0x800005)
    assert(back[1] and back[3] and back[24] and not back[2] and not back[4] and X.mask(back)==0x800005,'mask and set agree')

    -- Fixtures: guild A owns a1 (ancient stand), a2 (wooden); guild B owns b1 (iron). Each has a Palbox.
    for k in pairs(files) do files[k]=nil end
    E.range=dofile(root..'src/range.lua')
    E.preview=dofile(root..'src/preview.lua')(withUtil(E))
    local scene='Class /Script/Engine.SceneComponent'
    local function palbox(b)
        local concrete=obj('concrete',{BaseCampId=b.key})
        local model=obj('model');function model:GetConcreteModel()return concrete end
        local box=obj('palbox',{bReplicates=true,components={},created=0,sets=0,destroyed=0})
        function box:GetModel()return model end
        function box:IsA()return true end
        function box:FlushNetDormancy()end;function box:ForceNetUpdate()end
        function box:K2_GetComponentsByClass()local out={};for i,c in ipairs(self.components) do out[i]={get=function()return c end} end;return out end
        function box:AddComponentByClass(_,manual,transform,defer)
            assert(manual and not defer,'never alter the native root')
            self.created=self.created+1
            local owner=self
            local c=obj('record',{RelativeLocation=struct({X=transform.Translation.X,Y=transform.Translation.Y,Z=transform.Translation.Z}),RelativeScale3D={X=1,Y=1,Z=1}})
            function c:GetClass()return {GetFullName=function()return scene end} end
            function c:GetOwner()return owner end
            function c:SetMobility()end;function c:SetComponentTickEnabled()end;function c:SetVisibility()end;function c:SetHiddenInGame()end
            function c:SetRelativeScale3D()end;function c:SetIsReplicated()end
            function c:K2_SetRelativeLocation(l)owner.sets=owner.sets+1;self.RelativeLocation=struct({X=l.X,Y=l.Y,Z=l.Z}) end
            function c:K2_DestroyComponent(o)assert(o==owner);self.alive=false;owner.destroyed=owner.destroyed+1
                for i,x in ipairs(owner.components) do if x==self then table.remove(owner.components,i) break end end end
            self.components[#self.components+1]=c
            return c
        end
        return box
    end
    local function locations(box)local out={};for i,c in ipairs(box.components) do out[i]=c.RelativeLocation end;return out end
    local guildA,guildB={A=71,B=0,C=0,D=1},{A=72,B=0,C=0,D=1}
    local function sender(guild)
        local g=obj('guild');function g:GetId()return guild end
        local controller=obj('controller',{PlayerState=obj('state',{GuildBelongTo=g})})
        local transmitter=obj('transmitter');function transmitter:GetOwner()return controller end
        local net=obj('net');function net:GetOwner()return transmitter end
        return net
    end
    local function owned(guild,id,slots)return base(slots,{key=id,GetGroupIdBelongTo=function()return guild end}) end
    local wa1,pa1=worker(true);local wa2,pa2=worker(true);local wa3,pa3=worker(true)
    local a1=owned(guildA,{A=0x11111111,B=-7,C=3,D=-9},{wa1,wa2})
    local a2=owned(guildA,{A=100,B=2,C=3,D=4},{wa3})
    local b1=owned(guildB,{A=300,B=5,C=6,D=7},{})
    local box1,box2,box3=palbox(a1),palbox(a2),palbox(b1)
    local ka1,ka2,kb1=X.key(a1.key),X.key(a2.key),X.key(b1.key)
    local function standing(...)
        local out={}
        for _,s in ipairs({...}) do out[#out+1]=stand(s[1],s[2]) end
        lists.PalMapObjectBaseCampPassiveWorkHardModel=out
    end
    local ALL3={{a1,'BaseCampWorkHard03'},{a2},{b1,'BaseCampWorkHard02'}}
    lists.PalBaseCampModel={a1,a2,b1};standing(table.unpack(ALL3))
    lists.BP_BuildObject_PalBoxV2_C={box1,box2,box3};lists.PalCharacter={};lists.PalInvaderIncidentBase={}
    clockHour=13
    E.config={resetToVanilla=false,standMinFightLevel=10,standGroupBreakHours={A={3}}}
    X=new()
    local function set(net,b,field,value,group,fingerprint)
        return X.settingRequest(net,X.encodeSetting(field,fingerprint or X.fingerprint(b.key),value,group),clock)
    end
    local function hours(...)local s={};for _,h in ipairs({...}) do s[h]=true end;return s end

    -- Precedence: a player's value for the base > config.lua > the game's own value.
    local cur=X.current(ka1)
    assert(cur.minFightLevel==10 and cur.ignoreLucky==false and cur.restSanity==30 and X.mask(cur.groupHours.A)==X.mask(hours(3)),'nothing set: config.lua')
    assert(set(sender(guildA),a1,'minFightLevel',20)==true,'the base\'s guild sets its level')
    assert(X.current(ka1).minFightLevel==20 and X.current(ka2).minFightLevel==10 and X.current(kb1).minFightLevel==10,'only that base changed')
    E.config={resetToVanilla=false}
    assert(X.current(ka1).minFightLevel==20 and X.current(ka2).minFightLevel==1 and X.current(ka2).restSanity==30
        and X.current(ka2).ignoreLucky==false and next(X.current(ka2).breakHours)==nil and next(X.current(ka2).groupHours.A)==nil,'no config either: the game\'s own values')
    E.config={resetToVanilla=false,standMinFightLevel=10,standGroupBreakHours={A={3}},standBreakHours={5}}
    assert(X.current(kb1).breakHours[5] and X.current(ka2).breakHours[5],'config hours for a base nobody set')
    local lines=0;for _ in files['MEM/stand-state.txt']:gmatch('level [^\n]+')do lines=lines+1 end
    assert(lines==1 and files['MEM/stand-state.txt']:find('level '..ka1..' 20',1,true),'one line on disk for the base')
    local logged=#logs
    assert(set(sender(guildA),a1,'minFightLevel',20)==true and #logs==logged,'the same value again: accepted, kept, not logged twice')
    assert(set(sender(guildA),a1,'minFightLevel',21)==true and said('base '..ka1..': minimum fight level set to 21 by guild',logged),'one log line per change')

    -- Who may: the base's guild only, the right fingerprint, exactly one base.
    logged=#logs
    assert(set(sender(guildB),a1,'minFightLevel',50)==false and X.current(ka1).minFightLevel==21,'another guild cannot')
    assert(set(sender(guildA),b1,'minFightLevel',50)==false and X.current(kb1).minFightLevel==10,'nor a base of another guild')
    assert(set(sender(guildA),a1,'minFightLevel',50,nil,X.fingerprint(a1.key)~1)==false and X.current(ka1).minFightLevel==21,'a wrong fingerprint')
    assert(X.settingRequest(obj('lonely net'),X.encodeSetting('minFightLevel',fp,5),clock)==false,'no readable guild')
    assert(said('refused',logged),'refusals are logged')
    local refusals=#logs
    set(sender(guildB),a1,'minFightLevel',50);set(sender(guildB),a1,'minFightLevel',50)
    assert(#logs==refusals,'a repeated refusal is not logged again')
    assert(set(sender(guildB),b1,'minFightLevel',33)==true and X.current(kb1).minFightLevel==33,'guild B sets its own base')
    -- Two bases of one guild with the same fingerprint: refused, neither changes.
    local c1=owned(guildA,{A=5,B=0,C=0,D=0},{});local c2=owned(guildA,{A=0,B=5,C=0,D=0},{})
    assert(X.fingerprint(c1.key)==X.fingerprint(c2.key),'fixture: a collision')
    lists.PalBaseCampModel={a1,a2,b1,c1,c2};standing(table.unpack(ALL3),{c1},{c2})
    clock=clock+61;logged=#logs   -- a refusal is logged once a minute per guild
    assert(set(sender(guildA),c1,'minFightLevel',60)==false and X.current(X.key(c1.key)).minFightLevel==10 and X.current(X.key(c2.key)).minFightLevel==10
        and said('several bases',logged),'a collision is refused, loudly')
    assert(set(sender(guildA),a1,'minFightLevel',22)==true,'the others still work')
    lists.PalBaseCampModel={a1,a2,b1};standing(table.unpack(ALL3))
    assert(X.settingRequest(sender(guildA),X.encodeSetting('minFightLevel',X.fingerprint(c1.key),60),clock)==false,'a base gone is not a match')

    -- Tiers and ranges: SAN rest from the iron stand; a group within the stand's count; nothing past a range.
    assert(set(sender(guildA),a2,'restSanity',40)==false and X.current(ka2).restSanity==30 and not files['MEM/stand-state.txt']:find('rest '..ka2,1,true),'no SAN rest at the wooden stand')
    assert(set(sender(guildA),a1,'restSanity',40)==true and X.current(ka1).restSanity==40,'the ancient stand')
    assert(set(sender(guildB),b1,'restSanity',0)==true and X.current(kb1).restSanity==0,'the iron stand, 0 = off')
    assert(set(sender(guildA),a2,'groupHours',X.mask(hours(4)),4)==false,'group D is past the wooden stand\'s three')
    assert(set(sender(guildA),a2,'groupHours',X.mask(hours(4)),3)==true and X.current(ka2).groupHours.C[4],'group C is within')
    assert(set(sender(guildB),b1,'groupHours',X.mask(hours(2)),5)==false and set(sender(guildB),b1,'groupHours',X.mask(hours(2)),4)==true,'the iron stand has four')
    assert(set(sender(guildA),a1,'groupHours',X.mask(hours(6,7)),6)==true and X.current(ka1).groupHours.F[6] and X.current(ka1).groupHours.F[7],'the ancient stand has six')
    assert(X.settingRequest(sender(guildA),raw(0x10,100,0,X.fingerprint(a1.key)),clock)==false and X.settingRequest(sender(guildA),raw(0x12,96,0,X.fingerprint(a1.key)),clock)==false
        and X.current(ka1).minFightLevel==22 and X.current(ka1).restSanity==40,'ranges are checked on the server too')
    assert(set(sender(guildA),a1,'ignoreLucky',true)==true and X.current(ka1).ignoreLucky and not X.current(ka2).ignoreLucky,'Lucky, per base')
    -- An empty set kept on purpose is not an absent one; both come back from disk after a restart.
    assert(set(sender(guildA),a2,'breakHours',0)==true and set(sender(guildA),a1,'breakHours',X.mask(hours(12,13)))==true,'hours')
    assert(set(sender(guildA),a1,'groupHours',0,1)==true,'group A explicitly empty')
    local file=files['MEM/stand-state.txt']
    assert(file:find('hours '..ka2..' -\n',1,true) and file:find('hours '..ka1..' 12,13\n',1,true) and not file:find('hours '..kb1,1,true),'"-" is kept, an absent line is not written')
    assert(file:find('hoursA '..ka1..' -\n',1,true) and file:find('hoursC '..ka2..' 4\n',1,true) and file:find('hoursF '..ka1..' 6,7\n',1,true),'group hours lines')
    local function snapshot(k)
        local c=X.current(k)
        local out={c.minFightLevel,tostring(c.ignoreLucky),c.restSanity,X.mask(c.breakHours)}
        for _,g in ipairs(X.GROUPS) do out[#out+1]=X.mask(c.groupHours[g]) end
        return table.concat(out,',')
    end
    local before={snapshot(ka1),snapshot(ka2),snapshot(kb1)}
    X=new()
    assert(snapshot(ka1)==before[1] and snapshot(ka2)==before[2] and snapshot(kb1)==before[3],'everything back after a restart')
    assert(X.current(ka2).breakHours[5]==nil and X.current(kb1).breakHours[5],'empty on purpose beats config, absent takes config')
    assert(X.current(ka1).groupHours.A[3]==nil and X.current(ka2).groupHours.A[3],'group A: empty on purpose at a1, config at a2')
    -- An older build's file, and lines that make no sense, load as today.
    files['MEM/stand-state.txt']='; old\ngroup 1:2:3:4 C\nlevel '..ka2..' 0\nlevel '..ka2..' x\nlucky '..ka2..' 7\nrest '..ka2..' 96\nhours '..ka2..' 1,25,3\nhoursG '..ka2..' 1\nlevel '..kb1..' 15\nhours '..kb1..' 0\nhoursB '..kb1..' 25,26\n'
    X=new()
    assert(X.groupOf('','1:2:3:4')=='C' and X.current(ka2).minFightLevel==10 and X.current(ka2).restSanity==30 and not X.current(ka2).ignoreLucky,'bad values are skipped')
    assert(X.current(ka2).breakHours[1] and X.current(ka2).breakHours[3] and not X.current(ka2).breakHours[25] and X.current(kb1).minFightLevel==15,'good ones kept')
    local config=X.settings(E.config)
    assert(X.mask(X.current(kb1).breakHours)==X.mask(config.breakHours) and X.mask(X.current(kb1).groupHours.B)==X.mask(config.groupHours.B),'an hours line with no hour in 1..24 is skipped, not an empty set')
    -- A save that fails changes nothing.
    failWrites=true
    assert(set(sender(guildB),b1,'minFightLevel',70)==false and X.current(kb1).minFightLevel==15,'no disk, no change')
    failWrites=false
    assert(set(sender(guildB),b1,'minFightLevel',70)==true and X.current(kb1).minFightLevel==70)
    E.config.resetToVanilla=true
    assert(set(sender(guildB),b1,'minFightLevel',71)==false and X.current(kb1).minFightLevel==70,'resetToVanilla refuses')
    E.config.resetToVanilla=false
    for k in pairs(files) do files[k]=nil end
    X=new();E.config={resetToVanilla=false,standMinFightLevel=10,standGroupBreakHours={A={3}}}

    -- Two bases, two sets of settings: the passes use each base's own.
    local low=character('wild',15,30)
    lists.PalCharacter={low}
    assert(set(sender(guildA),a1,'minFightLevel',20)==true and set(sender(guildA),a1,'breakHours',X.mask(hours(13)))==true,'a1: level 20, break at 13')
    local function allow(p)return p.SaveParameter.WorkSuitabilityOptionInfo.bAllowBaseCampBattle end
    pass()
    assert(allow(pa1)==false and allow(pa2)==false and allow(pa3)==true,'a level 15 Pal: a1 (min 20) holds, a2 (config 10) fights')
    assert(set(sender(guildA),a2,'minFightLevel',16)==true and set(sender(guildA),a1,'minFightLevel',5)==true,'swap the levels')
    pass()
    assert(allow(pa1)==true and allow(pa2)==true and allow(pa3)==false,'now a2 (min 16) holds and a1 (min 5) fights')
    assert(offs(pa1)=='1,2,3,4,5,6,7,8,9,10,11,12,13,14' and offs(pa2)==offs(pa1) and offs(pa3)=='','13:00: a1 takes its break, a2 works')
    lists.PalCharacter={}
    assert(set(sender(guildA),a2,'breakHours',X.mask(hours(13)))==true and set(sender(guildA),a1,'breakHours',0)==true,'swap the breaks')
    pass()
    assert(offs(pa1)=='' and offs(pa3)=='1,2,3,4,5,6,7,8,9,10,11,12,13,14','a1 works, a2 breaks')

    -- The five records on each Palbox.
    local function read(box)return X.readRecords(locations(box)) end
    local r1=read(box1)
    local want=X.current(ka1)
    assert(#box1.components==5 and box1.created==5 and #box2.components==5 and #box3.components==5,'five records per base, made once')
    assert(r1 and r1.tier==3 and read(box2).tier==1 and read(box3).tier==2,'each base\'s tier')
    assert(r1.minFightLevel==want.minFightLevel and r1.ignoreLucky==want.ignoreLucky and r1.restSanity==want.restSanity
        and X.mask(r1.breakHours)==X.mask(want.breakHours),'the head says what the server uses')
    for _,g in ipairs(X.GROUPS) do assert(X.mask(r1.groupHours[g])==X.mask(want.groupHours[g]),'group '..g) end
    assert(read(box2).minFightLevel==16 and X.mask(read(box2).breakHours)==X.mask(hours(13)),'a2 shows its own')
    for _,box in ipairs({box1,box2,box3}) do
        for _,at in ipairs(locations(box)) do
            assert(at.Z>=12000000 and at.Z<12000640 and at.X<2^24 and at.Y<2^24 and at.X%1==0 and at.Y%1==0,'exact integers, Z in the stand range')
        end
    end
    -- In place: an idle pass writes nothing; a change bumps the revision on the same components.
    local first,sets,made=box1.components[1],box1.sets,box1.created
    pass();pass()
    assert(box1.sets==sets and box1.created==made and box1.components[1]==first,'idle: nothing written, nothing added')
    local rev,rev2=r1.revision,read(box2).revision
    assert(set(sender(guildA),a1,'minFightLevel',6)==true)
    assert(read(box1).revision==(rev+1)%128 and read(box1).minFightLevel==6 and box1.created==made and box1.components[1]==first,'a change: same records, next revision')
    assert(read(box2).revision==rev2 and read(box3).minFightLevel==10,'the other bases did not move')
    local at2=rev2
    for i=1,130 do set(sender(guildA),a1,'minFightLevel',i%2==0 and 7 or 8) end
    assert(read(box1).revision==(rev+1+130)%128 and read(box2).revision==at2 and read(box1).minFightLevel==7,'the revision wraps at 128 and stays per base')
    -- A tier change shows too (the iron stand loses its better one).
    standing({a1,'BaseCampWorkHard02'},{a2},{b1,'BaseCampWorkHard02'});pass()
    assert(read(box1).tier==2 and box1.created==made,'the tier follows the stand')
    standing(table.unpack(ALL3));pass()
    -- A reader waits while the records disagree or are missing.
    local list=locations(box1)
    local function copy(l)local out={};for i,at in ipairs(l) do out[i]={X=at.X,Y=at.Y,Z=at.Z} end;return out end
    local torn=copy(list);torn[3].Z=torn[3].Z+1
    local s1,why=X.readRecords(torn)
    assert(s1==nil and why=='revisions','revisions disagree: wait')
    local headless={};for _,at in ipairs(copy(list)) do if at.Z<12000128 then else headless[#headless+1]=at end end
    s1,why=X.readRecords(headless);assert(s1==nil and why=='head','no head: wait')
    local short=copy(list);table.remove(short,4)
    assert(X.readRecords(short)==nil and X.readRecords({})==nil and X.readRecords(nil)==nil,'a record missing: wait')
    local twin=copy(list);twin[5]={X=twin[2].X+1,Y=twin[2].Y,Z=twin[2].Z}
    assert(X.readRecords(twin)==nil,'two different records for one place: wait')
    local mixed=copy(list);mixed[#mixed+1]={X=14000,Y=14500,Z=441050};mixed[#mixed+1]={X=0,Y=3,Z=4747001}
    assert(X.readRecords(mixed) and X.readRecords(mixed).revision==read(box1).revision,'the preview\'s records and a Pal\'s marker are skipped')
    local bad=copy(list);bad[1].X=bad[1].X+(1<<17)
    assert(X.readRecords(bad)==nil,'a head with bits we do not know')
    local fake=X.records(X.settings({}),1,127)
    assert(X.readRecords(fake).revision==127 and not pcall(X.records,X.settings({}),1,128) and not pcall(X.records,X.settings({}),0,0),'records: revision 0..127, tier 1..3')
    local all=X.settings({standMinFightLevel=99,standRestSanity=95,standIgnoreLuckyPals=true,standBreakHours={1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24}})
    all.groupHours.F=X.hourSet(0xFFFFFF)
    local top=X.readRecords(X.records(all,3,127))
    assert(top and top.minFightLevel==99 and top.restSanity==95 and top.ignoreLucky and X.mask(top.breakHours)==0xFFFFFF and X.mask(top.groupHours.F)==0xFFFFFF,'the largest values')
    for _,at in ipairs(X.records(all,3,127)) do assert(at.X<2^24 and at.Y<2^24 and at.Z<2^24) end
    -- A reload adopts the records already on the Palbox.
    local boxes={box1,box2,box3};local count=0;for _,b in ipairs(boxes) do count=count+b.created end
    X=new();pass()
    local after=0;for _,b in ipairs(boxes) do after=after+b.created end
    assert(after==count and #box1.components==5,'a new instance finds its records again')
    -- A lost stand, a reset and a base that went take the records off.
    standing({a2},{b1,'BaseCampWorkHard02'});pass()
    assert(#box1.components==0 and #box2.components==5 and #box3.components==5,'no stand, no records, and the others stay')
    assert(set(sender(guildA),a1,'minFightLevel',9)==false,'no stand, no request')
    standing(table.unpack(ALL3));pass()
    assert(#box1.components==5 and read(box1).minFightLevel==X.current(ka1).minFightLevel,'the stand back: the records back, from the kept values')
    E.config.resetToVanilla=true;pass()
    assert(#box1.components==0 and #box2.components==0 and #box3.components==0,'reset: every record off')
    E.config.resetToVanilla=false;pass()
    assert(#box1.components==5,'and back')
    lists.PalBaseCampModel={a2,b1};pass()
    assert(#box1.components==0 and #box2.components==5,'a base that went')
    lists.PalBaseCampModel={a1,a2,b1};pass()
    -- A Palbox that is not replicated costs the log one line, not the passes.
    box1.bReplicates=false;for i=#box1.components,1,-1 do box1.components[i]:K2_DestroyComponent(box1) end
    local errs=#errors;pass();assert(#errors==errs+1,'one guarded failure, the passes go on')
    errors={}
    box1.bReplicates=true;pass();assert(#box1.components==5)
    -- A reload with resetToVanilla set, or after a stand was lost: the new instance takes off what the last one left.
    E.config.resetToVanilla=true;X=new();pass()
    assert(#box1.components==0 and #box2.components==0 and #box3.components==0,'reset set before a reload: every record off')
    E.config.resetToVanilla=false;pass();assert(#box1.components==5,'and back')
    standing({a2},{b1,'BaseCampWorkHard02'});X=new();pass()
    assert(#box1.components==0 and #box2.components==5 and #box3.components==5,'a stand lost before a reload: its records off, the others kept')
    standing(table.unpack(ALL3));pass();assert(#box1.components==5)
    -- Group markers and the group wire stay as they were.
    assert(X.decode(X.encode({A=1,B=2,C=3,D=4},2))==2,'group wire unchanged')
    assert(#errors==0,table.concat(errors,' | '))
end
print('PASS: settings per base: wire, guild and fingerprint checks, tiers, store with "-", precedence, per-base passes, records on the Palbox')

-- The hook's one entry: a glyph request (op 0x22) goes to the glyphs after the colours, and its answer, false too, is final.
do
    local X2=new()
    local seen={}
    E.colors={onRequest=function(_,g) seen[#seen+1]='colors';if g.A==0x47475320 then return true end end}
    E.glyph={onRequest=function(_,g) seen[#seen+1]='glyph';if g.A==0x47475322 then return false end end}
    assert(X2.onRequest({},{A=0x47475320,B=1,C=1,D=0})==true and table.concat(seen,',')=='colors','a colour request stops at the colours')
    seen={}
    assert(X2.onRequest({},{A=0x47475322,B=1,C=1,D=0})==false and table.concat(seen,',')=='colors,glyph','a glyph request goes to the glyphs, a refusal is final')
    seen={}
    local before=#errors
    X2.onRequest({},{A=0x47475301,B=1,C=2,D=3})
    assert(table.concat(seen,',')=='colors,glyph' and #errors==before,'a group request passes both and goes on to the stand')
    E.colors,E.glyph=nil,nil
    -- with no glyph module (an older main.lua) a glyph message is just not a stand message
    local ok=pcall(X2.onRequest,{},{A=0x47475322,B=1,C=1,D=0})
    assert(ok,'no glyph module: no error')
end
print('PASS: the stand hook routes glyph requests after the colours')

-- Eat their fill: a base's share raises the meals of its own Pals only, never below the game's, and nothing else.
do
    local s0=X.settings({})
    assert(s0.eatFill==50,'default: the game\'s rule, 50')
    assert(X.settings({standEatFill=120}).eatFill==95 and X.settings({standEatFill=-3}).eatFill==50 and X.settings({standEatFill=0}).eatFill==50 and X.settings({standEatFill='x'}).eatFill==50,'eat fill 50..95')
    assert(X.eatTarget(50,280,80)==nil and X.eatTarget(51,200,80)==102,'50 is the game\'s rule; above it raises the meal')
    assert(X.eatTarget(0,380,80)==nil and X.eatTarget(90,380,80)==342,'off: nothing; 90 % of 380: 342 points')
    assert(X.eatTarget(90,380,400)==nil and X.eatTarget(30,100,80)==nil,'never lower than the meal\'s own value')
    assert(X.eatTarget(100,100,80)==95 and X.eatTarget(90,nil,80)==nil and X.eatTarget(90,0,80)==nil and X.eatTarget(90,0/0,80)==nil,'capped at 95 %; a stomach unread: nothing')
    -- The wire and the records.
    local g=X.encodeSetting('eatFill',12345,90)
    local d=X.decodeSetting(g)
    assert(g.A==0x47475315 and d.field=='eatFill' and d.value==90,'op 0x15')
    assert(not pcall(X.encodeSetting,'eatFill',12345,96) and X.decodeSetting({A=0x47475315,B=1,C=96,D=0})==nil,'96 refused')
    local s90=X.settings({standEatFill=90})
    local recs=X.records(s90,1,5)
    assert(#recs==5 and recs[5].X==90 and recs[5].Y==0 and recs[5].Z==12000000+4*128+5,'the meals record')
    assert(X.readRecords(recs).eatFill==90,'read back')
    local old={recs[1],recs[2],recs[3],recs[4]}
    assert(X.readRecords(old).eatFill==50,'a 0.2.7 server (four records): the game\'s rule')
    local torn={recs[1],recs[2],recs[3],recs[4],{X=90,Y=0,Z=recs[5].Z+1}}
    local r,why=X.readRecords(torn);assert(r==nil and why=='revisions','the meals record at another revision: wait')
    r,why=X.readRecords({recs[1],recs[2],recs[3],recs[4],{X=96,Y=0,Z=recs[5].Z}});assert(r==nil and why=='meals','a share past 95: refused')
    r,why=X.readRecords({recs[1],recs[2],recs[3],recs[4],{X=90,Y=1,Z=recs[5].Z}});assert(r==nil and why=='meals','a meals record with a Y: refused')
    assert(X.readRecords(recs).meals==true and X.readRecords(old).meals==false,'meals tells whether the server shows the record')
    assert(X.recordIndex({X=90,Y=0,Z=12000000+4*128})==4 and X.recordIndex({X=0,Y=0,Z=12000000+5*128})==nil,'k 4 read, past it not')
    -- A base with two Pals at a wooden stand, and a Pal of no base; each with a meal under way.
    local Xe=new()
    E.config={resetToVanilla=false}
    local function eater(maxStomach,name)
        local slot,param=worker(true)
        function param:GetMaxFullStomach()return maxStomach end
        param.SaveParameter.CharacterID={ToString=function()return name end}
        local comp=obj('component');function comp:GetIndividualParameter()return param end
        local pawn=obj('pawn',{CharacterParameterComponent=comp})
        local controller=obj('controller');function controller:K2_GetPawn()return pawn end
        local actions=obj('actions');function actions:GetOuter()return controller end
        local meal=obj('meal',{HungeryParameter={RecoverSatietyTo=80,EatMaxNum=10}})
        function meal:GetOuter()return actions end
        return slot,param,meal
    end
    local sa,pa,ma=eater(380,'Ronin_Dark')
    local sb,pb,mb=eater(150,'KendoFrog_Dark')
    local _,_,mx=eater(400,'GrassMammoth')
    local so,_,mo=eater(300,'MopKing')   -- a Pal of another stand base, whose share stays 0
    local b=base({sa,sb})
    local other=base({so})
    local key=X.key(b.key)
    lists.PalBaseCampModel={b,other};lists.PalMapObjectBaseCampPassiveWorkHardModel={stand(b),stand(other)};lists.PalCharacter={};lists.PalInvaderIncidentBase={}
    lists.PalAIActionBaseCampRecoverHungry={ma,mb,mx,mo}
    local function epass()clock=clock+5;Xe.refresh(clock)end
    seededSets.PalAIActionBaseCampRecoverHungry=nil
    epass()
    assert(not seededSets.PalAIActionBaseCampRecoverHungry,'no share anywhere: the meals\' set is never searched')
    assert(ma.HungeryParameter.RecoverSatietyTo==80 and ma.HungeryParameter.EatMaxNum==10 and mb.HungeryParameter.RecoverSatietyTo==80,'off: the game\'s meals')
    assert(Xe.setBase(key,'eatFill',90)==true,'a player sets 90 % at the base')
    clock=clock+60;epass()   -- a base's line goes to the log at most once a minute
    assert(ma.HungeryParameter.RecoverSatietyTo==342 and ma.HungeryParameter.EatMaxNum==99,'Ronin eats to 342 of 380')
    assert(mb.HungeryParameter.RecoverSatietyTo==135 and mb.HungeryParameter.EatMaxNum==99,'the frog to 135 of 150')
    assert(mx.HungeryParameter.RecoverSatietyTo==80 and mx.HungeryParameter.EatMaxNum==10,'a Pal of no stand base: the game\'s meal')
    assert(mo.HungeryParameter.RecoverSatietyTo==80 and mo.HungeryParameter.EatMaxNum==10,'a Pal of another base whose share is 0: the game\'s meal')
    assert(seededSets.PalAIActionBaseCampRecoverHungry,'a share: the work pass seeded the meals\' set')
    local seenLog=false
    for _,l in ipairs(logs) do if l:find('Pals eat until 90% full',1,true) then seenLog=true end end
    assert(seenLog,'the base\'s rule in the log')
    -- The game starts the next meal from its own values: raised again; a meal already higher is left.
    ma.HungeryParameter.RecoverSatietyTo,ma.HungeryParameter.EatMaxNum=80,10
    mb.HungeryParameter.RecoverSatietyTo=149
    clock=clock+1;Xe.refresh(clock)
    assert(ma.HungeryParameter.RecoverSatietyTo==342 and mb.HungeryParameter.RecoverSatietyTo==149,'the next meal raised within a second; never lowered')
    -- Kept on disk and read back.
    assert(files['MEM/stand-state.txt']:find('eat '..key..' 90',1,true),'eat line on disk')
    assert(new().current(key).eatFill==90,'a restart keeps it')
    assert(X.readRecords(X.records(Xe.current(key),1,0)).eatFill==90,'the records say 90')
    -- resetToVanilla: no meal is raised any more.
    E.config.resetToVanilla=true
    epass()
    ma.HungeryParameter.RecoverSatietyTo,ma.HungeryParameter.EatMaxNum=80,10
    clock=clock+1;Xe.refresh(clock)
    assert(ma.HungeryParameter.RecoverSatietyTo==80 and ma.HungeryParameter.EatMaxNum==10,'reset: the game\'s meals')
    E.config.resetToVanilla=false
    -- 0 at the base: off again.
    assert(Xe.setBase(key,'eatFill',0)==true)
    local reads=trackedCalls.PalAIActionBaseCampRecoverHungry or 0
    epass()
    assert(ma.HungeryParameter.RecoverSatietyTo==80,'0: the game\'s rule')
    assert((trackedCalls.PalAIActionBaseCampRecoverHungry or 0)>reads,'no share left: the work pass still reads the set, so its queue drains')
    lists.PalAIActionBaseCampRecoverHungry=nil
    assert(#errors==0,table.concat(errors,' | '))
end
print('PASS: eat their fill: setting, wire 0x15, meals record (0.2.7 servers read as off), raises only its base\'s meals, never lower, kept, reset')
