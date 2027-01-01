-- Growing Grounds' tab in the shared "Mod Settings" menu of the game's Settings window (Scripts/mods_tab.lua, contract
-- version 2, copied unchanged from Palished: a left-column entry under Controls, a page with one tab for each of PK's mods).
-- PK's choice, 2026-12-11: the menu is per player ("what each player sees"). Then, 2026-12-16: "All settings and feature,
-- exept the main one, needs to be 100% on the settings tab": every setting but the six base bonuses (range, chests, Palbox,
-- torches, Pal EXP, structures, which stay in World Settings) has a row here, in one part per topic (PK, 2026-12-16). The
-- rows marked "(host)" (HOST: the stand defaults, the dock spheres, the world's colours, research and glyphs, the bed fix and
-- the rescue) are rules of the world: they act where the world is hosted (solo, a co-op host); a dedicated server reads its
-- own config.lua, and a guest's row changes nothing there. The base's own settings at its stand still win over the stand
-- defaults. The way back (resetToVanilla) stays in config.lua.
--   Monitoring Stand: standPanel         the stand screen's panel with the base's settings (off: the game's own screen)
--                     standBreaks        the break feature on this screen: the work menu's group column and the
--                                        panel's work hours, group letters and legend (the base's hours still apply)
--   Base upgrade:     upgradeAnimation   the whole upgrade celebration (boundary bounce, ground wave, glow)
--                     upgradeRibbon      its rising glow; off turns the ground wave off with it
--                     upgradeWave        its ground wave; shown only while the glow is on
--                     placementPulse     the ground pulse of a Palbox just placed (independent of the three above)
--   Pal spheres:      dockEffect         the effect when a Pal sphere docks (PK, 2026-12-12: "make them configurable by the
--                                        player in settings, id pick the first one by default, the one where you finish
--                                        catching a pal"): a left/right choice, the one row that is not a switch. 'catch' (the
--                                        effect of a catch's end, the default), 'close' (the catch sparkles), 'sparkles' (the
--                                        golden ones), 'off'. A word not in that list, or none, reads as 'catch'
--   Base upgrade also: upgradeEffectHeight the glow's height above the ground, a choice of metres
--   Colours, glyphs:  showBaseColors     off: every Palbox in the game's own teal on THIS machine (PK, 2026-12-12: "settings to
--                                        disable any cosmetic settings"); the colour card still sets the base's colour
--                     showBaseGlyphs     off: no base glyph drawn on this machine
--   Research lab:     researchColors     off: the research lab in the game's gold (src/lab_colors.lua, moved from Palished, PK 2026-12-15)
--                     researchParallax   off: the lab's background pattern stands still
--   Chests:           chestLabel (2026-12-16): the chests' bonus label; chestMemory (host): smart chests (src/chest_memory.lua). Colours and glyphs also: versionWarning, the colour
--                                        card's note that the server runs another GG version (the world map keeps the game's
--                                        base icons: PK, 16 Dec); baseColors, colorResearch, baseGlyphs (host; World Settings
--                                        rows until 2026-12-16). Pal spheres also: dockSpheres (host)
--   Monitoring Stand also: standMinFightLevel, standIgnoreLuckyPals (shown as "Fight Lucky Pals", the other way round),
--                     standRestSanity, standEatFill: choices; the hour lists stay at the stand's panel and in config.lua
--   Base care:        bedSnap, stuckPals (where the world is hosted, from the next start), bedCount (this machine, next start)
--   Base panel:       basePanel (this machine, at once): the base card and its timers
--                                        Display only, like every row here: they never stop this machine from serving what the
--                                        server or a guest asks of it (a host who hides them still gives them to guests). The
--                                        host's switches are "Base colours" and "Base glyphs" below; the glyph's
--                                        own size, height, brightness and facing are the BASE's, set in the colour card.
--   Base shapes:      host opt-in, default shape, Palbox overrides and sizing. Restart after changing.
-- Values live in the player's own config.lua (kept across updates). The two stand keys are new in 0.2.5-beta and absent
-- from older files: absent means on; dockEffect is newer still: absent means 'catch'; the base looks switches (the two base, the two research lab) are newer again: absent means on. Applying (the game's own "apply?"
-- question, then ApplySettings of its Game Settings page) rewrites only these keys' lines in place, adds a missing one
-- inside the returned table, writes a new file and
-- replaces config.lua with it, and refuses, changing nothing, if the file is not in the shape it expects. The live config
-- table is updated at once: the panel and the column follow at the screen's or menu's next opening, effects at their next run.
-- Nothing is made on a dedicated server (no Settings window there). JEU.md: no LoadAsset or RegisterHook inside a Blueprint
-- hook, so both happen from a timer; an object kept for later is checked again before it is used.
return function(E)
    local M = {}
    local K = E.widgets or dofile(E.root .. 'src/widgets.lua')(E)
    local ROOT = '/Game/Pal/Blueprint/UI/UserInterface/MainMenu/Option/'
    local WINDOW = ROOT .. 'WBP_OptionSettings.WBP_OptionSettings_C'
    local PAGE = ROOT .. 'WBP_Control_Settings.WBP_Control_Settings_C' -- the window's Game Settings page: the game applies it, so we save then
    local ROW = ROOT .. 'WBP_OptionSettings_ListContent.WBP_OptionSettings_ListContent_C'
    local CHANGED = ROOT .. 'WBP_OptionSettings_ListContentSwitch.WBP_OptionSettings_ListContentSwitch_C:ExecuteUbergraph_WBP_OptionSettings_ListContentSwitch'
    local CHANGED_LR = ROOT .. 'WBP_OptionSettings_ListContentLR.WBP_OptionSettings_ListContentLR_C:ExecuteUbergraph_WBP_OptionSettings_ListContentLR' -- the left/right choice row (Palished's technique)
    local WIDGETS = '/Script/UMG.Default__WidgetBlueprintLibrary'
    local RENDERING = '/Script/Engine.Default__KismetRenderingLibrary'
    local IMAGE = '/Script/UMG.Image'
    local SIZEBOX = '/Script/UMG.SizeBox'
    local HBOX = '/Script/UMG.HorizontalBox'
    local CENTER, COLLAPSED, SHOWN = 2, 1, 4 -- EHorizontalAlignment, ESlateVisibility
    -- Every picture stands in a box of one size (tools/settings_pictures.py cuts them). A clip is a video over its still:
    -- see load. Pictures are imported one a step, and only once our tab is on screen: none while the Settings window opens
    -- (PK, 2026-12-12: "when i load those settings i have a lag spike": one texture a frame cost about 50 ms each).
    local PICTURE_W, PICTURE_H = 350, 220
    local STEP, IDLE = 100, 500 -- ms between steps while pictures or videos come in; once they are in, or our tab is not shown
    local UTILITY = '/Script/Pal.Default__PalUtility'
    local NAME = 'Growing Grounds'
    M.KEYS = {'standPanel', 'standBreaks', 'standMinFightLevel', 'standIgnoreLuckyPals', 'standRestSanity', 'standEatFill',
        'upgradeAnimation', 'upgradeRibbon', 'upgradeWave', 'upgradeEffectHeight', 'placementPulse', 'dockEffect', 'dockSpheres',
        'showBaseColors', 'showBaseGlyphs', 'baseColors', 'colorResearch', 'baseGlyphs', 'versionWarning',
        'researchColors', 'researchParallax', 'ascension', 'chestLabel', 'chestMemory', 'bedSnap', 'stuckPals', 'bedCount', 'basePanel',
        'crowdRelief', 'baseShapes', 'baseShapeDefault', 'baseShapePerBase', 'baseShapeSizing', 'baseShapePrice'}
    -- The sphere docking effect's values, in the order the row shows them (the first is the default); the name of each is a
    -- text key. 'off' is the mod's own "Off" word.
    M.DOCK_EFFECTS = {'catch', 'close', 'sparkles', 'off'}
    local DOCK_TEXTS = {catch = 'modsDockCatch', close = 'modsDockClose', sparkles = 'modsDockSparkles', off = 'off'}
    local function steps(from, to, by) local t = {}; for v = from, to, by do t[#t + 1] = v end; return t end
    local CROWD = dofile(E.root .. 'src/crowd_ladder.lua')
    local shapeTexts = dofile(E.root .. 'src/shape_ui_texts.lua')
    -- Share the Palbox names without modifying either module's cached dictionary.
    local function settingsTexts()
        local texts = E.texts()
        local shapes = shapeTexts.get(E.culture and E.util.read(E.culture))
        return setmetatable({}, {__index = function(_, key) return texts[key] or shapes[key] end})
    end
    local function shapeWord(id, texts) return texts[id] end
    local function withLast(t, v) if t[#t] ~= v then t[#t + 1] = v end; return t end
    -- The keys whose row is a left/right choice, not a switch: their values in the row's order, the default, the range a
    -- number of config.lua may take, and how a value reads. A number is read as the stand and the glow read it (rounded down,
    -- kept in its range; anything else is the default), and one set by hand between two steps is kept, as an extra place in
    -- its row.
    local CHOICES = {
        baseShapeDefault = {values = E.footprint.names(), default = 'circle', word = shapeWord},
        baseShapeSizing = {values = {'equal', 'enclose', 'inside'}, default = 'equal', word = shapeWord},
        baseShapePrice = {values = {0, 100, 250, 500, 1000, 2500, 5000, 10000, 25000, 50000, 100000, 250000, 500000, 1000000},
            default = 1000, min = 0, max = 1000000,
            word = function(v, t) return v == 0 and t.free or t.price:format(v) end},
        dockEffect = {values = M.DOCK_EFFECTS, default = 'catch', word = function(v, t) return t[DOCK_TEXTS[v]] end},
        upgradeEffectHeight = {values = {100, 200, 300, 400, 600, 800, 1000, 1200, 1500, 2000}, default = 600, min = 100,
            max = 2000, word = function(v) return string.format('%g m', v / 100) end},
        standMinFightLevel = {values = withLast(steps(1, 1, 1), 5), default = 1, min = 1, max = 99, word = tostring},
        standRestSanity = {values = steps(0, 95, 5), default = 30, min = 0, max = 95,
            word = function(v, t) return v == 0 and t.off or tostring(v) end},
        standEatFill = {values = steps(50, 95, 5), default = 50, min = 50, max = 95, word = function(v) return v .. ' %' end},
        -- Crowd relief (src/crowd_relief.lua; its steps and default are src/crowd_ladder.lua's): a number like the others,
        -- but its row is the game's own slider (PK, 19 Dec 2026: "have a slider for it"), 0 being off.
        crowdRelief = {values = steps(0, CROWD.STEPS, 1), default = CROWD.DEFAULT, min = 0, max = CROWD.STEPS, slider = true, word = tostring},
    }
    for v = 10, 95, 5 do CHOICES.standMinFightLevel.values[#CHOICES.standMinFightLevel.values + 1] = v end
    withLast(CHOICES.standMinFightLevel.values, 99)
    -- Switches whose config value is the other way round from the row (the row says what the stand's panel says), and the
    -- switches whose config default is false.
    local INVERTED = {standIgnoreLuckyPals = true}
    local OFF_BY_DEFAULT = {baseShapes = true, ascension = true, standIgnoreLuckyPals = true}
    -- A config value as the choice it stands for: a word not in the list, or none (an older config.lua), is the default.
    function M.choice(key, v)
        local c = CHOICES[key]
        if c.min then
            if type(v) ~= 'number' or v ~= v then return c.default end
            return math.max(c.min, math.min(c.max, math.floor(v)))
        end
        for _, word in ipairs(c.values) do if v == word then return v end end
        return c.default
    end
    function M.dockEffect(v) return M.choice('dockEffect', v) end
    -- A row's values: the key's list, with the configured number in its place when it is not one of the steps.
    local function valuesOf(key, configured)
        local list = {}
        for i, v in ipairs(CHOICES[key].values) do list[i] = v end
        if CHOICES[key].min then
            local at = #list + 1
            for i, v in ipairs(list) do
                if v == configured then at = nil; break end
                if v > configured then at = i; break end
            end
            if at then table.insert(list, at, configured) end
        end
        return list
    end
    local function indexOf(list, v) for i, w in ipairs(list) do if w == v then return i - 1 end end; return 0 end
    local SECTIONS = {
        -- One part per topic (PK, 2026-12-16: "if its stand monitor related all stand monitor relatele shoudl be
        -- togheter"); before, the parts followed who a row was for, and the stand came in two places. A row that only acts
        -- where the world is hosted says so after its label (HOST below).
        -- pictures: above the part's rows, centred (PK, 2026-12-11: "the picture in the settings"), 350 x 220 each, two in a
        -- row or one alone (PK, 2026-12-12: "make both gif the same sizing"; 2026-12-16: "some visual would be nice to have
        -- in the settings"); tools/settings_pictures.py cuts them from real captures.
        -- The stand: its panel beside the Pal list with its group letters (PK's captures of 2026-12-11); then the four
        -- values each new stand starts with in a world you host (the base's own, set at its stand, win).
        {title = 'modsStandTitle', keys = {'standPanel', 'standBreaks', 'standMinFightLevel', 'standIgnoreLuckyPals',
            'standRestSanity', 'standEatFill'}, pictures = {
            {file = 'assets/settings-stand-panel.jpg'}, {file = 'assets/settings-stand-pals.jpg'}}},
        -- The upgrade celebration: the blue glow rising at the base's edge (the mod's public upgrade animation, frames 96 to
        -- 164, one in two, from frame 118), and 4 s of PK's own recording (Screencast_20261211_173318.webm, 2.8 s to 6.8 s:
        -- Base Upgrade pressed, the screen closing, the level 25 badge); each a clip, playing while the tab shows.
        {title = 'modsUpgradeTitle', keys = {'upgradeAnimation', 'upgradeRibbon', 'upgradeWave', 'upgradeEffectHeight',
            'placementPulse'}, pictures = {
            {file = 'assets/settings-upgrade.jpg', video = 'assets/settings-upgrade.mp4'},
            {file = 'assets/settings-upgrade-game.jpg', video = 'assets/settings-upgrade-game.mp4'},
        }},
        -- A sphere at the Palbox: the docking effect, and the thrown sphere shown in the dock (the page's clip's close-up)
        {title = 'modsSpheresTitle', keys = {'dockEffect', 'dockSpheres'}, pictures = {
            {file = 'assets/settings-dock.jpg', video = 'assets/settings-dock.mp4'}}},
        -- What this machine draws, then the world's own switches (World Settings rows until 2026-12-16), then the colour
        -- card's note: a base in its colour under its glyph, the colour card with its locked colours.
        {title = 'modsLooksTitle', keys = {'showBaseColors', 'showBaseGlyphs', 'baseColors', 'colorResearch', 'baseGlyphs',
            'versionWarning'}, pictures = {
            {file = 'assets/settings-base-look.jpg'}, {file = 'assets/settings-colour-card.jpg'}}},
        -- the research trees in their works' colours (src/lab_colors.lua, moved from Palished, PK 2026-12-15)
        {title = 'modsLabTitle', keys = {'researchColors', 'researchParallax', 'ascension'}, pictures = {{file = 'assets/settings-lab-colours.jpg'}}},
        {title = 'modsChestsTitle', keys = {'chestLabel', 'chestMemory'}},
        -- Palished's bed count card: the work came from Palished
        {title = 'modsCareTitle', keys = {'bedSnap', 'stuckPals', 'bedCount'}, pictures = {{file = 'assets/settings-bed-count.jpg'}}},
        -- the base card and its timers (src/base_card.lua, src/base_timers.lua, PK 2026-12-16): read live
        {title = 'modsPanelTitle', keys = {'basePanel'}},
        -- crowd relief (src/crowd_relief.lua, PK 2026-12-19): one slider, on this machine
        {title = 'modsCrowdTitle', keys = {'crowdRelief'}},
        {title = 'modsShapesTitle', keys = {'baseShapes', 'baseShapeDefault', 'baseShapePerBase', 'baseShapeSizing', 'baseShapePrice'}},
    }
    -- The rows that act only where the world is hosted (solo, a co-op host; a dedicated server reads its config.lua):
    -- their label ends with the host mark, " (host)" in English.
    local HOST = {standMinFightLevel = true, standIgnoreLuckyPals = true, standRestSanity = true, standEatFill = true,
        dockSpheres = true, baseColors = true, colorResearch = true, baseGlyphs = true, bedSnap = true, stuckPals = true,
        chestMemory = true, baseShapes = true, baseShapeDefault = true, baseShapePerBase = true, baseShapeSizing = true, baseShapePrice = true}
    M.HOST = HOST
    local LABELS = {standPanel = 'modsStandPanel', standBreaks = 'modsBreaks', upgradeAnimation = 'modsCelebration',
        upgradeRibbon = 'modsGlow', upgradeWave = 'modsWave', upgradeEffectHeight = 'modsEffectHeight', placementPulse = 'modsPulse',
        dockEffect = 'modsDock', showBaseColors = 'modsShowColors', showBaseGlyphs = 'modsShowGlyphs',
        chestLabel = 'modsChestLabel', chestMemory = 'modsChestMemory', versionWarning = 'modsVersionWarning',
        researchColors = 'modsResearchColors', researchParallax = 'modsResearchParallax', ascension = 'modsAscension',
        baseColors = 'modsBaseColors', colorResearch = 'modsColorResearch', baseGlyphs = 'modsBaseGlyphs',
        dockSpheres = 'modsDockSpheres', standMinFightLevel = 'standFightLevel', standIgnoreLuckyPals = 'standFightLucky',
        standRestSanity = 'standRestSanity', standEatFill = 'standEatFill',
        bedSnap = 'modsBedSnap', stuckPals = 'modsStuckPals', bedCount = 'modsBedCount', basePanel = 'modsBasePanel',
        crowdRelief = 'modsCrowdRelief', baseShapes = 'modsShapes', baseShapeDefault = 'modsShapeDefault',
        baseShapePerBase = 'modsShapePerBase', baseShapeSizing = 'modsShapeSizing', baseShapePrice = 'modsShapePrice'}

    -- config.lua as a file ------------------------------------------------------------------------------------------
    local function split(line) -- the code of a line and its comment ("" when none); no value of config.lua holds "--"
        local at = line:find('--', 1, true)
        if not at then return line, '' end
        return line:sub(1, at - 1), line:sub(at)
    end
    local function count(text, char)
        local n = 0
        for _ in text:gmatch(char) do n = n + 1 end
        return n
    end
    -- The file's text with the keys' values (name -> true or false; dockEffect -> one of its words) put in. Every other byte stays: comments, order,
    -- spacing, the player's other values. A key with no line is added before the closing brace. Returns the new text, or nil
    -- and the reason when the file is not a table of one key per line that this can edit.
    function M.rewrite(text, values)
        local lines, eols, pos = {}, {}, 1
        while pos <= #text do
            local nl = text:find('\n', pos, true)
            if nl then
                local line = text:sub(pos, nl - 1)
                local cr = line:sub(-1) == '\r' and '\r' or ''
                lines[#lines + 1], eols[#eols + 1], pos = line:sub(1, #line - #cr), cr .. '\n', nl + 1
            else
                lines[#lines + 1], eols[#eols + 1], pos = text:sub(pos), '', #text + 1
            end
        end
        local wanted = {}
        local literal = {} -- each wanted value as the file spells it
        for _, name in ipairs(M.KEYS) do
            local v = values[name]
            if v ~= nil then
                wanted[name] = true
                if CHOICES[name] then
                    if M.choice(name, v) ~= v then return nil, name .. ' is not one of its choices' end
                    literal[name] = CHOICES[name].min and tostring(v) or "'" .. v .. "'"
                else
                    if v ~= true and v ~= false then return nil, name .. ' is not true or false' end
                    literal[name] = tostring(v)
                end
            end
        end
        local depth, closeAt, at = 0, nil, {}
        for i, line in ipairs(lines) do
            local code = split(line)
            if closeAt then
                if code:match('%S') then return nil, 'text after the closing brace' end
            elseif depth == 0 then
                if code:match('%S') then
                    if not code:match('^%s*return%s*{%s*$') then return nil, 'the file does not start with "return {"' end
                    depth = 1
                end
            else
                local head, name, mid, value, tail = code:match('^(%s*)([%a_][%w_]*)(%s*=%s*)(%S-)(%s*,?%s*)$')
                -- A key written any other way (`not false`, two keys on one line, ["key"] = ...) is refused: else it
                -- would count as missing and be added a second time, after the player's own line.
                if depth == 1 then
                    for other in pairs(wanted) do
                        if other ~= name and code:find('%f[%w_]' .. other .. '%f[^%w_]') then
                            return nil, other .. ' is not written as "' .. other .. ' = true" alone on its line'
                        end
                    end
                end
                if depth == 1 and name and wanted[name] then
                    if at[name] then return nil, name .. ' is there twice' end
                    if CHOICES[name] and CHOICES[name].min then
                        if not value:match('^%-?%d+%.?%d*$') then return nil, name .. ' is not a number' end
                    elseif CHOICES[name] then
                        if not (value:match("^'[%w_]*'$") or value:match('^"[%w_]*"$')) then return nil, name .. ' is not a word in quotes' end
                    elseif value ~= 'true' and value ~= 'false' then return nil, name .. ' is not true or false' end
                    at[name] = {i = i, head = head, mid = mid, tail = tail}
                end
                if depth == 1 and code:match('^%s*}%s*$') then closeAt, depth = i, 0
                else
                    depth = depth + count(code, '{') - count(code, '}')
                    if depth < 1 then return nil, 'unbalanced braces' end
                end
            end
        end
        if not closeAt then return nil, 'no closing brace' end
        for name, found in pairs(at) do
            local _, comment = split(lines[found.i])
            lines[found.i] = found.head .. name .. found.mid .. literal[name] .. found.tail .. comment
        end
        local missing = {}
        for _, name in ipairs(M.KEYS) do
            if wanted[name] and not at[name] then missing[#missing + 1] = '    ' .. name .. ' = ' .. literal[name] .. ',' end
        end
        if #missing > 0 then
            for i = closeAt - 1, 1, -1 do -- the entry before the brace needs its comma, or the added lines break the table
                local code, comment = split(lines[i])
                if code:match('%S') then
                    if not code:match('[,{]%s*$') then
                        local body, space = code:match('^(.-)(%s*)$')
                        lines[i] = body .. ',' .. space .. comment
                    end
                    break
                end
            end
        end
        local eol = (eols[1] or ''):match('\r?\n') or '\n'
        local out = {}
        for i = 1, #lines do
            if i == closeAt then for _, line in ipairs(missing) do out[#out + 1] = line .. eol end end
            out[#out + 1] = lines[i] .. eols[i]
        end
        return table.concat(out)
    end

    -- Writes the values into config.lua: a new file first, checked by reading it back as the game will, then in config.lua's
    -- place. Returns true, or nil and the reason; the old file stays whole on any failure.
    function M.save(values)
        local path = E.root .. 'config.lua'
        local f = io.open(path, 'rb')
        if not f then return nil, 'config.lua cannot be read' end
        local text = f:read('a')
        f:close()
        local new, why = M.rewrite(text, values)
        if not new then return nil, why end
        local chunk = load(new, '=config.lua', 't', {})
        local ok, table_ = false, nil
        if chunk then ok, table_ = pcall(chunk) end
        if not ok or type(table_) ~= 'table' then return nil, 'the new text is not a table' end
        for name, v in pairs(values) do
            if table_[name] ~= v then return nil, 'the new text does not read back as ' .. name .. ' = ' .. tostring(v) end
        end
        local temp = path .. '.new'
        local out = io.open(temp, 'wb')
        if not out then return nil, 'cannot write ' .. temp end
        local written = out:write(new)
        local closed = out:close()
        if not written or not closed then os.remove(temp); return nil, 'cannot write ' .. temp end
        if not os.rename(temp, path) then
            os.remove(path) -- Windows' rename refuses an existing target
            local renamed, err = os.rename(temp, path)
            if not renamed then
                local back = io.open(path, 'wb') -- the old file, whole again
                if back then back:write(text); back:close() end
                os.remove(temp)
                return nil, tostring(err)
            end
        end
        return true
    end

    -- The tab -------------------------------------------------------------------------------------------------------
    local ModsTab
    local pages = {}
    local load
    local function valid(o) return E.valid(o) end
    local function live(o) return valid(o) and not o:HasAnyFlags(0x30) end
    local once = E.util.newOnce()
    -- Loading a map or creating a window replaces the page table. Cancel
    -- queued work by Lua identity before reading even a stale widget address.
    local function later(ms, fn)
        local scheduled = pages
        ExecuteInGameThreadWithDelay(ms, function()
            if pages == scheduled then E.guard('Mod Settings tab timer', fn) end
        end)
    end
    local function child(panel, name)
        for i = 0, panel:GetChildrenCount() - 1 do
            local c = panel:GetChildAt(i)
            if valid(c) and c:GetFName():ToString() == name then return c end
        end
    end
    -- A row's value as its control holds it now: ON/OFF, for a choice the word it shows, for a slider its whole step.
    local function value(row)
        if row.slider then
            local v = row.row.WBP_OptionSettings_ListContentSlider.CurrentValue
            return M.choice(row.key, type(v) == 'number' and v + 0.5 or nil)
        end
        if row.choices then return row.values[row.row.WBP_OptionSettings_ListContentLR.Current + 1] or CHOICES[row.key].default end
        local on = row.row.WBP_OptionSettings_ListContentSwitch.CurrentIsOn == true
        if INVERTED[row.key] then return not on end
        return on
    end
    local function control(row)
        if row.slider then return row.row.WBP_OptionSettings_ListContentSlider end
        return row.choices and row.row.WBP_OptionSettings_ListContentLR or row.row.WBP_OptionSettings_ListContentSwitch
    end
    -- What the live config says for a row, in the same form as value(row).
    local function configured(key)
        if CHOICES[key] then return M.choice(key, E.config[key]) end
        if OFF_BY_DEFAULT[key] then return E.config[key] == true or E.config[key] == 1 end -- as src/stand.lua reads it
        return E.config[key] ~= false
    end
    -- A clip is one video (H.264 MP4, 10 frames a second, starting on its still; tools/settings_pictures.py: 0.3 MB for
    -- the two instead of 1.5 MB of frame sheets) played by the engine's own media player over its still, a JPEG: the video
    -- takes the still's place once it has drawn a frame (its texture has a width), so a game that cannot play it keeps the
    -- still. Under Proton the game plays MP4 and refuses WebM (Palished, 2026-12-15). It plays while our tab is on screen,
    -- is paused else, and is released with its window. The texture in the image's brush holds the player, the player its
    -- source. An error stops that clip alone and puts its still back.
    local MEDIA = '/Script/MediaAssets.'
    local function currentPlayer(pic)
        return valid(pic.player) and pic.player:GetFullName() == pic.playerName
    end
    local function close(pic)
        -- Only a playback error on the live page needs an explicit close.
        pcall(function() if currentPlayer(pic) then pic.player:Close() end end)
        pic.player, pic.media = nil, nil
    end
    local function open(owner, pic)
        local f = io.open(E.root .. pic.video, 'rb')
        if not f then return once('Mod Settings tab: video not found: ' .. pic.video .. '; its still stays') end
        f:close()
        local began = os.clock()
        local player = StaticConstructObject(StaticFindObject(MEDIA .. 'MediaPlayer'), owner)
        local source = StaticConstructObject(StaticFindObject(MEDIA .. 'FileMediaSource'), owner)
        local media = StaticConstructObject(StaticFindObject(MEDIA .. 'MediaTexture'), owner)
        source.FilePath = E.root .. pic.video
        pcall(function() media.MediaPlayer = player end) -- held by the texture (SetMediaPlayer's own link is weak)
        media:SetMediaPlayer(player)
        pcall(function() media:UpdateResource() end) -- a texture made at run time may need it to get its resource
        player:SetLooping(true)
        if not player:OpenSource(source) then
            return once('Mod Settings tab: the game cannot play ' .. pic.video .. '; its still stays')
        end
        pic.player, pic.playerName, pic.media, pic.playing = player, player:GetFullName(), media, true
        once('open ' .. pic.video, string.format('Mod Settings tab: %s opened in %.0f ms', pic.video, (os.clock() - began) * 1000))
    end
    -- A clip's player follows our tab: playing while it is on screen, paused else; its first frame takes the still's place.
    local function watch(pic, shown)
        if not pic.player then return end
        local ok, err = pcall(function()
            assert(currentPlayer(pic), 'its player is gone')
            if shown ~= pic.playing then
                pic.playing = shown
                if shown then pic.player:Play() else pic.player:Pause() end
            end
            if not pic.drawn and valid(pic.media) and pic.media:GetWidth() > 0 then
                pic.drawn = true
                pic.image:SetBrushResourceObject(pic.media)
                once('plays ' .. pic.video, 'Mod Settings tab: ' .. pic.video .. ' plays')
            end
        end)
        if not ok then
            close(pic)
            if pic.drawn and valid(pic.still) then pcall(function() pic.image:SetBrushFromTexture(pic.still, true) end) end
            once('stopped ' .. pic.video, 'Mod Settings tab: ' .. pic.video .. ' stopped: ' .. tostring(err) .. '; its still stays')
        end
    end
    -- Our pictures come in while our tab is on screen, one a step; then the clips' videos are opened, one a step. It ends
    -- when the window is gone or built anew (pages emptied, or the panel's name no longer read at its handle: closed widgets'
    -- memory goes to new objects). Unreal owns the old page's media. Never
    -- invoke a method on a retired player, even from inside pcall.
    function load(owner, p, address)
        local at, opened, spent, worst = 0, 0, 0, 0
        local function alive()
            if pages[address] ~= p or not live(owner) or not valid(p.box) then return false end
            local ok, path = pcall(function() return p.box:GetFullName() end)
            return ok and path == p.path
        end
        local function step()
            if not alive() then return end
            local shown = p.box:IsVisible() and ModsTab.shown(owner)
            for _, pic in ipairs(p.pictures) do watch(pic, shown) end
            if not shown then return later(IDLE, step) end
            while at < #p.pictures and not p.pictures[at + 1].file do at = at + 1 end
            if at < #p.pictures then
                at = at + 1
                local pic = p.pictures[at]
                local began = os.clock() -- wall time under Windows and Proton: what a frame of the game waits
                local f = io.open(E.root .. pic.file, 'rb')
                local texture
                if f then f:close(); texture = StaticFindObject(RENDERING):ImportFileAsTexture2D(owner, E.root .. pic.file) end
                if valid(texture) then
                    pic.image:SetBrushFromTexture(texture, true)
                    pic.image:SetVisibility(SHOWN)
                    pic.shown, pic.still = true, texture
                else
                    once('Mod Settings tab: ' .. (f and 'the engine refused ' or 'picture not found: ') .. pic.file)
                end
                local ms = (os.clock() - began) * 1000
                spent, worst = spent + ms, math.max(worst, ms)
                if at == #p.pictures then
                    E.log(string.format('Mod Settings tab: %d pictures in, %.0f ms in all, %.0f ms at most for one', at, spent, worst))
                end
            else
                -- each video over a still that came in
                while opened < #p.pictures and not (p.pictures[opened + 1].video and p.pictures[opened + 1].shown) do
                    opened = opened + 1
                end
                if opened < #p.pictures then
                    opened = opened + 1
                    local pic = p.pictures[opened]
                    local ok, err = pcall(open, owner, pic)
                    if not ok then
                        close(pic)
                        once('open ' .. pic.video, 'Mod Settings tab: ' .. pic.video .. ' did not open: ' .. tostring(err) .. '; its still stays')
                    end
                end
            end
            later(opened < #p.pictures and STEP or IDLE, step)
        end
        later(STEP, step)
    end
    local function fill(p)
        p.filling = true
        local texts = settingsTexts()
        for _, row in ipairs(p.rows) do
            if row.slider then
                -- the game's slider row, then its whole-number form (the stand panel's sliders: src/widgets.lua)
                local c, v = CHOICES[row.key], configured(row.key)
                row.row:SetSlider(v, c.min, c.max, 1, true)
                row.row.WBP_OptionSettings_ListContentSlider:SetValueInt(v, c.min, c.max)
            elseif row.choices then
                -- the row's places again: a number set by hand since is a place of its own
                row.values = valuesOf(row.key, configured(row.key))
                row.choices = {}
                for i, v in ipairs(row.values) do row.choices[i] = CHOICES[row.key].word(v, texts) end
                row.row:SetSelecter_String(row.choices, indexOf(row.values, configured(row.key)))
            else
                local on = configured(row.key)
                if INVERTED[row.key] then on = not on end
                row.row:SetSwitcher(on)
            end
        end
        p.filling = false
        for _, row in ipairs(p.rows) do row.shown = value(row) end -- what the controls show now: a hover is not a change
    end

    -- Our panel in the Mod Settings page: the note in the tips box (mods_tab.lua makes it, with the name and version), then
    -- each part with its title and its rows. False while the window or the Game Settings page it copies from is not built yet.
    local function build(owner)
        -- Not "the window's address is in pages, so done": a closed window's memory goes to a new one (PALISHED.md), and the
        -- game can build its pages again. The record counts only while its panel is the one the page holds.
        local began = os.clock()
        local address = owner:GetAddress()
        local old = pages[address]
        local texts = settingsTexts()
        local box, created = ModsTab.section(owner, NAME, E.version, texts.modsNote)
        if not box then return false end
        if not created then
            if old and valid(old.box) and old.box:GetAddress() == box:GetAddress() then return true end
            pages[address] = nil
            once('Mod Settings tab: already on this page, left as it is')
            return true
        end
        local common = owner.GameSettings.VerticalBox_Common
        local widgets = StaticFindObject(WIDGETS)
        local pc = StaticFindObject(UTILITY):GetLocalPlayerController(owner)
        local p = {owner = owner, box = box, path = box:GetFullName(), rows = {}, byKey = {}, pictures = {}}
        local sample = child(common, 'WBP_OptionSettings_Common_HideCraftExpLog')
        local rowClass = LoadAsset(ROW)
        assert(valid(rowClass), 'The game\'s settings row class is not in memory')
        for si, section in ipairs(SECTIONS) do
            ModsTab.title(owner, box, 'GrowingGroundsSection' .. si, texts[section.title])
            if section.pictures then
                -- Several pictures stand in one row, centred, 12 apart; one stands alone.
                local holder = box
                if #section.pictures > 1 then
                    holder = ModsTab.make(owner, StaticFindObject(HBOX), 'GrowingGroundsPictures' .. si)
                    assert(valid(holder), 'Could not make a Growing Grounds picture row')
                    local slot = box:AddChildToVerticalBox(holder)
                    slot:SetHorizontalAlignment(CENTER)
                    slot:SetPadding({Left = 0, Top = 2, Right = 0, Bottom = 8})
                end
                for k, spec in ipairs(section.pictures) do
                    local name = 'GrowingGroundsPicture' .. si .. (k > 1 and ('_' .. k) or '')
                    -- the box keeps its size while the picture is not in; an image with no texture would be a white box
                    local frame = ModsTab.make(owner, StaticFindObject(SIZEBOX), name)
                    local image = ModsTab.make(owner, StaticFindObject(IMAGE), name .. 'Image')
                    assert(valid(frame) and valid(image), 'Could not make a Growing Grounds picture')
                    frame:SetWidthOverride(PICTURE_W)
                    frame:SetHeightOverride(PICTURE_H)
                    image:SetVisibility(COLLAPSED)
                    local pic = {image = image, file = spec.file, video = spec.video}
                    frame:AddChild(image)
                    if holder == box then
                        local slot = box:AddChildToVerticalBox(frame)
                        slot:SetHorizontalAlignment(CENTER)
                        slot:SetPadding({Left = 0, Top = 2, Right = 0, Bottom = 8})
                    else
                        holder:AddChildToHorizontalBox(frame):SetPadding({Left = k > 1 and 12 or 0, Top = 0, Right = 0, Bottom = 0})
                    end
                    p.pictures[#p.pictures + 1] = pic
                end
            end
            for _, key in ipairs(section.keys) do
                local row = widgets:Create(owner, rowClass, pc)
                assert(valid(row), 'Could not make a Growing Grounds row')
                local slot = box:AddChildToVerticalBox(row)
                if valid(sample) then slot:SetPadding(sample.Slot.Padding) end
                row:SetInteractable(true)
                row.BP_PalTextBlock_Name:SetText(FText(texts[LABELS[key]] .. (HOST[key] and (' ' .. texts.modsHostMark) or '')))
                local slider = CHOICES[key] and CHOICES[key].slider or nil
                local r = {key = key, row = row, slider = slider, choices = CHOICES[key] and not slider and {} or nil} -- a choice's words: fill(p)
                p.rows[#p.rows + 1] = r
                p.byKey[key] = r
            end
        end
        fill(p)
        assert(ModsTab.ready(owner, box), 'could not add the Growing Grounds tab to the Mod Settings page')
        pages[address] = p
        if #p.pictures > 0 then load(owner, p, address) end
        -- once the rows have been built on screen, the values again (as Palished settles its own rows)
        later(300, function()
            if pages[address] == p and live(owner) and not owner.GameSettings.SomethingChanged then fill(p) end
        end)
        E.log(string.format('Mod Settings tab: ready in the Mod Settings menu, %d rows (built in %.0f ms)', #p.rows,
            (os.clock() - began) * 1000))
        return true
    end

    -- One of our rows changed: the window has something to apply, as the game's own rows say (its Game Settings page, marked).
    local function changed(context)
        E.guard('Mod Settings tab change', function()
            local fired = context:get()
            if not valid(fired) then return end
            local address = fired:GetAddress()
            for _, p in pairs(pages) do
                if not p.filling and valid(p.owner) then
                    for _, row in ipairs(p.rows) do
                        local c = valid(row.row) and control(row)
                        if valid(c) and c:GetAddress() == address then
                            -- the hook fires on hover too (Pak of Two's options.lua notes it): only a value that moved is a change
                            local now = value(row)
                            if now == row.shown then return end
                            row.shown = now
                            E.guard('Mod Settings menu', function() ModsTab.changed(p.owner) end)
                            return
                        end
                    end
                end
            end
        end)
    end

    -- A keyboard or gamepad step of a slider row goes through the slider widget's own AddConstantValue / AddPercent, not
    -- through its "moved" event (review of 20 Dec 2026): the row is read when the step is called, and once more a moment
    -- later in case the hook ran before the widget took its new value.
    local function stepped(context)
        changed(context)
        local fired = context:get()
        later(50, function() if valid(fired) then changed({get = function() return fired end}) end end)
    end

    -- The game applies its settings (the window calls ApplySettings on each of its pages when the player confirms; the Game
    -- Settings page is the window's, found through it): ours go to config.lua and into the live table.
    local function apply(context)
        E.guard('Mod Settings tab apply', function()
            local page = context:get()
            local p
            for _, q in pairs(pages) do
                if valid(q.owner) and valid(page) and valid(q.owner.GameSettings) and q.owner.GameSettings:GetAddress() == page:GetAddress() then p = q end
            end
            if not p then return end
            local values, moved = {}, {}
            for _, row in ipairs(p.rows) do
                values[row.key] = value(row)
                if configured(row.key) ~= values[row.key] then moved[row.key] = true end
            end
            if not next(moved) then return end -- the game applied something else
            local ok, why = M.save(values)
            if not ok then E.log('Mod Settings tab: config.lua not saved (' .. tostring(why) .. '); nothing changed'); return end
            local off = {} -- the switches the player sees off (Fight Lucky Pals is off when standIgnoreLuckyPals is true)
            for _, name in ipairs(M.KEYS) do
                E.config[name] = values[name]
                if not CHOICES[name] and values[name] == (INVERTED[name] == true) then off[#off + 1] = name end
            end
            E.log('Mod Settings tab: config.lua saved; ' .. (#off == 0 and 'every choice on' or 'off: ' .. table.concat(off, ', '))
                .. '; dock effect: ' .. tostring(values.dockEffect))
            if moved.baseShapes or moved.baseShapeDefault or moved.baseShapePerBase or moved.baseShapeSizing or moved.baseShapePrice then
                E.log('Mod Settings tab: restart the game for base shape settings to take effect')
            end
            if moved.ascension then
                E.log('Field Research Lab requires a restart on every machine. Use a test copy and keep it enabled to preserve labs and progress.')
            end
            if moved.bedSnap or moved.stuckPals or moved.bedCount then
                E.log('Mod Settings tab: base care switches take effect at the next start of the game')
            end
        end)
    end

    -- RegisterHook looks the function up itself and throws when it is missing (JEU.md: about 17 ms a /Game path): a try that
    -- fails leaves the loader a reference to the callback, hence a few tries only (the registry's limit).
    local function hook(path, fn) return K.hook(path, fn, 6) end

    local adopt
    -- The game builds its pages again (it clears the scroll list first): ours again after it. The hook may never fire (unproven).
    local function reset(context)
        local owner = context:get()
        later(100, function() adopt(owner, true) end)
    end
    -- The window is built (or built again): the shared menu's hooks, its left button and page, then our panel. The hooks go in
    -- from a timer, never from inside a hook (JEU.md), once the window's classes are loaded.
    function adopt(owner, again)
        if not live(owner) then return end
        E.guard('Mod Settings menu', function() -- the shared menu does not depend on our panel being healthy
            for _, h in ipairs(ModsTab.hooks()) do hook(h.path, h.fn) end
            hook(WINDOW .. ':ResetInnerSettingWidgets', reset)
            ModsTab.window(owner)
        end)
        E.guard('Mod Settings tab', function()
            hook(PAGE .. ':ApplySettings', apply)
            hook(CHANGED, changed)
            hook(CHANGED_LR, changed)
            hook(K.SLIDER .. K.MOVED, changed) -- the crowd relief slider: the event the stand panel's sliders use
            for _, event in ipairs({':AddConstantValue', ':AddPercent'}) do hook(K.SLIDER .. event, stepped) end
            if not build(owner) then
                if again then later(500, function() adopt(owner, false) end) else once('Mod Settings tab: the Settings window was not ready') end
            end
        end)
    end

    -- Once, from main.lua. The window is announced by the engine as it is made; nothing happens on a dedicated server.
    function M.install()
        local loaded = E.guard('Mod Settings menu load', function()
            ModsTab = dofile(E.root .. 'Scripts/mods_tab.lua')
            assert(ModsTab.CONTRACT == 2, 'Scripts/mods_tab.lua is not contract version 2')
        end)
        if not loaded then ModsTab = nil; return false end
        RegisterLoadMapPreHook(function() pages = {}; E.guard('Mod Settings menu', ModsTab.forget) end) -- handles of the world being left (JEU.md)
        NotifyOnNewObject(WINDOW, function(owner)
            if E.runtime.dedicatedServer() == true then return end   -- not known yet reads as not dedicated
            pages = {} -- one Settings window at a time: a record is of a window that is gone, its address may be this one's
            later(100, function() adopt(owner, true) end) -- after the window ran its Construct and made its pages
        end)
        return true
    end
    return M
end
