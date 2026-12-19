-- Working Pals at a base: the game's limit of 50 raised to 100 (a Nexus request, 19 Dec 2026: "double the number of
-- working pals at the base").
--
-- The limit is one number the game keeps on its option subsystem, OptionWorldStaticSettings.BaseCampWorkerMaxNum.Max:
--  * the World Settings menu asks for those static settings when it fills its rows (GetOptionWorldStaticSettings in
--    WBP_Title_WorldSettings), so the game's own "working Pals" slider ends where that number says;
--  * a base's capacity counts min(the world's setting, that number): above the level table's 30 it is
--    ceil(min(setting, Max) x level / last level) (client 1.0.5, GetWorkerCapacityNum; ../SERVEUR.md, "Pals par base").
-- So one write lengthens the slider and lets a base hold what the slider says. The world's own setting is not touched: a
-- world keeps the number its host chose, the game's default included, and GG adds no row and no setting of its own.
--
-- On every machine GG runs on: the host or the dedicated server counts the places, a guest draws them. A limit
-- already at 100 or more (another mod's) is left as it is.
return function(E)
    local L = {LIMIT = 100}
    local subsystem
    local function range()
        if not E.valid(subsystem) then subsystem = FindFirstOf('PalOptionSubsystem') end
        if not E.valid(subsystem) then return end
        return subsystem.OptionWorldStaticSettings.BaseCampWorkerMaxNum
    end
    -- True once the game's limit is L.LIMIT or more; false while the option subsystem is not there yet. Called at load and
    -- by every refresh: once done it is one read, and a limit the game put back would be raised again and said again.
    function L.apply()
        local r = range()
        if not r then return false end
        local max = E.util.int(r.Max)
        assert(max, 'The game\'s working Pal limit cannot be read')
        if max >= L.LIMIT then return true end
        r.Max = L.LIMIT
        assert(E.util.int(range().Max) == L.LIMIT, 'The working Pal limit did not keep the new value')
        E.log(string.format('working Pals at a base: the game\'s limit of %d is now %d (World Settings slider and base capacity)',
            max, L.LIMIT))
        return true
    end
    return L
end
