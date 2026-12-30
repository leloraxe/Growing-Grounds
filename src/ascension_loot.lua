-- Only synchronous server reward calls may borrow a table row. Keep a stack
-- per hook. Nested calls see unmodified rows, then give back the outer changes.
return function(E, M)
    local A, read = M.rules, E.util.read
    local L, index, tables, hooks = {}, nil, {}, {}
    local scavenger=dofile(E.root..'src/scavenger.lua')(E,M)
    local drop='/Game/Pal/DataTable/Character/DT_PalDropItem.DT_PalDropItem'
    local bait='/Game/Pal/DataTable/Item/DT_FishingBaitItem.DT_FishingBaitItem'
    local function name(id) return type(id)=='string' and id or id:ToString() end
    local function names(data)
        local result={}
        data:ForEachRow(function(id) result[#result+1]=name(id) end)
        return result
    end
    function L.prepare(hasScavenger)
        if E.runtime.isGuest() then return end
        -- The game may load the two tables at different times.
        if not E.valid(tables.utility) then tables.utility=E.objects.find('/Script/Pal.Default__PalUtility') end
        if not E.valid(tables.bait) then
            local b=E.objects.find(bait)
            if E.valid(b) then tables.bait,tables.baits=b,names(b) end
        end
        if hasScavenger then scavenger.prepare() end
        if index and E.valid(tables.drop) then return end
        local d=E.objects.find(drop)
        if not E.valid(d) then return end
        local byId={}
        for _,key in ipairs(names(d)) do
            local row=d:FindRow(key)
            if row then
                local id=name(row.CharacterID):lower()
                byId[id]=byId[id] or {}
                table.insert(byId[id],key)
            end
        end
        tables.drop=d
        index=byId
    end
    local function apply(frame, row, field, to)
        local from=row[field]
        if from==to then return end
        frame[#frame+1]={row=row,field=field,from=from,to=to}
        row[field]=to
        local actual=row[field]
        frame[#frame].to=actual
        if math.abs(actual-to)>0.00001 then error('write failed: '..field) end
    end
    local function change(frame, restore)
        for n=1,#frame do
            local c=frame[restore and #frame+1-n or n]
            local wanted=restore and c.from or c.to
            local ok=pcall(function()
                -- Do not overwrite a newer edit made by a different hook.
                if c.row[c.field]==(restore and c.to or c.from) then c.row[c.field]=wanted end
            end)
            if not ok then E.log('Ascension: could not restore '..c.field) end
        end
    end
    local function bind(path, modify)
        local stack={}
        hooks[#hooks+1]=stack
        local function before(...)
            local parent=stack[#stack]
            local frame={}
            stack[#stack+1]=frame
            if parent then change(parent,true) end
            local ok,err=pcall(modify,frame,...)
            if not ok then
                change(frame,true)
                stack[#stack]={}
                E.guard('Ascension loot',function() error(err) end)
            end
        end
        local function after()
            local frame=table.remove(stack)
            if frame then change(frame,true) end
            if stack[#stack] then change(stack[#stack],false) end
        end
        RegisterHook('/Script/Pal.'..path,before,after)
    end
    function L.reset()
        scavenger.reset()
        for _,stack in ipairs(hooks) do
            while #stack>0 do change(table.remove(stack),true) end
        end
        index,tables=nil,{}
    end
    local function killer(attacker)
        if not E.valid(attacker) then return end
        local direct=read(function() return attacker.PlayerState.GuildBelongTo end)
        if E.valid(direct) then return direct end
        local trainer=read(function() return tables.utility:GetTrainerPlayer(attacker) end)
        if E.valid(trainer) then return read(function() return trainer.PlayerState.GuildBelongTo end) end
    end
    local function defeat(frame,_,victimParam,attackerParam)
        if not index or not E.valid(tables.drop) then return end
        local victim=victimParam:get()
        if not E.valid(victim) or not E.runtime.isAuthority(victim)
            or not E.valid(tables.utility) or not tables.utility:IsWildNPC(victim) then return end
        local param=victim.CharacterParameterComponent.IndividualParameter
        if not E.valid(param) then return end
        local rows=index[name(param.SaveParameter.CharacterID):lower()]
        if not rows then return end
        local p=M.progress(killer(attackerParam:get()))
        if not p or p.count==0 then return end
        for _,key in ipairs(rows) do
            local row=tables.drop:FindRow(key)
            if row then
                for _,prefix in ipairs({'','Area'}) do
                    for i=1,10 do
                        local rateKey=prefix..'Rate'..i
                        local rate=row[rateKey]
                        if type(rate)=='number' and rate>0 then
                            local item=name(row[prefix..'ItemId'..i])
                            local lo=(prefix=='' and 'min' or 'AreaMin')..i
                            local hi=prefix..'Max'..i
                            if item~='None' and row[lo]>=0 and row[hi]>=row[lo] and row[hi]>0 then
                                local draw=math.random(0,99)
                                apply(frame,row,rateKey,A.chance(item,rate,p))
                                apply(frame,row,hi,A.quantity(row[hi],p,draw))
                                apply(frame,row,lo,A.quantity(row[lo],p,draw))
                            end
                        end
                    end
                end
            end
        end
    end
    local function catch(frame,context)
        if not E.valid(tables.bait) then return end
        local component=context:get()
        if not E.valid(component) or not E.runtime.isAuthority(component) then return end
        local _,guild=E.stand.senderGuild(component)
        local p=M.progress(guild)
        if not p or not p.fishing then return end
        for _,key in ipairs(tables.baits) do
            local row=tables.bait:FindRow(key)
            if row then
                local field='ItemLotteryAddDropPercent'
                if row[field]>=0 and row[field]<100 then apply(frame,row,field,A.bait(row[field],p)) end
            end
        end
    end
    function L.install()
        scavenger.install()
        bind('PalUtility:DropItem_FromEnemyDeath',defeat)
        bind('PalNetworkFishingComponent:FinishCutscene_ToServer',catch)
    end
    return L
end
