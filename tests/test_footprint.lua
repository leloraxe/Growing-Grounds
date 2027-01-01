local root = assert(arg[1], 'pass the mod root with trailing slash')
local F = dofile(root..'src/footprint.lua')
local R = dofile(root..'src/range.lua')
local pi = math.pi
local function near(a,b,tolerance)
    assert(math.abs(a-b) <= (tolerance or 1e-8), a..' differs from '..b)
end
local cases = 0
for _, name in ipairs(F.names()) do
    for _, mode in ipairs({'inside','equal','enclose'}) do
        for deg = 0, 345, 15 do
            local level = 1 + (deg // 15)
            local r = R.radius(3500,level)
            local shape = F.new(name,r,mode,deg)
            if mode=='equal' then near(shape.area / (pi*r*r),1) end
            if mode=='inside' then near(shape.reach,r) end
            if mode=='enclose' then near(shape.scale,r) end
            assert(shape:contains(0,0) and not shape:contains(0/0,0))
            local path = shape:outline()
            local twiceArea = 0
            for i,v in ipairs(path) do
                local x,y = v[1],v[2]
                local q = path[i%#path+1]
                twiceArea = twiceArea + x*q[2]-y*q[1]
                assert(x*x+y*y <= shape.reach^2 + 1e-5)
                assert(shape:contains(x,y),name)
                assert(not shape:contains(x*1.0001,y*1.0001),name)
                assert(shape:contains((x+q[1])/2,(y+q[2])/2))
            end
            near(twiceArea/2/shape.area,1,0.0005)
            for j=0,71 do
                local a = j*pi/36
                assert(shape:contains(shape.scale*math.cos(a),shape.scale*math.sin(a)))
                local outside = shape.reach*1.001
                assert(not shape:contains(outside*math.cos(a),outside*math.sin(a)))
            end
            cases = cases+1
        end
    end
end
near(F.new('hexagon',1,'enclose').area,2*math.sqrt(3))
near(F.new('square',1,'enclose').area,4)
local square = F.new('square',1,'inside')
assert(not square:contains(.85,0) and square:contains(.85/math.sqrt(2),.85/math.sqrt(2)))
assert(F.new('square',1,'inside',45):contains(.85,0))
for _, bad in ipairs({0, -1, math.huge, 0/0}) do assert(not pcall(F.new,'square',bad,'equal')) end
assert(not pcall(F.new,'typo',1,'equal'))
assert(not pcall(F.new,'circle',1,'typo'))
for _, bad in ipairs({false, '0', math.huge, 0/0}) do assert(not pcall(F.new,'circle',1,'equal',bad)) end
assert(not pcall(F.new,'circle',1e300,'equal'))
assert(not pcall(F.new,'circle',1e-300,'equal'))
assert(not square:contains(math.huge,0))
assert(F.new('square',1,'inside',-315):contains(.85,0))
assert(cases==720)
print('PASS',cases,'shape, size and rotation combinations')
