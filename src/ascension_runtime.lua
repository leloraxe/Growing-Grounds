-- Register all rows before loading the save, including the hidden tree. Hiding
-- the page is a per-guild UI decision. Never remove rows to hide progress.
return function(E)
    local A = dofile(E.root .. 'src/ascension.lua')
    local overdrive=dofile(E.root..'src/overdrive.lua')
    local workRates, expeditionTime, hatchSpeed
    local M, lab = {rules=A}, E.colors.lab
    local read, guid = E.util.read, E.util.guid
    local required, cache, ready, language = {}, {}, false, nil
    M.field=dofile(E.root..'src/field_lab.lua')(E)
    local loot = dofile(E.root .. 'src/ascension_loot.lua')(E, M)
    local ui = dofile(E.root .. 'src/ascension_ui.lua')(E, M)
    local function key(guild)
        if E.valid(guild) then return read(function() return guid(guild:GetId()) end) end
    end
    local function snapshot(guild)
        if not ready or not E.valid(guild) or not E.valid(guild.Lab) then return end
        local entries = {}
        guild.Lab.ResearchRepInfoArray.Items:ForEach(function(_, item)
            local row = item:get()
            entries[#entries+1] = {id=row.ResearchId:ToString(), work=row.WorkAmount, required=row.RequiredWorkAmount}
        end)
        return A.progress(entries,required)
    end
    function M.progress(guild, fresh)
        local id=key(guild)
        if not id then return end
        if fresh or not cache[id] then cache[id]=read(function() return snapshot(guild) end) end
        return cache[id]
    end
    function M.atWidget(widget, fresh)
        return read(function()
            return M.progress(widget:GetOwningPlayer().PlayerState.GuildBelongTo, fresh)
        end)
    end
    function M.inLab(widget) return M.atWidget(widget)~=nil end
    local function words()
        local culture = read(E.culture) or 'en'
        if language==culture then return true end
        local t=E.objects.find(lab.text)
        if not E.valid(t) then return false end
        for _,spec in ipairs(A.rows) do
            local copy=spec[culture] or spec.en
            for i,prefix in ipairs({'NAME_', 'DESC_'}) do
                local id=prefix..spec.id:upper()
                local row=t:FindRow(id)
                if row then row.TextData=FText(copy[i]) else t:AddRow(id,{TextData=FText(copy[i])}) end
                if not t:FindRow(id) then return false end
            end
        end
        language=culture
        return true
    end
    local function research(spec, rank, band, cropBonus)
        -- Reuse real workspaces and costs. The category only chooses the page.
        local row={
            TextId=FName('NAME_'..spec.id:upper()), EffectDescriptionTextIdOverwrite=FName('DESC_'..spec.id:upper()),
            LabCategoryWorkSuitability=spec.page,
            LabCategorySubType=29, AssignDefineId=band and FName(band) or rank.AssignDefineId,
            ResearchSpaceBlueprintClassName=rank.ResearchSpaceBlueprintClassName,
            ResearchSpaceClassPath=rank.ResearchSpaceClassPath, RequiredResearchId=FName(spec.parent),
            RequiredWorkAmount=spec.work, bIsEssential=false,
            EffectType=0, EffectValue=0, EffectOptionItemType=0, EffectOptionWorkSuitability=0
        }
        for i=1,4 do
            local field='Material'..i
            row[field..'_Id']=rank[field..'_Id']
            row[field..'_Count']=rank[field..'_Count']*(spec.stage and 3 or 2)
        end
        -- Native percent effects. Anyone (14) matches all work types in the lab rate lookup.
        if spec.stage==4 then
            row.EffectType, row.EffectValue, row.LabCategorySubType = 102,100,23
        elseif spec.stage==5 then
            row.EffectType, row.EffectValue, row.EffectOptionWorkSuitability = overdrive.craft,overdrive.percent,overdrive.anyone
        elseif spec.stage==6 then
            row.EffectType, row.EffectValue = 77,100
        elseif spec.stage==7 then
            -- Research percentages add. Match the entire regular growth rate.
            row.EffectType, row.EffectValue, row.LabCategorySubType = 84,100+cropBonus,25
        end
        return row
    end
    function M.prepare()
        if ready then return true end
        if not M.field.prepare() then return false end
        local data=E.objects.find(lab.data)
        if not E.valid(data) or not words() then return false end
        local bands,why=lab.bands(data,A.labor)
        if why or not bands then return false end
        local ids,known,base={},{},{}
        local duration,hatch,crop=0,0,0
        for _,spec in ipairs(A.rows) do known[spec.id]=true end
        local collision
        data:ForEachRow(function(name,row)
            local id=type(name)=='string' and name or name:ToString()
            if not known[id] then
                if A.pages[row.LabCategoryWorkSuitability] then collision=id end
                ids[id]=true
                overdrive.include(base,row)
                if row.EffectType==101 then duration=duration+row.EffectValue/100 end
                if row.EffectType==83 then hatch=hatch+row.EffectValue/100 end
                if row.EffectType==84 then crop=crop+row.EffectValue end
            end
        end)
        if collision then error('Research category is already used by '..collision) end
        for _,spec in ipairs(A.rows) do
            local rank=assert(data:FindRow(spec.rank),'missing rank '..spec.rank)
            local band
            if spec.page==A.baseCategory then
                band=bands[rank.AssignDefineId:ToString()]
                if not band then return false end
            end
            if spec.parent~='None' and not data:FindRow(spec.parent) then error('missing parent '..spec.parent) end
            lab.settle(data,spec.id,research(spec,rank,band,crop),{ResearchSpaceClassPath=true})
            if not spec.stage then ids[spec.id]=true end
        end
        workRates,expeditionTime,hatchSpeed=base,duration,hatch
        required,ready=ids,true
        E.log('Ascension: Labor and Field research trees loaded')
        return true
    end
    function M.load()
        workRates,expeditionTime,hatchSpeed=nil,nil,nil
        loot.reset()
        ui.reset()
        required,cache,ready,language={},{},false,nil
        M.prepare()
    end
    -- Change only the exact ordinary aggregate. A replicated result already
    -- includes our multiplier, so subsequent refreshes must leave it alone.
    local function scaleRegular(lab,kind,expected,factor)
        if not expected or expected<=-1 or expected==0 then return end
        local info=lab.ResearchEffectRepInfoArray
        local items=info and info.Items
        if not items or not items:IsValid() then return end
        local count=items:GetArrayNum()
        local index
        for i=1,count do
            local e=items[i]
            if not e then return end
            if e.EffectType==kind then
                if index or e.EffectOption.WorkSuitability~=0
                    or math.abs(e.EffectValue-expected)>0.00001 then return end
                index=i
            end
        end
        if not index or not items:IsValid() or items:GetArrayNum()~=count then return end
        local e=items[index]
        if e and e.EffectType==kind and e.EffectOption.WorkSuitability==0
            and math.abs(e.EffectValue-expected)<0.00001 then
            e.EffectValue=(1+expected)*factor-1
        end
    end
    function M.refresh()
        if not ready then return end
        words()
        local nextCache,hasScavenger={},false
        for _,g in ipairs(E.objects.all('PalGroupGuild')) do
            local id=key(g)
            if id then
                nextCache[id]=read(function() return snapshot(g) end)
                local progress=nextCache[id]
                if progress and progress.treasure then hasScavenger=true end
                if progress and progress.unlocked and E.valid(g.Lab) then
                    local done=progress.labor
                    if done[A.final[4]] then
                        E.guard('Prosperity',function() scaleRegular(g.Lab,101,expeditionTime,0.5) end)
                    end
                    if done[A.final[5]] then
                        E.guard('Overdrive',function() overdrive.reconcile(workRates,g.Lab) end)
                    end
                    if done[A.final[6]] then
                        E.guard('Genesis',function() scaleRegular(g.Lab,83,hatchSpeed,2) end)
                    end
                end
            end
        end
        cache=nextCache
        loot.prepare(hasScavenger)
    end
    local function labGuild(model)
        local group=read(function() return guid(model:GetBaseCampModelBelongTo():GetGroupIdBelongTo()) end)
        if not group then return end
        for _,g in ipairs(E.objects.all('PalGroupGuild')) do if key(g)==group then return g end end
    end
    -- The server start event carries an integer and a byte array containing the
    -- UTF-16 research ID. An empty request selects no row and consumes nothing.
    local function requested(bytes)
        local size=bytes:GetArrayNum()
        if size<6 then return end
        local function byte(i)
            local v=bytes[i+1]
            if type(v)~='number' then v=v:get() end
            return v
        end
        local count=byte(0)+256*byte(1)+65536*byte(2)+16777216*byte(3)
        if count<1 or count>math.floor((size-4)/2) then return end
        local parts={}
        for i=1,math.min(count,80) do
            local at=4+(i-1)*2
            if byte(at+1)~=0 then return end
            local value=byte(at)
            if value==0 then break end
            parts[#parts+1]=string.char(value)
        end
        return table.concat(parts):lower()
    end
    function M.beforeStart(context,_,payload)
        local bytes=payload:get().Bytes
        local id=requested(bytes)
        if not id then return end
        local spec=A.byId[id]
        local owner=read(function() return M.field.owner(context:get()) end)
        local build=read(function() return owner.BuildObjectId:ToString() end)
        if not spec then
            if build==M.field.id then bytes:Empty() end
            return
        end
        -- A hidden tab alone cannot prevent a stale or mismatched client
        -- from submitting a request at the other building.
        local expected=A.isFieldPage(spec.page) and M.field.id or 'Lab'
        if build~=expected then bytes:Empty();return end
        local p=read(function() return M.progress(labGuild(context:get()),true) end)
        if not p or not A.allowed(p,id) then bytes:Empty() end
    end
    function M.install()
        RegisterHook('/Script/Pal.PalMapObjectLabModel:RequestStartResearch_ServerInternal', M.beforeStart)
        loot.install()
        ui.install()
    end
    return M
end
