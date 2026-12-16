-- The base's glyph on its icon on the world map (PK, 15 Dec 2026, on proposal 4: "Unless you make on sub image of said, then
-- yes. (Similar to how bosses has their Alpha icon but instead of the alpha icon its the glyph)"): a small copy of the glyph's
-- picture, in the base's colour over a soft shadow, on the lower right corner of the base's map icon (WBP_Map_IconCamp). Only
-- a base with a glyph (a shape above 0) wears one; the game's icon is left as it is.
--  * From the 1 s timer, while the map has base icons: each icon names its base (its own GetBaseCampId, as the game's blueprint
--    reads it), and the base's Palbox records give the glyph (src/glyph.lua G.of) and the colour (src/colors.lua C.of).
--  * A client holds the records of the Palboxes in its reach only: what a pass reads is kept for the session (seen), so a base
--    out of reach keeps the badge it had when last seen, and a base not seen since the game started has none. A Palbox in
--    reach that carries GG's colour record and no glyph record clears its base's badge.
--  * Every machine but a dedicated server; this machine's glyph switch (G.enabled: the world's and the player's) hides them.
--  * Placed from the icon image's own slot, read when the badge is made (its size and place in the icon's canvas): it follows
--    the game's layout rather than numbers written here. An icon laid out otherwise (a stretched slot) gets none, said once.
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

    -- The badge's two Images (shadow under picture) in the icon image's canvas, at its lower right corner; nil when the icon
    -- is not laid out as expected.
    local function make(icon)
        local image = read(function() return icon.Icon end)
        local slot = E.valid(image) and read(function() return image.Slot end)
        local canvas = E.valid(image) and read(function() return image:GetParent() end)
        if not (E.valid(slot) and E.valid(canvas)) then return once('no icon', 'base map glyph: the base icon has no image in a canvas; no badge') end
        local anchors = read(function() return slot:GetAnchors() end)
        local size = read(function() return slot:GetSize() end)
        local at = read(function() return slot:GetPosition() end)
        local align = read(function() return slot:GetAlignment() end)
        if not (anchors and size and at and align) then return once('no slot', 'base map glyph: the base icon\'s slot could not be read; no badge') end
        local min, max = anchors.Minimum, anchors.Maximum
        if not (min and max and min.X == max.X and min.Y == max.Y and size.X > 0 and size.Y > 0) then
            return once('stretched', 'base map glyph: the base icon is stretched in its canvas; no badge')
        end
        -- the icon's top left, from its anchor point; the badge centred AT of the way across and down it
        local left, top = at.X - align.X * size.X, at.Y - align.Y * size.Y
        local side = math.min(size.X, size.Y) * SHARE
        local S = {screen = icon}
        local parts, slots = {}, {}
        for i, shift in ipairs({1.5, 0}) do
            local w = m.native(S, 'Image')
            w:SetVisibility(K.Collapsed)   -- until its picture is set; then HitTestInvisible, so the icon keeps its click
            local s = canvas:AddChildToCanvas(w)
            s:SetAnchors({Minimum = {X = min.X, Y = min.Y}, Maximum = {X = max.X, Y = max.Y}})
            s:SetAlignment({X = 0.5, Y = 0.5})
            s:SetSize({X = side, Y = side})
            s:SetPosition({X = left + AT * size.X + shift, Y = top + AT * size.Y + shift})
            read(function() s:SetZOrder(100 + i) end)
            parts[i], slots[i] = w, s
        end
        parts[1]:SetColorAndOpacity(SHADOW)
        return {icon = icon, shadow = parts[1], picture = parts[2], slots = slots, side = side}
    end

    local function hide(b)
        for _, w in ipairs({b.shadow, b.picture}) do
            if E.valid(w) and b.shown ~= false then read(function() w:SetVisibility(K.Collapsed) end) end
        end
        b.shown = false
    end
    -- One icon: its badge made once, its picture and tint set when they change.
    local function dress(icon, name, palboxes, context)
        local id = read(function() return icon:GetBaseCampId() end)
        local key = id and read(function() return util.guid(id) end)
        local look = key and wears(key, palboxes)
        local b = badges[name]
        if not (look and look.shape and look.shape > 0) then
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
            local side = b.side * (E.glyph.fit and E.glyph.fit(look.shape) or 1)
            for i, w in ipairs({b.shadow, b.picture}) do
                read(function() w:SetBrushFromTexture(texture, false) end)
                read(function() w.Brush.ImageSize = {X = side, Y = side} end)
                if b.slots and b.slots[i] then read(function() b.slots[i]:SetSize({X = side, Y = side}) end) end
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
            local on = E.glyph and read(E.glyph.enabled)
            local palboxes = on and (read(function() return E.preview.palboxes() end) or {}) or {}
            for i, icon in ipairs(icons) do
                local name = names and names[i] or fullName(icon)
                if name then
                    live[name] = true
                    if on then
                        E.guard('base map glyph', function() dress(icon, name, palboxes, context) end)
                    elseif badges[name] then
                        hide(badges[name])
                    end
                end
            end
        end
        for name in pairs(badges) do if not live[name] then badges[name] = nil end end
    end
    -- A world left: another world's bases are not these.
    function B.forget() seen, badges = {}, {} end
    return B
end
