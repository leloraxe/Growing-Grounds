-- pal_care.lua: base care moved from Palished (2026-12-16): the switches (a missing line is on), who runs each feature
-- while Palished or Palatable is enabled in the same Mods folder (never two mods on one Pal or one panel), and the start
-- (only GG's own features, one log line).
local root = assert(arg[1])
local realload, realdofile = load, dofile
local logs = {}
local function valid(o) return o ~= nil and o:IsValid() end
local E = {valid = valid, log = function(m) logs[#logs + 1] = m end,
    guard = function(_, fn) local ok, err = pcall(fn); assert(ok, err) end}
local C = dofile(root .. 'src/pal_care.lua')(E)

-- 1. The switches: a config.lua line set false turns a feature off; a missing line (an older config.lua) is on.
local s = C.settings({})
assert(s.beds.enabled and s.rescue.enabled and s.bedCount.enabled, 'a missing line is on')
s = C.settings({bedSnap = false, stuckPals = false, bedCount = false})
assert(not s.beds.enabled and not s.rescue.enabled and not s.bedCount.enabled, 'false is off')
s = C.settings({bedSnap = true})
assert(s.beds.distance == 150 and s.beds.confirmSweeps == 2 and s.beds.maxTries == 3, "Palished's bed numbers")
assert(s.rescue.stuckSeconds == 45 and s.rescue.buriedSeconds == 10 and s.rescue.cooldownSeconds == 120
    and s.rescue.spreadRadius == 600, "Palished's rescue numbers")
print('PASS: each feature on unless its config.lua line is false, with Palished\'s numbers')

-- 2. The other mods, in a fake Mods folder: enabled by enabled.txt or a mods.txt line; their config.lua read as data.
local MODS = '/g/Mods/'
local files = {}
local function open(path)
    local text = files[path]
    if not text then return nil end
    return {read = function() return text end, close = function() end}
end
local function load(path, mode, env)
    local text = files[path]
    if not text then return nil end
    return realload(text, '@' .. path, mode, env)
end
local function owner(feature) return C.owner(MODS, feature, open, load) end
local function reset(t) files = t or {} end

reset()
assert(not owner('beds') and not owner('rescue') and not owner('bedCount'), 'no other mod: GG runs all three')
reset({[MODS .. 'Palished/enabled.txt'] = ''})
assert(owner('beds') == 'Palished' and owner('rescue') == 'Palished' and owner('bedCount') == 'Palished',
    'Palished without a readable config.lua: its defaults, on')
reset({[MODS .. 'Palished/enabled.txt'] = '',
    [MODS .. 'Palished/config.lua'] = 'return { bedSnap = false, stuckPals = true, bedCount = false }'})
assert(not owner('beds') and owner('rescue') == 'Palished' and not owner('bedCount'), 'Palished\'s own switches')
reset({[MODS .. 'Palished/enabled.txt'] = '', [MODS .. 'Palished/config.lua'] = 'return { broken'})
assert(owner('beds') == 'Palished', 'a config.lua that does not load counts as on')
reset({[MODS .. 'mods.txt'] = 'Palished : 0\nPalatable : 1\n',
    [MODS .. 'Palatable/config.lua'] = 'return { bedSnap = { enabled = false } }'})
assert(not owner('beds') and owner('rescue') == 'Palatable' and not owner('bedCount'),
    'Palatable by mods.txt: bedSnap off in its config, rescue on by default, no bed count of its own')
reset({[MODS .. 'mods.txt'] = '; Palatable : 1\n'})
assert(not owner('rescue'), 'a commented line enables nothing')
reset({[MODS .. 'Palished/enabled.txt'] = '', [MODS .. 'Palished/config.lua'] = 'return { bedSnap = false }',
    [MODS .. 'Palatable/enabled.txt'] = ''})
assert(owner('beds') == 'Palatable', 'Palished off, Palatable on: Palatable runs it, not GG')
-- A Palished that handed base care to GG: its code no longer starts the three, whatever its kept config.lua says and
-- whatever old module files an unzip over the old folder left behind.
local OLD_SERVER = '-- server_beds.lua and server_rescue.lua\n    local hasBeds, beds = make("server_beds")\n'
    .. "    local hasRescue, rescue = make('server_rescue')\n"
local OLD_MAIN = 'start(settings.bedCount, "Bed count", function() require("bed_count")(later) end)\n'
local KEPT = 'return { bedSnap = true, stuckPals = true, bedCount = true }'
reset({[MODS .. 'Palished/enabled.txt'] = '', [MODS .. 'Palished/config.lua'] = KEPT,
    [MODS .. 'Palished/Scripts/server.lua'] = OLD_SERVER, [MODS .. 'Palished/Scripts/main.lua'] = OLD_MAIN})
assert(owner('beds') == 'Palished' and owner('rescue') == 'Palished' and owner('bedCount') == 'Palished',
    'Palished 1.6.0: its code starts all three')
reset({[MODS .. 'Palished/enabled.txt'] = '', [MODS .. 'Palished/config.lua'] = KEPT,
    [MODS .. 'Palished/Scripts/server.lua'] = '-- the beds ("server_beds") and the rescue moved to Growing Grounds\n',
    [MODS .. 'Palished/Scripts/main.lua'] = '-- require("bed_count") moved to Growing Grounds\n',
    [MODS .. 'Palished/Scripts/server_beds.lua'] = 'return {}', [MODS .. 'Palished/Scripts/bed_count.lua'] = 'return {}'})
assert(not owner('beds') and not owner('rescue') and not owner('bedCount'),
    'a Palished that no longer starts them: GG runs all three despite the kept config.lua and the left-over files')
reset({[MODS .. 'Palished/enabled.txt'] = '', [MODS .. 'Palished/config.lua'] = KEPT,
    [MODS .. 'Palished/Scripts/server.lua'] = "    local hasRescue, rescue = make('server_rescue')\n",
    [MODS .. 'Palished/Scripts/main.lua'] = ''})
assert(not owner('beds') and owner('rescue') == 'Palished' and not owner('bedCount'), 'only what its code starts')
reset({[MODS .. 'Palished/enabled.txt'] = '', [MODS .. 'Palished/Scripts/server.lua'] = '',
    [MODS .. 'Palished/Scripts/main.lua'] = '', [MODS .. 'Palatable/enabled.txt'] = ''})
assert(owner('beds') == 'Palatable' and owner('rescue') == 'Palatable' and not owner('bedCount'),
    'Palished without them, Palatable on: Palatable keeps its two, GG the bed count')
local WIN = 'C:\\g\\Mods\\'
files = {[WIN .. 'Palished\\enabled.txt'] = '', [WIN .. 'Palished\\Scripts\\server.lua'] = OLD_SERVER,
    [WIN .. 'Palished\\Scripts\\main.lua'] = ''}
assert(C.owner(WIN, 'beds', open, load) == 'Palished' and not C.owner(WIN, 'bedCount', open, load),
    'Windows paths: the same reading')
print('PASS: a feature Palished or Palatable runs beside is left to it; GG takes what neither runs')

-- 3. The start: GG's own features a second later, the others' named in one log line.
local jobs, loops, notified, mapHooks = {}, {}, {}, 0
ExecuteInGameThreadWithDelay = function(ms, fn) jobs[#jobs + 1] = fn end
LoopInGameThreadWithDelay = function(ms, fn) loops[#loops + 1] = ms end
RegisterLoadMapPreHook = function() mapHooks = mapHooks + 1 end
NotifyOnNewObject = function(path) notified[#notified + 1] = path end
StaticFindObject = function() return nil end
FindAllOf = function() return nil end
dofile = function(path) return realdofile((path:gsub('^/g/Mods/BaseRangeGrowth/', root))) end
local function start(config)
    jobs, loops, notified, logs = {}, {}, {}, {}
    local who = C.start(config, MODS .. 'BaseRangeGrowth/', open, load)
    local j = jobs; jobs = {}
    for _, fn in ipairs(j) do fn() end
    return who
end

reset({[MODS .. 'Palished/enabled.txt'] = '', [MODS .. 'Palished/config.lua'] = 'return { bedSnap = false }'})
local who = start({bedCount = false})
assert(who.beds == 'on' and who.rescue == 'Palished' and who.bedCount == 'off', 'decisions')
assert(#loops == 1 and loops[1] == 5000 and #notified == 0, 'only GG\'s beds started: one 5 s sweep, no panel hook')
assert(logs[#logs]:find('Base care: Pal beds on, Pal rescue left to Palished, bed count off (config.lua)', 1, true), logs[#logs])

reset()
who = start({})
assert(who.beds == 'on' and who.rescue == 'on' and who.bedCount == 'on', 'nothing beside: all three')
assert(#loops == 2 and #notified == 1 and notified[1]:find('WBP_IngameMenu_Task_Simple', 1, true), 'two sweeps and the panel watch')
assert(logs[#logs]:find('Pal beds on, Pal rescue on, bed count on', 1, true), logs[#logs])
dofile = realdofile
print('PASS: GG starts only the features it runs, and one line says who runs each')
