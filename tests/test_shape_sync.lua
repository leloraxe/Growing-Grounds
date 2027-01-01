-- Exercise the real stand dispatcher, sender lookup, board, discovery and wire
-- constants. Only the controller and Unreal objects below are stand-ins.
local root = assert(arg[1])
local function valid(o) return o and o.alive~=false end
local function guid(n,b) return {A=n,B=b or 0,C=0,D=0} end
local function camp(n,b)
    return {guild=guid(-3),id=guid(n,b),bTemporary=false,IsAvailable=function() return true end,
        GetId=function(self) return self.id end,GetGroupIdBelongTo=function(self) return self.guild end}
end
local base = camp(-11)
local bases = {base}
local scene = {GetFullName=function() return 'Class /Script/Engine.SceneComponent' end}
local map = {GetConcreteModel=function(_,create) assert(create==false);return {BaseCampId=base.id} end}
local box = {bReplicates=true,IsA=function() return true end,GetFullName=function() return 'Box' end,
    GetModel=function() return map end,FlushNetDormancy=function() end,ForceNetUpdate=function() end,parts={}}
function box:K2_GetComponentsByClass(cls)
    assert(cls==scene)
    local parts={}
    for i,c in ipairs(self.parts) do parts[i]={get=function() return c end} end
    return parts
end
local guild = {id=base.guild, GetId=function(self) return self.id end}
local pc = {PlayerState={GuildBelongTo=guild}}
local transmitter = {GetOwner=function() return pc end}
local sent,created,accepted = {},0,0
local net = {GetOwner=function() return transmitter end,
    RequestRepair_ToServer=function(_,g) sent[#sent+1]=g end}
pc.Transmitter=transmitter
function transmitter:GetMapObject() return net end
local utility = {GetLocalPlayerController=function(_,context) assert(context==base);return pc end}
local server,enabled,refuse = true,false,false
local function c(name,mode,a) return {shape=name,sizing=mode or 'equal',angle=a or 0} end
local circle,square = c('circle'),c('square','inside',345)
local current = circle
local E = {valid=valid,config={},fs={open=function() end},guard=function(_,fn) fn(); return true end,
    footprint=dofile(root..'src/footprint.lua'),range=dofile(root..'src/range.lua'),
    runtime={isAuthority=function() return server end},
    objects={all=function(name)
        if name=='PalBaseCampModel' then return bases end
        if name=='BP_BuildObject_PalBoxV2_C' then return {box} end
        return {}
    end,find=function(path)
        if path=='/Script/Engine.SceneComponent' then return scene end
        if path=='/Script/Pal.Default__PalUtility' then return utility end
    end},shapes={active=function() return enabled end,choice=function(b) assert(b==base);return current end,
    price=0,
    accept=function(b,choice,id,payer)
        assert(b==base and id=='-3:0:0:0' and payer==pc)
        accepted=accepted+1
        if refuse then return false,'Unsafe' end
        current=choice
        return true
    end}}
E.util=dofile(root..'src/util.lua')(E)
E.preview=dofile(root..'src/preview.lua')(E)
E.stand=dofile(root..'src/stand.lua')(E)
local P = E.preview
function P.attach(p,want,check)
    assert(p==box and server)
    created=created+1
    local name='Record'..created
    local part={RelativeLocation=want,GetClass=function() return scene end,GetFullName=function() return name end,
        K2_SetRelativeLocation=function(self,at) self.RelativeLocation=at end,
        K2_DestroyComponent=function(self,owner) assert(owner==p);self.alive=false end}
    assert(check(part))
    p.parts[#p.parts+1]=part
    return part
end
local function loadSync()
    E.shapeSync=dofile(root..'src/shape_sync.lua')(E)
    return E.shapeSync
end
local Y = loadSync()
local W=P.wire
local op,Z=W.shape.op,W.shape.z
assert(op==0x24 and Z==13000005 and Z<2^24)
assert(not P.decode({X=10000,Y=10000,Z=Z}) and not E.stand.recordIndex({Z=Z}))
for _,v in pairs(W.stand.ops) do assert(v~=op) end
assert(op>6 and op~=W.color.op and op~=W.glyph.op and op~=W.glyph.lookOp)
assert(Z~=W.version.z and Z~=W.dock.z and Z~=W.glyph.z and Z~=W.color.z
    and Z>W.stand.records+639 and Z<W.glyph.band)
local function noSend(draft)
    local count=#sent
    local ok,msg=Y.request(base,draft,E.shapes.price)
    assert(ok==false and type(msg)=='string' and #sent==count)
end
local function refusePacket(packet)
    local calls=accepted
    assert(E.stand.onRequest(net,packet)==false and accepted==calls)
end

Y.serve()
assert(created==0 and not Y.read(base))
server=false
noSend(square)
enabled=true
Y.serve()
assert(created==0,'client cannot publish')
server=true
Y.serve(P.ownBases(),P.palboxes())
local record=box.parts[1]
assert(Y.read(base).canEdit and record.RelativeLocation.X==1)
local boxes=P.palboxes
P.palboxes=function() error('display must not enumerate Palboxes again') end
assert(Y.read(base,box).canEdit and not Y.read(camp(-12),box))
assert(not Y.read(base,{alive=false}))
P.palboxes=boxes
noSend(square)
server=false
base.id.A='-11'
noSend(square)
base.id.A=-11
base.bTemporary=true
noSend(square)
base.bTemporary=false
guild.id=guid(-2)
noSend(square)
guild.id=base.guild
for _,bad in ipairs({{},c('other'),c('square','invalid'),c('square','equal',1),
    c('square','equal',360),c('square','equal',-15),c('circle','equal',0/0),circle}) do noSend(bad) end
assert(Y.request(base,square,0)==true and #sent==1 and current==circle)
local packet=sent[1]
assert(packet.A==W.MARK+0x24 and packet.B==-11 and packet.C==712 and packet.D==1)
server=true
assert(Y.onRequest(net,{A=W.MARK+W.glyph.op})==nil)
assert(E.stand.onRequest(net,packet)==true and accepted==1 and created==1)
local actual=Y.read(base)
assert(actual.shape=='square' and actual.angle==345 and actual.sizing=='inside')
refusePacket(packet) -- old choice no longer current
current=circle
refusePacket(packet) -- record and server disagree
Y.serve()
base.guild.A='-3'
refusePacket(packet)
base.guild.A=-3
base.bTemporary=true
refusePacket(packet)
base.bTemporary=false
server=false
refusePacket(packet)
server=true
for _,values in ipairs({{B=0},{B='-11'},{B=4294967296},{C=0},{C='2'},{C=1.2},{C=721},{D=-1},{D=2},{D=1.1}}) do
    local g={A=packet.A,B=packet.B,C=packet.C,D=packet.D}
    for k,v in pairs(values) do g[k]=v end
    refusePacket(g)
end
guild.id=guid(-2)
refusePacket(packet)
guild.id=base.guild
bases[2]=camp((-11)~7,7)
refusePacket(packet)
bases[2]=nil
refuse=true
assert(E.stand.onRequest(net,packet)==false and accepted==2 and current==circle and Y.read(base).shape=='circle')
refuse=false
E.config.baseShapePerBase=false
refusePacket(packet)
Y.serve()
assert(Y.read(base).canEdit==false)
server=false
noSend(square)
server=true
E.config.baseShapePerBase=true
refusePacket(packet) -- disabled record still on Palbox
Y.serve()
E.shapes.price=1000
Y.serve()
assert(Y.read(base).price==1000)
refusePacket(packet)
server=false
assert(not Y.request(base,square,0) and not Y.request(base,square))
assert(Y.request(base,square,1000))
local priced=sent[#sent]
assert(priced.D==1024001)
server=true
E.shapes.price=1500
refusePacket(priced)
E.shapes.price=1000
assert(E.stand.onRequest(net,priced))
refusePacket(priced)
E.shapes.price=0
local codes,count={},0
for _,name in ipairs(E.footprint.names()) do
    for _,mode in ipairs({'equal','enclose','inside'}) do
        for angle=0,345,15 do
            current=c(name,mode,angle)
            Y.serve()
            local decoded=Y.read(base)
            assert(decoded.shape==name and decoded.sizing==mode and decoded.angle==angle and decoded.canEdit)
            local x=record.RelativeLocation.X
            assert(not codes[x])
            codes[x]=true
            count=count+1
        end
    end
end
assert(count==720 and created==1)
server=false
for _,bad in ipairs({{X=1,Y=12,Z=Z},{X=1,Y=11,Z=W.color.z},{X=0,Y=11,Z=Z},{X=1.5,Y=11,Z=Z},{X=721,Y=11,Z=Z}}) do
    record.RelativeLocation=bad
    assert(not Y.read(base))
    noSend(square)
end
record.RelativeLocation={X=1,Y=11,Z=Z}
box.parts[2]=record
assert(not Y.read(base))
noSend(square)
box.parts[2]=nil
server=true
enabled=false
refusePacket(packet)
Y=loadSync()
Y.serve()
assert(not Y.read(base) and not record.alive and created==1,'reload withdraws former support')
enabled=true
Y.serve()
assert(Y.read(base) and created==2)
E.config.resetToVanilla=true
Y.serve()
assert(not Y.read(base) and created==2)
assert(#sent==2)
print('PASS shape sync: 720 records, guarded client request, guild dispatch, stale/duplicate refusal and withdrawal')
