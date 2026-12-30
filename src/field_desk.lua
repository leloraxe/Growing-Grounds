-- Cosmetic only. Attach to the local completed lab so streaming, demolition
-- and world teardown retire the mesh along with its owner.
return function(E,field)
    local D={}
    local make=dofile(E.root..'src/field_geometry.lua')
    local geometry,atlas,opaque,projection
    local desks,nearby={},{}
    local clock
    local scanRange=1600 -- cm
    local identity={Rotation={X=0,Y=0,Z=0,W=1},Translation={X=0,Y=0,Z=0},Scale3D={X=1,Y=1,Z=1}}
    local function material(suffix)
        local name='Widget3DPassThrough_'..suffix
        local path='/Engine/EngineMaterials/'..name..'.'..name
        local m=E.objects.find(path)
        if not E.valid(m) then m=E.util.read(function() return LoadAsset(path) end) end
        return m
    end
    local function resources(actor)
        if not E.valid(opaque) then opaque=material('Masked') end
        if not E.valid(projection) then projection=material('Translucent_OneSided') end
        assert(E.valid(opaque) and E.valid(projection),'platform materials unavailable')
        if not E.valid(atlas) then
            local lib=E.objects.find('/Script/Engine.Default__KismetRenderingLibrary')
            atlas=lib:ImportFileAsTexture2D(actor,E.root..'assets/field-atlas.png')
        end
        assert(E.valid(atlas),'field atlas unavailable')
        geometry=geometry or make()
    end
    local function remove(c)
        if not E.valid(c) then return end
        local actor=c:GetOwner()
        if E.valid(actor) then
            c:SetVisibility(false,false)
            c:K2_DestroyComponent(actor)
        end
    end
    local function draw(c,i,part,material,tint)
        c:CreateMeshSection(i,part.points,part.indices,{},part.uv,{},{},false)
        local mid=c:CreateDynamicMaterialInstance(i,material,FName('None'))
        assert(E.valid(mid),'platform material failed')
        mid:SetTextureParameterValue(FName('SlateUI'),atlas)
        mid:SetVectorParameterValue(FName('TintColorAndOpacity'),tint)
        mid:SetVectorParameterValue(FName('BackColor'),{R=0,G=0,B=0,A=0})
        mid:SetScalarParameterValue(FName('OpacityFromTexture'),1)
    end
    local function render(c)
        c:SetVisibility(false,false)
        c:SetCollisionEnabled(0)
        c:SetGenerateOverlapEvents(false)
        c:SetIsReplicated(false)
        c:SetCastShadow(true)
        draw(c,0,geometry[1],opaque,{R=.43,G=.42,B=.41,A=1})
        geometry[2].sweep(nil)
        draw(c,1,geometry[2],projection,{R=.52,G=.94,B=1,A=.93})
        c:SetVisibility(true,false)
    end
    -- Mesh1 is the permanent pedestal. Palworld owns the separate work
    -- actor, including its swap, visibility, animation and idle state.
    local function restore(stored)
        local base=stored.base
        if E.valid(base) and base:GetFullName()==stored.baseName and stored.changed then
            base:SetHiddenInGame(false,false)
        end
    end
    local function replace(actor,stored)
        local base=actor.Mesh1
        assert(E.valid(base),'missing lab base')
        if not E.valid(stored.base) or stored.baseName~=base:GetFullName() then
            restore(stored)
            stored.base,stored.baseName,stored.changed=base,base:GetFullName(),false
        end
        if not base.bHiddenInGame then
            base:SetHiddenInGame(true,false)
            stored.changed=true
        end
    end
    local function retire(stored)
        restore(stored)
        if E.valid(stored.mesh) and stored.mesh:GetFullName()==stored.name then remove(stored.mesh) end
    end
    local function completed(actor)
        local model=actor:GetModel()
        if not field.isField(model) then return false end
        local build=model.BuildProcess
        return E.valid(build) and build:IsCompleted()
    end
    -- UE copies the eight screen vertices. Never rebuild the stone or
    -- touch the workstation while moving the light across the glass.
    local function update(c,part)
        c:UpdateMeshSection(1,part.points,{},part.uv,{},{})
    end
    local function send(stored,part)
        local ok,err=pcall(update,stored.mesh,part)
        if not ok then
            stored.static=true
            if E.log then E.log('Field map stays static on this lab: '..tostring(err)) end
        end
    end
    local function active(stored)
        return not stored.static and E.valid(stored.mesh) and not stored.mesh:HasAnyFlags(0x30)
            and stored.mesh:GetFullName()==stored.name
    end
    function D.scan()
        local part,seconds
        for _,stored in ipairs(nearby) do
            if active(stored) then
                if not part then
                    if not E.valid(clock) then return end
                    seconds=clock:GetTimeSeconds(stored.mesh)
                    part=geometry[2]
                    part.sweep(seconds)
                end
                if seconds~=stored.last then
                    send(stored,part)
                    stored.last=seconds
                end
            end
        end
    end
    local function selectScreens()
        local cam
        for _,stored in pairs(desks) do
            if active(stored) then
                if cam==nil then cam=E.glyph.camera(stored.mesh) or false end
                local pos=stored.mesh:K2_GetComponentLocation()
                if cam and (cam.X-pos.X)^2+(cam.Y-pos.Y)^2+(cam.Z-pos.Z)^2 < scanRange^2 then
                    nearby[#nearby+1]=stored
                elseif stored.last then
                    geometry[2].sweep(nil)
                    send(stored,geometry[2])
                    stored.last=nil
                end
            end
        end
        if #nearby>0 and not E.valid(clock) then
            clock=E.objects.find('/Script/Engine.Default__GameplayStatics')
        end
    end
    function D.refresh()
        nearby={}
        if E.runtime.dedicatedServer()~=false then return end
        local seen={}
        for _,actor in ipairs(E.objects.all('BP_BuildObject_Lab_C')) do
            if E.valid(actor) and not actor:HasAnyFlags(0x30) and E.util.read(function() return completed(actor) end) then
                local key=actor:GetFullName()
                seen[key]=true
                local stored=desks[key]
                if not (stored and E.valid(stored.mesh) and stored.mesh:GetFullName()==stored.name) then
                    if stored then desks[key]=nil;retire(stored) end
                    resources(actor)
                    local class=E.objects.find('/Script/ProceduralMeshComponent.ProceduralMeshComponent')
                    assert(E.valid(class),'procedural mesh unavailable')
                    local c=actor:AddComponentByClass(class,false,identity,false)
                    assert(E.valid(c),'desk attachment failed')
                    local ok,err=pcall(render,c)
                    if not ok then remove(c);error(err) end
                    stored={mesh=c,name=c:GetFullName()}
                    desks[key]=stored
                end
                local ok,err=pcall(replace,actor,stored)
                if not ok then
                    desks[key]=nil
                    retire(stored)
                    error(err)
                end
            end
        end
        for key,stored in pairs(desks) do
            if not seen[key] then
                desks[key]=nil
                retire(stored)
            end
        end
        selectScreens()
    end
    function D.reset()
        -- Do not touch previous-world handles during travel.
        desks,nearby,clock={},{},nil
        atlas,opaque,projection=nil,nil,nil
    end
    return D
end
