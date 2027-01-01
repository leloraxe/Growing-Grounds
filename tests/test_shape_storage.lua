local root=assert(arg[1])
local hooks={}
function RegisterHook(path,pre,post)
    hooks[path:match(':(.+)$')]={pre,post}
    return 0,1
end
local function param(v) return {get=function() return v end} end
local function id(n) return {A=n,B=0,C=0,D=0} end
local function object(fields)
    fields.GetAddress=function(self) return self end
    return fields
end
local function at(x,y) return {X=300+x,Y=-300+y,Z=9900} end
local function player()
    local pc=object{authority=true,guild=22}
    pc.PlayerState={PlayerUId=id(98),GuildBelongTo={GetId=function()return id(pc.guild) end}}
    pc.Transmitter=object{GetOwner=function()return pc end}
    pc.Transmitter.Player=object{GetOwner=function()return pc.Transmitter end}
    local check={NowInsideBaseCampID=id(0)}
    pc.Pawn={InsideBaseCampCheckComponent=check,GetController=function()return pc end,
        HasAuthority=function()return pc.authority end,location=at(125,0),
        K2_GetActorLocation=function(self)return self.location end}
    return pc,check
end
local host,h=player()
local remote,r=player()
local base={authority=true,GetRange=function()return 100 end,IsAvailable=function()return true end,
    GetId=function()return id(19) end,GetGroupIdBelongTo=function()return id(22) end,
    GetTransform=function()return {Translation=at(0,0)} end}
local bases={base}
local enabled,custom,dedicated=true,true,false
local scans,errors=0,0
local E={
    valid=function(v)return v and not v.dead end,
    guard=function(_,fn)
        local ok=pcall(fn)
        if not ok then errors=errors+1 end
        return ok
    end,
    runtime={isAuthority=function(v)return v.authority end,isDedicated=function()return dedicated end},
    objects={all=function(name)
        assert(name=='PalBaseCampModel')
        scans=scans+1
        return bases
    end,find=function()
        return {GetLocalPlayerController=function(_,context)assert(context==host); return host end}
    end}
}
E.util=dofile(root..'src/util.lua')(E)
local F=dofile(root..'src/footprint.lua')
local fp=F.new('capsule',100,'enclose',0)
local S={active=function()return enabled end,hasCustom=function()return custom end,
    visible=function()return fp end}
dofile(root..'src/shape_storage.lua')(E,S).install()
local count=hooks.CountLocalPlayerInsideBaseCampItemNum64
local both=hooks.CountLocalPlayerAndInsideBaseCampItemNum64
local build=hooks.RequestBuild_ToServer
local function query(expected)
    count[1](nil,param(host))
    assert(h.NowInsideBaseCampID.A==expected)
    count[2]()
    assert(h.NowInsideBaseCampID.A==0)
end
local function request(expected,target)
    build[1](param(remote.Transmitter.Player),nil,param(target or at(110,0)))
    assert(r.NowInsideBaseCampID.A==expected and h.NowInsideBaseCampID.A==0)
    build[2]()
    assert(r.NowInsideBaseCampID.A==0)
end

enabled=false
query(0);request(0)
enabled,custom=true,false
query(0);request(0)
assert(scans==0)
custom=true
query(19)
host.Pawn.location=at(100,0)
query(0)
host.Pawn.location=at(0,125)
query(0)
fp=F.new('capsule',100,'enclose',90)
query(19)
fp=F.new('capsule',100,'enclose',0)
host.Pawn.location=at(125,0)
bases[2]=base
query(0)
bases[2]=nil
dedicated=true
query(0);request(19);request(0,at(0,125))
remote.Pawn.location=at(0,125)
request(0)
remote.Pawn.location=at(125,0)
remote.guild=5
request(0)
remote.guild=22
remote.Pawn.dead=true
request(0)
remote.Pawn.dead=false
local forged=object{GetOwner=function()return remote.Transmitter end}
build[1](param(forged),nil,param(at(125,0)))
assert(r.NowInsideBaseCampID.A==0)
build[2]()
dedicated=false
host.authority,remote.authority,base.authority,custom=false,false,false,false
enabled=false
query(19)
enabled=true
custom=true
request(0)
fp=nil
query(0)
host.authority,remote.authority,base.authority=true,true,true
fp=F.new('capsule',100,'enclose',0)
h.NowInsideBaseCampID=id(64)
count[1](nil,param(host));count[2]()
assert(h.NowInsideBaseCampID.A==64)
h.NowInsideBaseCampID=id(0)

count[1](nil,param(host))
assert(h.NowInsideBaseCampID.A==19)
both[1](nil,param(host),param(id(99)))
assert(h.NowInsideBaseCampID.A==0)
both[2]()
assert(h.NowInsideBaseCampID.A==19)
both[1](nil,param(host),param(id(98)))
assert(h.NowInsideBaseCampID.A==19)
build[1](param(remote.Transmitter.Player),nil,param(at(105,0)))
assert(h.NowInsideBaseCampID.A==0 and r.NowInsideBaseCampID.A==19)
build[2]()
assert(r.NowInsideBaseCampID.A==0 and h.NowInsideBaseCampID.A==19)
both[2]()
assert(h.NowInsideBaseCampID.A==19 and errors==0)
both[1](nil,{get=function()error('world unloaded')end})
assert(h.NowInsideBaseCampID.A==0 and errors==1)
both[2]()
assert(h.NowInsideBaseCampID.A==19)
h.NowInsideBaseCampID=id(4)
count[2]()
assert(h.NowInsideBaseCampID.A==4)
local value=id(0)
host.Pawn.InsideBaseCampCheckComponent=setmetatable({},{
    __index=function(_,key)if key=='NowInsideBaseCampID' then return value end end,
    __newindex=function(_,_,v)value=v;if v.A==19 then error('failed after write') end end})
count[1](nil,param(host))
assert(value.A==0 and errors==2)
count[2]()
assert(value.A==0 and errors==2)
print('PASS: scoped storage counts, sender and target, guest reads, nested restoration and rollback')
