-- The game's working Pal limit raised to 100 (src/worker_limit.lua): the one number the World Settings slider and the
-- base capacity both read, written once, read back, left alone when it is already as high.
local root = assert(arg[1])
local logs = {}
local E = {valid = function(o) return o and o:IsValid() end, log = function(m) logs[#logs + 1] = m end}
E.util = dofile(root .. 'src/util.lua')(E)
local finds, subsystem = 0, nil
local function make(max, sticky)
    local range = setmetatable({}, {
        __index = function(_, k) if k == 'Max' then return max elseif k == 'Min' then return 1 end end,
        __newindex = function(_, k, v) assert(k == 'Max', 'only the limit is written'); if sticky ~= false then max = v end end})
    local s = {alive = true, OptionWorldStaticSettings = {BaseCampWorkerMaxNum = range}}
    function s:IsValid() return self.alive end
    return s, function() return max end
end
FindFirstOf = function(name)
    assert(name == 'PalOptionSubsystem', 'the limit is on the option subsystem')
    finds = finds + 1
    return subsystem
end
local function fresh() logs, finds = {}, 0; return dofile(root .. 'src/worker_limit.lua')(E) end

-- No option subsystem yet: nothing written, nothing said, asked again next time.
do
    local L = fresh()
    subsystem = nil
    assert(L.apply() == false and L.apply() == false and finds == 2 and #logs == 0)
    local s = {alive = false}; function s:IsValid() return self.alive end
    subsystem = s
    assert(L.apply() == false and #logs == 0, 'an object not valid yet is no subsystem')
end
print('PASS: the working Pal limit waits for the option subsystem')

-- The game's 50 becomes 100: one write, one line, then a read and no new search.
do
    local L = fresh()
    local read
    subsystem, read = make(50)
    assert(L.LIMIT == 100, 'double the game\'s 50')
    assert(L.apply() == true and read() == 100, 'the limit is written')
    assert(#logs == 1 and logs[1]:find('limit of 50 is now 100', 1, true), 'said once, with both numbers')
    assert(L.apply() == true and L.apply() == true and #logs == 1 and read() == 100, 'done: a read, not a second write')
    assert(finds == 1, 'the subsystem is found once and kept while it is valid')
end
print('PASS: the game\'s limit of 50 becomes 100, once')

-- A limit put back by the game is raised again; a subsystem gone is looked up again.
do
    local L = fresh()
    local read
    subsystem, read = make(50)
    assert(L.apply() == true)
    subsystem.OptionWorldStaticSettings.BaseCampWorkerMaxNum.Max = 50
    assert(L.apply() == true and read() == 100 and #logs == 2, 'put back to 50: raised and said again')
    subsystem.alive = false
    subsystem, read = make(50)
    assert(L.apply() == true and read() == 100 and finds == 2, 'a new subsystem is found and raised')
end
print('PASS: a limit put back, or a new option subsystem, is raised again')

-- Another mod's higher limit, or one already at 100, is left alone.
do
    for _, already in ipairs({100, 150}) do
        local L = fresh()
        local read
        subsystem, read = make(already)
        assert(L.apply() == true and read() == already and #logs == 0, 'left as it is: ' .. already)
    end
end
print('PASS: a limit already at 100 or more is left as it is')

-- A write the game does not keep, or a limit that is no whole number, is an error for the guard, never a silent success.
do
    local L = fresh()
    subsystem = make(50, false)
    local ok, err = pcall(L.apply)
    assert(not ok and tostring(err):find('did not keep', 1, true) and #logs == 0, 'a write that does not stick is said')
    L = fresh()
    subsystem = make('fifty')
    ok, err = pcall(L.apply)
    assert(not ok and tostring(err):find('cannot be read', 1, true))
    L = fresh()
    subsystem = make(50.5)
    ok = pcall(L.apply)
    assert(not ok, 'a limit that is no whole number is not written over')
end
print('PASS: a write that does not stick, or an unreadable limit, is an error and not a success')
