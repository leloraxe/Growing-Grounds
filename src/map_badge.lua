-- The base's glyph on its icon on the world map (PK, 15 Dec 2026, on proposal 4: "Unless you make on sub image of said, then
-- yes. (Similar to how bosses has their Alpha icon but instead of the alpha icon its the glyph)"): a small copy of the glyph's
-- picture, in the base's colour over a soft shadow, on the lower right corner of the base's map icon (WBP_Map_IconCamp). Only
-- a base with a glyph (a shape above 0) wears one. The icon itself wears the base's colour (PK, 16 Dec 2026: "the map icon
-- needs to be the color of the base"): the colour its Palbox shows on this machine (src/colors.lua C.tint), the game's own
-- tint back for the teal.
--  * From the 1 s timer, while the map has base icons: each icon names its base (its own GetBaseCampId, as the game's blueprint
--    reads it: a Blueprint output, so UE4SS fills a table given to it with the guid's A-D, and fails without one; seen in a
--    test copy, 16 Dec), and the base's Palbox records give the glyph (src/glyph.lua G.of) and the colour (src/colors.lua C.of).
--  * A client holds the records of the Palboxes in its reach only: what a pass reads is kept for the session (seen), so a base
--    out of reach keeps the badge it had when last seen, and a base not seen since the game started has none. A Palbox in
--    reach that carries GG's colour record and no glyph record clears its base's badge.
--  * Every machine but a dedicated server; this machine's glyph switch (G.enabled: the world's and the player's) hides the
--    badges, its colour switch the icons' colour (C.tint answers the teal then).
--  * Placed from the icon image's own slot, read when the badge is made (its size and place in the icon's canvas): it follows
--    the game's layout rather than numbers written here. The game's base icon fills its canvas (a stretched slot, seen in a
--    test copy 16 Dec): the badge then takes the same share of the icon's box through anchors and offsets, so it needs no
--    pixel size of the canvas. An icon stretched in one direction only gets none, said once.
return function(E)
    local B = {}
    local CLASS = 'WBP_Map_IconCamp_C'
    local SHARE, AT = 0.55, 0.8     -- the badge's side as a share of the icon's; its centre at 80 % across and down the icon
    local SHADOW = {R = 0, G = 0, B = 0, A = 0.6}
    local util = E.util
    local read = util.read
    local K = E.widgets
    local m = K.maker('GG_MapGlyph_')
    local seen = {}          -- base key -> {shape = n, color = index}, for the session
    local badges = {}        -- icon full name -> {icon, picture, shadow, shape, color, texture}
    local tints = {}         -- icon full name -> {image, game = the game's own tint, index = the colour set}
    local told = {}
    local function once(key, text) if not told[key] then told[key] = true; E.log(text) end end
    local function fullName(o) return E.valid(o) and read(function() return o:GetFullName() end) or nil end

    -- What a base wears now: {shape, color, tint} from its Palbox when in reach (kept in seen), else as last seen; nil for
    -- none. shape 0: no glyph (GG's colour record without a glyph record: glyphs off on the server). tint: the colour the
    -- Palbox shows here, 0 for the game's teal.
    local function wears(key, palboxes)
        local palbox = palboxes[key]
        if E.valid(palbox) then
            local shape = read(function() return (E.glyph.of(palbox)) end)
            local color = E.colors and read(function() return (E.colors.of(palbox)) end)
            local tint = E.colors and E.colors.tint and read(function() return (E.colors.tint(palbox)) end)
            if shape or color or tint then seen[key] = {shape = shape or 0, color = color or 0, tint = tint or 0} end
        end
        return seen[key]
    end
    B.wears = wears

    -- The badge's two Images (shadow under picture) in the icon image's canvas, at its lower right corner; nil when the icon
    -- is not laid out as expected. place(slot, share, shift, image) lays one part out at share of the icon's side, its centre
    -- AT of the way across and down the icon, moved shift px right and down.
    local function make(icon)
        local image = read(function() return icon.Icon end)
        local slot = E.valid(image) and read(function() return image.Slot end)
        local canvas = E.valid(image) and read(function() return image:GetParent() end)
        if not (E.valid(slot) and E.valid(canvas)) then return once('no icon', 'base map glyph: the base icon has no image in a canvas; no badge') end
        local anchors = read(function() return slot:GetAnchors() end)
        local min, max = anchors and anchors.Minimum, anchors and anchors.Maximum
        if not (min and max) then return once('no slot', 'base map glyph: the base icon\'s slot could not be read; no badge') end
        local place
        if min.X == max.X and min.Y == max.Y then
            -- at a point: the icon's size and place in pixels
            local size = read(function() return slot:GetSize() end)
            local at = read(function() return slot:GetPosition() end)
            local align = read(function() return slot:GetAlignment() end)
            if not (size and at and align and size.X > 0 and size.Y > 0) then
                return once('no slot', 'base map glyph: the base icon\'s slot could not be read; no badge')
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
            -- size: the badge's edges are two such points, so it is a stretched box too.
            local o = read(function() local m = slot:GetOffsets(); return {L = m.Left, T = m.Top, R = m.Right, B = m.Bottom} end)
            if not (o and o.L and o.T and o.R and o.B) then return once('no slot', 'base map glyph: the base icon\'s slot could not be read; no badge') end
            once('stretched', string.format('base map glyph: the base icon fills its canvas (anchors %.2f %.2f to %.2f %.2f, offsets %.1f %.1f %.1f %.1f): the badge takes a share of its box',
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
            return once('half stretched', 'base map glyph: the base icon is stretched in one direction only; no badge')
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
        return {icon = icon, shadow = parts[1], picture = parts[2], slots = slots, place = place}
    end

    local function hide(b)
        for _, w in ipairs({b.shadow, b.picture}) do
            if E.valid(w) and b.shown ~= false then read(function() w:SetVisibility(K.Collapsed) end) end
        end
        b.shown = false
    end
    -- The icon's own image in the base's colour; the game's tint, read before the first change, back for the teal. Set
    -- again when the game has put its own back (a colour read each pass, while the map is open).
    local function tintIcon(icon, name, index)
        local t = tints[name]
        if not t then
            if index == 0 then return end
            local image = read(function() return icon.Icon end)
            local game = E.valid(image) and read(function()
                local c = image.ColorAndOpacity
                return {R = c.R, G = c.G, B = c.B, A = c.A}
            end)
            if not game then return end
            t = {image = image, game = game, index = 0}
            tints[name] = t
        end
        if not E.valid(t.image) then tints[name] = nil; return end
        local want = t.game
        if index > 0 then
            local l = E.colors.linear(index)
            want = {R = l[1], G = l[2], B = l[3], A = t.game.A}
        end
        local now = read(function() local c = t.image.ColorAndOpacity; return {R = c.R, G = c.G, B = c.B} end)
        if t.index == index and now and math.abs(now.R - want.R) + math.abs(now.G - want.G) + math.abs(now.B - want.B) < 1e-3 then
            return
        end
        t.image:SetColorAndOpacity(want)
        t.index = index
    end
    -- The base an icon shows, as a guid key: GetBaseCampId fills the table it is given.
    local function baseOf(icon)
        local id = read(function() local out = {}; icon:GetBaseCampId(out); return out end)
        return id and id.A ~= nil and read(function() return util.guid(id) end) or nil
    end
    -- One icon: its colour, and its badge made once, its picture and tint set when they change.
    local function dress(icon, name, palboxes, context, glyphsOn)
        local key = baseOf(icon)
        local look = key and wears(key, palboxes)
        if E.colors then tintIcon(icon, name, look and look.tint or 0) end
        local b = badges[name]
        if not (glyphsOn and look and look.shape and look.shape > 0) then
            if b then hide(b) end
            return
        end
        if not b then
            b = make(icon)
            if not b then return end
            badges[name] = b
        end
        if not (E.valid(b.picture) and E.valid(b.shadow)) then badges[name] = nil; return end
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
        if b.color ~= look.color then
            local l = E.colors.linear(look.color)
            b.picture:SetColorAndOpacity({R = l[1], G = l[2], B = l[3], A = 1})
            b.color = look.color
        end
        if b.shown ~= true then
            for _, w in ipairs({b.shadow, b.picture}) do w:SetVisibility(K.HitTestInvisible) end
            b.shown = true
        end
    end

    -- The 1 s pass (Scripts/main.lua). Nothing while the map shows no base icon.
    function B.refresh(context)
        if E.runtime.dedicatedServer() ~= false then return end
        local icons, names = E.objects.all(CLASS)
        local live = {}
        if #icons > 0 then
            local on = E.glyph and read(E.glyph.enabled) or false
            local palboxes = read(function() return E.preview.palboxes() end) or {}
            for i, icon in ipairs(icons) do
                local name = names and names[i] or fullName(icon)
                if name then
                    live[name] = true
                    E.guard('base map glyph', function() dress(icon, name, palboxes, context, on) end)
                end
            end
        end
        for name in pairs(badges) do if not live[name] then badges[name] = nil end end
        for name in pairs(tints) do if not live[name] then tints[name] = nil end end
    end
    -- A world left: another world's bases are not these.
    function B.forget() seen, badges, tints = {}, {}, {} end
    return B
end
