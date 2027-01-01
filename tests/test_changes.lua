local root=assert(arg[1])
local hooks,live,scans={},{},0
FindAllOf=function(name) scans=scans+1;return live[name] or {} end
NotifyOnNewObject=function(path,fn) hooks[path]=fn end
local E={valid=function(o) return o and o.alive end,guard=function(_,fn) return pcall(fn) end}
E.objects=dofile(root..'src/objects.lua')(E)
E.objects.install()
local make=dofile(root..'src/changes.lua')
local C=make(E)
for _=1,100 do assert(not C.check()) end
assert(scans==0,'frequent observer must not seed global searches')
local function base(name,level,radius)
    return {name=name,level=level,radius=radius,alive=true,available=true,
        IsA=function(_,path) return path=='/Script/Pal.PalBaseCampModel' end,
        GetFullName=function(s) return s.name end, HasAnyFlags=function() return false end,
        IsAvailable=function(s) return s.available end,
        GetLevel=function(s) return s.level end,GetRange=function(s) return s.radius end}
end
local b=base('World.Base',9,4900)
live.PalBaseCampModel={b}
E.objects.all('PalBaseCampModel')
assert(C.check() and not C.check(),'initial base reconciles once')
for _=1,1000 do assert(not C.check()) end
assert(scans==1,'stable checks must not search all game objects')
local authority,previewCalls=false,0
E.runtime={isAuthority=function() return authority end}
E.preview={revision=function(model) previewCalls=previewCalls+1;return model.preview end}
b.preview='10:145:150:true:20'
assert(C.check() and not C.check(),'initial preview arrives independently of the base')
b.level=10
assert(C.check() and not C.check(),'detect a level before radius replication')
b.radius=5075
assert(C.check() and not C.check(),'detect delayed radius without a five-second reconciliation')
b.radius=5250
assert(C.check());b.level=11;assert(C.check(),'radius-before-level also works')
b.radius=5250.01;assert(not C.check(),'ignore insignificant float noise')
b.preview='11:150:155:true:20'
assert(C.check() and not C.check(),'late preview triggers refresh without waiting five seconds')
b.preview='11:150:155:true:0'
assert(C.check() and not C.check(),'policy-only changes refresh disabled rewards too')
b.preview=nil
assert(C.check() and not C.check(),'invalidated preview reconciles once')
local late=base('World.Late',0,0)
hooks['/Script/Pal.PalBaseCampModel'](late)
assert(not C.check(),'not-ready bases cause no refresh loop')
late.level=1;late.radius=3500
assert(C.check() and not C.check(),'late initialization is observed')
-- A server or co-op host never reads the preview: no revision call per base, and
-- level and radius changes still reconcile.
authority=true;previewCalls=0
b.preview='12:160:165:true:20'
assert(not C.check() and previewCalls==0,'an authority ignores the preview and never asks for it')
b.level=12;assert(C.check() and not C.check(),'an authority still reports a level change')
b.radius=5600;assert(C.check() and not C.check(),'an authority still reports a radius change')
assert(previewCalls==0,'no preview call on an authority')
authority=false
assert(C.check() and not C.check(),'a client reads the preview again')
assert(previewCalls>0)
late.bTemporary=true;assert(C.check() and not C.check())
late.radius=7000;assert(not C.check(),'temporary raid bases are ignored')
b.alive=false
assert(C.check() and not C.check(),'deletion reconciles once and drops references')
local nextWorld=base('OtherWorld.Base',1,3500)
hooks['/Script/Pal.PalBaseCampModel'](nextWorld)
assert(C.check(),'new world is discovered from notification')
assert(scans==1)
-- Mission screens are no longer polled here (src/ui.lua's hooks redraw them; the 5 s refresh reconciles):
-- an open screen, a readiness change and a reopening cause no refresh and no read of the screen.
local reads=0
local menu={alive=true,active=true,HasAnyFlags=function() return false end,GetFullName=function() return 'World.Menu' end,
    IsActivated=function() reads=reads+1;return true end}
live.WBP_IngameMenu_Mission_C={menu}
E.objects.all('WBP_IngameMenu_Mission_C')
nextWorld.preview='2:105:110:true:20';assert(C.check() and not C.check())
menu.CanLevelup=true;menu.active=false;menu.active=true
for _=1,100 do assert(not C.check()) end
assert(reads==0,'the mission screen is not read by the observer')
assert(scans==2,'base observers only use event-maintained sets')

-- A Palbox taken in hand: its build state becomes Simulation without any base changing, and
-- after the notification of its creation. The observer must not leave it to the slow loop.
do
    local SIMULATION,AVAILABLE=1,3
    E.runtime.isPlacing=function(o) return E.valid(o) and o.CurrentState==SIMULATION end
    local function palbox(name,state)
        return {name=name,alive=true,CurrentState=state,HasAnyFlags=function() return false end,
            IsA=function(_,path) return path:match('%.BP_BuildObject_PalBoxV2_C$') end,
            GetFullName=function(s) return s.name end}
    end
    local home=palbox('World.Palbox',AVAILABLE)
    live.BP_BuildObject_PalBoxV2_C={home}
    E.objects.all('BP_BuildObject_PalBoxV2_C')
    assert(not C.check(),'a placed Palbox is no reason to refresh')
    local ghost=palbox('World.PalboxInHand',0)
    hooks['/Game/Pal/Blueprint/MapObject/BuildObject/BP_BuildObject_PalBoxV2.BP_BuildObject_PalBoxV2_C'](ghost)
    assert(not C.check(),'a Palbox still initialising is not in hand yet')
    ghost.CurrentState=SIMULATION
    assert(C.check() and not C.check(),'a Palbox taken in hand refreshes at once, whenever it was created')
    for _=1,1000 do assert(not C.check()) end
    ghost.CurrentState=0
    assert(C.check() and not C.check(),'putting it away reconciles once')
    ghost.CurrentState=SIMULATION
    assert(C.check() and not C.check(),'the same Palbox taken again is seen again')
    local second=palbox('World.PalboxInHand2',SIMULATION)
    hooks['/Game/Pal/Blueprint/MapObject/BuildObject/BP_BuildObject_PalBoxV2.BP_BuildObject_PalBoxV2_C'](second)
    assert(C.check() and not C.check(),'another Palbox in hand is a change')
    ghost.alive=false;second.alive=false
    assert(C.check() and not C.check(),'a placed or cancelled Palbox reconciles once')
    home.CurrentState=2;assert(not C.check(),'other build states are not watched')
    assert(scans==3,'the Palbox observer only uses its event-maintained set')
    -- A dedicated server has no player to hold a Palbox: it reads no build state at all.
    local third=palbox('World.PalboxInHand3',SIMULATION)
    hooks['/Game/Pal/Blueprint/MapObject/BuildObject/BP_BuildObject_PalBoxV2.BP_BuildObject_PalBoxV2_C'](third)
    local asked,real=0,E.runtime.isPlacing
    E.runtime.isPlacing=function(o) asked=asked+1;return real(o) end
    E.runtime.dedicatedServer=function() return true end
    for _=1,100 do assert(not C.check()) end
    assert(asked==0,'a dedicated server reads no build state')
    E.runtime.dedicatedServer=function() return nil end
    assert(C.check() and asked>0 and not C.check(),'an answer not known yet is a machine with a player')
    E.runtime.dedicatedServer=function() return false end
    assert(not C.check(),'a client or a host watches its Palboxes')
    -- A runtime without the predicates (older module beside a newer observer) is left alone.
    E.runtime.dedicatedServer=nil
    assert(not C.check(),'no dedicated answer means a machine with a player')
    E.runtime.isPlacing=nil
    assert(C.check() and not C.check(),'without the predicate nothing is in hand, said once')
    assert(scans==3)
end

-- Failed native registration keeps the slow fallback, never four scans/second.
NotifyOnNewObject=function() error('unavailable') end
local fallback=dofile(root..'src/objects.lua')(E);fallback.install()
fallback.all('PalBaseCampModel');local before=scans
local F=make({valid=E.valid,objects=fallback,guard=E.guard})
for _=1,100 do assert(not F.check()) end
assert(scans==before,'frequent fallback cannot reintroduce the freezing scans')

-- Observe directly on the game thread; one native loop cannot backlog itself.
local timer,refreshes,chestChecks=nil,0,0
E.chestUI={check=function() chestChecks=chestChecks+1 end}
LoopInGameThreadWithDelay=function(interval,fn) assert(interval==250);timer=fn end
LoopAsync=function() error('Observer must never run asynchronously') end
C.install(function() refreshes=refreshes+1 end)
nextWorld.level=2
timer();assert(refreshes==1,'native timer detects a changed base')
for _=1,20 do timer() end
assert(refreshes==1,'unchanged world triggers no full refresh')
assert(chestChecks==21,'chest UI uses the existing native observer without forcing runtime refreshes')
local saved=nextWorld.GetRange
nextWorld.GetRange=function() error('destroyed during check') end
timer()
nextWorld.GetRange=saved;nextWorld.radius=3675
timer();assert(refreshes==2,'observer recovers after invalidation')
-- A dedicated server looks once a second (every fourth 250 ms tick); every other machine, and a machine not known yet, keeps 250 ms.
do
    local checks,delays,loops=0,{},{}
    LoopInGameThreadWithDelay=function(interval,fn) delays[#delays+1]=interval;loops[#loops+1]=fn end
    local looks={}
    local D=make({valid=E.valid,guard=E.guard,chestUI={check=function() checks=checks+1 end},
        objects={tracked=function() looks.n=(looks.n or 0)+1 return nil end},
        runtime={dedicatedServer=function() return looks.answer end}})
    local changes=0
    D.install(function() changes=changes+1 end)
    assert(#delays==1 and delays[1]==250,'one loop, still 250 ms')
    local function ticks(n) looks.n=0 for _=1,n do loops[1]() end return looks.n end
    -- tracked() answers nil here (no base set): C.check then stops at its first line, so the number of
    -- calls to tracked() is the number of tracker runs.
    looks.answer=false;assert(ticks(8)==8,'a client or a host: every tick')
    looks.answer=nil;assert(ticks(8)==8,'not known yet: every tick')
    looks.answer=true;assert(ticks(8)==2,'a dedicated server: one tick in four, once a second')
    assert(ticks(4)==1)
    assert(checks==8+8+8+4,'the chest observer keeps its own pace')
end
print('PASS: prompt split replication, Palbox taken in hand, stable no-op checks, no global scans, fallback isolation, travel/deletion and native game-thread observation')
