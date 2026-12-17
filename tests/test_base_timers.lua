-- Base timers (src/base_timers.lua): the rows from what the game holds, then the list drawn on a fake engine under the base
-- panel of the HUD's live canvas. Run: lua tests/test_base_timers.lua ./
local root = arg[1] or './'
local Texts = dofile(root .. 'src/texts.lua')

-- A fake engine -------------------------------------------------------------------------------------------------------
local all = {}           -- class name -> list of objects FindAllOf returns
local constructed = {}   -- every widget made, in order
local logs = {}
local function obj(t)
    t = t or {}; t.alive = true
    function t:IsValid() return self.alive end
    function t:HasAnyFlags() return false end
    if not t.GetFullName then function t:GetFullName() return self.full or ('Obj ' .. tostring(self)) end end
    return t
end
local function slot() -- a panel slot: records what is set on it
    local s = {}
    setmetatable(s, {__index = function(_, k) return function(self, v) self[k .. 'Value'] = v end end})
    return s
end
local function widget(class, name)
    local w = obj({class = class, name = name, children = {}, visibility = 4, calls = 0})
    function w:SetVisibility(v) self.visibility = v end
    function w:SetText(t) self.text = t.value; self.calls = self.calls + 1 end
    function w:SetFont(f) self.font = f end
    function w:SetColorAndOpacity(c) self.color = c end
    function w:SetShadowOffset() end
    function w:SetShadowColorAndOpacity() end
    function w:SetWidthOverride(v) self.width = v end
    function w:SetBrushResourceObject(r) self.resource = r end
    function w:SetBrushTintColor(c) self.tint = c.SpecifiedColor end
    function w:SetBrushSize(v) self.brushSize = v end
    function w:SetBlurStrength(v) self.blur = v end
    function w:AddChild(c) self.children[#self.children + 1] = c; c.parent = self; return slot() end
    for _, m in ipairs({'AddChildToVerticalBox', 'AddChildToHorizontalBox', 'AddChildToOverlay'}) do
        w[m] = function(self, c) return self:AddChild(c) end
    end
    return w
end
_G.FName = function(s) return s end
_G.FText = function(s) return {value = s} end
_G.StaticFindObject = function(path) return {path = path} end
_G.StaticConstructObject = function(class, outer, name)
    local w = widget(class.path:match('UMG%.(%w+)'), name); w.outer = outer
    constructed[#constructed + 1] = w
    return w
end
_G.FindAllOf = function(class) return all[class] end

local function guid(n) return {A = n, B = 0, C = 0, D = 0} end
local GUILD, OTHER = 7, 8
-- The HUD: its stack, the base panel with the two texts the list copies
local function canvas(full)
    local c = obj({full = full, WidgetTree = {}})
    local stack = widget('VerticalBox', 'VerticalBox')
    local panel = widget('WBP_IngameMenu_Task_Simple_C', 'WBP_IngameMenu_Task_Simple')
    -- the game does not make its texts variables: they are found in the panel's tree, by name (seen in game, 16 Dec 2026)
    local function node(fname, kids, extra)
        local n = obj(extra or {})
        function n:GetFName() return {ToString = function() return fname end} end
        if kids then
            function n:GetChildrenCount() return #kids end
            function n:GetChildAt(i) return kids[i + 1] end
        end
        return n
    end
    panel.titleBox = {node('HorizontalBox_3', {}), node('Text_TaskTitle', nil, {Font = 'title font', ColorAndOpacity = 'cream'}),
        node('VerticalBox_TaskDetail', {node('Text_TaskDetail_Base_1', nil, {Font = 'row font', ColorAndOpacity = 'white'})})}
    -- the mission section's blur, backdrop and band of tiles (seen in game), the list copies them
    local function image(fname, picture)
        return node(fname, nil, {Brush = {ResourceObject = picture, TintColor = {SpecifiedColor = {R = 1, G = 1, B = 1, A = 0.8}},
            ImageSize = {X = 26, Y = 22}}, ColorAndOpacity = {R = 1, G = 1, B = 1, A = 1}})
    end
    panel.sectionBox = {node('BackgroundBlur', nil, {BlurStrength = 5}), image('Image_MissionBase', 'mission base'),
        node('TaskDetailCanvas', panel.titleBox)}
    table.insert(panel.titleBox, 1, node('HorizontalBox_3', {image('Image_42', 'tile'), image('Image_34', 'tile'), image('Image_35', 'tile')}))
    table.remove(panel.titleBox, 2) -- the empty HorizontalBox_3 placeholder
    panel.WidgetTree = {RootWidget = node('CanvasPanel_0', {node('VerticalBox_0', {node('CampName', {}),
        node('Canvas_TaskDetail', panel.sectionBox)})})}
    panel.Slot = {HorizontalAlignment = 3}
    stack:AddChild(panel)
    c.stack, c.panel = stack, panel
    c.VerticalBox, c.WBP_IngameMenu_Task_Simple = stack, panel -- variables of the canvas (seen in game)
    function c:GetWidgetFromName() error('not callable from Lua (seen in game)') end
    function c:GetOwningPlayer() return {PlayerState = {GuildBelongTo = {GetId = function() return guid(GUILD) end}}} end
    return c
end
local LIVE = 'WBP_QuestAndBaseCampInfoCanvas_C /Engine/Transient.PalGameEngine_1:BP_PalGameInstance_C_1.WBP_PlayerUI_C_1.WidgetTree.WBP_QuestAndBaseCampInfoCanvas'
local TEMPLATE = 'WBP_QuestAndBaseCampInfoCanvas_C /Game/Pal/Blueprint/UI/WBP_PlayerUI.WBP_PlayerUI_C:WidgetTree.WBP_QuestAndBaseCampInfoCanvas'
-- A base of a guild, a machine (incubator or workbench) and its work
local function base(id, group)
    return obj({GetId = function() return guid(id) end, GetGroupIdBelongTo = function() return guid(group) end})
end
local function work(machine, baseId, fields)
    local w = obj({OwnerMapObjectConcreteModelId = machine.InstanceId, BaseCampIdBelongTo = guid(baseId),
        CurrentWorkAmount = fields.cur or 0, RequiredWorkAmount = fields.req or 100, ReplicatedWorkAmountBySec = fields.speed or -1,
        bInProgress = fields.working or false, remain = fields.remain or -1})
    function w:GetRemainWorkPredicateTime() return self.remain end
    return w
end
local nextId = 100
local function incubator() nextId = nextId + 1; return obj({InstanceId = guid(nextId)}) end
local function bench(crafts)
    nextId = nextId + 1
    local b = obj({InstanceId = guid(nextId), crafts = crafts})
    function b:GetRemainCreateNum() return self.crafts end
    function b:IsProductNumInfinite() return self.crafts >= 9999 end
    return b
end
local function station(state, seconds)
    local s = obj({state = state, seconds = seconds})
    function s:GetCurrentState() return self.state end
    function s:GetRemainMissionSeconds() return self.seconds end
    return s
end

local clock = 1000
os.time = function() return clock end
local E = {config = {}, log = function(m) logs[#logs + 1] = m end}
E.valid = function(o) return o ~= nil and type(o) == 'table' and o.IsValid ~= nil and o:IsValid() end
E.util = {read = function(fn) local ok, v = pcall(fn); if ok then return v end end,
    guid = function(g) return table.concat({g.A, g.B, g.C, g.D}, ':') end}
local dedicated, inWorld = false, {obj({})}
E.runtime = {dedicatedServer = function() return dedicated end}
E.objects = {tracked = function(name) assert(name == 'PalTimeManager'); return inWorld end}
local language = 'en'
E.texts = function() return Texts.get(language) end
local T = dofile(root .. 'src/base_timers.lua')(E)

-- 1. The parts without the engine -------------------------------------------------------------------------------------
assert(T.clock(32) == '0:32' and T.clock(724) == '12:04' and T.clock(3900) == '1:05:00' and T.clock(-5) == '0:00' and T.clock(59.6) == '1:00')
-- an egg: the game's time; hatched and left in the incubator: ready; empty: nothing
assert(T.egg(695, 10, 100, true).seconds == 695 and T.egg(-1, 100, 100, false).ready and T.egg(-1, 0, 100, false) == nil)
assert(T.egg(-1, 100, 100, true) == nil, 'a work still in progress is not hatched')
-- a workbench: the craft under way, then the others at the pace now ("~"); nobody working: waiting; nothing queued: nothing
local b = T.bench(3, 20, 300, 10)
assert(b.seconds == 20 + 2 * 30 and b.approx and b.count == 3, 'three crafts: 20 s, then two of 30 s')
assert(T.bench(1, 20, 300, 10).seconds == 20 and not T.bench(1, 20, 300, 10).approx, 'one craft: the game\'s time, exact')
assert(T.bench(1, -1, 300, 10).seconds == 30, 'no predicted time: a whole craft')
assert(T.bench(4, 20, 300, -1).waiting and T.bench(0, 20, 300, 10) == nil and T.bench(nil) == nil)
-- an expedition: under way with its seconds, back; ready to start or idle: nothing
assert(T.expedition(2, 600).seconds == 600 and T.expedition(3, -1).ready and T.expedition(1, -1) == nil and T.expedition(2, -1) == nil)
-- the rows: hatched eggs on one row first, things back, then soonest first, then the benches nobody works at
local rows = T.rows({{kind = 'bench', count = 2, seconds = 90, approx = true}, {kind = 'egg', ready = true}, {kind = 'egg', seconds = 40},
    {kind = 'bench', count = 5, waiting = true}, {kind = 'egg', ready = true}, {kind = 'expedition', ready = true}, {kind = 'egg', seconds = 3700}})
local function line(r) local l, t = T.words(r, Texts.get('en')); return l .. '|' .. t end
local got = {}
for i, r in ipairs(rows) do got[i] = line(r) end
assert(table.concat(got, ',') == 'Egg ×2|Ready,Expedition|Ready,Egg|0:40,Workbench ×2|~1:30,Egg|1:01:40,Workbench ×5|Waiting', table.concat(got, ','))
-- more than six: five rows and "+N more"
local many = {}
for i = 1, 9 do many[i] = {kind = 'egg', seconds = i * 60} end
rows = T.rows(many)
assert(#rows == 6 and line(rows[5]) == 'Egg|5:00' and line(rows[6]) == '+4 more|', line(rows[6]))
assert(#T.rows({}) == 0 and #T.rows(many, 9) == 9 and #T.rows({{kind = 'egg', seconds = 0}}) == 0)
-- every culture has the row words, "+N more" with one number
for _, culture in ipairs(Texts.cultures) do
    local t = Texts.get(culture)
    for _, k in ipairs({'timersTitle', 'timersEgg', 'timersBench', 'timersExpedition', 'timersReady', 'timersWaiting'}) do
        assert(type(t[k]) == 'string' and t[k] ~= '' and not t[k]:find('%', 1, true), culture .. '.' .. k)
    end
    assert(select(2, t.timersMore:gsub('%%d', '')) == 1 and string.format(t.timersMore, 4):find('4', 1, true), culture .. '.timersMore')
end
print('PASS: the rows: clocks as the game writes them, hatched eggs on one row, back or ready next, soonest first, idle benches last, six at most')

-- 2. On the fake engine ------------------------------------------------------------------------------------------------
local live = canvas(LIVE)
local inc1, inc2, inc3, inc4, wb, theirs = incubator(), incubator(), incubator(), incubator(), bench(3), incubator()
local w1 = work(inc1, 1, {remain = 695, cur = 10, req = 100, working = true, speed = 1})
local w2 = work(inc2, 1, {cur = 100, req = 100})
local w3 = work(inc3, 2, {cur = 100, req = 100})
local w4 = work(inc4, 1, {cur = 0, req = 100}) -- empty: nothing
local wbw = work(wb, 1, {remain = 20, req = 300, speed = 10, working = true})
local wt = work(theirs, 9, {remain = 30, cur = 10, req = 100, working = true, speed = 1}) -- another guild's base
local away = station(2, 1800)
local function world()
    all = {WBP_QuestAndBaseCampInfoCanvas_C = {canvas(TEMPLATE), live},
        PalMapObjectHatchingEggModel = {inc1, inc2, inc3, inc4, theirs}, PalMapObjectConvertItemModel = {wb},
        PalBaseCampModel = {base(1, GUILD), base(2, GUILD), base(9, OTHER)},
        PalWorkProgress = {w1, w2, w3, w4, wbw, wt}, PalUIMapObjectCharacterTeamMissionModel = {away, station(1, -1)}}
end
world()
local function list() return live.stack.children[2] end
local function rowsBox() -- size box > overlay > (blur, backdrop, band, list)
    for _, c in ipairs(list().children[1].children) do if c.name:find('List$') then return c end end
end
local function shown()
    local out = {}
    local box = rowsBox()
    for i = 2, #box.children do
        local r = box.children[i]
        if r.visibility ~= 1 then out[#out + 1] = r.children[1].text .. '|' .. r.children[2].text end
    end
    return table.concat(out, ',')
end
T.tick()
assert(#live.stack.children == 2 and list().width == 336, 'the list under the base panel, as wide as it')
assert(list().visibility == 3, 'shown, never in the way of a click')
do -- the look of the game's mission section: its blur, its backdrop 25 units down, its band of tiles, then the rows
    local layers = {}
    for _, c in ipairs(list().children[1].children) do layers[#layers + 1] = c.name:match('_(%a+)$') end
    assert(table.concat(layers, ',') == 'Blur,Back,Band,List', table.concat(layers, ','))
    local o = list().children[1].children
    assert(o[1].blur == 5 and o[2].resource == 'mission base' and o[2].tint.A == 0.8 and o[3].color.A == 0.3 and o[3].brushSize.Y == 22)
end
assert(rowsBox().children[1].text == 'Base timers' and rowsBox().children[1].font == 'title font')
assert(shown() == 'Egg ×2|Ready,Workbench ×3|~1:20,Egg|11:35,Expedition|30:00', shown())
local made = #constructed
-- a second later: the game's times move, nothing is made again, a text unchanged is not written again
clock = clock + 1; w1.remain = 694; wbw.remain = 19
local calls = rowsBox().children[1].calls
T.tick()
assert(#constructed == made and shown() == 'Egg ×2|Ready,Workbench ×3|~1:19,Egg|11:34,Expedition|30:00', shown())
assert(rowsBox().children[1].calls == calls, 'the title is written once')
-- the eggs taken, the bench done, the expedition back: one row each way; an egg put in since shows at the next search
clock = clock + 1; w1.remain = 693; w2.CurrentWorkAmount = 0; w3.CurrentWorkAmount = 0; wb.crafts = 0; away.state = 3
w4.remain, w4.bInProgress = 900, true
T.tick()
assert(shown() == 'Expedition|Ready,Egg|11:33', 'only what had something to show: ' .. shown())
clock = clock + 10; w1.remain = 683; T.tick()
assert(shown() == 'Expedition|Ready,Egg|11:23,Egg|15:00', 'the next search finds the new egg: ' .. shown())
-- nothing running: hidden
w1.remain, w1.bInProgress, w4.remain, w4.bInProgress, away.state = -1, false, -1, false, 1
clock = clock + 10; T.tick()
assert(list().visibility == 1 and #constructed == made, 'nothing runs: hidden, nothing made')
-- the switch off: hidden at once, on again: shown
w1.remain, w1.bInProgress = 300, true
E.config.baseTimers = false; clock = clock + 10; T.tick()
assert(list().visibility == 1, 'off: hidden')
E.config.baseTimers = nil; T.tick()
assert(list().visibility == 3 and shown() == 'Egg|5:00', 'on again: ' .. shown())
-- the player's language, followed at once
language = 'fr'; T.tick()
assert(rowsBox().children[1].text == 'Minuteurs de la base' and shown() == 'Œuf|5:00', shown())
language = 'en'
print('PASS: the list is built once under the base panel, follows the game every second, leaves out other guilds\' bases, hides when nothing runs or when switched off')

-- 3. A new world: the old widgets forgotten, the list built in the new HUD; no world, no dedicated server: nothing ------------
T.forget()
live = canvas(LIVE .. '_2'); world(); clock = clock + 10
T.tick()
assert(#live.stack.children == 2 and #constructed > made, 'built again in the new HUD')
local before = #constructed
inWorld = {}; T.tick()
assert(#constructed == before, 'no world: nothing')
inWorld = {obj({})}; dedicated = true; T.forget(); live = canvas(LIVE .. '_3'); world(); clock = clock + 10
T.tick()
assert(#live.stack.children == 1 and #constructed == before, 'a dedicated server draws nothing')
dedicated = false
-- a HUD without its base panel (another version of the game): nothing drawn, no error
T.forget(); live = canvas(LIVE .. '_4'); live.panel.titleBox[2] = obj({GetFName = function() return {ToString = function() return 'Other' end} end}); world(); clock = clock + 10
T.tick(); clock = clock + 10; T.tick()
assert(#live.stack.children == 1, 'no text to copy: nothing drawn')
local said = 0
for _, m in ipairs(logs) do if m == 'Base timers: the HUD is not as expected, no list (no base panel text)' then said = said + 1 end end
assert(said == 1, 'said once: ' .. said)
local searched = 0
for _, m in ipairs(logs) do if m:find('^Base timers: %d+ works') then searched = searched + 1 end end
assert(searched >= 1 and searched <= 5, 'the search cost logged the first five times only')
-- a panel without the section's layers (another version of the game): the rows on a plain dark backdrop
T.forget(); live = canvas(LIVE .. '_6'); table.remove(live.panel.sectionBox, 1); table.remove(live.panel.sectionBox, 1)
table.remove(live.panel.titleBox, 1); world(); clock = clock + 10
T.tick()
do
    local layers = {}
    for _, c in ipairs(list().children[1].children) do layers[#layers + 1] = c.name:match('_(%a+)$') end
    assert(table.concat(layers, ',') == 'Back,Band,List' and list().children[1].children[1].color.A == 0.45, table.concat(layers, ','))
end
print('PASS: a new world gets a new list; no world, a dedicated server or a HUD of another shape draws nothing')

-- 4. Expedition Timer On-Screen HUD enabled beside GG: its expeditions are left to it; not enabled: nothing changes
T.start('/g/Mods/BaseRangeGrowth/', function(mods, name) assert(mods == '/g/Mods/' and name == 'ExpeditionTimerHUD'); return false end)
assert(T.expeditions == true)
T.start('C:\\g\\Mods\\BaseRangeGrowth\\', function(mods) return mods == 'C:\\g\\Mods\\' end)
assert(T.expeditions == false and logs[#logs]:find('ExpeditionTimerHUD', 1, true), 'the other timer is on: said once')
T.forget(); live = canvas(LIVE .. '_5'); world(); clock = clock + 10
w1.remain, w1.bInProgress, w2.CurrentWorkAmount, w3.CurrentWorkAmount, away.state, away.seconds = 300, true, 0, 0, 2, 1800
T.tick()
assert(shown() == 'Egg|5:00', 'no expedition row: ' .. shown())
print('PASS: with Expedition Timer On-Screen HUD enabled, the expeditions are left to it')
