-- Local rendering only. The editor owns one amber draft. Applied outlines use
-- the Palbox colour and temporarily hide the two native cylinder surfaces.
-- Neither changes the radius, collision, replication or the model.
return function(E)
    local B = {}
    -- Give the ribbon short-lived handles instead of boundary.lua's animation cache.
    -- A stale component must never be looked up again by name (travel, address reuse).
    local function resolve(ref)
        if type(ref) ~= 'string' then return ref and ref.name and E.preview.held(ref) end
        local object = E.objects.find(ref)
        if E.valid(object) then return object end
    end
    local Ribbon = dofile(E.root .. 'src/ribbon.lua')(E, {
        path = E.preview.keep, resolve = resolve, forget = function() end
    })
    local preview, applied = nil, {}

    -- Only take over surfaces after the replacement is ready. Leave a surface
    -- already hidden by the game alone. Never restore by looking up a new object.
    local function replace(mesh, actor)
        for _, field in ipairs({'AreaRange', 'AreaRange1'}) do
            local c, handle = actor[field], mesh.hidden[field]
            assert(E.valid(c) and type(c.bHiddenInGame)=='boolean', 'Native ring unavailable')
            if handle then
                local old = resolve(handle)
                assert(old and old:GetAddress()==c:GetAddress(), 'Native ring replaced')
            end
            if not c.bHiddenInGame then
                local saved = handle or E.preview.keep(c)
                assert(saved and saved.name, 'Cannot retain native ring')
                mesh.hidden[field] = saved
                c:SetHiddenInGame(true, false)
                assert(c.bHiddenInGame, 'Native ring still visible')
            end
        end
    end

    local function release(mesh)
        if not mesh then return end
        mesh.pending = nil
        for _, handle in pairs(mesh.hidden or {}) do
            E.guard('shape ring restore', function()
                local c = resolve(handle)
                if c and c.bHiddenInGame then c:SetHiddenInGame(false, false) end
            end)
        end
        E.guard('shape mesh cleanup', function()
            if resolve(mesh.actor) then Ribbon.release(mesh) end
        end)
        mesh.hidden, mesh.component, mesh.texture, mesh.materials = nil, nil, nil, {}
    end
    -- On travel the old actors go with their map. Cancel scheduled work without
    -- accessing any of the old wrappers, even if the next map reuses an address.
    function B.reset()
        if preview then preview.pending = nil end
        for _, mesh in pairs(applied) do mesh.pending = nil end
        preview, applied = nil, {}
    end
    function B.clear()
        release(preview)
        preview = nil
    end

    -- Preserve every corner including the closing edge. Subdivide long sides for
    -- relief, keeping the extra traces bounded even at the largest growth setting.
    local function samples(outline)
        local lengths, perimeter, points = {}, 0, {}
        assert(#outline >= 3 and #outline <= 256, 'Invalid outline')
        for i, a in ipairs(outline) do
            local b = outline[i % #outline + 1]
            local d = math.sqrt((b[1]-a[1])^2 + (b[2]-a[2])^2)
            assert(d > 0 and d < math.huge, 'Invalid outline edge')
            lengths[i], perimeter = d, perimeter + d
        end
        local spacing = math.max(300, perimeter / 160)
        for i, a in ipairs(outline) do
            local b = outline[i % #outline + 1]
            local count = math.ceil(lengths[i] / spacing)
            for j = 0, count - 1 do
                points[#points+1] = {X=a[1]+(b[1]-a[1])*j/count, Y=a[2]+(b[2]-a[2])*j/count}
            end
        end
        return points
    end

    local function geometry(points)
        local vertices, indices, normals, uv = {}, {}, {}, {}
        local function vertex(p, height, v, n)
            vertices[#vertices+1] = {X=p.X, Y=p.Y, Z=(p.Z or 0)+height}
            normals[#normals+1] = n
            uv[#uv+1] = {X=0.5, Y=v/512}
        end
        for i, p in ipairs(points) do
            local q = points[i % #points + 1]
            local dx, dy = q.X-p.X, q.Y-p.Y
            local d = math.sqrt(dx*dx + dy*dy)
            local normal = {X=dy/d,Y=-dx/d,Z=0}
            -- Same bright head and gradient as the upgrade ribbon, in one section.
            vertex(p, 204, 0.5, normal)
            vertex(p, 180, 32, normal)
            vertex(p, 0, 511.5, normal)
            -- As for the ground wave, skip gaps and sheer cliffs.
            if p.Z and q.Z and math.abs(p.Z-q.Z) <= 2*d then
                local a, b = 3*(i-1), 3*(i % #points)
                for j=0,1 do
                    for _, id in ipairs({a+j,a+j+1,b+j,b+j,a+j+1,b+j+1}) do
                        indices[#indices+1] = id
                    end
                end
            end
        end
        assert(#indices > 0, 'No continuous terrain for shape preview')
        return vertices, indices, normals, uv
    end

    local function draw(mesh, actor, points)
        local vertices, indices, normals, uv = geometry(points)
        local c = assert(resolve(mesh.component), 'Preview component expired')
        c:CreateMeshSection(0, vertices, indices, normals, uv, {}, {}, false)
        if not mesh.materials[1] then
            local mid = Ribbon.glow(mesh, actor, c, 0, false)
            if not mesh.hidden then
                mid:SetVectorParameterValue(FName('Color01'), {R=3.5,G=1.25,B=0.12,A=1})
            end
            mid:SetScalarParameterValue(FName('AlphaScale01'), 1)
            mid:SetScalarParameterValue(FName('RGBScale01'), 4)
        else
            assert(resolve(mesh.materials[1]), 'Preview material expired')
        end
        c:SetHiddenInGame(false, false)
        c:SetVisibility(true, false)
        if mesh.hidden then replace(mesh, actor) end
        mesh.pending = nil
    end

    local function fail(mesh)
        if mesh == preview then B.clear() else
            release(mesh)
            -- Keep the failed signature until a change or stream-out. A missing
            -- material must not cause a fresh mesh and traces every second.
            mesh.failed = true
        end
    end

    -- Same static-world trace and time budget as ribbon.lua. Only a pending edit
    -- schedules another batch. Superseded callbacks do not touch UE objects.
    local transparent = {R=0,G=0,B=0,A=0}
    local function batch(mesh, job)
        local actor = assert(resolve(mesh.actor), 'Palbox expired')
        local lib = assert(resolve('/Script/Engine.Default__KismetSystemLibrary'), 'No terrain library')
        local center, deadline = mesh.center, os.clock() + Ribbon.sampleBudget
        for i=job.next, math.min(#job.points, job.next + Ribbon.sampleLimit - 1) do
            local p, out = job.points[i], {}
            local x, y = center.X+p.X, center.Y+p.Y
            local found = lib:LineTraceSingleForObjects(actor, {X=x,Y=y,Z=center.Z+5000},
                {X=x,Y=y,Z=center.Z-5000}, {0}, true, {actor}, 0, out, true, transparent, transparent, 0)
            local hit = out.OutHit or out
            if found and hit.ImpactPoint then p.Z = hit.ImpactPoint.Z-center.Z+12 end
            job.next = i+1
            if os.clock() >= deadline then break end
        end
        if job.next > #job.points then return draw(mesh, actor, job.points) end
        ExecuteInGameThreadWithDelay(16, function()
            if mesh.pending ~= job then return end
            if not E.guard('shape outline', function() batch(mesh, job) end) then fail(mesh) end
        end)
    end

    local function newMesh(actor, pos)
        local handle = E.preview.keep(actor)
        assert(handle and handle.name, 'Cannot retain Palbox')
        return {actor=handle, center={X=pos.X,Y=pos.Y,Z=pos.Z}, materials={}}
    end
    local function start(mesh, actor, footprint)
        local job = {points=samples(footprint:outline()), next=1}
        if not mesh.component then Ribbon.component(mesh, actor) end
        mesh.pending = job
        batch(mesh, job)
    end

    -- true means accepted. A later terrain or rendering failure removes the mesh.
    function B.show(base, footprint)
        local ok, message = E.guard('shape preview', function()
            assert(E.valid(base) and base:IsAvailable() and not base.bTemporary, 'Base unavailable')
            assert(not E.runtime.isDedicated(base), 'Preview requires a local player')
            local actor = E.preview.palboxes()[E.util.guid(base:GetId())]
            assert(E.valid(actor), 'Palbox unavailable')
            local mesh = preview
            local c = mesh and resolve(mesh.component)
            local previous = mesh and resolve(mesh.actor)
            if c and previous and previous:GetAddress() == actor:GetAddress()
                    and (not mesh.materials[1] or resolve(mesh.materials[1])) then
                c:SetVisibility(false, false)
            else
                B.clear()
                preview = newMesh(actor, base:GetTransform().Translation)
            end
            start(preview, actor, footprint)
        end)
        if not ok then B.clear() end
        return ok, message
    end
    -- The shape table is shared by all instances of a kind (footprint.lua).
    -- Compare the resolved transform, not the transient instance or its outline.
    local function matches(mesh, actor, f, pos)
        local old = resolve(mesh.actor)
        local a, p = mesh.footprint, mesh.center
        return old and old:GetAddress()==actor:GetAddress() and a.shape==f.shape
            and a.scale==f.scale and a.c==f.c and a.s==f.s
            and p.X==pos.X and p.Y==pos.Y and p.Z==pos.Z
    end

    local function update(id, actor, base, f, budget)
        local mesh = applied[id]
        local pos = base:GetTransform().Translation
        if mesh and matches(mesh, actor, f, pos) then
            if mesh.failed or mesh.pending then return end
            local mid = resolve(mesh.materials[1])
            if resolve(mesh.component) and mid then
                replace(mesh, actor)
                local tint = E.colors and E.colors.tint(actor)
                if tint ~= mesh.tint then
                    local colour = tint and E.colors.glow(tint, 0, false) or {R=0.7,G=2.0,B=3.5,A=1}
                    mid:SetVectorParameterValue(FName('Color01'), colour)
                    mesh.tint = tint
                end
                return
            end
        end
        release(mesh)
        applied[id] = nil
        if not budget.free then return end
        budget.free = false
        mesh = newMesh(actor, pos)
        mesh.footprint, mesh.hidden, mesh.tint = f, {}, E.colors and E.colors.tint(actor)
        applied[id] = mesh
        if not E.guard('shape applied outline', function() start(mesh, actor, f) end) then fail(mesh) end
    end

    -- The caller passes only streamed Palboxes, or nil when disabled. Reconcile
    -- at most one new mesh per refresh. A guest reads the server's choice too.
    function B.refresh(boxes)
        if not boxes and not next(applied) then return end
        local live, budget = {}, {free=true}
        if boxes and next(boxes) then
            E.guard('shape base list', function()
                for _, base in ipairs(E.objects.all('PalBaseCampModel')) do
                    E.guard('shape applied ring', function()
                        if not E.valid(base) or not base:IsAvailable() or base.bTemporary then return end
                        local id = E.util.guid(base:GetId())
                        local actor = boxes[id]
                        if not E.valid(actor) or E.runtime.isDedicated(base) then return end
                        local f = E.shapes.visible(base, actor)
                        if not f then return end
                        update(id, actor, base, f, budget)
                        live[id] = true
                    end)
                end
            end)
        end
        for id, mesh in pairs(applied) do
            if not live[id] then release(mesh); applied[id] = nil end
        end
    end
    return B
end
