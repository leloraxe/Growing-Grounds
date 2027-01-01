-- Exercise the shipped ribbon and preview handles, mocking only the engine.
local root = assert(arg[1], 'pass root with trailing slash')
local function object(name, methods)
    local o = methods or {}
    o.name = name
    function o:IsValid() return not self.dead end
    function o:GetFullName() return self.name end
    function o:GetAddress() return self end
    return o
end
local deferred, traces, created, imports, drawings = {}, 0, 0, 0, 0
local current, dedicated, holes, noGlow
local center = {X=123400,Y=-432100,Z=8000}
local id = {A=1,B=2,C=3,D=4}
local base = object('Base', {
    GetId=function() return id end, IsAvailable=function() return true end,
    GetTransform=function() return {Translation=center} end,
})
local actor = object('Palbox')
local library = object('Library')
local meshClass = object('Mesh class')
local function ignore() end
function actor:AddComponentByClass(class)
    assert(class==meshClass)
    created = created+1
    local c = object('Mesh '..created)
    current = c
    function c:SetVisibility(v) assert(not self.dead); self.visible = v end
    function c:SetHiddenInGame(v) assert(not v) end
    function c:SetCollisionEnabled(mode) assert(mode==0) end
    function c:SetGenerateOverlapEvents(v) assert(not v) end
    function c:SetIsReplicated(v) assert(not v) end
    function c:SetCastShadow(v) assert(not v) end
    function c:K2_SetWorldTransform(t)
        for k,v in pairs(center) do assert(t.Translation[k]==v) end
    end
    function c:CreateMeshSection(layer, verts, indices, normals, uv, _, _, collision)
        assert(not self.visible and layer==0 and not collision)
        assert(#verts==#normals and #verts==#uv and #verts%3==0)
        for _,n in ipairs(indices) do assert(n>=0 and n<#verts) end
        self.vertices, self.indices = verts, indices
        drawings = drawings+1
    end
    function c:CreateDynamicMaterialInstance()
        self.material = object('Glow', {SetVectorParameterValue=function(m,key,value) m[key]=value end,
            SetScalarParameterValue=ignore,SetTextureParameterValue=ignore})
        return self.material
    end
    function c:GetOwner() return actor end
    function c:K2_DestroyComponent(owner) assert(owner==actor and not self.visible); self.dead = true end
    return c
end
function library:LineTraceSingleForObjects(owner, start, finish, _, _, _, _, out)
    assert(owner==actor and start.Z==center.Z+5000 and finish.Z==center.Z-5000)
    traces = traces+1
    if holes=='all' or holes=='first' and traces==1 then return false end
    out.OutHit = {ImpactPoint={Z=center.Z+(start.X-center.X)/10}}
    return true
end
function library:ImportFileAsTexture2D(owner, path)
    assert(owner==actor and path==root..'assets/contour-gradient.png')
    imports = imports+1
    return object('Texture')
end
function FName(name) return name end
function LoadAsset() end
function ExecuteInGameThreadWithDelay(ms, fn)
    assert(ms==16)
    deferred[#deferred+1] = fn
end
local function flush()
    while #deferred>0 do
        local before = traces
        table.remove(deferred,1)()
        assert(traces-before<=64)
    end
end
local E = {root=root,range=dofile(root..'src/range.lua'),runtime={isDedicated=function() return dedicated end},
    valid=function(o) return o and o:IsValid() end,
    guard=function(_, fn) return pcall(fn) end,objects={find=function(path)
        if path:match('ProceduralMeshComponent$') then return meshClass end
        if path:match('Library$') then return library end
        if path:match('MI_LightUpGlow$') and not noGlow then return object('Parent') end
    end}}
E.util = dofile(root..'src/util.lua')(E)
E.preview = dofile(root..'src/preview.lua')(E)
E.preview.palboxes = function() return {['1:2:3:4']=actor} end
local F = dofile(root..'src/footprint.lua')
local B = dofile(root..'src/shape_boundary.lua')(E)
local circle = F.new('circle', 3500, 'inside')
dedicated = true
assert(not B.show(base,circle) and created==0)
dedicated = false
for _,name in ipairs(F.names()) do
    for _,radius in ipairs({3500,14000}) do
        local f = F.new(name, radius, 'inside', 37)
        traces = 0
        assert(B.show(base, f))
        assert(traces<=64)
        flush()
        local verts, indices = current.vertices, current.indices
        assert(current.visible and #verts==3*traces and #indices==12*traces)
        local path, i = f:outline(), 1
        assert(traces<=160+#path)
        for v=1,#verts,3 do
            local p = verts[v]
            assert(math.abs(p.Z-(p.X/10+216))<0.001)
            if path[i] and p.X==path[i][1] and p.Y==path[i][2] then i=i+1 end
        end
        assert(i==#path+1, name..' lost a corner')
        assert(indices[#indices]==2, 'open seam')
    end
end
assert(imports==1 and created==1, 'rotations must reuse assets')
holes, traces = 'first', 0
assert(B.show(base,circle))
flush()
assert(#current.indices==(traces-2)*12)
holes = nil
local count = drawings
assert(B.show(base,circle) and #deferred==1)
assert(B.show(base,circle))
flush()
assert(drawings==count+1)
B.clear()
B.clear()
assert(current.dead)
assert(B.show(base,circle))
B.clear()
local before = traces
flush()
assert(current.dead and traces==before)
assert(B.show(base,circle))
B.reset()
before = traces
flush()
assert(not current.dead and traces==before, 'map reset must not call old wrappers')
assert(B.show(base,circle))
current.name = 'Recycled'
flush()
assert(not current.dead and not current.visible, 'recycled component touched')
assert(B.show(base,circle))
actor.name = 'Recycled actor'
before = traces
flush()
assert(not current.dead and traces==before, 'stale owner used for tracing or release')
actor.name = 'Palbox'
holes = 'all'
assert(B.show(base,circle))
flush()
assert(current.dead)
holes, noGlow = nil, true
assert(B.show(base,circle))
flush()
assert(current.dead)
meshClass.dead = true
assert(not B.show(base,circle))
print('shape preview: geometry, budgets, reuse, failures, stale handles, cleanup passed')

-- A guest reads a server's applied choice without needing a local opt-in.
meshClass.dead, noGlow = false, false
local boxes, angle, tint = E.preview.palboxes(), nil, nil
local function surface(name)
    return object(name, {bHiddenInGame=false, changes=0,
        SetHiddenInGame=function(self,v,propagate)
            assert(not self.dead and not propagate)
            if self.reject and v then error('Unavailable native surface') end
            self.changes, self.bHiddenInGame = self.changes+1, v
        end})
end
local ring, ring1 = surface('AreaRange'), surface('AreaRange1')
actor.AreaRange, actor.AreaRange1 = ring, ring1
E.objects.all = function(name) assert(name=='PalBaseCampModel'); return {base} end
E.shapes = {visible=function(b, box)
    assert(b==base and box==actor)
    if angle then return F.new('square',7000,'equal',angle) end
end}
E.colors = {tint=function() return tint end, glow=function(n) return {R=n},{R=0} end}
local function normal()
    assert(not ring.bHiddenInGame and not ring1.bHiddenInGame)
end
before = created
B.refresh(boxes)
angle, dedicated = 15, true
B.refresh(boxes)
assert(created==before)
dedicated = false
B.refresh(boxes)
normal()
assert(#deferred==1)
flush()
local active = current
assert(active.visible and ring.bHiddenInGame and ring1.bHiddenInGame)
before, count = traces, drawings
for _=1,10 do B.refresh(boxes) end
assert(traces==before and drawings==count and ring.changes==1 and ring1.changes==1)
tint = 2
B.refresh(boxes)
assert(active.material.Color01.R==2 and drawings==count)
assert(B.show(base, circle))
flush()
assert(current.material.Color01.R==3.5 and current~=active)
B.clear()
assert(current.dead and not active.dead and active.visible and ring.bHiddenInGame)
angle = 30
B.refresh(boxes)
assert(active.dead)
normal()
flush()
assert(current.visible and ring.bHiddenInGame)
angle = nil
B.refresh(boxes)
normal()
assert(current.dead)
-- Disabled, out of range, invalid and partial hide all return the ring.
angle = 0
B.refresh(boxes)
flush()
B.refresh(nil)
normal()
assert(current.dead)
B.refresh(boxes)
B.refresh({})
before = traces
flush()
assert(current.dead and traces==before)
normal()
ring1.reject = true
B.refresh(boxes)
flush()
normal()
assert(current.dead)
before = traces
B.refresh(boxes)
flush()
assert(traces==before, 'failed outline rebuilt every refresh')
ring1.reject = false
angle = 21
ring1.bHiddenInGame = true
B.refresh(boxes)
flush()
assert(current.visible and ring.bHiddenInGame)
B.refresh(nil)
assert(not ring.bHiddenInGame and ring1.bHiddenInGame, 'pre-existing hidden surface was shown')
ring1.bHiddenInGame = false
B.refresh(boxes)
flush()
ring1.name = 'Recycled ring'
before = ring1.changes
B.refresh({})
assert(not ring.bHiddenInGame and ring1.changes==before, 'recycled ring was modified')
ring1 = surface('New ring')
actor.AreaRange1 = ring1
B.refresh(boxes)
before = traces
B.reset()
flush()
assert(traces==before and not current.dead)
normal()
print('applied outlines: colour, reuse, independent draft, native fallback, travel passed')
