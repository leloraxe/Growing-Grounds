-- Base care, moved from Palished (PK, 16 Dec 2026: "we need to migrate them on GG's, its a base feature", then "Same for
-- the bed indication"): three game bugs at a base, fixed as Palished fixed them, with its numbers (which kept Palatable's).
--  * Pal beds (src/pal_beds.lua): a Pal that falls asleep before reaching its bed is laid on it. Where the world is hosted.
--  * Pal rescue (src/pal_rescue.lua): a base Pal stuck under a floor, under the map or in the pile at the Palbox is put
--    back on the ground. Where the world is hosted.
--  * Bed count (src/bed_count.lua): the base panel's bed count leaves out the Pals that never sleep. On every machine
--    with a screen.
-- Each has its config.lua switch (bedSnap, stuckPals, bedCount), on when the line is missing (a config.lua kept from an
-- older GG). Two mods never both act on one Pal or write one panel: while Palished or Palatable, enabled in the same Mods
-- folder, runs one of them, GG leaves it to them and says so. Palished runs one while its code still starts it (its
-- Scripts/server.lua names "server_beds" and "server_rescue", its Scripts/main.lua "bed_count") and its config.lua
-- switch of the same name is not false: a Palished that handed them to GG runs none, whatever its kept config.lua says
-- or old module files left by an unzip over the old folder (PK, 16 Dec 2026: "update both mods simultaneously").
-- Palatable: bedSnap and rescue unless its config.lua says { enabled = false }; it has no bed count.
return function(E)
    local C = {}
    local valid, log = E.valid, E.log

    -- The helpers the three modules were written with (Palished's palished.lua) ------------------------------------
    -- An engine object by path, or nil: absent, or StaticFindObject raised.
    function C.find(path)
        local ok, o = pcall(StaticFindObject, path)
        return ok and valid(o) and o or nil
    end
    -- The real objects of a class (valid, never its class default object): a list, empty when there are none.
    function C.allLive(class)
        local out = {}
        local ok, list = pcall(FindAllOf, class)
        if not ok or type(list) ~= 'table' then return out end
        for _, o in ipairs(list) do
            if valid(o) and not o:GetFullName():find('Default__', 1, true) then out[#out + 1] = o end
        end
        return out
    end
    -- A game-thread timer, guarded.
    function C.later(ms, fn)
        ExecuteInGameThreadWithDelay(math.floor(ms), function() E.guard('base care', fn) end)
    end
    -- The hooks of a Blueprint class, put in as soon as the game makes its first object; `install` returns true once they
    -- are in. A try that left a hook out is repeated 100 ms later; a mod loaded in a game already under way finds the
    -- class there: one more try a second after load.
    function C.watch(path, later, install)
        NotifyOnNewObject(path, function()
            local ok, hooked = pcall(install)
            if not (ok and hooked) then later(100, install) end
        end)
        later(1000, install)
    end

    -- The settings ---------------------------------------------------------------------------------------------------
    local function on(config, key) return type(config) ~= 'table' or config[key] ~= false end
    -- Palished's numbers (its server.lua S.settings), which kept Palatable's.
    function C.settings(config)
        return {
            beds = {enabled = on(config, 'bedSnap'), sweepSeconds = 5, distance = 150, confirmSweeps = 2, maxTries = 3},
            rescue = {enabled = on(config, 'stuckPals'), sweepSeconds = 5, stuckSeconds = 45, buriedSeconds = 10,
                moveTolerance = 100, cooldownSeconds = 120, maxPerWindow = 3, windowSeconds = 600, restSeconds = 3600,
                spawnRadius = 250, spreadRadius = 600, remoteDistance = 1500},
            bedCount = {enabled = on(config, 'bedCount')},
        }
    end

    -- The other mods -------------------------------------------------------------------------------------------------
    -- Whether the loader runs `name` from the same Mods folder (with its trailing separator): its enabled.txt, or a
    -- "<name> : 1" line in mods.txt.
    function C.beside(mods, name, open)
        open = open or io.open
        local f = open(mods .. name .. mods:sub(-1) .. 'enabled.txt', 'rb')
        if f then f:close() return true end
        local list = open(mods .. 'mods.txt', 'rb')
        if not list then return false end
        local text = list:read('a') or ''
        list:close()
        for line in text:gmatch('[^\r\n]+') do
            if not line:match('^%s*;') and line:match('^%s*' .. name .. '%s*:%s*1%s*$') then return true end
        end
        return false
    end
    -- What each mod calls a feature in its config.lua: Palished a switch, Palatable a table with `enabled`.
    local KEYS = {
        beds = {Palished = 'bedSnap', Palatable = 'bedSnap'},
        rescue = {Palished = 'stuckPals', Palatable = 'rescue'},
        bedCount = {Palished = 'bedCount'},
    }
    -- Where Palished's code starts each feature: the file and the module name it starts there.
    local STARTS = {
        beds = {file = 'server.lua', module = 'server_beds'},
        rescue = {file = 'server.lua', module = 'server_rescue'},
        bedCount = {file = 'main.lua', module = 'bed_count'},
    }
    -- Whether Palished's Scripts still start `feature`: its module named in quotes on a line that is not a comment. A
    -- file that cannot be read counts as starting it (never two mods on one Pal).
    function C.starts(mods, feature, open)
        local at = STARTS[feature]
        local sep = mods:sub(-1)
        local f = (open or io.open)(mods .. 'Palished' .. sep .. 'Scripts' .. sep .. at.file, 'rb')
        if not f then return true end
        local text = f:read('a') or ''
        f:close()
        for line in text:gmatch('[^\r\n]+') do
            if not line:match('^%s*%-%-') and (line:find('"' .. at.module .. '"', 1, true)
                or line:find("'" .. at.module .. "'", 1, true)) then
                return true
            end
        end
        return false
    end
    -- Whether `name`, enabled beside, runs `feature` itself. Its config.lua read as data (an empty environment); a file
    -- that cannot be read, or a line it lacks, counts as on, as both mods' defaults are.
    function C.runs(mods, name, feature, open, load)
        local key = KEYS[feature][name]
        if not key or not C.beside(mods, name, open) then return false end
        if name == 'Palished' and not C.starts(mods, feature, open) then return false end
        load = load or loadfile
        local chunk = load(mods .. name .. mods:sub(-1) .. 'config.lua', 't', {})
        if not chunk then return true end
        local ok, config = pcall(chunk)
        if not ok or type(config) ~= 'table' then return true end
        local value = config[key]
        if name == 'Palatable' then return type(value) ~= 'table' or value.enabled ~= false end
        return value ~= false
    end
    -- The mod that runs `feature` instead of GG, or nil. Palished first: it leaves the beds and the rescue to Palatable
    -- itself, so either way one of them runs it.
    function C.owner(mods, feature, open, load)
        for _, name in ipairs({'Palished', 'Palatable'}) do
            if C.runs(mods, name, feature, open, load) then return name end
        end
    end

    -- Start ----------------------------------------------------------------------------------------------------------
    local LABELS = {beds = 'Pal beds', rescue = 'Pal rescue', bedCount = 'bed count'}
    local FILES = {beds = 'src/pal_beds.lua', rescue = 'src/pal_rescue.lua', bedCount = 'src/bed_count.lua'}
    -- Decides who runs each feature, then starts GG's own a second later on the game thread; one log line says it all.
    -- Returns the decisions: feature -> 'on', 'off' (config.lua) or the other mod's name.
    function C.start(config, root, open, load)
        local cfg = C.settings(config)
        local mods = root and root:match('^(.*[/\\])[^/\\]+[/\\]?$')
        local who = {}
        for _, feature in ipairs({'beds', 'rescue', 'bedCount'}) do
            if not cfg[feature].enabled then
                who[feature] = 'off'
            else
                local other = mods and C.owner(mods, feature, open, load)
                who[feature] = other or 'on'
                if other then cfg[feature].enabled = false end
            end
        end
        local forgetters = {}
        if type(RegisterLoadMapPreHook) == 'function' then
            pcall(RegisterLoadMapPreHook, function()
                for _, fn in ipairs(forgetters) do E.guard('base care forget', fn) end
            end)
        end
        local M = setmetatable({
            settings = cfg, find = C.find, allLive = C.allLive, now = os.time, later = C.later, watch = C.watch,
            every = function(ms, fn) return LoopInGameThreadWithDelay(math.floor(ms), function() E.guard('base care', fn) end) end,
            onMapLoad = function(fn) forgetters[#forgetters + 1] = fn end,
        }, {__index = E})
        C.later(1000, function()
            local parts = {}
            for _, feature in ipairs({'beds', 'rescue', 'bedCount'}) do
                local label, state = LABELS[feature], who[feature]
                if state == 'on' then
                    local ok, err = pcall(function()
                        local module = dofile(root .. FILES[feature])(M)
                        if type(module) == 'table' and module.start then module.start() end
                    end)
                    parts[#parts + 1] = label .. (ok and ' on' or ' FAILED')
                    if not ok then log('Base care: ' .. label .. ' could not start: ' .. tostring(err)) end
                elseif state == 'off' then
                    parts[#parts + 1] = label .. ' off (config.lua)'
                else
                    parts[#parts + 1] = label .. ' left to ' .. state
                end
            end
            log('Base care: ' .. table.concat(parts, ', ') .. ' (the beds and the rescue act only where the world is hosted)')
        end)
        return who
    end

    return C
end
