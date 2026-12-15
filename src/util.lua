-- Small pure helpers every module used to write again: kept once here (E.util), built in Scripts/main.lua.
-- E is read at call time (E.objects, E.log), so a replaced E.objects or E.log is still the one used.
return function(E)
    local U = {}
    -- fn's value, or nil when it raises: a dead object reads as nothing.
    function U.read(fn)
        local ok, value = pcall(fn)
        if ok then return value end
    end
    -- A base or guild id as its text key (the parts are signed, so keys can start with a minus).
    function U.guid(g) return table.concat({g.A, g.B, g.C, g.D}, ':') end
    function U.find(path) return E.objects.find(path) end
    -- A whole number, or nil: floats that are whole count, strings and nil do not.
    function U.int(v) return type(v) == 'number' and math.tointeger(v) or nil end
    -- A 32-bit part as unsigned (negative parts read as 32 bits), and back.
    function U.u32(v)
        v = math.tointeger(v)
        return v and (v & 0xFFFFFFFF)
    end
    function U.signed(v)
        v = v & 0xFFFFFFFF
        return v >= 0x80000000 and v - 0x100000000 or v
    end
    -- A maker: each call gives a log-once function with its own table, so one module's message never silences another's.
    -- once(key, message); once(message) when the message is its own key.
    function U.newOnce()
        local said = {}
        return function(key, message)
            if not said[key] then said[key] = true; E.log(message or key) end
        end
    end

    -- First sight of a Palbox (main.lua's 1 s loop): one costly step a pass, shared by the dock sphere, the glyph and the
    -- colour passes. A step is a dock dress that loads its look, a glyph's import and spawn, or one colour map's import.
    -- B.pass() opens a pass; B.take(what, id) says whether the step may run now; B.close() ends the pass. A step refused
    -- waits its turn: the one refused first goes first in a later pass, so a step that keeps failing (a look that will not
    -- load) never holds the others back. A step not asked for in a pass is dropped, the turn or not (that Palbox is done,
    -- set up for free by another's load, or gone): the three passes ask every second for each Palbox not set up, so a step
    -- still needed keeps its place, and one no longer needed never takes a turn (a whole second without a step).
    -- With E.perf (perf.txt in the mod folder): 'perf first sight start' at the step, 'perf first sight done (what, palbox
    -- id)' at the pass's end (no id: the step is no Palbox's, the docking effect's load).
    function U.budget()
        local B, left, waiting, seq, turn, asked, mark, said = {}, 0, {}, 0, nil, {}, nil, nil
        function B.pass()
            left, asked, mark, said, turn = 1, {}, nil, nil, nil
            local first
            for key, n in pairs(waiting) do
                if not first or n < first then first, turn = n, key end
            end
        end
        function B.take(what, id)
            local key = what .. ' ' .. tostring(id)
            asked[key] = true
            if left < 1 or (turn and key ~= turn) then
                if not waiting[key] then seq = seq + 1; waiting[key] = seq end
                return false
            end
            left, waiting[key] = 0, nil
            if E.perf then mark, said = E.perf.start('first sight'), what .. (id and (', palbox ' .. tostring(id):match('([^.]*)$')) or '') end
            return true
        end
        function B.close()
            for key in pairs(waiting) do
                if not asked[key] then waiting[key] = nil end
            end
            if mark then E.perf.done('first sight', mark, said) end
            mark = nil
        end
        return B
    end

    -- State files: the new text goes to path..'.tmp', the old file is kept as path..'.bak' until the new one is in place.
    -- fs is {open, rename, remove}; nil is the real one (tests pass their own).
    local real = {open = io.open, rename = os.rename, remove = os.remove}
    -- The file's open handle for reading, else the .bak's (a write cut short leaves one of the two).
    function U.openState(fs, path)
        fs = fs or real
        return fs.open(path, 'r') or fs.open(path .. '.bak', 'r')
    end
    -- true when the lines are in place; false when nothing could be kept (the old file stays or is put back).
    function U.writeState(fs, path, lines)
        fs = fs or real
        local temp, backup = path .. '.tmp', path .. '.bak'
        local file = fs.open(temp, 'w')
        if not file then return false end
        local ok = file:write(table.concat(lines, '\n') .. '\n')
        local closed = file:close()
        if not (ok and closed) then return false end
        local old = fs.open(path, 'r')
        if old then old:close(); fs.remove(backup); if not fs.rename(path, backup) then return false end end
        if not fs.rename(temp, path) then
            if old then fs.rename(backup, path) end
            return false
        end
        fs.remove(backup)
        return true
    end
    return U
end
