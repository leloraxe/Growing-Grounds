local root=assert(arg[1])
local hooks={}
function RegisterHook(path,pre,post)
    hooks[path:match(':(.+)$')]={pre,post}
    return 0,1
end
local function id(n) return {A=n,B=0,C=0,D=0} end
local function param(v) return {get=function() return v end} end
local base={
    AreaRange=100,
    GetId=function() return id(14) end,
    GetRange=function(b) return b.AreaRange end,
    GetTransform=function() return {Translation={X=300,Y=-300}} end,
    IsAvailable=function() return true end
}
local authority,enabled=true,true
local E={
    valid=function(o)return o~=nil end,
    objects={all=function(k) assert(k=='PalBaseCampModel');return {base} end},
    runtime={isAuthority=function()return authority end},
    guard=function(_,f)return pcall(f) end
}
E.util=dofile(root..'src/util.lua')(E)
local F=dofile(root..'src/footprint.lua')
local S={
    placed=function()end,
    active=function()return enabled end,hasCustom=function()return true end,
    custom=function(key)return key=='14:0:0:0' end,
    geometry=function(b,r) assert(b==base and r==100);return F.new('square',r,'enclose',0) end
}
local M=dofile(root..'src/shape_membership.lua')(E,S)
M.install()
local building=hooks.OnCreateMapObjectModelInServer
local work=hooks.OnRegisteredNewWork_ServerInternal
local update=hooks.OnUpdateLocationWork_ServerInternal
local query=hooks.GetInRangedBaseCamp
local axis,corner,centre={X=405,Y=-300},{X=380,Y=-220},{X=300,Y=-300}
local function job(loc)
    local kind={ToString=function() return 'PalWorkProgressTransformMapObject' end}
    return {OwnerMapObjectModelId=id(77),BaseCampIdBelongTo=id(14),Transform={
        bCached=true,TransformCache={Translation=loc},
        GetClass=function()return {GetFName=function()return kind end}end}}
end
local obj=param({BaseCampIdBelongTo=id(0)})
query[1](nil,param(corner),param(100))
assert(base.AreaRange==100)
query[2]()
query[1](nil,param(corner),param(0))
assert(base.AreaRange>113)
query[1](nil,param(axis),param(0))
assert(base.AreaRange==100)
query[2]()
assert(base.AreaRange>113)
query[2]()
assert(base.AreaRange==100)
building[1](nil,obj,param(corner))
local outer=base.AreaRange
assert(outer>113 and M.radius(base)==100)
local w=job(axis)
work[1](nil,param(w))
assert(base.AreaRange==100 and w.BaseCampIdBelongTo.A==14)
building[1](nil,obj,param(centre))
assert(base.AreaRange==100)
building[2]()
assert(base.AreaRange==100)
work[2]()
assert(base.AreaRange==outer)
building[2]()
assert(base.AreaRange==100)
w=job(axis)
update[1](nil,param(w))
assert(base.AreaRange==100 and w.BaseCampIdBelongTo.A==14)
update[2]()
assert(base.AreaRange==100)
w.BaseCampIdBelongTo=id(15)
work[1](nil,param(w))
assert(base.AreaRange==100 and w.BaseCampIdBelongTo.A==15)
work[2]()
for _,settings in ipairs({{false,true},{true,false}}) do
    enabled,authority=table.unpack(settings)
    building[1](nil,obj,param(corner))
    assert(base.AreaRange==100)
    building[2]()
end
print('PASS: nested registration, square corners, exclusions, other guilds and guests')
