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
