local root = assert(arg[1], 'pass the mod root with trailing slash')
local function choice(name,mode,angle) return {shape=name,sizing=mode or 'equal',angle=angle or 0} end
local circle,square = choice('circle'),choice('square','inside')
local function guid(n) return {A=n,B=0,C=0,D=0} end
local x,y = -125000,47000
local function position(dx,dy) return {X=x+dx,Y=y+dy,Z=999999} end
local function base(n,dx)
    return {key=guid(n),position=position(dx,0),radius=3500,choice=circle,bTemporary=false,
        IsAvailable=function(self) return not self.busy end,
        GetRange=function(self) return self.radius end,
        GetTransform=function(self) return {Translation=self.position} end,
        GetId=function(self) return self.key end}
end
local a,b = base(-1,0),base(2,20000)
local bases,structures,jobs = {a,b},{},{}
local sets = {PalBaseCampModel=bases,PalMapObjectModel=structures,PalWorkProgress=jobs}
local policy = {growthPercentPerLevel=4,maxRangeBonusPercent=100}
local E = {config={},footprint=dofile(root..'src/footprint.lua'),valid=function(o) return o and not o.dead end,
    shapes={choice=function(model) return model.choice end,radius=function(model)return model:GetRange() end},
    runtime={baseline=function() return 3500 end,policy=function() return policy end},
    objects={all=function(k) return sets[k] end}}
E.util = dofile(root..'src/util.lua')(E)
local S = dofile(root..'src/shape_safety.lua')(E)
local function allow(c,model)
    local safe,warning,shape = S.check(model or a,c)
    assert(safe==true and not warning and shape and shape:contains(0,0),tostring(warning))
    return shape
end
local function block(c,reason)
    local safe,warning,shape = S.check(a,c)
    assert(safe==false and not shape and type(warning)=='string' and warning:find(reason,1,true),tostring(warning))
end

-- Same guild is irrelevant. Test another wrapper for the same camp, and
-- signed/unsigned representations of one FGuid, not wrapper equality.
allow(square,base(0xffffffff,0))
local function structure(n,dx,dy)
    return {BaseCampIdBelongTo=guid(n),InitialTransformCache={Translation=position(dx,dy)},WorkableBounds={Location={X=55,Y=-25,Z=200}}}
end
structures[1],structures[2]=structure(0,5000,0),structure(2,5000,0)
structures[3]=structure(0xffffffff,3500*.85,0)
block(square,'structure')
structures[3].MapObjectMasterDataId={ToString=function()return 'DamagableRock0011' end}
block(square,'mineable rock')
structures[3].MapObjectMasterDataId=nil
allow(choice('square','inside',45))
allow(choice('square','equal'))
structures[3].InitialTransformCache.Translation=position(2200,2200)
allow(square)
block(choice('square','inside',45),'structure')
structures[3].InitialTransformCache.Translation.X=0/0
block(square,'verify')
structures[3]=structure(-1,0,0)
structures[3].BaseCampIdBelongTo.D=nil
block(square,'verify')
structures[3]=structure(-1,0,0)

structures[3].WorkableBounds.Location={X=0,Y=0,Z=0}
structures[3].InitialTransformCache={Translation=position(2975,0)}
block(square,'structure')
structures[3].InitialTransformCache.Translation=position(2104,2104)
allow(square)
structures[3]=structure(-1,0,0)

local function work(n,class)
    local name={ToString=function() return class end}
    local cls={GetFName=function() return name end}
    return {HasAnyFlags=function(w) return w.template end,BaseCampIdBelongTo=guid(n),
        Transform={GetClass=function() return cls end}}
end
jobs[1]=work(2)
jobs[2]=work(-1)
jobs[2].template=true
jobs[3]=work(-1,'PalWorkProgressTransformStatic')
jobs[3].Transform.Transform={Translation=position(3000,0)}
block(square,'workstation')
jobs[3]=work(-1,'PalWorkProgressTransformMapObject')
jobs[3].Transform.bCached=true
jobs[3].Transform.TransformCache={Translation=position(0,-3000)}
block(square,'workstation')
jobs[3].OwnerMapObjectConcreteModelId=guid(23)
jobs[3].Transform.TransformCache.Translation=nil
block(square,'verify')
jobs[3].OwnerMapObjectConcreteModelId=nil
jobs[3].Transform.TransformCache.Translation=position(0,0)
allow(square)
jobs[3].Transform.bCached=false
block(square,'verify')
jobs[3].OwnerMapObjectConcreteModelId=guid(23)
local machine={InstanceId=guid(24)}
structures[3].GetConcreteModel=function(self,create) assert(create==false);return machine end
block(square,'position')
machine.InstanceId=guid(23)
allow(square)
structures[3].InitialTransformCache.Translation=position(3500,3500)
block(square,'structure')
-- Returning to circle is safe only if the current structures still fit.
a.choice=choice('square','enclose')
block(circle,'structure')
structures[3].InitialTransformCache.Translation=position(0,0)
b.position=position(10000,0)
allow(circle)
a.choice=circle
allow(circle)
jobs[3],structures[3]=nil,nil

-- Reserve future growth and every corner for both bases. No shrinking,
-- even with a legacy pair whose existing circles fit today.
block(square,'future')
b.position=position(14000,0)
allow(square)
b.choice=choice('triangle','enclose')
block(square,'future')
b.choice=circle
policy.growthPercentPerLevel=0
b.position=position(7000,0)
allow(square)
a.radius=3501
block(square,'future')
a.radius=3500
policy.growthPercentPerLevel=4
local pairsTested=0
for _,left in ipairs(E.footprint.names()) do
    for _,right in ipairs(E.footprint.names()) do
        local c=choice(left,'equal',15)
        b.choice=choice(right,'enclose',60)
        local spacing=7000*S.reserve(c)+7000*S.reserve(b.choice)
        b.position=position(0,spacing+0.01)
        bases[1],bases[2]=b,a
        local first=allow(c)
        bases[1],bases[2]=a,b
        local second=allow(c)
        assert(first.area==second.area and a.radius==3500 and b.radius==3500)
        if left~='circle' then
            b.position=position(0,spacing-0.01)
            block(c,'future')
        end
        pairsTested=pairsTested+1
    end
end

-- Missing, stale or ambiguous reads are not approval.
b.choice=circle
a.choice=choice('unknown')
block(square,'verify')
a.choice=circle
b.choice=choice('unknown')
block(square,'verify')
b.choice=circle
b.position=position(20000,0)
b.position.X=math.huge
block(square,'verify')
b.bTemporary=true
allow(square)
b.bTemporary=false
b.position=position(20000,0)
bases[3]=base(-1,0)
block(square,'verify')
bases[3]=nil
bases[1]=b
bases[2]=nil
block(square,'verify')
bases[1],bases[2]=a,b
a.busy=true
block(square,'verify')
a.busy=false
a.dead=true
block(square,'verify')
a.dead=false
a.key=guid(0)
block(square,'verify')
a.key=guid(-1)
a.radius=0
block(square,'verify')
a.radius=3500
sets.PalMapObjectModel=nil
block(square,'verify')
sets.PalMapObjectModel=structures
sets.PalWorkProgress=nil
block(square,'verify')
sets.PalWorkProgress=jobs
block(choice('typo'),'verify')
block(choice('circle','typo'),'verify')
block(choice('square','equal',0/0),'verify')
block({},'verify')
assert(pairsTested==100)
print('PASS shape safety, structures, work and',pairsTested,'neighbour pairs')
