-- XY geometry only. The caller supplies the resolved GG radius and Palbox centre.
-- Angles are in degrees, clockwise on a plan where Y increases down the page.
local pi, cos, sin, sqrt, abs, max = math.pi, math.cos, math.sin, math.sqrt, math.abs, math.max
local Footprint = {}
Footprint.__index = Footprint
local shapes = {}
local names = {}

local function add(id, area, reach, contains, vertices)
    names[#names + 1] = id
    shapes[id] = {area = area, reach = reach, contains = contains, vertices = vertices}
end

-- Each unit footprint is tangent to a circle of radius 1.
local function polygon(id, n)
    local normals, vertices = {}, {}
    local reach = 1 / cos(pi / n)
    for i = 1, n do
        local a = pi / 2 + 2 * pi * (i - 1) / n
        normals[i] = {cos(a), sin(a)}
        vertices[i] = {reach * cos(a - pi / n), reach * sin(a - pi / n)}
    end
    add(id, n * math.tan(pi / n), reach, function(x, y)
        for _, normal in ipairs(normals) do
            if x * normal[1] + y * normal[2] > 1 + 1e-10 then return false end
        end
        return true
    end, vertices)
end

local function ellipse(id, halfWidth)
    local vertices = {}
    for i = 0, 127 do
        local a = i * pi / 64
        vertices[i + 1] = {halfWidth * cos(a), sin(a)}
    end
    add(id, pi * halfWidth, halfWidth, function(x, y)
        return (x / halfWidth)^2 + y^2 <= 1 + 1e-10
    end, vertices)
end

local function rectangle(id, halfWidth, corner)
    local w, h = halfWidth - corner, 1 - corner
    local vertices = {}
    for i, sign in ipairs({{1, 1}, {-1, 1}, {-1, -1}, {1, -1}}) do
        for j = 0, corner == 0 and 0 or 32 do
            if not (corner == 1 and j == 32 and i % 2 == 0) then
                local a = (i - 1 + j / 32) * pi / 2
                vertices[#vertices + 1] = {sign[1] * w + corner * cos(a), sign[2] * h + corner * sin(a)}
            end
        end
    end
    add(id, 4 * halfWidth - (4 - pi) * corner^2, sqrt(w*w + h*h) + corner, function(x, y)
        local dx, dy = max(0, abs(x) - w), max(0, abs(y) - h)
        return dx*dx + dy*dy <= (corner + 1e-10)^2
    end, vertices)
end

ellipse('circle', 1)
polygon('square', 4)
polygon('hexagon', 6)
polygon('octagon', 8)
polygon('pentagon', 5)
polygon('triangle', 3)
rectangle('rounded', 1, 0.4)
rectangle('rectangle', 1.5, 0)
ellipse('oval', 1.5)
rectangle('capsule', 1.5, 1)

local function finite(v)
    return type(v) == 'number' and v > -math.huge and v < math.huge
end

function Footprint.names()
    return {table.unpack(names)}
end

function Footprint.new(name, radius, sizing, degrees)
    local shape = assert(shapes[name], 'unknown base shape')
    assert(finite(radius) and radius > 0, 'invalid base radius')
    if degrees == nil then degrees = 0 end
    assert(finite(degrees), 'invalid angle')
    local angle = math.rad(degrees % 360)
    local scale = radius
    if sizing == 'equal' then scale = radius * sqrt(pi / shape.area)
    elseif sizing == 'inside' then scale = radius / shape.reach
    else assert(sizing == 'enclose', 'unknown sizing rule') end
    local area = shape.area * scale^2
    assert(finite(area) and area > 0, 'invalid area')
    return setmetatable({
        shape = shape, scale = scale, c = cos(angle), s = sin(angle),
        area = area, reach = scale * shape.reach
    }, Footprint)
end

function Footprint:contains(dx, dy)
    if not finite(dx) or not finite(dy) then return false end
    local x = (self.c * dx + self.s * dy) / self.scale
    local y = (self.c * dy - self.s * dx) / self.scale
    return self.shape.contains(x, y)
end

-- Curves are sampled for drawing only. Containment uses the exact curve.
function Footprint:outline()
    local path = {}
    for i, v in ipairs(self.shape.vertices) do
        path[i] = {self.scale * (self.c * v[1] - self.s * v[2]),
                   self.scale * (self.s * v[1] + self.c * v[2])}
    end
    return path
end

return Footprint
