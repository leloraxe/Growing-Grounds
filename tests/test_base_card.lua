-- Base card (src/base_card.lua): needs and work from the base's Pals, then the card drawn on a fake engine inside the game's
-- base panel, the game's blocks kept out of sight and put back when it is switched off. Run: lua tests/test_base_card.lua ./
local root = arg[1] or './'
local Texts = dofile(root .. 'src/texts.lua')

-- A fake engine -------------------------------------------------------------------------------------------------------
local logs, constructed = {}, {}
local function obj(t)
    t = t or {}; t.alive = true
    function t:IsValid() return self.alive end
    function t:HasAnyFlags() return false end
    if not t.GetFullName then function t:GetFullName() return self.full or ('Obj ' .. tostring(self)) end end
    return t
end
local function slot(child)
    local s = {child = child, IsValid = function() return true end}
    setmetatable(s, {__index = function(_, k) return function(self, v) self[k .. 'Value'] = v end end})
    return s
end
local function widget(class, name)
    local w = obj({class = class, name = name, children = {}, visibility = 4})
    function w:GetFName() local n = self.name; return {ToString = function() return n end} end
    function w:GetClass() local c = self.class; return {GetFName = function() return {ToString = function() return c end} end} end
    function w:GetParent() return self.parent end
    function w:SetVisibility(v) self.visibility = v end
    function w:GetVisibility() return self.visibility end
    function w:SetText(t) self.text = t.value end
    function w:GetText() local s = self.text or ''; return {ToString = function() return s end} end
    function w:SetFont(f) self.font = f end
    function w:SetColorAndOpacity(c) self.color = c end
    function w:SetShadowOffset() end
    function w:SetShadowColorAndOpacity() end
    function w:SetBrushSize() end
    function w:SetBrushFromTexture(tex) self.texture = tex end
    function w:GetChildrenCount() return #self.children end
    function w:GetChildAt(i) return self.children[i + 1] end
    function w:AddChild(c)
        assert(c.parent == nil, (c.name or '?') .. ' already has a parent')
        self.children[#self.children + 1] = c; c.parent = self; c.Slot = slot(c); return c.Slot
    end
    function w:RemoveFromParent()
        local p = self.parent
        if not p then return end
        for i, c in ipairs(p.children) do if c == self then table.remove(p.children, i); break end end
        self.parent = nil
    end
    for _, m in ipairs({'AddChildToVerticalBox', 'AddChildToHorizontalBox', 'AddChildToOverlay'}) do
        w[m] = function(self, c) return self:AddChild(c) end
    end
    return w
end
_G.FName = function(s) return s end
_G.FText = function(s) return {value = s} end
_G.StaticFindObject = function(path)
    if path == '/Script/Pal.Default__PalUIUtility' then return {} end -- GetWorkSickName not callable here: the mod's word
    return {path = path}
end
_G.StaticConstructObject = function(class, outer, name)
    local w = widget(class.path:match('UMG%.(%w+)'), name); constructed[#constructed + 1] = w
    return w
end
_G.FindAllOf = function() return {} end
local function guid(n) return {A = n, B = 0, C = 0, D = 0} end
local GUILD = 7

-- The game's base panel: its simple-info box with the Pal Work Mode block, the Pal rows and the "+N"
local function gameBlock(name, kids)
    local w = widget('CanvasPanel', name)
    for _, k in ipairs(kids or {}) do w:AddChild(k) end
    return w
end
local function panelOf()
    local p = widget('WBP_IngameMenu_Task_Simple_C', 'WBP_IngameMenu_Task_Simple'); p.full = 'Panel A'
    p.visible = true
    function p:IsVisible() return self.visible end
    local label = widget('TextBlock', 'TextBlock_WorkModeLabel'); label.text = 'Pal Work Mode'
    p.Text_WorkHardType = widget('TextBlock', 'Text_WorkHardType'); p.Text_WorkHardType.text = 'Normal Work'
    p.CanvasPanel_Order = gameBlock('CanvasPanel_Order', {gameBlock('HorizontalBox_WorkMode', {label, p.Text_WorkHardType})})
    p.CanvasPanel_WorkerInfo = gameBlock('CanvasPanel_WorkerInfo')
    p.Canvas_RemainPalNum = gameBlock('Canvas_RemainPalNum')
    p.VerticalBox_SimpleInfoToggle_01 = widget('VerticalBox', 'VerticalBox_SimpleInfoToggle_01')
    for i, n in ipairs({'CanvasPanel_Order', 'CanvasPanel_WorkerInfo', 'Canvas_RemainPalNum'}) do
        p.VerticalBox_SimpleInfoToggle_01:AddChild(p[n])
        p[n].Slot.Padding = {Left = 0, Top = i, Right = 0, Bottom = 0}
        p[n].Slot.Size = {SizeRule = 0, Value = 1}; p[n].Slot.HorizontalAlignment = 0; p[n].Slot.VerticalAlignment = 0
    end
    p.Text_TaskDetail_Base_1 = obj({Font = 'row font', ColorAndOpacity = 'white'})
    p.Text_BedInsufficient = obj({Font = 'warn font', ColorAndOpacity = 'red'})
    local title = widget('TextBlock', 'Text_TaskTitle'); title.Font = 'title font'
    -- the base box (its name, then the simple-info box), then the missions, then the supplies
    p.VerticalBox_All = widget('VerticalBox', 'VerticalBox_All')
    -- Base Info: its band, then the counts block (the Pal count inside), placed 24 units down on the CampName canvas
    local count = widget('TextBlock', 'Text_PalNum')
    local counts = gameBlock('CanvasPanel_155', {gameBlock('VerticalBox_156', {count})})
    local camp = gameBlock('CampName', {gameBlock('Overlay_0'), counts})
    function camp:AddChildToCanvas(c) return self:AddChild(c) end
    p.VerticalBox_All:AddChild(camp)
    counts.Slot.at = {X = 0, Y = 24}
    function counts.Slot:GetPosition() return self.at end
    function counts.Slot:SetPosition(v) self.at = v end
    p.camp, p.counts = camp, counts
    p.VerticalBox_All:AddChild(p.VerticalBox_SimpleInfoToggle_01)
    -- under the missions' title, a line with a dot at each end
    local dots = widget('HorizontalBox', 'HorizontalBox_2')
    for _, n in ipairs({'Image_12', 'Image_13', 'Image_14'}) do dots:AddChild(widget('Image', n)) end
    p.dots = dots
    p.Overlay_SimpleInfoToggle_01 = gameBlock('Overlay_SimpleInfoToggle_01', {gameBlock('CanvasPanel_Mission', {title, dots})})
    local outer = widget('VerticalBox', 'VerticalBox_0')
    for _, w in ipairs({gameBlock('CanvasPanel_BaseInfo', {p.VerticalBox_All}), p.Overlay_SimpleInfoToggle_01, gameBlock('CanvasPanel_Resource')}) do
        outer:AddChild(w)
    end
    p.Overlay_SimpleInfoToggle_01.Slot.Padding = {Left = 0, Top = 14, Right = 0, Bottom = 0}
    p.WidgetTree = {RootWidget = gameBlock('CanvasPanel_0', {outer})}
    p.outer = outer
    return p
end
local panel = panelOf()
local canvas = obj({WidgetTree = {}, WBP_IngameMenu_Task_Simple = panel})
local pawn = obj({}); function pawn:K2_GetActorLocation() return {X = 0, Y = 0, Z = 0} end
function canvas:GetOwningPlayer()
    return {Pawn = pawn, PlayerState = {GuildBelongTo = {GetId = function() return guid(GUILD) end}}}
end
function panel:GetOwningPlayer() return canvas:GetOwningPlayer() end

-- The base's Pals
local function pal(name, s)
    local p = obj(s); p.full = 'Param ' .. name
    p.SaveParameter = {CharacterID = {ToString = function() return p.id end}}
    function p:GetWorkerSick() return self.sick or 0 end
    function p:GetPhysicalHealth() return self.health or 0 end
    function p:GetHungerType() return self.hunger or 0 end
    function p:GetSanityValue() return self.san or 100 end
    function p:IsSleeping() return self.asleep == true end
    function p:GetCurrentWorkSuitability() return self.job or 0 end
    local h = obj({palName = name}); function h:TryGetIndividualParameter() return p end
    return p, {Handle = h}
end
local frog, s1 = pal('Croajiro Noct', {job = 2, id = 'KendoFrog_Dark'})
local bushi, s2 = pal('Bushi Noct', {job = 6, hunger = 1, id = 'BOSS_Ronin_Dark'})
local spider, s3 = pal('Tarantriss', {san = 31, id = 'YakushimaMonster001'})
local goat, s4 = pal('Caprity', {asleep = true, id = 'SheepBall'})
local cow, s5 = pal('Mozzarina', {san = 44, id = 'None'})
local function baseModel(x, group, slots)
    local b = obj({WorkerDirector = {CharacterContainer = {SlotArray = slots}}})
    function b:GetTransform() return {Translation = {X = x, Y = 0, Z = 0}} end
    function b:GetGroupIdBelongTo() return guid(group) end
    return b
end
local here = baseModel(500, GUILD, {s1, s2, s3, s4, s5})
local theirs = baseModel(100, 9, {}) -- nearer, another guild's: never this card's
local bases = {theirs, here}

-- The game's Pal row bound for a name: counts its binds
local binds, unbinds = 0, 0
local function rowWidget()
    local r = obj({Text_PalName = widget('TextBlock', 'Text_PalName')})
    function r:BindFromHandle(h) binds = binds + 1; self.Text_PalName.text = h.palName end
    function r:Unbind() unbinds = unbinds + 1 end
    return r
end
local E = {config = {}, log = function(m) logs[#logs + 1] = m end, root = root}
E.valid = function(o) return o ~= nil and type(o) == 'table' and o.IsValid ~= nil and o:IsValid() end
E.util = {read = function(fn) local ok, v = pcall(fn); if ok then return v end end,
    guid = function(g) return table.concat({g.A, g.B, g.C, g.D}, ':') end}
E.objects = {all = function(name) assert(name == 'PalBaseCampModel'); return bases end,
    find = function() return {Create = function(_, owner, class) assert(class == 'row class'); return rowWidget() end} end}
-- The game files: the row's class and the Pals' pictures there are; each picture load counted
local FILES, pictureLoads = {}, 0
for _, f in ipairs({'Normal/T_KendoFrog_Dark_icon_normal', 'Normal/T_Ronin_Dark_icon_normal', 'Normal/Yakushima/T_YakushimaMonster001_icon_normal'}) do
    FILES['/Game/Pal/Texture/PalIcon/' .. f .. '.' .. f:match('[^/]+$')] = true
end
E.widgets = {load = function(path)
    if path:find('WBP_IngameMenu_Task_SimpleList_C', 1, true) then return 'row class' end
    pictureLoads = pictureLoads + 1
    if FILES[path] then return {picture = path:match('%.T_(.-)_icon_normal$')}, path end
end}
local language = 'en'
E.texts = function() return Texts.get(language) end
local clock = 1000
os.time = function() return clock end
local T = dofile(root .. 'src/base_timers.lua')(E)
local C = dofile(root .. 'src/base_card.lua')(E, T)

-- 1. Needs and work, without the engine ---------------------------------------------------------------------------------
local function states(list) local out = {} for i, s in ipairs(list) do out[i] = s end return out end
local needs = C.needs(states({{san = 80}, {hunger = 1}, {san = 31}, {sick = 3}, {health = 1}, {san = 44}}))
local got = {}
for i, n in ipairs(needs) do got[i] = n.reason .. (n.value and (':' .. n.value) or '') end
assert(table.concat(got, ',') == 'sick:3,injured,hungry,more:2', table.concat(got, ','))
needs = C.needs(states({{san = 44}, {san = 31}, {san = 49.9}, {san = 50}}), 9)
got = {}
for i, n in ipairs(needs) do got[i] = n.reason .. ':' .. n.value end
assert(table.concat(got, ',') == 'san:31,san:44,san:49', 'lowest SAN first, 50 is no need: ' .. table.concat(got, ','))
assert(#C.needs({{san = 100}, {}}) == 0)
local paths = C.iconPaths('BOSS_Anubis')
assert(paths[1] == '/Game/Pal/Texture/PalIcon/Normal/T_Anubis_icon_normal.T_Anubis_icon_normal', paths[1])
assert(paths[2] == '/Game/Pal/Texture/PalIcon/Normal/Yakushima/T_Anubis_icon_normal.T_Anubis_icon_normal', paths[2])
assert(C.iconPaths('KendoFrog_Dark')[1]:find('/T_KendoFrog_Dark_icon_normal.', 1, true), 'a Dark Pal keeps its name')
assert(C.iconPaths('None') == nil and C.iconPaths('') == nil and C.iconPaths(nil) == nil, 'no id: no path')
local w = C.work({{job = 2}, {job = 0}, {asleep = true, job = 3}, {}})
assert(w.working == 1 and w.idle == 2 and w.asleep == 1, 'asleep before working; no work is idle')
print('PASS: needs worst first (sick, injured, hungry, then the lowest SAN under 50), four rows at most; work, idle and asleep counted; a Pal\'s picture path from its id')

-- 2. The card in the panel ------------------------------------------------------------------------------------------------
local toggle = panel.VerticalBox_SimpleInfoToggle_01
local function marker()
    local found
    for _, child in ipairs(toggle.children) do
        if child.name:match('^OPK_BaseSplit_') then
            assert(not found and child.name:match('^OPK_BaseSplit_v1_%x+$'), 'one v1 marker with a hex suffix')
            assert(child.class == 'VerticalBox' and child:GetVisibility() == 1 and child:GetParent() == toggle)
            found = child
        end
    end
    return found
end
local function names(box) local t = {} for i, c in ipairs(box.children) do t[i] = c.name:match('^GG_Card_%x+_(%a+)$') or c.name end return table.concat(t, ',') end
local function section(key) for _, c in ipairs(toggle.children) do if c.name:find(key .. '$') then return c end end end
local function read(key)
    local s = section(key)
    local head = s.children[1].children[2] -- band overlay > (band, title line)
    local out = {head.children[1].text .. '|' .. (head.children[2].text or '')}
    for _, row in ipairs(s.children[2].children) do
        local n = #row.children -- a picture first in Needs, then the name and the value
        if row.visibility ~= 1 then out[#out + 1] = row.children[n - 1].text .. '|' .. row.children[n].text end
    end
    return table.concat(out, ',')
end
-- The pictures of the Needs rows shown: the Pal's, "gap" (its place kept), "none" (no place); hidden rows left out.
local function pictures()
    local out = {}
    for _, row in ipairs(section('Needs').children[2].children) do
        local icon = row.children[1]
        if row.visibility ~= 1 then
            out[#out + 1] = icon.visibility == 3 and icon.texture.picture or icon.visibility == 2 and 'gap' or 'none'
        end
    end
    return table.concat(out, ',')
end
local items = {{kind = 'egg', ready = true}, {kind = 'egg', seconds = 695}}
assert(C.update(canvas, items, true) == true, 'the card shows while the panel is on screen')
local first = assert(marker())
assert(names(toggle) == 'Needs,Timers,Work,' .. first.name, 'only the three sections and holder: ' .. names(toggle))
assert(names(panel.VerticalBox_All) == 'CampName,Overlay_SimpleInfoToggle_01,VerticalBox_SimpleInfoToggle_01', 'the missions under the base\'s name: ' .. names(panel.VerticalBox_All))
assert(names(panel.outer) == 'CanvasPanel_BaseInfo,CanvasPanel_Resource', names(panel.outer))
assert(panel.VerticalBox_All.children[2].Slot.SetPaddingValue.Top == 4, 'the missions 4 units under the name, as the card\'s sections')
local function seen(box) local t = {}; for _, c in ipairs(box.children) do t[#t + 1] = c.visibility end; return table.concat(t, ',') end
assert(seen(panel.dots) == '2,4,2', 'the two dots hidden, their place kept; the line stays: ' .. seen(panel.dots))
local line = panel.camp.children[3]
assert(line and line.class == 'Image' and line.Slot.SetPositionValue.Y == 24 and line.Slot.SetSizeValue.Y == 1 and line.Slot.SetPositionValue.X == 3 and line.Slot.SetSizeValue.X == 3
    and line.Slot.SetAnchorsValue.Maximum.X == 1 and line.color.A == 0.16, 'a 1-unit line across Base Info where its counts began')
assert(panel.counts.Slot.at.Y == 28, 'the counts 4 units lower, as the missions\' first row under its line: ' .. panel.counts.Slot.at.Y)
local holder = toggle.children[4]
assert(first == holder and #toggle.children == 4, 'the holder itself signals support')
assert(holder.visibility == 1 and names(holder) == 'CanvasPanel_Order,CanvasPanel_WorkerInfo,Canvas_RemainPalNum', 'the game\'s blocks out of sight')
assert(read('Needs') == 'Needs you|3,Bushi Noct|Hungry,Tarantriss|Low SAN (31),Mozzarina|Low SAN (44)', read('Needs'))
assert(read('Timers') == 'Base timers|,Egg|Ready,Egg|11:35', read('Timers'))
assert(read('Work') == 'Pal Work Mode|Normal Work,Working|2,Idle|2,Asleep|1', 'the game\'s label and mode: ' .. read('Work'))
assert(section('Needs').children[2].children[1].children[3].font == 'warn font', 'a need in the game\'s warning look')
assert(pictures() == 'Ronin_Dark,YakushimaMonster001,gap', 'each Pal\'s picture, the Yakushima folder tried; no id yet, a gap: ' .. pictures())
assert(pictureLoads == 3, 'Ronin, then Yakushima in Normal and its own folder; nothing for None: ' .. pictureLoads)
assert(section('Needs').children[1].children[2].children[1].font == 'title font', 'titles in the missions\' look')
assert(binds == 3 and unbinds == 3, 'three names read, each row unbound: ' .. binds)
-- a second later: nothing made again, names kept
local made = #constructed
bushi.hunger = 0; spider.san = 60; cow.san = 60; panel.Text_WorkHardType.text = 'Work Hard'
clock = clock + 1; C.update(canvas, {}, true)
assert(#constructed == made and binds == 3, 'nothing made, no name read again')
assert(read('Needs') == 'Needs you|,All 5 Pals are fine|', read('Needs'))
assert(pictures() == 'none', 'all fine: no picture place')
-- a Pal whose kind has no picture (a human): its place kept empty, said once, not looked for again
cow.san = 40; cow.id = 'Human_Guard'; C.update(canvas, {}, true); local loads = pictureLoads; C.update(canvas, {}, true)
assert(pictures() == 'gap' and pictureLoads == loads, 'no picture: a gap, not looked for again: ' .. pictures())
local said = 0
for _, m in ipairs(logs) do if m:find('no picture in the game files for Human_Guard', 1, true) then said = said + 1 end end
assert(said == 1, 'said once')
cow.san = 60
assert(section('Timers').visibility == 1, 'no timer: the section is hidden')
assert(read('Work'):find('^Pal Work Mode|Work Hard,'), 'the mode followed: ' .. read('Work'))
-- a sick Pal: the mod's word when the game's name cannot be read, said once
frog.sick = 2; C.update(canvas, {}, true); C.update(canvas, {}, true)
assert(read('Needs') == 'Needs you|1,Croajiro Noct|Sick', read('Needs'))
assert(pictures() == 'KendoFrog_Dark', 'the row\'s picture followed its Pal: ' .. pictures())
said = 0
for _, m in ipairs(logs) do if m:find('sickness name not read', 1, true) then said = said + 1 end end
assert(said == 1, 'said once')
-- the panel off screen (outside a base): the card says so, the timers list takes over
panel.visible = false
assert(C.update(canvas, items, true) == false)
panel.visible = true
-- the player's language
language = 'fr'; C.update(canvas, {}, true)
assert(read('Needs') == 'Besoin de toi|1,Croajiro Noct|Malade', read('Needs'))
language = 'en'
print('PASS: the card in the panel: needs by name with the Pal\'s picture in the game\'s warning look, the timers, the game\'s work mode with the counts; the game\'s blocks kept out of sight')

-- 3. Switched off: the game's blocks back in their order and slots; on again: built again -------------------------------
assert(marker() == first, 'refreshes retain the original marker')
local counts=panel.counts
counts:RemoveFromParent()
C.update(canvas,{},true)
assert(not marker() and first:GetParent()==toggle.children[3], 'split withdrawn while counts are detached')
panel.camp:AddChildToCanvas(counts)
function counts.Slot:SetPosition(v) self.at=v end
function counts.Slot:GetPosition() return self.at end
C.update(canvas,{},true)
assert(marker()==first,'split resumes only once the counts move with CampName again')
C.update(canvas, {}, false)
assert(not marker() and not first:GetParent(), 'the marker leaves with the card')
assert(names(toggle) == 'CanvasPanel_Order,CanvasPanel_WorkerInfo,Canvas_RemainPalNum', names(toggle))
assert(toggle.children[2].Slot.SetPaddingValue.Top == 2 and toggle.children[3].Slot.SetSizeValue.SizeRule == 0, 'their slots as they were')
assert(names(panel.VerticalBox_All) == 'CampName,VerticalBox_SimpleInfoToggle_01', 'the base box as it was: ' .. names(panel.VerticalBox_All))
assert(names(panel.outer) == 'CanvasPanel_BaseInfo,Overlay_SimpleInfoToggle_01,CanvasPanel_Resource', 'the missions back after the base box: ' .. names(panel.outer))
assert(seen(panel.dots) == '4,4,4', 'the dots back: ' .. seen(panel.dots))
assert(#panel.camp.children == 2 and panel.counts.Slot.at.Y == 24, 'Base Info as the game made it')
assert(panel.outer.children[2].Slot.SetPaddingValue.Top == 14, 'with their slot')
C.update(canvas, {}, false)
assert(names(toggle) == 'CanvasPanel_Order,CanvasPanel_WorkerInfo,Canvas_RemainPalNum', 'off twice: nothing moves')
C.update(canvas, {}, true)
local second = assert(marker())
assert(second.name ~= first.name and names(toggle) == 'Needs,Timers,Work,' .. second.name, 'new marker after re-enable')
-- a new world: forgotten, built in the new panel
C.forget()
panel = panelOf(); canvas.WBP_IngameMenu_Task_Simple = panel; function panel:GetOwningPlayer() return canvas:GetOwningPlayer() end
toggle = panel.VerticalBox_SimpleInfoToggle_01
C.update(canvas, {}, true)
local third = assert(marker())
assert(third.name ~= first.name and third.name ~= second.name and names(toggle) == 'Needs,Timers,Work,' .. third.name)
-- a panel of another shape: the game's is kept, said once
C.forget()
panel = panelOf(); panel.Canvas_RemainPalNum = nil; canvas.WBP_IngameMenu_Task_Simple = panel
toggle = panel.VerticalBox_SimpleInfoToggle_01
assert(C.update(canvas, {}, true) == false and C.update(canvas, {}, true) == false)
assert(names(toggle) == 'CanvasPanel_Order,CanvasPanel_WorkerInfo,Canvas_RemainPalNum', 'nothing moved')
said = 0
for _, m in ipairs(logs) do if m:find('not as expected', 1, true) then said = said + 1 end end
assert(said == 1, 'said once')
-- a panel whose missions are not in a vertical box: the card is built, the missions left alone, said in the build line
C.forget()
panel = panelOf(); panel.outer.class = 'CanvasPanel'; canvas.WBP_IngameMenu_Task_Simple = panel
function panel:GetOwningPlayer() return canvas:GetOwningPlayer() end
toggle = panel.VerticalBox_SimpleInfoToggle_01
assert(C.update(canvas, {}, true) == true and names(panel.VerticalBox_All) == 'CampName,VerticalBox_SimpleInfoToggle_01', names(panel.VerticalBox_All))
assert(logs[#logs]:find('missions left in place', 1, true), logs[#logs])
assert(not marker() and names(toggle) == 'Needs,Timers,Work,Holder', 'unknown mission layout stays grouped')
-- The counts are still in CampName, but the header no longer moves on its own as a sibling.
C.restore()
panel = panelOf(); canvas.WBP_IngameMenu_Task_Simple = panel
function panel:GetOwningPlayer() return canvas:GetOwningPlayer() end
toggle = panel.VerticalBox_SimpleInfoToggle_01
local wrapper = gameBlock('WrappedHeader')
panel.VerticalBox_All.children[1] = wrapper
wrapper.parent = panel.VerticalBox_All
panel.camp.parent = nil
wrapper:AddChild(panel.camp)
assert(C.update(canvas, {}, true) and not marker() and names(toggle) == 'Needs,Timers,Work,Holder')
C.restore()
assert(names(toggle) == 'CanvasPanel_Order,CanvasPanel_WorkerInfo,Canvas_RemainPalNum')
print('PASS: one collapsed holder, stable refresh, withdrawal, unique rebuilds and grouped fallback')
print('PASS: switched off the game\'s panel is back as it was; a new world gets a new card; a panel of another shape is left alone; the missions moved under Base Info and back, their two dots hidden and back, a line under Base Info and gone, left alone when not where known')
