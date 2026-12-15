local root=assert(arg[1])
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local function obj(name,t)
    t=t or {};t.alive=true
    function t:IsValid() return self.alive end
    function t:GetFullName() return name end
    return t
end
local class=obj('Class /Script/Engine.SceneComponent')
local server,failSetup=true,false
local created,destroyed,updates,wakes=0,0,0,0
local boxes={}
local utility={IsServer=function() return server end}
StaticFindObject=function(path) return path:find('Default__PalUtility',1,true) and utility or class end
FindAllOf=function(name) assert(name=='BP_BuildObject_PalBoxV2_C');return boxes end
local id={A=12,B=34,C=56,D=78}
local base=obj('base',{GetId=function() return id end,GetRange=function() return 4900 end,GetLevel=function() return 9 end})
local concrete=obj('concrete',{BaseCampId=id})
local model=obj('model',{GetConcreteModel=function() return concrete end})
local function box(name)
    local b=obj(name,{bReplicates=true,components={},GetModel=function() return model end,IsA=function() return true end})
    function b:FlushNetDormancy() wakes=wakes+1 end
    function b:ForceNetUpdate() updates=updates+1 end
    function b:K2_GetComponentsByClass()
        local values={}
        for i,c in ipairs(self.components) do values[i]={get=function() return c end} end
        return values
    end
    function b:AddComponentByClass(c,manual,transform,defer)
        assert(c==class and manual and not defer,'never alter the native root or attach gameplay children')
        created=created+1
        local component=obj(name..'.SceneComponent'..created,{RelativeLocation=transform.Translation,
            RelativeScale3D=transform.Scale3D or {X=1,Y=1,Z=1}})
        function component:GetClass() return class end
        function component:GetOwner() return b end
        function component:SetMobility(v) assert(v==2) end
        function component:SetComponentTickEnabled(v) assert(not v) end
        function component:SetVisibility(v) assert(not v) end
        function component:SetHiddenInGame(v) assert(v) end
        function component:K2_SetRelativeLocation(v)
            self.RelativeLocation={X=v.X,Y=v.Y,Z=v.Z}
        end
        function component:SetRelativeScale3D(v) self.RelativeScale3D={X=v.X,Y=v.Y,Z=v.Z} end
        function component:SetIsReplicated(v) assert(not failSetup,'simulated native failure');self.replicates=v end
        function component:K2_DestroyComponent(owner) assert(owner==b);self.alive=false;destroyed=destroyed+1 end
        self.components[#self.components+1]=component
        return component
    end
    return b
end
local host,remote=box('serverPalbox'),box('clientPalbox')
boxes={host}
local E={range=dofile(root..'src/range.lua'),runtime={baseline=function() return 3500 end, bonuses=function() return {rangeEnabled=true,chestCap=20} end},valid=function(o) return o and o:IsValid() end,log=function() end}
E.objects={find=function(p) return StaticFindObject(p) end,all=function(n) return FindAllOf and FindAllOf(n) or {} end,first=function(n) return FindFirstOf and FindFirstOf(n) end}
local make=dofile(root..'src/preview.lua')
-- The game no longer writes the pre-0.2.3 records; an old server's writer is the 0.2.2 fixture.
local oldServer=dofile(root..'tests/fixtures/preview_0_2_2.lua')
local publisher=oldServer(E)
publisher.refresh();publisher.publish(host,base,145);publisher.finish()
local c=host.components[1]
assert(created==1 and c.replicates)
assert(c.RelativeLocation.X==14000 and c.RelativeLocation.Y==14500 and c.RelativeLocation.Z==441050)
assert(wakes==1 and updates==1,'new component wakes the existing Palbox channel once')
publisher.refresh();publisher.publish(host,base,145);publisher.finish()
assert(created==1 and wakes==1 and updates==1,'unchanged metadata does not create or wake anything')
server=false;boxes={remote}
local client=make(withUtil(E))
client.refresh();assert(client.read(base,3500,9,4900)==nil,'no assumed network delivery')
-- Copy the wire fields to a separate simulated client component. This verifies
-- decoding/lifecycle, not the engine's delivery; live client proof is required.
local cc=remote:AddComponentByClass(class,true,{Translation={X=0,Y=0,Z=0}},false)
local function deliver() cc:K2_SetRelativeLocation(c.RelativeLocation);client.refresh() end
deliver()
assert(client.read(base,3500,9,4900)==145,'server value decoded without local policy inference')
assert(client.read(base,3500,10,5075)==nil,'out-of-order level/radius never shows stale next')
local _,policy,pending=client.read(base,3500,10,5075)
assert(pending and policy.chestCap==20 and policy.rangeEnabled,
    'split replication retains server policy and marks the rewards pending')
local revision=client.revision(base)
cc.RelativeLocation={X=14500,Y=15000,Z=400000+10+1001*41}
assert(client.revision(base)~=revision,'observe newly delivered metadata without rediscovery')
local upgraded,_,waiting=client.read(base,3500,10,5075)
assert(upgraded==150 and not waiting,'coherent preview releases the pending UI')
deliver()
assert(client.read(base,3500,9,5000)==nil,'mismatched replicated current range is rejected')
-- Between two refreshes the watcher only checks identity and decodes the value;
-- the owner and class proof belongs to refresh.
do
    local getOwner,getClass,asked=cc.GetOwner,cc.GetClass,0
    cc.GetOwner=function(...) asked=asked+1;return getOwner(...) end
    cc.GetClass=function(...) asked=asked+1;return getClass(...) end
    local before=client.revision(base)
    assert(client.read(base,3500,9,4900)==145 and before,'cheap path returns the same values')
    cc.RelativeLocation={X=14500,Y=15000,Z=400000+9+1001*41}
    assert(client.revision(base)~=before,'a changed preview still changes the revision')
    assert(asked==0,'revision and read never ask for the owner or the class between refreshes')
    client.refresh();assert(asked>0,'refresh still proves the owner and the class')
    cc.GetOwner,cc.GetClass=getOwner,getClass
    deliver()
end
client.publish(remote,base,200);assert(cc.RelativeLocation.Y==14500,'client cannot publish')
server=true;boxes={host}
publisher.refresh();publisher.publish(host,base,140);publisher.finish()
assert(wakes==2 and updates==2)
deliver();assert(client.read(base,3500,9,4900)==140,'server cap/proximity can stop next growth')
publisher.refresh();publisher.publish(host,base,nil);publisher.finish()
deliver();assert(client.read(base,3500,9,4900)==nil,'reset/unknown never invents a next value')
publisher.refresh();publisher.publish(host,base,145);publisher.finish()
local reloaded=make(withUtil(E))
reloaded.refresh();reloaded.publish(host,base,145);reloaded.finish()
assert(#host.components==1,'reload adopts existing component instead of leaking a duplicate')
reloaded.refresh();reloaded.finish()
assert(destroyed==1,'base no longer published removes its preview component')
failSetup=true
assert(not pcall(reloaded.publish,host,base,145))
assert(destroyed==2,'failed setup destroys only its partial component')
failSetup=false
host.bReplicates=false
assert(not pcall(reloaded.publish,host,base,145),'refuse an owner with no existing network channel')
host.bReplicates=true
server=false;boxes={remote}
deliver()
cc.RelativeLocation.Z=231009
client.refresh();assert(client.read(base,3500,9,4900)==nil,'old standalone actor protocol is rejected')
cc.RelativeLocation.Z=232009;cc.RelativeLocation.Y=0/0
client.refresh();assert(client.read(base,3500,9,4900)==nil,'malformed network values are rejected')
deliver();remote.IsA=function() return false end
client.refresh();assert(client.read(base,3500,9,4900)==nil,'foreign owners cannot supply preview')
remote.IsA=function() return true end
cc.GetClass=function() return obj('Class /Script/Engine.StaticMeshComponent') end
client.refresh();assert(client.read(base,3500,9,4900)==nil,'native game meshes never carry mod metadata')
print('PASS: component lifecycle, separate-client decoding, stale/invalid rejection, cap, reset, reload and cleanup; native delivery requires live proof')

cc.GetClass=function() return class end
cc.RelativeLocation={X=39500,Y=40000,Z=232009}
client.refresh();assert(client.read(base,3500,9,13825)==400,'+300% bonus can be previewed as 400% total')
cc.RelativeLocation.Y=40100
client.refresh();assert(client.read(base,3500,9,13825)==nil,'oversized server preview rejected')
print('PASS: expanded preview range, +300% boundary accepted and out-of-range values rejected')

cc.RelativeLocation={X=14000,Y=14500,Z=400000+9+1001*41}
client.refresh()
local nextValue,metadata=client.read(base,3500,9,4900)
assert(nextValue==145 and metadata.rangeEnabled and metadata.chestCap==20)
for _,cap in ipairs({0,18,20,40,42}) do
    for _,enabled in ipairs({false,true}) do
        cc.RelativeLocation.Z=400000+9+1001*(cap*2+(enabled and 1 or 0))
        client.refresh()
        local _,value=client.read(base,3500,9,4900)
        assert(value and value.chestCap==cap and value.rangeEnabled==enabled)
    end
end
cc.RelativeLocation.Z=232009
client.refresh()
local _,legacy=client.read(base,3500,9,4900)
assert(legacy and legacy.chestCap==nil and legacy.rangeEnabled==nil,'never infer missing settings from an older server')
for _,invalid in ipairs({400000,400000+1001*102+9,400009.5}) do
    cc.RelativeLocation.Z=invalid;client.refresh()
    assert(client.read(base,3500,9,4900)==nil)
end
print('PASS: authoritative bonus policy, independent disabled flags, 0..50 chest cap and legacy compatibility')

-- The decoder's bounds follow Range.limits: the exact maxima round-trip, one above is refused.
local limits=E.range.limits
assert(limits.maxChestBonusSlots==50 and limits.maxRangeBonusPercent==300)
local function probe(x,y,flags)
    cc.RelativeLocation={X=x,Y=y,Z=400000+9+1001*flags}
    client.refresh()
    local _,value=client.read(base,3500,9,x/100*3500/100)
    return value
end
local top=limits.maxChestBonusSlots*2+1
local cap=probe(40000,-100,top)
assert(cap and cap.chestCap==50 and cap.rangeEnabled,'chest cap at the maximum round-trips')
assert(probe(40000,-100,top+1)==nil and probe(40000,-100,top+2)==nil,'chest cap one above the maximum is refused')
assert(probe(40000,40000,top),'+300 percent range bonus round-trips as current and next')
assert(probe(40001,-100,top),'range bonus at the upper bound is accepted')
assert(probe(40002,-100,top)==nil and probe(14000,40002,top)==nil,'range bonus one hundredth above is refused')
-- One source: a fresh Range with raised limits moves the decoder with it.
local raised=dofile(root..'src/range.lua')
raised.limits.maxChestBonusSlots=55;raised.limits.maxRangeBonusPercent=350
local E2={range=raised,runtime=E.runtime,objects=E.objects,valid=E.valid,log=E.log}
local wide=make(withUtil(E2))
wide.refresh()
local function wideRead(x,y,flags)
    cc.RelativeLocation={X=x,Y=y,Z=400000+9+1001*flags}
    wide.refresh()
    local _,value=wide.read(base,3500,9,x/100*3500/100)
    return value
end
assert(wideRead(45000,-100,111),'raised chest cap and range bonus are accepted by the decoder')
assert(wideRead(45000,-100,113)==nil and wideRead(45002,-100,111)==nil,'and the raised bounds still refuse one above')
assert(probe(45000,-100,111)==nil,'the unraised decoder still refuses them')
print('PASS: preview bounds follow Range.limits at each maximum and one above')

-- Version 3 carries a separate Palbox page cap, preserving older formats.
server=false;boxes={remote};cc.GetClass=function() return class end
for pages=0,64 do
    for _,chest in ipairs({0,18,42,50}) do
        for _,enabled in ipairs({false,true}) do
            cc.RelativeLocation={X=14000,Y=14500,Z=1000000+9+1001*(pages*128+chest*2+(enabled and 1 or 0))}
            client.refresh()
            local _,value=client.read(base,3500,9,4900)
            assert(value and value.palboxCap==pages and value.chestCap==chest and value.rangeEnabled==enabled)
            assert(cc.RelativeLocation.Z<2^24,'wire integer must stay exact in single precision')
        end
    end
end
for _,z in ipairs({1000000,1000000+9.5,1000000+9+1001*(65*128),1000000+9+1001*102}) do
    cc.RelativeLocation.Z=z;client.refresh()
    assert(client.read(base,3500,9,4900)==nil,'invalid new payload accepted: '..z)
end
cc.RelativeLocation={X=14000,Y=14500,Z=400000+9+1001*41};client.refresh()
local _,oldPolicy=client.read(base,3500,9,4900)
assert(oldPolicy and oldPolicy.palboxCap==nil,'an older server never grants the local default Palbox bonus')
server=true;local newHost=box('newPublisher');boxes={newHost}
E.runtime.bonuses=function() return {rangeEnabled=true,chestCap=18,palboxCap=32} end
local pp=oldServer(E);pp.refresh();pp.publish(newHost,base,145);pp.finish()
cc.RelativeLocation=newHost.components[1].RelativeLocation
server=false;boxes={remote};client.refresh()
local _,policy=client.read(base,3500,9,4900)
assert(policy and policy.palboxCap==32 and policy.chestCap==18)
print('PASS: Palbox wire cap0..64, legacy absence, malformed payload rejection and publisher/client round-trip')

-- The optional maximum uses the same invisible component, with independent
-- replication arrival and old identity-scale components handled explicitly.
server=true;boxes={newHost}
pp.refresh();pp.publish(newHost,base,145,200);pp.finish()
local maximumComponent=newHost.components[1]
local function maximumRead()
    local _,value=client.read(base,3500,9,4900)
    return value and value.maximumPercent
end
server=false;boxes={remote}
cc.RelativeLocation=maximumComponent.RelativeLocation
cc.RelativeScale3D={X=1,Y=1,Z=1};client.refresh()
assert(maximumRead()==nil,'old servers and not-yet-delivered scale never invent a maximum')
local beforeMaximum=client.revision(base)
cc:SetRelativeScale3D(maximumComponent.RelativeScale3D)
assert(maximumRead()==200 and client.revision(base)~=beforeMaximum,'late maximum wakes the UI watcher')
for _,invalid in ipairs({{X=40002,Y=14000,Z=cc.RelativeLocation.Z},
    {X=20000,Y=14500,Z=cc.RelativeLocation.Z},{X=20000,Y=14000,Z=cc.RelativeLocation.Z+1},
    {X=0/0,Y=14000,Z=cc.RelativeLocation.Z},{X=20000,Y=math.huge,Z=cc.RelativeLocation.Z}}) do
    cc.RelativeScale3D=invalid
    assert(maximumRead()==nil and client.read(base,3500,9,4900)==145,
        'malformed/stale maximum hides only the optional outer ring')
end
for _,maximum in ipairs({100,157.3,200,400}) do
    server=true;boxes={newHost}
    local beforeCount=created
    pp.refresh();pp.publish(newHost,base,145,maximum);pp.finish()
    assert(created==beforeCount,'maximum adds no replicated object')
    local beforeUpdates=updates
    pp.refresh();pp.publish(newHost,base,145,maximum);pp.finish()
    assert(updates==beforeUpdates,'unchanged maximum does not wake the Palbox')
    cc:SetRelativeScale3D(maximumComponent.RelativeScale3D)
    server=false;boxes={remote};client.refresh()
    assert(math.abs(maximumRead()-maximum)<0.00001)
end
server=true;boxes={newHost}
pp.refresh();pp.publish(newHost,base,145);pp.finish()
cc:SetRelativeScale3D(maximumComponent.RelativeScale3D)
server=false;boxes={remote};client.refresh()
assert(maximumRead()==nil,'removing the maximum clears its payload')
print('PASS: maximum preview round-trip, split replication, legacy absence, malformed values and no extra component')

-- Total-cap protocol: policy is server-authored and the two replicated fields
-- may arrive in either order. Never paint a locally guessed total in between.
server=true;local totalHost=box('totalPublisher');boxes={totalHost}
local start,finish=1,16
E.runtime.bonuses=function() return {rangeEnabled=true,chestCap=18,palboxStart=start,palboxMaximum=finish} end
local totals=make(withUtil(E));totals.refresh();totals.publish(totalHost,base,145,200);totals.finish()
local tc=totalHost.components[1]
local function readTotals(location,scale)
    cc.RelativeLocation=location;cc.RelativeScale3D=scale
    server=false;boxes={remote};client.refresh()
    local _,value=client.read(base,3500,9,4900)
    return value
end
local value=readTotals(tc.RelativeLocation,tc.RelativeScale3D)
assert(value.palboxStart==1 and value.palboxMaximum==16 and value.maximumPercent==200)
local oldLocation,oldScale=tc.RelativeLocation,tc.RelativeScale3D
start,finish=8,64
server=true;boxes={totalHost};totals.refresh();totals.publish(totalHost,base,145,200);totals.finish()
assert(oldLocation.Z~=tc.RelativeLocation.Z,'same-level policy edit changes the coherent stamp')
assert(readTotals(oldLocation,tc.RelativeScale3D).palboxStart==nil,'scale arriving first hides totals')
assert(readTotals(tc.RelativeLocation,oldScale).palboxStart==nil,'location arriving first hides totals')
value=readTotals(tc.RelativeLocation,tc.RelativeScale3D)
assert(value.palboxStart==8 and value.palboxMaximum==64)
for _,bad in ipairs({-1,1.5,97*97,97+2,0/0,math.huge}) do
    value=readTotals(tc.RelativeLocation,{X=20000,Y=bad,Z=tc.RelativeLocation.Z})
    assert(value.palboxStart==nil,'malformed total pair accepted')
end
for _,pair in ipairs({{1,1},{1,96},{32,64},{96,96}}) do
    start,finish=pair[1],pair[2]
    server=true;boxes={totalHost};totals.refresh();totals.publish(totalHost,base,145,200);totals.finish()
    value=readTotals(tc.RelativeLocation,tc.RelativeScale3D)
    assert(value.palboxStart==start and value.palboxMaximum==finish)
    assert(math.abs(tc.RelativeLocation.Z)<2^24)
end
-- Wrap the revision counter, retain exact integers and avoid idle writes.
for i=1,130 do
    start=i%2+1
    server=true;boxes={totalHost};totals.refresh();totals.publish(totalHost,base,145,200);totals.finish()
    assert(math.abs(tc.RelativeLocation.Z)<2^24 and tc.RelativeLocation.Z%1==0)
    local before=updates
    totals.refresh();totals.publish(totalHost,base,145,200);totals.finish();assert(updates==before)
end
start,finish=nil,nil
server=true;boxes={totalHost};totals.refresh();totals.publish(totalHost,base,nil);totals.finish()
value=readTotals(tc.RelativeLocation,tc.RelativeScale3D)
assert(value.palboxStart==nil and value.palboxMaximum==nil,'reset removes total rewards')
assert(#totalHost.components==1,'new protocol reuses one non-ticking component')
print('PASS: total Palbox protocol, split updates both orders, bounds, reset, revision rollover and no idle writes')

-- Torch cap: the third radix digit of Scale.Y, Y = start + 97*maximum + 9409*cap. It is independent
-- of the Palbox pair, an older server (Y < 9409) leaves it absent and nothing is read from local policy.
local torchCap
local function publishTorch(s,f,cap)
    start,finish,torchCap=s,f,cap
    E.runtime.bonuses=function() return {rangeEnabled=true,chestCap=18,palboxStart=start,palboxMaximum=finish,torchCap=torchCap} end
    server=true;boxes={totalHost};totals.refresh();totals.publish(totalHost,base,145,200);totals.finish()
end
local function scaleY() return tc.RelativeScale3D.Y end
for _,pair in ipairs({{1,1},{1,96},{32,64},{96,96}}) do
    for _,cap in ipairs({0,1,10,350,999,1000}) do
        publishTorch(pair[1],pair[2],cap)
        assert(scaleY()==pair[1]+97*pair[2]+9409*cap,'exact third radix digit')
        assert(scaleY()<2^24 and scaleY()%1==0 and math.abs(tc.RelativeLocation.Z)<2^24)
        value=readTotals(tc.RelativeLocation,tc.RelativeScale3D)
        assert(value.torchCap==(cap>0 and cap or nil),'torch cap round-trips, 0 reads as absent')
        assert(value.palboxStart==pair[1] and value.palboxMaximum==pair[2] and value.maximumPercent==200,'Palbox and range survive the torch digit')
        assert(value.level==9 and value.chestCap==18 and value.rangeEnabled)
    end
end
-- The torch does not depend on the Palbox totals (reset removes the pair, not the cap).
publishTorch(nil,nil,350)
assert(scaleY()==9409*350)
value=readTotals(tc.RelativeLocation,tc.RelativeScale3D)
assert(value.torchCap==350 and value.palboxStart==nil and value.palboxMaximum==nil and value.maximumPercent==200)
publishTorch(nil,nil,0)
assert(scaleY()==0)
value=readTotals(tc.RelativeLocation,tc.RelativeScale3D)
assert(value.torchCap==nil,'reset publishes no torch')
publishTorch(nil,nil,nil)
assert(scaleY()==0,'a policy without a torch field publishes none')
for _,bad in ipairs({-1,1.5,0/0,math.huge,-1/0,1001,2000,2^23}) do
    assert(not pcall(function() publishTorch(32,64,bad) end),'refuse to publish torch cap '..tostring(bad))
end
publishTorch(32,64,350)
-- Malformed replicated values: out of range or non-integer Y is refused whole; a bad Palbox pair
-- does not hide a valid torch cap.
for _,bad in ipairs({-1,1.5,0/0,math.huge,9409*1001,9409*1001+33+97*64,2^24}) do
    value=readTotals(tc.RelativeLocation,{X=20000,Y=bad,Z=tc.RelativeLocation.Z})
    assert(value.torchCap==nil and value.palboxStart==nil,'malformed Y accepted: '..tostring(bad))
end
value=readTotals(tc.RelativeLocation,{X=20000,Y=9409*1000+97*96+96,Z=tc.RelativeLocation.Z})
assert(value.torchCap==1000 and value.palboxStart==96 and value.palboxMaximum==96,'the largest Y decodes')
value=readTotals(tc.RelativeLocation,{X=20000,Y=9409*5+2+97*1,Z=tc.RelativeLocation.Z})
assert(value.torchCap==5 and value.palboxStart==nil and value.palboxMaximum==nil,'bad Palbox pair, valid torch')
-- An older server sends Y < 9409: the torch stays absent, never inferred from this client's own cap.
E.config={maxTorchBonusPercent=1000}
value=readTotals(tc.RelativeLocation,{X=20000,Y=32+97*64,Z=tc.RelativeLocation.Z})
assert(value.torchCap==nil and value.palboxStart==32 and value.palboxMaximum==64 and value.maximumPercent==200)
E.config=nil
-- Split replication in both orders hides the torch, like the Palbox pair.
publishTorch(8,64,100)
local oldLocation,oldScale=tc.RelativeLocation,tc.RelativeScale3D
publishTorch(8,64,200)
assert(oldLocation.Z~=tc.RelativeLocation.Z,'a torch-only change changes the coherent stamp')
assert(readTotals(oldLocation,tc.RelativeScale3D).torchCap==nil,'scale arriving first hides the torch')
assert(readTotals(tc.RelativeLocation,oldScale).torchCap==nil,'location arriving first hides the torch')
assert(readTotals(tc.RelativeLocation,tc.RelativeScale3D).torchCap==200)
-- The 250 ms watcher sees a torch-only change; an unchanged publish writes nothing.
do
    cc.RelativeLocation,cc.RelativeScale3D=tc.RelativeLocation,tc.RelativeScale3D
    server=false;boxes={remote};client.refresh()
    local before=client.revision(base)
    publishTorch(8,64,210)
    cc.RelativeLocation,cc.RelativeScale3D=tc.RelativeLocation,tc.RelativeScale3D
    server=false;boxes={remote};client.refresh()
    assert(client.revision(base)~=before,'a torch-only change wakes the UI watcher')
    local writes=updates
    publishTorch(8,64,210);publishTorch(8,64,210)
    assert(updates==writes,'no idle writes with a torch cap')
end
-- Revision rollover with torch caps stays exact and below 2^24.
for i=1,260 do
    publishTorch(i%2+1,64,(i*10)%1001)
    assert(math.abs(tc.RelativeLocation.Z)<2^24 and tc.RelativeLocation.Z%1==0 and scaleY()<2^24 and scaleY()%1==0)
    local before=updates
    publishTorch(i%2+1,64,(i*10)%1001);assert(updates==before)
end
assert(#totalHost.components==1)
print('PASS: torch cap as third Scale.Y digit, independent of Palbox, old-server absence, malformed values, split orders, revision and no idle writes')

-- What a 0.2.2 client keeps against a new publish with a torch cap (decoder copied from 4c346cd):
-- level, current/next range and chest cap, as Z carries them; it loses the Palbox pair and the maximum
-- range preview (outer boundary) because Scale.Y >= 9409 fails its old bound. Without a torch cap the
-- bytes are the old ones. Install both sides to get the Palbox row back.
do
    local oldReader=dofile(root..'tests/fixtures/preview_0_2_2.lua')(E)
    local function oldRead(cap)
        publishTorch(32,64,cap)
        cc.RelativeLocation,cc.RelativeScale3D=tc.RelativeLocation,tc.RelativeScale3D
        server=false;boxes={remote};oldReader.refresh()
        local nextPercent,policy,pending=oldReader.read(base,3500,9,4900)
        return nextPercent,policy,pending
    end
    local nextPercent,policy,pending=oldRead(0)
    assert(nextPercent==145 and not pending and policy.palboxStart==32 and policy.palboxMaximum==64 and policy.maximumPercent==200,
        'no torch cap: the 0.2.2 decoder reads everything')
    nextPercent,policy,pending=oldRead(350)
    assert(nextPercent==145 and not pending,'0.2.2 still decodes the next range with a torch cap')
    assert(policy.level==9 and policy.current==140 and policy.rangeEnabled and policy.chestCap==18,'0.2.2 keeps level, range and chest')
    assert(policy.palboxStart==nil and policy.palboxMaximum==nil and policy.maximumPercent==nil,
        '0.2.2 loses the Palbox row and the outer boundary preview while a torch cap is set')
end
print('PASS: a 0.2.2 decoder still reads level, range and chest from a torch-cap publish and loses only Palbox and the outer boundary')

-- Pal EXP cap: the radix digit above the range maximum in Scale.X, X = 100*maximum + 46080*cap.
-- An older server (X <= 40001) leaves it absent, and nothing is read from local policy.
local expCap
local function publishExp(maximum,cap,torch)
    expCap=cap
    E.runtime.bonuses=function() return {rangeEnabled=true,chestCap=18,palboxStart=32,palboxMaximum=64,
        torchCap=torch or 350,palExpCap=expCap} end
    server=true;boxes={totalHost};totals.refresh();totals.publish(totalHost,base,145,maximum);totals.finish()
end
local function scaleX() return tc.RelativeScale3D.X end
for _,maximum in ipairs({100,123.45,200,400}) do
    for _,cap in ipairs({0,1,5,70,349,350}) do
        publishExp(maximum,cap)
        assert(math.abs(scaleX()-(maximum*100+46080*cap))<0.001 and scaleX()<2^24,'exact radix digit above the range maximum')
        value=readTotals(tc.RelativeLocation,tc.RelativeScale3D)
        assert(value.palExpCap==(cap>0 and cap or nil),'Pal EXP cap round-trips, 0 reads as absent')
        assert(math.abs(value.maximumPercent-maximum)<0.0001,'the range maximum survives the Pal EXP digit')
        assert(value.torchCap==350 and value.palboxStart==32 and value.palboxMaximum==64 and value.level==9 and value.chestCap==18)
    end
end
-- Without a range maximum (growth off or reset) the cap still travels alone.
publishExp(nil,70)
value=readTotals(tc.RelativeLocation,tc.RelativeScale3D)
assert(scaleX()==46080*70 and value.palExpCap==70 and value.maximumPercent==nil)
publishExp(200,nil)
assert(scaleX()==20000,'a policy without a Pal EXP field publishes none')
for _,bad in ipairs({-1,1.5,0/0,math.huge,351,2^23}) do
    assert(not pcall(function() publishExp(200,bad) end),'refuse to publish Pal EXP cap '..tostring(bad))
end
-- Malformed replicated X: a digit past the limit or a remainder out of range drops what is wrong only.
value=readTotals(tc.RelativeLocation,{X=46080*351+20000,Y=32+97*64,Z=tc.RelativeLocation.Z})
assert(value.palExpCap==nil and value.maximumPercent==nil and value.palboxStart==32,'a digit past 350 is refused')
value=readTotals(tc.RelativeLocation,{X=46080*70+5000,Y=32+97*64,Z=tc.RelativeLocation.Z})
assert(value.palExpCap==70 and value.maximumPercent==nil,'a bad range maximum does not hide the Pal EXP cap')
value=readTotals(tc.RelativeLocation,{X=46080*350+40000,Y=32+97*64,Z=tc.RelativeLocation.Z})
assert(value.palExpCap==350 and value.maximumPercent==400,'the largest X decodes')
-- An older server sends X <= 40001: absent, never inferred from this client's own cap.
E.config={maxPalExpBonusPercent=350}
value=readTotals(tc.RelativeLocation,{X=20000,Y=32+97*64,Z=tc.RelativeLocation.Z})
assert(value.palExpCap==nil and value.maximumPercent==200)
E.config=nil
-- Split replication in both orders hides the cap, like the torch.
publishExp(200,70)
local expLocation,expScale=tc.RelativeLocation,tc.RelativeScale3D
publishExp(200,140)
assert(expLocation.Z~=tc.RelativeLocation.Z,'a Pal EXP-only change changes the coherent stamp')
assert(readTotals(expLocation,tc.RelativeScale3D).palExpCap==nil,'scale arriving first hides the Pal EXP cap')
assert(readTotals(tc.RelativeLocation,expScale).palExpCap==nil,'location arriving first hides the Pal EXP cap')
assert(readTotals(tc.RelativeLocation,tc.RelativeScale3D).palExpCap==140)
do
    cc.RelativeLocation,cc.RelativeScale3D=tc.RelativeLocation,tc.RelativeScale3D
    server=false;boxes={remote};client.refresh()
    local before=client.revision(base)
    publishExp(200,145)
    cc.RelativeLocation,cc.RelativeScale3D=tc.RelativeLocation,tc.RelativeScale3D
    server=false;boxes={remote};client.refresh()
    assert(client.revision(base)~=before,'a Pal EXP-only change wakes the UI watcher')
    local writes=updates
    publishExp(200,145);publishExp(200,145)
    assert(updates==writes,'no idle writes with a Pal EXP cap')
end
for i=1,260 do
    publishExp(100+i%300,(i*5)%351,(i*10)%1001)
    assert(math.abs(tc.RelativeLocation.Z)<2^24 and tc.RelativeLocation.Z%1==0 and scaleX()<2^24 and scaleY()<2^24)
    local before=updates
    publishExp(100+i%300,(i*5)%351,(i*10)%1001);assert(updates==before)
end
assert(#totalHost.components==1)
print('PASS: Pal EXP cap as the Scale.X digit above the range maximum, old-server absence, malformed values, split orders, revision and no idle writes')

-- What a 0.2.3 client keeps against a publish with a Pal EXP cap: everything but the maximum range preview
-- (outer boundary), because Scale.X > 40001 fails its old bound. Without a Pal EXP cap the bytes are the old ones.
do
    local oldReader=dofile(root..'tests/fixtures/preview_0_2_3.lua')(E)
    local function oldRead(cap)
        publishExp(200,cap)
        cc.RelativeLocation,cc.RelativeScale3D=tc.RelativeLocation,tc.RelativeScale3D
        server=false;boxes={remote};oldReader.refresh()
        return oldReader.read(base,3500,9,4900)
    end
    local nextPercent,policy,pending=oldRead(0)
    assert(nextPercent==145 and not pending and policy.maximumPercent==200 and policy.torchCap==350 and policy.palboxStart==32,
        'no Pal EXP cap: the 0.2.3 decoder reads everything')
    nextPercent,policy,pending=oldRead(70)
    assert(nextPercent==145 and not pending and policy.torchCap==350 and policy.palboxStart==32 and policy.palboxMaximum==64
        and policy.chestCap==18 and policy.rangeEnabled,'0.2.3 keeps range, chest, Palbox and torch with a Pal EXP cap')
    assert(policy.maximumPercent==nil and policy.palExpCap==nil,'0.2.3 loses only the outer boundary preview and has no Pal EXP row')
end
print('PASS: a 0.2.3 decoder keeps every row of a Pal EXP-cap publish and loses only the outer boundary preview')

-- Second record: the structure health cap on its own hidden component of the same Palbox,
-- Location {X=cap, Y=0, Z=100000+revision}. Older servers send none; older clients ignore it.
do
    server=true;local extraHost=box('extraPublisher');boxes={extraHost}
    local structureCap=350
    E.runtime.bonuses=function() return {rangeEnabled=true,chestCap=18,palboxStart=32,palboxMaximum=64,
        torchCap=350,palExpCap=70,structureCap=structureCap} end
    local pub=make(withUtil(E))
    local function publishStructure(cap)
        structureCap=cap;server=true;boxes={extraHost};pub.refresh();pub.publish(extraHost,base,145,200);pub.finish()
    end
    local createdBefore=created
    publishStructure(350)
    assert(#extraHost.components==2 and created==createdBefore+2,'one main record and one second record')
    local main,second=extraHost.components[1],extraHost.components[2]
    assert(second.RelativeLocation.X==350 and second.RelativeLocation.Y==0 and second.RelativeLocation.Z==100000)
    assert(second.replicates,'the second record replicates like the first')
    local ec=remote:AddComponentByClass(class,true,{Translation={X=0,Y=0,Z=0}},false)
    function ec:GetClass() return class end
    local function readBoth(secondLocation)
        cc.RelativeLocation=main.RelativeLocation;cc.RelativeScale3D=main.RelativeScale3D;ec.RelativeLocation=secondLocation
        server=false;boxes={remote};client.refresh()
        local _,value=client.read(base,3500,9,4900)
        return value
    end
    local v=readBoth(second.RelativeLocation)
    assert(v.structureCap==350 and v.palExpCap==70 and v.torchCap==350 and v.palboxStart==32 and v.maximumPercent==200,
        'both records decode together')
    v=readBoth({X=0,Y=0,Z=0})
    assert(v.structureCap==nil and v.palExpCap==70,'no second record (older server): no structure cap, the rest unchanged')
    for _,bad in ipairs({{X=1001,Y=0,Z=100000},{X=350.5,Y=0,Z=100000},{X=350,Y=1,Z=100000},{X=350,Y=0,Z=100128},
            {X=350,Y=0,Z=99999},{X=-1,Y=0,Z=100000},{X=0/0,Y=0,Z=100000}}) do
        assert(readBoth(bad).structureCap==nil,'malformed second record refused: '..tostring(bad.X)..','..tostring(bad.Y)..','..tostring(bad.Z))
    end
    publishStructure(0);v=readBoth(second.RelativeLocation)
    assert(second.RelativeLocation.X==0 and second.RelativeLocation.Z==100001 and v.structureCap==nil,'0 is sent as off; the revision moves')
    -- The 250 ms watcher sees a structure-only change; an unchanged publish writes nothing.
    readBoth(second.RelativeLocation)
    local before=client.revision(base)
    publishStructure(1000);readBoth(second.RelativeLocation)
    assert(client.revision(base)~=before and readBoth(second.RelativeLocation).structureCap==1000,'a structure-only change wakes the UI watcher')
    local writes=updates
    publishStructure(1000);publishStructure(1000)
    assert(updates==writes,'no idle writes for the second record')
    for i=1,260 do publishStructure((i*10)%1001);assert(second.RelativeLocation.Z>=100000 and second.RelativeLocation.Z<100128) end
    -- A reloaded publisher adopts both records instead of adding new ones.
    local reloaded=make(withUtil(E));local count=created
    structureCap=350;server=true;boxes={extraHost};reloaded.refresh();reloaded.publish(extraHost,base,145,200);reloaded.finish()
    assert(created==count and #extraHost.components==2 and second.RelativeLocation.X==350,'reload adopts the second record')
    -- A policy without the field removes the second record; the first stays.
    E.runtime.bonuses=function() return {rangeEnabled=true,chestCap=18,palboxStart=32,palboxMaximum=64,torchCap=350,palExpCap=70} end
    server=true;boxes={extraHost};reloaded.refresh();reloaded.publish(extraHost,base,145,200);reloaded.finish()
    assert(not second.alive and main.alive,'without a structure cap the second record is destroyed')
    -- What a 0.2.3 client reads with both records present: its own record, untouched.
    E.runtime.bonuses=function() return {rangeEnabled=true,chestCap=18,palboxStart=32,palboxMaximum=64,torchCap=350,palExpCap=0,structureCap=350} end
    server=true;boxes={extraHost};reloaded.refresh();reloaded.publish(extraHost,base,145,200);reloaded.finish()
    local newSecond=extraHost.components[#extraHost.components]
    assert(newSecond.alive and newSecond.RelativeLocation.X==350)
    cc.RelativeLocation=main.RelativeLocation;cc.RelativeScale3D=main.RelativeScale3D;ec.RelativeLocation=newSecond.RelativeLocation
    local oldReader=dofile(root..'tests/fixtures/preview_0_2_3.lua')(E)
    server=false;boxes={remote};oldReader.refresh()
    local nextPercent,policy,pending=oldReader.read(base,3500,9,4900)
    assert(nextPercent==145 and not pending and policy.torchCap==350 and policy.palboxStart==32 and policy.maximumPercent==200,
        'a 0.2.3 client keeps its whole record beside a second record')
end
print('PASS: second record for the structure health cap: round-trip, older server absence, malformed values, revision, adoption, removal and 0.2.3 clients')

-- The five start levels (chest, Pal EXP, torch, structure health, Palbox) ride the second record:
-- Y = chest + 64*(Pal EXP + 64*torch), X = structure cap + 1024*(structure start + 64*Palbox start).
do
    server=true;local startHost=box('startPublisher');boxes={startHost}
    -- A client Palbox of its own: the earlier blocks left components on the shared one.
    local remote=box('startClient')
    local cc=remote:AddComponentByClass(class,true,{Translation={X=0,Y=0,Z=0}},false)
    local cap,starts=350,{chestStart=10,palExpStart=10,torchStart=5,structureStart=5,palboxStartLevel=1}
    E.runtime.bonuses=function()
        local b={rangeEnabled=true,chestCap=18,palboxStart=32,palboxMaximum=64,torchCap=350,palExpCap=70,structureCap=cap}
        for k,v in pairs(starts) do b[k]=v end
        return b
    end
    local pub=make(withUtil(E))
    local function publishStarts() server=true;boxes={startHost};pub.refresh();pub.publish(startHost,base,145,200);pub.finish() end
    publishStarts()
    local main,second=startHost.components[1],startHost.components[2]
    local location=second.RelativeLocation
    assert(location.Y==10+64*10+4096*5 and location.X==350+1024*(5+64*1) and location.Z==100000,'the packing')
    local ec=remote:AddComponentByClass(class,true,{Translation={X=0,Y=0,Z=0}},false)
    function ec:GetClass() return class end
    local function readBoth(secondLocation)
        cc.RelativeLocation=main.RelativeLocation;cc.RelativeScale3D=main.RelativeScale3D;ec.RelativeLocation=secondLocation
        server=false;boxes={remote};client.refresh()
        local _,value=client.read(base,3500,9,4900)
        return value
    end
    local function same(v,expected)
        for k,want in pairs(expected) do assert(v[k]==want,k..' is '..tostring(v[k])..', expected '..tostring(want)) end
    end
    same(readBoth(location),{structureCap=350,chestStart=10,palExpStart=10,torchStart=5,structureStart=5,palboxStartLevel=1,
        palExpCap=70,torchCap=350,palboxStart=32,maximumPercent=200})
    -- The extremes: every value an exact integer under 2^24, every field back as sent.
    for _,case in ipairs({{1000,34,34,34,34,34},{0,1,1,1,1,1},{1000,1,34,1,34,1},{0,34,1,34,1,34},{1,3,7,11,13,17},{1000,34,1,1,1,34},{0,1,1,34,34,1}}) do
        cap=case[1];starts={chestStart=case[2],palExpStart=case[3],torchStart=case[4],structureStart=case[5],palboxStartLevel=case[6]}
        publishStarts()
        local at=second.RelativeLocation
        assert(at.X%1==0 and at.Y%1==0 and at.X<2^24 and at.Y<2^24 and at.X>=0 and at.Y>0,'exact integers below 2^24')
        same(readBoth(at),{structureCap=cap>0 and cap or nil,chestStart=case[2],palExpStart=case[3],torchStart=case[4],
            structureStart=case[5],palboxStartLevel=case[6]})
    end
    cap,starts=1000,{chestStart=34,palExpStart=34,torchStart=34,structureStart=34,palboxStartLevel=34}
    publishStarts()
    assert(second.RelativeLocation.X==1000+1024*(34+64*34) and second.RelativeLocation.Y==34+64*34+4096*34 and second.RelativeLocation.X<2^24)
    -- Refused: any start outside 1..34, a cap past 1000 in the low digits, a Y past its three digits, a fraction.
    local function put(x,y) return readBoth({X=x,Y=y,Z=100000}) end
    local goodX,goodY=350+1024*(5+64*7),10+64*11+4096*13
    same(put(goodX,goodY),{structureCap=350,chestStart=10,palExpStart=11,torchStart=13,structureStart=5,palboxStartLevel=7})
    local refused=0
    local function refuse(x,y,what)
        local v=put(x,y)
        assert(v.structureCap==nil and v.chestStart==nil and v.torchStart==nil and v.palboxStartLevel==nil,'refused: '..what)
        refused=refused+1
    end
    for _,bad in ipairs({0,35,63}) do
        refuse(goodX,bad+64*11+4096*13,'chest start '..bad)
        refuse(goodX,10+64*bad+4096*13,'Pal EXP start '..bad)
        refuse(goodX,10+64*11+4096*bad,'torch start '..bad)
        refuse(350+1024*(bad+64*7),goodY,'structure start '..bad)
        refuse(350+1024*(5+64*bad),goodY,'Palbox start level '..bad)
    end
    refuse(350,goodY,'no Palbox or structure start with a Y');refuse(1001+1024*(5+64*7),goodY,'cap 1001')
    refuse(1023+1024*(5+64*7),goodY,'cap 1023');refuse(goodX,64*64*64+goodY,'a fourth digit in Y')
    refuse(goodX+0.5,goodY,'fractional X');refuse(goodX,goodY+0.5,'fractional Y');refuse(-1,goodY,'negative X')
    refuse(goodX,-1,'negative Y');refuse(2^24,goodY,'X past 2^24');refuse(goodX,0/0,'NaN');refuse(math.huge,goodY,'infinite X')
    refuse(1001,0,'the 0.2.4 shape with a cap past 1000');refuse(2000,0,'the 0.2.4 shape with an X past 1000')
    -- The publisher refuses out-of-range start levels instead of sending them.
    for _,key in ipairs({'chestStart','palExpStart','torchStart','structureStart','palboxStartLevel'}) do
        for _,bad in ipairs({0,35,1.5,0/0,math.huge}) do
            cap,starts={}
            starts={chestStart=10,palExpStart=10,torchStart=5,structureStart=5,palboxStartLevel=1};cap=350
            starts[key]=bad
            assert(not pcall(publishStarts),key..' '..tostring(bad)..' is not published')
        end
    end
    cap,starts=350,{chestStart=10,palExpStart=10,torchStart=5,structureStart=5,palboxStartLevel=1}
    publishStarts()
    -- A start level change alone moves the revision and wakes the watcher; an unchanged publish writes nothing.
    local revision=second.RelativeLocation.Z
    readBoth(second.RelativeLocation);local before=client.revision(base)
    for _,key in ipairs({'chestStart','palExpStart','torchStart','structureStart','palboxStartLevel'}) do
        local old=starts[key];starts[key]=old+1;publishStarts()
        assert(second.RelativeLocation.Z~=revision,key..' moves the revision');revision=second.RelativeLocation.Z
        readBoth(second.RelativeLocation)
        assert(client.revision(base)~=before,key..' wakes the UI watcher');before=client.revision(base)
        starts[key]=old;publishStarts();revision=second.RelativeLocation.Z;readBoth(second.RelativeLocation);before=client.revision(base)
    end
    local writes=updates
    publishStarts();publishStarts()
    assert(updates==writes,'no idle writes of the start levels')
    -- A policy that names no start levels (an older runtime) sends the cap alone, as 0.2.4 did.
    starts={}
    publishStarts()
    assert(second.RelativeLocation.X==350 and second.RelativeLocation.Y==0,'no start levels: the 0.2.4 shape')
    same(readBoth(second.RelativeLocation),{structureCap=350})
    assert(readBoth(second.RelativeLocation).chestStart==nil,'and no start levels read back')
    -- What a 0.2.4 client reads: its own record whole; the second record is refused whole (Y is not 0), so only
    -- the structure health row is lost, as with the 0.2.5 server before this change. Nothing else goes with it.
    starts={chestStart=10,palExpStart=10,torchStart=5,structureStart=5,palboxStartLevel=1};publishStarts()
    cc.RelativeLocation=main.RelativeLocation;cc.RelativeScale3D=main.RelativeScale3D;ec.RelativeLocation=second.RelativeLocation
    local oldReader=dofile(root..'tests/fixtures/preview_0_2_4.lua')(E)
    server=false;boxes={remote};oldReader.refresh()
    local nextPercent,policy,pending=oldReader.read(base,3500,9,4900)
    assert(nextPercent==145 and not pending and policy.torchCap==350 and policy.palExpCap==70 and policy.palboxStart==32
        and policy.palboxMaximum==64 and policy.maximumPercent==200 and policy.chestCap==18 and policy.rangeEnabled,
        'a 0.2.4 client keeps its whole first record beside the new second record')
    assert(policy.structureCap==nil and policy.extraRevision==nil,'and loses the structure health row, as before')
    -- A 0.2.4 server's second record (the cap alone, Y = 0) still reads on this client.
    same(readBoth({X=350,Y=0,Z=100003}),{structureCap=350,extraRevision=3})
    server=true
end
print('PASS: the five start levels ride the second record: packing, extremes under 2^24, strict refusals, revision, 0.2.4 shape both ways')

-- The Monitoring Stand's settings records (src/stand.lua) ride on the same Palbox: four hidden components with
-- Z = 12,000,000 + k*128 + revision. Every preview decoder from 0.2.0 on drops a Z whose Palbox cap passes 64
-- (a Z over 9,328,320), so the records are no preview record; they must also leave the preview's own alone.
do
    local Stand=dofile(root..'src/stand.lua')(withUtil({fs={open=function() end},config={},guard=function(_,f) return pcall(f) end,
        log=function() end,valid=E.valid,objects=E.objects,runtime={isAuthority=function() return true end},preview=make(withUtil(E))}))
    -- Values that a preview decoder would take as its own if Z let them: X and Y inside 9999..40001.
    local s=Stand.settings({})
    s.minFightLevel,s.restSanity,s.breakHours=50,0,Stand.hourSet(20000)
    s.groupHours.A,s.groupHours.B,s.groupHours.C,s.groupHours.D=Stand.hourSet(15000),Stand.hourSet(25000),Stand.hourSet(30000),Stand.hourSet(12000)
    local records=Stand.records(s,1,5)
    assert(records[1].X==32818 and records[1].Y==20000 and records[2].X==15000 and records[2].Y==25000
        and records[3].X==30000 and records[3].Y==12000,'fixture: record values in the preview\'s own window')
    local function trapped(box,list)
        for _,at in ipairs(list) do
            local c=box:AddComponentByClass(class,true,{Translation={X=0,Y=0,Z=0}},false)
            c:K2_SetRelativeLocation(at)
        end
    end
    local standHost=box('standAndPreviewPalbox')
    trapped(standHost,records)
    E.runtime.bonuses=function() return {rangeEnabled=true,chestCap=20} end
    server=true;boxes={standHost}
    local pub=make(withUtil(E));local before=created
    pub.refresh();pub.publish(standHost,base,145);pub.finish()
    assert(created==before+1 and #standHost.components==6,'the preview adds its one record beside the five')
    local preview=standHost.components[6]
    assert(preview.RelativeLocation.X==14000 and preview.RelativeLocation.Y==14500 and preview.RelativeLocation.Z==-(1+9+1001*41),'its record is the version 4 stamp')
    for i,at in ipairs(records) do
        local c=standHost.components[i]
        assert(c.alive and c.RelativeLocation.X==at.X and c.RelativeLocation.Y==at.Y and c.RelativeLocation.Z==at.Z,'stand record '..i..' untouched')
    end
    pub.refresh();pub.publish(standHost,base,145);pub.finish()
    assert(created==before+1,'the next publish adopts its own record, not a stand record')
    pub.refresh();pub.finish()
    assert(not preview.alive,'removing the preview removes the preview')
    for i,at in ipairs(records) do assert(standHost.components[i].alive and standHost.components[i].RelativeLocation.Z==at.Z) end
    -- A client with the five records and no preview reads no preview; with both it reads the preview.
    local remote2=box('clientWithStand')
    trapped(remote2,records)
    server=false;boxes={remote2}
    local reader=make(withUtil(E));reader.refresh()
    assert(reader.read(base,3500,9,4900)==nil and reader.revision(base)==nil,'stand records alone are no preview')
    trapped(remote2,{{X=14000,Y=14500,Z=441050}})
    reader.refresh()
    assert(reader.read(base,3500,9,4900)==145,'the preview beside the stand records')
    for _,fixture in ipairs({'preview_0_2_2','preview_0_2_3'}) do
        local old=dofile(root..'tests/fixtures/'..fixture..'.lua')(E)
        old.refresh()
        assert(old.read(base,3500,9,4900)==145,fixture..' keeps its record beside the stand records')
        boxes={box('standOnly')};trapped(boxes[1],records);old.refresh()
        assert(old.read(base,3500,9,4900)==nil,fixture..' reads no preview from the stand records')
        boxes={remote2}
    end
    -- The decoders refuse the whole range, whatever X and Y say.
    for k=0,4 do for rev=0,127 do
        local z=12000000+k*128+rev
        remote2.components[6].RelativeLocation={X=14000,Y=14500,Z=z}
        reader.refresh()
        assert(reader.read(base,3500,9,4900)==nil,'Z '..z..' is no preview record')
    end end
end
print('PASS: stand settings records leave the preview\'s records untouched, and no preview decoder reads them')

-- (14 Dec, perf audit) a board's check of its Palbox: the name objects.all has just compared, not two more engine reads.
-- Per serve of a held record: 1 GetFullName (the record's) instead of 4 (the record twice, the Palbox twice).
do
    local reads={}
    local function counted(o,name) o.GetFullName=function() reads[name]=(reads[name] or 0)+1;return name end;return o end
    local pb=counted(box('boardPalbox'),'boardPalbox')
    local listed={pb}
    local E3={range=E.range,runtime={isAuthority=function() return true end},valid=E.valid,log=function() end}
    E3.objects={find=function(p) return StaticFindObject(p) end,
        all=function(n) assert(n=='BP_BuildObject_PalBoxV2_C');return listed,{'boardPalbox'} end}
    local P=make(withUtil(E3))
    local board=P.board(13000001)
    local found,names=P.palboxes()
    local key=next(found)
    assert(found[key]==pb and names[key]=='boardPalbox','palboxes also gives the full name objects.all compared')
    board.show(key,pb,{X=1,Y=0,Z=13000001})
    local record=pb.components[#pb.components]
    counted(record,'boardRecord')
    board.show(key,pb,{X=1,Y=0,Z=13000001})   -- kept anew once, by its counted name
    reads={}
    for _=1,5 do board.show(key,pb,{X=2,Y=0,Z=13000001}) end
    assert((reads.boardPalbox or 0)==0,'the Palbox\'s name is not read again: '..tostring(reads.boardPalbox))
    assert(reads.boardRecord==5,'one read of the record per serve: '..tostring(reads.boardRecord))
    assert(record.RelativeLocation.X==2 and #pb.components==1,'the record is moved in place, none made')
    -- Called with a Palbox the latest list did not give (a request hook's own), the board reads its name, as before.
    local other=counted(box('boardPalbox'),'boardPalbox')
    other.components=pb.components
    reads={}
    board.show(key,other,{X=3,Y=0,Z=13000001})
    assert(reads.boardPalbox==1 and record.RelativeLocation.X==3 and #pb.components==1,'an unlisted Palbox of the same name: one read, same record')
    -- A new Palbox under the same base (another name) is no longer the board's: its records are searched again.
    local fresh=counted(box('newPalbox'),'newPalbox')
    listed={fresh}
    E3.objects.all=function() return listed,{'newPalbox'} end
    P.palboxes()
    local before=created
    board.show(key,fresh,{X=4,Y=0,Z=13000001})
    assert(created==before+1 and fresh.components[1].RelativeLocation.X==4 and record.RelativeLocation.X==3,'a new Palbox gets its own record')
    -- Hide drops the record on the Palbox it was made on.
    board.hide(key)
    assert(not fresh.components[1].alive and record.alive,'hide drops the current record only')
end
print('PASS: a board checks its Palbox by the listed name: one engine read per serve of a held record')
