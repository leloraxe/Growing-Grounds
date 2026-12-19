-- The game's working Pal limit raised to 150 (src/worker_limit.lua): the one number the World Settings slider and the
-- base capacity both read, written on each option subsystem and on the class default the next one is made from.
local root = assert(arg[1])
local logs = {}
local alive = {}
local E = {valid = function(o) return o and o:IsValid() end, log = function(m) logs[#logs + 1] = m end,
    objects = {all = function(name) assert(name == 'PalOptionSubsystem', 'the limit is on the option subsystems'); return alive end}}
E.util = dofile(root .. 'src/util.lua')(E)
-- An object holding the limit; `sticky = false` forgets a write. Its class default is `default` (or itself, for one).
local function holder(max, default, flags, sticky)
    local writes = 0
    local range = setmetatable({}, {
        __index = function(_, k) if k == 'Max' then return max elseif k == 'Min' then return 1 end end,
        __newindex = function(_, k, v) assert(k == 'Max', 'only the limit is written'); writes = writes + 1; if sticky ~= false then max = v end end})
    local o = {alive = true, OptionWorldStaticSettings = {BaseCampWorkerMaxNum = range}}
    function o:IsValid() return self.alive end
    function o:HasAnyFlags(mask) assert(mask == 0x30, 'class defaults and archetypes'); return (flags or 0) & mask ~= 0 end
    function o:GetClass() return {GetCDO = function() return default or o end} end
    return o, function() return max end, function() return writes end
end
local function fresh() logs, alive = {}, {}; return dofile(root .. 'src/worker_limit.lua')(E) end

-- A new subsystem and its class default both go from 50 to 150, said once; the next subsystem is born at 150 and nothing is written.
do
    local L = fresh()
    local default, defaultMax = holder(50, nil, 0x10)
    local first, firstMax = holder(50, default)
    assert(L.LIMIT == 150, 'three times the game\'s 50')
    assert(L.raise(first) == true and firstMax() == 150 and defaultMax() == 150, 'the subsystem and the class default are written')
    assert(#logs == 1 and logs[1]:find('limit of 50 is now 150', 1, true), 'said once, with both numbers')
    local second, secondMax, secondWrites = holder(defaultMax(), default)
    assert(L.raise(second) == true and secondMax() == 150 and secondWrites() == 0 and #logs == 1, 'the next one starts at 150: a read')
end
print('PASS: a new option subsystem and its class default go from 50 to 150, once')

-- The refresh: every subsystem alive; none yet is no error; done is a read.
do
    local L = fresh()
    assert(L.apply() == false and #logs == 0, 'no option subsystem yet: nothing written, nothing said')
    local default, defaultMax = holder(50, nil, 0x10)
    local a, aMax, aWrites = holder(50, default)
    local b, bMax = holder(50, default)
    alive = {a, b}
    assert(L.apply() == true and aMax() == 150 and bMax() == 150 and defaultMax() == 150 and #logs == 2)
    assert(L.apply() == true and aWrites() == 1 and #logs == 2, 'done: a read, not a second write')
    a.OptionWorldStaticSettings.BaseCampWorkerMaxNum.Max = 50
    assert(L.apply() == true and aMax() == 150 and #logs == 3, 'a limit the game put back is raised and said again')
end
print('PASS: the refresh raises every option subsystem alive, then only reads')

-- Not an option subsystem to write: a dead object, a class default or an archetype handed over directly.
do
    local L = fresh()
    local dead = holder(50); dead.alive = false
    local default, defaultMax = holder(50, nil, 0x10)
    local archetype, archetypeMax = holder(50, nil, 0x20)
    assert(L.raise(nil) == false and L.raise(dead) == false and L.raise(default) == false and L.raise(archetype) == false)
    assert(defaultMax() == 50 and archetypeMax() == 50 and #logs == 0, 'nothing written, nothing said')
    -- A subsystem whose class default cannot be reached is still raised itself.
    local gone = holder(50); gone.alive = false
    local lone, loneMax = holder(50, gone)
    assert(L.raise(lone) == true and loneMax() == 150 and #logs == 1)
end
print('PASS: a dead object, a class default or an archetype handed over is left alone')

-- Another mod's higher limit, or one already at 150, is left as it is.
do
    for _, already in ipairs({150, 200}) do
        local L = fresh()
        local default, defaultMax, defaultWrites = holder(already, nil, 0x10)
        local s, sMax, sWrites = holder(already, default)
        assert(L.raise(s) == true and sMax() == already and defaultMax() == already and sWrites() + defaultWrites() == 0 and #logs == 0,
            'left as it is: ' .. already)
    end
end
print('PASS: a limit already at 150 or more is left as it is')

-- A write the game does not keep, or a limit that is no whole number, is an error for the guard, never a silent success.
do
    local L = fresh()
    local ok, err = pcall(L.raise, (holder(50, nil, 0, false)))
    assert(not ok and tostring(err):find('did not keep', 1, true) and #logs == 0, 'a write that does not stick is said')
    ok, err = pcall(L.raise, (holder('fifty')))
    assert(not ok and tostring(err):find('cannot be read', 1, true))
    assert(not pcall(L.raise, (holder(50.5))), 'a limit that is no whole number is not written over')
end
print('PASS: a write that does not stick, or an unreadable limit, is an error and not a success')
