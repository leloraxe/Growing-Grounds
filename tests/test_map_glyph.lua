-- The base's glyph in place of its world map icon (src/map_glyph.lua; PK, 16 Dec 2026): which base an icon shows, what it
-- wears (kept for the session when the Palbox is out of reach), the glyph laid over the icon image's own box, made once, its
-- picture set when it changes, in the game icon's own tint; the game's icon made see-through under it and seen again whenever
-- the glyph goes (none, a picture not in yet, the switches off); nothing on a dedicated server.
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
    local image = obj('Image', {ColorAndOpacity = {R = 0.9, G = 0.8, B = 0.7, A = 1}, opacitySets = 0})
    function image:SetRenderOpacity(v) self.opacity = v; self.opacitySets = self.opacitySets + 1 end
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
local glyphOf, colourOf = {}, {}
local texture = {}
local config = {}
local E = {config = config, valid = valid, log = function(m) logs[#logs + 1] = m end,
    guard = function(_, fn) local ok, err = pcall(fn); assert(ok, err) end,
    runtime = {dedicatedServer = function() return dedicated end},
    objects = {all = function(name) assert(name == 'WBP_Map_IconCamp_C'); return icons end,
        find = function(path) if path == '/Script/UMG.Image' then return IMAGE end end},
    preview = {palboxes = function() return boxes end},
    glyph = {enabled = function() return on end, of = function(p) return glyphOf[p] end,
        icon = function(shape) return texture[shape] end, fit = function(shape) return shape == 21 and 0.82 or 1 end},
    colors = {of = function(p) return colourOf[p] end, linear = function(i) return {i / 10, 0.5, 1} end}}
E.util = dofile(root .. 'src/util.lua')(E)
E.widgets = dofile(root .. 'src/widgets.lua')(E)
local B = dofile(root .. 'src/map_glyph.lua')(E)
local function tex(name) return obj('Texture', {full = 'Texture ' .. name}) end

local function near(x, y) return math.abs(x - y) < 1e-9 end

-- A base with a glyph in reach: the glyph over its icon's box, the picture over its shadow, in the icon's tint; the game's
-- icon see-through under it. A base with no glyph keeps the game's icon.
local a, b = icon({A = 1, B = 2, C = 3, D = 4}), icon({A = 5, B = 6, C = 7, D = 8})
icons = {a, b}
local boxA, boxB = obj('Palbox'), obj('Palbox')
boxes = {['1:2:3:4'] = boxA, ['5:6:7:8'] = boxB}
glyphOf[boxA], colourOf[boxA] = 3, 7
colourOf[boxB] = 2                      -- GG's colour record, no glyph record: the game's icon
texture[3] = tex('tower_grass')
B.refresh()
assert(#a.canvas.children == 2 and #b.canvas.children == 0, 'a glyph (shadow and picture) on the base with a glyph only')
assert(a.Icon.opacity == 0 and b.Icon.opacity == nil, 'the game\'s icon see-through under the glyph only')
local shadow, picture = a.canvas.children[1], a.canvas.children[2]
local s = picture.Slot.state
assert(s.Anchors.Minimum.X == 0.5 and s.Alignment.X == 0.5 and s.Size.X == 64, 'the icon\'s anchor, centred, its whole side')
-- the icon's top left is (-32, -32) from the anchor: the glyph's centre is the icon's, (0, 0)
assert(near(s.Position.X, 0) and near(s.Position.Y, 0), 'over the icon: ' .. s.Position.X)
assert(near(shadow.Slot.state.Position.X, 1.5) and shadow.Slot.state.ZOrder < s.ZOrder, 'the shadow 1.5 lower right, under it')
assert(picture.state.Texture == texture[3] and shadow.state.Texture == texture[3], 'the glyph\'s picture on both')
assert(picture.state.Color.R == 0.9 and picture.state.Color.B == 0.7 and shadow.state.Color.A == 0.6, 'the picture in the game icon\'s tint, not the base colour; the shadow dark')
assert(picture.state.Visibility == 3 and shadow.state.Visibility == 3, 'shown, never taking the icon\'s click')
assert(picture.outer == a.WidgetTree, 'made in the icon\'s own widget tree')
-- a second pass with nothing changed makes and sets nothing
local count = #made
B.refresh()
assert(#made == count and picture.state.textureSets == 1 and a.Icon.opacitySets == 1, 'made once, its picture set once, the icon covered once')
-- the game changes its icon's tint: the glyph follows
a.Icon.ColorAndOpacity = {R = 0.2, G = 0.4, B = 0.6, A = 1}
B.refresh()
assert(picture.state.Color.R == 0.2 and picture.state.Color.G == 0.4, 'the new tint')
print('PASS: a base with a glyph shows it in place of its map icon, in the icon\'s tint, placed from the icon\'s slot, made and set once')

-- Out of reach: kept as last seen. Then a new glyph in reach: set again. Then none: the game's icon back.
boxes = {}
B.refresh()
assert(picture.state.Visibility == 3, 'out of reach: the glyph stays as last seen')
boxes = {['1:2:3:4'] = boxA}
glyphOf[boxA], colourOf[boxA] = 5, 2
texture[5] = tex('tower_snow')
B.refresh()
assert(picture.state.Texture == texture[5] and picture.state.textureSets == 2 and picture.state.Color.R == 0.2, 'a new glyph, the same tint')
glyphOf[boxA] = 0
B.refresh()
assert(picture.state.Visibility == 1 and shadow.state.Visibility == 1 and a.Icon.opacity == 1, 'no glyph: hidden, the game\'s icon back')
glyphOf[boxA] = 5
B.refresh()
assert(picture.state.Visibility == 3 and a.Icon.opacity == 0, 'back')
-- a picture not imported yet: the game's icon until it is
glyphOf[boxA] = 9
B.refresh()
assert(picture.state.Visibility == 1 and a.Icon.opacity == 1, 'no picture yet: the game\'s icon')
texture[9] = tex('tower_viking')
B.refresh()
assert(picture.state.Visibility == 3 and picture.state.Texture == texture[9] and a.Icon.opacity == 0)
-- (16 Dec) a game picture fills its square: drawn at its share (G.fit), on the same centre; back to 1 after
glyphOf[boxA], texture[21] = 21, tex('claws')
B.refresh()
assert(near(picture.Slot.state.Size.X, 64 * 0.82) and near(shadow.Slot.state.Size.Y, 64 * 0.82), 'the claws at 0.82 of the icon, picture and shadow')
assert(near(picture.Slot.state.Position.X, 0) and picture.Slot.state.Alignment.X == 0.5, 'centred where it was')
glyphOf[boxA] = 9
B.refresh()
assert(picture.Slot.state.Size.X == 64 and picture.state.Texture == texture[9], 'a share of 1: the whole icon again')
print('PASS: out of reach the glyph stays as last seen; a new glyph sets it again; none or a picture not in yet gives the game\'s icon back')

-- A base never seen this session: the game's icon. The glyph switch off: every icon back. A dedicated server: nothing at all.
local c = icon({A = 9, B = 9, C = 9, D = 9})
icons = {a, c}
B.refresh()
assert(#c.canvas.children == 0 and c.Icon.opacity == nil, 'a base never seen: the game\'s icon, untouched')
on = false
B.refresh()
assert(picture.state.Visibility == 1 and a.Icon.opacity == 1, 'glyphs off on this machine: the game\'s icon')
on = true
B.refresh()
assert(picture.state.Visibility == 3 and a.Icon.opacity == 0)
-- the player's own switch (config.lua mapGlyph, the Mod Settings tab): the game's icon while off, the glyph when on
config.mapGlyph = false
B.refresh()
assert(picture.state.Visibility == 1 and a.Icon.opacity == 1, 'mapGlyph off: the game\'s icon')
config.mapGlyph = true
B.refresh()
assert(picture.state.Visibility == 3 and a.Icon.opacity == 0, 'mapGlyph on again: the glyph')
config.mapGlyph = nil
dedicated = true
count = #made
icons = {icon({A = 1, B = 2, C = 3, D = 4})}
B.refresh()
assert(#made == count and icons[1].Icon.opacity == nil, 'a dedicated server makes and touches nothing')
dedicated = false
-- (16 Dec, seen in a test copy) the game's icon fills its canvas, a stretched slot: the glyph takes the icon's box through
-- anchors and offsets. With offsets 4 all round, a point f of the way across is at anchor f, offset 4 (1 - f) - 4 f: the
-- glyph's left edge (f = 0) at anchor 0, offset 4; its right edge (f = 1) at anchor 1, offset -4, so Right = 4: the icon's
-- own box. The shadow moved 1.5 right and down.
local d = icon({A = 1, B = 2, C = 3, D = 4})
d.Icon.Slot.state.Anchors = {Minimum = {X = 0, Y = 0}, Maximum = {X = 1, Y = 1}}
d.Icon.Slot.state.Offsets = {Left = 4, Top = 4, Right = 4, Bottom = 4}
icons = {d}
B.refresh(); B.refresh()
local said = 0
for _, l in ipairs(logs) do if l:find('fills its canvas', 1, true) then said = said + 1 end end
assert(#d.canvas.children == 2 and said == 1, 'a stretched icon: a glyph, its layout said once')
local dp, ds = d.canvas.children[2].Slot.state, d.canvas.children[1].Slot.state
assert(near(dp.Anchors.Minimum.X, 0) and near(dp.Anchors.Maximum.Y, 1), 'anchored as the icon')
assert(near(dp.Offsets.Left, 4) and near(dp.Offsets.Right, 4) and near(dp.Offsets.Top, 4), 'offsets: ' .. dp.Offsets.Left)
assert(near(ds.Offsets.Left, 5.5) and near(ds.Offsets.Right, 2.5), 'the shadow 1.5 lower right')
assert(d.canvas.children[2].state.Visibility == 3 and d.Icon.opacity == 0, 'shown, the game\'s icon under it see-through')
-- a game picture at its share (G.fit) in a stretched box: the claws at 0.82, the same centre
glyphOf[boxA], boxes = 21, {['1:2:3:4'] = boxA}
B.refresh()
assert(near(dp.Anchors.Minimum.X, 0.09) and near(dp.Anchors.Maximum.X, 0.91) and near(dp.Offsets.Left, 3.28), 'the claws at 0.82 of the icon')
glyphOf[boxA], boxes = 9, {}
-- an icon stretched one way only: the game's icon, said once
local h = icon({A = 1, B = 2, C = 3, D = 4})
h.Icon.Slot.state.Anchors = {Minimum = {X = 0.5, Y = 0}, Maximum = {X = 0.5, Y = 1}}
icons = {h}
B.refresh(); B.refresh()
said = 0
for _, l in ipairs(logs) do if l:find('one direction only', 1, true) then said = said + 1 end end
assert(#h.canvas.children == 0 and said == 1 and h.Icon.opacity == nil, 'stretched one way: the game\'s icon, said once')
-- a world left: what was seen is forgotten
B.forget()
icons = {icon({A = 1, B = 2, C = 3, D = 4})}
boxes = {}
B.refresh()
assert(#icons[1].canvas.children == 0, 'another world: nothing kept')
print('PASS: the game\'s icon for a base never seen, with glyphs or mapGlyph off, and on a dedicated server; a stretched icon\'s glyph takes its box')
