local root=arg[1] or './'
local function valid(x) return type(x)=='table' and not x.dead end
local made,imports,loads,world,fail=0,0,0,false,nil
function FName(n) return n end
local object={}
local cam={X=400,Y=0,Z=200}
local time,updates,reads=0,0,0
function object:GetTimeSeconds(ctx)
    assert(valid(ctx))
    reads=reads+1
    return time
end
function object:ImportFileAsTexture2D(_,file)
    imports=imports+1
    local f=assert(io.open(file,'rb'))
    assert(f:read(8)=='\137PNG\r\n\26\n')
    f:close()
    return {}
end
local actors={}
local E={root=root,glyph={camera=function() return cam end},util={read=function(f) return f() end},valid=valid,
    runtime={dedicatedServer=function() return world end},objects={
    all=function(name) assert(name=='BP_BuildObject_Lab_C'); loads=loads+1; return actors end,
    find=function() return object end}}
local F=dofile(root..'src/field_lab.lua')(E)
local D=dofile(root..'src/field_desk.lua')(E,F)
local function piece(name)
    local p={bHiddenInGame=false}
    function p:GetFullName() return name end
    function p:SetHiddenInGame(v,propagate)
        assert(not propagate and v~=self.bHiddenInGame)
        self.bHiddenInGame=v
    end
    function p:get() return self end
    return p
end
local function work(address)
    local w={piece('tool'..address),piece('dark'..address)}
    w[2].bHiddenInGame=true
    function w:GetAddress() return address end
    function w:K2_GetComponentsByClass() error('workstation belongs to the game') end
    for _,part in ipairs(w) do
        function part:SetHiddenInGame() error('changed native task visibility') end
    end
    return w
end
local function lab(name,key,built)
    local x={name=name,built=built,Mesh1=piece(name),ResearchSpaceVisualComponent={ChildActor=work(1)}}
    local model={BuildObjectId={ToString=function() return key end},
        BuildProcess={IsCompleted=function()return x.built end}}
    function x:GetModel() return model end
    function x:GetFullName() return name end
    function x:HasAnyFlags() return false end
    function x:AddComponentByClass(class,manual,t)
        assert(not manual and t.Scale3D.X==1)
        made=made+1
        local c={sections=0}
        self.child=c
        function c:GetFullName() return name..'.mesh' end
        function c:HasAnyFlags() return false end
        function c:K2_GetComponentLocation() return {X=0,Y=0,Z=0} end
        function c:UpdateMeshSection(i,points,_,uv)
            assert(not self.dead and self.visible and i==1 and #points==8)
            assert(points[1].Z==124 and points[4].Z==169)
            for j=5,8 do
                assert(points[j].Z>=128 and points[j].Z<=165)
                assert(math.abs(points[j].X+104+(points[j].Z-124)*12/45-.08)<.001)
            end
            updates=updates+1
            self.z=points[5].Z
            self.blank=uv[5].Y==954/1024
            if self.unsupported then error('no update method') end
        end
        function c:SetVisibility(v)self.visible=v end
        function c:SetGenerateOverlapEvents(v)assert(not v)end
        function c:SetCollisionEnabled(v)assert(v==0)end
        function c:SetIsReplicated(v)assert(not v)end
        function c:SetCastShadow(v)assert(v)end
        function c:CreateMeshSection(i,points,ix,_,uv,_,_,collide)
            assert(not collide and #points==#uv and #ix%3==0 and #ix>=12)
            assert(i==self.sections and i<=1)
            for _,k in ipairs(ix) do assert(k>=0 and k<#points) end
            for _,t in ipairs(uv) do assert(t.X>=0 and t.X<=1 and t.Y>=0 and t.Y<=1) end
            local top,back,front,right=-math.huge,-math.huge,math.huge,-math.huge
            for _,p in ipairs(points) do
                local u,v=-p.Y,-p.X
                assert(math.abs(u)<=112.27 and math.abs(v)<=138.49 and p.Z<=172.04)
                assert(math.abs(u)+math.abs(v)<=221,'missing corner cut')
                if i==1 then assert(v>=100 and p.Z>=120) end
                if v<86 then top=math.max(top,p.Z) end
                back,front,right=math.max(back,v),math.min(front,v),math.max(right,u)
            end
            if i==0 then
                assert(back==138 and front<=-138 and right>=112)
                assert(top==20,'deck must meet the work actor at 20 cm')
            else
                assert(#points==8 and #ix==24,'display and light must be two-sided')
                assert(uv[5].Y==954/1024,'new screen starts static')
            end
            self.sections=self.sections+1
        end
        function c:CreateDynamicMaterialInstance(i)
            if fail==i then error('missing material') end
            local function set()end
            return {SetTextureParameterValue=set,SetVectorParameterValue=set,SetScalarParameterValue=set}
        end
        function c:GetOwner()return x end
        function c:K2_DestroyComponent(owner) assert(owner==x and not self.visible); self.dead=true end
        return c
    end
    return x
end
local a,b,c=lab('native','Lab',true),lab('test',F.id,true),lab('site',F.id,false)
actors={a,b,c}
world=true;D.refresh();world=nil;D.refresh()
D.scan();assert(loads==0 and reads==0)
world=false;D.refresh();D.refresh()
assert(made==1 and b.child.visible and b.child.sections==2 and not a.child and not c.child)
local before=loads
D.scan()
assert(b.child.z==128 and not b.child.blank)
D.scan();assert(updates==1,'paused game must skip mesh writes')
time=4;D.scan()
assert(b.child.z==158 and updates==2 and before==loads)
cam.X=1700;D.refresh();D.scan()
assert(b.child.blank and updates==3 and reads==3)
cam.X=400;D.refresh();D.scan()
assert(not b.child.blank and b.child.z==158)
local w=b.ResearchSpaceVisualComponent
local first=w.ChildActor
assert(b.Mesh1.bHiddenInGame and not first[1].bHiddenInGame)
assert(not a.Mesh1.bHiddenInGame and not c.Mesh1.bHiddenInGame)
w.ChildActor=work(2)
D.refresh()
assert(not first[1].bHiddenInGame and first[2].bHiddenInGame)
assert(not w.ChildActor[1].bHiddenInGame and made==1)
w.ChildActor=nil
D.refresh()
assert(b.Mesh1.bHiddenInGame)
w.ChildActor=work(3)
D.refresh()
c.built=true;D.refresh();assert(made==2 and imports==1 and c.child.visible)
local r=reads
time=6;D.scan()
assert(b.child.z==c.child.z and reads==r+1,'share one clock read per pass')
b.child.unsupported=true
time=7;D.scan()
local at=updates
time=8;D.scan()
assert(updates==at+1 and b.child.visible and c.child.z==128)
actors={a,c};D.refresh();assert(b.child.dead and c.child.visible)
assert(not b.Mesh1.bHiddenInGame and not w.ChildActor[1].bHiddenInGame)
assert(w.ChildActor[2].bHiddenInGame and c.Mesh1.bHiddenInGame)
local hidden=lab('hidden',F.id,true)
hidden.Mesh1.bHiddenInGame=true
actors={hidden};D.refresh()
actors={};D.refresh()
assert(hidden.Mesh1.bHiddenInGame and hidden.child.dead)
actors={c};D.refresh();D.scan()
D.reset()
local old=updates;D.scan();assert(updates==old)
local d=lab('after',F.id,true);actors={d}
for _,section in ipairs({0,1}) do
    fail=section
    assert(not pcall(D.refresh) and d.child.dead and not d.Mesh1.bHiddenInGame)
end
fail=false;D.refresh();assert(d.child.visible and imports==2)
print('Survey plinth bounds, native work visibility, two material fallbacks, client-local, noncolliding, shared atlas, rebuild and cleanup OK')
