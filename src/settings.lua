-- Per-world settings sidecar. Data only: never execute a downloaded/save file.
-- Keep this file beside config.lua when updating or moving the installation.
return function(root, Range, defaults, filesystem, log, clock)
    local fs = filesystem or {open=io.open, rename=os.rename, remove=os.remove}
    local path = root .. 'world-settings.ini'
    local worlds, loaded, loadError = {}, false, nil
    local fields = Range.settingFields()
    local readable = {maxRangePercent=true, maxPalboxBonusPages=true}
    for _,spec in ipairs(fields) do readable[spec.key] = true end
    -- An unreadable file is reported once and tried again at most every five seconds.
    -- Reads recover; saving stays refused until restart, because a menu draft
    -- taken meanwhile holds config.lua values, not this world's saved ones.
    local RETRY_SECONDS, lastTry, reported, everUnreadable = 5, nil, false, false
    clock = clock or os.time
    local S = {}
    local function key(value)
        -- Palworld world directory names are GUIDs. Reject traversal/newlines.
        if type(value)=='string' and #value==32 and value:match('^%x+$') then
            return value:upper()
        end
    end
    S.key = key
    local function load()
        if loaded then return end
        if loadError then
            local now = clock()
            -- A clock set back must not postpone the next attempt.
            if lastTry and now >= lastTry and now - lastTry < RETRY_SECONDS then return end
        end
        local file, err, code = fs.open(path, 'r')
        if not file and code == 2 then
            -- Recover if power was lost between the two Windows renames.
            file, err, code = fs.open(path..'.bak', 'r')
        end
        if not file then
            if code and code ~= 2 then
                loadError, lastTry, everUnreadable = err, clock(), true
                if log and not reported then
                    reported = true
                    log('Cannot read world-settings.ini, using config.lua values: '..tostring(err))
                end
            else
                loaded, loadError = true, nil
            end
            return
        end
        loaded, loadError, reported = true, nil, false
        worlds = {}
        local section
        for line in file:lines() do
            local heading = line:match('^%[([^%]]+)%]$')
            if heading then
                section = key(heading)
                if section then worlds[section] = {} end
            elseif section then
                local name, value = line:match('^(%w+)%s*=%s*([%d%.%-]+)%s*$')
                if readable[name] then
                    worlds[section][name] = tonumber(value)
                end
            end
        end
        file:close()
    end
    -- A file written before the start levels (0.2.4 or older) keeps the rules its caps were chosen for: from
    -- level 1, chest caps in steps of 6. That holds for config.lua, which an update keeps, and for a world
    -- section alike, so an update neither takes slots or EXP away nor adds any. The shipped config.lua names
    -- every start level, so only an older file lacks them. A config.lua without either start level is an old
    -- one through and through: a cap it does not name (the EXP cap before 0.2.4) or cannot be read takes the
    -- old default (18 slots, +70% EXP), as it did then. A world section without a cap follows the installation.
    -- A new default must never rewrite an old world's meaning.
    -- 0.2.4 clamped its chest cap to 42 before rounding to six: an old file keeps the cap it was granted.
    local LEGACY_CHEST_STEP, LEGACY_CHEST_DEFAULT, LEGACY_CHEST_LIMIT, LEGACY_EXP_DEFAULT = 6, 18, 42, 70
    local function finite(v) return type(v)=='number' and v==v and v~=math.huge and v~=-math.huge end
    local LATER_STARTS = {
        {start='palboxStartLevel', caps={'startingPalboxBoxes','maxPalboxBoxes','maxPalboxBonusPages'}},
        {start='torchStartLevel', caps={'maxTorchBonusPercent'}},
        {start='structureStartLevel', caps={'maxStructureHealthBonusPercent'}},
    }
    local function keepOldRule(source, merged, isInstallation)
        if type(source)~='table' then return end
        local old = isInstallation and source.chestStartLevel==nil and source.palExpStartLevel==nil
        if source.chestStartLevel==nil and (source.maxChestBonusSlots~=nil or old) then
            merged.chestStartLevel=1
            local slots=finite(source.maxChestBonusSlots) and source.maxChestBonusSlots or LEGACY_CHEST_DEFAULT
            slots=math.max(0,math.min(LEGACY_CHEST_LIMIT,slots))
            merged.maxChestBonusSlots=math.floor(slots/LEGACY_CHEST_STEP+0.5)*LEGACY_CHEST_STEP
        end
        if source.palExpStartLevel==nil and (source.maxPalExpBonusPercent~=nil or old) then
            merged.palExpStartLevel=1
            if not finite(source.maxPalExpBonusPercent) then merged.maxPalExpBonusPercent=LEGACY_EXP_DEFAULT end
        end
        -- The Palbox, torch and structure health start levels came after 0.2.4 (and after the first two
        -- start levels): a file that lacks one keeps that bonus's old rule, start 1, whatever else it names.
        -- A world section only counts as old for a bonus it names a cap of; one without follows the installation.
        for _,rule in ipairs(LATER_STARTS) do
            if source[rule.start]==nil then
                local named=isInstallation
                for _,cap in ipairs(rule.caps) do named=named or source[cap]~=nil end
                if named then merged[rule.start]=1 end
            end
        end
    end
    local installation = {}
    for k,v in pairs(defaults or {}) do installation[k]=v end
    keepOldRule(defaults, installation, true)
    local function normalize(values)
        local merged = {}
        for k,v in pairs(Range.settings(installation)) do merged[k]=v end
        -- Prefer this world's legacy cap over the installation default.
        if values and values.maxRangeBonusPercent==nil and values.maxRangePercent~=nil then
            merged.maxRangeBonusPercent=nil
        end
        if values and values.maxPalboxBoxes==nil and values.maxPalboxBonusPages~=nil then
            merged.maxPalboxBoxes=nil
            merged.startingPalboxBoxes=values.startingPalboxBoxes or 32
        end
        for k,v in pairs(values or {}) do merged[k]=v end
        keepOldRule(values, merged)
        return Range.settings(merged)
    end
    function S.get(world)
        load()
        return normalize(worlds[key(world)])
    end
    function S.save(world, values)
        local id = assert(key(world), 'World settings require a valid world ID')
        load()
        assert(not loadError, 'Cannot read existing world settings: '..tostring(loadError))
        assert(not everUnreadable, 'World settings were unreadable earlier in this session; restart before saving')
        local nextWorlds = {}
        for k,v in pairs(worlds) do nextWorlds[k] = v end
        nextWorlds[id] = normalize(values)
        local ids, lines = {}, {'; Growing Grounds per-world settings. Keep when updating.\n'}
        for k in pairs(nextWorlds) do ids[#ids+1] = k end
        table.sort(ids)
        for _,k in ipairs(ids) do
            local value = normalize(nextWorlds[k])
            local section = {'['..k..']\n'}
            for _,spec in ipairs(fields) do
                section[#section+1] = spec.key..'='..string.format(spec.format,value[spec.key])..'\n'
            end
            lines[#lines+1] = table.concat(section)
        end
        local temp, backup = path..'.tmp', path..'.bak'
        local file = assert(fs.open(temp, 'w'))
        local ok, err = file:write(table.concat(lines, '\n'))
        local closed, closeErr = file:close()
        assert(ok and closed, err or closeErr or 'Cannot write world settings')
        -- Windows cannot rename over an existing file. Retain a recoverable
        -- backup and restore it if the second rename fails.
        local old = fs.open(path, 'r')
        if old then
            old:close()
            fs.remove(backup)
            assert(fs.rename(path, backup))
        end
        local moved, moveErr = fs.rename(temp, path)
        if not moved then
            if old then fs.rename(backup, path) end
            error(moveErr or 'Cannot commit world settings')
        end
        worlds = nextWorlds
        return S.get(id)
    end
    return S
end
