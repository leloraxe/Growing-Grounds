-- Read-only preflight on Apply. Reserve space through the last upgrade.
return function(E)
    local S = {}
    local function finite(n)
        return type(n)=='number' and n > -math.huge and n < math.huge
    end
    local function positive(n)
        assert(finite(n) and n > 0)
        return n
    end
    local function xy(position)
        local x,y = position.X, position.Y
        assert(finite(x) and finite(y))
        return x+0.0,y+0.0
    end
    -- UE may expose the same FGuid component signed or unsigned.
    local function part(v)
        local n = E.util.int(v)
        assert(n and n >= -0x80000000 and n <= 0xffffffff)
        return n & 0xffffffff
    end
    local function id(g)
        local a,b,c,d = part(g.A),part(g.B),part(g.C),part(g.D)
        if a~=0 or b~=0 or c~=0 or d~=0 then return table.concat({a,b,c,d},':') end
    end
    local function footprint(choice,radius)
        assert(finite(choice.angle))
        return E.footprint.new(choice.shape,radius,choice.sizing,choice.angle)
    end
    -- Even an inscribed shape must leave room for the native circle. Outer
    -- circles deliberately reserve every rotation, including future upgrades.
    function S.reserve(choice)
        return math.max(1,footprint(choice,1).reach)
    end
    local function future(base,choice,reference)
        local radius = positive(reference or E.shapes.radius(base,choice))
        local baseline = positive(E.runtime.baseline(base))
        local policy = E.runtime.policy(base)
        local cap,growth = policy.maxRangeBonusPercent,policy.growthPercentPerLevel
        assert(finite(cap) and cap>=0 and finite(growth) and growth>=0)
        if not E.config.resetToVanilla and growth>0 then baseline = baseline*((100+cap)/100) end
        return positive(math.max(radius,baseline)*S.reserve(choice))
    end

    -- PalWorkProgress has either a static or a cached station location
    -- (pal_rescue.lua). For an uncached station use its exact machine ID
    -- (base_timers.lua) and that machine's world position.
    local function station(work)
        local t = work.Transform
        if not E.valid(t) then return end
        local class = t:GetClass():GetFName():ToString()
        if class=='PalWorkProgressTransformStatic' then return assert(t.Transform.Translation) end
        if class=='PalWorkProgressTransformMapObject' and t.bCached then
            return assert(t.TransformCache.Translation)
        end
    end
    local function members(key,x,y,shape)
        local function inside(at)
            local px,py = xy(at)
            return shape:contains(px-x,py-y)
        end
        local pending = {}
        for _,work in ipairs(E.objects.all('PalWorkProgress')) do
            assert(E.valid(work))
            if not work:HasAnyFlags(0x30) and id(work.BaseCampIdBelongTo)==key then
                local at = station(work)
                if at then
                    if not inside(at) then return false,'Would exclude a workstation' end
                else
                    pending[assert(id(work.OwnerMapObjectConcreteModelId))] = true
                end
            end
        end
        for _,object in ipairs(E.objects.all('PalMapObjectModel')) do
            assert(E.valid(object))
            if id(object.BaseCampIdBelongTo)==key then
                -- WorkableBounds is local to the object. Placement is in world space.
                local point = object.InitialTransformCache.Translation
                if not inside(point) then
                    local name=E.util.read(function() return object.MapObjectMasterDataId:ToString() end)
                    if name and name:match('^DamagableRock%d+$') then
                        return false,'Would exclude a mineable rock'
                    end
                    return false,'Would exclude a structure'
                end
                if next(pending) then
                    local machine = object:GetConcreteModel(false)
                    if E.valid(machine) and machine.InstanceId then
                        local owner = id(machine.InstanceId)
                        if owner then pending[owner] = nil end
                    end
                end
            end
        end
        if next(pending) then return false,'Unknown workstation position' end
        return true,nil,shape
    end

    local function check(base,choice)
        assert(E.valid(base) and base:IsAvailable() and not base.bTemporary)
        local key = assert(id(base:GetId()))
        local x,y = xy(base:GetTransform().Translation)
        local current = E.shapes.choice(base)
        local radius = positive(E.shapes.radius(base,current))
        local proposed = footprint(choice,radius)
        footprint(current,radius)
        -- Cancelling a change on a legacy circular base needs no new space.
        if choice.shape=='circle' and current.shape=='circle' then return true,nil,proposed end
        local reach = future(base,choice,radius)
        local seen = {}
        for _,other in ipairs(E.objects.all('PalBaseCampModel')) do
            assert(E.valid(other))
            if not other.bTemporary then
                if not other:IsAvailable() then
                    return false,'Cannot verify base data',nil,true
                end
                local otherKey = assert(id(other:GetId()))
                assert(not seen[otherKey])
                seen[otherKey] = true
                local ox,oy = xy(other:GetTransform().Translation)
                if otherKey==key then
                    assert(ox==x and oy==y and E.shapes.radius(other,current)==radius)
                elseif choice.shape~='circle' then
                    local required = positive(reach + future(other,E.shapes.choice(other)))
                    local distance = math.sqrt((ox-x)^2+(oy-y)^2)
                    assert(finite(distance))
                    if distance < required then
                        return false,'No room for future growth'
                    end
                end
            end
        end
        assert(seen[key])
        return members(key,x,y,proposed)
    end
    function S.check(base,choice)
        local ok,safe,warning,shape,retry = pcall(check,base,choice)
        if not ok then return false,'Cannot verify base data' end
        return safe,warning,shape,retry
    end
    return S
end
