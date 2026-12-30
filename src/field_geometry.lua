-- Survey plinth in centimetres. U points to the operator's right and V
-- points away from the operator. The only conversion is at the mesh edge.
return function()
    local function section() return {points={},indices={},uv={}} end
    local stone,slate,alloy,iron,light,ceramic=1,2,3,4,5,6
    local solid,glass=section(),section()
    local function P(u,v,z) return {u,v,z} end
    local function vertex(mesh,p,s,t)
        local i=#mesh.points
        mesh.points[i+1]={X=-p[2],Y=-p[1],Z=p[3]}
        mesh.uv[i+1]={X=s/1024,Y=t/1024}
        return i
    end
    local function tri(mesh,a,b,c)
        local t=mesh.indices
        local i=#t
        t[i+1],t[i+2],t[i+3]=a,b,c
    end
    local function quad(mesh,a,b,c,d)
        tri(mesh,a,b,c)
        tri(mesh,a,c,d)
    end
    local function finish(p,f,s,t)
        return vertex(solid,p,773+math.max(0,math.min(1,s))*246,(f-1)*112+t)
    end
    local function face(a,b,c,d,f,k,w)
        w=w or .09
        quad(solid,finish(a,f,k-w,108),finish(b,f,k+w,108),
                   finish(c,f,k+w,4),finish(d,f,k-w,4))
    end
    local function outline(u,v,z,w,d,b)
        return {P(u-w+b,v-d,z),P(u+w-b,v-d,z),P(u+w,v-d+b,z),P(u+w,v+d-b,z),
                P(u+w-b,v+d,z),P(u-w+b,v+d,z),P(u-w,v+d-b,z),P(u-w,v-d+b,z)}
    end
    -- Bands are defined bottom up by elevation, half extents, corner cut,
    -- material, brightness and optional offsets. No per-frame work.
    local key={.06,-.10,-.16,-.12,-.03,.05,.12,.13}
    local function cap(path,coating,up)
        local ids={}
        for i,p in ipairs(path) do
            if coating then
                ids[i]=finish(p,coating,up and .74 or .19,up and 22 or 80)
            else
                ids[i]=vertex(solid,p,384+3.4*p[1],480-3.4*p[2])
            end
        end
        for i=2,7 do
            if up then tri(solid,ids[1],ids[i],ids[i+1])
            else tri(solid,ids[1],ids[i+1],ids[i]) end
        end
    end
    local function body(u,v,bands,top)
        local last
        for _,b in ipairs(bands) do
            local path=outline(u+(b[7] or 0),v+(b[8] or 0),b[1],b[2],b[3],b[4])
            if last then
                for i=1,8 do
                    local j=i%8+1
                    face(last[i],last[j],path[j],path[i],b[5],b[6]+key[i],i%2==1 and .145 or .045)
                end
            else
                cap(path,slate,false)
            end
            last=path
        end
        cap(last,top,true)
    end
    -- The work actor sits at Z=20. Keep the front and both sides flush
    -- and put all vertical equipment on the back 52 cm of the plinth.
    body(0,0,{
        {-6,108,134,29},{2,112,138,30,slate,.28},
        {5,112,138,30,slate,.49},{6,110,136,29,alloy,.58},
        {7,110,136,29,iron,.26},{8,112,138,30,slate,.35},
        {16,112,138,30,stone,.47},{19,109,135,28.5,stone,.71},
        {20,108,134,28,ceramic,.71}
    })
    -- Carry the six circuits on the engraved slab down the beveled edge.
    local function edge(side,at)
        local function p(t,r,z)
            if side==0 then return P(at+t,-134-r,z) end
            return P(side*(108+r),at+side*t,z)
        end
        local sections={{1,4},{5,4},{6,2},{7,2},{8,4},{16,4},{20,0}}
        for _,line in ipairs({{1.95,iron,.17,.04},{1.12,light,.92,.12}}) do
            for i=2,#sections do
                local a,b=sections[i-1],sections[i]
                local w=line[1]
                local x,y=a[2]+line[4],b[2]+line[4]
                face(p(-w,x,a[1]),p(w,x,a[1]),p(w,y,b[1]),p(-w,y,b[1]),line[2],line[3],.02)
            end
        end
    end
    for _,side in ipairs({-1,1}) do
        edge(0,side*31)
        edge(side,70)
        edge(side,-50)
    end
    -- Recessed dark instrument core with sloped stone cheeks. The projection
    -- floats between the two emitter tips and is visible from either side.
    body(0,109,{
        {19,47,23,8},{24,47,23,8,slate,.28},{26,46,22,8,alloy,.59},
        {33,41,19,6,stone,.45},{34,38,17,5,iron,.35},
        {82,36,16,5,slate,.42,0,3},{88,34,15,5,iron,.42,0,4},
        {93,34,15,5,alloy,.5,0,4},{105,39,19,6,iron,.26,0,2},
        {109,40,19,6,alloy,.51,0,2},{112,40,19,6,slate,.37,0,2},
        {114,37,17,6,ceramic,.72,0,2}
    },iron)
    for _,s in ipairs({-1,1}) do
        body(s*32,109,{
            {29,10,19,5},{38,10,19,5,slate,.42},{40,9,18,4,alloy,.57},
            {67,9,18,4,stone,.54,s*2,2},{69,9,18,4,iron,.22,s*2,2},
            {70,9,18,4,light,.66,s*2,2},{72,10,20,5,iron,.28,s*2,2},
            {95,11,20,5,ceramic,.56,s*3,2},{100,10,19,4,ceramic,.76,s*4,2},
            {102,9,18,4,alloy,.63,s*4,2},{111,7,16,4,slate,.42,s*4,2},
            {117,6,13,4,stone,.58,s*4,2},{119,5,12,3,ceramic,.75,s*4,2}
        },alloy)
        body(s*36,111,{{119,1.6,9,1},{120,1.5,8,1,iron,.38}},light)
    end
    -- A relief cut into the face of the instrument, below the projector.
    local function diamond(y,z,r,f,k)
        face(P(0,y,z-r),P(r,y,z),P(0,y,z+r),P(-r,y,z),f,k)
    end
    body(0,93,{{42,16,3,2},{45,18,4,2,alloy,.42},{82,18,4,2,iron,.42},
        {85,15,3,2,slate,.38}},slate)
    diamond(88.8,64,15,alloy,.70)
    diamond(88.6,64,13,slate,.32)
    diamond(88.4,64,8,light,.76)
    diamond(88.2,64,5,iron,.32)
    for _,x in ipairs({-13,13}) do
        face(P(x-1,88.7,48),P(x+1,88.7,48),P(x+1,88.7,53),P(x-1,88.7,53),alloy,.74)
    end
    body(0,111,{{114,29,7,4},{115,27,6,3,alloy,.49},{116,26,5,3,iron,.36}},light)
    -- Slotted metal cover on the outside of the emitter.
    body(0,128,{{45,15,3,2},{47,17,4,2,alloy,.53},{76,17,4,2,slate,.42},
        {78,15,3,2,alloy,.54}},iron)
    for z=51,71,5 do
        face(P(12,132.15,z),P(-12,132.15,z),P(-12,132.15,z+2.6),P(12,132.15,z+2.6),iron,.13)
        face(P(12,132.2,z),P(-12,132.2,z),P(-12,132.2,z+.68),P(12,132.2,z+.68),alloy,.61)
    end
    local a=vertex(glass,P(-44,104,124),777,830)
    local b=vertex(glass,P(44,104,124),1015,830)
    local c=vertex(glass,P(44,116,169),1015,707)
    local d=vertex(glass,P(-44,116,169),777,707)
    quad(glass,a,b,c,d)
    quad(glass,d,c,b,a)
    -- A small band, in the same translucent section, follows the slope
    -- of the screen. Start with a transparent UV for distant displays.
    local e=vertex(glass,P(-38,109,143),781,954)
    local f=vertex(glass,P(38,109,143),1011,954)
    local g=vertex(glass,P(38,111,150),1011,954)
    local h=vertex(glass,P(-38,111,150),781,954)
    quad(glass,e,f,g,h)
    quad(glass,h,g,f,e)
    function glass.sweep(seconds)
        local z=146.5
        if seconds then z=z-15*math.cos(seconds*math.pi/4) end
        for i=5,8 do
            local p=glass.points[i]
            p.Z=z+(i<7 and -3.5 or 3.5)
            p.X=-104-(p.Z-124)*12/45+.08
            glass.uv[i].Y=(seconds and (i<7 and 932 or 868) or 954)/1024
        end
    end
    return {solid,glass}
end
