local root=assert(arg[1])
local A=dofile(root..'src/ascension.lua')
local hooks={}
function RegisterHook(path, pre, post) hooks[path]={pre,post};return 1,2 end
function FName(s) return {ToString=function() return s end} end
function FText(s) return s end
function NotifyOnNewObject() end
local function param(v) return {get=function() return v end} end
local function array(t)
    function t:ForEach(fn) for i,e in ipairs(self) do if fn(i,param(e)) then return end end end
    function t:GetArrayNum() return #self end
    function t:Empty() for i=#self,1,-1 do self[i]=nil end end
    return t
end
local function data(rows)
    return {
        FindRow=function(_,id) return rows[id] end,
        AddRow=function(_,id,r) assert(not rows[id]);rows[id]=r end,
        ForEachRow=function(_,fn) for id,r in pairs(rows) do fn(FName(id),r) end end
    }
end
local base,words,bands={}, {}, {}
local function rank(id)
    local r={LabCategoryWorkSuitability=2,AssignDefineId=FName(id),ResearchSpaceBlueprintClassName=FName('Space')}
    for i=1,4 do r['Material'..i..'_Id']=FName('M'..i);r['Material'..i..'_Count']=i end
    base[id]=r;bands[id]='rank10_'..id
end
for _,r in ipairs(A.rows) do
    rank(r.rank)
    if r.parent~='None' and not A.byId[r.parent:lower()] then rank(r.parent) end
end
local function count(t) local n=0;for _ in pairs(t)do n=n+1 end;return n end
for i=count(base)+1,185 do rank('original'..i) end
base['original185'].EffectType,base['original185'].EffectValue=101,-15
base['original184'].EffectType,base['original184'].EffectValue=101,-20
base.original183.EffectType,base.original183.EffectValue=83,60
base.original182.EffectType,base.original182.EffectValue=84,35
local world,clients=data(base),{}
local d={CharacterID=FName('SheepBall'),ItemId1=FName('Wool'),Rate1=100,min1=50,Max1=60,
    ItemId2=FName('Blueprint_Bow_5'),Rate2=3,min2=1,Max2=1,AreaItemId1=FName('Blueprint_Cap_5'),AreaRate1=80,AreaMin1=1,AreaMax1=1}
local bait={ItemLotteryAddDropPercent=20,EnemyAddDropPercent=20}
local field={ItemSlot1_ProbabilityPercent=100,ItemSlot2_ProbabilityPercent=95,ItemSlot3_ProbabilityPercent=0}
local players={}
local authority=true
local E={root=root,log=function()end,valid=function(x) return x~=nil end,config={},culture=function()return 'en'end,
    runtime={isGuest=function()return not authority end,isAuthority=function()return authority end},
    widgets={maker=function()return {} end},guard=function(_,fn) return true,fn() end,
    stand={senderGuild=function(o)return nil,o.guild end}}
local tables={research=world,words=data(words),drops=data({SheepBall000=d}),baits=data({Worm=bait}),
    utility={IsWildNPC=function(_,p)return p.wild end,GetTrainerPlayer=function(_,p)return p.trainer end}}
E.objects={all=function(k)return k=='PalPlayerState' and players or clients end,find=function(path)
    if path:find('DT_ItemLotteryDataTable') then
        return data({['1']={FieldName=FName('Forest'),SlotNo=2,StaticItemId=FName('Bait'),MinNum=1,MaxNum=1,NumUnit=1,WeightInSlot=1}})
    end
    if path:find('DT_FieldLotteryName') then return data({Forest=field}) end
    if path:find('DT_PalDropItem') then return tables.drops end
    if path:find('DT_FishingBaitItem') then return tables.baits end
    if path:find('PalUtility') then return tables.utility end
    return tables[path]
end}
E.util=dofile(root..'src/util.lua')(E)
E.colors={lab={data='research',text='words',bands=function(_,requested)assert(requested.level==10 and requested.rank=='Handcraft1_6');return bands end,settle=function(t,id,row)base[id]=row end}}
local M=dofile(root..'src/ascension_runtime.lua')(E)
M.field.prepare=function() return true end
M.field.owner=function(concrete) return concrete end
local ui=dofile(root..'src/ascension_ui.lua')(E,M)
local menu={{['Work Type']=1},{['Work Type']=6}}
function menu:GetChildrenCount() return #self end
function menu:GetChildAt(i) return self[i+1] end
assert(ui.entry(menu)==menu[2])
assert(ui.light(0,0.5,1).G==1 and ui.light(2.5,0.5,1).G<1)
M.install();M.load()
assert(count(base)==185+#A.rows and count(words)==#A.rows*2)
local final,parents=0,{}
for _,spec in ipairs(A.rows) do
    local row=base[spec.id]
    assert(row.RequiredResearchId:ToString()==spec.parent)
    if spec.page==A.baseCategory then
        assert(row.AssignDefineId:ToString()=='rank10_'..spec.rank)
        assert(spec.level==10 and spec.parent=='None')
    else
        assert(row.AssignDefineId:ToString()==spec.rank)
    end
    if spec.stage then
        final=final+1
        assert(row.LabCategoryWorkSuitability==(spec.stage<=3 and 6 or 14))
        if spec.parent~='None' then
            assert(base[spec.parent].LabCategoryWorkSuitability==row.LabCategoryWorkSuitability)
        end
    else
        assert(row.LabCategoryWorkSuitability==spec.page);parents[spec.parent]=true
    end
end
assert(parents.GG_Mastery_Handcraft and parents.None and final==7)
assert(base[A.final[4]].EffectType==102 and base[A.final[5]].EffectOptionWorkSuitability==14)
assert(base.GG_Ascension_Genesis.EffectType==77 and base.GG_Ascension_Genesis.EffectValue==100)
assert(base.GG_Ascension_Eden.EffectType==84 and base.GG_Ascension_Eden.EffectValue==135)
assert(base.GG_Ascension_Genesis.RequiredResearchId:ToString()=='None')
assert(base.GG_Ascension_Eden.RequiredResearchId:ToString()=='None')
local function guild(id)
    local rows,byId=array({}),{}
    for name in pairs(base) do
        local row={ResearchId=FName(name),RequiredWorkAmount=100,WorkAmount=0}
        rows[#rows+1]=row;byId[name]=row
    end
    local g={GetId=function()return {A=id,B=0,C=0,D=1} end, Lab={ResearchRepInfoArray={Items=rows}}}
    clients[#clients+1]=g
    return g,byId
end
local a,rows=guild(1)
local b,other=guild(2)
local function try(g,id,structure)
    local bytes=array({#id+1,0,0,0})
    for c in id:gmatch('.') do bytes[#bytes+1]=c:byte();bytes[#bytes+1]=0 end
    bytes[#bytes+1]=0;bytes[#bytes+1]=0
    M.beforeStart(param({BuildObjectId=FName(structure or (A.byId[id:lower()] and M.field.id or "Lab")),GetBaseCampModelBelongTo=function() return {GetGroupIdBelongTo=function()return g:GetId() end} end}),nil,param({Bytes=bytes}))
    return #bytes>0
end
assert(not try(a,A.mastery[1],'Lab') and try(a,A.mastery[1],M.field.id))
assert(not try(a,'Watering1',M.field.id))
assert(not try(a,A.final[1]) and try(a,'Watering1'))
local f1,f2,f3,b1,b2=table.unpack(A.final)
assert(base[b1].RequiredResearchId:ToString()=='None')
assert(base[b2].RequiredResearchId:ToString()=='None')
assert(not try(a,b1,'Lab') and not try(a,b1,M.field.id))
for name,row in pairs(rows)do
    local spec=A.byId[name:lower()]
    if not spec then row.WorkAmount=100
    elseif not spec.stage then other[name].WorkAmount=100 end
end
-- Neither Labor alone nor Field alone is enough for Hyper.
for _,g in ipairs({a,b}) do
    assert(not try(g,f1) and not try(g,b1,'Lab'))
end
for name,row in pairs(rows)do if not A.stage(name) then row.WorkAmount=100 end end
rows[A.fishing].WorkAmount=99
assert(not try(a,b1,'Lab') and not try(a,f1))
rows[A.fishing].WorkAmount=100
local extra={ResearchId=FName('GG_Color_Late'),RequiredWorkAmount=10,WorkAmount=9}
table.insert(a.Lab.ResearchRepInfoArray.Items,extra)
assert(not try(a,f1) and not try(a,b1,'Lab'))
extra.WorkAmount=10
assert(try(a,f1) and try(a,b1,'Lab') and not try(a,b1,'Other'))
table.remove(a.Lab.ResearchRepInfoArray.Items)
local function effect(value)
    return {EffectType=101,EffectValue=value,EffectOption={WorkSuitability=0}}
end
local function fill(g,...)
    local items=array({...})
    function items:IsValid()return true end
    g.Lab.ResearchEffectRepInfoArray={Items=items}
    return items
end
local speed,otherSpeed=effect(-0.35),effect(-0.35)
local rewards={EffectType=102,EffectValue=1.35}
fill(a,speed,rewards)
fill(b,otherSpeed)
M.refresh()
assert(speed.EffectValue==-0.35)
rows[b1].WorkAmount=100
assert(try(a,b2,'Lab') and not try(a,b2,M.field.id) and try(a,f1))
for _=1,10 do M.refresh() end
assert(math.abs(speed.EffectValue+0.675)<0.00001 and otherSpeed.EffectValue==-0.35 and rewards.EffectValue==1.35)
local dup=fill(a,effect(-0.35),effect(-0.35))
M.refresh()
assert(dup[1].EffectValue==-0.35 and dup[2].EffectValue==-0.35)
for _,v in ipairs({-0.20,-0.36,-0.8,0.0})do
    local changed=fill(a,effect(v))
    M.refresh()
    assert(changed[1].EffectValue==v)
end
speed=effect(-0.35)
fill(a,speed)
M.refresh()
assert(math.abs(speed.EffectValue+0.675)<0.00001)
rows[b1].WorkAmount=0
for _,row in pairs(other)do row.WorkAmount=0 end
local full=M.progress(a,true)
assert(full.count==9 and full.stage==0 and A.bait(95,full)==100)
for n=1,9 do
    local total=0
    for draw=0,99 do total=total+A.quantity(1,{count=n,stage=0},draw) end
    assert(total==100+n*2)
end
local hatch=effect(0.60)
hatch.EffectType=83
local otherHatch=effect(0.60)
otherHatch.EffectType=83
fill(b,otherHatch)
-- Each existing save subset must enable only its own effects. Try the
-- actual pre-start hook for all projects, including requests to the wrong lab.
for mask=0,15 do
    local function done(j) return mask & (1 << (j-4)) ~= 0 end
    for j=4,7 do rows[A.final[j]].WorkAmount=done(j) and 100 or 0 end
    local duration,incubation=effect(-0.35),effect(0.60)
    incubation.EffectType=83
    fill(a,duration,incubation)
    M.refresh();M.refresh()
    assert(math.abs(duration.EffectValue-(done(4) and -0.675 or -0.35))<1e-5)
    assert(math.abs(incubation.EffectValue-(done(6) and 2.2 or 0.60))<1e-5)
    for j=4,7 do
        local id=A.final[j]
        assert(try(a,id,'Lab')==not done(j))
        assert(not try(a,id,M.field.id))
    end
end
for j=4,7 do rows[A.final[j]].WorkAmount=0 end
fill(a,speed,rewards,hatch)
for i,id in ipairs(A.final) do
    local lab=i<=3 and M.field.id or 'Lab'
    assert(try(a,id,lab) and not try(a,id,i<=3 and 'Lab' or M.field.id))
    rows[id].WorkAmount=100
    local p=M.progress(a,true)
    M.refresh(); M.refresh()
    assert(math.abs(hatch.EffectValue-(i>=6 and 2.2 or 0.60))<1e-5 and otherHatch.EffectValue==0.60)
    assert(p.stage==math.min(i,3) and (i<=3 or p.labor[id]))
    assert(not try(a,id,lab))
end
local baits=tables.baits
tables.baits=nil
M.refresh()
players[1]={PlayerId=3,GuildBelongTo=a}
local open=hooks['/Script/Pal.PalMapObjectTreasureBoxModel:RequestOpen_ServerInternal']
local rewards=0
local inv={AddItem_ServerInternal=function(_,id,count)
    assert(id:ToString()=='Bait' and count==1)
    rewards=rewards+1
end}
players[1].GetInventoryData=function()return inv end
players[2]={PlayerId=4,GuildBelongTo=b,GetInventoryData=function()error('wrong guild')end}
local slot={IsEmpty=function()return false end,GetItemId=function()return {StaticId=FName('Money')} end}
local bag={Num=function()return 1 end,Get=function(_,i)assert(i==0);return slot end}
local box={CachedFieldLotteryName=FName('Forest'),bOpened=false,GetAddress=function()return 7 end,
    GetItemContainerModule=function()return {GetContainer=function()return bag end} end}
for _,id in ipairs({4,9,3}) do
    box.bOpened=false
    open[1](param(box),param(id))
    assert(field.ItemSlot2_ProbabilityPercent==95 and rewards==0)
    box.bOpened=true
    open[2](param(box))
end
assert(rewards==1 and field.ItemSlot2_ProbabilityPercent==95)
open[1](param(box),param(3));open[2](param(box))
assert(rewards==1)
local kill=hooks['/Script/Pal.PalUtility:DropItem_FromEnemyDeath']
local fish=hooks['/Script/Pal.PalNetworkFishingComponent:FinishCutscene_ToServer']
local wild={wild=true,CharacterParameterComponent={IndividualParameter={SaveParameter={CharacterID=FName('sheepball')}}}}
local player={PlayerState={GuildBelongTo=a}}
local partner={trainer=player}
local function before(actor)kill[1](nil,param(wild),param(actor))end
before(partner)
assert(d.min1==118 and d.Rate1==100 and d.Rate2==6 and d.AreaRate1==100)
before({PlayerState={GuildBelongTo=b}})
assert(d.min1==50 and d.AreaRate1==80)
kill[2]();assert(d.min1==118)
kill[2]();assert(d.min1==50 and d.Rate2==3 and d.AreaRate1==80)
tables.baits=baits
M.refresh()
fish[1](param({guild=a}));assert(bait.ItemLotteryAddDropPercent==100 and bait.EnemyAddDropPercent==20)
fish[2]();assert(bait.ItemLotteryAddDropPercent==20)
authority=false
before(player);assert(d.min1==50);kill[2]()
authority=true
wild.wild=false;before(player);assert(d.min1==50);kill[2]()
wild.wild=true
before(player);M.load();assert(d.min1==50 and d.Rate2==3)
table.remove(a.Lab.ResearchRepInfoArray.Items)
assert(not M.progress(a,true))
print('Ascension: rows, guild gate, mastery rounding, both drop areas, nested calls and map reset passed')
