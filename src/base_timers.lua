-- Base timers (taken over from Palished, PK 16 Dec 2026: "GG touchs everything about hte base"; the idea approved for
-- Palished on 15 Dec: "Yes that would be nice"; built in GG the same day, PK: "Base timers"). A small list in the right-hand
-- stack of the HUD, under the game's base panel: eggs hatching in incubators, workbench queues and expeditions, soonest
-- first, with the game's own remaining times. Outside a base the game hides its base panel and the list moves up under the
-- quest tracker; with nothing running it is hidden. On every machine with a screen, from what this machine's game holds:
-- nothing is sent, nothing is saved, nothing but the list's own widgets is written. In a base the timers are a section of
-- the base card (src/base_card.lua, PK 16 Dec 2026), this list only outside. config.lua basePanel = false hides both.
--
-- What the game holds (seen in a solo test copy on Palworld 1.1, 16 Dec 2026; .local/from-palished-20261216/ for the probes):
--  * Every work is a PalWorkProgress (40 in PK's world, found in 1 ms). Its OwnerMapObjectConcreteModelId is the InstanceId
--    of its machine: an incubator (PalMapObjectHatchingEggModel) or a workbench (PalMapObjectConvertItemModel). The game's
--    own clocks call GetRemainWorkPredicateTime() (whole seconds; below zero when it has nothing to say).
--  * An incubator with an egg: the work in progress, its time left = (RequiredWorkAmount - CurrentWorkAmount) /
--    ReplicatedWorkAmountBySec (695 s seen beside 695 predicted). A hatched egg left in it: CurrentWorkAmount reached
--    RequiredWorkAmount, not in progress (7 of 10 in PK's world): one "Egg xN Ready" row for all of them.
--  * A workbench: GetRemainCreateNum() crafts left, the one under way included (Palished's craft time, which PK runs); the
--    queue's time is the current craft's predicted time plus the others at the craft's work over the work a second ("~":
--    the pace changes when a Pal comes or goes). No Pal working (no work a second): "waiting".
--  * An expedition: the HUD's own model PalUIMapObjectCharacterTeamMissionModel, GetCurrentState() (1 ready to start,
--    2 under way, 3 back with its rewards) and GetRemainMissionSeconds(), the call of the game's own expedition HUD.
--    Under way and back NOT seen in game yet (no expedition ran in the test world).
--  * Expedition Timer On-Screen HUD (Nexus 4687) shows expeditions: while its folder ExpeditionTimerHUD is enabled in the
--    same Mods folder, the list leaves expeditions to it (the rule of Palished's design, 15 Dec 2026).
--  * A base's guild: GetGroupIdBelongTo() of its PalBaseCampModel; the player's: GuildBelongTo of its PlayerState. A work
--    whose base belongs to another guild is left out; an id that cannot be read keeps the work (seen: solo only).
return function(E)
    local M = {}
    local valid = E.valid
    local read, guid = E.util.read, E.util.guid
    M.MAX_ROWS = 6          -- rows at most; the last one says "+N more" when there are more
    M.SEARCH_S = 10         -- seconds between two searches of the works and machines
    local CANVAS = 'WBP_QuestAndBaseCampInfoCanvas_C'
    local WIDTH = 336       -- the base panel's own width (WBP_IngameMenu_Task_Simple, seen 336 x 497)

    M.expeditions = true
    -- At load: the other expedition timer in the same Mods folder (beside: src/pal_care.lua C.beside, the loader's own rule).
    function M.start(root, beside)
        local mods = root and root:match('^(.*[/\\])[^/\\]+[/\\]?$')
        if mods and beside(mods, 'ExpeditionTimerHUD') then
            M.expeditions = false
            E.log('Base timers: ExpeditionTimerHUD is enabled, its expeditions are left to it')
        end
    end

    -- The parts that need no engine ------------------------------------------------------------------------------------
    -- A count of seconds as the game's clocks write it: 0:32, 12:04, 1:05:00.
    function M.clock(seconds)
        local s = math.max(0, math.floor(seconds + 0.5))
        local h, m = s // 3600, (s % 3600) // 60
        s = s % 60
        if h > 0 then return string.format('%d:%02d:%02d', h, m, s) end
        return string.format('%d:%02d', m, s)
    end
    -- The rows to show, from the items read: hatched eggs on one row, things back or ready next, then the soonest first,
    -- then the workbenches nobody works at. Each row: {kind, count, right} where right is the clock, "ready" or "waiting"
    -- (words the drawing turns into text). More than `cap` rows: the last says how many more.
    function M.rows(items, cap)
        cap = cap or M.MAX_ROWS
        local ready, timed, waiting, eggsReady = {}, {}, {}, 0
        for _, it in ipairs(items) do
            if it.kind == 'egg' and it.ready then eggsReady = eggsReady + 1
            elseif it.ready then ready[#ready + 1] = {kind = it.kind, count = it.count, right = 'ready'}
            elseif it.waiting then waiting[#waiting + 1] = {kind = it.kind, count = it.count, right = 'waiting'}
            elseif type(it.seconds) == 'number' and it.seconds > 0 then
                timed[#timed + 1] = {kind = it.kind, count = it.count, seconds = it.seconds, approx = it.approx,
                    right = (it.approx and '~' or '') .. M.clock(it.seconds)}
            end
        end
        table.sort(timed, function(a, b) return a.seconds < b.seconds end)
        local rows = {}
        if eggsReady > 0 then rows[1] = {kind = 'egg', count = eggsReady, right = 'ready'} end
        for _, list in ipairs({ready, timed, waiting}) do
            for _, r in ipairs(list) do rows[#rows + 1] = r end
        end
        if #rows > cap then
            local more = #rows - cap + 1
            for i = #rows, cap, -1 do rows[i] = nil end
            rows[cap] = {kind = 'more', count = more, right = ''}
        end
        return rows
    end
    -- One workbench's item from its readings: crafts left (the one under way included), the game's time for the craft under
    -- way, the work a craft needs and the work it gets a second. nil when there is nothing queued.
    function M.bench(crafts, predicted, need, speed)
        if type(crafts) ~= 'number' or crafts <= 0 then return nil end
        if type(speed) ~= 'number' or speed <= 0 then return {kind = 'bench', count = crafts, waiting = true} end
        local each = (type(need) == 'number' and need > 0) and need / speed or 0
        local now = (type(predicted) == 'number' and predicted > 0) and predicted or each
        return {kind = 'bench', count = crafts, seconds = now + (crafts - 1) * each, approx = crafts > 1}
    end
    -- One incubator's item: under way (the game's time), hatched and waiting to be taken, or nil (empty).
    function M.egg(predicted, current, need, working)
        if type(predicted) == 'number' and predicted > 0 then return {kind = 'egg', seconds = predicted} end
        if not working and type(need) == 'number' and need > 0 and type(current) == 'number' and current >= need then
            return {kind = 'egg', ready = true}
        end
    end
    -- One expedition station's item from the HUD model: under way (state 2) with its seconds, back (3), or nil.
    function M.expedition(state, seconds)
        if state == 3 then return {kind = 'expedition', ready = true} end
        if state == 2 and type(seconds) == 'number' and seconds > 0 then return {kind = 'expedition', seconds = seconds} end
    end
    -- A row's two texts in the player's language.
    function M.words(row, t)
        local label
        if row.kind == 'more' then return string.format(t.timersMore, row.count), '' end
        if row.kind == 'egg' then label = t.timersEgg
        elseif row.kind == 'bench' then label = t.timersBench
        else label = t.timersExpedition end
        if row.count and row.count > 1 then label = label .. ' ×' .. row.count end
        local right = row.right
        if right == 'ready' then right = t.timersReady elseif right == 'waiting' then right = t.timersWaiting end
        return label, right
    end

    -- Reading the game ---------------------------------------------------------------------------------------------------
    local found = {at = nil}       -- the last search: its time, the works with their machine kind, the stations
    local function all(class)
        local out = {}
        for _, o in ipairs(FindAllOf(class) or {}) do
            if valid(o) and not o:HasAnyFlags(0x30) then out[#out + 1] = o end
        end
        return out
    end
    local searches = 0
    -- Every SEARCH_S seconds: the works of incubators and workbenches (with their machine), the expedition models, and the
    -- guild of each base. Its cost is logged the first five times.
    local function search(guild)
        local t0 = os.clock()
        local machines = {}
        for _, m in ipairs(all('PalMapObjectHatchingEggModel')) do
            local id = read(function() return guid(m.InstanceId) end)
            if id then machines[id] = {kind = 'egg', model = m} end
        end
        for _, m in ipairs(all('PalMapObjectConvertItemModel')) do
            local id = read(function() return guid(m.InstanceId) end)
            if id then machines[id] = {kind = 'bench', model = m} end
        end
        local bases = {}
        for _, b in ipairs(all('PalBaseCampModel')) do
            local id, group = read(function() return guid(b:GetId()) end), read(function() return guid(b:GetGroupIdBelongTo()) end)
            if id then bases[id] = group end
        end
        local works = {}
        for _, w in ipairs(all('PalWorkProgress')) do
            local owner = machines[read(function() return guid(w.OwnerMapObjectConcreteModelId) end) or '']
            if owner then
                local base = read(function() return guid(w.BaseCampIdBelongTo) end)
                local group = base and bases[base]
                if not (guild and group and group ~= guild) then
                    works[#works + 1] = {work = w, kind = owner.kind, model = owner.model}
                end
            end
        end
        found = {at = os.time(), works = works, stations = all('PalUIMapObjectCharacterTeamMissionModel')}
        searches = searches + 1
        if searches <= 5 then
            E.log(string.format('Base timers: %d works of incubators and workbenches, %d expedition models, searched in %.1f ms',
                #works, #found.stations, (os.clock() - t0) * 1000))
        end
    end
    local function number(fn) local v = read(fn); return type(v) == 'number' and v or nil end
    -- The items now, from the last search's objects: every work right after a search (`all`), else only those that had
    -- something to show then (an egg or a queue started since shows at the next search, within SEARCH_S seconds).
    function M.items(everyWork)
        local items = {}
        for _, e in ipairs(found.works or {}) do
            local w = e.work
            if (everyWork or e.active) and valid(w) then
                local it
                if e.kind == 'egg' then
                    it = M.egg(number(function() return w:GetRemainWorkPredicateTime() end),
                        number(function() return w.CurrentWorkAmount end), number(function() return w.RequiredWorkAmount end),
                        read(function() return w.bInProgress end) == true)
                elseif valid(e.model) then
                    local crafts = number(function() return e.model:GetRemainCreateNum() end)
                    if crafts and crafts > 0 and read(function() return e.model:IsProductNumInfinite(crafts) end) ~= true then
                        it = M.bench(crafts, number(function() return w:GetRemainWorkPredicateTime() end),
                            number(function() return w.RequiredWorkAmount end), number(function() return w.ReplicatedWorkAmountBySec end))
                    end
                end
                e.active = it ~= nil
                if it then items[#items + 1] = it end
            end
        end
        for _, s in ipairs(M.expeditions and found.stations or {}) do
            if valid(s) then
                local state = number(function() return s:GetCurrentState() end)
                local it = M.expedition(state, number(function() return s:GetRemainMissionSeconds() end))
                if it then items[#items + 1] = it end
            end
        end
        return items
    end

    -- Drawing ------------------------------------------------------------------------------------------------------------
    local D = nil -- the list as built: canvas, its full name, the box, the rows' texts
    -- The HUD's canvas of this world (not its template). A search walks every object (about 1 ms): done only in a world and
    -- at most every 5 s until the list is built, then the canvas kept is only checked.
    local lastLook = -math.huge
    local function liveCanvas()
        if D and valid(D.canvas) and read(function() return D.canvas:GetFullName() end) == D.name then return D.canvas, D.name end
        local now = os.time()
        if now - lastLook < 5 then return end
        lastLook = now
        for _, c in ipairs(FindAllOf(CANVAS) or {}) do
            if valid(c) then
                local name = c:GetFullName()
                if not name:find('Default__', 1, true) and not name:find(' /Game/', 1, true) then return c, name end
            end
        end
    end
    -- A plain TextBlock in the look of one of the panel's own texts (its font, colour and shadow), as the chest label does:
    -- the game's BP_PalTextBlock may set its own text from a message id.
    local function text(canvas, from, name)
        local t = StaticConstructObject(StaticFindObject('/Script/UMG.TextBlock'), canvas.WidgetTree, FName(name))
        assert(valid(t), 'Cannot create ' .. name)
        read(function() t:SetFont(from.Font) end)
        read(function() t:SetColorAndOpacity(from.ColorAndOpacity) end)
        read(function() t:SetShadowOffset(from.ShadowOffset); t:SetShadowColorAndOpacity(from.ShadowColorAndOpacity) end)
        return t
    end
    -- A widget of a user widget's own tree, by the name the game gave it: its field when the game made it a variable (the
    -- canvas's stack and base panel), else found in the tree (the panel's texts; GetWidgetFromName is not callable from Lua,
    -- seen 16 Dec 2026). Done once per list built.
    local function named(owner, n)
        local w = read(function() return owner[n] end)
        if valid(w) then return w end
        local function find(x, depth)
            if not valid(x) or depth > 12 then return end
            if read(function() return x:GetFName():ToString() end) == n then return x end
            local count = read(function() return x:GetChildrenCount() end)
            for i = 0, (type(count) == 'number' and count or 0) - 1 do
                local hit = find(read(function() return x:GetChildAt(i) end), depth + 1)
                if hit then return hit end
            end
        end
        return find(read(function() return owner.WidgetTree.RootWidget end), 0)
    end
    M.text, M.named = text, named -- shared with the base card (src/base_card.lua)
    M.BAND = {R = 0.17, G = 0.32, B = 0.38, A = 0.3} -- the game's band colour, flat (below)
    local refused = {} -- canvas full name -> true once its reason is logged
    local function build(canvas, name)
        local stack, panel = named(canvas, 'VerticalBox'), named(canvas, 'WBP_IngameMenu_Task_Simple')
        local titleFrom = panel and named(panel, 'Text_TaskTitle')
        local rowFrom = panel and named(panel, 'Text_TaskDetail_Base_1')
        if not (stack and panel and titleFrom and rowFrom) then
            if not refused[name] then
                refused[name] = true
                E.log('Base timers: the HUD is not as expected, no list (' .. (not stack and 'no stack' or not panel and 'no base panel'
                    or 'no base panel text') .. ')')
            end
            return
        end
        local tag = string.format('GG_Timers_%x%04x_', os.time() % 0x10000, math.random(0, 0xFFFF))
        local tree = canvas.WidgetTree
        local function native(class, n)
            local w = StaticConstructObject(StaticFindObject('/Script/UMG.' .. class), tree, FName(tag .. n))
            assert(valid(w), 'Cannot create ' .. n)
            return w
        end
        -- The look of the panel's own "Current Base Missions" (seen 16 Dec 2026): a blur, its backdrop from 25 units down,
        -- a band behind the title, the title 8 units in, the rows under it. The blur and backdrop are the game's own; a layer
        -- the panel does not have is left out (then a plain dark backdrop). The game's band is 13 tiles whose look did not
        -- copy (bright triangles, seen 16 Dec): a flat bar of its colour instead (sampled over the backdrop: sRGB 23/28/30 %).
        local size = native('SizeBox', 'Size')
        size:SetWidthOverride(WIDTH)
        local overlay = native('Overlay', 'Overlay')
        local function layer(w, top, height)
            local s = overlay:AddChildToOverlay(w)
            s:SetHorizontalAlignment(0); s:SetVerticalAlignment(height and 1 or 0)
            if top then s:SetPadding({Left = 0, Top = top, Right = 0, Bottom = 0}) end
        end
        local function picture(w, from) -- an Image in the look of one of the game's
            read(function() w:SetBrushResourceObject(from.Brush.ResourceObject) end)
            read(function() local c = from.Brush.TintColor.SpecifiedColor
                w:SetBrushTintColor({SpecifiedColor = {R = c.R, G = c.G, B = c.B, A = c.A}, ColorUseRule = 0}) end)
            read(function() local c = from.ColorAndOpacity; w:SetColorAndOpacity({R = c.R, G = c.G, B = c.B, A = c.A}) end)
            read(function() local v = from.Brush.ImageSize; w:SetBrushSize({X = v.X, Y = v.Y}) end)
        end
        local blurFrom, baseFrom = named(panel, 'BackgroundBlur'), named(panel, 'Image_MissionBase')
        if blurFrom then
            local blur = native('BackgroundBlur', 'Blur')
            read(function() blur:SetBlurStrength(blurFrom.BlurStrength) end)
            layer(blur, 0)
        end
        local back = native('Image', 'Back')
        if baseFrom then picture(back, baseFrom); layer(back, 25)
        else back:SetColorAndOpacity({R = 0, G = 0, B = 0, A = 0.45}); layer(back, 0) end
        local band = native('Image', 'Band')
        band:SetColorAndOpacity(M.BAND)
        layer(band, 0, 22)
        read(function() band:SetBrushSize({X = WIDTH, Y = 22}) end)
        local list = native('VerticalBox', 'List')
        local l = overlay:AddChildToOverlay(list); l:SetHorizontalAlignment(0); l:SetVerticalAlignment(0)
        l:SetPadding({Left = 8, Top = 3, Right = 8, Bottom = 8})
        size:AddChild(overlay)
        local title = text(canvas, titleFrom, tag .. 'Title')
        list:AddChildToVerticalBox(title):SetPadding({Left = 0, Top = 0, Right = 0, Bottom = 6})
        local rows = {}
        for i = 1, M.MAX_ROWS do
            local line = native('HorizontalBox', 'Row' .. i)
            local label = text(canvas, rowFrom, tag .. 'Label' .. i)
            local time = text(canvas, rowFrom, tag .. 'Time' .. i)
            local a = line:AddChildToHorizontalBox(label); a:SetSize({SizeRule = 1, Value = 1}); a:SetVerticalAlignment(2)
            local c = line:AddChildToHorizontalBox(time); c:SetHorizontalAlignment(3); c:SetVerticalAlignment(2)
            list:AddChildToVerticalBox(line):SetPadding({Left = 0, Top = 1, Right = 0, Bottom = 1})
            line:SetVisibility(1)
            rows[i] = {line = line, label = label, time = time, shown = {}}
        end
        local slot = stack:AddChildToVerticalBox(size)
        slot:SetPadding({Left = 0, Top = 6, Right = 0, Bottom = 0})
        slot:SetHorizontalAlignment(3) -- right, under the panel (the stack is wider than the panel)
        size:SetVisibility(1)
        D = {canvas = canvas, name = name, box = size, title = title, rows = rows, visible = false}
        E.log('Base timers: list built under the base panel')
        return D
    end
    local function set(t, cache, key, value)
        if cache[key] ~= value then cache[key] = value; t:SetText(FText(value)) end
    end
    local function show(on)
        if D.visible ~= on then D.visible = on; D.box:SetVisibility(on and 3 or 1) end -- HitTestInvisible / Collapsed
    end

    -- Each second (src/main.lua's 1 s loop): search when due, read, draw. Nothing on a dedicated server.
    local lastSearch = -math.huge
    function M.tick()
        if E.runtime.dedicatedServer() ~= false then return end
        local inWorld = E.objects.tracked('PalTimeManager')
        if not inWorld or #inWorld == 0 then D = nil; return end
        local on = E.config.basePanel ~= false
        local canvas, name = liveCanvas()
        if not canvas then D = nil; return end
        if D and (D.name ~= name or not valid(D.box)) then D = nil end
        if not on then
            if D then show(false) end
            if M.card then M.card.update(canvas, {}, false) end
            return
        end
        if not D and not build(canvas, name) then return end
        local now, every = os.time(), false
        if now - lastSearch >= M.SEARCH_S then
            lastSearch, every = now, true
            local guild = read(function() return guid(canvas:GetOwningPlayer().PlayerState.GuildBelongTo:GetId()) end)
            search(guild)
        end
        local items = M.items(every)
        local rows = M.rows(items)
        -- In a base the card (src/base_card.lua) shows the timers in the base panel; this list is for outside a base.
        local inCard = M.card and M.card.update(canvas, items, true)
        if inCard or #rows == 0 then show(false); return end
        local t = E.texts()
        D.shownTitle = D.shownTitle or {}
        set(D.title, D.shownTitle, 'text', t.timersTitle)
        for i, r in ipairs(D.rows) do
            local row = rows[i]
            if row then
                local label, right = M.words(row, t)
                set(r.label, r.shown, 'label', label)
                set(r.time, r.shown, 'time', right)
                if not r.on then r.on = true; r.line:SetVisibility(3) end
            elseif r.on then
                r.on = false; r.line:SetVisibility(1)
            end
        end
        show(true)
    end
    -- A world being left: its widgets and objects are forgotten (stale handles read valid again in the next world).
    function M.forget()
        D, found, lastSearch, lastLook = nil, {at = nil}, -math.huge, -math.huge
        if M.card then M.card.forget() end
    end
    return M
end
