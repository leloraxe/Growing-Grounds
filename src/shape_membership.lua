-- Server callbacks use the model's scalar radius while registering one object
-- or job. Bracket only that synchronous call. Never keep a radius across ticks.
return function(E, controller)
    local M = {}
    local guid, valid = E.util.guid, E.valid
    local function nonzero(id)
        return id and (id.A ~= 0 or id.B ~= 0 or id.C ~= 0 or id.D ~= 0)
    end
    local function jobPoint(work)
        if not nonzero(work.OwnerMapObjectModelId) then return end
        local t = work.Transform
        if not valid(t) then return end
        local kind = t:GetClass():GetFName():ToString()
        if kind == 'PalWorkProgressTransformStatic' then return t.Transform.Translation end
        if kind == 'PalWorkProgressTransformMapObject' and t.bCached then
            return t.TransformCache.Translation
        end
    end

    local scopes = {}
    local function setRange(frame,field)
        if not frame or not frame.model then return end
        local model = frame.model
        if valid(model) and guid(model:GetId()) == frame.id then
            model.AreaRange = frame[field]
        end
    end

    -- A nested registration for the same base must see the original radius.
    function M.radius(base)
        local key = guid(base:GetId())
        for _,frame in ipairs(scopes) do
            if frame.id == key then return frame.prior end
        end
        return base:GetRange()
    end

    local function extend(frame, point, owner)
        if not point then return end
        local key = nonzero(owner) and guid(owner) or nil
        if key and not controller.custom(key) then return end
        for _,base in ipairs(E.objects.all('PalBaseCampModel')) do
            if valid(base) and not base.bTemporary and base:IsAvailable() and E.runtime.isAuthority(base) then
                local id = guid(base:GetId())
                if (not key or key == id) and controller.custom(id) then
                    local origin = base:GetTransform().Translation
                    local dx,dy = point.X-origin.X,point.Y-origin.Y
                    local radius = M.radius(base)
                    local d2 = dx*dx+dy*dy
                    if d2<radius*radius then return end
                    local fp = controller.geometry(base,radius)
                    if fp and d2<=fp.reach^2 and fp:contains(dx,dy) then
                        -- Only a corner outside the saved circle needs help.
                        -- Palworld retains full control of assignment and work IDs.
                        frame.model,frame.prior,frame.id=base,radius,id
                        frame.extended=math.sqrt(d2)+1
                        base.AreaRange=frame.extended
                        return
                    end
                end
            end
        end
    end

    local function register(event)
        local function before(_,arg,point)
            local frame = {parent=scopes[#scopes]}
            scopes[#scopes+1] = frame
            local ok = E.guard('shape registration',function()
                setRange(frame.parent,'prior')
                if not controller.active() then return end
                if event=='GetInRangedBaseCamp' then
                    -- Only exact point queries. Leave padded distance tests alone.
                    if controller.hasCustom() and point and point:get()==0 then
                        extend(frame,arg:get())
                    end
                    return
                end
                local modelEvent=event=='OnCreateMapObjectModelInServer'
                if not modelEvent and not controller.hasCustom() then return end
                local object=arg:get()
                if not valid(object) then return end
                if modelEvent then controller.placed(object) end
                if controller.hasCustom() then
                    local at=modelEvent and point:get() or jobPoint(object)
                    extend(frame,at,object.BaseCampIdBelongTo)
                end
            end)
            if not ok then E.guard('shape rollback',function() setRange(frame,'prior'); frame.model=nil end) end
        end
        local function after()
            local frame=table.remove(scopes)
            if not frame then return end
            E.guard('shape restore',function() setRange(frame,'prior') end)
            E.guard('shape resume',function() setRange(frame.parent,'extended') end)
        end
        local a,b = RegisterHook('/Script/Pal.PalBaseCampManager:'..event,before,after)
        assert(type(a)=='number' and a>=0 and type(b)=='number' and b>=0, 'Missing hook '..event)
    end
    function M.install()
        register('OnCreateMapObjectModelInServer')
        register('OnRegisteredNewWork_ServerInternal')
        register('OnUpdateLocationWork_ServerInternal')
        register('GetInRangedBaseCamp')
    end
    return M
end
