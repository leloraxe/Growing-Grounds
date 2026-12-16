-- Finished colours kept (PK, 2026-12-13). The game does not keep a research's cost, nor a research whose row is missing:
--  * Costs raised ("increase the workload from the color from 10m to 20m", then "double all"): at each load a guild's lab
--    entry takes its RequiredWorkAmount from the table again (server copy, 13 Dec 15:59: Red finished at 10000000 read
--    10000000/20000000 and Blue 3000000/6000000 after the new table: both unfinished). So once per guild, the first time its
--    lab lists GG's colours, each colour whose work reached its 0.2.6 cost (OLD) and is under its cost now was finished then
--    (a research never passes its cost): its WorkAmount is set to the new cost. A colour in progress keeps its work and goes
--    on to the new cost (its materials were paid at the start).
--  * Colour research Off, then On (Mod Settings tab, World Settings before 16 Dec): Off takes the rows out of the lab, and a world saved without a row
--    forgets that colour (server copy, 13 Dec 16:18: Red and Blue finished, a run Off, then On: both back to 0). So while the
--    lab lists the colours, the ones each guild finished are written down, and one listed again unfinished is finished again:
--    in the vanilla game a finished research never goes back, so Off then On is a pause, not a loss.
-- Writing WorkAmount this way survives a save and a restart (server copy, 12 Dec, .local/colors-install-20261212/RESULT.txt;
-- again 13 Dec 16:17). Only on the machine that owns the bases (C.serve hands the guilds of its own bases). The guilds done
-- and their finished colours are kept in color-costs.txt beside config.lua (`guild <id> 2`, `kept <id> Red,Blue`), never in
-- the save. A guild whose lab lists no colour (rows not in, or colour research Off) is left for a later pass.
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
    local done, kept, broken, loaded, warned = {}, {}, {}, false, false

    local function load()
        if loaded then return end
        loaded = true
        local file = util.openState(E.fs, STATE)
        if not file then return end
        for line in file:lines() do
            local id, v = line:match('^guild ([%-%d:]+) (%d+)$')
            if id and tonumber(v) >= VERSION then done[id] = true end
            local kid, names = line:match('^kept ([%-%d:]+) ([%a,]+)$')
            if kid then
                kept[kid] = kept[kid] or {}
                for name in names:gmatch('%a+') do kept[kid][name] = true end
            end
        end
        file:close()
    end
    local function sorted(set)
        local out = {}
        for k in pairs(set) do out[#out + 1] = k end
        table.sort(out)
        return out
    end
    local function save()
        local lines = {'; Growing Grounds: the colour researches each guild finished. Keep while the mod runs.'}
        for _, id in ipairs(sorted(done)) do lines[#lines + 1] = 'guild ' .. id .. ' ' .. VERSION end
        for _, id in ipairs(sorted(kept)) do
            local names = sorted(kept[id])
            if #names > 0 then lines[#lines + 1] = 'kept ' .. id .. ' ' .. table.concat(names, ',') end
        end
        return util.writeState(E.fs, STATE, lines)
    end

    -- One guild's lab: nil when it lists no colour; else the names raised to the new costs, the names finished again, and
    -- whether its list of finished colours grew.
    local function bring(id, guild)
        local lab = read(function() return guild.Lab end)
        if not E.valid(lab) then return end
        local seen, raised, back, grew = false, {}, {}, false
        local have, list = kept[id] or {}, {}
        lab.ResearchRepInfoArray.Items:ForEach(function(_, item)
            local e = item:get()
            local rid = e.ResearchId:ToString()
            if rid:sub(1, 9) == 'GG_Color_' then
                seen = true
                local name = rid:sub(10)
                local old, work, cost = M.OLD[name], e.WorkAmount, e.RequiredWorkAmount
                if type(work) == 'number' and type(cost) == 'number' and cost > 0 then
                    if work < cost and not done[id] and old and cost > old and work >= old then
                        e.WorkAmount = cost; work = cost; raised[#raised + 1] = name
                    elseif work < cost and have[name] then
                        e.WorkAmount = cost; work = cost; back[#back + 1] = name
                    end
                    if work >= cost and not have[name] then have[name] = true; grew = true end
                end
                list[#list + 1] = {id = rid, work = e.WorkAmount, required = e.RequiredWorkAmount}   -- as the game holds it now
            end
        end)
        if not seen then return nil, nil, nil, list end
        kept[id] = have
        return raised, back, grew, list
    end

    -- guilds: guild id -> guild object, as C.serve reads them on the machine that owns the bases. Returns guild id -> its
    -- colour researches as the pass left them ({id, work, required}), so C.serve need not walk the same list again.
    function M.pass(guilds)
        load()
        local lists = {}
        for id, guild in pairs(guilds or {}) do
            if not broken[id] then
                local ok, raised, back, grew, list = pcall(bring, id, guild)
                if ok and list then lists[id] = list end
                if not ok then
                    E.log('base colours: guild ' .. id .. ': colour researches not checked: ' .. tostring(raised))
                    broken[id] = true   -- not tried again until a restart: a failing read must not run every pass
                elseif raised then
                    local write = grew
                    if not done[id] then
                        done[id], write = true, true
                        if #raised > 0 then
                            E.log('base colours: guild ' .. id .. ': ' .. table.concat(raised, ', ') .. ' finished under the old costs, kept finished')
                        end
                    end
                    if #back > 0 then
                        E.log('base colours: guild ' .. id .. ': ' .. table.concat(back, ', ') .. ' finished before, finished again')
                    end
                    if write and not save() and not warned then
                        warned = true
                        E.log('base colours: color-costs.txt could not be written; the finished colours are checked again at the next start')
                    end
                end
            end
        end
        return lists
    end
    return M
end
