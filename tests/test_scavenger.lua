local root=assert(arg[1])
local pre,post
function RegisterHook(path,a,b)
    assert(path:match('TreasureBoxModel:RequestOpen_ServerInternal$'))
    pre,post=a,b
end
function FName(s) return {ToString=function()return s end} end
local function ref(x) return {get=function()return x end} end
local function row(slot,id,weight)
    return {FieldName=FName('Grass'),SlotNo=slot,StaticItemId=FName(id),MinNum=1,MaxNum=5,NumUnit=2,WeightInSlot=weight or 1}
end
local rows={row(1,'Guaranteed'),row(2,'A'),row(2,'B',3),row(3,'Disabled')}
local field={ItemSlot1_ProbabilityPercent=100,ItemSlot2_ProbabilityPercent=25,ItemSlot3_ProbabilityPercent=0}
local indexCount=0
local items={
    ForEachRow=function(_,fn)
        indexCount=indexCount+1
        for i,r in ipairs(rows) do fn(tostring(i),r) end
    end,
    FindRow=function(_,k)return rows[tonumber(k)] end}
local fields={FindRow=function(_,k) if k=='Grass' then return field end end}
local function guid(d)return {A=-10,B=2,C=3,D=d} end
local model={OwnerSpawnerLevelObjectInstanceId=guid(4),MapObjectMasterDataId=FName('TreasureBox')}
local sp={LevelObjectInstanceId=guid(4),SpawnMapObjectId={Key=FName('TreasureBox')},FieldLotteryName={Key=FName('Grass')}}
local sources={{LevelObjectInstanceId=guid(8)},sp}
local original='Money'
local slot={IsEmpty=function()return not original end,GetItemId=function()return {StaticId=FName(original)} end}
local bag={Num=function()return 1 end,Get=function(_,i)assert(i==0);return slot end}
local function chest(addr,key)
    return {CachedFieldLotteryName=FName(key or 'None'),GetAddress=function()return addr end,
        GetActor=function()return {GetModel=function()return model end} end,
        GetItemContainerModule=function()return {GetContainer=function()return bag end} end}
end
local box,other=chest(1),chest(2,'Grass')
local guest,auth=false,true
local grants={}
local inv={AddItem_ServerInternal=function(_,id,num,a,b,c)
    assert(a==false and b==0 and c==true)
    grants[#grants+1]=id:ToString()..num
end}
local player={PlayerId=4,GuildBelongTo={treasure=true},GetInventoryData=function()return inv end}
local players={player,{PlayerId=5,GuildBelongTo={treasure=false}}}
local E={valid=function(o)return o~=nil end,guard=function(_,fn)fn()end,
    runtime={isGuest=function()return guest end,isAuthority=function()return auth end},
    objects={all=function(k)return k=='PalPlayerState' and players or sources end,
        find=function(path)return path:match('DT_ItemLottery') and items or fields end}}
E.util=dofile(root..'src/util.lua')(E)
local S=dofile(root..'src/scavenger.lua')(E,{progress=function(g,fresh)assert(fresh);return g end})
S.install()
local function begin(x,id) pre(ref(x),ref(id or 4)) end
local function finish(x,ok)x.bOpened=ok~=false;post(ref(x))end
local function open(x,id,ok)
    x.bOpened=false
    begin(x,id)
    finish(x,ok)
end
local random=math.random
local roll,pick,quantity,draws=0,0,0,0
math.random=function(lo,hi)
    if lo then assert(lo==0 and hi==2);return quantity end
    draws=draws+1
    return draws==1 and roll or pick
end
open(box,5);open(box,99);open(box,4,false)
guest=true;open(box);guest=false;auth=false;open(box);auth=true
original='B';open(box);original=nil;open(box);original='Money'
sources[3]=sp;open(box);sources[3]=nil
sp.bLotteryByMultiTreasureBoxLotteryParameters=true;open(box);sp.bLotteryByMultiTreasureBoxLotteryParameters=false
sp.SpawnMapObjectId.Key=FName('Other');open(box);sp.SpawnMapObjectId.Key=FName('TreasureBox')
sp.LevelObjectInstanceId=guid(7);open(box);sp.LevelObjectInstanceId=guid(4)
model.OwnerSpawnerLevelObjectInstanceId={A=0,B=0,C=0,D=0};open(box);model.OwnerSpawnerLevelObjectInstanceId=guid(4)
open(chest(1,'Unknown'))
assert(#grants==0 and draws==0)
open(box);begin(box);finish(box)
assert(#grants==1 and grants[1]=='A1')
draws,pick,quantity=0,0.25,2
open(other)
assert(#grants==2 and grants[2]=='B5')
pick=0
box.bOpened=false;begin(box);begin(box);finish(box);finish(box)
assert(#grants==3)
box.bOpened=false;other.bOpened=false;begin(box);begin(other);finish(other);finish(box)
assert(#grants==5)
box.bOpened=false;begin(box);begin(box,5);finish(box);finish(box)
box.bOpened=false;begin(box);finish(other)
box.bOpened=false;begin(box);player.PlayerId=9;finish(box);player.PlayerId=4
assert(#grants==5 and indexCount==1)
box.bOpened=false;begin(box);S.reset();finish(box)
assert(#grants==5)
-- Enumerate equally spaced missing outcomes at 0.1 percentage point resolution.
for _,p in ipairs({0,1,30,250,900,950,1000}) do
    field.ItemSlot2_ProbabilityPercent=p/10
    grants={}
    for i=1,1000-p do
        draws,roll=0,(i-0.5)/(1000-p)
        open(box)
    end
    assert(#grants==(p==0 and 0 or math.min(100,1000-p)))
end
assert(indexCount==2)
math.random=random
print('Scavenger: ownership, original loot, source, weights, quantity, odds, nesting and travel passed')
