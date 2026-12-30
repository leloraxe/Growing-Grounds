-- Base card (PK, 16 Dec 2026: "its just weird, like nothing is consistence or connecting. also the Pal work mode could have
-- more details", then of the concept: "this design looks better, far better ... it needs the aesthetic of palworld").
-- The game's base panel, one style throughout: its own header (Base Info, Pals, beds), then its missions, moved up from
-- under the card (PK, 18 Dec 2026: "move current base missions under Base Info"), then in their look (a band, the title
-- 8 units in, rows of a name on the left and a value on the right):
--   Needs you  the base's Pals that are hungry, sick, injured or low on SAN, worst first, by their name; else "All N Pals fine"
--   Base timers  eggs, workbench queues and expeditions (src/base_timers.lua)
--   Work       the game's Pal Work Mode with its mode, then how many Pals work, idle and sleep
-- The game's Pal Work Mode block, its five Pal rows and its "+N" are moved into a hidden box of ours: the game goes on
-- filling them unseen, so nothing fights over their visibility; switched off, they are put back as they were. The card is
-- inside the game's "simple info" box, so the game shows and hides it with its own panel. Client only: it reads, never writes
-- a Pal. Seen in a solo test copy (16 Dec 2026, probes in Growing Grounds/.local/colorful-base-20261212/probe/runs/card-*):
--  * The base's Pals: PalBaseCampModel.WorkerDirector.CharacterContainer.SlotArray (the Monitoring Stand's way); each one's
--    GetHungerType, GetWorkerSick, GetPhysicalHealth (0 when all is well), GetSanityValue, IsSleeping and
--    GetCurrentWorkSuitability (0: no work now).
--  * A Pal's name in the player's language: a game Pal row (WBP_IngameMenu_Task_SimpleList_C) of our own, never shown,
--    bound to the Pal (BindFromHandle) fills its Text_PalName ("Croajiro Noct"). Read once a Pal, then the row is unbound.
--  * The panel's own texts are its variables: Text_WorkHardType ("Normal Work"); the "Pal Work Mode" label is found in its tree.
--  * Its tree: VerticalBox_0 holds CanvasPanel_BaseInfo (a blur behind VerticalBox_All: CampName, then the simple-info box
--    the card lives in), then the missions (Overlay_SimpleInfoToggle_01), then the supplies (CanvasPanel_Resource, mostly
--    collapsed). The missions block goes into VerticalBox_All in front of the simple-info box, and back after the base box.
--  * A Pal's picture (PK, 18 Dec 2026: "put their icon on the left, small"): the game's own, the one Palished's minimap
--    shows: T_<id>_icon_normal in /Game/Pal/Texture/PalIcon/Normal/ (11 in its Yakushima folder), the id the Pal's
--    CharacterID without a capitals prefix ("BOSS_Anubis": Anubis). None for humans: their row keeps the name alone.
return function(E, T)
    local C = {}
    local valid, read, guid = E.valid, E.util.read, E.util.guid
    local Widgets = E.widgets or dofile(E.root .. 'src/widgets.lua')(E)
    C.NEED_ROWS, C.TIMER_ROWS = 4, 4
    C.SAN_LOW = 50 -- SAN under this is a need (the game draws its SAN gauge in red below half)
    C.ICON = 18 -- the Pal's picture before its name, in units (as Palished's minimap)
    -- The missions' thin line, also under Base Info (PK, 18 Dec 2026: "id like to have it also on the base info. with the
    -- same spacing"): a plain image in the colour the game's line shows on screen (its picture cannot be read: reading an
    -- image's Brush froze the game), 1 unit high where Base Info's counts began; the counts move down C.LINE_SHIFT units,
    -- so their text starts 6 units under the line, as the missions' first row does.
    C.LINE = {R = 0.558, G = 0.791, B = 0.896, A = 0.16}
    C.LINE_SHIFT = 4
    C.LINE_INSET = 3 -- short of each edge, as the missions' line beside its two dots' kept places
    local ROW_CLASS = '/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Task/WBP_IngameMenu_Task_SimpleList.WBP_IngameMenu_Task_SimpleList_C'
    local GAME = {'CanvasPanel_Order', 'CanvasPanel_WorkerInfo', 'Canvas_RemainPalNum'} -- the game's blocks the card replaces

    -- The parts that need no engine ------------------------------------------------------------------------------------
    -- One Pal's need, or nil: {rank, reason, value}. Worst first: sick, injured, hungry, low SAN.
    function C.need(s)
        if s.sick and s.sick ~= 0 then return {rank = 1, reason = 'sick', value = s.sick} end
        if s.health and s.health ~= 0 then return {rank = 2, reason = 'injured'} end
        if s.hunger and s.hunger ~= 0 then return {rank = 3, reason = 'hungry'} end
        if type(s.san) == 'number' and s.san < C.SAN_LOW then return {rank = 4, reason = 'san', value = math.floor(s.san)} end
    end
    -- The Pals' needs, worst first (then lowest SAN, then slot order), at most `cap` rows; more: the last says how many more.
    function C.needs(pals, cap)
        cap = cap or C.NEED_ROWS
        local list = {}
        for i, p in ipairs(pals) do
            local n = C.need(p)
            if n then n.pal, n.order = p, i; list[#list + 1] = n end
        end
        table.sort(list, function(a, b)
            if a.rank ~= b.rank then return a.rank < b.rank end
            if a.reason == 'san' and a.value ~= b.value then return a.value < b.value end
            return a.order < b.order
        end)
        if #list > cap then
            local more = #list - cap + 1
            for i = #list, cap, -1 do list[i] = nil end
            list[cap] = {reason = 'more', value = more}
        end
        return list
    end
    -- Where the game keeps a Pal's picture, by its CharacterID; nil while it reads None (a Pal being spawned).
    function C.iconPaths(id)
        if type(id) ~= 'string' or id == '' or id == 'None' then return nil end
        local name = 'T_' .. id:gsub('^%u+_', '') .. '_icon_normal'
        local out = {}
        for i, folder in ipairs({'/Game/Pal/Texture/PalIcon/Normal/', '/Game/Pal/Texture/PalIcon/Normal/Yakushima/'}) do
            out[i] = folder .. name .. '.' .. name
        end
        return out
    end
    -- How many Pals work, idle and sleep.
    function C.work(pals)
        local w = {working = 0, idle = 0, asleep = 0}
        for _, p in ipairs(pals) do
            if p.asleep then w.asleep = w.asleep + 1
            elseif p.job and p.job ~= 0 then w.working = w.working + 1
            else w.idle = w.idle + 1 end
        end
        return w
    end

    -- Reading the game ---------------------------------------------------------------------------------------------------
    local base = {at = -math.huge} -- the base the player stands in: its model and when it was found
    local function nearestBase(canvas)
        local pawn = read(function() return canvas:GetOwningPlayer().Pawn end)
        local at = valid(pawn) and read(function() return pawn:K2_GetActorLocation() end)
        if not at then return end
        local guild = read(function() return guid(canvas:GetOwningPlayer().PlayerState.GuildBelongTo:GetId()) end)
        local best, bestD
        for _, b in ipairs(E.objects.all('PalBaseCampModel')) do
            local l = read(function() return b:GetTransform().Translation end)
            local group = read(function() return guid(b:GetGroupIdBelongTo()) end)
            if l and not (guild and group and group ~= guild) then
                local d = (l.X - at.X) ^ 2 + (l.Y - at.Y) ^ 2
                if not bestD or d < bestD then best, bestD = b, d end
            end
        end
        return best
    end
    local function number(fn) local v = read(fn); return type(v) == 'number' and v or nil end
    -- The base's Pals now: {param, sick, health, hunger, san, asleep, job}.
    local function pals(model)
        local out = {}
        local slots = read(function() return model.WorkerDirector.CharacterContainer.SlotArray end)
        if not slots then return out end
        for i = 1, #slots do
            local handle = read(function() return slots[i].Handle end)
            local p = valid(handle) and read(function() return handle:TryGetIndividualParameter() end)
            if valid(p) then
                out[#out + 1] = {param = p, handle = handle, sick = number(function() return p:GetWorkerSick() end),
                    health = number(function() return p:GetPhysicalHealth() end), hunger = number(function() return p:GetHungerType() end),
                    san = number(function() return p:GetSanityValue() end), asleep = read(function() return p:IsSleeping() end) == true,
                    job = number(function() return p:GetCurrentWorkSuitability() end)}
            end
        end
        return out
    end
    -- A Pal's name as the game writes it: a game Pal row of our own, bound for a moment. Kept by the Pal's parameter.
    local names, namer = {}, nil
    local function nameOf(panel, p)
        local key = read(function() return p.param:GetFullName() end)
        if key and names[key] then return names[key] end
        if not (namer and valid(namer)) then
            local class = Widgets.load(ROW_CLASS)
            local lib = E.objects.find('/Script/UMG.Default__WidgetBlueprintLibrary')
            namer = class and read(function() return lib:Create(panel, class, panel:GetOwningPlayer()) end)
            if not valid(namer) then namer = nil; return '?' end
        end
        local name
        read(function() namer:BindFromHandle(p.handle) end)
        name = read(function() return namer.Text_PalName:GetText():ToString() end)
        read(function() namer:Unbind() end)
        if key and name and name ~= '' then names[key] = name end
        return name or '?'
    end
    -- A Pal's picture and its name, or nil: the path found is kept by the Pal's kind, a kind with none is said once.
    local iconPath, iconMissed = {}, {}
    local function iconOf(p)
        local id = read(function() return p.param.SaveParameter.CharacterID:ToString() end)
        local paths = C.iconPaths(id)
        if not paths or iconMissed[id] then return nil end
        if iconPath[id] then return Widgets.load(iconPath[id]) end
        for _, path in ipairs(paths) do
            local tex, name = Widgets.load(path)
            if tex then iconPath[id] = path; return tex, name end
        end
        iconMissed[id] = true
        E.log('Base card: no picture in the game files for ' .. id .. '; its row shows the name alone')
    end
    -- The game's name of a sickness, when its call gives it; else the mod's word.
    local sickNames, sickTold = {}, false
    local function sickName(panel, sick, t)
        if sickNames[sick] then return sickNames[sick] end
        local out = {}
        local ok = pcall(function()
            StaticFindObject('/Script/Pal.Default__PalUIUtility'):GetWorkSickName(panel, sick, out)
        end)
        local v = out.outName or out[1]
        local name = ok and v and read(function() return type(v) == 'string' and v or v:ToString() end)
        if not sickTold then
            sickTold = true
            E.log('Base card: the game\'s sickness name ' .. (name and name ~= '' and ('read: "' .. name .. '"') or 'not read, the mod\'s word is used'))
        end
        if name and name ~= '' then sickNames[sick] = name; return name end
        return t.cardSick
    end

    -- Drawing ------------------------------------------------------------------------------------------------------------
    local K = nil -- the card as built: panel, its full name, the game's blocks and their slots, our boxes
    local function slotOf(w)
        local s = read(function() return w.Slot end)
        if not valid(s) then return {} end
        return {pad = read(function() local p = s.Padding; return {Left = p.Left, Top = p.Top, Right = p.Right, Bottom = p.Bottom} end),
            size = read(function() local z = s.Size; return {SizeRule = z.SizeRule, Value = z.Value} end),
            h = read(function() return s.HorizontalAlignment end), v = read(function() return s.VerticalAlignment end)}
    end
    local function put(box, w, props)
        local s = box:AddChildToVerticalBox(w)
        if props.pad then read(function() s:SetPadding(props.pad) end) end
        if props.size then read(function() s:SetSize(props.size) end) end
        if props.h then read(function() s:SetHorizontalAlignment(props.h) end) end
        if props.v then read(function() s:SetVerticalAlignment(props.v) end) end
    end
    local function full(w) return valid(w) and read(function() return w:GetFullName() end) or nil end
    local function kind(w) return valid(w) and read(function() return w:GetClass():GetFName():ToString() end) or nil end
    -- The child after w in its vertical box, or nil.
    local function nextOf(box, w)
        local n, key, hit = read(function() return box:GetChildrenCount() end) or 0, full(w), false
        for i = 0, n - 1 do
            local c = read(function() return box:GetChildAt(i) end)
            if hit then return c end
            hit = full(c) == key
        end
    end
    -- w put in a vertical box in front of `before`, one of its children (nil: at the end): that one and those after it
    -- taken out and put back with their slots (UMG has no insert outside the editor).
    local function insert(box, w, props, before)
        local moved, on, key = {}, false, full(before)
        local n = key and read(function() return box:GetChildrenCount() end) or 0
        for i = 0, n - 1 do
            local c = read(function() return box:GetChildAt(i) end)
            on = on or full(c) == key
            if on then moved[#moved + 1] = {c, slotOf(c)} end
        end
        for _, m in ipairs(moved) do m[1]:RemoveFromParent() end
        put(box, w, props)
        for _, m in ipairs(moved) do put(box, m[1], m[2]) end
    end
    -- The dots at both ends of the line under the missions' title (PK, 18 Dec 2026: "where does dots come from?"): a row
    -- of three images, dot, line, dot (Image_12, Image_13, Image_14 of HorizontalBox_2, seen in the solo test copy). The
    -- card's own bands have none: the two dots hidden, their place kept; {widget, visibility} each, to give back.
    local function hideDots(missions)
        local function find(x, depth)
            if not valid(x) or depth > 8 then return end
            if read(function() return x:GetFName():ToString() end) == 'Image_12' then return x end
            local count = read(function() return x:GetChildrenCount() end)
            for i = 0, (type(count) == 'number' and count or 0) - 1 do
                local hit = find(read(function() return x:GetChildAt(i) end), depth + 1)
                if hit then return hit end
            end
        end
        local first = find(missions, 0)
        local row = first and read(function() return first:GetParent() end)
        if kind(row) ~= 'HorizontalBox' or read(function() return row:GetChildrenCount() end) ~= 3 then return {} end
        local hidden = {}
        for _, i in ipairs({0, 2}) do
            local dot = read(function() return row:GetChildAt(i) end)
            if kind(dot) == 'Image' then
                hidden[#hidden + 1] = {widget = dot, visibility = read(function() return dot:GetVisibility() end)}
                read(function() dot:SetVisibility(2) end)
            end
        end
        return hidden
    end
    -- The line under Base Info's band: {line, counts, at} to undo, nil when the block is not as known (CampName, a canvas
    -- whose child holds the Pal count, placed on the canvas).
    local function baseInfoLine(panel, native)
        local camp, count = T.named(panel, 'CampName'), T.named(panel, 'Text_PalNum')
        if kind(camp) ~= 'CanvasPanel' or not valid(count) then return end
        local counts = count
        for _ = 1, 6 do
            local up = read(function() return counts:GetParent() end)
            if not valid(up) or full(up) == full(camp) then break end
            counts = up
        end
        if full(read(function() return counts:GetParent() end)) ~= full(camp) then return end
        local slot = read(function() return counts.Slot end)
        local at = slot and read(function() return slot:GetPosition() end)
        if type(at) ~= 'table' or type(at.Y) ~= 'number' then return end
        at = {X = at.X, Y = at.Y}
        local line = native('Image', 'BaseInfoLine')
        line:SetColorAndOpacity(C.LINE)
        local s = camp:AddChildToCanvas(line)
        s:SetAnchors({Minimum = {X = 0, Y = 0}, Maximum = {X = 1, Y = 0}})
        s:SetAlignment({X = 0, Y = 0})
        s:SetPosition({X = C.LINE_INSET, Y = at.Y}) -- stretched across: X is the left margin, the size's X the right one
        s:SetSize({X = C.LINE_INSET, Y = 1})
        slot:SetPosition({X = at.X, Y = at.Y + C.LINE_SHIFT})
        return {line = line, counts = counts, at = at}
    end
    local function dropLine(l)
        if not l then return end
        if valid(l.line) then read(function() l.line:RemoveFromParent() end) end
        if valid(l.counts) then read(function() l.counts.Slot:SetPosition(l.at) end) end
    end
    -- The missions moved under the base's name; nil when the panel is not as known, the missions then left in place.
    local function moveMissions(panel, toggle)
        local all = read(function() return panel.VerticalBox_All end)
        local missions = read(function() return panel.Overlay_SimpleInfoToggle_01 end)
        local outer = valid(missions) and read(function() return missions:GetParent() end)
        if not (kind(all) == 'VerticalBox' and kind(outer) == 'VerticalBox'
            and full(read(function() return toggle:GetParent() end)) == full(all)) then return end
        local m = {widget = missions, outer = outer, props = slotOf(missions), after = nextOf(outer, missions)}
        missions:RemoveFromParent()
        insert(all, missions, {pad = {Left = 0, Top = 4, Right = 0, Bottom = 0}}, toggle)
        m.dots = hideDots(missions)
        return m
    end
    local function returnMissions(m)
        for _, d in ipairs(m and m.dots or {}) do
            if valid(d.widget) and type(d.visibility) == 'number' then read(function() d.widget:SetVisibility(d.visibility) end) end
        end
        if not (m and valid(m.widget) and valid(m.outer)) then return end
        read(function() m.widget:RemoveFromParent() end)
        local after = m.after
        if after and full(read(function() return after:GetParent() end)) ~= full(m.outer) then after = nil end
        insert(m.outer, m.widget, m.props, after)
    end
    -- A placement reader may move CampName alone on this layout. Advertise
    -- only after the counts and divider are in the header and the missions
    -- and work are separate siblings. A different layout keeps the old name.
    local buildNumber = 0
    local function splitReady(k)
        if not k.line or not k.missions or kind(k.toggle) ~= 'VerticalBox' then return false end
        local all = k.panel.VerticalBox_All
        local camp = full(k.line.line:GetParent())
        return camp and camp == full(all:GetChildAt(0))
            and camp == full(k.line.counts:GetParent())
            and full(all) == full(k.toggle:GetParent())
            and full(k.toggle) == full(k.panel.VerticalBox_SimpleInfoToggle_01)
            and full(k.missions.widget) == full(all:GetChildAt(1))
            and full(k.toggle) == full(all:GetChildAt(2))
    end
    -- If the game rebuilds part of a live HUD, keep the collapsed holder
    -- rooted under Work until the header can safely move on its own again.
    -- The same v1 reader then falls back without any new widgets or signals.
    local function syncPlacement(k)
        if not k.advertised or not valid(k.holder) then return end
        local parent = k.holder:GetParent()
        local work = k.sections.Work.box
        if not valid(work) or (valid(parent) and full(parent) ~= full(k.toggle) and full(parent) ~= full(work)) then return end
        local to = read(function() return splitReady(k) end) and k.toggle or work
        if full(parent) ~= full(to) then
            if valid(parent) then k.holder:RemoveFromParent() end
            to:AddChildToVerticalBox(k.holder)
        end
    end
    local refused = {}
    local function build(canvas, panel, name)
        local toggle = read(function() return panel.VerticalBox_SimpleInfoToggle_01 end)
        local titleFrom, rowFrom = T.named(panel, 'Text_TaskTitle'), T.named(panel, 'Text_TaskDetail_Base_1')
        local warnFrom = read(function() return panel.Text_BedInsufficient end)
        local game = {}
        for i, n in ipairs(GAME) do game[i] = read(function() return panel[n] end) end
        local ok = valid(toggle) and titleFrom and rowFrom and valid(game[1]) and valid(game[2]) and valid(game[3])
        if not ok then
            if not refused[name] then refused[name] = true; E.log('Base card: the base panel is not as expected, the game\'s is kept') end
            return
        end
        buildNumber = buildNumber + 1
        local id = string.format('%x%04x', os.time() % 0x10000, math.random(0, 0xFFFF))
        local tag = 'GG_Card_' .. id .. '_'
        local tree = canvas.WidgetTree
        local function native(class, n, exactName)
            local w = StaticConstructObject(StaticFindObject('/Script/UMG.' .. class), tree, FName(exactName or tag .. n))
            assert(valid(w), 'Cannot create ' .. n)
            return w
        end
        local k = {panel = panel, name = name, toggle = toggle, game = game, props = {}, sections = {}}
        for i, w in ipairs(game) do k.props[i] = slotOf(w) end
        -- A section: the band with its title and a value on the right, then its rows.
        local function section(key, count, valueFrom, icons)
            local box = native('VerticalBox', key)
            local head = native('Overlay', key .. 'Head')
            local band = native('Image', key .. 'Band')
            band:SetColorAndOpacity(T.BAND)
            read(function() band:SetBrushSize({X = 336, Y = 22}) end)
            local b = head:AddChildToOverlay(band); b:SetHorizontalAlignment(0); b:SetVerticalAlignment(0)
            local line = native('HorizontalBox', key .. 'HeadLine')
            local title = T.text(canvas, titleFrom, tag .. key .. 'Title')
            local right = T.text(canvas, titleFrom, tag .. key .. 'Right')
            local a = line:AddChildToHorizontalBox(title); a:SetSize({SizeRule = 1, Value = 1}); a:SetVerticalAlignment(2)
            local c = line:AddChildToHorizontalBox(right); c:SetHorizontalAlignment(3); c:SetVerticalAlignment(2)
            local l = head:AddChildToOverlay(line); l:SetHorizontalAlignment(0); l:SetVerticalAlignment(2)
            l:SetPadding({Left = 8, Top = 2, Right = 8, Bottom = 2})
            box:AddChildToVerticalBox(head)
            local list = native('VerticalBox', key .. 'Rows')
            box:AddChildToVerticalBox(list):SetPadding({Left = 8, Top = 3, Right = 8, Bottom = 4})
            local rows = {}
            for i = 1, count do
                local row = native('HorizontalBox', key .. 'Row' .. i)
                local icon = icons and native('Image', key .. 'Icon' .. i)
                if icon then
                    read(function() icon:SetBrushSize({X = C.ICON, Y = C.ICON}) end)
                    local z = row:AddChildToHorizontalBox(icon); z:SetVerticalAlignment(2)
                    z:SetPadding({Left = 0, Top = 0, Right = 4, Bottom = 0})
                    icon:SetVisibility(1)
                end
                local label = T.text(canvas, rowFrom, tag .. key .. 'Label' .. i)
                local value = T.text(canvas, valueFrom or rowFrom, tag .. key .. 'Value' .. i)
                local x = row:AddChildToHorizontalBox(label); x:SetSize({SizeRule = 1, Value = 1}); x:SetVerticalAlignment(2)
                local y = row:AddChildToHorizontalBox(value); y:SetHorizontalAlignment(3); y:SetVerticalAlignment(2)
                list:AddChildToVerticalBox(row):SetPadding({Left = 0, Top = 1, Right = 0, Bottom = 1})
                row:SetVisibility(1)
                rows[i] = {line = row, icon = icon, label = label, value = value, shown = {}}
            end
            local s = {box = box, title = title, right = right, rows = rows, shown = {}, visible = true}
            k.sections[key] = s
            return s
        end
        for _, w in ipairs(game) do w:RemoveFromParent() end
        k.needs = section('Needs', C.NEED_ROWS, valid(warnFrom) and warnFrom or nil, true)
        k.timers = section('Timers', C.TIMER_ROWS)
        k.work = section('Work', 3)
        for _, key in ipairs({'Needs', 'Timers', 'Work'}) do
            toggle:AddChildToVerticalBox(k.sections[key].box):SetPadding({Left = 0, Top = 4, Right = 0, Bottom = 0})
        end
        k.missions = moveMissions(panel, toggle)
        k.line = baseInfoLine(panel, native)
        -- Publish by attaching the existing collapsed holder last. Restore
        -- removes that same child, so no separate marker can outlive the card.
        local marker = read(function() return splitReady(k) end)
            and string.format('OPK_BaseSplit_v1_a%s%08x', id, buildNumber)
        k.advertised = marker ~= nil
        k.holder = native('VerticalBox', 'Holder', marker)
        k.holder:SetVisibility(1)
        for _, w in ipairs(game) do k.holder:AddChildToVerticalBox(w) end
        toggle:AddChildToVerticalBox(k.holder)
        -- the game's "Pal Work Mode" label: the first text of its block that is not the mode itself
        local function label(x, depth)
            if not valid(x) or depth > 8 then return end
            local n = read(function() return x:GetFName():ToString() end) or ''
            local s = n ~= 'Text_WorkHardType' and n ~= 'Text_AlarmMode' and read(function() return x:GetText():ToString() end)
            if type(s) == 'string' and s ~= '' then return x end
            local count = read(function() return x:GetChildrenCount() end)
            for i = 0, (type(count) == 'number' and count or 0) - 1 do
                local hit = label(read(function() return x:GetChildAt(i) end), depth + 1)
                if hit then return hit end
            end
        end
        k.workLabel = label(game[1], 0)
        K = k
        local said = k.workLabel and read(function() return k.workLabel:GetText():ToString() end)
        E.log('Base card: built in the base panel (needs, timers, work; the game\'s Pal rows kept out of sight); missions '
            .. (k.missions and ('moved under Base Info, ' .. #k.missions.dots .. ' dots hidden') or 'left in place, the panel is not as known')
            .. '; Base Info ' .. (k.line and 'lined' or 'left without a line, not as known') .. '; work title '
            .. (said and ('"' .. said .. '"') or 'the mod\'s'))
        return k
    end
    -- Switched off, or a world left: the game's blocks back where they were, ours taken out.
    local function restore()
        if not K then return end
        local k = K; K = nil
        if not valid(k.toggle) then return end
        if valid(k.holder) then read(function() k.holder:RemoveFromParent() end) end
        for _, s in pairs(k.sections) do if valid(s.box) then read(function() s.box:RemoveFromParent() end) end end
        for i, w in ipairs(k.game) do
            if valid(w) then read(function() w:RemoveFromParent() end); put(k.toggle, w, k.props[i]) end
        end
        returnMissions(k.missions)
        dropLine(k.line)
        E.log('Base card: off, the game\'s base panel is back')
    end
    C.restore = restore
    local function set(w, cache, key, value)
        if cache[key] ~= value then cache[key] = value; w:SetText(FText(value)) end
    end
    -- A row's picture: line.icon shown; line.gap, its place kept empty (a name without one, "N more"); else no place.
    local function picture(r, line)
        local tex = line.icon
        if tex and r.shown.icon ~= line.iconName then
            r.shown.icon = line.iconName
            read(function() r.icon:SetBrushFromTexture(tex, false) end)
            read(function() r.icon:SetBrushSize({X = C.ICON, Y = C.ICON}) end)
        end
        local v = tex and 3 or line.gap and 2 or 1
        if r.shown.iconVis ~= v then r.shown.iconVis = v; r.icon:SetVisibility(v) end
    end
    local function fill(s, title, right, lines)
        set(s.title, s.shown, 'title', title)
        set(s.right, s.shown, 'right', right or '')
        for i, r in ipairs(s.rows) do
            local line = lines[i]
            if line then
                set(r.label, r.shown, 'label', line[1])
                set(r.value, r.shown, 'value', line[2] or '')
                if r.icon then picture(r, line) end
                if not r.on then r.on = true; r.line:SetVisibility(3) end
            elseif r.on then
                r.on = false; r.line:SetVisibility(1)
            end
        end
    end
    local function showSection(s, on)
        if s.visible ~= on then s.visible = on; s.box:SetVisibility(on and 3 or 1) end
    end

    -- Each second, from src/base_timers.lua's tick: the card kept in the live panel. Returns true while the card shows (the
    -- panel on screen), so the timers list under the quest tracker stays hidden.
    function C.update(canvas, items, on)
        local panel = read(function() return canvas.WBP_IngameMenu_Task_Simple end)
        if not valid(panel) then restore(); return false end
        local name = read(function() return panel:GetFullName() end)
        if K and (K.name ~= name or not valid(K.toggle)
            or full(K.toggle) ~= full(panel.VerticalBox_SimpleInfoToggle_01)) then restore() end
        if not on then restore(); return false end
        if K then syncPlacement(K)
        elseif not build(canvas, panel, name) then return false end
        if read(function() return panel:IsVisible() end) ~= true then return false end
        local t = E.texts()
        local now = os.time()
        if now - base.at >= T.SEARCH_S or not valid(base.model) then base = {at = now, model = nearestBase(canvas)} end
        local list = valid(base.model) and pals(base.model) or {}
        -- Needs you
        local needs, lines = C.needs(list), {}
        for i, n in ipairs(needs) do
            if n.reason == 'more' then lines[i] = {string.format(t.timersMore, n.value), '', gap = true}
            else
                local why = n.reason == 'sick' and sickName(panel, n.value, t) or n.reason == 'injured' and t.cardInjured
                    or n.reason == 'hungry' and t.cardHungry or string.format(t.cardSan, n.value)
                local tex, texName = iconOf(n.pal)
                lines[i] = {nameOf(panel, n.pal), why, icon = tex, iconName = texName, gap = true}
            end
        end
        if #lines == 0 then lines[1] = {string.format(t.cardAllFine, #list), ''} end
        local count = 0
        for _, p in ipairs(list) do if C.need(p) then count = count + 1 end end
        fill(K.needs, t.cardNeeds, count > 0 and tostring(count) or '', lines)
        -- Base timers
        local rows = T.rows(items, C.TIMER_ROWS)
        lines = {}
        for i, r in ipairs(rows) do lines[i] = {T.words(r, t)} end
        fill(K.timers, t.timersTitle, '', lines)
        showSection(K.timers, #rows > 0)
        -- Work
        local w = C.work(list)
        lines = {{t.cardWorking, tostring(w.working)}, {t.cardIdle, tostring(w.idle)}}
        if w.asleep > 0 then lines[3] = {t.cardAsleep, tostring(w.asleep)} end
        local mode = read(function() return panel.Text_WorkHardType:GetText():ToString() end) or ''
        local title = K.workLabel and read(function() return K.workLabel:GetText():ToString() end) or t.cardWork
        fill(K.work, title, mode, lines)
        return true
    end
    -- A world being left: its widgets die with it.
    function C.forget() K, base = nil, {at = -math.huge} end
    return C
end
