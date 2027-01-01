local root=assert(arg[1])
local footprint=dofile(root..'src/footprint.lua')
local makeWork=dofile(root..'src/shape_work.lua')
local function id(n) return {A=n,B=0,C=0,D=0} end
local function position(x,y) return {X=-125000+x,Y=47000+y,Z=750} end
local function bounds() return {Location={X=12,Y=-8,Z=35}} end
local function object(kind,address,fields)
    function fields:IsValid() return not self.dead end
    function fields:HasAnyFlags() return self.template==true end
    function fields:IsA(path) return path==kind or path=='/Script/Pal.'..kind end
    function fields:GetAddress() return address end
    function fields:GetClass()
        local name={ToString=function() return kind end}
        return {GetFName=function() return name end}
    end
    return fields
end

-- A fresh server and callback queue per example, including simulated reloads.
local function world(yaw)
    local t={now=100,hooks={},queue={},enabled=true}
    function RegisterHook(path,pre)
        t.hooks[path]=pre
        return 0,1
    end
    function ExecuteInGameThreadWithDelay(ms,fn)
        assert(ms==60)
        t.queue[#t.queue+1]=fn
    end
    function t.tick(seconds)
        t.now=t.now+(seconds or .06)
        local callbacks=t.queue
        t.queue={}
        for _,fn in ipairs(callbacks) do fn() end
    end
    local base=object('PalBaseCampModel',10,{
        AreaRange=4620,bTemporary=false,GetId=function() return id(14) end,
        IsAvailable=function(b) return not b.busy end,
        GetRange=function(b) return b.AreaRange end,
        GetTransform=function() return {Translation=position(0,0)} end
    })
    local half=math.rad(yaw or 0)/2
    local cache={Translation=position(5750,0),Rotation={X=0,Y=0,Z=math.sin(half),W=math.cos(half)}}
    local model=object('PalMapObjectModel',20,{
        InstanceId=id(21),BaseCampIdBelongTo=id(14),WorkableBounds=bounds(),
        InitialTransformCache={Translation=position(5750,0)}
    })
    local job=object('PalWorkProgress',30,{
        ID=id(31),BaseCampIdBelongTo=id(14),OwnerMapObjectModelId=id(21),
        Transform=object('PalWorkProgressTransformMapObject',40,{
            TransformCache=cache,bCached=true,MapObjectInstanceId=id(21)}),
        WorkableBounds=bounds(),CurrentState=1,CurrentWorkAmount=0,RequiredWorkAmount=3000,
        AssignRepInfoArray={Items={}},WorkingPlayerUIds={},
        IsCompleted=function(w) return w.CurrentWorkAmount>=w.RequiredWorkAmount end,
        GetCurrentWorkAmount=function(w) return w.CurrentWorkAmount end,
        GetRequiredWorkAmount=function(w) return w.RequiredWorkAmount end
    })
    local sets={PalWorkProgress={job}}
    local manager=object('PalMapObjectManager',50,{FindModel=function(_,key)
        if key.A==model.InstanceId.A then return model end
    end})
    local utility={GetMapObjectManager=function(_,b) assert(b==base);return manager end}
    local E={
        clock=function() return t.now end,
        valid=function(o) return o and o:IsValid() end,
        objects={all=function(kind) return assert(sets[kind],kind) end,
            find=function(path) assert(path=='/Script/Pal.Default__PalUtility');return utility end},
        guard=function(_,fn) return true,fn() end
    }
    E.util=dofile(root..'src/util.lua')(E)
    local key=E.util.guid(base:GetId())
    local S={
        hasCustom=function() return t.enabled end,
        custom=function(k) return t.enabled and k==key and not t.circle end,
        visible=function(b) return footprint.new('capsule',b:GetRange(),'enclose',0) end
    }
    t.own={[key]={base=base}}
    t.job,t.model,t.base,t.cache=job,model,base,cache
    t.W=makeWork(E,S)
    t.W.install()
    function t.refresh() t.W.refresh(t.own) end
    function t.assign() job.AssignRepInfoArray.Items[1]={} end
    function t.check(x,y)
        local p=job.WorkableBounds.Location
        assert(p.X==(x or 12) and p.Y==(y or -8) and p.Z==35,'unexpected work bounds')
    end
    function t.unchanged()
        local p=model.WorkableBounds.Location
        assert(p.X==12 and p.Y==-8 and p.Z==35 and model.BaseCampIdBelongTo.A==14)
        assert(job.Transform.TransformCache==cache and cache.Translation.X==-125000+5750)
        assert(cache.Translation.Y==47000 and cache.Translation.Z==750)
        assert(cache.Rotation.Z==math.sin(half) and cache.Rotation.W==math.cos(half))
        assert(base.AreaRange==4620 and job.BaseCampIdBelongTo.A==14)
    end
    function t.start()
        t.refresh()
        t.unchanged()
        local p=job.WorkableBounds.Location
        assert(p.Z==35 and #t.queue>0)
        -- A +90 degree station must move towards local +Y to reach world -X.
        local dx,dy=p.X-12,p.Y+8
        local a=2*half
        local x=5750+math.cos(a)*dx-math.sin(a)*dy
        local y=math.sin(a)*dx+math.cos(a)*dy
        assert(x*x+y*y<=4620^2,'selection point did not enter the native circle')
        return p.X,p.Y
    end
    return t
end

for _,yaw in ipairs({0,90,-45,180}) do
    local t=world(yaw)
    t.start()
    t.assign()
    t.tick()
    t.check()
    t.unchanged()
    assert(#t.queue==0)
end

for _,stop in ipairs({
    function(t) t.W.reset() end,
    function(t) t.tick(120) end,
    function(t) t.hooks['/Script/Pal.PalCloudSaveManager:EventOnWorldAutoSaveStart']() end,
    function(t) t.hooks['/Script/Pal.PalSaveGameManager:StartWorldDataAutoSave']() end
}) do
    local t=world(90)
    t.start()
    stop(t)
    t.check()
    t.tick() -- an old callback cannot reapply the offset after cancellation
    t.check()
    t.unchanged()
end

-- A different writer changed the bounds while a native assignment was pending.
local changed=world()
local _,pendingY=changed.start()
changed.job.WorkableBounds.Location.X=123
changed.assign()
changed.tick()
changed.W.reset()
changed.check(123,pendingY)

-- Rebuild from a copied save with no in-memory record of the temporary offset.
local before=world(90)
local x,y=before.start()
local loaded=world(90)
local p=loaded.job.WorkableBounds.Location
p.X,p.Y=x,y
loaded.assign()
loaded.refresh()
loaded.check()
loaded.unchanged()
local larger=world(90)
larger.base.AreaRange=6500
larger.job.WorkableBounds.Location.X,larger.job.WorkableBounds.Location.Y=x,y
larger.refresh()
larger.check()
assert(#larger.queue==0)

local exclusions={
    staleModel=function(t) t.model.dead=true end,
    tilted=function(t) t.cache.Rotation.X=.1 end,
    badYaw=function(t) t.cache.Rotation.W=0/0 end,
    outsideModel=function(t) t.model.InitialTransformCache.Translation=position(0,-5250) end,
    disabled=function(t) t.enabled=false end,
    circle=function(t) t.circle=true end,
    guest=function(t) t.own={} end,
    temporary=function(t) t.base.bTemporary=true end,
    unavailable=function(t) t.base.busy=true end,
    dead=function(t) t.job.dead=true end,
    template=function(t) t.job.template=true end,
    otherBase=function(t) t.job.BaseCampIdBelongTo=id(15);t.model.BaseCampIdBelongTo=id(15) end,
    foreignModel=function(t) t.model.BaseCampIdBelongTo=id(15) end,
    missingOwner=function(t) t.job.OwnerMapObjectModelId=id(99) end,
    uncached=function(t) t.job.Transform.bCached=false end,
    wrongClass=function(t) t.job.Transform=object('PalWorkProgressTransformStatic',40,{
        bCached=true,TransformCache=t.cache}) end,
    inner=function(t) t.cache.Translation=position(3370,0) end,
    outside=function(t) t.cache.Translation=position(0,-5250) end,
    inactive=function(t) t.job.CurrentState=0 end,
    empty=function(t) t.job.RequiredWorkAmount=0 end,
    finished=function(t) t.job.CurrentWorkAmount=3000 end,
    assigned=function(t) t.assign() end,
    player=function(t) t.job.WorkingPlayerUIds[1]=id(100) end,
    noncanonical=function(t) t.model.WorkableBounds.Location.Y=456 end
}
for label,alter in pairs(exclusions) do
    local t=world()
    alter(t)
    t.refresh()
    assert(#t.queue==0 and t.base.AreaRange==4620,label)
    t.check()
end
print('PASS: native assignment, rotated stations, save, reset, timeout, reload and excluded jobs')
