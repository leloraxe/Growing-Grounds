-- Chest memory (src/chest_memory.lua): what each base chest remembers, where an item goes home, the file.
-- Run: lua tests/test_chest_memory.lua ./
local root = arg[1] or './'
local util = dofile(root .. 'src/util.lua')({valid = function() return true end, log = function() end})

-- A file system in memory
local files = {}
local function handle(path, mode)
    if mode == 'r' then
        if not files[path] then return nil end
        local text = files[path]
        return {lines = function() return text:gmatch('([^\n]*)\n') end, close = function() return true end}
    end
    local buffer = {}
    return {write = function(_, s) buffer[#buffer + 1] = s; return true end,
        close = function() files[path] = table.concat(buffer); return true end}
end
local fs = {open = handle, rename = function(a, b) if not files[a] then return false end files[b], files[a] = files[a], nil; return true end,
    remove = function(p) files[p] = nil; return true end}

local M = dofile(root .. 'src/chest_memory.lua')({util = util, root = 'ROOT/'})
assert(M.FILE == 'ROOT/chest-memory.txt')

-- 1. Learning and forgetting ---------------------------------------------------------------------------------------------
M.learn('A', {'Wood', 'Stone'}, 'base1')
M.learn('B', {'Stone', 'Fiber'}, 'base1')
M.learn('A', {}, 'base1')              -- A emptied into a build: it still remembers
assert(M.remembers('A', 'Wood') and M.remembers('A', 'Stone'), 'used up is not forgotten')
assert(table.concat(M.items('A'), ',') == 'Wood,Stone', 'oldest first')
assert(M.forget('A', 'Wood') == true and not M.remembers('A', 'Wood'), 'taken out by hand: forgotten')
assert(M.forget('A', 'Wood') == false, 'forgetting twice changes nothing')
assert(not M.remembers('C', 'Wood'), 'a chest never seen remembers nothing')
-- a filter changed in the game: what the new filter shuts out is forgotten, held or not; the first read only notes it
local function only(...) local set = {}; for _, v in ipairs({...}) do set[v] = true end; return function(item) return set[item] == true end end
local function all() return true end
M.learn('F', {'Coal', 'Sulfur', 'Wool'}, 'base1')
assert(M.filterSeen('F', '0::', only('Coal')) == 0 and M.remembers('F', 'Sulfur'), 'first read: noted, nothing forgotten')
assert(M.filterSeen('F', '0::', only('Coal')) == 0 and M.remembers('F', 'Sulfur'), 'same filter: kept')
assert(M.filterSeen('F', '1::Coal', only('Coal')) == 2, 'filter changed: Sulfur and Wool forgotten, held or not')
assert(M.remembers('F', 'Coal') and not M.remembers('F', 'Wool') and not M.remembers('F', 'Sulfur'), 'what it lets in stays')
assert(M.filterSeen('Q', '0::', all) == 0, 'a chest never seen: nothing')
M.forget('F', 'Coal')
-- a filter loosened keeps the rest; one tightened forgets what it shuts out; an item that cannot be told is kept
M.learn('L', {'Coal', 'Wood'}, 'base1')
M.filterSeen('L', '1::Coal', only('Coal'))
assert(M.filterSeen('L', '0::', all) == 0 and M.remembers('L', 'Coal') and M.remembers('L', 'Wood'), 'loosened: kept')
assert(M.filterSeen('L', '0:Wood:', function(item) if item == 'Wood' then return nil end return item ~= 'Coal' end) == 1
    and not M.remembers('L', 'Coal') and M.remembers('L', 'Wood'), 'shut out: forgotten; not told: kept')
assert(M.filterSeen('L', '1::Ore', only('Ore')) == 1 and not M.remembers('L', 'Wood'), 'shut out again: forgotten')
-- a name with a space, comma or tab is never learned, said once; the others of the chest are
local said = {}
local odd = dofile(root .. 'src/chest_memory.lua')({util = util, root = 'ROOT/', log = function(m) said[#said + 1] = m end})
odd.learn('C', {'Wood', 'Odd Name', 'a,b', 'tab\tname'}, 'base1'); odd.learn('C', {'Odd Name'}, 'base1')
assert(odd.remembers('C', 'Wood') and not odd.remembers('C', 'Odd Name') and not odd.remembers('C', 'a,b')
    and not odd.remembers('C', 'tab\tname'), 'odd names are not learned')
assert(#said == 3, 'each odd name said once: ' .. #said)
assert(odd.save(fs) and files['ROOT/chest-memory.txt']:find('\nchest C base1 Wood\n'), files['ROOT/chest-memory.txt'])
odd.forget('C', 'Wood'); odd.save(fs)
print('PASS: a chest remembers what it held, used up or not; taken out by hand, or its filter changed, it forgets')

-- 2. Where an item goes home -------------------------------------------------------------------------------------------
local function chest(id, t) t = t or {}; t.id = id; if t.room == nil then t.room = true end; return t end
assert(M.home('Wood', {chest('A'), chest('B')}) == nil, 'nobody remembers Wood: the game places it')
assert(M.home('Fiber', {chest('A'), chest('B')}) == 'B')
assert(M.home('Stone', {chest('A'), chest('B')}) == 'B', 'two homes, none holds it now: the newest')
assert(M.home('Stone', {chest('A', {holds = true}), chest('B')}) == 'A', 'one that holds some now first')
assert(M.home('Stone', {chest('A'), chest('B', {room = false})}) == 'A', 'a full chest is passed over')
assert(M.home('Stone', {chest('A', {accepts = false}), chest('B', {accepts = false})}) == nil, 'the chest\'s filter wins')
assert(M.home('Stone', {chest('A')}) == 'A', 'only chests of this base are candidates')
print('PASS: an item goes to a chest that remembers it, lets it in and has room; one holding some first, else the newest')

-- 3. A chest gone --------------------------------------------------------------------------------------------------------
M.learn('Z', {'Coal'}, 'base1')
M.learn('W', {'Wood'}, 'base9')        -- another world's base (solo): never swept here
local here = {base1 = true}
for _ = 1, M.GONE_SCANS - 1 do M.sweep({A = true, B = true}, here) end
assert(M.remembers('Z', 'Coal'), 'missing twice: kept (a world still loading)')
M.sweep({A = true, B = true, Z = true}, here)
for _ = 1, M.GONE_SCANS - 1 do M.sweep({A = true, B = true}, here) end
assert(M.remembers('Z', 'Coal'), 'seen again: the count starts over')
M.sweep({A = true, B = true}, here)
assert(not M.remembers('Z', 'Coal'), 'missing three scans in a row: dropped')
for _ = 1, 5 do M.sweep({A = true, B = true}, here) end
assert(M.remembers('W', 'Wood'), 'a chest of a base not in this world is kept')
M.forget('W', 'Wood')
print('PASS: a chest missing from three full scans of its base\'s world is dropped; another world\'s is kept')

-- 4. The file ------------------------------------------------------------------------------------------------------------
assert(M.dirty())
assert(M.save(fs) == true and not M.dirty())
local text = files['ROOT/chest-memory.txt']
assert(text:find('^; Growing Grounds'), 'a header line')
assert(text:find('\nchest A base1 Stone\nchest B base1 Stone,Fiber\n'), text)
assert(M.save(fs) == true, 'nothing changed: nothing written')
M.forget('A', 'Stone')
assert(M.save(fs) and not files['ROOT/chest-memory.txt']:find('chest A'), 'a chest that forgot everything leaves the file')
local again = dofile(root .. 'src/chest_memory.lua')({util = util, root = 'ROOT/'})
assert(again.load(fs) == 1 and again.remembers('B', 'Fiber') and table.concat(again.items('B'), ',') == 'Stone,Fiber')
assert(not again.dirty(), 'a load is not a change')
assert(again.filterSeen('B', '0::', all) == 0 and again.filterSeen('B', '0::', all) == 0, 'no filter in the file: noted')
again.learn('C', {'Coal'}, 'base1')
assert(again.home('Stone', {chest('B'), chest('C')}) == 'B')
files['ROOT/chest-memory.txt'] = nil
assert(again.load(fs) == 0 and again.count() == 0, 'no file: nothing remembered')
-- the filter as last read is kept, so a change made while the game was off still counts
M.learn('B', {}, 'base1'); M.filterSeen('B', '0:Food:', all)
assert(M.save(fs) and files['ROOT/chest-memory.txt']:find('\nfilter B 0:Food:\n'), files['ROOT/chest-memory.txt'])
local third = dofile(root .. 'src/chest_memory.lua')({util = util, root = 'ROOT/'})
third.load(fs)
assert(third.filterSeen('B', '1::Coal', only('Coal')) == 2 and third.count() == 1, 'changed while away: forgotten')
print('PASS: the memory is kept in chest-memory.txt with each chest\'s base and filter, read back in the same order; no file, no memory')
