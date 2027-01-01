local root=assert(arg[1],'pass root with trailing slash')
local realDofile=dofile
local guardOf
local function run()
    local loops,hooks,timers={},{},{}
    local loopList={}   -- every loop in registration order: loops[] keeps only the last one of a delay
    local counters={workerLimit=0,workerRaise=0,timersStart=0,timersTick=0,timersForget=0,smartTick=0,smartForget=0,crowdTick=0,crowdForget=0,smartInstall=0,ownBases=0,palboxes=0,runtime=0,ui=0,storage=0,palbox=0,torch=0,pal_exp=0,structure=0,structureChanged=0,structureOnModel=0,changed=0,stand=0,standUI=0,standHook=0,standMenuHooks=0,standPanel=0,standPanelHooks=0,modsSettings=0,colorRows=0,colorRemoved=0,colorServe=0,colorTexts=0,colorPaint=0,colorPicker=0,colorHooks=0,rewardHooks=0,chestHooks=0,dockServe=0,dockTick=0,dockDress=0,dockForget=0,dockWatch=0,labBand=0,labColors=0,glyphServe=0,versionServe=0,glyphDraw=0,glyphForget=0,glyphWarm=0,colorWarm=0,dockWarm=0,recordWarm=0,structureForget=0,peakStart=0,peakDone=0}
    local careBeside=function() return false end
    local order,mapHooks,watchError={},{},false
    local structureLeft,structureSteps=0,0   -- slices the fake structure walk has left, and the steps main.lua ran
    local served={}   -- what each record serve was handed: the refresh's bases and Palboxes
    local lastOwn,lastBoxes={},{}
    local walks,walkCount={},0   -- what each of the three Palbox passes was handed, and how many walks were made
    local budgets,granted={},{}   -- the first-sight budget each pass was handed, and which pass got a step (each asks for one)
    -- A preserved old config must not bring back the archived companion.
    local config={resetToVanilla=false,automaticBackups=true}
    local requested={}
    local processes=0
    local realExecute=os.execute
    os.execute=function() processes=processes+1;error('No companion may start') end
    local noop=function() end
    local function count(key) return function() counters[key]=counters[key]+1 end end
    local created
    -- The selected world and what World Settings saved for it (the "Base colours" / "Base glyphs" rows).
    local world,worldPolicy,fakeTime=nil,{},1000
    local guest,mainEnv=false,nil
    local baseReady,dedicated=false,false   -- the runtime's 'base ready' and its dedicated-server answer
    local instance={IsValid=function() return true end,GetSelectedWorldSaveDirectoryName=function() return world end}
    local objects={install=function(callback) created=callback end,all=function() return {} end,first=function() return instance end}
    local realTime=os.time
    os.time=function() return fakeTime end
    local realDofile=dofile
    dofile=function(path)
        local name=assert(path:match('([^/]+)%.lua$'))
        requested[name]=true
        if name=='config' then return config end
        if name=='range' or name=='motion' or name=='texts' then return {} end
        if name=='color_texts' then return {get=noop} end
        if name=='perf' then return {new=function() return {on=false,start=noop,done=noop,line=noop,peak=function(label,passes,seconds)
            assert(label=='refresh' and passes==12 and seconds==60,'the refresh peak: 12 passes, once a minute at most')
            return {start=function() counters.peakStart=counters.peakStart+1;return 'mark' end,
                done=function(mark) assert(mark=='mark');counters.peakDone=counters.peakDone+1 end}
        end} end} end
        if name=='util' or name=='footprint' then return realDofile(path) end
        return function(env)
            if name=='shape_sync' then return {} end
            if name=='shapes' then
                assert(env.shapeSync and env.footprint and env.stand)
                return {
                    install=function() counters.shapeInstall=true end,
                    reset=function() counters.shapeReset=true end,
                    refresh=function(own,boxes) counters.shapeLists=own==lastOwn and boxes==lastBoxes end,
                }
            end
            if name=='objects' then assert(env.util and env.util.read and env.util.newOnce,'the shared helpers exist before any module');return objects end
            if name=='language' then return noop end
            if name=='settings' then return {key=function(v) return v end,get=function(id) return worldPolicy[id] or {} end} end
            if name=='boundary' then return {} end
            if name=='runtime' then mainEnv=env;return {refresh=count('runtime'),isGuest=function() return guest end,dedicatedServer=function() return dedicated end,ready=function() return baseReady end} end
            if name=='ui' or name=='world_settings' then
                assert(env.texts==noop,'the rows are built after the language reader exists')
            end
            if name=='ui' then return {refresh=count('ui'),installHooks=noop,announced=count('rewardHooks')} end
            if name=='preview' then return {prewarm=count('recordWarm'),walk=function() walkCount=walkCount+1;return {live={},walkCount} end,
                ownBases=function() counters.ownBases=counters.ownBases+1;return lastOwn end,
                palboxes=function() counters.palboxes=counters.palboxes+1;return lastBoxes end} end
            if name=='chest_ui' then return {refresh=noop,check=noop,announced=count('chestHooks')} end
            if name=='world_settings' then return {refresh=noop,installHooks=noop} end
            if name=='worker_limit' then return {apply=count('workerLimit'),raise=function(o) assert(o=='the new subsystem','the new object is handed over');counters.workerRaise=counters.workerRaise+1 end} end
            if name=='palbox' then return {refresh=count('palbox')} end
            if name=='storage' then return {refresh=count('storage'),changed=count('changed')} end
            if name=='torch' then return {refresh=count('torch')} end
            if name=='pal_exp' then return {refresh=count('pal_exp')} end
            if name=='structure_health' then return {busy=function() return structureLeft>0 end,step=function() structureLeft=structureLeft-1;structureSteps=structureSteps+1;return structureLeft>0 end,refresh=count('structure'),forget=count('structureForget'),onModel=count('structureOnModel'),changed=function(object) counters.structureChanged=counters.structureChanged+1;counters.structureObject=object end} end
            if name=='changes' then return {install=noop} end
            if name=='stand' then
                assert(env.colors and env.colors.onRequest and env.glyph and env.glyph.onRequest,'the stand hook routes colour and glyph requests: both exist first')
                return {refresh=count('stand'),installHook=count('standHook')}
            end
            if name=='color_costs' then return {pass=noop} end
            if name=='colors' then
                assert(env.colorCosts and env.colorCosts.pass,'the cost migration is there before the colours serve')
                assert(env.preview and env.runtime and env.colorTexts and env.culture,'the colours read the preview recipe, the runtime and their words')
                assert(type(env.worldOn)=='function','the world\'s switches are there for the colours, the glyphs and the lab band')
                return {addRows=function() counters.colorRows=counters.colorRows+1;return false end,removeRows=function() counters.colorRemoved=counters.colorRemoved+1;return true end,serve=function(own,boxes) counters.colorServe=counters.colorServe+1;served.color={own,boxes} end,
                    writeTexts=count('colorTexts'),prewarm=count('colorWarm'),paintPass=function(walk,budget) counters.colorPaint=counters.colorPaint+1;order[#order+1]='paint';walks[#walks+1]=walk;budgets[#budgets+1]=budget;granted[#granted+1]=budget.take('colour','P') and 'paint' or nil end,onRequest=noop}
            end
            if name=='dock_sphere' then
                assert(env.colors and env.preview and env.runtime,'the dock sphere reads the preview recipe and the runtime; the colours are built first')
                return {serve=function(own,boxes) counters.dockServe=counters.dockServe+1;served.dock={own,boxes} end,tick=function() counters.dockTick=counters.dockTick+1;order[#order+1]='tick' end,
                    dressPass=function(walk,budget) counters.dockDress=counters.dockDress+1;order[#order+1]='dress';walks[#walks+1]=walk;budgets[#budgets+1]=budget;granted[#granted+1]=budget.take('dock','P') and 'dress' or nil end,forget=count('dockForget'),prewarm=count('dockWarm'),
                    watch=function() counters.dockWatch=counters.dockWatch+1;if watchError then error('watch failed',0) end end}
            end
            if name=='version_record' then
                assert(env.preview and env.version,'the version record reads the wire and this build\'s version')
                return {serve=function(own,boxes) counters.versionServe=counters.versionServe+1;served.version={own,boxes} end}
            end
            if name=='glyph' then
                assert(env.dockSphere and env.colors and env.preview and env.runtime,'the glyphs read the preview recipe and the runtime; the colours and the dock sphere come first')
                return {serve=function(own,boxes) counters.glyphServe=counters.glyphServe+1;served.glyph={own,boxes} end,
                    drawPass=function(walk,budget) counters.glyphDraw=counters.glyphDraw+1;order[#order+1]='glyph';walks[#walks+1]=walk;budgets[#budgets+1]=budget;granted[#granted+1]=budget.take('glyph','P') and 'glyph' or nil end,forget=count('glyphForget'),prewarm=count('glyphWarm'),onRequest=noop,visitModel=noop}
            end
            if name=='lab_band' then
                assert(env.config==config and env.runtime and env.objects==objects,'the lab band reads the live config, the runtime and the objects')
                return {install=count('labBand'),onApplied=function() end}
            end
            if name=='lab_colors' then
                assert(env.labBand and counters.labBand==0,'the lab colours see the lab band, which is not installed yet')
                return {install=function() assert(counters.labBand==1,'installed after the lab band');counters.labColors=counters.labColors+1 end}
            end
            if name=='color_ui' then
                assert(env.colors and env.stand,'the picker reads the colours and the stand\'s base keys')
                return {refresh=count('colorPicker'),installHooks=count('colorHooks')}
            end
            if name=='stand_ui' then
                assert(env.stand and env.stand.refresh,'the stand menu is built on the stand module')
                return {refresh=count('standUI'),installHooks=count('standMenuHooks'),announced=count('standMenuHooks'),menuPath='/Game/stand menu'}
            end
            if name=='stand_panel' then
                assert(env.stand and env.stand.refresh,'the stand screen is built on the stand module')
                guardOf=env.guard
                return {refresh=count('standPanel'),installHooks=count('standPanelHooks'),menuPath='/Game/stand screen'}
            end
            if name=='mods_settings' then
                assert(env.config==config and env.version and env.texts==noop and env.runtime,'the Mod Settings tab reads the live config, the version, the texts and the runtime')
                return {install=count('modsSettings')}
            end
            if name=='base_card' then
                assert(env.texts and env.objects,'the base card reads the texts and the base models')
                return {update=function() return false end,forget=function() end}
            end
            if name=='base_timers' then
                assert(env.config==config and env.runtime and env.texts,'the base timers read the live config, the runtime and the texts')
                return {tick=count('timersTick'),forget=count('timersForget'),start=function(dir,beside)
                    assert(dir==root and beside==careBeside,'the base timers look for the other expedition timer beside GG, by base care\'s rule')
                    counters.timersStart=counters.timersStart+1
                end}
            end
            if name=='pal_care' then
                return {beside=careBeside,start=function(cfg,dir)
                    assert(cfg==config and dir==root,'base care starts from the live config and the mod folder')
                    counters.palCare=(counters.palCare or 0)+1
                end}
            end
            if name=='smart_chests' then
                assert(env.config==config and env.objects and env.util,'smart chests read the live config and the shared helpers')
                return {tick=count('smartTick'),forget=count('smartForget'),install=function(g)
                    assert(type(g)=='function','smart chests install their hooks under the guard')
                    counters.smartInstall=counters.smartInstall+1
                end}
            end
            if name=='crowd_relief' then
                assert(env.config==config and env.objects and env.runtime and env.util,'crowd relief reads the live config, the tracked objects and the runtime')
                return {tick=count('crowdTick'),forget=count('crowdForget')}
            end
            error('unexpected dependency '..path)
        end
    end
    RegisterKeyBind=function() error('No release may register keyboard shortcuts') end
    local function unsafe() error('GG must not schedule Lua on the async thread') end
    ExecuteWithDelay=unsafe;LoopAsync=unsafe;ExecuteInGameThread=unsafe
    ExecuteInGameThreadWithDelay=function(delay,callback)
        timers[delay]=timers[delay] or {};table.insert(timers[delay],callback)
    end
    LoopInGameThreadWithDelay=function(delay,callback) loops[delay]=callback;loopList[#loopList+1]={delay=delay,callback=callback} end
    RegisterHook=function(path,_,post) hooks[path]=post end
    RegisterLoadMapPreHook=function(callback) mapHooks[#mapHooks+1]=callback end
    local notified={}
    NotifyOnNewObject=function(path,callback) notified[path]=callback end
    assert(loadfile(root..'Scripts/main.lua'))()
    -- The group request hook goes in at load; the stand menu's hooks once the game builds the menu.
    assert(counters.standHook==1 and counters.standMenuHooks==0,'the server hook at load, no menu hook yet')
    notified['/Game/stand menu']();assert(counters.standMenuHooks==1,'the menu class arrived: its hooks go in')
    assert((counters.standPanelHooks or 0)==0,'the stand screen waits for its class')
    notified['/Game/stand screen']();assert(counters.standPanelHooks==1,'the stand screen class arrived: its hooks go in')
    assert(counters.modsSettings==1,'the Mod Settings tab is installed once at load')
    assert(counters.shapeInstall)
    assert(counters.labBand==1,'the lab band label is installed once at load')
    assert(counters.labColors==1,'the lab colours are installed once at load, after the lab band')
    assert(counters.palCare==1,'base care (moved from Palished) starts once at load')
    assert(counters.workerLimit==1,'the working Pal limit is raised at load, before any world')
    assert(counters.timersStart==1,'the base timers start once at load')
    assert(not requested.backups and processes==0,'legacy config must not load or start the archived backup companion')
    assert(loops[5000],'public reconciliation must still run')
    -- The Monitoring Stand looks every second, on the game thread, on its own loop.
    assert(loops[1000],'the Monitoring Stand loop runs every second')
    loops[1000]();assert(counters.stand==1 and counters.standUI==1 and counters.standPanel==1,'its loop refreshes the stand, its menu and its screen')
    assert(counters.colorPaint==1 and counters.colorPicker==1,'the same loop paints the Palboxes and keeps the colour picker')
    assert(counters.timersTick==1,'the same loop keeps the base timers')
    assert(counters.smartTick==1 and counters.smartInstall==1,'and reads the base chests for smart chests, hooked once')
    assert(counters.crowdTick==1,'and eases the Pals out of view in a base (crowd relief)')
    assert(counters.dockTick==1 and counters.dockDress==1,'the same loop looks for thrown spheres and dresses the docks')
    assert(table.concat(order,',')=='tick,dress,glyph,paint','the dock is dressed, then the glyphs drawn, before the colours paint')
    assert(counters.glyphDraw==1,'the same loop draws the base glyphs')
    assert(walkCount==1 and #walks==3 and walks[1] and walks[1]==walks[2] and walks[2]==walks[3],'one walk of the Palboxes a second, the same one for the three passes')
    -- (14 Dec, perf audit) a Palbox coming into view: one costly step a second, the budget shared by the three passes
    assert(budgets[1] and budgets[1]==budgets[2] and budgets[2]==budgets[3],'the three passes share one first-sight budget')
    assert(table.concat(granted,',')=='dress','one step in the first second: the dock\'s, the first to ask')
    loops[1000]()
    assert(table.concat(granted,',')=='dress,glyph','the next second, the glyph refused first')
    loops[1000]()
    assert(table.concat(granted,',')=='dress,glyph,paint','then the colour: each loop opens a new pass')
    -- The docking's watcher: its own 100 ms loop, under the guard (an error in it must not reach the loader).
    assert(loops[100],'the dock sphere watcher runs every 100 ms')
    loops[100]();loops[100]();assert(counters.dockWatch==2 and counters.dockDress==3,'it only watches: the 1 s loop still dresses')
    watchError=true
    local printed={}
    local realPrint=print
    print=function(m)printed[#printed+1]=m end
    local ok=pcall(loops[100])
    print=realPrint
    watchError=false
    assert(ok and #printed==1 and printed[1]:find('dock sphere watch: watch failed',1,true),'a failing watcher is guarded and logged')
    assert(#mapHooks>=1 and counters.dockForget==0,'a map hook is set for the dock sphere')
    assert(counters.colorRows==1,'the colour rows are tried at load, before any world')
    do local real=print;print=function() end;local ok,err=pcall(function() for _,callback in ipairs(mapHooks) do callback() end end);print=real;assert(ok,err) end
    assert(counters.dockForget==1 and counters.glyphForget==1,'a world change makes the dock sphere and the glyphs forget every address')
    assert(counters.timersForget==1,'and the base timers forget their widgets and works')
    assert(counters.shapeReset,'discard shape handles before travel')
    assert(counters.smartForget==1,'and smart chests write their memory and forget the chests')
    assert(counters.crowdForget==1,'and crowd relief puts the game\'s values back')
    assert(counters.structureForget==1,'a world change makes structure health drop its queue and walk every model once')
    assert(counters.structureOnModel==1,'the glyphs are handed the structure walk (Structure.onModel), once at load')
    -- The lab's colour rows (PK, 13 Dec: a "Colour research" switch that also takes the researches out of the lab; a World Settings
    -- row until 16 Dec, then the Mod Settings tab's, which writes config.lua). Added at start, in every map pre-hook and each
    -- second while config.lua's baseColors and colorResearch are on; taken out ONLY by the map pre-hook while colorResearch is
    -- off, never on a known guest. A world's old World Settings line decides nothing any more.
    do
        local adds,removes=counters.colorRows,counters.colorRemoved
        -- each step says how many add tries and how many removals it made
        local function check(message,da,dr)
            adds,removes=adds+da,removes+dr
            assert(counters.colorRows==adds and counters.colorRemoved==removes,message..': tries '..counters.colorRows..'/'..adds..', removals '..counters.colorRemoved..'/'..removes)
        end
        -- every map pre-hook of the run, its log lines kept (the loader prints them)
        local function load()
            local out={};local real=print;print=function(m) out[#out+1]=m end
            local ok,err=pcall(function() for _,callback in ipairs(mapHooks) do callback() end end)
            print=real;assert(ok,err);return table.concat(out)
        end
        local rowLoop
        for _,l in ipairs(loopList) do if l.delay==1000 then rowLoop=l.callback;break end end
        assert(rowLoop,'the 1 s colour row loop')
        -- On: the rows are tried, never taken out, whatever a world's old line says
        world='W1';worldPolicy.W1={colorResearch=0};fakeTime=fakeTime+1
        local said=load()
        check('Colour research On: the rows are tried, none taken out',1,0)
        assert(said:find('map load, Colour research On',1,true),'the map load says it: '..said)
        assert(rowLoop()==nil);check('the loop tries them too',1,0)
        -- Off in config.lua (the tab): the pre-hook takes them out and adds none; the loop adds none either
        config.colorResearch=false;fakeTime=fakeTime+1
        said=load()
        check('Colour research Off: taken out, nothing added',0,1)
        assert(said:find('Colour research Off: the colour researches are taken out of the lab',1,true),'and said')
        assert(rowLoop()==nil);check('the loop does not add them back',0,0)
        -- On again (the tab writes config.lua and the live table at once): the loop adds them within a second
        config.colorResearch=nil;fakeTime=fakeTime+1
        assert(rowLoop()==nil);check('on again: the loop adds them',1,0)
        -- a guest never takes them out: its lab follows the server
        guest=true;config.colorResearch=false;fakeTime=fakeTime+1
        said=load()
        check('a guest, Off: none added, none taken out',0,0)
        assert(said:find('a guest: its lab follows the server',1,true),said)
        config.colorResearch=nil;fakeTime=fakeTime+1
        load();check('a guest, On: the rows are tried',1,0)
        guest=false
        -- config.lua baseColors off: no rows at all, nothing to take out
        config.baseColors=false;config.colorResearch=false;fakeTime=fakeTime+1
        load();check('baseColors off: no rows, no removal',0,0)
        assert(rowLoop()==nil);check('the loop adds none either',0,0)
        config.baseColors=nil;config.colorResearch=nil
        world=nil;worldPolicy.W1={};worldPolicy.W2=nil;worldPolicy.W3=nil
    end
    -- The three switches are config.lua's, read live, on the host and on a guest alike; a world's old line is not read.
    do
        world='W1';worldPolicy.W1={baseColors=0,baseGlyphs=0};config.baseColors=nil;config.baseGlyphs=nil;fakeTime=fakeTime+1
        assert(mainEnv.worldOn('baseColors')==true and mainEnv.worldOn('baseGlyphs')==true,'a world\'s old Off line is not read')
        config.baseGlyphs=false
        assert(mainEnv.worldOn('baseGlyphs')==false and mainEnv.worldOn('baseColors')==true,'config.lua answers at once')
        guest=true
        assert(mainEnv.worldOn('baseGlyphs')==false,'a guest reads its own config.lua too')
        config.baseGlyphs=nil;guest=false;world=nil;worldPolicy.W1={};fakeTime=fakeTime+1
    end
    assert(#timers[1000]==1,'initial world discovery is still scheduled')
    loops[5000]()
    for _=1,20 do hooks['/Script/Pal.PalBaseCampModel:OnRep_Level_InGuildProperty']() end
    assert(#timers[0]==1 and counters.runtime==0,'overlapping events coalesce until the next game tick')
    table.remove(timers[0],1)()
    hooks['/Script/Pal.PalBaseCampModel:OnRep_Level_InGuildProperty']()
    table.remove(timers[0],1)()
    assert(counters.workerLimit==3,'each refresh looks at the working Pal limit again: the load, then the two refreshes')
    assert(counters.runtime==2 and counters.ui==2 and counters.storage==2 and counters.palbox==2 and counters.torch==2 and counters.pal_exp==2 and counters.structure==2,'an upgrade event refreshes runtime, ui, storage, torch, Pal EXP and structures once each')
    -- (14 Dec, perf audit) the bases and the Palboxes are read once per refresh, and the three record serves get that same read
    assert(counters.ownBases==counters.colorServe and counters.palboxes==counters.colorServe and counters.colorServe>0,'one read of the bases and of the Palboxes per refresh: '..counters.ownBases..' '..counters.palboxes..' '..counters.colorServe)
    assert(counters.shapeLists,'shape records share the same base and Palbox lists')
    assert(served.color[1]==lastOwn and served.dock[1]==lastOwn and served.glyph[1]==lastOwn and served.color[2]==lastBoxes and served.dock[2]==lastBoxes and served.glyph[2]==lastBoxes,'the three serves get the refresh\'s own lists')
    assert(counters.colorServe==2 and counters.colorTexts==2,'the refresh also serves the colour records and their words')
    assert(counters.peakStart==2 and counters.peakDone==2,'each refresh is timed once for the perf peak line: '..counters.peakStart..' '..counters.peakDone)
    assert(counters.dockServe==2,'the refresh also serves the dock sphere records')
    assert(counters.glyphServe==2,'the refresh also serves the base glyph records, after the dock sphere')
    assert(counters.versionServe==2 and served.version[1]==lastOwn and served.version[2]==lastBoxes,'the refresh also serves the version record, from the same lists')
    -- (15 Dec) the structure walk goes a slice at a time: a refresh that leaves it busy starts one chain of slices 50 ms apart,
    -- which stops when the walk is done; a refresh during the chain starts no second one
    do
        assert(not timers[50] or #timers[50]==0,'no walk under way: no slice scheduled')
        structureLeft=3
        hooks['/Script/Pal.PalBaseCampModel:OnRep_Level_InGuildProperty']();table.remove(timers[0],1)()
        assert(#timers[50]==1 and structureSteps==0,'a busy walk: its next slice in 50 ms')
        hooks['/Script/Pal.PalBaseCampModel:OnRep_Level_InGuildProperty']();table.remove(timers[0],1)()
        assert(#timers[50]==1,'a refresh during the chain starts no second chain')
        table.remove(timers[50],1)();assert(structureSteps==1 and #timers[50]==1,'a slice, then the next one')
        table.remove(timers[50],1)();table.remove(timers[50],1)()
        assert(structureSteps==3 and #timers[50]==0,'the last slice ends the chain')
        structureLeft=2
        hooks['/Script/Pal.PalBaseCampModel:OnRep_Level_InGuildProperty']();table.remove(timers[0],1)()
        assert(#timers[50]==1,'a later walk starts a new chain')
        table.remove(timers[50],1)();table.remove(timers[50],1)()
        assert(structureSteps==5 and #timers[50]==0)
    end
    -- (14 Dec, perf audit) 'base ready': the fixed lookups of a Palbox's first sight, in that refresh, once a world, never on
    -- a dedicated server
    do
        local function refreshNow() hooks['/Script/Pal.PalBaseCampModel:OnRep_Level_InGuildProperty']();table.remove(timers[0],1)() end
        local function mapLoad() local real=print;print=noop;for _,callback in ipairs(mapHooks) do callback() end;print=real end
        assert(counters.glyphWarm==0 and counters.colorWarm==0,'no base ready yet: nothing looked up')
        baseReady=true
        refreshNow()
        assert(counters.glyphWarm==1 and counters.colorWarm==1 and counters.dockWarm==1 and counters.recordWarm==1,'base ready: the record, dock, glyph and colour lookups')
        refreshNow()
        assert(counters.glyphWarm==1 and counters.colorWarm==1,'once a world')
        mapLoad();refreshNow()
        assert(counters.glyphWarm==2 and counters.colorWarm==2 and counters.dockWarm==2 and counters.recordWarm==2,'a new world: looked up again')
        mapLoad();baseReady=false;refreshNow()
        assert(counters.glyphWarm==2,'the new world has no base ready yet')
        dedicated=true;baseReady=true;refreshNow()
        assert(counters.glyphWarm==2 and counters.colorWarm==2 and counters.dockWarm==2 and counters.recordWarm==2,'a dedicated server looks nothing up')
        dedicated=false
    end
    created('WBP_IngameMenu_Mission_C');assert(counters.colorHooks==1,'the base screen class arrived: the picker hooks go in')
    assert(counters.rewardHooks==1,'and the reward rows hear of it: their hooks go in')
    created('WBP_ItemChest_C');assert(counters.chestHooks==1,'the chest screen class arrived: its hooks go in')
    -- A constructed chest or food box (Feed Box, Cold Food Box) marks storage changed; other objects do not.
    assert(counters.changed==0)
    created('PalOptionSubsystem','the new subsystem');assert(counters.workerRaise==1,'a new option subsystem is raised as it is made, not at the next refresh')
    created('PalMapObjectItemChestModel');assert(counters.changed==1)
    created('PalMapObjectPalFoodBoxModel');assert(counters.changed==2,'a new food box model marks storage changed')
    created('PalGroupGuild');assert(counters.changed==3)
    -- A new torch only schedules a refresh; it is not a storage change.
    created('PalMapObjectTorchModel');assert(counters.changed==3 and #timers[500]>=1)
    -- (14 Dec, perf audit) notifications inside one window share one delayed run; a 100 ms request keeps its own
    do
        for _,delay in ipairs({500,100,0}) do while timers[delay] and #timers[delay]>0 do table.remove(timers[delay],1)() end end
        for _=1,6 do created('PalMapObjectTorchModel') end
        assert(#timers[500]==1,'six torch notifications in one window schedule one delayed run: '..#timers[500])
        local run=table.remove(timers[500],1)
        local before=counters.runtime
        run()
        assert(#timers[0]==1 and counters.runtime==before,'the run asks for one refresh on the next tick')
        table.remove(timers[0],1)()
        assert(counters.runtime==before+1,'and that tick refreshes once')
        created('PalMapObjectTorchModel');assert(#timers[500]==1,'once the run has happened, the next notification schedules one again')
        created('BP_BuildObject_PalBoxV2_C');assert(#timers[100]==1,'a Palbox request keeps its own 100 ms run')
        for _,delay in ipairs({100,0}) do while #timers[delay]>0 do table.remove(timers[delay],1)() end end
    end
    local model={}
    created('PalMapObjectModel',model);assert(counters.structureChanged==1 and counters.structureObject==model and counters.changed==3,'a new structure marks structure health changed, nothing else')
    dofile=realDofile
    os.time=realTime
    os.execute=realExecute
    RegisterLoadMapPreHook=nil
end
run()
for _,api in ipairs({'ExecuteInGameThreadWithDelay','LoopInGameThreadWithDelay'}) do
    local previous=_G[api];_G[api]=nil
    local ok,message=pcall(assert(loadfile(root..'Scripts/main.lua')))
    assert(not ok and message:find('requires UE4SS game%-thread timers'), 'unsupported loader fails before initializing the mod')
    _G[api]=previous
end
print('PASS: native timers only; coalesced upgrade/reconciliation; missing-API guard; no release hotkeys')

-- The guard logs each different error once, up to eight per label: a second kind of failure is not hidden.
do
    local printed={}
    local realPrint=print
    print=function(m)printed[#printed+1]=m end
    for _=1,3 do guardOf('label',function()error('first',0)end) end
    guardOf('label',function()error('second',0)end)
    for i=1,20 do guardOf('label',function()error('other '..i,0)end) end
    local ok=guardOf('label',function()return 1 end)
    print=realPrint
    assert(ok and #printed==8,'eight lines at most for one label, got '..#printed)
    assert(printed[1]:find('label: first',1,true) and printed[2]:find('label: second',1,true),'the second kind is logged too')
    for i=3,#printed do assert(not printed[i]:find('first',1,true),'the first error is logged once') end
end
print('PASS: the guard logs each different error once, eight per label at most')
