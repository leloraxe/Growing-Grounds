-- Chest memory, "smart chests" (PK, 16 Dec 2026: "lets say i run out of said ressources in this chest, well the chest
-- remembers what it used to have. so if i quick sort from my inventory, in my base, automatically the ressources goes to
-- said chest ... its like a hot cache remembering what was there before it got emptied into a build or a workbench or the
-- research lab or more. Then again, manual removal for the smart thing is = to no more in the smart cache"; one switch,
-- on: "One switch, on").
-- A base chest remembers every kind of item it has held. When a player quick-sorts the inventory into the base, each
-- remembered item goes back to its chest; the game places the rest as it always does. A chest forgets an item when a
-- player takes it all out by hand, or when the chest's own filter (the game's) no longer lets it in. What builds,
-- workbenches, the research lab and Pals use up is never forgotten. Rules of the world: they act where the world is hosted
-- (solo, a co-op host, a dedicated server), switched by config.lua chestMemory (Mod Settings, Chests, host row).
-- The memory is kept in chest-memory.txt beside the mod, never in the save: removing the mod leaves nothing behind.
-- This part holds the memory and its rules, without the engine; the game's side is wired in by the server.
return function(E)
    local util = E.util
    local M = {}
    M.FILE = (E.root or '') .. 'chest-memory.txt'
    M.GONE_SCANS = 3 -- a chest missing from this many full scans in a row is gone (destroyed): its memory is dropped
    local chests = {}  -- chest id -> {base, items = {[item id] = order}, filter (as last read), missing (full scans)}
    local order = 0    -- when an item was first remembered, across chests: the newest home wins a tie
    local dirty = false

    -- A chest of a base seen with these items in it: each one it did not yet remember is remembered now.
    function M.learn(id, items, base)
        local c = chests[id]
        if not c then c = {items = {}, missing = 0}; chests[id] = c end
        if base and c.base ~= base then c.base = base; dirty = true end
        c.missing = 0
        for _, item in ipairs(items) do
            if not c.items[item] then order = order + 1; c.items[item] = order; dirty = true end
        end
    end
    -- A player took the last of an item out by hand, or the chest's filter shuts it out: the chest forgets it.
    function M.forget(id, item)
        local c = chests[id]
        if c and c.items[item] then c.items[item] = nil; dirty = true; return true end
        return false
    end
    -- The chest's filter as read now (any text that changes with it) and the items in it now: a filter changed since the
    -- last read makes the chest forget what it no longer holds (PK: when "the chest change its filters from the actual
    -- game"). The first read only notes it. Returns how many items were forgotten.
    function M.filterSeen(id, filter, present)
        local c = chests[id]
        if not c or c.filter == filter then return 0 end
        local gone = 0
        if c.filter ~= nil then
            for item in pairs(c.items) do
                if not present[item] then c.items[item] = nil; gone = gone + 1 end
            end
        end
        c.filter = filter; dirty = true
        return gone
    end
    function M.remembers(id, item)
        local c = chests[id]
        return c ~= nil and c.items[item] ~= nil
    end
    -- The items a chest remembers, oldest first.
    function M.items(id)
        local c, list = chests[id], {}
        if not c then return list end
        for item in pairs(c.items) do list[#list + 1] = item end
        table.sort(list, function(a, b) return c.items[a] < c.items[b] end)
        return list
    end
    -- Where an item goes home: among the base's chests {id, holds (has some now), room (can take some), accepts (its
    -- filter lets it in)}, one that remembers the item, lets it in and has room; one that holds some now first (the stack
    -- grows where it is), else the newest home. nil: no chest remembers it, the game places it.
    function M.home(item, candidates)
        local best, bestOrder, bestHolds
        for _, c in ipairs(candidates) do
            local m = chests[c.id]
            local at = m and m.items[item]
            if at and c.accepts ~= false and c.room then
                local holds = c.holds == true
                if not best or (holds and not bestHolds) or (holds == bestHolds and at > bestOrder) then
                    best, bestOrder, bestHolds = c.id, at, holds
                end
            end
        end
        return best
    end
    -- After a full scan of the world's base chests (seen: chest id -> true; bases: base id -> true, the bases of this world):
    -- a chest of one of these bases missing GONE_SCANS times in a row is gone. A chest of another base (another world in
    -- solo, a base not loaded) is kept as it is.
    function M.sweep(seen, bases)
        for id, c in pairs(chests) do
            if seen[id] then c.missing = 0
            elseif c.base and bases[c.base] then
                c.missing = c.missing + 1
                if c.missing >= M.GONE_SCANS then chests[id] = nil; dirty = true end
            end
        end
    end
    function M.count()
        local n = 0
        for _ in pairs(chests) do n = n + 1 end
        return n
    end

    -- The file: a line a chest, "chest <id> <base id> <item>,<item>,...", oldest item first, chests in the order of their
    -- first item; then "filter <id> <filter as last read>" for a chest whose filter was read.
    function M.load(fs)
        chests, order, dirty = {}, 0, false
        local file = util.openState(fs, M.FILE)
        if not file then return 0 end
        local lines, filters = {}, {}
        for line in file:lines() do
            local id, base, list = line:match('^chest (%S+) (%S+) (%S+)$')
            if id then lines[#lines + 1] = {id = id, base = base, list = list} end
            local fid, filter = line:match('^filter (%S+) (%S+)$')
            if fid then filters[fid] = filter end
        end
        file:close()
        for _, l in ipairs(lines) do
            local items = {}
            for item in l.list:gmatch('[^,]+') do items[#items + 1] = item end
            M.learn(l.id, items, l.base)
            chests[l.id].filter = filters[l.id]
        end
        dirty = false
        return #lines
    end
    function M.save(fs)
        if not dirty then return true end
        local ids = {}
        for id, c in pairs(chests) do
            if next(c.items) then
                local first = math.huge
                for _, at in pairs(c.items) do if at < first then first = at end end
                ids[#ids + 1] = {id = id, first = first}
            end
        end
        table.sort(ids, function(a, b) return a.first < b.first end)
        local lines = {'; Growing Grounds: what each base chest remembers holding (smart chests). Keep while the mod runs; '
            .. 'delete it to make every chest forget.'}
        for _, x in ipairs(ids) do
            lines[#lines + 1] = 'chest ' .. x.id .. ' ' .. (chests[x.id].base or '-') .. ' ' .. table.concat(M.items(x.id), ',')
        end
        for _, x in ipairs(ids) do
            local f = chests[x.id].filter
            if f and f ~= '' and not f:find('%s') then lines[#lines + 1] = 'filter ' .. x.id .. ' ' .. f end
        end
        if not util.writeState(fs, M.FILE, lines) then return false end
        dirty = false
        return true
    end
    function M.dirty() return dirty end
    return M
end
