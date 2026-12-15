-- Structure health on a fake game: no save, no game files.
local root=assert(arg[1],'pass mod root with trailing slash')
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local Range=dofile(root..'src/range.lua')
local errors,logs={},{}
local serial=0
local function obj(name,t)
    serial=serial+1;t=t or {};t.alive=true;t.name=t.name or (name..serial)
    function t:IsValid()return self.alive end
    function t:GetFullName()return self.name end
    function t:HasAnyFlags()return self.template==true end
    return t
end
local function g(n) return {A=n,B=0,C=0,D=0} end
local ZERO=g(0)
local function base(n,level,extra)
    local b=obj('base',{id=g(n),level=level,authority=true})
    function b:GetId()return self.id end
    function b:GetLevel()return self.level end
    function b:IsAvailable()return self.available~=false end
    for k,v in pairs(extra or {}) do b[k]=v end
    return b
end
-- A structure: its HP pair, the base it belongs to and the master data id of its kind.
local function structure(owner,max,current,kind)
    return obj('structure',{BaseCampIdBelongTo=owner and owner.id or ZERO,Hp={MaxValue=max,CurrentValue=current or max},
        MapObjectMasterDataId={ToString=function() return kind or 'Wood_Fence' end}})
end
local lists={}
local master={Wood_Fence=2500,Stone_Wall=10000}
local tableReadable=true
local utility={GetMasterDataTables=function()
    assert(tableReadable,'master data unreadable')
    return {MapObjectDataTable={FindRow=function(_,id) return master[id] and {Hp=master[id]} or nil end}}
end}
local E={range=Range,config={resetToVanilla=false}}
E.valid=function(o)return o and o:IsValid()end
E.guard=function(_,fn)local ok,err=pcall(fn);if not ok then errors[#errors+1]=err end;return ok end
E.log=function(m)logs[#logs+1]=m end
local cap=350
local scans=0
E.runtime={isAuthority=function(b)return b.authority~=false end,levels=function()return 35 end,
    policy=function()return {maxStructureHealthBonusPercent=cap} end}
E.objects={find=function()return utility end,all=function(name)
    assert(name~='PalMapObjectModel','the map objects are read in slices (records/keep), never in one list')
    return lists[name] or {}
end,records=function(name)
    if name=='PalMapObjectModel' then scans=scans+1 end
    local list={}
    for _,o in ipairs(lists[name] or {}) do list[#list+1]={object=o,name=o:GetFullName()} end
    return list
end,keep=function(_,record) return E.valid(record.object) and record.object:GetFullName()==record.name end}
local function new()return dofile(root..'src/structure_health.lua')(withUtil(E))end
local X=new()
local clock=1000
local function pass(seconds)clock=clock+(seconds or 5);X.refresh(clock)end

-- Level 35 at the default cap: +350%, 2500 becomes 11250; a damaged one keeps its share.
local b35=base(1,35)
local fence=structure(b35,2500)
local wall=structure(b35,10000,5000,'Stone_Wall')
local outside=structure(nil,2500)
lists.PalBaseCampModel={b35};lists.PalMapObjectModel={fence,wall,outside}
pass()
assert(fence.Hp.MaxValue==11250 and fence.Hp.CurrentValue==11250,'full fence x4.5')
assert(wall.Hp.MaxValue==45000 and wall.Hp.CurrentValue==22500,'half wall stays half')
assert(outside.Hp.MaxValue==2500,'a structure outside every base is not changed')
assert(logs[#logs]=='structure health: 2 of 2 structure(s) set to their base bonus',tostring(logs[#logs]))
-- Nothing changed: no new scan until a change or the safety pass.
local before=scans
for _=1,10 do pass() end
assert(scans==before,'no scan without a change')
X.changed();pass();assert(scans==before+1,'a new structure brings one pass')
pass(120);assert(scans==before+2,'a safety pass after two minutes')
print('PASS: +350% at level 35 from each structure\'s own native max, damage keeps its share, outside untouched, passes only on change')

-- A level change rescales from native, never from the raised value; current keeps its share.
b35.level=1
pass()
assert(fence.Hp.MaxValue==2750 and wall.Hp.MaxValue==11000 and wall.Hp.CurrentValue==5500,'level 1: +10%')
b35.level=35;pass()
assert(fence.Hp.MaxValue==11250 and wall.Hp.CurrentValue==22500,'back to level 35')
-- A reload: the game brings the structure back native with the same share (667/2500 for 3000/11250).
fence.Hp.CurrentValue=3000;X.changed();pass()
assert(fence.Hp.MaxValue==11250 and fence.Hp.CurrentValue==3000,'nothing to do while raised')
local reloaded=structure(b35,2500,667);reloaded.name=fence.name
lists.PalMapObjectModel={reloaded,wall,outside};X.changed();pass()
assert(reloaded.Hp.MaxValue==11250 and reloaded.Hp.CurrentValue==3002,'after a reload: raised again, share kept, got '..reloaded.Hp.CurrentValue)
-- A destroyed structure (0 HP) is not brought back; a sliver stays at least 1.
local broken=structure(b35,2500,0);local sliver=structure(b35,2500,1)
lists.PalMapObjectModel={reloaded,wall,outside,broken,sliver};X.changed();pass()
assert(broken.Hp.CurrentValue==0 and broken.Hp.MaxValue==11250,'0 HP stays 0')
assert(sliver.Hp.CurrentValue==5,'1 of 2500 becomes 5 of 11250')
print('PASS: level changes rescale from native; reloads and damage keep their share; 0 HP stays 0')

-- Off: cap 0 or reset brings every structure back to native with its share; back on raises again.
cap=0;pass()
assert(reloaded.Hp.MaxValue==2500 and reloaded.Hp.CurrentValue==667,'cap 0: native again, share kept')
assert(wall.Hp.MaxValue==10000 and wall.Hp.CurrentValue==5000)
cap=350;pass();assert(wall.Hp.MaxValue==45000)
E.config.resetToVanilla=true;pass();assert(wall.Hp.MaxValue==10000,'reset: native')
E.config.resetToVanilla=false;pass();assert(wall.Hp.MaxValue==45000)
-- A structure that leaves the base (or whose base disappears) goes back to native.
wall.BaseCampIdBelongTo=ZERO;X.changed();pass()
assert(wall.Hp.MaxValue==10000 and wall.Hp.CurrentValue==5000,'left the base: native again')
wall.BaseCampIdBelongTo=b35.id;X.changed();pass();assert(wall.Hp.MaxValue==45000)
b35.available=false;pass()
assert(wall.Hp.MaxValue==10000,'an unavailable base gives its structures back their native HP')
b35.available=true;pass();assert(wall.Hp.MaxValue==45000)
print('PASS: cap 0, reset, leaving a base and a vanished base all restore native HP with its share')

-- Never on a client, a raid arena or another guild's base it does not own; a client never scans.
X=new();scans=0
local client=base(2,35,{authority=false});local raid=base(3,35,{bTemporary=true})
local c1,r1=structure(client,2500),structure(raid,2500)
lists.PalBaseCampModel={client,raid};lists.PalMapObjectModel={c1,r1}
pass();pass()
assert(c1.Hp.MaxValue==2500 and r1.Hp.MaxValue==2500,'client and raid arena untouched')
assert(scans==0,'a machine that owns no base never scans the structures')
print('PASS: clients, raid arenas and unowned bases are untouched, and a client never scans')

-- Native comes from the structure itself before the first write, never from a raised value, and
-- the game's map object master data plays no part (it says 500 for a fence that loads with 2500).
X=new();logs={}
local b=base(4,10);local s=structure(b,3000,1500,'Wood_Fence')
lists.PalBaseCampModel={b};lists.PalMapObjectModel={s}
pass()
assert(s.Hp.MaxValue==6000 and s.Hp.CurrentValue==3000,'+100% at level 10 from the loaded 3000, not from master data')
b.level=11;pass()
assert(s.Hp.MaxValue==6300 and s.Hp.CurrentValue==3150,'rescaled from the recorded native, not from 6000')
for _=1,5 do X.changed();pass() end
assert(s.Hp.MaxValue==6300,'repeated passes never compound')
assert(#errors==0,table.concat(errors,' | '))
print('PASS: native is each structure\'s loaded max, recorded once and reused; passes never compound')

-- A start level: nothing up to it, then an even climb to the cap at the last level; start 1 is the old rule.
do
    local start
    E.runtime.policy=function() return {maxStructureHealthBonusPercent=cap,structureStartLevel=start} end
    for _,case in ipairs({{1,1},{1,35},{5,5},{5,6},{5,20},{5,35},{34,34},{34,35}}) do
        start=case[1]
        X=new();logs={}
        local owner=base(7,case[2]);local fence=structure(owner,2500,2500,'Wood_Fence')
        lists.PalBaseCampModel={owner};lists.PalMapObjectModel={fence}
        pass()
        assert(fence.Hp.MaxValue==math.floor(2500*(100+Range.structureHealthBonus(case[2],350,35,case[1]))/100+0.5),'structure start '..case[1]..' level '..case[2])
    end
    start=5
    X=new()
    local early,late=base(8,5),base(9,6)
    local a1,a2=structure(early,2500,2500,'Wood_Fence'),structure(late,2500,2500,'Wood_Fence')
    lists.PalBaseCampModel={early,late};lists.PalMapObjectModel={a1,a2}
    pass()
    assert(a1.Hp.MaxValue==2500 and a2.Hp.MaxValue==2800,'no bonus at the start level itself, the first one after it')
    E.runtime.policy=function()return {maxStructureHealthBonusPercent=cap} end
end


-- A build brings only its new models, not the whole world; the full walk stays for the first pass, a changed key,
-- a map load and the safety pass. The values are the same ones a full walk gives.
do
    E.runtime.policy=function()return {maxStructureHealthBonusPercent=cap} end
    X=new();logs={};errors={}
    local owner=base(20,35)
    local old1,old2=structure(owner,2500),structure(owner,10000,5000,'Stone_Wall')
    lists.PalBaseCampModel={owner};lists.PalMapObjectModel={old1,old2}
    scans=0
    pass();assert(scans==1,'the first pass walks everything')
    -- A new fence: queued with its object, applied at the next refresh, without a walk.
    local fresh=structure(owner,2500)
    lists.PalMapObjectModel={old1,old2,fresh}
    X.changed(fresh)
    assert(fresh.Hp.MaxValue==2500,'nothing is read in the notification')
    pass();assert(scans==1,'a new model does not walk the world')
    assert(fresh.Hp.MaxValue==11250 and fresh.Hp.CurrentValue==11250,'the new fence gets its base bonus')
    assert(logs[#logs]=='structure health: 1 of 1 structure(s) set to their base bonus',tostring(logs[#logs]))
    pass();assert(scans==1 and fresh.Hp.MaxValue==11250,'a queue is applied once')
    -- The same values as a full walk gives.
    local twin=structure(owner,2500);lists.PalMapObjectModel={twin}
    local w=new();w.refresh(5000)
    assert(twin.Hp.MaxValue==fresh.Hp.MaxValue and twin.Hp.CurrentValue==fresh.Hp.CurrentValue,'incremental and full walk agree')
    -- A model that does not know its base yet is looked at again at the next refreshes, a few times.
    scans=1
    local late=structure(nil,2500);lists.PalMapObjectModel={old1,old2,fresh,late}
    X.changed(late);pass();assert(late.Hp.MaxValue==2500 and scans==1,'no base yet: untouched, no walk')
    late.BaseCampIdBelongTo=owner.id
    pass();assert(late.Hp.MaxValue==11250 and scans==1,'its base arrived: applied at the next refresh, no walk')
    local never=structure(nil,2500);lists.PalMapObjectModel={old1,old2,fresh,late,never}
    X.changed(never);for _=1,3 do pass() end
    never.BaseCampIdBelongTo=owner.id;pass()
    assert(never.Hp.MaxValue==2500 and scans==1,'a model without a base stops being retried after a few refreshes')
    -- A class default or template announced in play is not read; a model whose id is not a whole id waits like one with no base
    -- (seen in game, 13 Dec: a part read as userdata stopped the guid). Neither logs an error.
    local template=structure(owner,2500);template.template=true
    X.changed(template);pass();assert(template.Hp.MaxValue==2500 and scans==1,'a template is not changed')
    local odd=structure(owner,2500);odd.BaseCampIdBelongTo={A=newproxy and newproxy() or io.stdout,B=0,C=0,D=0}
    X.changed(odd);pass();assert(odd.Hp.MaxValue==2500 and #errors==0,'a part that is not a number: no error, untouched')
    odd.BaseCampIdBelongTo=owner.id;pass();assert(odd.Hp.MaxValue==11250 and scans==1,'and its base is read at the next refresh')
    -- A destroyed model in the queue is dropped quietly.
    local gone=structure(owner,2500);X.changed(gone);gone.alive=false;pass()
    assert(scans==1 and #errors==0,table.concat(errors,' | '))
    -- A changed key (a level) walks everything; the safety pass and a map load do too.
    owner.level=34;pass();assert(scans==2,'a changed bonus walks every model')
    X.forget();pass();assert(scans==3,'a map load walks every model once')
    pass(120);assert(scans==4,'the safety pass still walks every model')
    -- A queue past its cap becomes one walk.
    for _=1,1001 do X.changed(structure(owner,2500)) end
    pass();assert(scans==5,'a flood of new models is one full walk')
    -- A client keeps no queue: it owns no base and never scans.
    X=new();scans=0
    lists.PalBaseCampModel={client};lists.PalMapObjectModel={c1}
    for _=1,2000 do X.changed(c1) end
    pass();pass();assert(scans==0 and c1.Hp.MaxValue==2500,'a client never scans and holds no queue')
end
print('PASS: a build is applied from its queued models without a world walk; full walks stay on the first pass, a changed key, a map load and the safety pass')

-- A visitor (the base glyphs' deeds) sees every model the full walk visits, with or without a base bonus, and each queued
-- model on its pass; a template is not visited. It costs no walk of its own.
do
    X=new();scans=0
    local perfLines={}
    E.perf={start=function(label) return {label=label} end,done=function(label,mark,detail) perfLines[#perfLines+1]=label..' '..detail end}
    local seen={}
    X.onModel(function(model,name) seen[#seen+1]=name end)
    local owner=base(7,20)
    local inside=structure(owner,2500);local outsideOne=structure(nil,2500);local tmpl=structure(owner,2500);tmpl.template=true
    lists.PalBaseCampModel={owner};lists.PalMapObjectModel={inside,outsideOne}
    pass()
    assert(#seen==2 and scans==1,'a full walk visits each model once, base or not: '..#seen)
    seen={}
    X.changed(tmpl);pass()
    assert(#seen==0 and scans==1,'a template in the queue is not visited')
    local fresh=structure(owner,2500);X.changed(fresh);pass()
    assert(#seen==1 and seen[1]==fresh.name and scans==1,'a queued model is visited on its pass, without a walk')
    -- a full walk writes its timing line (perf.txt only; the mark is nil without it)
    E.perf.line=function(text) perfLines[#perfLines+1]=text end
    perfLines={};X.forget();pass()
    assert(perfLines[1]=='structure slice models 2' and perfLines[2]=='structure walk models 2 in 1 slice(s)' and #perfLines==2,
        'a timing line per slice and one per walk: '..table.concat(perfLines,'|'))
    E.perf=nil
    print('PASS: a visitor sees the full walk and queued models, not templates, with no walk of its own')
end

-- A visitor that could not read a queued model yet (the glyphs: a farm whose build id or guild is not set) asks for it again by
-- returning true: the queued pass keeps it for its next refreshes, a few times like a model with no base, and walks nothing.
do
    X=new();scans=0
    local owner=base(8,20)
    lists.PalBaseCampModel={owner};lists.PalMapObjectModel={}
    pass();scans=0
    local ready=false
    local seen=0
    X.onModel(function(model) if model.farm then seen=seen+1;return not ready end end)
    local farm=structure(owner,2500);farm.farm=true
    X.changed(farm);pass()
    assert(seen==1,'visited on its pass')
    pass();assert(seen==2 and scans==0,'not ready: visited again at the next refresh, no walk')
    ready=true;pass();assert(seen==3,'visited a third time')
    pass();assert(seen==3,'ready: not visited again')
    ready=false
    local never=structure(owner,2500);never.farm=true
    X.changed(never);for _=1,5 do pass() end
    assert(seen==6 and scans==0,'a model asked for again stops after a few refreshes: '..seen)
    print('PASS: a visitor asks for a queued model again; the queued pass retries it a few times, with no walk')
end

-- The full walk goes a slice at a time (52-63 ms for 3945 models in one go on PK's server, 15 Dec 2026): the refresh reads the
-- first SLICE models, H.step the next ones while H.busy says models remain; the values are those of a walk in one go.
do
    E.runtime.policy=function()return {maxStructureHealthBonusPercent=cap} end
    X=new();logs={};errors={};scans=0
    local N=X.SLICE
    assert(type(N)=='number' and N>=50 and N<=500,'a slice of a few hundred models')
    local owner=base(30,35)
    local many={}
    for i=1,2*N+50 do many[i]=structure(owner,2500) end
    lists.PalBaseCampModel={owner};lists.PalMapObjectModel=many
    local function raised() local n=0;for _,m in ipairs(many) do if m.Hp.MaxValue==11250 then n=n+1 end end;return n end
    pass()
    assert(scans==1 and raised()==N and X.busy(),'the refresh reads one slice and the walk goes on: '..raised())
    assert(#logs==0,'no line before the walk ends')
    assert(X.step()==true and raised()==2*N,'a step reads the next slice')
    assert(X.step()==false and raised()==2*N+50 and not X.busy(),'the last slice ends the walk')
    assert(logs[#logs]==string.format('structure health: %d of %d structure(s) set to their base bonus',2*N+50,2*N+50),tostring(logs[#logs]))
    assert(X.step()==false,'no walk: a step does nothing')
    -- A refresh while a walk runs does not start another one, and the next walk comes on the safety pass.
    owner.level=34;pass();assert(scans==2 and X.busy(),'a changed level walks again')
    pass();assert(scans==2 and X.busy(),'a refresh during the walk starts no other walk')
    while X.step() do end
    assert(raised()==0 and many[1].Hp.MaxValue==math.floor(2500*(100+Range.structureHealthBonus(34,350,35))/100+0.5),'level 34 everywhere')
    -- A level change in the middle of a walk starts it over at the new bonus: no model keeps the old one.
    owner.level=35;pass();assert(X.busy() and raised()==N)
    owner.level=33;pass();assert(scans==4,'the walk starts over')
    while X.step() do end
    local at33=math.floor(2500*(100+Range.structureHealthBonus(33,350,35))/100+0.5)
    for i,m in ipairs(many) do assert(m.Hp.MaxValue==at33,'model '..i..' at the new level') end
    -- A model built during a walk is in the queue, not in the walk's list: the next refresh's queued pass reads it.
    owner.level=35;pass();assert(X.busy())
    local built=structure(owner,2500);many[#many+1]=built;X.changed(built)
    pass();assert(built.Hp.MaxValue==11250,'built during the walk: read by the queued pass')
    while X.step() do end
    -- A model destroyed during a walk is skipped quietly; a map load drops the walk and walks again.
    owner.level=34;pass();assert(X.busy())
    many[#many].alive=false;many[1].alive=false
    X.forget();assert(not X.busy(),'a map load drops the walk')
    pass();assert(X.busy());while X.step() do end
    assert(#errors==0,table.concat(errors,' | '))
    print('PASS: the full walk reads a slice per step, starts over at a changed level or a map load, and leaves built models to the queue')
end
