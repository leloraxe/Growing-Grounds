-- Growing Grounds 0.4.0-beta
local script = debug.getinfo(1, 'S').source:gsub('^@', '')
local root = assert(script:match('^(.*[/\\])Scripts[/\\]main%.lua$'), 'Cannot resolve mod folder')
assert(type(ExecuteInGameThreadWithDelay)=='function' and type(LoopInGameThreadWithDelay)=='function',
    'Growing Grounds requires UE4SS game-thread timers (UE4SS Palworld 4.0.0 has them)')
local Range = dofile(root .. 'src/range.lua')
local Config = dofile(root .. 'config.lua')
local logOnce = {}
local function log(message) print('[BaseRangeGrowth] ' .. tostring(message) .. '\n') end
-- Each different error is logged once, up to eight per label: a second failure of another kind under the same
-- label must not hide behind the first (2026-12-11, the stand panel's first in-game try).
local function guard(label, fn)
    local ok, result = pcall(fn)
    if not ok then
        local seen = logOnce[label] or {count = 0}
        logOnce[label] = seen
        local text = tostring(result)
        if not seen[text] and seen.count < 8 then
            seen[text], seen.count = true, seen.count + 1
            log(label .. ': ' .. text)
        end
    end
    return ok, result
end
local function valid(object) return object and object:IsValid() end
local VERSION = '0.4.0-beta'
local env = {root=root, range=Range, config=Config, log=log, guard=guard, valid=valid, version=VERSION}
-- The helpers every module shares (src/util.lua): read, guid, find, int, u32, signed, newOnce, openState, writeState.
env.util=dofile(root..'src/util.lua')(env)
-- Timing lines for the audit: written only when the mod folder holds perf.txt (src/perf.lua).
env.perf=dofile(root..'src/perf.lua').new(root,log)
env.objects=dofile(root..'src/objects.lua')(env)
local TextData=dofile(root..'src/texts.lua')
env.texts=dofile(root..'src/language.lua')(env,TextData)
-- The game's culture code, for the base colours' words (src/color_texts.lua).
env.culture=function()
    local v=env.objects.find('/Script/Engine.Default__KismetInternationalizationLibrary'):GetCurrentLanguage()
    return TextData.match(type(v)=='string' and v or v:ToString())
end
env.colorTexts=dofile(root..'src/color_texts.lua').get
env.settings = dofile(root .. 'src/settings.lua')(root, Range, Config, nil, log)
env.worldId = function()
    local instance = env.objects.first('PalGameInstance')
    if not valid(instance) then return end
    local value = instance:GetSelectedWorldSaveDirectoryName()
    return env.settings.key(type(value)=='string' and value or value:ToString())
end
env.policy = function() return env.settings.get(env.worldId()) end
-- The base colours, colour research and base glyphs switches: config.lua's, which the Mod Settings tab writes (PK, 16 Dec 2026:
-- every setting but the six bonuses in the tab; World Settings rows saved per world until then, a line a world still has is
-- read no more). Read live, so a change in the tab counts at once where it can (the lab's rows: from the next load).
env.worldOn = function(key) return Config[key] ~= false end
env.boundary = dofile(root .. 'src/boundary.lua')(env,dofile(root .. 'src/motion.lua'))
local Runtime = dofile(root .. 'src/runtime.lua')(env)
env.runtime=Runtime
env.preview=dofile(root .. 'src/preview.lua')(env)
env.footprint=dofile(root .. 'src/footprint.lua')
local UI = dofile(root .. 'src/ui.lua')(env, Runtime)
env.chestUI=dofile(root .. 'src/chest_ui.lua')(env)
local WorldSettings = dofile(root .. 'src/world_settings.lua')(env)
-- Working Pals at a base (a Nexus request, 19 Dec 2026): the game's limit of 50 becomes 150 (src/worker_limit.lua), on every
-- machine. At load; the moment the game makes an option subsystem (one a map, below, before a screen reads it); and by
-- each refresh, which only reads once the limit is raised.
local WorkerLimit = dofile(root .. 'src/worker_limit.lua')(env)
guard('working Pal limit', WorkerLimit.apply)
local Storage = dofile(root .. 'src/storage.lua')(env)
local Palbox = dofile(root .. 'src/palbox.lua')(env)
local Torch = dofile(root .. 'src/torch.lua')(env)
local PalExp = dofile(root .. 'src/pal_exp.lua')(env)
local Structure = dofile(root .. 'src/structure_health.lua')(env)
-- Base colours (PK, 2026-12-12): research rows in the game's lab, a colour per base, painted on its Palbox.
-- Colour costs doubled (PK, 2026-12-13): a colour a guild finished under the 0.2.6 costs stays finished (src/color_costs.lua).
env.colorCosts = dofile(root .. 'src/color_costs.lua')(env)
env.colors = dofile(root .. 'src/colors.lua')(env)
-- Dock sphere (PK, 2026-12-12): a sphere thrown at your own Palbox replaces the sphere in its dock.
env.dockSphere = dofile(root .. 'src/dock_sphere.lua')(env)
-- Base glyph (PK, 2026-12-12): a picture turning over a base's Palbox, earned by deeds, tinted with the base colour.
env.glyph = dofile(root .. 'src/glyph.lua')(env)
-- The server's version on each of its bases' Palbox: the colour card says when it is not the client's (PK, 15 Dec 2026).
env.versionRecord = dofile(root .. 'src/version_record.lua')(env)
-- The map objects the structure walk visits (every 120 s) reach the base glyphs' deeds: no walk of their own.
Structure.onModel(env.glyph.visitModel)
local Stand = dofile(root .. 'src/stand.lua')(env)
env.stand = Stand
env.shapeSync=dofile(root .. 'src/shape_sync.lua')(env)
env.shapes=dofile(root .. 'src/shapes.lua')(env)
guard('base shape hooks',env.shapes.install)
if Config.ascension == true and not Config.resetToVanilla then
    env.ascension = dofile(root .. 'src/ascension_runtime.lua')(env)
    env.fieldDesk = dofile(root..'src/field_desk.lua')(env,env.ascension.field)
end
local StandUI = dofile(root .. 'src/stand_ui.lua')(env)
local StandPanel = dofile(root .. 'src/stand_panel.lua')(env)
local ModsSettings = dofile(root .. 'src/mods_settings.lua')(env)
local ColorUI = dofile(root .. 'src/color_ui.lua')(env)
-- The lab's colour band label (PK, 2026-12-12: "it misses the Lv. 8"): its hook goes in when the tree's class is announced.
local LabBand = dofile(root .. 'src/lab_band.lua')(env)
env.labBand = LabBand
-- The research lab in each work's colour (moved from Palished, PK 2026-12-15): it joins the lab band's TreeConstruct hook.
local LabColors = dofile(root .. 'src/lab_colors.lua')(env)
-- Base care, moved from Palished (PK, 2026-12-16): Pal beds, the stuck-Pal rescue and the bed count (src/pal_care.lua),
-- each left to Palished or Palatable while one of them runs it.
local PalCare = dofile(root .. 'src/pal_care.lua')(env)
guard('base care start', function() PalCare.start(Config, root) end)
-- Base timers (taken over from Palished, PK 2026-12-16): eggs, workbench queues and expeditions; in a base inside the
-- base card, outside a base under the quest tracker.
local BaseTimers = dofile(root .. 'src/base_timers.lua')(env)
-- The base card (PK 2026-12-16): the game's base panel in one style, with needs, the timers and work in it.
BaseTimers.card = dofile(root .. 'src/base_card.lua')(env, BaseTimers)
guard('base timers start', function() BaseTimers.start(root, PalCare.beside) end)
-- Smart chests (PK 2026-12-16): a base chest remembers what it held; the quick stack (R) sends that home, where the world
-- is hosted (src/smart_chests.lua, the memory in src/chest_memory.lua).
local SmartChests = dofile(root .. 'src/smart_chests.lua')(env)
-- Crowd relief (PK 2026-12-19): while the player stands in a base, the Pals they do not see are updated less often
-- (src/crowd_relief.lua, its values in src/crowd_ladder.lua); the slider is in the Mod Settings tab, per machine.
local CrowdRelief = dofile(root .. 'src/crowd_relief.lua')(env)
SmartChests.install(guard)
-- 'base ready' (src/runtime.lua): the fixed objects a Palbox's first sight uses (the glyph's classes and material, the
-- rendering library, the teal maps) are looked up in that refresh, under the loading screen, once a world (the map
-- pre-hook asks again). Never on a dedicated server, which draws nothing.
local warmed = false
local function prewarm()
    if warmed or not Runtime.ready() or Runtime.dedicatedServer() ~= false then return end
    warmed = true
    guard('base record lookups', env.preview.prewarm)
    guard('dock sphere lookups', env.dockSphere.prewarm)
    guard('base glyph lookups', env.glyph.prewarm)
    guard('base colour lookups', env.colors.prewarm)
end
-- The structure walk goes a slice at a time (src/structure_health.lua): the refresh reads its first slice, and the rest follow
-- a slice every STRUCTURE_STEP_MS, one chain at a time. A chain that stops on an error is taken up by the next refresh.
local STRUCTURE_STEP_MS = 50
local structureStepping = false
local function structureSlices()
    if structureStepping or not (Structure.busy and Structure.busy()) then return end
    structureStepping = true
    local function nextSlice()
        ExecuteInGameThreadWithDelay(STRUCTURE_STEP_MS, function()
            local more = false
            guard('structure health slice', function() more = Structure.step() end)
            if more then nextSlice() else structureStepping = false end
        end)
    end
    nextSlice()
end
local pending = false
-- perf.txt only (src/perf.lua): 'perf refresh max X ms over N passes', at most once a minute, not a line per pass.
local refreshPeak = env.perf.peak('refresh',12,60)
local function refresh()
    if pending then return end
    pending = true
    ExecuteInGameThreadWithDelay(0,function()
        local mark = refreshPeak.start()
        guard('working Pal limit', WorkerLimit.apply)
        guard('runtime refresh', Runtime.refresh)
        guard('first sight lookups', prewarm)
        guard('storage refresh', Storage.refresh)
        guard('Palbox refresh', Palbox.refresh)
        guard('torch refresh', Torch.refresh)
        guard('Pal EXP refresh', PalExp.refresh)
        guard('structure health refresh', Structure.refresh)
        guard('structure health slices', structureSlices)
        guard('UI refresh', UI.refresh)
        guard('chest UI refresh', env.chestUI.refresh)
        guard('World Settings refresh', WorldSettings.refresh)
        -- The bases and the Palboxes are read once for the three record serves below (each would read them again).
        local own, boxes
        guard('base lists', function() own, boxes = env.preview.ownBases(), env.preview.palboxes() end)
        guard('base shapes', function() env.shapes.refresh(own,boxes) end)
        guard('base colour records', function() env.colors.serve(own, boxes) end)
        guard('dock sphere records', function() env.dockSphere.serve(own, boxes) end)
        guard('base glyph records', function() env.glyph.serve(own, boxes) end)
        guard('version records', function() env.versionRecord.serve(own, boxes) end)
        guard('base colour texts', env.colors.writeTexts)
        if env.ascension then guard('Ascension guilds', env.ascension.refresh) end
        refreshPeak.done(mark)
        pending = false
    end)
end

-- The native function exists in the installed build and is also used for
-- guild-wide level updates. A post-hook sees the newly committed level.
guard('level hook', function()
    RegisterHook('/Script/Pal.PalBaseCampModel:ReflectLevel_InGuildProperty_Internal', function() end, refresh)
end)
guard('client level hook', function()
    RegisterHook('/Script/Pal.PalBaseCampModel:OnRep_Level_InGuildProperty', function() end, refresh)
end)
-- A notification asks for one refresh after a delay; the notifications inside that window share it (one run per delay).
local queuedRun={}
local function refreshIn(delay)
    if queuedRun[delay] then return end
    queuedRun[delay]=true
    ExecuteInGameThreadWithDelay(delay,function() queuedRun[delay]=false; refresh() end)
end
env.objects.install(function(name,object)
    -- A screen's class is loaded once its first object exists: its hooks go in now, before its first
    -- opening, so GG's part is drawn in the frame the game fills the screen.
    if name=='WBP_IngameMenu_Mission_C' then guard('reward row hooks',UI.announced);guard('colour picker hooks',ColorUI.installHooks)
    elseif name=='WBP_ItemChest_C' then guard('chest capacity hooks',env.chestUI.announced) end
    if name=='PalOptionSubsystem' then guard('working Pal limit', function() WorkerLimit.raise(object) end) end
    if name=='PalBaseCampModel' or name=='PalPlayerState' then refreshIn(500)
    elseif name=='BP_BuildObject_PalBoxV2_C' or name=='WBP_IngameMenu_Mission_C' or name=='WBP_ItemChest_C' then
        refreshIn(100)
    elseif name=='PalMapObjectItemChestModel' or name=='PalMapObjectPalFoodBoxModel' or name=='PalGroupGuild' then
        Storage.changed()
    elseif name=='PalMapObjectTorchModel' then refreshIn(500)
    elseif name=='PalMapObjectModel' then Structure.changed(object)
    end
end)
-- Keep the slow reconciliation, but do not make a real upgrade wait for it.
-- No terrain work or full runtime refresh occurs while level/radius are stable.
dofile(root..'src/changes.lua')(env).install(refresh)
-- Model handles of the old world can read valid in the next one: structure health forgets its queue and walks every model once.
if type(RegisterLoadMapPreHook) == 'function' then
    guard('structure health map hook', function()
        RegisterLoadMapPreHook(function() guard('structure health forget', Structure.forget) end)
    end)
end
guard('world settings notification', function()
    NotifyOnNewObject('/Script/Pal.PalUIWorldSettingBase', function()
        guard('World Settings hooks',WorldSettings.installHooks)
    end)
end)
guard('World Settings hooks',WorldSettings.installHooks)
-- A low-frequency reconciliation also handles late join, load order, streamed
-- Palboxes and radius replication arriving after the base-level notification.
-- Keep all Lua timers on the game thread. Async scheduling shares the loader's
-- Lua state with these callbacks and can corrupt its registry during execution.
LoopInGameThreadWithDelay(5000,refresh)
-- Monitoring Stand: wild Pals walk in and out, so its fight filter looks every second.
-- Group requests from the stand's menu reach the server through the game's own RPC; its menu
-- hooks go in once the game loads the menu's class.
guard('Monitoring Stand group hook', Stand.installHook)
guard('Monitoring Stand menu notification', function()
    NotifyOnNewObject(StandUI.menuPath, function() guard('Monitoring Stand menu hooks', StandUI.announced) end)
end)
-- The stand's own screen: its post-hooks go in when the game loads its class; the timer loads the game's
-- slider and work cell and keeps the panel's values in step.
guard('Monitoring Stand panel notification', function()
    NotifyOnNewObject(StandPanel.menuPath, function() guard('Monitoring Stand panel hooks', StandPanel.installHooks) end)
end)
-- The player's own display choices, in the game's shared "Mod Settings" menu (Settings window). Its class is announced when a
-- window is made; a dedicated server never makes one.
guard('Mod Settings menu', ModsSettings.install)
-- The research tree's eighth label, beside the colour researches: drawn on every machine but a dedicated server (no screens there).
guard('lab band', LabBand.install)
-- The research lab in each work's colour, from Palished (PK, 15 Dec 2026): its function rides lab band's TreeConstruct hook, and
-- lab band tells it once the Lv.8 is set; screens only, so a dedicated server (no tree) never runs it.
guard('lab colours', LabColors.install)
if env.ascension then guard('Ascension hooks', env.ascension.install) end
-- The colour rows must be in the lab's table before the world loads: the guild lists its research once, at the load
-- (probe, 12 Dec), and a world that loads WITHOUT a row drops its finished colour at the next save (seen in game). So:
--  * Added (mod start, every map pre-hook, every second) while config.lua's baseColors and colorResearch are on (PK, 13 Dec:
--    the "Colour research" switch also takes the researches out of the lab; a World Settings row until 16 Dec, now the Mod
--    Settings tab's, which writes config.lua).
--  * Taken out (src/colors.lua removeRows) only from the map pre-hook, when colorResearch is off and this machine is not a
--    guest (a guest never removes: the server's switch is what its lab shows). Joining a server from the title, the pre-hook
--    cannot tell a guest yet (no server clock): a guest with colorResearch off takes them out there, as it never added them.
--    Never inside a Blueprint hook, no row wrapper kept between calls (JEU.md). A failure is said once by removeRows; the
--    colours are still free (src/colors.lua), only the lab keeps the researches until the game restarts.
--  * The lab's Lv.8 label follows the rows and a guild lab that lists a colour (src/lab_band.lua).
-- The 1 s loop never ends: the tab may turn the lock On again, or an add may not have read back yet.
local function colourRows()
    if Config.baseColors == false then return true end   -- off: nothing to add
    if not env.worldOn('colorResearch') then return true end   -- the world has no colour research: none to add
    return env.colors.addRows()
end
local function mapLoad()
    env.shapes.reset()
    if Config.baseColors ~= false then
        local okGuest, guest = pcall(env.runtime.isGuest)
        local research = Config.colorResearch ~= false
        local remove = okGuest and not guest and not research
        log('base colours: map load, Colour research ' .. (research and 'On' or 'Off')
            .. ((okGuest and guest) and ' (a guest: its lab follows the server)' or (not okGuest and ' (guest unknown)' or ''))
            .. (remove and ': the colour researches are taken out of the lab' or ''))
        if remove then
            env.colors.removeRows()
            return
        end
    end
    colourRows()
end
guard('base colour rows', colourRows)
if type(RegisterLoadMapPreHook) == 'function' then
    guard('base colour map hook', function()
        RegisterLoadMapPreHook(function() guard('base colour rows', mapLoad) end)
    end)
end
LoopInGameThreadWithDelay(1000, function() guard('base colour rows', colourRows) end)
if env.ascension then
    guard('Ascension rows', env.ascension.load)
    RegisterLoadMapPreHook(function() guard('Ascension map', env.ascension.load) end)
    RegisterLoadMapPreHook(env.fieldDesk.reset)
    LoopInGameThreadWithDelay(1000, function() guard('Ascension rows', env.ascension.prepare) end)
end
-- Stale handles read valid again in the next world: the dock sphere forgets every address before it loads.
if type(RegisterLoadMapPreHook) == 'function' then
    guard('dock sphere map hook', function()
        RegisterLoadMapPreHook(function() guard('dock sphere forget', env.dockSphere.forget) end)
    end)
    guard('base glyph map hook', function()
        RegisterLoadMapPreHook(function() warmed = false; guard('base glyph forget', env.glyph.forget) end)
    end)
    guard('smart chests map hook', function()
        RegisterLoadMapPreHook(function() guard('smart chests forget', SmartChests.forget) end)
    end)
    guard('base timers map hook', function()
        RegisterLoadMapPreHook(function() guard('base timers forget', BaseTimers.forget) end)
    end)
    guard('crowd relief map hook', function()
        RegisterLoadMapPreHook(function() guard('crowd relief forget', CrowdRelief.forget) end)
    end)
end
-- Dock sphere docking: a light look at the Palboxes the 1 s pass already knows, so a thrown sphere is swapped in (with its
-- game effect) the moment its record changes. It searches nothing, and does nothing on a dedicated server (no dock to dress).
-- The one fast loop: the docking has no animation of its own (PK, 12 Dec: "just a click is nice"). It also fades each base glyph
-- by this camera's distance (PK, 13 Dec), with what the 1 s pass drew: no search, a write only when a glyph's step changes.
LoopInGameThreadWithDelay(100,function()
    guard('dock sphere watch', env.dockSphere.watch)
    guard('base glyph fade', env.glyph.fadePass)
    if env.fieldDesk then guard('Field map',env.fieldDesk.scan) end
end)
-- A Palbox coming into view: its dock look, glyph and colour maps cost loads, imports and a spawn. One such step a second
-- (src/util.lua budget), shared by the three passes; a Palbox already set up does its work at once, as before.
local firstSight = env.util.budget()
LoopInGameThreadWithDelay(1000,function()
    guard('Monitoring Stand refresh', Stand.refresh)
    guard('Monitoring Stand menu refresh', StandUI.refresh)
    guard('Monitoring Stand panel refresh', StandPanel.refresh)
    guard('dock sphere tick', env.dockSphere.tick)
    -- One walk of the Palboxes and one search of each one's records, for the three passes below (clients and hosts only).
    local walk
    guard('Palbox walk', function()
        if env.runtime.dedicatedServer() == false then walk = env.preview.walk(os.time()) end
    end)
    -- Before the paint: it reads the dock's materials, which the sphere has just replaced.
    firstSight.pass()
    guard('dock sphere dress', function() env.dockSphere.dressPass(walk, firstSight) end)
    guard('base glyph draw', function() env.glyph.drawPass(walk, firstSight) end)
    guard('base colour paint', function() env.colors.paintPass(walk, firstSight) end)
    guard('first sight', firstSight.close)
    guard('base colour picker', ColorUI.refresh)
    if env.fieldDesk then guard('Field desk',env.fieldDesk.refresh) end
    guard('base timers', BaseTimers.tick)
    guard('smart chests', SmartChests.tick)
    guard('crowd relief', CrowdRelief.tick)
end)
ExecuteInGameThreadWithDelay(1000,refresh)
log('v' .. VERSION .. ' loaded; tracked base changes every 250ms; Palbox wave; range bonus cap up to +300%; server owns gameplay; reset=' .. tostring(Config.resetToVanilla))
