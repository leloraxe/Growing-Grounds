local root=assert(arg[1])
local hooks,files={},{}
local fs={}
local deny
function fs.open(path,mode)
    if deny then return nil,'denied',13 end
    local s=files[path]
    if mode=='w' then
        return {write=function(_,v) files[path]=v;return true end,close=function()return true end}
    end
    if not s then return nil,'missing',2 end
    local lines=s:gmatch('([^\n]*)\n')
    return {read=function()return lines() end,lines=function()return lines end,close=function()end}
end
function fs.rename(a,b) files[b],files[a]=files[a],nil;return true end
function fs.remove(a) files[a]=nil end
function RegisterHook(path,pre,post)
    hooks[path:match(':(.+)$')]={pre,post}
    return 1,2
end
local E={root=root,preview={},config={baseShapes=true,baseShapePrice=0,baseShapeDefault='hexagon',baseShapeSizing='enclose'},
    footprint=dofile(root..'src/footprint.lua'),log=function()end,
    valid=function(o)return o and not o.invalid end,guard=function(_,f)return pcall(f) end}
E.util=dofile(root..'src/util.lua')(E)
local function guid(n)return {A=n,B=1,C=2,D=3} end
local host=true
local a={AreaRange=4000,GetId=function()return guid(-8)end,GetGroupIdBelongTo=function()return guid(7)end,
    IsAvailable=function()return true end,GetRange=function(b)return b.AreaRange end,
    GetTransform=function()return {Translation={X=-2000,Y=300}} end}
local g=E.util.guid(a:GetGroupIdBelongTo())
local id=E.util.guid(a:GetId())
local objects={PalBaseCampModel={a},PalMapObjectModel={},PalWorkProgress={}}
E.objects={all=function(k)return assert(objects[k]) end}
E.runtime={baseline=function()return 3500 end,policy=function()return {growthPercentPerLevel=4,maxRangeBonusPercent=100} end,
    isAuthority=function()return host end,dedicatedServer=function()return true end,isDedicated=function()return true end}
E.shapeSync={serve=function()end,read=function()return {shape='square',sizing='enclose',angle=0} end}
local function load()
    E.shapes=dofile(root..'src/shapes.lua')(E,fs)
    E.shapes.install()
    return E.shapes
end
local path=root..'base-shapes.txt'
local s=load()
local choice={shape='octagon',angle=15,sizing='enclose'}
assert(s.active() and not s.hasCustom() and not s.options(a))
local own,boxes={[id]={base=a}},{[id]={}}
s.refresh({},{});s.refresh(own,boxes)
assert(not s.hasCustom(),'streaming an existing Palbox must preserve the circle')
assert(not s.accept(a,choice,'0:0:0:0') and not s.accept(a,choice,'other') and not files[path])
assert(not s.accept(a,{shape='square',sizing='equal',angle=1},g))
E.config.baseShapePerBase=false
assert(not s.accept(a,choice,g))
E.config.baseShapePerBase=true
local function place()
    local hook=hooks.OnCreateMapObjectModelInServer
    local obj={MapObjectMasterDataId={ToString=function()return 'PalBoxV2' end},BaseCampIdBelongTo=guid(-8)}
    hook[1](nil,{get=function()return obj end},{get=function()return {X=-2000,Y=300} end})
    hook[2]()
end
place();s.reset();s.refresh(own,boxes)
assert(not s.hasCustom(),'no pending placements survive a world change')
local function busy()
    objects.PalBaseCampModel[2]={IsAvailable=function()return false end}
    place()
    s.refresh(own,boxes)
    assert(not s.hasCustom(),'a second Palbox is still under construction')
end
busy()
assert(s.accept(a,{shape='circle',sizing='equal',angle=0},g))
objects.PalBaseCampModel[2]=nil
s.refresh(own,boxes)
assert(not s.hasCustom(),'a manual choice cancels the pending default')
busy()
s.refresh({}, {})
objects.PalBaseCampModel[2]=nil
s.refresh(own,boxes)
assert(not s.hasCustom(),'do not retry after the target disappears')
busy()
objects.PalBaseCampModel[2]=setmetatable({GetId=function()return guid(43) end},{__index=a})
s.refresh(own,boxes)
objects.PalBaseCampModel[2]=nil
s.refresh(own,boxes)
assert(not s.hasCustom(),'a confirmed overlap stops the retry')
E.config.baseShapePerBase=false
busy()
s.refresh(own,boxes)
objects.PalBaseCampModel[2]=nil
s.refresh(own,boxes)
assert(s.choice(a).shape=='hexagon','retry the locked default after construction')
E.config.baseShapePerBase=true
assert(s.accept(a,{shape='circle',sizing='equal',angle=0},g))
place();s.refresh(own,{})
assert(not s.hasCustom(),'wait for the new box')
s.refresh(own,boxes)
assert(s.choice(a).shape=='hexagon' and s.custom(id))
assert(s.accept(a,choice,g) and s.hasCustom())
choice.angle=45
assert(s.choice(a).angle==15)
local previous=files[path]
deny=true
assert(not s.accept(a,choice,g) and previous==files[path] and s.choice(a).angle==15)
deny=false
s=load()
assert(s.choice(a).angle==15 and s.choice(a).shape=='octagon')
for _,name in ipairs(E.footprint.names()) do
    for _,sizing in ipairs({'equal','enclose','inside'}) do
        local c={shape=name,sizing=sizing,angle=30}
        assert(s.accept(a,c,g))
        local fp=E.footprint.new(name,4000,sizing,30)
        assert(math.abs(a:GetRange()-fp.scale)<1e-5)
        assert(math.abs(s.nativeRadius(a,s.radius(a))-a:GetRange())<1e-5)
        assert(math.abs(s.radius(a)-4000)<1e-5)
        if name~='circle' then
            local live=s.visible(a)
            assert(math.abs(live.area-fp.area)<1e-4 and math.abs(live.reach-fp.reach)<1e-5)
        end
        s=load()
        assert(math.abs(s.radius(a)-4000)<1e-5)
    end
end
local r=a:GetRange()
deny=true
assert(not s.accept(a,{shape='triangle',sizing='inside',angle=0},g))
assert(a:GetRange()==r and s.choice(a).shape=='capsule')
deny=false
files[path]=previous
s=load()
a.AreaRange=4000
host=false
assert(not s.accept(a,choice,g) and s.visible(a):contains(3900,3900))
host=true
files[path..'.bak'],files[path]=files[path],nil
s=load()
assert(s.custom(id) and s.choice(a).angle==15)
assert(s.accept(a,{shape='circle',angle=0,sizing='equal'},g) and not s.hasCustom())
files[path]='broken\n'
assert(not load().active() and files[path]=='broken\n')
files[path]=previous
E.config.baseShapes=false
hooks.RequestBuild_ToServer=nil
s=load()
assert(not s.active() and not s.options(a) and s.choice(a).shape=='circle' and not s.visible(a))
assert(not hooks.RequestBuild_ToServer)
host=false
assert(s.visible(a) and hooks.RequestBuild_ToServer)
local previouslyInstalled=hooks.RequestBuild_ToServer
assert(s.visible(a) and hooks.RequestBuild_ToServer==previouslyInstalled)
host=true
E.config.baseShapes=true;E.config.resetToVanilla=true
assert(not load().active() and files[path]==previous)
print('PASS: shape persistence, new placements, authority, travel, backup recovery and safe defaults')

-- Only the player who confirms the change pays. Mimic the native void
-- disposal call and fail one stack to test exact compensation.
E.config.resetToVanilla=false
E.config.baseShapePrice=nil
files[path],files[path..'.bak']=nil,nil
a.AreaRange=4000
local stacks,requests,refunds={400,600},0,0
local function money() return stacks[1]+stacks[2] end
local bag={Num=function()return 2 end}
function bag:Get(i)
    return {
        IsEmpty=function() return stacks[i+1]==0 end,
        GetItemId=function() return {StaticId={ToString=function() return 'Money' end}} end,
        GetStackCount=function() return stacks[i+1] end,
        GetSlotId=function() return {ContainerId={ID=guid(76)},SlotIndex=i} end
    }
end
local inv={}
function FName(k) assert(k=='Money');return k end
function inv:CountItemNum64(k) assert(k=='Money');return money() end
function inv:TryGetContainerFromStaticItemID(k,out) assert(k=='Money');out.OutContainer=bag;return true end
function inv:AddItem_ServerInternal(k,n)
    assert(k=='Money' and n>0)
    refunds=refunds+n
    stacks[1]=stacks[1]+n
end
local tx={GetAddress=function()return 77 end}
local net={GetOwner=function()return tx end}
local refuseStack
function tx:GetItem() return net end
function net:RequestDispose_ToServer(id,target)
    local i=target.SlotId.SlotIndex+1
    assert(id.A==requests+1 and target.SlotId.ContainerId.ID.A==76)
    requests=requests+1
    if refuseStack==i then return end
    assert(stacks[i]>=target.Num)
    stacks[i]=stacks[i]-target.Num
end
local payer={Transmitter=tx,PlayerState={GuildBelongTo={GetId=function()return guid(7)end},
    GetInventoryData=function()return inv end}}
E.objects.find=function(k)
    if k=='/Script/Pal.Default__PalUtility' then return {GetLocalPlayerController=function()return payer end} end
    assert(k=='/Script/Engine.Default__KismetGuidLibrary')
    return {NewGuid=function()return guid(requests+1)end}
end
E.runtime.isDedicated=function()return false end
s=load()
E.config.baseShapePrice=3000
assert(s.options(a).price==1000 and s.balance(a)==1000,'price changes only on restart')
place();s.refresh(own,boxes)
assert(s.choice(a).shape=='hexagon' and requests==0,'automatic shape is free')
local square={shape='square',angle=0,sizing='enclose'}
assert(not s.apply(a,square,0) and requests==0,'stale quote')
assert(not s.accept(a,square,g,nil) and requests==0,'missing payer')
local foreign={PlayerState={GuildBelongTo={GetId=function()return guid(8)end}}}
assert(not s.accept(a,square,g,foreign) and requests==0,'another guild')
objects.PalBaseCampModel[2]={IsAvailable=function()return false end}
assert(not s.apply(a,square,1000) and requests==0,'check safety before payment')
objects.PalBaseCampModel[2]=nil
stacks={400,599}
assert(not s.apply(a,square,1000) and requests==0,'one coin short')
stacks,refuseStack={400,600},2
assert(not s.apply(a,square,1000) and refunds==400 and money()==1000 and requests==2)
assert(s.choice(a).shape=='hexagon' and a.AreaRange==4000)
refuseStack,deny=nil,true
assert(not s.apply(a,square,1000) and refunds==1400 and money()==1000 and requests==4)
assert(s.choice(a).shape=='hexagon' and a.AreaRange==4000)
deny=false
assert(s.apply(a,square,1000) and money()==0 and requests==5)
square.angle=15
assert(s.apply(a,square,1000) and s.choice(a).angle==15 and requests==5,'rotation alone is free')
square.sizing='inside'
assert(not s.apply(a,square,1000) and s.choice(a).sizing=='enclose')
stacks={650,450}
assert(s.apply(a,square,1000) and money()==100 and requests==7,'size change costs once')
print('PASS: quoted price, free defaults, rotation, safety, inventory, partial debit and save rollback')
