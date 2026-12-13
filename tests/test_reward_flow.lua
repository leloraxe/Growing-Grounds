-- Real settings -> range/runtime -> preview wire -> runtime -> reward painter.
-- Only native objects, network delivery and settings file I/O are simulated.
local root=assert(arg[1])
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local fixture=assert(loadfile(root..'tests/test_ui.lua'))('fixture')
local E,UI,screen=fixture.env,fixture.ui,fixture.screen
local Range=dofile(root..'src/range.lua')
local settingsFactory=dofile(root..'src/settings.lua')
local runtimeFactory=dofile(root..'src/runtime.lua')
local previewFactory=dofile(root..'src/preview.lua')
local worldId=string.rep('A',32)
local files={}
local fs={}
function fs.open(path,mode)
    if mode=='r' then
        local value=files[path]
        if not value then return nil,'missing',2 end
        return {lines=function() return value:gmatch('[^\r\n]+') end,close=function() return true end}
    end
    return {write=function(_,value) files[path]=value;return true end,close=function() return true end}
end
function fs.rename(from,to) assert(files[from]);files[to],files[from]=files[from],nil;return true end
function fs.remove(path) files[path]=nil;return true end
-- The server's config.lua as shipped: it names both start levels (one without them is a 0.2.4 file, kept to its rules).
local shippedStarts={chestStartLevel=10,palExpStartLevel=10}
local store=settingsFactory('',Range,shippedStarts,fs)
store.save(worldId,{chestStartLevel=10,palExpStartLevel=10,growthPercentPerLevel=4,maxRangeBonusPercent=100,maxChestBonusSlots=18,
    startingPalboxBoxes=1,maxPalboxBoxes=16})

local function obj(name,value)
    value=value or {}
    function value:IsValid() return true end
    function value:GetFullName() return name end
    return value
end
local id={A=1,B=2,C=3,D=4}
local function base(name,authority)
    return obj(name,{authority=authority,level=10,AreaRange=3500,
        IsAvailable=function() return true end,
        GetLevel=function(self) return self.level end,
        GetRange=function(self) return self.AreaRange end,
        GetId=function() return id end,GetGroupIdBelongTo=function() return id end,
        GetTransform=function() return {Translation={X=0,Y=0,Z=0}} end})
end
local host,remote=base('host-base',true),base('client-base',false)
local native=obj('native-settings',{BaseCampAreaRange=3500})
local utility=obj('utility',{
    IsServer=function(_,context) return context.authority end,
    GetGameSetting=function() return native end,
    GetBaseCampManager=function() return nil end})
local levelTable=obj('levels',{GetMaxLevel=function() return 35 end})
local componentClass=obj('Class /Script/Engine.SceneComponent')
local function box(name,authority)
    local concrete=obj(name..'-concrete',{BaseCampId=id})
    local model=obj(name..'-model',{GetConcreteModel=function() return concrete end})
    local actor=obj(name,{authority=authority,bReplicates=true,components={},
        GetModel=function() return model end,IsA=function() return true end,
        FlushNetDormancy=function() end,ForceNetUpdate=function() end})
    function actor:K2_GetComponentsByClass()
        local result={}
        for _,component in ipairs(self.components) do
            result[#result+1]={get=function() return component end}
        end
        return result
    end
    function actor:AddComponentByClass(_,_,transform)
        local component=obj(name..'-preview',{
            RelativeLocation=transform.Translation,RelativeScale3D=transform.Scale3D,
            GetClass=function() return componentClass end,GetOwner=function() return actor end,
            SetMobility=function() end,SetComponentTickEnabled=function() end,
            SetVisibility=function() end,SetHiddenInGame=function() end,SetIsReplicated=function() end})
        function component:K2_SetRelativeLocation(value) self.RelativeLocation=value end
        function component:SetRelativeScale3D(value) self.RelativeScale3D=value end
        self.components[#self.components+1]=component
        return component
    end
    return actor
end
local hostBox,clientBox=box('server-box',true),box('client-box',false)
local uiObjects=E.objects
local function objects(model,actor)
    return {
        find=function(path)
            if path=='/Script/Pal.Default__PalUtility' then return utility end
            if path=='/Script/Engine.SceneComponent' then return componentClass end
            return uiObjects.find(path)
        end,
        first=function(name) if name=='PalMasterDataTableAccess_BaseCampLevelData' then return levelTable end end,
        all=function(name)
            if name=='PalBaseCampModel' then return {model} end
            if name=='BP_BuildObject_PalBoxV2_C' then return {actor} end
            if name=='WBP_IngameMenu_Mission_C' then return {screen} end
            return {}
        end,
    }
end
local server={root=root,range=Range,config={},valid=E.valid,log=E.log,
    guard=function(_,fn) return pcall(fn) end,objects=objects(host,hostBox),
    policy=function() return store.get(worldId) end}
server.runtime=runtimeFactory(withUtil(server))
server.preview=previewFactory(withUtil(server))
E.range=Range
E.config={growthPercentPerLevel=20,maxRangeBonusPercent=300,maxChestBonusSlots=42,
    startingPalboxBoxes=96,maxPalboxBoxes=96,maxTorchBonusPercent=1000,maxPalExpBonusPercent=350,maxStructureHealthBonusPercent=1000} -- deliberately incompatible local defaults
E.objects=objects(remote,clientBox)
E.runtime=runtimeFactory(withUtil(E))
E.preview=previewFactory(withUtil(E))
fixture.runtime.snapshot=E.runtime.snapshot
screen.GetBaseCampModel=function() return remote end
screen.CanLevelup=true

local function publish()
    server.runtime.apply(host)
    local snapshot=server.runtime.snapshot(host)
    server.preview.refresh()
    server.preview.publish(hostBox,host,snapshot.nextPercent,snapshot.maximumPercent)
    server.preview.finish()
    local component,second=hostBox.components[1],hostBox.components[2]
    return {level=host.level,radius=host.AreaRange,location=component.RelativeLocation,scale=component.RelativeScale3D,
        extra=second and second.alive~=false and second.RelativeLocation or {X=0,Y=0,Z=0}}
end
local component=clientBox:AddComponentByClass(componentClass,true,{Translation={X=0,Y=0,Z=0},Scale3D={X=1,Y=1,Z=1}})
-- The second record (structure health cap) arrives on its own component.
local extraComponent=clientBox:AddComponentByClass(componentClass,true,{Translation={X=0,Y=0,Z=0},Scale3D={X=1,Y=1,Z=1}})
local function deliver(packet,field)
    if field=='level' then remote.level=packet.level
    elseif field=='radius' then remote.AreaRange=packet.radius
    elseif field=='location' then component.RelativeLocation=packet.location
    elseif field=='scale' then component.RelativeScale3D=packet.scale
    elseif field=='extra' then extraComponent.RelativeLocation=packet.extra end
    E.preview.refresh();UI.refresh()
end
local fields={'level','radius','location','scale'}
local function complete(packet) for _,field in ipairs(fields) do deliver(packet,field) end deliver(packet,'extra') end
local function row(key)
    for _,value in ipairs(fixture.rows()) do
        if value.Text_Efefct.value==E.texts()[key] then return value end
    end
    error('Missing reward '..key)
end
local function values(key,current,following)
    local reward=row(key)
    assert(reward.visibility==4 and reward.Text_Num_Pre.value==tostring(current),key..' current')
    assert(reward.Text_Num_Aft.value==tostring(following),key..' next')
end
local initial=publish();complete(initial)
-- The server's defaults: chest slots and Pal EXP start at level 10, so level 10 shows 0 -> 1 and 0 -> 6%.
values('rangeRow',36,40);values('chestRow',0,1);values('palboxRow',5,5)
-- The torch value comes from the server's replicated cap (350) and the level table, never from the
-- client's own 1000: +10% per level counted from level 1.
local function torch(current,following)
    local snapshot=E.runtime.snapshot(remote)
    assert(snapshot.torchCurrent==current and snapshot.torchNext==following,
        'torch '..tostring(snapshot.torchCurrent)..'/'..tostring(snapshot.torchNext)..' expected '..tostring(current)..'/'..tostring(following))
end
torch(100,110)
local function torchRow(current,following)
    local reward=row('torchRow')
    assert(reward.visibility==4 and reward.Text_Num_Pre.value==current..'%' and reward.Text_Num_Aft.value==following..'%','torch row '..current)
end
torchRow(100,110)
-- Pal EXP likewise: the server's default 150 from level 10, +6% a level, never the client's own 350.
local function palExp(current,following)
    local snapshot=E.runtime.snapshot(remote)
    assert(snapshot.palExpCurrent==current and snapshot.palExpNext==following,
        'Pal EXP '..tostring(snapshot.palExpCurrent)..'/'..tostring(snapshot.palExpNext)..' expected '..tostring(current)..'/'..tostring(following))
end
local function palExpRow(current,following)
    local reward=row('palExpRow')
    assert(reward.visibility==4 and reward.Text_Num_Pre.value==current..'%' and reward.Text_Num_Aft.value==following..'%','Pal EXP row '..current)
end
palExp(0,6);palExpRow(0,6)
-- Structure health: the server's default 350 over 35 levels, +10% a level, from the second record.
local function structure(current,following)
    local snapshot=E.runtime.snapshot(remote)
    assert(snapshot.structureCurrent==current and snapshot.structureNext==following,
        'structure '..tostring(snapshot.structureCurrent)..'/'..tostring(snapshot.structureNext)..' expected '..tostring(current)..'/'..tostring(following))
end
local function structureRow(current,following)
    local reward=row('structureRow')
    assert(reward.visibility==4 and reward.Text_Num_Pre.value==current..'%' and reward.Text_Num_Aft.value==following..'%','structure row '..current)
end
structure(100,110);structureRow(100,110)
host.level=11
local upgraded=publish()
local orders=0
local function permutations(prefix,remaining)
    if #remaining==0 then
        complete(initial)
        for _,field in ipairs(prefix) do
            deliver(upgraded,field)
            local displayed=row('rangeRow').Text_Num_Pre.value
            assert(displayed=='36' or displayed=='40','never paint the client growth rate')
            local palbox=row('palboxRow')
            if palbox.visibility==4 then assert(palbox.Text_Num_Pre.value=='5','never invent local Palbox totals') end
            local partial=E.runtime.snapshot(remote).torchCurrent
            assert(partial==nil or partial==100 or partial==110,'never paint a guessed torch value, got '..tostring(partial))
            local exp=E.runtime.snapshot(remote).palExpCurrent
            assert(exp==nil or exp==0 or exp==6,'never paint a guessed Pal EXP value, got '..tostring(exp))
            local slots=E.runtime.snapshot(remote).chestCurrent
            assert(slots==nil or slots==0 or slots==1,'never paint a guessed chest value, got '..tostring(slots))
        end
        -- This world's saved cap is 18 slots: 0.72 and 1.44 from level 10, both round to 1.
        values('rangeRow',40,44);values('chestRow',1,1);values('palboxRow',5,6);torch(110,120);palExp(6,12);structure(110,120)
        orders=orders+1;return
    end
    for i,field in ipairs(remaining) do
        local nextPrefix,nextRemaining={table.unpack(prefix)},{}
        nextPrefix[#nextPrefix+1]=field
        for j,value in ipairs(remaining) do if i~=j then nextRemaining[#nextRemaining+1]=value end end
        permutations(nextPrefix,nextRemaining)
    end
end
permutations({},fields);assert(orders==24)

-- Persist and reload a server policy without changing the base's level.
store.save(worldId,{chestStartLevel=10,palExpStartLevel=10,growthPercentPerLevel=7,maxRangeBonusPercent=140,maxChestBonusSlots=42,
    startingPalboxBoxes=8,maxPalboxBoxes=64,maxTorchBonusPercent=200,maxPalExpBonusPercent=140,maxStructureHealthBonusPercent=200})
store=settingsFactory('',Range,shippedStarts,fs)
local changed=publish()
deliver(changed,'location') -- mismatched radius: keep the last coherent menu
torch(nil,nil) -- a pending preview shows no torch value, stale or guessed
screen.active=false;UI.refresh();screen.active=true
for _,key in ipairs({'rangeRow','chestRow','palboxRow'}) do fixture.reconstruct(row(key)) end
UI.refresh();values('rangeRow',40,44)
deliver(changed,'scale');deliver(changed,'radius')
values('rangeRow',70,77);values('chestRow',2,3);values('palboxRow',24,26) -- 42 from level 10: 1.68, 3.36
torch(63,69) -- round(200*11/35), round(200*12/35)
torchRow(63,69)
palExp(6,11);palExpRow(6,11) -- 140 from level 10: 5.6, 11.2
deliver(changed,'extra');structure(63,69);structureRow(63,69) -- 200*11/35, 200*12/35
fixture.setLanguage('fr');UI.refresh()
values('rangeRow',70,77);values('palboxRow',24,26)
local created,writes,prepasses=fixture.counters()
UI.refresh();UI.refresh()
local createdAfter,writesAfter,prepassesAfter=fixture.counters()
assert(created==createdAfter and writes==writesAfter and prepasses==prepassesAfter,'idle UI does no rebuilding or repainting')

-- An older server (scale.Y < 9409) carries no torch cap: absent, whatever the client's own settings say.
do
    local scale=component.RelativeScale3D
    assert(scale.Y>=9409,'the new publish carries the torch cap')
    component.RelativeScale3D={X=scale.X,Y=scale.Y%9409,Z=scale.Z};E.preview.refresh();UI.refresh()
    torch(nil,nil);values('palboxRow',24,26)
    component.RelativeScale3D=scale;E.preview.refresh();UI.refresh();torch(63,69)
end
-- An older server (scale.X <= 40001) carries no Pal EXP cap: absent, the rest unchanged.
do
    local scale=component.RelativeScale3D
    assert(scale.X>=46080,'the new publish carries the Pal EXP cap')
    component.RelativeScale3D={X=scale.X%46080,Y=scale.Y,Z=scale.Z};E.preview.refresh();UI.refresh()
    palExp(nil,nil);torch(63,69);values('palboxRow',24,26)
    assert(row('palExpRow').visibility==1,'no Pal EXP cap hides the row')
    component.RelativeScale3D=scale;E.preview.refresh();UI.refresh();palExp(6,11);palExpRow(6,11)
end
-- The second record not there yet: no structure row, and chest slots and Pal EXP wait for their
-- start levels; the rest unchanged.
do
    local extra=extraComponent.RelativeLocation
    extraComponent.RelativeLocation={X=0,Y=0,Z=0};E.preview.refresh();UI.refresh()
    structure(nil,nil);palExp(nil,nil);torch(nil,nil)
    assert(E.runtime.snapshot(remote).chestCurrent==nil and E.runtime.snapshot(remote).palboxCurrent==nil,
        'chest slots, torches and the Palbox wait for the start levels')
    assert(row('structureRow').visibility==1,'no second record hides the structure row')
    extraComponent.RelativeLocation=extra;E.preview.refresh();UI.refresh();structure(63,69);structureRow(63,69)
    palExp(6,11);values('chestRow',2,3);torch(63,69);values('palboxRow',24,26)
end
-- A 0.2.4 server: the second record without start levels (Y = 0) gives that version's rules.
do
    local extra=extraComponent.RelativeLocation
    extraComponent.RelativeLocation={X=extra.X%1024,Y=0,Z=extra.Z};E.preview.refresh();UI.refresh()
    palExp(44,48);values('chestRow',12,14) -- 140*11/35, 140*12/35; 42 over levels 1..35
    extraComponent.RelativeLocation=extra;E.preview.refresh();UI.refresh();palExp(6,11)
end
-- The setting 0 switches the torch off on the wire too.
store.save(worldId,{chestStartLevel=10,palExpStartLevel=10,growthPercentPerLevel=7,maxRangeBonusPercent=140,maxChestBonusSlots=42,
    startingPalboxBoxes=8,maxPalboxBoxes=64,maxTorchBonusPercent=0,maxPalExpBonusPercent=140,maxStructureHealthBonusPercent=200})
store=settingsFactory('',Range,shippedStarts,fs)
complete(publish());assert(component.RelativeScale3D.Y<9409);torch(nil,nil);values('palboxRow',24,26);palExp(6,11)
store.save(worldId,{chestStartLevel=10,palExpStartLevel=10,growthPercentPerLevel=7,maxRangeBonusPercent=140,maxChestBonusSlots=42,
    startingPalboxBoxes=8,maxPalboxBoxes=64,maxTorchBonusPercent=200,maxPalExpBonusPercent=0,maxStructureHealthBonusPercent=200})
store=settingsFactory('',Range,shippedStarts,fs)
complete(publish());assert(component.RelativeScale3D.X<46080,'Pal EXP 0 is off on the wire');palExp(nil,nil);torch(63,69);structure(63,69)
store.save(worldId,{chestStartLevel=10,palExpStartLevel=10,growthPercentPerLevel=7,maxRangeBonusPercent=140,maxChestBonusSlots=42,
    startingPalboxBoxes=8,maxPalboxBoxes=64,maxTorchBonusPercent=200,maxPalExpBonusPercent=140,maxStructureHealthBonusPercent=0})
store=settingsFactory('',Range,shippedStarts,fs)
complete(publish());assert(extraComponent.RelativeLocation.X%1024==0,'structure health 0 is off on the wire');structure(nil,nil);palExp(6,11)
store.save(worldId,{chestStartLevel=10,palExpStartLevel=10,growthPercentPerLevel=7,maxRangeBonusPercent=140,maxChestBonusSlots=42,
    startingPalboxBoxes=8,maxPalboxBoxes=64,maxTorchBonusPercent=200,maxPalExpBonusPercent=140,maxStructureHealthBonusPercent=200})
store=settingsFactory('',Range,shippedStarts,fs)
complete(publish());torch(63,69)

-- Start levels of the Palbox, torches and structure health: all three at 5. Nothing is given up to level 5,
-- so their cells stay hidden at level 4 and appear at level 5, the upgrade that gives the first bonus.
do
    store.save(worldId,{chestStartLevel=10,palExpStartLevel=10,growthPercentPerLevel=7,maxRangeBonusPercent=140,maxChestBonusSlots=42,
        startingPalboxBoxes=8,maxPalboxBoxes=64,palboxStartLevel=5,maxTorchBonusPercent=350,torchStartLevel=5,
        maxPalExpBonusPercent=140,maxStructureHealthBonusPercent=350,structureStartLevel=5})
    store=settingsFactory('',Range,shippedStarts,fs)
    host.level=4;complete(publish())
    local starts=extraComponent.RelativeLocation
    assert(starts.Y==10+64*10+4096*5 and starts.X==350+1024*(5+64*5),'the second record carries all five start levels')
    local snapshot=E.runtime.snapshot(remote)
    assert(snapshot.torchStart==nil and snapshot.palboxStartLevel==5)
    torch(0,0);structure(0,0)
    assert(snapshot.palboxCurrent==8 and snapshot.palboxNext==8)
    for _,key in ipairs({'palboxRow','torchRow','structureRow'}) do assert(row(key).visibility==1,key..' hidden at level 4') end
    host.level=5;complete(publish())
    torch(0,12);structure(0,12);values('palboxRow',8,10);torchRow(0,12);structureRow(0,12)
    host.level=6;complete(publish())
    torch(12,23);structure(12,23);values('palboxRow',10,12)
    host.level=35;complete(publish())
    torch(350,350);structure(350,350);values('palboxRow',64,64)
    -- A fixed capacity (starting = maximum boxes) shows from level 1 whatever its start level, as at start 1.
    local saved={chestStartLevel=10,palExpStartLevel=10,growthPercentPerLevel=7,maxRangeBonusPercent=140,maxChestBonusSlots=42,
        startingPalboxBoxes=8,maxPalboxBoxes=64,palboxStartLevel=5,maxTorchBonusPercent=350,torchStartLevel=5,
        maxPalExpBonusPercent=140,maxStructureHealthBonusPercent=350,structureStartLevel=5}
    local fixed={};for k,v in pairs(saved) do fixed[k]=v end;fixed.startingPalboxBoxes=64
    store.save(worldId,fixed);store=settingsFactory('',Range,shippedStarts,fs)
    host.level=3;complete(publish())
    assert(row('palboxRow').visibility~=1,'a fixed capacity shows at level 3 with start level 5');values('palboxRow',64,64)
    store.save(worldId,saved);store=settingsFactory('',Range,shippedStarts,fs)
    host.level=35;complete(publish())
    -- A 0.2.4 server: no start levels on the wire, the old rules from level 1.
    host.level=11;complete(publish())
    local extra=extraComponent.RelativeLocation
    extraComponent.RelativeLocation={X=extra.X%1024,Y=0,Z=extra.Z};E.preview.refresh();UI.refresh()
    torch(Range.torchBonus(11,350,35),Range.torchBonus(12,350,35))
    structure(Range.structureHealthBonus(11,350,35),Range.structureHealthBonus(12,350,35))
    values('palboxRow',Range.palboxTotal(11,{startingPalboxBoxes=8,maxPalboxBoxes=64},35),Range.palboxTotal(12,{startingPalboxBoxes=8,maxPalboxBoxes=64},35))
    host.level=11
end

server.config.resetToVanilla=true
complete(publish())
assert(component.RelativeScale3D.Y<9409,'reset publishes no torch cap');torch(nil,nil)
assert(component.RelativeScale3D.X<46080,'reset publishes no Pal EXP cap');palExp(nil,nil)
assert(extraComponent.RelativeLocation.X%1024==0,'reset publishes no structure health cap');structure(nil,nil)
for _,key in ipairs({'rangeRow','chestRow','palboxRow','torchRow','palExpRow','structureRow'}) do assert(row(key).visibility==1,'reset hides '..key) end
assert(remote.AreaRange==3500 and server.runtime.apply(remote)==false,'client never gains authority')
print('PASS: persisted server policy through real runtime/preview/UI, 24 delivery orders, reopen, localization, idle and reset')
