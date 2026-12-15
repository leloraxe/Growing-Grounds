local root = assert(arg[1], 'pass the mod root with trailing slash')
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local Range = dofile(root .. 'src/range.lua')
local function near(a,b) assert(math.abs(a-b)<0.00001, tostring(a)..' != '..tostring(b)) end
local function ref(level,cap,levels,growth)
    return math.min(cap,math.floor(math.min(cap,(growth or 4)*(level-1))+.5))
end
local function spreadRef(level,cap,levels)
    levels=levels or 35
    return math.min(cap,math.floor(cap*(level-1)/(levels-1)+.5))
end
assert(Range.settings().growthPercentPerLevel==4)
assert(dofile(root..'config.lua').growthPercentPerLevel==4)
assert(Range.settings().maxRangeBonusPercent==100)
do
    local shipped=dofile(root..'config.lua')
    local defaults=Range.settings()
    local Texts=dofile(root..'src/texts.lua')
    local fields=Range.settingFields()
    assert(#fields==16,'thirteen numeric world settings and the three switches (colours, colour research, glyphs)')
    for _,spec in ipairs(fields) do
        -- a switch is true / false in config.lua and 1 / 0 here
        local configured=shipped[spec.key]
        if spec.flag then configured=configured==true and 1 or configured==false and 0 end
        assert(configured==spec.default and defaults[spec.key]==spec.default,
            'editable config and runtime defaults disagree for '..spec.key)
        assert(spec.default>=spec.min and spec.default<=spec.max)
        for _,culture in ipairs(Texts.cultures) do
            local texts=Texts.get(culture)
            assert(type(texts[spec.title])=='string' and type(texts[spec.tip])=='string',
                'missing setting translation for '..spec.key..' in '..culture)
        end
    end
    fields[1].default=-999;fields[1].max=-999;fields[1].key='not-a-setting'
    assert(Range.settings().growthPercentPerLevel==4 and Range.settingFields()[1].max==20,
        'consumer metadata must not mutate runtime defaults or bounds')
end
for level,bonus in pairs({[1]=0,[2]=4,[8]=28,[11]=40,[25]=96,[26]=100,[35]=100}) do
    near(Range.percent(level),100+bonus)
    near(Range.radius(3500,level),3500*(100+bonus)/100)
end
for cap=0,300 do
    for growth=0,20 do
        local previous=0
        for level=1,40 do
            local actual=Range.percent(level,{growthPercentPerLevel=growth,maxRangeBonusPercent=cap})-100
            assert(actual==ref(level,cap,nil,growth) and actual>=previous and actual<=cap)
            previous=actual
        end
    end
end
for _,growth in ipairs({0.1,0.5,1.5,2.94,4.5,20}) do
    for _,cap in ipairs({0.4,1,57.3,100,300}) do
        for level=1,40 do near(Range.percent(level,{growthPercentPerLevel=growth,maxRangeBonusPercent=cap}),100+ref(level,cap,nil,growth)) end
    end
end
-- Rate and cap are independently stored; neither zero erases the other.
local off=Range.settings({growthPercentPerLevel=0,maxRangeBonusPercent=150})
assert(off.growthPercentPerLevel==0 and off.maxRangeBonusPercent==150)
assert(Range.percent(35,off)==100)
assert(Range.settings({growthPercentPerLevel=7,maxRangeBonusPercent=0}).growthPercentPerLevel==7)
assert(Range.settings({growthPercentPerLevel=99}).growthPercentPerLevel==20)
assert(Range.settings({growthPercentPerLevel=-1}).growthPercentPerLevel==0)
assert(Range.settings({growthPercentPerLevel=0/0}).growthPercentPerLevel==4)
assert(Range.settings({maxRangeBonusPercent=999}).maxRangeBonusPercent==300)
near(Range.percent(8,{maxRangePercent=150,growthPercentPerLevel=5}),135)
near(Range.percent(35,{maxRangePercent=999}),200)
near(Range.percent(35,{growthPercentPerLevel=1,maxRangeBonusPercent=300}),134)
near(Range.percent(35,{growthPercentPerLevel=4,maxRangeBonusPercent=140}),236)
near(Range.percent(35,{growthPercentPerLevel=10,maxRangeBonusPercent=300}),400)
-- Enlarging the level table does not change the chosen gain per upgrade.
for _,levels in ipairs({2,35,40,50}) do near(Range.percent(10,nil,levels),136) end
near(Range.placementDistance(3500),14000)
for _,bad in ipairs({0,-1,1.5,math.huge,0/0,'8'}) do assert(not pcall(Range.percent,bad)) end
for _,bad in ipairs({0,-1,math.huge,0/0,'3500'}) do assert(not pcall(Range.radius,bad,8)) end
for _,bad in ipairs({0,-1,1.5,math.huge,0/0,'8'}) do assert(not pcall(Range.storageBonus,bad)) end
print('PASS: independent rate/cap, whole-percent progression, zero switches, bounds and legacy total migration')

local function valid(o) return o and o:IsValid() end
local function obj(t) t.IsValid=function() return true end; return t end
local zero={A=0,B=0,C=0,D=0}
local baseId={A=1,B=0,C=0,D=0}
local groupId={A=7,B=0,C=0,D=0}
local settings=obj({BaseCampAreaRange=3500,BaseCampNeighborMinimumDistance=8000,
    BaseCampNeighborMinimumDistance_PVP=20000,GetFullName=function() return 'settings' end})
local registered={}
local mapObjects={}
local base
local manager=obj({
    GetInRangedBaseCamp=function(_,loc) return loc.inside and base or nil end,
    OnCreateMapObjectModelInServer=function(_,model) registered[#registered+1]=model end,
})
local util={GetGameSetting=function() return settings end,
    IsServer=function(_,model) return model.authority end,
    GetBaseCampManager=function() return manager end}
StaticFindObject=function() return util end
FindFirstOf=function() return obj({GetMaxLevel=function() return 35 end}) end
FindAllOf=function(class) return class=='PalMapObjectModel' and mapObjects or {} end
local E={root=root,range=Range,config={resetToVanilla=false},valid=valid,log=function() end,
    guard=function(_,fn) return true,fn() end}
E.objects={find=function(p) return StaticFindObject(p) end,all=function(n) return FindAllOf and FindAllOf(n) or {} end,first=function(n) return FindFirstOf and FindFirstOf(n) end}
local function newBase(level,radius,authority)
    return obj({AreaRange=radius,level=level,authority=authority,bTemporary=false,
        IsAvailable=function() return true end,
        GetLevel=function(self) return self.level end,
        GetRange=function(self) return self.AreaRange end,
        GetId=function() return baseId end,
        GetTransform=function() return {Translation={X=0,Y=0,Z=0}} end,
        GetGroupIdBelongTo=function() return groupId end})
end
local function structure(group,camp,inside)
    return obj({GroupIdBelongTo=group,BaseCampIdBelongTo=camp,WorkableBounds={Location={inside=inside}}})
end
local eligible=structure(groupId,zero,true)
mapObjects={eligible,structure({A=8,B=0,C=0,D=0},zero,true),structure(groupId,baseId,true),structure(groupId,zero,false)}
local function at(level,cap,baseline) return (baseline or 3500)*(100+ref(level,cap or 100))/100 end
local Runtime=dofile(root..'src/runtime.lua')(withUtil(E))
base=newBase(8,3500,true)
assert(Runtime.apply(base)); near(base.AreaRange,at(8))
assert(#registered==1 and registered[1]==eligible, 'only unassigned same-guild in-range structure qualifies')
for i=1,20 do assert(not Runtime.apply(base)); near(base.AreaRange,at(8)) end
base.level=9; assert(Runtime.apply(base)); near(base.AreaRange,at(9))
local reloaded=dofile(root..'src/runtime.lua')(withUtil(E))
assert(not reloaded.apply(base)); near(base.AreaRange,at(9))
local second=newBase(2,3500,true); reloaded.apply(second); near(second.AreaRange,at(2))
local client=newBase(8,3500,false)
assert(not reloaded.apply(client)); near(client.AreaRange,3500)
assert(reloaded.snapshot(client).nextPercent==nil, 'unmodded server must not advertise 132%')
client.AreaRange=4480; assert(reloaded.snapshot(client).nextPercent==nil,
    'matching current radius cannot prove remote cap or overlap rules')
local levelOne=newBase(1,3500,false)
assert(reloaded.snapshot(levelOne).nextPercent==nil, 'level-one vanilla radius cannot establish server support')
base.bTemporary=true; base.level=10
assert(not reloaded.apply(base)); near(base.AreaRange,at(9))
base.bTemporary=false
E.config.resetToVanilla=true; assert(reloaded.apply(base)); near(base.AreaRange,3500)
E.config.resetToVanilla=false
reloaded.updatePlacement(base)
near(settings.BaseCampNeighborMinimumDistance,14000)
near(settings.BaseCampNeighborMinimumDistance_PVP,20000)
near(settings.BaseCampAreaRange,3500)
E.config.maxRangePercent=150
reloaded.updatePlacement(base); near(settings.BaseCampNeighborMinimumDistance,10500)
E.config.resetToVanilla=true
reloaded.updatePlacement(base); near(settings.BaseCampNeighborMinimumDistance,8000)
near(settings.BaseCampNeighborMinimumDistance_PVP,20000)
local rings={}
for _,name in ipairs({'AreaRange','AreaRange1'}) do
    rings[name]=obj({RelativeScale3D={X=70,Y=70,Z=100},
        GetFullName=function() return name end,
        SetRelativeScale3D=function(self,v) self.RelativeScale3D=v end})
end
local concrete=obj({BaseCampId=baseId,bForRaidBossArea=false})
local mapModel=obj({GetConcreteModel=function() return concrete end})
local actor=obj({GetModel=function() return mapModel end,AreaRange=rings.AreaRange,AreaRange1=rings.AreaRange1})
base.AreaRange=4725
reloaded.updateRing(actor,{['1:0:0:0']=base})
near(rings.AreaRange.RelativeScale3D.X,94.5)
near(rings.AreaRange1.RelativeScale3D.X,94.51)
near(rings.AreaRange.RelativeScale3D.Z,100)
reloaded.updateRing(actor,{['1:0:0:0']=base}); near(rings.AreaRange.RelativeScale3D.X,94.5)
print('PASS: growth, reload idempotence, authority, guild ownership, client display, reset, boundary scaling')

-- A guest is a machine the engine says is NOT the server for the game's time manager; no manager yet, or a failing call, is not one.
do
    local RT=dofile(root..'src/runtime.lua')(withUtil(E))
    local manager=obj({authority=true})
    assert(RT.isGuest()==false,'no tracking in this fake: not a guest')
    E.objects.tracked=function(name) assert(name=='PalTimeManager');return {manager} end
    assert(RT.isGuest()==false,'the host or a solo player: the server')
    manager.authority=false
    assert(RT.isGuest()==true,'a client of someone else\'s world: a guest')
    E.objects.tracked=function() return {} end
    assert(RT.isGuest()==false,'no time manager yet: unknown is not a guest')
    E.objects.tracked=nil
end
print('PASS: a guest is a machine that is not the server; unknown is not a guest')

-- The Palbox a player is placing (build state Simulation) has no base yet, and the game draws
-- its boundary at the native radius. A new base takes its guild's level at once, so the
-- boundary shows the radius the guild's bases have at that level.
do
    local savedConfig,savedFind,savedLog=E.config,FindAllOf,E.log
    local savedSpacing={settings.BaseCampNeighborMinimumDistance,settings.BaseCampNeighborMinimumDistance_PVP}
    E.config={resetToVanilla=false}
    local logs={}
    E.log=function(line) logs[#logs+1]=line end
    local RT=dofile(root..'src/runtime.lua')(withUtil(E))
    local SIMULATION,AVAILABLE=1,3
    local count=0
    local function box(state,model)
        count=count+1
        local name='Palbox'..count
        local actor=obj({CurrentState=state,GetModel=function() return model end,GetFullName=function() return name end})
        for _,field in ipairs({'AreaRange','AreaRange1'}) do
            -- The blueprint's own scales: the second surface sits 0.01 outside the first.
            local extra=field=='AreaRange1' and 0.01 or 0
            actor[field]=obj({RelativeScale3D={X=70+extra,Y=70+extra,Z=100+extra},
                SetRelativeScale3D=function(self,v) self.RelativeScale3D=v end})
        end
        return actor
    end
    local asked=0
    local function placed(id,own)
        local concrete=obj({BaseCampId=id,bForRaidBossArea=false,
            IsSameGuildInLocalPlayer=function() asked=asked+1;return own end})
        return box(AVAILABLE,obj({GetConcreteModel=function() return concrete end}))
    end
    local function camp(id,radius,authority)
        local model=newBase(20,radius,authority)
        model.GetId=function() return id end
        return model
    end
    local function native(actor)
        near(actor.AreaRange.RelativeScale3D.X,70);near(actor.AreaRange1.RelativeScale3D.X,70.01)
    end
    local function shown(actor,radius)
        near(actor.AreaRange.RelativeScale3D.X,radius/50);near(actor.AreaRange.RelativeScale3D.Y,radius/50)
        near(actor.AreaRange1.RelativeScale3D.X,radius/50+0.01)
        near(actor.AreaRange.RelativeScale3D.Z,100);near(actor.AreaRange1.RelativeScale3D.Z,100.01)
    end
    local ids={{A=11,B=0,C=0,D=0},{A=12,B=0,C=0,D=0},{A=13,B=0,C=0,D=0}}
    -- A client of a dedicated server: two bases of its guild (one held back by a neighbour)
    -- and a larger base of another guild.
    local held,full,other=camp(ids[1],5250,false),camp(ids[2],6160,false),camp(ids[3],7000,false)
    local byId={['11:0:0:0']=held,['12:0:0:0']=full,['13:0:0:0']=other}
    local boxes={placed(ids[1],true),placed(ids[2],true),placed(ids[3],false)}
    -- Nobody is placing a Palbox: no guild is asked, as on a dedicated server.
    RT.updatePlacing(boxes,byId,held)
    assert(asked==0 and #logs==0,'idle refreshes read nothing for the placement boundary')
    local ghost=box(SIMULATION,nil)
    boxes[#boxes+1]=ghost
    RT.updatePlacing(boxes,byId,held)
    shown(ghost,6160)
    assert(#logs==1 and logs[1]=='Palbox being placed: boundary shown at 6160.00 cm',tostring(logs[1]))
    for i=1,3 do native(boxes[i]) end -- placed Palboxes belong to updateRing
    for _=1,20 do RT.updatePlacing(boxes,byId,held) end
    shown(ghost,6160);assert(#logs==1,'a stable placement logs once')
    -- The guild's bases change while the Palbox is still in hand.
    full.AreaRange=6300;RT.updatePlacing(boxes,byId,held)
    shown(ghost,6300);assert(#logs==2)
    -- Only another guild's base in sight: a client cannot know its own radius, the game's stays.
    local lone=box(SIMULATION,nil)
    RT.updatePlacing({boxes[3],lone},byId,other)
    native(lone);assert(#logs==3 and logs[3]:find('radius is unknown',1,true),tostring(logs[3]))
    RT.updatePlacing({boxes[3],lone},byId,other);assert(#logs==3,'said once per Palbox in hand')
    -- Away from its bases a client has their models but not their Palboxes: its guild names them.
    local myGuild={A=40,B=0,C=0,D=0}
    held.GetGroupIdBelongTo=function() return myGuild end
    full.GetGroupIdBelongTo=function() return myGuild end
    other.GetGroupIdBelongTo=function() return {A=41,B=0,C=0,D=0} end
    util.GetLocalPlayerUID=function() return {A=5,B=6,C=7,D=8} end
    util.GetGuildByPlayerUId=function() return obj({GetId=function() return myGuild end}) end
    local far=box(SIMULATION,nil)
    RT.updatePlacing({far},byId,obj({authority=false}))
    shown(far,6300)
    util.GetLocalPlayerUID,util.GetGuildByPlayerUId=nil,nil
    -- No base at all on the machine that holds the rules: the guild's level gives the radius.
    local uid={A=5,B=6,C=7,D=8}
    local guild=obj({GetBaseCampLevel=function() return 20 end})
    util.GetLocalPlayerUID=function() return uid end
    util.GetGuildByPlayerUId=function(_,_,id) assert(id.A==5 and id.B==6 and id.C==7 and id.D==8);return guild end
    local host=obj({authority=true})
    local first=box(SIMULATION,nil)
    RT.updatePlacing({first},{},host)
    shown(first,at(20));near(at(20),6160)
    E.config.resetToVanilla=true
    local reset=box(SIMULATION,nil)
    RT.updatePlacing({reset},{},host);native(reset)
    E.config.resetToVanilla=false
    guild=nil
    local guildless=box(SIMULATION,nil)
    RT.updatePlacing({guildless},{},host);native(guildless)
    -- The same lookup is never tried by a client: its own settings are not the server's.
    guild=obj({GetBaseCampLevel=function() return 20 end})
    local remote=box(SIMULATION,nil)
    RT.updatePlacing({remote},{},obj({authority=false}));native(remote)
    util.GetLocalPlayerUID,util.GetGuildByPlayerUId=nil,nil
    -- A process is a dedicated server or not for its whole life: the engine is asked once.
    local kindAsked=0
    util.IsDedicatedServer=function() kindAsked=kindAsked+1;return true end
    for _=1,50 do assert(RT.isDedicated(host)==true) end
    assert(kindAsked==1,'the kind of process is asked once')
    util.IsDedicatedServer=function() kindAsked=kindAsked+1;return false end
    local player=dofile(root..'src/runtime.lua')(withUtil(E))
    for _=1,50 do assert(player.isDedicated(host)==false) end
    assert(kindAsked==2,'a machine with a player is asked once too')
    util.IsDedicatedServer=nil
    -- Through the refresh: the placed Palbox and the one in hand end at the same radius.
    local own=camp(ids[2],6160,false)
    local home,inHand=placed(ids[2],true),box(SIMULATION,nil)
    FindAllOf=function(class)
        if class=='PalBaseCampModel' then return {own} end
        if class=='BP_BuildObject_PalBoxV2_C' then return {home,inHand} end
        return {}
    end
    RT.refresh()
    shown(home,6160);shown(inHand,6160);near(own.AreaRange,6160)
    FindAllOf,E.config,E.log=savedFind,savedConfig,savedLog
    settings.BaseCampNeighborMinimumDistance,settings.BaseCampNeighborMinimumDistance_PVP=savedSpacing[1],savedSpacing[2]
end
print('PASS: the Palbox being placed shows its guild radius, native without a base to read, exact on the host')

-- A base of the local guild that appears soon after a Palbox was in hand was just placed:
-- its boundary gets one pulse. Nothing is asked outside that window.
do
    local savedConfig,savedBoundary,savedTime=E.config,E.boundary,os.time
    E.config={resetToVanilla=false}
    local clock=1000
    os.time=function() return clock end
    local RT=dofile(root..'src/runtime.lua')(withUtil(E))
    local asked,calls=0,{}
    local function concreteOf(own)
        return obj({BaseCampId={A=21,B=0,C=0,D=0},bForRaidBossArea=false,
            IsSameGuildInLocalPlayer=function() asked=asked+1;return own end})
    end
    local mine,theirs=concreteOf(true),concreteOf(false)
    assert(RT.justPlaced(mine)==false and asked==0,'no Palbox held yet: the guild is not asked')
    local held=obj({CurrentState=1,GetFullName=function() return 'Held' end,GetModel=function() return nil end,
        AreaRange=obj({RelativeScale3D={X=70,Y=70,Z=100},SetRelativeScale3D=function(self,v) self.RelativeScale3D=v end}),
        AreaRange1=obj({RelativeScale3D={X=70.01,Y=70.01,Z=100.01},SetRelativeScale3D=function(self,v) self.RelativeScale3D=v end})})
    RT.updatePlacing({held},{},obj({authority=false}))
    clock=clock+5
    assert(RT.justPlaced(mine)==true and RT.justPlaced(theirs)==false,'own guild only')
    local base=newBase(20,6160,false)
    E.boundary={update=function(_,_,id,radius,placed) calls[#calls+1]={id=id,placed=placed};return placed end}
    local actor=obj({GetModel=function() return obj({GetConcreteModel=function() return mine end}) end})
    RT.updateRing(actor,{['21:0:0:0']=base})
    assert(calls[1].placed==true and calls[1].id=='21:0:0:0')
    RT.updateRing(actor,{['21:0:0:0']=base})
    assert(calls[2].placed==false,'one pulse per Palbox placed')
    RT.updatePlacing({held},{},obj({authority=false}))
    clock=clock+16
    asked=0
    assert(RT.justPlaced(mine)==false and asked==0,'too long after the Palbox was in hand')
    E.config,E.boundary,os.time=savedConfig,savedBoundary,savedTime
end
print('PASS: a base placed soon after a Palbox was in hand asks for one pulse; own guild only')

local close = {
    {baseline=3500,desired=7000,maximum=7000,x=0,y=0},
    {baseline=3500,desired=7000,maximum=7000,x=10500,y=0},
}
local t=Range.separate(close); near(t[1],5250); near(t[2],5250)
close[2].desired=3500
t=Range.separate(close); near(t[1],5250); near(t[2],3500)
for radius=3500,7000,175 do
    close[2].desired=radius
    t=Range.separate(close);near(t[1],5250)
end
close[2].x=6000
local conflicts
t,conflicts=Range.separate(close)
near(t[1],3500); near(t[2],3500); assert(#conflicts==1,'pre-existing vanilla overlap is reported')
math.randomseed(188)
for trial=1,100 do
    local bases={}
    for i=1,8 do
        bases[i]={baseline=3500,desired=3500+math.random()*3500,maximum=7000,
            x=i*7000,y=math.random()*7000}
    end
    local radii=Range.separate(bases)
    local reversed={}
    for i=#bases,1,-1 do reversed[#reversed+1]=bases[i] end
    local backwards=Range.separate(reversed)
    for i,a in ipairs(bases) do
        near(radii[i],backwards[#bases-i+1])
        assert(radii[i]>=a.baseline and radii[i]<=a.desired)
        for j=i+1,#bases do
            local b=bases[j]
            local d=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
            assert(radii[i]+radii[j]<=d+0.00001,'legacy bases cannot expand into each other')
        end
    end
end
print('PASS: legacy 200% ceiling, capped configuration, future placement spacing, symmetric overlap protection')

-- Exercise the engine adapter with two different guilds and both enumeration
-- orders, rather than only testing the geometry helper.
E.config={maxRangeBonusPercent=100}
local a,b=newBase(35,7000,true),newBase(35,7000,true)
b.GetId=function() return {A=2,B=0,C=0,D=0} end
b.GetGroupIdBelongTo=function() return {A=8,B=0,C=0,D=0} end
b.GetTransform=function() return {Translation={X=10500,Y=0,Z=100000}} end
local collection={a,b}
FindAllOf=function(class) return class=='PalBaseCampModel' and collection or {} end
reloaded.refresh();near(a.AreaRange,5250);near(b.AreaRange,5250)
collection={b,a};reloaded.refresh();near(a.AreaRange,5250);near(b.AreaRange,5250)
for i=1,10 do reloaded.refresh() end
near(a.AreaRange,5250);near(b.AreaRange,5250)
b.authority=false;b.AreaRange=7000
reloaded.refresh();near(b.AreaRange,7000)
print('PASS: runtime applies stable proximity limits across guilds, ignores height bypass and never writes client radius')

-- Bonus cap is +300% maximum, not 300% total. Legacy inputs retain old behavior.
near(Range.percent(16,{maxRangeBonusPercent=300}),100+ref(16,300))
near(Range.percent(35,{maxRangeBonusPercent=300,growthPercentPerLevel=10}),400)
near(Range.radius(3500,35,{maxRangeBonusPercent=999,growthPercentPerLevel=10}),14000)
near(Range.placementDistance(3500,{maxRangeBonusPercent=300}),28000)
near(Range.percent(35,{maxRangePercent=999}),200)
near(Range.percent(35,{maxRangePercent=200,maxRangeBonusPercent=50}),150)
near(Range.percent(35,{maxRangeBonusPercent=math.huge}),200)
-- Chest slots with a start level of 1 (the 0.2.4 rule): the cap is spread over the game's 35
-- levels, to the nearest slot.
local function slots(level,cap,max) return Range.storageBonus(level,{maxChestBonusSlots=cap,chestStartLevel=1},max) end
for level,expected in pairs({[1]=0,[2]=1,[3]=1,[4]=2,[10]=5,[11]=5,[12]=6,[20]=10,[34]=17,[35]=18}) do
 near(slots(level,18,35),expected)
 near(Range.storageAtCap(level,18,35),expected) -- a preview without start level: an older server
end
-- The default (PK, 2026-12-10): 25 slots from level 10, one per level, 25 at level 35.
for level=1,45 do near(Range.storageBonus(level),math.max(0,math.min(25,level-10))) end
for level=1,45 do near(Range.storageBonus(level,nil,35),math.max(0,math.min(25,level-10))) end
-- Every start level: nothing up to it, never a step down, the whole cap at the last level.
for start=1,34 do
 for _,cap in ipairs({0,1,7,25,42,50}) do
  for _,max in ipairs({2,20,35,50}) do
   local previous=0
   for level=1,max+3 do
    local bonus=Range.storageBonus(level,{maxChestBonusSlots=cap,chestStartLevel=start},max)
    assert(bonus>=previous and bonus<=cap and bonus%1==0,'chest ramp start '..start..' cap '..cap)
    if level<=math.min(start,max-1) then assert(bonus==0,'nothing up to the start level') end
    previous=bonus
   end
   near(Range.storageBonus(max,{maxChestBonusSlots=cap,chestStartLevel=start},max),cap)
  end
 end
end
near(Range.settings({chestStartLevel=0}).chestStartLevel,1);near(Range.settings({chestStartLevel=99}).chestStartLevel,34)
near(Range.settings({chestStartLevel=10.6}).chestStartLevel,11);near(Range.settings({chestStartLevel=0/0}).chestStartLevel,10)
near(Range.settings({chestStartLevel='12'}).chestStartLevel,10)
for level,expected in pairs({[1]=0,[2]=1,[4]=4,[18]=21,[34]=41,[35]=42}) do near(slots(level,42,35),expected) end
for level=1,45 do near(slots(level,0,35),0) end
-- Above the table maximum the bonus stays on the cap, never beyond it.
for _,level in ipairs({36,45,1000}) do near(slots(level,18,35),18);near(slots(level,42,35),42) end
-- Every cap and table size: starts at 0, ends on the cap, never steps down.
for cap=0,42,6 do
 for _,max in ipairs({2,35,50}) do
  local previous=0
  for level=1,max+3 do
   local bonus=slots(level,cap,max)
   assert(bonus>=previous and bonus<=cap and bonus%1==0)
   previous=bonus
  end
  near(slots(1,cap,max),0);near(slots(max,cap,max),cap)
 end
end
-- An unreadable level table falls back to the game's 35 levels.
local old={maxChestBonusSlots=18,chestStartLevel=1}
for _,bad in ipairs({0,1,2.5,math.huge,0/0,'35'}) do near(Range.storageBonus(10,old,bad),5) end
near(Range.storageBonus(10,old,40),4);near(Range.storageBonus(35,old,40),16);near(Range.storageBonus(40,old,40),18)
near(Range.settings({maxChestBonusSlots=999}).maxChestBonusSlots,50)
near(Range.settings({maxChestBonusSlots=-1}).maxChestBonusSlots,0)
near(Range.settings({maxChestBonusSlots=3.9}).maxChestBonusSlots,4)
near(Range.settings({maxChestBonusSlots=0/0}).maxChestBonusSlots,25)
-- Future growth reservation remains non-overlapping even at four times radius.
local large=Range.separate({
 {baseline=3500,desired=14000,maximum=14000,x=0,y=0},
 {baseline=3500,desired=14000,maximum=14000,x=20000,y=0}})
near(large[1],10000);near(large[2],10000)
E.config={maxRangeBonusPercent=300,growthPercentPerLevel=10}
b.authority=true;b.GetTransform=function()return {Translation={X=20000,Y=0,Z=0}}end
reloaded.refresh();near(a.AreaRange,10000);near(b.AreaRange,10000)
print('PASS: bonus cap/migration, fourfold radius and placement, occupied-neighbour protection, slot spread over the level table and cap')

-- Base Upgrade preview: current and next slots, including an unchanged step (start level 1).
E.config={maxChestBonusSlots=18,chestStartLevel=1} -- 20 under the old six-slot step
local solo=newBase(2,3640,true)
collection={solo}
local function chestRow(model)
    local shot=reloaded.snapshot(model)
    return shot.chestCurrent,shot.chestNext,shot.atMaximum
end
local function same(model,current,following,maximum)
    local c,n,m=chestRow(model)
    assert(c==current and n==following and m==maximum,
        string.format('level %d: %s -> %s, expected %s -> %s',model.level,tostring(c),tostring(n),tostring(current),tostring(following)))
end
same(solo,1,1,false) -- level 2 -> 3 adds no slot, both values are still reported
solo.level=3;same(solo,1,2,false)
solo.level=10;same(solo,5,5,false)
solo.level=11;same(solo,5,6,false)
solo.level=34;same(solo,17,18,false)
solo.level=35;same(solo,18,18,true)
solo.level=1;same(solo,0,1,false)
E.config.maxChestBonusSlots=10;same(solo,0,0,false) -- a small cap starts later, the row stays
E.config.maxChestBonusSlots=0;same(solo,nil,nil,false)
E.config={maxChestBonusSlots=20,resetToVanilla=true};same(solo,nil,nil,false)
-- The defaults: 25 from level 10. Level 9 -> 10 gives nothing; level 10 -> 11 gives the first slot.
E.config={}
solo.level=9;same(solo,0,0,false)
solo.level=10;same(solo,0,1,false)
solo.level=11;same(solo,1,2,false)
solo.level=34;same(solo,24,25,false)
solo.level=35;same(solo,25,25,true)
-- A client spreads the server-authored cap, never its own configuration.
E.config={maxChestBonusSlots=0}
E.preview={read=function() return 140,{rangeEnabled=true,chestCap=40} end}
local remote=newBase(10,4760,false)
same(remote,11,12,false)
E.preview={read=function() return 140,{rangeEnabled=true,chestCap=20} end}
same(remote,5,6,false) -- do not resnap an older server's cap to 18 on the client
E.preview={read=function() return 140,{rangeEnabled=true,chestCap=42} end}
remote.level=35;same(remote,42,42,true)
E.preview={read=function() return 140,{rangeEnabled=true} end} -- older server: radius only
remote.level=10
same(remote,nil,nil,false)
-- A server with start levels: the client climbs from the server's start, not from level 1.
E.preview={read=function() return 140,{rangeEnabled=true,chestCap=25,chestStart=10} end}
remote.level=10;same(remote,0,1,false)
remote.level=20;same(remote,10,11,false)
E.preview={read=function() return 140,{rangeEnabled=true,chestCap=25,chestStart=20} end}
remote.level=20;same(remote,0,2,false) -- 25 over 15 levels: 1.67 rounds to 2
E.preview=nil
print('PASS: preview rows follow the spread schedule on host and client, unchanged steps, small caps, off and reset')

-- The runtime's maximum must equal Range.radius at the cap for every integer cap,
-- or the separation check rejects the base (cap 57 used to differ by one bit).
local function capRuntime(baseline)
    settings.BaseCampAreaRange=baseline
    settings.GetFullName=function() return 'settings'..baseline end
    return dofile(root..'src/runtime.lua')(withUtil(E))
end
for _,baselineRadius in ipairs({3500,2700}) do
    local capped=capRuntime(baselineRadius)
    for cap=0,300 do
        E.config={maxRangeBonusPercent=cap}
        local only=newBase(35,baselineRadius,true)
        collection={only}
        capped.apply(only)
        near(only.AreaRange,baselineRadius*(100+ref(35,cap))/100)
        only.AreaRange=baselineRadius
        capped.refresh()
        near(only.AreaRange,baselineRadius*(100+ref(35,cap))/100)
        near(capped.snapshot(only).nextPercent,100+ref(35,cap))
    end
end
-- Cap57 with gain4: +56% at level15, then the +57% ceiling.
do
    local capped=capRuntime(3500)
    E.config={maxRangeBonusPercent=57}
    for level,expected in pairs({[15]=3500*1.56,[16]=3500*1.57,[34]=3500*1.57,[35]=3500*1.57}) do
        local only=newBase(level,3500,true)
        collection={only}
        capped.apply(only);near(only.AreaRange,expected)
        local shot=capped.snapshot(only)
        near(shot.currentPercent,expected/35)
        near(shot.nextPercent,100+ref(math.min(level+1,35),57))
        only.AreaRange=3500
        capped.refresh();near(only.AreaRange,expected)
    end
end
-- The planner's maximum and the radius at the last level are the same number, bit for bit,
-- whatever the baseline, cap or size of the level table (Range.separate asserts maximum >= desired).
do
    local table_=35
    local plain=FindFirstOf
    FindFirstOf=function() return obj({GetMaxLevel=function() return table_ end}) end
    for _,levels in ipairs({35,40,12}) do
        table_=levels
        for _,baselineRadius in ipairs({3500,2700,1234.567,10000/3}) do
            local capped=capRuntime(baselineRadius)
            for cap=0,300 do
                E.config={maxRangeBonusPercent=cap}
                local only=newBase(levels,baselineRadius,true)
                collection={only}
                capped.apply(only)
                assert(only.AreaRange==baselineRadius*((100+ref(levels,cap))/100),
                    string.format('table %d baseline %s cap %d: %s',levels,baselineRadius,cap,tostring(only.AreaRange)))
                assert(Range.radius(baselineRadius,levels,{maxRangeBonusPercent=cap},levels)==only.AreaRange)
            end
        end
    end
    FindFirstOf=plain
end
-- A larger level table keeps the selected gain per upgrade unchanged.
do
    local plain=FindFirstOf
    E.config={maxRangeBonusPercent=100}
    for _,levels in ipairs({35,40}) do
        FindFirstOf=function() return obj({GetMaxLevel=function() return levels end}) end
        local only=newBase(20,3500,true)
        collection={only}
        capRuntime(3500).refresh()
        near(only.AreaRange,3500*(100+ref(20,100,levels))/100)
    end
    assert(ref(20,100,35)==ref(20,100,40))
    FindFirstOf=plain
end
-- Before the level table loads, planning assumes the known 35 levels instead of failing.
do
    local plain=FindFirstOf
    FindFirstOf=function() return nil end
    E.config={maxRangeBonusPercent=100}
    local only=newBase(11,3500,true)
    collection={only}
    local targets=capRuntime(3500).targets({only})
    near(targets['1:0:0:0'],4900)
    FindFirstOf=plain
end
print('PASS: every integer cap plans and applies its capped radius through apply, snapshot and refresh')

-- Both a positive gain and cap are required; disabling either keeps the other choice.
do
    local capped=capRuntime(3500)
    local only=newBase(11,3500,true)
    collection={only}
    for _,case in ipairs({{cap=1,on=true},{cap=100,on=true},{cap=300,on=true},{cap=0,on=false},
            {cap=100,growth=4,on=true},{cap=100,growth=5,on=true},{cap=100,growth=20,on=true},
            {cap=100,growth=0,on=false},{cap=300,growth=0,on=false}}) do
        E.config={maxRangeBonusPercent=case.cap,growthPercentPerLevel=case.growth}
        local label='cap '..case.cap..' growth '..tostring(case.growth)
        assert(capped.bonuses(only).rangeEnabled==case.on,label)
        only.AreaRange=3500
        capped.apply(only);capped.refresh()
        near(only.AreaRange,case.on and 3500*(100+ref(11,case.cap,nil,case.growth))/100 or 3500)
    end
    near(only.AreaRange,3500)
    E.config={maxRangeBonusPercent=100,growthPercentPerLevel=5,resetToVanilla=true}
    assert(not capped.bonuses(only).rangeEnabled,'reset switches range off')
    E.config={resetToVanilla=false}
end
print('PASS: the range follows its cap alone; independent growth and cap; either zero switches range off')

-- The server's preview of the next radius follows the size of the level table too.
do
    local plainAll,plainFirst=FindAllOf,FindFirstOf
    local levels,got,outer=35,nil,nil
    FindFirstOf=function() return obj({GetMaxLevel=function() return levels end}) end
    local only=newBase(20,3500,true)
    FindAllOf=function(class)
        if class=='PalBaseCampModel' then return {only} end
        return class=='BP_BuildObject_PalBoxV2_C' and {actor} or {}
    end
    E.preview={refresh=function() end,finish=function() end,publish=function(_,_,percent,maximum) got,outer=percent,maximum end}
    E.config={maxRangeBonusPercent=100}
    for _,size in ipairs({35,40}) do
        levels,got=size,nil
        capRuntime(3500).refresh()
        near(got,100+ref(21,100,size))
        near(outer,200)
    end
    assert(ref(21,100,35)==ref(21,100,40))
    E.preview=nil
    FindAllOf,FindFirstOf=plainAll,plainFirst
end
print('PASS: the preview follows the independent gain and cap across level tables')

-- Clients plan nothing: a refresh with no authority never separates radii and
-- writes no AreaRange, yet still reports each base and updates its ring.
do
    local boxes,logs,writes,separations={}, {}, 0, 0
    local plain=FindAllOf
    FindAllOf=function(class)
        if class=='PalBaseCampModel' then return collection end
        return class=='BP_BuildObject_PalBoxV2_C' and boxes or {}
    end
    local separate,log=Range.separate,E.log
    Range.separate=function(...) separations=separations+1; return separate(...) end
    E.log=function(message) logs[#logs+1]=message end
    local function watched(model)
        local radius=model.AreaRange
        model.AreaRange=nil
        return setmetatable(model,{
            __index=function(_,key) if key=='AreaRange' then return radius end end,
            __newindex=function(table,key,value)
                if key=='AreaRange' then writes=writes+1; radius=value else rawset(table,key,value) end
            end})
    end
    E.config={maxRangeBonusPercent=300}
    local watcher=dofile(root..'src/runtime.lua')(withUtil(E))
    local first=watched(newBase(10,3500,false))
    local second=watched(newBase(20,4200,false))
    second.GetId=function() return {A=2,B=0,C=0,D=0} end
    second.GetTransform=function() return {Translation={X=50000,Y=0,Z=0}} end
    collection={first,second}
    boxes={actor}
    rings.AreaRange.RelativeScale3D={X=1,Y=1,Z=100}
    rings.AreaRange1.RelativeScale3D={X=1,Y=1,Z=100}
    assert(watcher.ready()==false,'no base reported yet: not ready')
    watcher.refresh()
    assert(watcher.ready()==true,'a base reported ready: main.lua looks up what a first sight uses')
    assert(separations==0 and writes==0, 'a client refresh plans and writes nothing')
    near(first.AreaRange,3500);near(second.AreaRange,4200)
    near(rings.AreaRange.RelativeScale3D.X,3500/50)
    local ready=0
    for _,message in ipairs(logs) do if message:find('base ready: role=client',1,true) then ready=ready+1 end end
    assert(ready==2, 'both client bases are reported once')
    watcher.refresh()
    assert(separations==0 and writes==0)
    -- One authority among clients: the plan is made and only the authority is written.
    first.authority=true
    first.GetTransform=function() return {Translation={X=0,Y=0,Z=0}} end
    watcher.refresh()
    assert(separations==1, 'an authority in the list still plans once')
    assert(writes==1 and first.AreaRange>3500 and second.AreaRange==4200)
    collection={second,first}
    first.AreaRange=3500
    watcher.refresh()
    assert(separations==2 and first.AreaRange>3500 and second.AreaRange==4200)
    Range.separate,E.log,FindAllOf=separate,log,plain
end
print('PASS: a client refresh plans and writes nothing but still reports bases and updates rings')

-- One refresh resolves the policy and the level table once, not once per base;
-- nothing is remembered outside a refresh or after one that threw.
do
    local policyCalls,levelCalls,maxLevel,cap=0,0,35,300
    local plain=FindFirstOf
    FindFirstOf=function() levelCalls=levelCalls+1; return obj({GetMaxLevel=function() return maxLevel end}) end
    E.policy=function() policyCalls=policyCalls+1; return {maxRangeBonusPercent=cap,maxChestBonusSlots=20} end
    E.config={resetToVanilla=false}
    local memoRuntime=dofile(root..'src/runtime.lua')(withUtil(E))
    local five={}
    for i=1,5 do
        local one=newBase(10,3500,true)
        one.GetId=function() return {A=10+i,B=0,C=0,D=0} end
        one.GetTransform=function() return {Translation={X=i*100000,Y=0,Z=0}} end
        five[i]=one
    end
    collection=five
    memoRuntime.refresh()
    for _,one in ipairs(five) do near(one.AreaRange,Range.radius(3500,10,{maxRangeBonusPercent=300})) end
    assert(policyCalls<=2 and levelCalls<=2, 'policy '..policyCalls..', level table '..levelCalls)
    -- A policy change between refreshes is seen by the second one.
    cap=150
    memoRuntime.refresh()
    for _,one in ipairs(five) do near(one.AreaRange,Range.radius(3500,10,{maxRangeBonusPercent=150})) end
    -- Outside a refresh every call resolves again.
    policyCalls,levelCalls=0,0
    memoRuntime.policy(five[1]);memoRuntime.policy(five[1]);memoRuntime.maxLevel();memoRuntime.maxLevel()
    assert(policyCalls==2 and levelCalls==2)
    -- A refresh that throws midway leaves no memo behind and rethrows its error.
    five[4].GetTransform=function() error('planning failed') end
    cap=300
    local ok,message=pcall(memoRuntime.refresh)
    assert(not ok and tostring(message):find('planning failed',1,true), tostring(message))
    five[4].GetTransform=function() return {Translation={X=400000,Y=0,Z=0}} end
    cap=80;maxLevel=12
    near(memoRuntime.policy(five[1]).maxRangeBonusPercent,80)
    assert(memoRuntime.maxLevel()==12 and memoRuntime.snapshot(five[1]).maximum==12)
    memoRuntime.refresh()
    near(five[4].AreaRange,Range.radius(3500,10,{maxRangeBonusPercent=80},12))
    E.policy,FindFirstOf=nil,plain
end
print('PASS: a refresh resolves policy and level table once, remembers nothing afterwards, even when it throws')

-- The level-table size is public for planning and storage: nil until the table loads.
do
    local plain=FindFirstOf
    local levelRuntime=dofile(root..'src/runtime.lua')(withUtil(E))
    FindFirstOf=function() return nil end
    assert(levelRuntime.levels()==nil, 'an unloaded level table gives nil, not an error')
    FindFirstOf=function() return obj({GetMaxLevel=function() return 40 end}) end
    assert(levelRuntime.levels()==40, 'a loaded level table gives its size')
    FindFirstOf=function() return obj({GetMaxLevel=function() return 0 end}) end
    assert(levelRuntime.levels()==nil, 'an invalid level table gives nil')
    FindFirstOf=plain
end
print('PASS: the runtime reports the level-table size, or nil until it loads')

-- Shrink before expand: a base that gives room back is written before another
-- base grows, whatever the enumeration order.
do
    local order
    local function recorded(model,name)
        local radius=model.AreaRange
        model.AreaRange=nil
        return setmetatable(model,{
            __index=function(_,key) if key=='AreaRange' then return radius end end,
            __newindex=function(table,key,value)
                if key=='AreaRange' then order[#order+1]=name; radius=value else rawset(table,key,value) end
            end})
    end
    local previous=FindAllOf
    E.config={maxRangeBonusPercent=100}
    for _,shrinkFirst in ipairs({true,false}) do
        order={}
        local grows=recorded(newBase(35,3500,true),'grows')
        local shrinks=recorded(newBase(1,7000,true),'shrinks')
        shrinks.GetId=function() return {A=2,B=0,C=0,D=0} end
        shrinks.GetGroupIdBelongTo=function() return {A=8,B=0,C=0,D=0} end
        shrinks.GetTransform=function() return {Translation={X=50000,Y=0,Z=0}} end
        local list=shrinkFirst and {shrinks,grows} or {grows,shrinks}
        FindAllOf=function(class) return class=='PalBaseCampModel' and list or {} end
        dofile(root..'src/runtime.lua')(withUtil(E)).refresh()
        assert(#order==2 and order[1]=='shrinks' and order[2]=='grows',
            'shrink is written before expand, got '..table.concat(order,','))
        near(shrinks.AreaRange,3500);near(grows.AreaRange,7000)
    end
    FindAllOf=previous
end
print('PASS: a shrinking base is written before an expanding one in either enumeration order')

-- Any whole number of slots since 2026-12-10 (25 is not a multiple of the old step of six);
-- legacy server previews keep the cap actually granted.
for _,case in ipairs({{-1,0},{0,0},{2.4,2},{2.5,3},{18,18},{20,20},{20.9999,21},{25,25},{39,39},{42,42},{50,50},{51,50},{999,50}}) do
    near(Range.settings({maxChestBonusSlots=case[1]}).maxChestBonusSlots,case[2])
end
for cap=0,50 do
    near(Range.settings({maxChestBonusSlots=cap}).maxChestBonusSlots,cap)
    near(Range.storageBonus(35,{maxChestBonusSlots=cap},35),cap)
end
near(Range.settings().maxChestBonusSlots,25)
-- PK, 2026-12-11: "the default is 25 ... 25 since it start at level 10. and get 1 per level up to 35".
for level=1,35 do near(Range.storageBonus(level),math.max(0,level-10)) end
near(54+Range.storageBonus(35),79)
near(Range.storageAtCap(35,20,35),20);near(Range.storageAtCap(35,40,35),40)
for _,cap in ipairs({-1,1.5,51,math.huge,0/0,'18'}) do assert(not pcall(Range.storageAtCap,35,cap,35)) end
for _,start in ipairs({0,-1,1.5,math.huge,0/0,'10'}) do assert(not pcall(Range.storageAtCap,35,25,35,start)) end
print('PASS: default 25 from level 10, whole-slot caps through 50, migration rounding, 79-slot Guild Chest and authoritative legacy previews')

-- Totals are monotonic, integer and reach the selected end on the last level.
assert(Range.settings().startingPalboxBoxes==32 and Range.settings().maxPalboxBoxes==64)
assert(dofile(root..'config.lua').maxPalboxBoxes==64)
for _,levels in ipairs({2,35,50}) do
    for start=1,96 do
        for maximum=start,96 do
            local previous=start
            for level=1,levels+1 do
                local total=Range.palboxTotal(level,{startingPalboxBoxes=start,maxPalboxBoxes=maximum},levels)
                assert(total==start+spreadRef(level,maximum-start,levels))
                assert(total>=previous and total<=maximum and total%1==0)
                previous=total
            end
        end
    end
end
for level,expected in pairs({[1]=1,[2]=1,[3]=2,[18]=9,[34]=16,[35]=16}) do
    assert(Range.palboxTotal(level,{startingPalboxBoxes=1,maxPalboxBoxes=16})==expected)
end
assert(Range.palboxTotal(33)==62 and Range.palboxTotal(34)==63 and Range.palboxTotal(35)==64)
for old=0,64 do
    local migrated=Range.settings({maxPalboxBonusPages=old})
    assert(migrated.startingPalboxBoxes==32 and migrated.maxPalboxBoxes==32+old)
end
assert(Range.settings({maxPalboxBonusPages=64,maxPalboxBoxes=16}).maxPalboxBoxes==16)
assert(Range.settings({maxPalboxBoxes=16}).startingPalboxBoxes==16)
assert(Range.settings({startingPalboxBoxes=0,maxPalboxBoxes=999}).startingPalboxBoxes==1)
assert(Range.settings({startingPalboxBoxes=0,maxPalboxBoxes=999}).maxPalboxBoxes==96)
for _,bad in ipairs({0,-1,1.5,math.huge,0/0,'8'}) do assert(not pcall(Range.palboxTotal,bad)) end
-- Torch burn time: the cap is spread over all maxLevel levels, counted from level 1.
assert(Range.limits.maxTorchBonusPercent==1000)
do
    local field
    for _,spec in ipairs(Range.settingFields()) do if spec.key=='maxTorchBonusPercent' then field=spec end end
    assert(field and field.default==350 and field.min==0 and field.max==1000 and field.step==10
        and field.display=='+%g%%' and field.format=='%d' and field.title=='torchCapTitle' and field.tip=='torchCapTip')
end
assert(Range.settings().maxTorchBonusPercent==350)
assert(Range.settings({maxTorchBonusPercent=0}).maxTorchBonusPercent==0,'0 switches the torch bonus off')
assert(Range.settings({maxTorchBonusPercent=5000}).maxTorchBonusPercent==1000)
assert(Range.settings({maxTorchBonusPercent=-40}).maxTorchBonusPercent==0)
assert(Range.settings({maxTorchBonusPercent=123.4}).maxTorchBonusPercent==123)
for _,bad in ipairs({0/0,math.huge,-math.huge,'x'}) do
    assert(Range.settings({maxTorchBonusPercent=bad}).maxTorchBonusPercent==350,'unusable value falls back to the default')
end
assert(Range.settings({maxRangeBonusPercent=50}).maxTorchBonusPercent==350,'old sections keep the torch default')
for level,bonus in pairs({[1]=10,[2]=20,[11]=110,[34]=340,[35]=350,[36]=350,[999]=350}) do
    assert(Range.torchBonus(level,350,35)==bonus,'torch level '..level)
end
assert(Range.torchBonus(1,350)==10 and Range.torchBonus(35,350)==350,'the game maximum level defaults to 35')
for _,levels in ipairs({2,35,40,50}) do
    for level=1,levels do
        local expected=math.min(1000,math.floor(1000*level/levels+.5))
        assert(Range.torchBonus(level,1000,levels)==expected,levels..' levels, level '..level)
        assert(Range.torchBonus(level,0,levels)==0)
    end
    assert(Range.torchBonus(levels,777,levels)==777 and Range.torchBonus(levels+5,777,levels)==777)
end
-- An exact half rounds up and the result never passes the cap or goes down with the level.
assert(Range.torchBonus(1,50,4)==13 and Range.torchBonus(1,10,4)==3)
for cap=0,1000,10 do
    local last=-1
    for level=1,35 do
        local value=Range.torchBonus(level,cap,35)
        assert(value>=last and value<=cap and value%1==0);last=value
    end
    assert(last==cap)
end
-- A replicated cap is server-authored: bounded, but never snapped to the settings step.
assert(Range.torchBonus(35,355,35)==355)
for _,bad in ipairs({-1,1001,1.5,math.huge,0/0,'350'}) do assert(not pcall(Range.torchBonus,1,bad,35),'cap '..tostring(bad)) end
for _,bad in ipairs({0,-1,1.5,math.huge,0/0,'8'}) do assert(not pcall(Range.torchBonus,bad,350,35),'level '..tostring(bad)) end
assert(Range.torchBonus(35,350,'x')==350 and Range.torchBonus(1,350,0)==10 and Range.torchBonus(1,350,1.5)==10,'a bad level table falls back to 35')
print('PASS: torch bonus is counted from level 1, capped, step-free for replicated caps; the setting clamps and 0 is off')
print('PASS: Palbox total/start bounds, spread, custom level tables, fixed size and legacy migration')

do
    local priorAll,priorConfig,priorPreview=FindAllOf,E.config,E.preview
    local first,neighbour=newBase(19,5355,true),newBase(1,3500,true)
    neighbour.GetId=function() return {A=2,B=0,C=0,D=0} end
    neighbour.GetTransform=function() return {Translation={X=10000,Y=0,Z=0}} end
    FindAllOf=function(kind) return kind=='PalBaseCampModel' and {first,neighbour} or {} end
    E.config={maxRangeBonusPercent=100}
    local runtime=capRuntime(3500)
    local target=runtime.targets({first,neighbour},nil,nil,true)['1:0:0:0']
    assert(target<7000,'neighbour constrains the maximum')
    near(runtime.snapshot(first).maximumPercent,target/3500*100)
    first.authority=false
    E.config.maxRangeBonusPercent=300
    E.preview={read=function() return 156,{rangeEnabled=true,maximumPercent=180} end}
    near(runtime.snapshot(first).maximumPercent,180)
    E.preview={read=function() return nil,{maximumPercent=180},true end}
    assert(runtime.snapshot(first).maximumPercent==nil,'pending snapshot cannot supply an outer ring')
    E.preview={read=function() return 156,{rangeEnabled=true} end}
    assert(runtime.snapshot(first).maximumPercent==nil,'legacy server maximum is unknown, not local +300%')
    FindAllOf,E.config,E.preview=priorAll,priorConfig,priorPreview
end
print('PASS: maximum radius respects neighbours on authority and only server data on clients')

do
    local priorAll,priorConfig,priorPreview=FindAllOf,E.config,E.preview
    local base=newBase(18,5250,true)
    FindAllOf=function(kind) return kind=='PalBaseCampModel' and {base} or {} end
    E.config={startingPalboxBoxes=1,maxPalboxBoxes=16}
    local runtime=capRuntime(3500)
    local snap=runtime.snapshot(base)
    assert(snap.palboxCurrent==9 and snap.palboxNext==9)
    local policy=runtime.bonuses(base)
    assert(policy.palboxStart==1 and policy.palboxMaximum==16)
    assert(policy.torchCap==350 and policy.torchStart==5 and snap.torchCurrent==152 and snap.torchNext==163,
        'torch from the policy cap, its start level and the level table')
    assert(policy.structureStart==5 and policy.palboxStartLevel==1,'the other start levels go out with the policy')
    assert(policy.palExpCap==150 and policy.palExpStart==10 and snap.palExpCurrent==48 and snap.palExpNext==54,
        'Pal EXP from the policy cap, its start level and the level table')
    assert(policy.chestStart==10,'the chest start level goes out with the policy')
    base.authority=false
    E.config={startingPalboxBoxes=64,maxPalboxBoxes=96}
    E.preview={read=function() return 156,{palboxStart=1,palboxMaximum=16} end}
    assert(runtime.snapshot(base).palboxCurrent==9,'client uses server totals, not its configuration')
    assert(runtime.snapshot(base).torchCurrent==nil,'no replicated torch cap: absent, never the local one')
    E.preview={read=function() return 156,{palboxStart=1,palboxMaximum=16,torchCap=50} end}
    assert(runtime.snapshot(base).torchCurrent==26 and runtime.snapshot(base).torchNext==27,'client uses the replicated torch cap')
    -- The wire's start levels: the client climbs from them, an absent one is start 1 (an older server).
    E.preview={read=function() return 156,{palboxStart=1,palboxMaximum=16,torchCap=50,torchStart=5} end}
    assert(runtime.snapshot(base).torchCurrent==Range.torchBonus(18,50,35,5) and runtime.snapshot(base).torchCurrent==22,
        'client climbs from the replicated torch start level')
    E.preview={read=function() return 156,{palboxStart=1,palboxMaximum=16,palboxStartLevel=5} end}
    assert(runtime.snapshot(base).palboxCurrent==Range.palboxTotal(18,{startingPalboxBoxes=1,maxPalboxBoxes=16,palboxStartLevel=5},35)
        and runtime.snapshot(base).palboxStartLevel==5 and runtime.snapshot(base).palboxFirst==1,'client climbs from the replicated Palbox start level')
    E.preview={read=function() return 156,{structureCap=100,structureStart=5,extraRevision=0} end}
    assert(runtime.snapshot(base).structureCurrent==Range.structureHealthBonus(18,100,35,5),'client climbs from the replicated structure start level')
    E.preview={read=function() return 156,{palboxStart=1,palboxMaximum=16,torchCap=50,palExpCap=35} end}
    assert(runtime.snapshot(base).torchCurrent==nil and runtime.snapshot(base).palboxCurrent==nil,
        'a server that sends the Pal EXP cap sends its start levels: torches and Palbox wait for them too')
    E.preview={read=function() return nil,{torchCap=50},true end}
    assert(runtime.snapshot(base).torchCurrent==nil,'pending level/radius does not show a torch value')
    assert(runtime.snapshot(base).palExpCurrent==nil,'no replicated Pal EXP cap: absent, never the local one')
    E.preview={read=function() return 156,{palExpCap=35,extraRevision=0} end}
    assert(runtime.snapshot(base).palExpCurrent==18 and runtime.snapshot(base).palExpNext==19,'client uses the replicated Pal EXP cap')
    E.preview={read=function() return 156,{palExpCap=35,palExpStart=10,extraRevision=0} end}
    assert(runtime.snapshot(base).palExpCurrent==11 and runtime.snapshot(base).palExpNext==13,'and the replicated start level')
    E.preview={read=function() return 156,{palExpCap=35,chestCap=25} end}
    assert(runtime.snapshot(base).palExpCurrent==nil and runtime.snapshot(base).chestCurrent==nil,
        'a server that sends the Pal EXP cap also sends its start levels: wait for them, never guess')
    E.preview={read=function() return nil,{palExpCap=35},true end}
    assert(runtime.snapshot(base).palExpCurrent==nil,'pending level/radius does not show a Pal EXP value')
    E.preview={read=function() return 156,{palboxStart=1,palboxMaximum=16} end}
    E.preview={read=function() return nil,{palboxStart=1,palboxMaximum=16},true end}
    assert(runtime.snapshot(base).palboxCurrent==nil,'pending level/radius does not show stale totals')
    E.preview={read=function() return 156,{palboxCap=32} end}
    assert(runtime.snapshot(base).palboxCurrent==nil,'legacy bonus data must not be labelled as totals')
    base.authority=true;E.config.resetToVanilla=true
    assert(runtime.snapshot(base).palboxCurrent==nil,'reset hides the capacity reward')
    assert(runtime.bonuses(base).torchCap==0 and runtime.snapshot(base).torchCurrent==nil,'reset gives the native burn time')
    assert(runtime.bonuses(base).palExpCap==0 and runtime.snapshot(base).palExpCurrent==nil,'reset gives no Pal EXP bonus')
    FindAllOf,E.config,E.preview=priorAll,priorConfig,priorPreview
end
print('PASS: total reward values, server policy, split-state hiding, legacy and reset semantics')

-- Pal EXP: +2% per base level by default, +70% at level 35; whole percents; 0 switches it off.
assert(Range.limits.maxPalExpBonusPercent==350)
do
    local field
    for _,spec in ipairs(Range.settingFields()) do if spec.key=='maxPalExpBonusPercent' then field=spec end end
    assert(field and field.default==150 and field.min==0 and field.max==350 and field.step==5 and field.display=='+%g%%')
    local keys={}
    for i,spec in ipairs(Range.settingFields()) do keys[i]=spec.key end
    assert(table.concat(keys,',')=='growthPercentPerLevel,maxRangeBonusPercent,maxChestBonusSlots,chestStartLevel,'..
        'startingPalboxBoxes,maxPalboxBoxes,palboxStartLevel,maxTorchBonusPercent,torchStartLevel,'..
        'maxPalExpBonusPercent,palExpStartLevel,maxStructureHealthBonusPercent,structureStartLevel,baseColors,colorResearch,baseGlyphs','menu order')
end
assert(Range.settings().maxPalExpBonusPercent==150)
assert(Range.settings({maxPalExpBonusPercent=0}).maxPalExpBonusPercent==0,'0 switches the Pal EXP bonus off')
assert(Range.settings({maxPalExpBonusPercent=5000}).maxPalExpBonusPercent==350)
assert(Range.settings({maxPalExpBonusPercent=-40}).maxPalExpBonusPercent==0)
assert(Range.settings({maxPalExpBonusPercent=72.6}).maxPalExpBonusPercent==73,'any whole percent from config.lua')
for _,bad in ipairs({0/0,math.huge,'70',true}) do
    assert(Range.settings({maxPalExpBonusPercent=bad}).maxPalExpBonusPercent==150,'unusable value falls back to the default')
end
assert(Range.settings({maxTorchBonusPercent=200}).maxPalExpBonusPercent==150,'older sections keep the Pal EXP default')
-- The default (PK, 2026-12-10): +150% from level 10, +6% per level from level 11.
for level=1,45 do
    local expected=math.max(0,math.min(150,6*(level-10)))
    assert(Range.palExpBonus(level,150,35,10)==expected,'+6% per level from level 11, at '..level)
    assert(Range.palExpBonus(level,150,nil,10)==expected,'fallback table, at '..level)
end
assert(Range.settings().palExpStartLevel==10 and Range.settings({palExpStartLevel=40}).palExpStartLevel==34)
assert(Range.palExpBonus(35,150,35,34)==150 and Range.palExpBonus(34,150,35,34)==0,'a late start still reaches the cap')
for _,start in ipairs({0,-1,1.5,math.huge,0/0,'10'}) do assert(not pcall(Range.palExpBonus,11,150,35,start),'start '..tostring(start)) end
for _,bad in ipairs({-1,351,1.5,math.huge,0/0,'70'}) do assert(not pcall(Range.palExpBonus,11,bad,35,10),'ramp cap '..tostring(bad)) end
-- Without a start level (an older server's preview): the torch rule those servers used.
for level=1,35 do assert(Range.palExpBonus(level,70,35)==2*level,'+2% at level '..level) end
-- Start level 1, what a 0.2.4 config.lua or world section keeps: the same rule, nothing taken away.
for level=1,35 do assert(Range.palExpBonus(level,70,35,1)==2*level,'0.2.4 rule at start 1, level '..level) end
for level=1,35 do assert(Range.palExpBonus(level,150,35,1)==Range.palExpBonus(level,150,35),'start 1 = no start, level '..level) end
assert(Range.palExpBonus(1,70)==2 and Range.palExpBonus(35,70)==70,'the game maximum level defaults to 35')
assert(Range.palExpBonus(11,200,35)==63 and Range.palExpBonus(12,200,35)==69,'rounded to the nearest percent')
assert(Range.palExpBonus(1,0,35)==0 and Range.palExpBonus(35,350,35)==350 and Range.palExpBonus(40,350,35)==350)
for _,bad in ipairs({-1,351,1.5,math.huge,0/0,'70'}) do assert(not pcall(Range.palExpBonus,1,bad,35),'cap '..tostring(bad)) end
for _,bad in ipairs({0,-1,1.5,math.huge,0/0,'8'}) do assert(not pcall(Range.palExpBonus,bad,70,35),'level '..tostring(bad)) end
assert(Range.torchBonus(1,1000,35)==29,'the shared formula still bounds the torch by its own limit')
print('PASS: Pal EXP setting bounds, +6% per level from level 11 to +150%, the older +2% rule, rounding, limits and bad input')

-- Structure health: +10% per base level by default, +350% at level 35; whole percents; 0 switches it off.
assert(Range.limits.maxStructureHealthBonusPercent==1000)
do
    local field
    for _,spec in ipairs(Range.settingFields()) do if spec.key=='maxStructureHealthBonusPercent' then field=spec end end
    assert(field and field.default==350 and field.min==0 and field.max==1000 and field.step==10 and field.display=='+%g%%')
    assert(Range.settingFields()[12].key=='maxStructureHealthBonusPercent','the structure bonus row of the menu')
end
assert(Range.settings().maxStructureHealthBonusPercent==350)
assert(Range.settings({maxStructureHealthBonusPercent=0}).maxStructureHealthBonusPercent==0)
assert(Range.settings({maxStructureHealthBonusPercent=5000}).maxStructureHealthBonusPercent==1000)
assert(Range.settings({maxStructureHealthBonusPercent=-5}).maxStructureHealthBonusPercent==0)
assert(Range.settings({maxStructureHealthBonusPercent=123.4}).maxStructureHealthBonusPercent==123)
for _,bad in ipairs({0/0,math.huge,'350',true}) do
    assert(Range.settings({maxStructureHealthBonusPercent=bad}).maxStructureHealthBonusPercent==350)
end
assert(Range.settings({maxPalExpBonusPercent=70}).maxStructureHealthBonusPercent==350,'older sections keep the default')
for level=1,35 do assert(Range.structureHealthBonus(level,350,35)==10*level,'+10% at level '..level) end
assert(Range.structureHealthBonus(1,350)==10 and Range.structureHealthBonus(35,350)==350)
assert(Range.structureHealthBonus(11,200,35)==63 and Range.structureHealthBonus(35,1000,35)==1000)
for _,bad in ipairs({-1,1001,1.5,math.huge,0/0,'350'}) do assert(not pcall(Range.structureHealthBonus,1,bad,35)) end
for _,bad in ipairs({0,-1,1.5,'8'}) do assert(not pcall(Range.structureHealthBonus,bad,350,35)) end
print('PASS: structure health setting bounds, +10% per level to +350%, rounding, limits and bad input')

-- Start levels of the Palbox, torches and structure health (PK, 2026-12-11).
do
    local defaults=Range.settings()
    assert(defaults.palboxStartLevel==1 and defaults.torchStartLevel==5 and defaults.structureStartLevel==5)
    for _,key in ipairs({'palboxStartLevel','torchStartLevel','structureStartLevel'}) do
        assert(Range.settings({[key]=0})[key]==1 and Range.settings({[key]=-5})[key]==1,key..' clamps up to 1')
        assert(Range.settings({[key]=99})[key]==34 and Range.settings({[key]=34})[key]==34,key..' clamps down to 34')
        assert(Range.settings({[key]=7.4})[key]==7 and Range.settings({[key]=7.5})[key]==8,key..' rounds')
        assert(Range.settings({[key]='x'})[key]==defaults[key] and Range.settings({[key]=0/0})[key]==defaults[key],key..' unreadable')
    end
    -- Start level 1 is today's rule, level by level, on every level table.
    for _,levels in ipairs({35,10,2,60}) do
        for _,span in ipairs({{32,64},{1,96},{10,10},{5,6}}) do
            local policy={startingPalboxBoxes=span[1],maxPalboxBoxes=span[2],palboxStartLevel=1}
            for level=1,levels+3 do
                assert(Range.palboxTotal(level,policy,levels)==span[1]+spreadRef(math.min(level,levels),span[2]-span[1],levels),
                    'Palbox start 1, '..levels..' levels, level '..level)
                assert(Range.palboxTotal(level,{startingPalboxBoxes=span[1],maxPalboxBoxes=span[2]},levels)
                    ==Range.palboxTotal(level,policy,levels),'Palbox start defaults to 1')
            end
        end
    end
    for _,cap in ipairs({0,1,10,350,777,1000}) do
        for level=1,40 do
            assert(Range.torchBonus(level,cap,35,1)==Range.torchBonus(level,cap,35),'torch start 1, level '..level)
            assert(Range.structureHealthBonus(level,cap,35,1)==Range.structureHealthBonus(level,cap,35),'structure start 1, level '..level)
        end
    end
    -- Defaults 5/5/1: nothing up to the start, then an even climb to the cap at the last level.
    for level=1,35 do
        local expected=level<=5 and 0 or math.min(350,math.floor((2*350*(level-5)+30)/60))
        assert(Range.torchBonus(level,350,35,5)==expected,'torch from 5, level '..level)
        assert(Range.structureHealthBonus(level,350,35,5)==expected,'structure from 5, level '..level)
    end
    assert(Range.torchBonus(5,350,35,5)==0 and Range.torchBonus(6,350,35,5)==12 and Range.torchBonus(35,350,35,5)==350)
    assert(Range.structureHealthBonus(5,350,35,5)==0 and Range.structureHealthBonus(35,350,35,5)==350)
    local previous=-1
    for level=1,35 do
        local value=Range.torchBonus(level,350,35,5)
        assert(value>=previous and value-previous<=12,'torch climbs evenly');previous=value
    end
    local palbox={startingPalboxBoxes=32,maxPalboxBoxes=64,palboxStartLevel=5}
    for level=1,5 do assert(Range.palboxTotal(level,palbox,35)==32,'Palbox keeps its starting boxes to level 5') end
    assert(Range.palboxTotal(6,palbox,35)==33 and Range.palboxTotal(35,palbox,35)==64 and Range.palboxTotal(50,palbox,35)==64)
    previous=32
    for level=1,35 do
        local total=Range.palboxTotal(level,palbox,35)
        assert(total>=previous and total-previous<=2,'Palbox climbs evenly');previous=total
    end
    assert(Range.palboxTotal(34,{startingPalboxBoxes=32,maxPalboxBoxes=64,palboxStartLevel=34},35)==32
        and Range.palboxTotal(35,{startingPalboxBoxes=32,maxPalboxBoxes=64,palboxStartLevel=34},35)==64,'a late start still reaches the cap')
    for _,bad in ipairs({0,-1,1.5,math.huge,0/0,'5'}) do
        assert(not pcall(Range.torchBonus,6,350,35,bad),'torch start '..tostring(bad))
        assert(not pcall(Range.structureHealthBonus,6,350,35,bad),'structure start '..tostring(bad))
    end
    for _,bad in ipairs({-1,1001,1.5,math.huge,0/0,'350'}) do
        assert(not pcall(Range.torchBonus,6,bad,35,5),'torch cap '..tostring(bad))
        assert(not pcall(Range.structureHealthBonus,6,bad,35,5),'structure cap '..tostring(bad))
    end
    -- Rows sit right after their own bonus in World Settings order.
    local order={}
    for i,spec in ipairs(Range.settingFields()) do order[spec.key]=i end
    assert(order.palboxStartLevel==order.maxPalboxBoxes+1 and order.torchStartLevel==order.maxTorchBonusPercent+1
        and order.structureStartLevel==order.maxStructureHealthBonusPercent+1 and order.chestStartLevel==order.maxChestBonusSlots+1
        and order.palExpStartLevel==order.maxPalExpBonusPercent+1)
end
-- The cosmetic switches of a world (PK, 2026-12-12): 0 / 1 fields after the numeric rows, on by default, a config.lua boolean read as 1 / 0.
do
    local order={}
    for i,spec in ipairs(Range.settingFields()) do order[spec.key]=i end
    assert(order.baseColors==14 and order.colorResearch==15 and order.baseGlyphs==16,'the three switches close the list: colours, their research, glyphs')
    local one=Range.settingFields()[14]
    local lock=Range.settingFields()[15]
    assert(lock.key=='colorResearch' and lock.flag and lock.min==0 and lock.max==1 and lock.step==1 and lock.default==1 and lock.format=='%d','the colour lock is a 0..1 slider, on by default')
    assert(one.flag and one.min==0 and one.max==1 and one.step==1 and one.default==1 and one.format=='%d','a 0..1 slider with step 1, on by default')
    local d=Range.settings()
    assert(d.baseColors==1 and d.baseGlyphs==1 and d.colorResearch==1,'on without any line')
    local off=Range.settings({baseColors=false,baseGlyphs=false,colorResearch=false})
    assert(off.baseColors==0 and off.baseGlyphs==0 and off.colorResearch==0,'config.lua false reads as 0')
    local on=Range.settings({baseColors=true,baseGlyphs=true,colorResearch=true})
    assert(on.baseColors==1 and on.baseGlyphs==1 and on.colorResearch==1,'true reads as 1')
    assert(Range.settings({colorResearch='yes'}).colorResearch==1 and Range.settings({colorResearch=-2}).colorResearch==0 and Range.settings({colorResearch=0.4}).colorResearch==0,'the colour lock: a bad value is the default, a number is held to 0..1')
    for what,v in pairs({['a word']='yes',['a table']={},['nan']=0/0,['infinity']=math.huge}) do
        assert(Range.settings({baseColors=v}).baseColors==1,what..' reads as the default, on')
    end
    assert(Range.settings({baseGlyphs=-3}).baseGlyphs==0 and Range.settings({baseGlyphs=7}).baseGlyphs==1 and Range.settings({baseGlyphs=0.4}).baseGlyphs==0,'a number is held to 0..1')
    assert(Range.settings(Range.settings({baseColors=false})).baseColors==0,'its own result reads back the same')
end
print('PASS: base colours, colour research and base glyphs: 0/1 fields, on by default, a config.lua boolean is 1 or 0')
print('PASS: Palbox, torch and structure health start levels: start 1 is the old schedule, 5/5/1 give nothing then an even climb, bad input')
