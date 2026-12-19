-- Working Pals at a base: the game's limit of 50 raised to 150 (a Nexus request, 19 Dec 2026: "double the number of
-- working pals at the base"; PK then asked for 150).
--
-- The limit is one number the game keeps on its option subsystem, OptionWorldStaticSettings.BaseCampWorkerMaxNum.Max:
--  * the World Settings menu asks for those static settings for its rows (GetOptionWorldStaticSettings in
--    WBP_Title_WorldSettings), so the game's own "working Pals" slider ends where that number says;
--  * a base's capacity counts min(the world's setting, that number): above the level table's 30 it is
--    ceil(min(setting, Max) x level / last level) (client 1.0.5, GetWorkerCapacityNum; ../SERVEUR.md, "Pals par base").
-- The world's own setting is not touched: a world keeps the number its host chose, the game's default included, and GG
-- adds no row and no setting of its own.
--
-- The game makes a new option subsystem for each map it loads, from its Blueprint class's default object, where the 50
-- is kept (seen in game, 19 Dec 2026: the title's subsystem raised, the next one was at 50 again). So the number is
-- written on the subsystem the moment the game makes it, before a screen reads it, and on that class default, so every
-- later subsystem starts at 150. The refresh looks again, for a subsystem made before GG could be told of it.
--
-- On every machine GG runs on: the host or the dedicated server counts the places, a guest draws them. A limit
-- already at 150 or more (another mod's) is left as it is.
return function(E)
    local L = {LIMIT = 150}
    -- One object's limit raised: the limit it had, or nil when it was already at L.LIMIT or more.
    local function lift(object)
        local range = object.OptionWorldStaticSettings.BaseCampWorkerMaxNum
        local max = E.util.int(range.Max)
        assert(max, 'The game\'s working Pal limit cannot be read')
        if max >= L.LIMIT then return end
        range.Max = L.LIMIT
        assert(E.util.int(object.OptionWorldStaticSettings.BaseCampWorkerMaxNum.Max) == L.LIMIT,
            'The working Pal limit did not keep the new value')
        return max
    end
    -- An option subsystem the game has made, and the class default its next one is made from. False for anything else
    -- (a class default object is only ever reached through its subsystem: the native one holds no limit at all).
    function L.raise(object)
        if not E.valid(object) or object:HasAnyFlags(0x30) then return false end
        local was = lift(object)
        local default = object:GetClass():GetCDO()
        local wasDefault = E.valid(default) and lift(default) or nil
        if was or wasDefault then
            E.log(string.format('working Pals at a base: the game\'s limit of %d is now %d (World Settings slider and base capacity)',
                was or wasDefault, L.LIMIT))
        end
        return true
    end
    -- Every option subsystem alive (src/objects.lua keeps the set): at load and by each refresh. True once one is seen.
    function L.apply()
        local seen = false
        for _, object in ipairs(E.objects.all('PalOptionSubsystem')) do seen = L.raise(object) or seen end
        return seen
    end
    return L
end
