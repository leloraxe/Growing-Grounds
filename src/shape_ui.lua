-- Optional pages on the Palbox card. Only the controller can preview or change
-- a base. The small plan is drawn from the same XY geometry as the controller.
return function(E, m, newTitle, titleBox, register, width)
    local K, F, shapes = E.widgets, E.footprint, E.shapes
    local texts = dofile(E.root .. 'src/shape_ui_texts.lua')
    -- Header = title + tabs and gaps. Shape page = two rows of icons,
    -- caption, drawing, legend, rotation, sizing, feedback and actions.
    local M = {header = 28+2+38+8, height = 148+34+194+30+44+48+38+48}
    local names = F.names()
    local known = {}
    for _, id in ipairs(names) do known[id] = true end
    local sizes = {'equal', 'enclose', 'inside'}
    local tabs = {'color', 'glyph', 'shape'}
    local ink = {R = 0.18, G = 0.92, B = 0.9, A = 1}
    local dim = {R = 0.54, G = 0.61, B = 0.65, A = 1}
    local back = {R = 0.021, G = 0.054, B = 0.084, A = 1}
    local read = E.util.read
    local clock = E.clock or os.time
    local function copy(c) return {shape = c.shape, angle = c.angle, sizing = c.sizing} end
    local function same(a, b)
        return a and b and a.shape == b.shape and a.angle == b.angle and a.sizing == b.sizing
    end
    local function show(w, value)
        w:SetVisibility(value and K.SelfHitTestInvisible or K.Collapsed)
    end
    local function discard(P)
        if P.draft then
            P.draft = nil
            read(shapes.cancel)
        end
        P.message, P.drawn, P.pending, P.blocked = nil, nil, nil, nil
    end
    function M.close(S)
        local P = S.custom
        if P and P.tab then
            discard(P)
            P.tab, P.original, P.key = nil, nil, nil
        end
    end
    function M.options(base)
        if not E.valid(base) then return end
        local c = read(function() return shapes.options(base) end)
        if type(c) ~= 'table' or not known[c.shape] or type(c.angle) ~= 'number'
                or math.abs(c.angle) >= math.huge or c.angle ~= c.angle then return end
        if not read(function() return F.new(c.shape, c.radius, c.sizing, c.angle) end) then return end
        local snapshot = copy(c)
        snapshot.canEdit, snapshot.radius, snapshot.price = c.canEdit == true, c.radius, c.price
        return snapshot
    end

    local function image(S, canvas, color, x, y, w, h)
        local img = m.native(S, 'Image')
        img:SetColorAndOpacity(color)
        img:SetVisibility(K.HitTestInvisible)
        local slot = canvas:AddChildToCanvas(img)
        slot:SetAlignment({X = 0.5, Y = 0.5})
        if x then
            slot:SetPosition({X = x, Y = y})
            slot:SetSize({X = w, Y = h})
        end
        return {img = img, slot = slot}
    end
    -- Curves only need a few chords at icon size. Always retain the ends of
    -- long straight runs (rounded rectangle and capsule). Reuse the large
    -- plan's segments while rotating, hiding unused ones on simpler shapes.
    local function outline(S, canvas, pool, path, x, y, scale, step)
        local points, previousLong = {}, false
        for i, p in ipairs(path) do
            local q = path[i % #path + 1]
            local long = ((p[1]-q[1])^2 + (p[2]-q[2])^2) * scale^2 > 8^2
            if #path <= 8 or (i-1) % step == 0 or long or previousLong then points[#points+1] = p end
            previousLong = long
        end
        for i, p in ipairs(points) do
            local q = points[i % #points + 1]
            local dx, dy = (q[1]-p[1])*scale, (q[2]-p[2])*scale
            local line = pool[i] or image(S, canvas, ink)
            pool[i] = line
            line.slot:SetSize({X = math.sqrt(dx*dx + dy*dy) + 1, Y = 2.5})
            line.slot:SetPosition({X = x + p[1]*scale + dx/2, Y = y + p[2]*scale + dy/2})
            line.img:SetRenderTransformAngle(math.deg(math.atan(dy, dx)))
            line.img:SetVisibility(K.HitTestInvisible)
        end
        for i = #points+1, #pool do pool[i].img:SetVisibility(K.Collapsed) end
    end
    local function line(S, parent, name, height)
        local label = newTitle(S, name)
        local box = titleBox(S, label, width)
        box:SetHeightOverride(height)
        parent:AddChildToVerticalBox(box)
        return label
    end
    local function row(S, parent, gap)
        local box = m.native(S, 'HorizontalBox')
        parent:AddChildToVerticalBox(box):SetPadding({Top = gap, Bottom = 0, Left = 0, Right = 0})
        return box
    end
    local function button(S, P, parent, id, w, h, icon)
        local swatch = register(S, id)
        swatch:SetColor(back)
        local overlay = m.native(S, 'Overlay')
        local frame = m.native(S, 'Image')
        frame:SetColorAndOpacity(K.ORANGE)
        local function layer(child, pad)
            local slot = overlay:AddChildToOverlay(child)
            slot:SetHorizontalAlignment(K.Fill)
            slot:SetVerticalAlignment(K.Fill)
            slot:SetPadding({Top = pad, Bottom = pad, Left = pad, Right = pad})
        end
        layer(frame, 0)
        layer(swatch, 2)
        if icon then
            local canvas = m.native(S, 'CanvasPanel')
            canvas:SetVisibility(K.HitTestInvisible)
            local shape = F.new(id, 1, 'inside', 0)
            outline(S, canvas, {}, shape:outline(), w/2, 24, 17, 8)
            layer(canvas, 0)
        end
        local label = newTitle(S, 'Base_' .. id)
        local text = titleBox(S, label, w-10)
        text:SetVisibility(K.HitTestInvisible)
        local slot = overlay:AddChildToOverlay(text)
        slot:SetHorizontalAlignment(K.Center)
        slot:SetVerticalAlignment(icon and K.Bottom or K.Center)
        if icon then slot:SetPadding({Top = 0, Bottom = 4, Left = 0, Right = 0}) end
        read(function() label.Slot:SetHorizontalAlignment(K.Center) end)
        local box = m.sized(S, overlay, w, h)
        parent:AddChildToHorizontalBox(box):SetPadding({Top = 0, Bottom = 0, Left = 0, Right = 4})
        P.buttons[id] = {swatch = swatch, label = label, box = box, frame = frame}
    end
    local function build(S, P)
        local root = P.content
        for n = 1, #names, 5 do
            local r = row(S, root, n == 1 and 0 or 4)
            for i = n, n+4 do button(S, P, r, names[i], 67, 72, true) end
        end
        P.caption = line(S, root, 'PlanCaption', 34)
        P.plan = m.native(S, 'CanvasPanel')
        P.lines = {}
        root:AddChildToVerticalBox(m.sized(S, P.plan, width, 194))
        image(S, P.plan, back, width/2, 97, width, 194)
        P.dots = {}
        for i = 1, 32 do P.dots[i] = image(S, P.plan, dim) end
        image(S, P.plan, K.ORANGE, width/2, 97, 6, 6)
        P.legend = line(S, root, 'PlanLegend', 30)
        local turn = row(S, root, 6)
        button(S, P, turn, 'left', 76, 38)
        P.angle = newTitle(S, 'Rotation')
        local angle = turn:AddChildToHorizontalBox(titleBox(S, P.angle, width-160))
        angle:SetVerticalAlignment(K.Center)
        read(function() P.angle.Slot:SetHorizontalAlignment(K.Center) end)
        button(S, P, turn, 'right', 76, 38)
        local size = row(S, root, 8)
        for _, id in ipairs(sizes) do button(S, P, size, id, 114, 40) end
        P.status = line(S, root, 'ShapeStatus', 38)
        local actions = row(S, root, 4)
        button(S, P, actions, 'cancel', 174, 44)
        button(S, P, actions, 'apply', 174, 44)
        P.built = true
    end
    local function header(S)
        local P = {buttons = {}, content = S.shapeBox}
        P.title = line(S, S.header, 'CustomizeBase', 28)
        local bar = row(S, S.header, 2)
        for _, id in ipairs(tabs) do button(S, P, bar, id, 114, 38) end
        S.custom = P
        return P
    end
    local function setText(label, text) label:SetText(FText(text)) end
    local function paintPlan(S, P, t, c)
        local radius = P.original.radius
        local shape = F.new(c.shape, radius, c.sizing, c.angle)
        local scale = 90/math.max(shape.reach, radius)
        for i, dot in ipairs(P.dots) do
            local a = i * 2*math.pi/#P.dots
            dot.slot:SetPosition({X = width/2 + math.cos(a)*scale*radius, Y = 97 + math.sin(a)*scale*radius})
            dot.slot:SetSize({X = 3, Y = 3})
        end
        outline(S, P.plan, P.lines, shape:outline(), width/2, 97, scale, 4)
        local area = shape.area / 10000
        setText(P.caption, string.format('%s   ·   %s   %.0f m²   (%d%%)', P.draft and t.preview or t.current,
            t[c.shape], area, math.floor(100*shape.area/(math.pi*radius^2)+0.5)))
        setText(P.legend, string.format(t.legend, radius/100))
        setText(P.angle, t.rotate .. '   ' .. c.angle .. '°')
        setText(P.status, P.message or (not P.original.canEdit and t.readOnly) or (P.draft and t.preview or t.current))
    end
    function M.paint(S, options, colors, glyphs)
        if not options then
            if S.custom and S.custom.visible then
                M.close(S)
                S.custom.visible = false
                show(S.header, false)
                show(S.shapeBox, false)
            end
            return
        end
        local P = S.custom or header(S)
        local allowed = {color = colors, glyph = glyphs, shape = true}
        if S.opened or P.key ~= S.key or not allowed[P.tab] then
            discard(P)
            P.tab, P.key = colors and 'color' or 'shape', S.key
        elseif not same(P.original, options) or options.canEdit ~= P.original.canEdit
                or options.radius ~= P.original.radius or options.price ~= P.original.price then
            discard(P)
        elseif P.pending and clock() >= P.pending then
            P.pending, P.drawn, P.message = nil, nil, P.words.failed
        end
        P.original, P.allowed = options, allowed
        local t = texts.get(E.culture and read(E.culture))
        local drawing = P.tab == 'shape'
        if P.drawn and P.words == t and P.colors == colors and P.glyphs == glyphs then return P.tab end
        if drawing and not P.built then build(S, P) end
        P.visible = true
        show(S.header, true)
        show(S.shapeBox, drawing)
        setText(P.title, t.title)
        for _, tab in ipairs(tabs) do show(P.buttons[tab].box, allowed[tab]) end
        local c = P.draft or options
        for id, b in pairs(P.buttons) do
            setText(b.label, t[id])
            show(b.frame, id == P.tab or id == c.shape or id == c.sizing)
            local enabled = allowed[id] or id == 'cancel' or
                (options.canEdit and not P.pending and (id ~= 'apply' or (P.draft ~= nil and not P.blocked)))
            b.box:SetRenderOpacity(enabled and 1 or 0.44)
        end
        if drawing then paintPlan(S, P, t, c) end
        P.drawn, P.words, P.colors, P.glyphs = true, t, colors, glyphs
        return P.tab
    end
    local function quote(base,current,draft,t)
        local price=shapes.cost(current,draft,current.price)
        if price==0 then return t.free,false end
        local count=read(function() return shapes.balance(base) end)
        if not count then return t.unavailable,true end
        local text=string.format(t.price,price)
        if count<price then return text..' · '..string.format(t.shortfall,price-count),true end
        return text,false
    end
    function M.click(S, base, id)
        local P = S.custom
        if not P or not P.tab or P.key ~= S.key then return false end
        if P.allowed[id] then
            if P.tab ~= id then discard(P); P.tab = id end
            return false
        end
        if P.tab ~= 'shape' then return false end
        if id == 'cancel' then discard(P); return false end
        if P.pending then return false end
        local live = M.options(base)
        if not live or not live.canEdit or not same(live, P.original) or live.radius ~= P.original.radius
                or live.price ~= P.original.price then
            discard(P)
            return false
        end
        local c, t = copy(P.draft or live), P.words
        local apply = id == 'apply'
        if apply then
            if not P.draft then return false end
        elseif id == 'left' or id == 'right' then c.angle = (c.angle + (id == 'left' and -15 or 15)) % 360
        elseif id == 'equal' or id == 'enclose' or id == 'inside' then c.sizing = id
        else c.shape = id end
        -- A saved circle always has the host's default sizing and no rotation.
        if same(c, live) or (c.shape == 'circle' and live.shape == 'circle') then
            discard(P)
            return false
        end
        P.drawn = nil
        if apply then
            local text,blocked=quote(base,live,c,t)
            local wasBlocked=P.blocked
            P.blocked=blocked
            if blocked or wasBlocked then P.message=text; return false end
        end
        local called, ok, msg, pending = pcall(apply and shapes.apply or shapes.preview, base, copy(c), live.price)
        if not called or ok ~= true then
            if not apply then
                P.draft = nil
                read(shapes.cancel)
            end
            P.message = type(msg) == 'string' and msg or t.failed
            return false
        end
        if not apply then
            P.draft=c
            P.message,P.blocked=quote(base,live,c,t)
            return false
        elseif pending then
            -- A sent request is still a draft until the Palbox replicates it.
            P.pending = clock()+8
        else
            discard(P)
        end
        P.message = type(msg) == 'string' and msg or t.current
        return apply
    end
    return M
end
