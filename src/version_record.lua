-- The server's Growing Grounds version, on each of its bases' Palbox (PK, 15 Dec 2026, on proposal 2: a line on the colour
-- card, "the server runs GG x, update to match"). A record of its own, which no older decoder reads (its Z is in none of their
-- lists, and the base record's decoder refuses it as it refuses the colour record): RelativeLocation {X = 10000 * major +
-- 100 * minor + patch, Y = the stage (0 none, 1 beta, 2 alpha), Z = wire.version.z}. Every number stays under 2^24.
-- The colour card (src/color_ui.lua) reads it when it opens: another version, or GG's records without this one (a server
-- before it), puts the line on the card's title for a few seconds.
return function(E)
    local V = {}
    local Z = E.preview.wire.version.z
    local STAGES = {'beta', 'alpha'}
    local util = E.util
    local read, int = util.read, util.int
    -- major, minor, patch, stage (0..#STAGES) of a version's text; nil for one that does not fit the record.
    function V.parse(text)
        if type(text) ~= 'string' then return end
        local a, b, c, suffix = text:match('^(%d+)%.(%d+)%.(%d+)(.*)$')
        a, b, c = tonumber(a), tonumber(b), tonumber(c)
        if not (a and b and c) or a > 999 or b > 99 or c > 99 then return end
        local stage = 0
        if suffix ~= '' then
            local word = suffix:match('^%-(%a+)$')
            for i, s in ipairs(STAGES) do if word == s then stage = i end end
            if stage == 0 then return end
        end
        return a, b, c, stage
    end
    -- The record for a version's text; nil when it does not fit.
    function V.record(text)
        local a, b, c, stage = V.parse(text)
        if not a then return end
        return {X = a * 10000 + b * 100 + c, Y = stage, Z = Z}
    end
    -- The version's text from a record's location; nil for any other location.
    function V.read(at)
        if type(at) ~= 'table' and type(at) ~= 'userdata' then return end
        local x, y, z = int(read(function() return at.X end)), int(read(function() return at.Y end)), int(read(function() return at.Z end))
        if z ~= Z or not x or not y or x < 0 or x >= 10000000 or y < 0 or y > #STAGES then return end
        local text = string.format('%d.%d.%d', x // 10000, x // 100 % 100, x % 100)
        return y > 0 and (text .. '-' .. STAGES[y]) or text
    end
    -- The same version written the same way (0.2.08 is 0.2.8); a text that does not parse is compared as it is.
    function V.same(a, b)
        local ra, rb = V.record(a), V.record(b)
        if ra and rb then return ra.X == rb.X and ra.Y == rb.Y end
        return a == b
    end

    -- Server, host or solo: every 5 s (main.lua's refresh, with its lists), each own base's Palbox wears this build's version.
    local board = E.preview.board(Z)
    V.boards = board.boards
    function V.serve(own, palboxes)
        own = own or E.preview.ownBases()
        if next(own) == nil and next(board.boards) == nil then return end   -- a client owns no base
        local want = V.record(E.version)
        if not want then return end
        palboxes = palboxes or E.preview.palboxes()
        local seen = {}
        for key in pairs(own) do
            local palbox = palboxes[key]
            if E.valid(palbox) and read(function() return palbox.bReplicates end) then
                seen[key] = true
                E.guard('version record', function() board.show(key, palbox, want) end)
            end
        end
        for key in pairs(board.boards) do if not seen[key] then board.hide(key) end end
    end
    -- The version the Palbox's server runs: its text when the record is there, false when it is not (a server older than
    -- this record: the card asks only where GG's colour record is, so the server runs GG). Read once per opening of the card.
    function V.serverOf(palbox)
        if not E.valid(palbox) then return end
        local component = read(function() return (E.preview.findRecord(palbox, Z)) end)
        if not E.valid(component) then return false end
        return V.read(read(function() return component.RelativeLocation end)) or false
    end
    return V
end
