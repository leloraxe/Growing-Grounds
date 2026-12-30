-- World chests are filled before the opener is known. Read the original
-- contents first and only award missing optional items once opening succeeds.
return function(E,M)
    local S={}
    local fields,items,byField
    local stack={}
    local fieldPath='/Game/Pal/DataTable/Common/DT_FieldLotteryNameDataTable.DT_FieldLotteryNameDataTable'
    local itemPath='/Game/Pal/DataTable/Item/DT_ItemLotteryDataTable.DT_ItemLotteryDataTable'
    local function name(v) return type(v)=='string' and v or v:ToString() end
    function S.reset()
        fields,items,byField=nil,nil,nil
        stack={}
    end
    -- Index plain row names once per world. Resolve chances and weights
    -- from the current rows, so another mod can still edit the tables.
    function S.prepare()
        if not E.valid(fields) then fields=E.objects.find(fieldPath) end
        if E.valid(items) and byField then return end
        local data=E.objects.find(itemPath)
        if not E.valid(data) then return end
        local index={}
        data:ForEachRow(function(key,row)
            local id=name(row.FieldName)
            local list=index[id] or {}
            index[id]=list
            list[#list+1]=name(key)
        end)
        items,byField=data,index
    end
    local function source(box)
        local id=name(box.CachedFieldLotteryName)
        if id~='None' then return id end
        local actor=box:GetActor()
        if not E.valid(actor) then return end
        local model=actor:GetModel()
        if not E.valid(model) then return end
        local owner=E.util.guid(model.OwnerSpawnerLevelObjectInstanceId)
        if owner=='0:0:0:0' then return end
        -- Match the full saved spawner GUID, never the nearest point or biome.
        local found
        for _,sp in ipairs(E.objects.all('PalMapObjectSpawnerTreasureBox')) do
            if E.valid(sp) and E.util.guid(sp.LevelObjectInstanceId)==owner then
                if found or sp.bLotteryByMultiTreasureBoxLotteryParameters or
                   name(sp.SpawnMapObjectId.Key)~=name(model.MapObjectMasterDataId) then return end
                found=name(sp.FieldLotteryName.Key)
            end
        end
        return found
    end
    local function contents(box)
        local module=box:GetItemContainerModule()
        if not E.valid(module) then return end
        local bag=module:GetContainer()
        if not E.valid(bag) then return end
        local got={}
        for i=0,bag:Num()-1 do
            local slot=bag:Get(i)
            if not E.valid(slot) then return end
            if not slot:IsEmpty() then got[name(slot:GetItemId().StaticId)]=true end
        end
        if next(got) then return got end
    end
    local function pools(key,got)
        local keys=byField[key]
        local field=keys and fields:FindRow(key)
        if not field then return end
        local slots={}
        for i=1,15 do
            local p=field['ItemSlot'..i..'_ProbabilityPercent']
            if type(p)=='number' and p>0 and p<100 then slots[i]={chance=p,total=0} end
        end
        if not next(slots) then return end
        for _,k in ipairs(keys) do
            local row=items:FindRow(k)
            local pool=row and slots[row.SlotNo]
            if pool and name(row.FieldName)==key then
                local item=name(row.StaticItemId)
                local weight=row.WeightInSlot
                -- Ambiguous items already in another slot also count as present.
                if got[item] then
                    slots[row.SlotNo]=nil
                elseif weight>0 and weight<math.huge and item~='None' then
                    local lo,hi,unit=row.MinNum,row.MaxNum,row.NumUnit
                    if lo>0 and hi>=lo and unit>0 and (hi-lo)%unit==0 then
                        pool.total=pool.total+weight
                        pool[#pool+1]={item=item,limit=pool.total,lo=lo,hi=hi,unit=unit}
                    end
                end
            end
        end
        return slots
    end
    -- The original roll already missed. Rescuing 10/(100-p) of misses
    -- raises the overall chance from p to min(p+10,100).
    local function draw(pool)
        if pool.total<=0 or math.random()*(100-pool.chance)>=10 then return end
        local pick=math.random()*pool.total
        for _,v in ipairs(pool) do
            if pick<v.limit then
                return v.item,v.lo+v.unit*math.random(0,(v.hi-v.lo)//v.unit)
            end
        end
    end
    local function before(frame,context,request)
        if E.runtime.isGuest() then return end
        local box=context:get()
        if not E.valid(box) or box.bOpened or not E.runtime.isAuthority(box) then return end
        frame.address=box:GetAddress()
        -- A nested request for this same box can only pay its actual opener.
        for i=#stack-1,1,-1 do
            if stack[i].address==frame.address then stack[i].slots=nil end
        end
        local id=request:get()
        if type(id)~='number' then return end
        for _,player in ipairs(E.objects.all('PalPlayerState')) do
            if E.valid(player) and player.PlayerId==id then
                local p=M.progress(player.GuildBelongTo,true)
                if not p or not p.treasure then return end
                local field=source(box)
                if not field or field=='None' then return end
                local got=contents(box)
                if not got then return end
                S.prepare()
                if not byField or not E.valid(fields) or not E.valid(items) then return end
                frame.player,frame.id,frame.got=player,id,got
                frame.slots=pools(field,got)
                return
            end
        end
    end
    local function after(frame,context)
        local box=context:get()
        if not E.valid(box) or box:GetAddress()~=frame.address or not box.bOpened then return end
        local player=frame.player
        if not E.valid(player) or player.PlayerId~=frame.id then return end
        local inv=player:GetInventoryData()
        if not E.valid(inv) then return end
        for i=1,15 do
            local pool=frame.slots[i]
            if pool then
                local item,count=draw(pool)
                if item and not frame.got[item] then
                    frame.got[item]=true
                    -- Native grant also handles overflow when the bag is full.
                    inv:AddItem_ServerInternal(FName(item),count,false,0,true)
                end
            end
        end
    end
    function S.install()
        RegisterHook('/Script/Pal.PalMapObjectTreasureBoxModel:RequestOpen_ServerInternal',
            function(context,request)
                local frame={}
                stack[#stack+1]=frame
                E.guard('Scavenger chest',function() before(frame,context,request) end)
            end,
            function(context)
                local frame=table.remove(stack)
                if frame and frame.slots then
                    E.guard('Scavenger reward',function() after(frame,context) end)
                end
            end)
    end
    return S
end
