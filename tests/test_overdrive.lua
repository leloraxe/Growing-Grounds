local root=assert(arg[1])
local O=dofile(root..'src/overdrive.lua')
local base={}
local function rate(job,value)
    return {EffectType=6,EffectOptionWorkSuitability=job,EffectValue=value}
end
for _,j in ipairs({1,2,3,4,5,7,8,10,11}) do
    O.include(base,rate(j,30))
    O.include(base,rate(j,j==11 and 10 or 15))
end
O.include(base,{EffectType=83,EffectValue=60})
local function item(id,x,kind)
    return {EffectType=kind or 6,EffectOption={WorkSuitability=id},EffectValue=x}
end
local function array()
    local a={item(0,0.6,83),item(0,1.35,102)}
    for j,amount in pairs(base)do a[#a+1]=item(j,amount+1)end
    a[#a+1]=item(14,1)
    function a:IsValid()return not self.expired end
    function a:GetArrayNum()return #self end
    return a
end
local function run(a,b)
    O.reconcile(b or base,{ResearchEffectRepInfoArray={Items=a}})
end
local function total(a,j)
    local result=1
    for _,r in ipairs(a)do
        local job=r.EffectOption.WorkSuitability
        if r.EffectType==6 and (job==j or job==14)then result=result+r.EffectValue end
    end
    return result
end
local a=array()
assert(total(a,5)==3.45 and total(a,12)==2)
run(a)
for i=1,13 do assert(math.abs(total(a,i)-2-(base[i]or 0))<0.0001) end
assert(a[1].EffectValue==0.6 and a[2].EffectValue==1.35)
local original=total(a,5)
for i=1,10 do run(a) end
assert(total(a,5)==original)
for _,change in ipairs({
    function(t)t.expired=true end,
    function(t)t[#t]=nil end,
    function(t)table.remove(t,3) end,
    function(t)t[#t+1]=item(5,1.45) end,
    function(t)t[#t].EffectValue=0.5 end,
    function(t)t[4].EffectValue=2 end,
    function(t)t[#t+1]=item(9,1)end
})do
    local t=array()
    change(t)
    local before={}
    for i,v in ipairs(t)do before[i]=v.EffectValue end
    run(t)
    for i,v in ipairs(t)do assert(before[i]==v.EffectValue) end
end
a=array()
O.include(base,rate(14,50))
run(a)
assert(total(a,5)==3.45)
print('Overdrive: all 13 work types, unaffected hatching and expedition rates, repeated and partial replication, unknown modifiers')
