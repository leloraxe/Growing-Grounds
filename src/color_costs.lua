-- Colour costs raised, finished colours kept (PK, 2026-12-13: "increase the workload from the color from 10m to 20m",
-- then "double all"). The game does not keep a research's cost in the save: at each load a guild's lab entry takes its
-- RequiredWorkAmount from the table again (server copy, 13 Dec 15:59: Red finished at 10000000 read 10000000/20000000 and
-- Blue 3000000/6000000 after the new table, record Y=0: both unfinished). So a colour a guild finished under the 0.2.6 costs
-- would come back half done.
--  * Once per guild, on the machine that owns the bases, the first time its lab lists GG's colour entries: each colour whose
--    work reached its 0.2.6 cost (OLD) and is under its cost now was finished then, since a research never passes its cost;
--    its WorkAmount is set to the new cost. Writing WorkAmount this way was seen to survive a save and a restart on a
--    server copy (12 Dec, .local/colors-install-20261212/RESULT.txt). A colour in progress keeps its work and goes on to the
--    new cost (its materials were paid at the start).
--  * The guilds done are kept in color-costs.txt beside config.lua (`guild <id> 2`), never in the save, so a colour
--    researched under the new costs is never touched again, even past an old cost.
--  * A guild whose lab lists no colour entry (rows not in, or the world's colour research Off) is left for a later pass.
return function(E)
    local M = {}
    local util = E.util
    local read = util.read
    local STATE = (E.root or '') .. 'color-costs.txt'
    local VERSION = 2   -- the cost table these guilds were brought to (1 is 0.2.6's)
    -- The 0.2.6 cost of each colour, by name (git show v0.2.6-beta:src/colors.lua).
    M.OLD = {Red = 10000000, Orange = 10000000, Amber = 3000000, Yellow = 10000000, Lime = 3000000, Green = 3000000,
        Mint = 3000000, Sky = 300000, Ice = 300000, Blue = 3000000, Indigo = 3000000, Violet = 10000000, Purple = 10000000,
        Magenta = 10000000, Pink = 10000000, White = 3000000, Prism = 5000000}
    local done, loaded = {}, false

    local function load()
        if loaded then return end
        loaded = true
        local file = util.openState(E.fs, STATE)
        if not file then return end
        for line in file:lines() do
            local id, v = line:match('^guild ([%-%d:]+) (%d+)$')
            if id and tonumber(v) >= VERSION then done[id] = true end
        end
        file:close()
    end
    local function save()
        local lines = {'; Growing Grounds: guilds whose colour researches were brought to the new costs. Keep while the mod runs.'}
        local ids = {}
        for id in pairs(done) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do lines[#lines + 1] = 'guild ' .. id .. ' ' .. VERSION end
        return util.writeState(E.fs, STATE, lines)
    end

    -- One guild's lab: nil when it lists no colour entry; else the names it finished again.
    local function bring(guild)
        local lab = read(function() return guild.Lab end)
        if not E.valid(lab) then return end
        local seen, kept = false, {}
        lab.ResearchRepInfoArray.Items:ForEach(function(_, item)
            local e = item:get()
            local id = e.ResearchId:ToString()
            if id:sub(1, 9) == 'GG_Color_' then
                seen = true
                local name = id:sub(10)
                local old, work, cost = M.OLD[name], e.WorkAmount, e.RequiredWorkAmount
                if old and type(work) == 'number' and type(cost) == 'number' and cost > old and work >= old and work < cost then
                    e.WorkAmount = cost
                    kept[#kept + 1] = name
                end
            end
        end)
        if seen then return kept end
    end

    -- guilds: guild id -> guild object, as C.serve reads them on the machine that owns the bases.
    function M.pass(guilds)
        load()
        for id, guild in pairs(guilds or {}) do
            if not done[id] then
                local ok, kept = pcall(bring, guild)
                if not ok then
                    E.log('base colours: guild ' .. id .. ': colour costs not checked: ' .. tostring(kept))
                    done[id] = true   -- not tried again until a restart: a failing read must not run every 5 s
                elseif kept then
                    done[id] = true
                    if #kept > 0 then
                        E.log('base colours: guild ' .. id .. ': ' .. table.concat(kept, ', ') .. ' finished under the old costs, kept finished')
                    end
                    if not save() then E.log('base colours: color-costs.txt could not be written; guild ' .. id .. ' is checked again at the next start') end
                end
            end
        end
    end
    return M
end
