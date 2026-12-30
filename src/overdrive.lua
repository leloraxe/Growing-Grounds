-- Palworld 1.1.1 folds Anyone into each specific CraftSpeed entry and
-- also applies Anyone at lookup. Keep the shared bonus for jobs without
-- their own entry. Remove only an exact duplicate on a fully researched lab.
local O={craft=6,anyone=14,percent=100}
local delta=O.percent/100
local function near(v,w)
    return type(v)=='number' and math.abs(v-w)<0.0001
end

-- Accumulate ordinary research only. Labor Ascension requires all of it.
function O.include(base,row)
    if row.EffectType~=O.craft then return end
    local job=row.EffectOptionWorkSuitability
    if not job or job==O.anyone or job==0 or type(row.EffectValue)~='number' then
        base.ambiguous=true
    else
        base[job]=(base[job] or 0)+row.EffectValue/100
    end
end

function O.reconcile(base,lab)
    if not base or base.ambiguous or not next(base) then return end
    local effects=lab.ResearchEffectRepInfoArray
    local array=effects and effects.Items
    if not array or not array:IsValid() then return end
    -- Do not keep references to replicated entries across ticks. Check the
    -- entire set before writing, including on clients mid-replication.
    local count=array:GetArrayNum()
    local seen,changes={},{}
    for i=1,count do
        local e=array[i]
        if not e then return end
        if e.EffectType==O.craft then
            local job=e.EffectOption.WorkSuitability
            if not job or seen[job] then return end
            seen[job]=true
            if job==O.anyone then
                if not near(e.EffectValue,delta) then return end
            elseif not base[job] then
                return
            elseif near(e.EffectValue,base[job]+delta) then
                changes[i]=job
            elseif not near(e.EffectValue,base[job]) then
                return
            end
        end
    end
    if not seen[O.anyone] or not next(changes) then return end
    for job in pairs(base) do if not seen[job] then return end end
    if not array:IsValid() or array:GetArrayNum()~=count then return end
    for i,job in pairs(changes) do
        local e=array[i]
        if e and e.EffectType==O.craft and e.EffectOption.WorkSuitability==job
            and near(e.EffectValue,base[job]+delta) then
            e.EffectValue=e.EffectValue-delta
        end
    end
end
return O
