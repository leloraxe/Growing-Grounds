-- The base's glyph on its world map icon (src/map_badge.lua): which base an icon shows, what it wears (kept for the session
-- when the Palbox is out of reach), the badge placed from the icon image's own slot, made once, its picture and tint set when
-- they change, hidden with the glyph switch, and nothing on a dedicated server. The icon itself in the base's colour.
local root = assert(arg[1])
local logs = {}
local function valid(o) return o ~= nil and o.alive ~= false and (type(o) ~= 'table' or o.IsValid == nil or o:IsValid()) end
local serial = 0
local function obj(kind, t)
    t = t or {}
    serial = serial + 1
    t.kind, t.alive, t.full = kind, true, t.full or (kind .. '_' .. serial)
    function t:IsValid() return self.alive end
    function t:GetFullName() return self.full end
    return t
end
local made = {}
-- a widget of UMG: records what is set on it; an Image's slot in a canvas records its layout
local function widget(kind)
    local w = obj(kind, {state = {}, Brush = {}})
    function w:SetVisibility(v) self.state.Visibility = v end
    function w:SetColorAndOpacity(c) self.state.Color = c end
    function w:SetBrushFromTexture(t) self.state.Texture = t; self.state.textureSets = (self.state.textureSets or 0) + 1 end
    made[#made + 1] = w
    return w
end
local function slotOf(state)
    local s = obj('Slot', {state = state or {}})
    function s:SetAnchors(v) self.state.Anchors = v end
    function s:SetAlignment(v) self.state.Alignment = v end
    function s:SetSize(v) self.state.Size = v end
    function s:SetPosition(v) self.state.Position = v end
    function s:SetZOrder(v) self.state.ZOrder = v end
    function s:SetOffsets(v) self.state.Offsets = v end
    function s:GetOffsets() return self.state.Offsets end
    function s:GetAnchors() return self.state.Anchors end
    function s:GetSize() return self.state.Size end
    function s:GetPosition() return self.state.Position end
    function s:GetAlignment() return self.state.Alignment end
    return s
end
StaticConstructObject = function(class, outer, name) local w = widget(class.kind); w.outer = outer; w.name = name; return w end
FName = function(s) return s end
local IMAGE = obj('ImageClass', {kind = 'Image'})
IMAGE.kind = 'Image'
-- a base icon: its Icon image 64 x 64 at the canvas's centre (anchor 0.5, alignment 0.5), the base's guid
local function icon(guid)
    local i = obj('WBP_Map_IconCamp_C', {WidgetTree = {}})
    local canvas = obj('CanvasPanel', {children = {}})
    function canvas:AddChildToCanvas(w) local s = slotOf(); w.Slot = s; self.children[#self.children + 1] = w; return s end
    local image = obj('Image', {ColorAndOpacity = {R = 0.1, G = 0.8, B = 1, A = 0.9}, sets = 0})
    function image:SetColorAndOpacity(c) self.ColorAndOpacity = c; self.sets = self.sets + 1 end
    image.Slot = slotOf({Anchors = {Minimum = {X = 0.5, Y = 0.5}, Maximum = {X = 0.5, Y = 0.5}}, Size = {X = 64, Y = 64},
        Position = {X = 0, Y = 0}, Alignment = {X = 0.5, Y = 0.5}})
    function image:GetParent() return canvas end
    i.Icon, i.canvas, i.guid = image, canvas, guid
    -- a Blueprint output: UE4SS fills the table it is given, and fails without one (seen in a test copy, 16 Dec)
    function i:GetBaseCampId(out)
        assert(type(out) == 'table', 'UFunction expected 1 parameters, received 0')
        for k, v in pairs(self.guid) do out[k] = v end
    end
    return i
end
local dedicated, on = false, true
local icons = {}
local boxes = {}
local glyphOf, colourOf, tintOf = {}, {}, {}
local texture = {}
local E = {valid = valid, log = function(m) logs[#logs + 1] = m end,
    guard = function(_, fn) local ok, err = pcall(fn); assert(ok, err) end,
    runtime = {dedicatedServer = function() return dedicated end},
    objects = {all = function(name) assert(name == 'WBP_Map_IconCamp_C'); return icons end,
        find = function(path) if path == '/Script/UMG.Image' then return IMAGE end end},
    preview = {palboxes = function() return boxes end},
    glyph = {enabled = function() return on end, of = function(p) return glyphOf[p] end,
        icon = function(shape) return texture[shape] end, fit = function(shape) return shape == 21 and 0.82 or 1 end},
    colors = {of = function(p) return colourOf[p] end, tint = function(p) return tintOf[p] end,
        linear = function(i) return {i / 10, 0.5, 1} end}}
E.util = dofile(root .. 'src/util.lua')(E)
E.widgets = dofile(root .. 'src/widgets.lua')(E)
local B = dofile(root .. 'src/map_badge.lua')(E)
local function tex(name) return obj('Texture', {full = 'Texture ' .. name}) end

-- A base with a glyph in reach: its icon wears the badge at the icon's lower right, the picture over its shadow, tinted.
local a, b = icon({A = 1, B = 2, C = 3, D = 4}), icon({A = 5, B = 6, C = 7, D = 8})
icons = {a, b}
local boxA, boxB = obj('Palbox'), obj('Palbox')
boxes = {['1:2:3:4'] = boxA, ['5:6:7:8'] = boxB}
glyphOf[boxA], colourOf[boxA] = 3, 7
colourOf[boxB] = 2                      -- GG's colour record, no glyph record: no badge
texture[3] = tex('tower_grass')
B.refresh()
assert(#a.canvas.children == 2 and #b.canvas.children == 0, 'a badge (shadow and picture) on the base with a glyph only')
local shadow, picture = a.canvas.children[1], a.canvas.children[2]
local s = picture.Slot.state
assert(s.Anchors.Minimum.X == 0.5 and s.Alignment.X == 0.5 and s.Size.X == 64 * 0.55, 'the icon\'s anchor, centred, 55 % of its side')
-- the icon's top left is (-32, -32) from the anchor: the badge's centre 80 % across and down, at (19.2, 19.2)
assert(math.abs(s.Position.X - 19.2) < 1e-9 and math.abs(s.Position.Y - 19.2) < 1e-9, 'at the lower right corner: ' .. s.Position.X)
assert(math.abs(shadow.Slot.state.Position.X - 20.7) < 1e-9 and shadow.Slot.state.ZOrder < s.ZOrder, 'the shadow 1.5 lower right, under it')
assert(picture.state.Texture == texture[3] and shadow.state.Texture == texture[3], 'the glyph\'s picture on both')
assert(picture.state.Color.R == 0.7 and shadow.state.Color.A == 0.6, 'the picture in the base colour, the shadow dark')
assert(picture.state.Visibility == 3 and shadow.state.Visibility == 3, 'shown, never taking the icon\'s click')
assert(picture.outer == a.WidgetTree, 'made in the icon\'s own widget tree')
-- a second pass with nothing changed makes and sets nothing
local count = #made
B.refresh()
assert(#made == count and picture.state.textureSets == 1, 'made once, its picture set once')
print('PASS: a base with a glyph wears the badge on its map icon, placed from the icon\'s slot, made and set once')

-- Out of reach: kept as last seen. Then a new glyph in reach, a new colour: set again. Then Off: hidden.
boxes = {}
B.refresh()
assert(picture.state.Visibility == 3, 'out of reach: the badge stays as last seen')
boxes = {['1:2:3:4'] = boxA}
glyphOf[boxA], colourOf[boxA] = 5, 2
texture[5] = tex('tower_snow')
B.refresh()
assert(picture.state.Texture == texture[5] and picture.state.textureSets == 2 and picture.state.Color.R == 0.2, 'a new glyph and colour')
glyphOf[boxA] = 0
B.refresh()
assert(picture.state.Visibility == 1 and shadow.state.Visibility == 1, 'Off: hidden')
glyphOf[boxA] = 5
B.refresh()
assert(picture.state.Visibility == 3, 'back')
-- a picture not imported yet: hidden until it is
glyphOf[boxA] = 9
B.refresh()
assert(picture.state.Visibility == 1, 'no picture yet: hidden')
texture[9] = tex('tower_viking')
B.refresh()
assert(picture.state.Visibility == 3 and picture.state.Texture == texture[9])
-- (16 Dec) a game picture fills its square: the badge draws it at its share (G.fit), on the same centre; back to 1 after
local side = 64 * 0.55
glyphOf[boxA], texture[21] = 21, tex('claws')
B.refresh()
assert(math.abs(picture.Slot.state.Size.X - side * 0.82) < 1e-9 and math.abs(shadow.Slot.state.Size.Y - side * 0.82) < 1e-9,
    'the claws at 0.82 of the badge, picture and shadow')
assert(math.abs(picture.Slot.state.Position.X - 19.2) < 1e-9 and picture.Slot.state.Alignment.X == 0.5, 'centred where it was')
glyphOf[boxA] = 9
B.refresh()
assert(picture.Slot.state.Size.X == side and picture.state.Texture == texture[9], 'a share of 1: the full badge again')
print('PASS: out of reach the badge stays as last seen; a new glyph or colour sets it again; Off or a picture not in yet hides it')

-- A base never seen this session: none. The glyph switch off: all hidden. A dedicated server: nothing at all.
local c = icon({A = 9, B = 9, C = 9, D = 9})
icons = {a, c}
B.refresh()
assert(#c.canvas.children == 0, 'a base never seen: no badge')
on = false
B.refresh()
assert(picture.state.Visibility == 1, 'glyphs off on this machine: hidden')
on = true
B.refresh()
assert(picture.state.Visibility == 3)
dedicated = true
count = #made
icons = {icon({A = 1, B = 2, C = 3, D = 4})}
B.refresh()
assert(#made == count, 'a dedicated server makes nothing')
dedicated = false
-- (16 Dec, seen in a test copy) the game's icon fills its canvas, a stretched slot: the badge takes the same share of the
-- icon's box through anchors and offsets. With offsets 4 all round, a point f of the way across is at anchor f, offset
-- 4 (1 - f) - 4 f: the badge's left edge (f = 0.8 - 0.275) at anchor 0.525, offset -0.2; its right edge (f = 1.075) at
-- anchor 1.075, offset -4.6, so Right = 4.6. The shadow moved 1.5 right and down.
local d = icon({A = 1, B = 2, C = 3, D = 4})
d.Icon.Slot.state.Anchors = {Minimum = {X = 0, Y = 0}, Maximum = {X = 1, Y = 1}}
d.Icon.Slot.state.Offsets = {Left = 4, Top = 4, Right = 4, Bottom = 4}
icons = {d}
B.refresh(); B.refresh()
local said = 0
for _, l in ipairs(logs) do if l:find('fills its canvas', 1, true) then said = said + 1 end end
assert(#d.canvas.children == 2 and said == 1, 'a stretched icon: a badge, its layout said once')
local dp, ds = d.canvas.children[2].Slot.state, d.canvas.children[1].Slot.state
local function near(a, b) return math.abs(a - b) < 1e-9 end
assert(near(dp.Anchors.Minimum.X, 0.525) and near(dp.Anchors.Maximum.Y, 1.075), 'anchored at its share of the box')
assert(near(dp.Offsets.Left, -0.2) and near(dp.Offsets.Right, 4.6) and near(dp.Offsets.Top, -0.2), 'offsets: ' .. dp.Offsets.Left)
assert(near(ds.Offsets.Left, 1.3) and near(ds.Offsets.Right, 3.1), 'the shadow 1.5 lower right')
assert(d.canvas.children[2].state.Visibility == 3, 'shown')
-- a game picture at its share (G.fit) in a stretched box: the claws at 0.82, the same centre
glyphOf[boxA], boxes = 21, {['1:2:3:4'] = boxA}
B.refresh()
local half = 0.55 * 0.82 / 2
assert(near(dp.Anchors.Minimum.X, 0.8 - half) and near(dp.Anchors.Maximum.X, 0.8 + half), 'the claws at 0.82 of the badge')
glyphOf[boxA], boxes = 9, {}
-- an icon stretched one way only: none, said once
local h = icon({A = 1, B = 2, C = 3, D = 4})
h.Icon.Slot.state.Anchors = {Minimum = {X = 0.5, Y = 0}, Maximum = {X = 0.5, Y = 1}}
icons = {h}
B.refresh(); B.refresh()
said = 0
for _, l in ipairs(logs) do if l:find('one direction only', 1, true) then said = said + 1 end end
assert(#h.canvas.children == 0 and said == 1, 'stretched one way: no badge, said once')
-- The icon in the base's colour (PK, 16 Dec): its image tinted, the game's own tint back for the teal, set again when the
-- game puts its own back, kept out of reach, and with glyphs off.
B.forget()
local e, f = icon({A = 11, B = 0, C = 0, D = 0}), icon({A = 12, B = 0, C = 0, D = 0})
local boxE, boxF = obj('Palbox'), obj('Palbox')
icons, boxes = {e, f}, {['11:0:0:0'] = boxE, ['12:0:0:0'] = boxF}
tintOf[boxE], colourOf[boxE] = 4, 4
colourOf[boxF] = 0                      -- GG's record, the game's teal: the icon is the game's
B.refresh()
local ce = e.Icon.ColorAndOpacity
assert(ce.R == 0.4 and ce.G == 0.5 and ce.B == 1 and ce.A == 0.9, 'the icon in the base colour, the game\'s opacity')
assert(f.Icon.sets == 0, 'a teal base: the game\'s icon untouched')
B.refresh()
assert(e.Icon.sets == 1, 'set once while nothing changes')
e.Icon.ColorAndOpacity = {R = 0.1, G = 0.8, B = 1, A = 0.9}   -- the game puts its own back
B.refresh()
assert(e.Icon.ColorAndOpacity.R == 0.4 and e.Icon.sets == 2, 'set again over the game\'s own')
boxes = {}
B.refresh()
assert(e.Icon.ColorAndOpacity.R == 0.4, 'out of reach: kept as last seen')
on = false
B.refresh()
assert(e.Icon.ColorAndOpacity.R == 0.4, 'glyphs off: the colour stays')
on = true
boxes = {['11:0:0:0'] = boxE}
tintOf[boxE] = nil                      -- the teal again (or this player's colours off)
B.refresh()
local back = e.Icon.ColorAndOpacity
assert(back.R == 0.1 and back.G == 0.8 and back.B == 1 and back.A == 0.9, 'the teal: the game\'s own tint back')
print('PASS: a base icon wears its base\'s colour, the game\'s tint back for the teal, set again over the game\'s, kept out of reach')

-- a world left: what was seen is forgotten
B.forget()
icons = {icon({A = 1, B = 2, C = 3, D = 4})}
boxes = {}
B.refresh()
assert(#icons[1].canvas.children == 0, 'another world: nothing kept')
print('PASS: no badge for a base never seen, none with glyphs off, nothing on a dedicated server; a stretched icon\'s badge at its share of the box')
