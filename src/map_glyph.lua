-- The base's glyph in place of its icon on the world map (PK, 16 Dec 2026: "honesly remove the sub icon, i dont think it looks
-- good, i think your original idea of just replacing the base icon with the glyph was better"; the idea of 15 Dec: "Each base
-- could show its earned glyph as its map icon"). The game's icon image (WBP_Map_IconCamp's Icon) is made see-through, not
-- taken away, so it keeps its place and its click; the glyph's picture is drawn in its box over a soft shadow, in the game
-- icon's own tint (PK did not want the base's colour on the icon, 16 Dec). A base without a glyph keeps the game's icon.
--  * From the 1 s timer, while the map has base icons: each icon names its base (its own GetBaseCampId, as the game's blueprint
--    reads it: a Blueprint output, so UE4SS fills a table given to it with the guid's A-D, and fails without one; seen in a
--    test copy, 16 Dec), and the base's Palbox records give the glyph (src/glyph.lua G.of).
--  * A client holds the records of the Palboxes in its reach only: what a pass reads is kept for the session (seen), so a base
--    out of reach keeps the glyph it had when last seen, and a base not seen since the game started has the game's icon. A
--    Palbox in reach that carries GG's colour record and no glyph record gives its base the game's icon back.
--  * Every machine but a dedicated server; this machine's glyph switch (G.enabled: the host's and the player's) and the
--    player's own config.lua mapGlyph (the Mod Settings tab's row, 16 Dec) give every icon back.
--  * Placed from the icon image's own slot, read when the glyph is made (its size and place in the icon's canvas): it follows
--    the game's layout rather than numbers written here. The game's base icon fills its canvas (a stretched slot, seen in a
--    test copy 16 Dec): the glyph then takes the icon's box through anchors and offsets, so it needs no pixel size of the
--    canvas. An icon stretched in one direction only keeps the game's icon, said once.
return function(E)
    local B = {}
    local CLASS = 'WBP_Map_IconCamp_C'
    local SHARE, AT = 1, 0.5        -- the glyph's side as a share of the icon's; its centre at the icon's
    local SHADOW = {R = 0, G = 0, B = 0, A = 0.6}
    local util = E.util
    local read = util.read
    local K = E.widgets
    local m = K.maker('GG_MapGlyph_')
    local seen = {}          -- base key -> {shape = n, color = index}, for the session
    local drawn = {}        -- icon full name -> {icon, image (the game's), picture, shadow, tint, texture, covered}
    local told = {}
    local function once(key, text) if not told[key] then told[key] = true; E.log(text) end end
    local function fullName(o) return E.valid(o) and read(function() return o:GetFullName() end) or nil end

    -- What a base wears now: {shape, color} from its Palbox when in reach (kept in seen), else as last seen; nil for none.
    local function wears(key, palboxes)
        local palbox = palboxes[key]
        if E.valid(palbox) then
            local shape = read(function() return (E.glyph.of(palbox)) end)
            local color = E.colors and read(function() return (E.colors.of(palbox)) end)
            if shape then
                seen[key] = {shape = shape, color = color or 0}
            elseif color then
                seen[key] = nil   -- GG's records are here, the glyph's is not: no glyph (glyphs off on the server)
            end
        end
        return seen[key]
    end
    B.wears = wears

    -- The glyph's two Images (shadow under picture) in the icon image's canvas, over the icon's box; nil when the icon is not
    -- laid out as expected. place(slot, share, shift, image) lays one part out at share of the icon's side, its centre AT of
    -- the way across and down the icon, moved shift px right and down.
    local function make(icon)
        local image = read(function() return icon.Icon end)
        local slot = E.valid(image) and read(function() return image.Slot end)
        local canvas = E.valid(image) and read(function() return image:GetParent() end)
        if not (E.valid(slot) and E.valid(canvas)) then return once('no icon', 'base map glyph: the base icon has no image in a canvas; the game\'s icon stays') end
        local anchors = read(function() return slot:GetAnchors() end)
        local min, max = anchors and anchors.Minimum, anchors and anchors.Maximum
        if not (min and max) then return once('no slot', 'base map glyph: the base icon\'s slot could not be read; the game\'s icon stays') end
        local place
        if min.X == max.X and min.Y == max.Y then
            -- at a point: the icon's size and place in pixels
            local size = read(function() return slot:GetSize() end)
            local at = read(function() return slot:GetPosition() end)
            local align = read(function() return slot:GetAlignment() end)
            if not (size and at and align and size.X > 0 and size.Y > 0) then
                return once('no slot', 'base map glyph: the base icon\'s slot could not be read; the game\'s icon stays')
            end
            -- the icon's top left, from its anchor point
            local left, top = at.X - align.X * size.X, at.Y - align.Y * size.Y
            local full = math.min(size.X, size.Y)
            place = function(s, share, shift, w)
                local side = full * share
                s:SetAnchors({Minimum = {X = min.X, Y = min.Y}, Maximum = {X = max.X, Y = max.Y}})
                s:SetAlignment({X = 0.5, Y = 0.5})
                s:SetSize({X = side, Y = side})
                s:SetPosition({X = left + AT * size.X + shift, Y = top + AT * size.Y + shift})
                read(function() w.Brush.ImageSize = {X = side, Y = side} end)
            end
        elseif min.X < max.X and min.Y < max.Y then
            -- stretched: the icon is its anchors' box less its offsets (Left, Top in; Right, Bottom in from the far side). A
            -- point f of the way across it is at anchor lo + f (hi - lo) plus offset a (1 - f) - f b, whatever the canvas's
            -- size: the glyph's edges are two such points, so it is a stretched box too.
            local o = read(function() local m = slot:GetOffsets(); return {L = m.Left, T = m.Top, R = m.Right, B = m.Bottom} end)
            if not (o and o.L and o.T and o.R and o.B) then return once('no slot', 'base map glyph: the base icon\'s slot could not be read; the game\'s icon stays') end
            once('stretched', string.format('base map glyph: the base icon fills its canvas (anchors %.2f %.2f to %.2f %.2f, offsets %.1f %.1f %.1f %.1f): the glyph takes its box',
                min.X, min.Y, max.X, max.Y, o.L, o.T, o.R, o.B))
            local function point(f, lo, hi, a, b) return lo + f * (hi - lo), a * (1 - f) - f * b end
            place = function(s, share, shift)
                local f1, f2 = AT - share / 2, AT + share / 2
                local x1, ox1 = point(f1, min.X, max.X, o.L, o.R)
                local x2, ox2 = point(f2, min.X, max.X, o.L, o.R)
                local y1, oy1 = point(f1, min.Y, max.Y, o.T, o.B)
                local y2, oy2 = point(f2, min.Y, max.Y, o.T, o.B)
                s:SetAnchors({Minimum = {X = x1, Y = y1}, Maximum = {X = x2, Y = y2}})
                s:SetAlignment({X = 0, Y = 0})
                s:SetOffsets({Left = ox1 + shift, Top = oy1 + shift, Right = -(ox2 + shift), Bottom = -(oy2 + shift)})
            end
        else
            return once('half stretched', 'base map glyph: the base icon is stretched in one direction only; the game\'s icon stays')
        end
        local S = {screen = icon}
        local parts, slots = {}, {}
        for i, shift in ipairs({1.5, 0}) do
            local w = m.native(S, 'Image')
            w:SetVisibility(K.Collapsed)   -- until its picture is set; then HitTestInvisible, so the icon keeps its click
            local s = canvas:AddChildToCanvas(w)
            place(s, SHARE, shift, w)
            read(function() s:SetZOrder(100 + i) end)
            parts[i], slots[i] = w, s
        end
        parts[1]:SetColorAndOpacity(SHADOW)
        return {icon = icon, image = image, shadow = parts[1], picture = parts[2], slots = slots, place = place}
    end

    -- The game's icon back: the glyph hidden, the icon's image seen again.
    local function hide(b)
        for _, w in ipairs({b.shadow, b.picture}) do
            if E.valid(w) and b.shown ~= false then read(function() w:SetVisibility(K.Collapsed) end) end
        end
        b.shown = false
        if b.covered and E.valid(b.image) then read(function() b.image:SetRenderOpacity(1) end) end
        b.covered = false
    end
    -- The base an icon shows, as a guid key: GetBaseCampId fills the table it is given.
    local function baseOf(icon)
        local id = read(function() local out = {}; icon:GetBaseCampId(out); return out end)
        return id and id.A ~= nil and read(function() return util.guid(id) end) or nil
    end
    -- One icon: its glyph made once, its picture and tint set when they change.
    local function dress(icon, name, palboxes, context)
        local key = baseOf(icon)
        local look = key and wears(key, palboxes)
        local b = drawn[name]
        if not (look and look.shape and look.shape > 0) then
            if b then hide(b) end
            return
        end
        if not b then
            b = make(icon)
            if not b then return end
            drawn[name] = b
        end
        if not (E.valid(b.picture) and E.valid(b.shadow) and E.valid(b.image)) then hide(b); drawn[name] = nil; return end
        local texture = read(function() return (E.glyph.icon(look.shape, context)) end)
        local textureName = fullName(texture)
        if not textureName then hide(b); return end   -- its picture is not in yet: the next pass
        if b.textureName ~= textureName then
            -- a game picture fills its square: drawn at its share (E.glyph.fit), on the same centre, as big as GG's own
            local share = SHARE * (E.glyph.fit and E.glyph.fit(look.shape) or 1)
            for i, w in ipairs({b.shadow, b.picture}) do
                read(function() w:SetBrushFromTexture(texture, false) end)
                if b.slots[i] then read(function() b.place(b.slots[i], share, i == 1 and 1.5 or 0, w) end) end
            end
            b.textureName = textureName
        end
        -- the game icon's own tint, read each pass (the game may change it)
        local tint = read(function() local c = b.image.ColorAndOpacity; return {R = c.R, G = c.G, B = c.B, A = c.A} end)
        local was = b.tint
        if tint and not (was and was.R == tint.R and was.G == tint.G and was.B == tint.B and was.A == tint.A) then
            b.picture:SetColorAndOpacity(tint)
            b.tint = tint
        end
        if b.shown ~= true then
            for _, w in ipairs({b.shadow, b.picture}) do w:SetVisibility(K.HitTestInvisible) end
            b.shown = true
        end
        if not b.covered then
            read(function() b.image:SetRenderOpacity(0) end)   -- see-through: its place and its click stay
            b.covered = true
        end
    end

    -- The 1 s pass (Scripts/main.lua). Nothing while the map shows no base icon.
    function B.refresh(context)
        if E.runtime.dedicatedServer() ~= false then return end
        local icons, names = E.objects.all(CLASS)
        local live = {}
        if #icons > 0 then
            local on = E.config.mapGlyph ~= false and E.glyph and read(E.glyph.enabled)
            local palboxes = on and (read(function() return E.preview.palboxes() end) or {}) or {}
            for i, icon in ipairs(icons) do
                local name = names and names[i] or fullName(icon)
                if name then
                    live[name] = true
                    if on then
                        E.guard('base map glyph', function() dress(icon, name, palboxes, context) end)
                    elseif drawn[name] then
                        hide(drawn[name])
                    end
                end
            end
        end
        for name in pairs(drawn) do if not live[name] then drawn[name] = nil end end
    end
    -- A world left: another world's bases are not these.
    function B.forget() seen, drawn = {}, {} end
    return B
end
