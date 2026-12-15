-- Colour costs raised, finished colours kept (src/color_costs.lua), on fakes: a guild lab's FastArray of entries, files in a table.
local root = assert(arg[1], 'pass the mod root with trailing slash')
local logs, files = {}, {}
local fs = {
    open = function(path, mode)
        if mode == 'r' then
            if not files[path] then return end
            local text = files[path]
            return {lines = function() return text:gmatch('[^\n]+') end, close = function() return true end}
        end
        local parts = {}
        return {write = function(_, s) parts[#parts + 1] = s; return true end,
            close = function() files[path] = table.concat(parts); return true end}
    end,
    rename = function(a, b) if not files[a] then return false end files[b], files[a] = files[a], nil; return true end,
    remove = function(a) files[a] = nil; return true end,
}
local function valid(o) return o ~= nil and (type(o) ~= 'table' or o.alive ~= false) end
local function make()
    local E = {root = '/mod/', fs = fs, valid = valid, log = function(m) logs[#logs + 1] = m end}
    E.util = dofile(root .. 'src/util.lua')(E)
    return dofile(root .. 'src/color_costs.lua')(E)
end
local COST = {}   -- the new costs, from the shipped table
do
    local src = assert(io.open(root .. 'src/colors.lua')):read('a')
    for name, work in src:gmatch("name = '(%a+)'.-work = (%d+)") do COST[name] = tonumber(work) end
end
-- A guild lab as the game lists it: entries {ResearchId, WorkAmount, RequiredWorkAmount}; ForEach hands an item whose get()
-- is the entry itself, so a write to it is a write to the lab (as the server copy showed).
local function entry(id, work, cost) return {ResearchId = {ToString = function() return id end}, WorkAmount = work, RequiredWorkAmount = cost} end
local function guild(list)
    return {Lab = {ResearchRepInfoArray = {Items = {ForEach = function(_, fn)
        for i, e in ipairs(list) do fn(i, {get = function() return e end}) end
    end}}}}
end
local function has(text) for _, l in ipairs(logs) do if l:find(text, 1, true) then return true end end end

-- 1. The table: every colour has an old cost, and each new cost is twice it (PK: "double all").
local M = make()
local n = 0
for name, cost in pairs(COST) do
    n = n + 1
    assert(M.OLD[name] and cost == 2 * M.OLD[name], name .. ': twice its 0.2.6 cost')
end
assert(n == 17, 'the 17 colours read from colors.lua')

-- 2. The server copy's case: Red finished at 10M and Blue at 3M read half done under the new table; brought back to
--    finished, once. A colour in progress, one never started and the game's own research are left alone.
local red, blue = entry('GG_Color_Red', 10000000, COST.Red), entry('GG_Color_Blue', 3000000, COST.Blue)
local amber = entry('GG_Color_Amber', 1500000, COST.Amber)            -- in progress under the old cost
local pink = entry('GG_Color_Pink', 0, COST.Pink)                      -- never started
local game = entry('Handcraft1_6', 10000000, 20000000)                 -- not ours, whatever its numbers
local g1 = guild({game, red, amber, blue, pink})
M.pass({['1:2:3:4'] = g1})
assert(red.WorkAmount == COST.Red and blue.WorkAmount == COST.Blue, 'finished under the old costs: finished again')
assert(amber.WorkAmount == 1500000 and pink.WorkAmount == 0 and game.WorkAmount == 10000000, 'the rest untouched')
assert(has('guild 1:2:3:4: Red, Blue finished under the old costs, kept finished'), 'said once, by name')
assert(files['/mod/color-costs.txt']:find('\nguild 1:2:3:4 2\n', 1, true), 'the guild is kept as done')

-- 3. Once done, never again: Amber researched past its old cost under the new one stays in progress, also after a restart.
amber.WorkAmount = 3500000
M.pass({['1:2:3:4'] = g1})
assert(amber.WorkAmount == 3500000, 'a done guild is not touched again')
local M2 = make()   -- a restart: the file says the guild is done
M2.pass({['1:2:3:4'] = g1})
assert(amber.WorkAmount == 3500000, 'nor after a restart')

-- 4. A guild whose lab lists no colour (rows not in, or colour research Off): left for a later pass, not marked done.
local bare = guild({entry('Handcraft1_6', 5, 10)})
local before = files['/mod/color-costs.txt']
M2.pass({['9:9:9:9'] = bare})
assert(files['/mod/color-costs.txt'] == before, 'not written for a guild without colour entries')
local late = entry('GG_Color_Violet', 10000000, COST.Violet)
M2.pass({['9:9:9:9'] = guild({late})})
assert(late.WorkAmount == COST.Violet and files['/mod/color-costs.txt']:find('guild 9:9:9:9 2', 1, true), 'checked once its rows are in')

-- 5. A lab that cannot be read: said, no throw, not written; a guild without a lab is skipped quietly.
logs = {}
local broken = {Lab = {ResearchRepInfoArray = {Items = {ForEach = function() error('stale') end}}}}
M2.pass({['5:5:5:5'] = broken, ['6:6:6:6'] = {Lab = nil}})
assert(has('guild 5:5:5:5: colour researches not checked:'), 'a failing read is said')
assert(not files['/mod/color-costs.txt']:find('5:5:5:5', 1, true), 'and not kept as done in the file')

-- 6. A colour finished under the new costs is never lowered or raised: work equal to the cost is left as it is.
local M3 = make()
local done = entry('GG_Color_Green', COST.Green, COST.Green)
M3.pass({['7:7:7:7'] = guild({done})})
assert(done.WorkAmount == COST.Green, 'finished stays finished')
assert(files['/mod/color-costs.txt']:find('kept 7:7:7:7 Green', 1, true), 'and written down')

-- 7. Colour research Off, then On: a world saved without the rows lists the colours again at 0. The ones the guild finished
--    are finished again, said by name; one it never finished stays as it is. A pass while Off (no colour listed) forgets nothing.
logs = {}
local M4 = make()   -- a restart: the file names Red and Blue for 1:2:3:4
assert(files['/mod/color-costs.txt']:find('kept 1:2:3:4 Blue,Red', 1, true), 'Red and Blue were written down when seen finished')
M4.pass({['1:2:3:4'] = guild({entry('Handcraft1_6', 1, 2)})})
assert(files['/mod/color-costs.txt']:find('kept 1:2:3:4 Blue,Red', 1, true), 'a pass while Off forgets nothing')
local red2, blue2, amber2 = entry('GG_Color_Red', 0, COST.Red), entry('GG_Color_Blue', 0, COST.Blue), entry('GG_Color_Amber', 0, COST.Amber)
M4.pass({['1:2:3:4'] = guild({red2, blue2, amber2})})
assert(red2.WorkAmount == COST.Red and blue2.WorkAmount == COST.Blue, 'finished before: finished again')
assert(amber2.WorkAmount == 0, 'a colour never finished stays as it is')
assert(has('guild 1:2:3:4: Red, Blue finished before, finished again'), 'said by name')
assert(not has('finished under the old costs'), 'the cost raise is not done twice')
-- a colour finished during the run is written down at once
local white = entry('GG_Color_White', COST.White, COST.White)
M4.pass({['1:2:3:4'] = guild({red2, blue2, white})})
assert(files['/mod/color-costs.txt']:find('kept 1:2:3:4 Blue,Red,White', 1, true), 'White written down as it finishes')
-- a failing read is said once, then left until a restart
logs = {}
M4.pass({['5:5:5:5'] = broken}); M4.pass({['5:5:5:5'] = broken})
local said = 0
for _, l in ipairs(logs) do if l:find('5:5:5:5', 1, true) then said = said + 1 end end
assert(said == 1, 'said once; got ' .. said)
-- (14 Dec, perf audit) one walk of a guild's list per pass: the pass returns the list as it now stands, with each raised cost
-- written, for C.serve's masks. A guild without a colour returns an empty list; a broken one returns none.
do
    local M5 = make()
    local walks = 0
    local red, blue = entry('GG_Color_Red', 0, 1), entry('GG_Color_Blue', 1, 1)
    local g = guild({red, blue, entry('Tech_Other', 3, 5)})
    local items = g.Lab.ResearchRepInfoArray.Items
    local forEach = items.ForEach
    items.ForEach = function(self, fn) walks = walks + 1; return forEach(self, fn) end
    local lists = M5.pass({['7:7:7:7'] = g, ['8:8:8:8'] = guild({})})
    assert(walks == 1, 'one walk of the guild with colours in the pass: ' .. walks)
    assert(lists['7:7:7:7'] and #lists['7:7:7:7'] == 2, 'the colours only, in the game\'s order')
    assert(lists['7:7:7:7'][1].id == 'GG_Color_Red' and lists['7:7:7:7'][1].required == 1 and lists['7:7:7:7'][2].work == 1)
    assert(lists['8:8:8:8'] and #lists['8:8:8:8'] == 0, 'an empty lab: an empty list')
    assert(M5.pass({['9:9:9:9'] = broken})['9:9:9:9'] == nil, 'a broken read gives no list')
end
print('test_color_costs: ok')
