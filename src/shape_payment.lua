-- Count carried coins only. PalMoneyData also includes nearby storage.
return function(E)
    local P={}
    local valid,read,guid=E.valid,E.util.read,E.util.guid
    local amount=E.config.baseShapePrice
    P.price=type(amount)=='number' and amount==amount and math.max(0,math.min(1000000,math.floor(amount))) or 1000

    function P.cost(current,draft,price)
        if current.shape==draft.shape and (current.shape=='circle' or current.sizing==draft.sizing) then return 0 end
        return price
    end
    local function coins(inv)
        local n=E.util.int(inv:CountItemNum64(FName('Money')))
        if n and n>=0 then return n end
    end
    function P.balance(pc)
        return read(function() return coins(pc.PlayerState:GetInventoryData()) end)
    end
    local function copy(id)
        return {A=id.A,B=id.B,C=id.C,D=id.D}
    end
    local function spend(pc,inv,price)
        local out={}
        if not inv:TryGetContainerFromStaticItemID(FName('Money'),out) then return end
        local bag=out.OutContainer
        local net=pc.Transmitter:GetItem()
        if not valid(bag) or not valid(net) or net:GetOwner():GetAddress()~=pc.Transmitter:GetAddress() then return end
        local ids=E.objects.find('/Script/Engine.Default__KismetGuidLibrary')
        for i=0,bag:Num()-1 do
            local slot=bag:Get(i)
            if valid(slot) and not slot:IsEmpty() and slot:GetItemId().StaticId:ToString()=='Money' then
                local count=math.min(slot:GetStackCount(),price)
                if count<=0 then return end
                local id=slot:GetSlotId()
                local target={ContainerId={ID=copy(id.ContainerId.ID)},SlotIndex=id.SlotIndex}
                net:RequestDispose_ToServer(copy(ids:NewGuid()),{SlotId=target,Num=count})
                price=price-count
                if price==0 then return end
            end
        end
    end

    -- The native disposal call returns void. Verify the observed debit and
    -- refund that exact amount if a stack failed or the shape could not save.
    local function restore(inv,before,price)
        local after=assert(coins(inv))
        local paid=before-after
        if paid==0 then return end
        assert(paid>0 and paid<=price,'Unexpected coin balance')
        inv:AddItem_ServerInternal(FName('Money'),paid,false,0,false)
        assert(coins(inv)==before,'Gold Coin refund failed')
    end
    function P.debit(pc,guild,price)
        if price==0 then return true end
        if not valid(pc) or not E.runtime.isAuthority(pc) or not valid(pc.PlayerState) then return false end
        local state=pc.PlayerState
        if not valid(state.GuildBelongTo) or guid(state.GuildBelongTo:GetId())~=guild then return false end
        local inv=state:GetInventoryData()
        if not valid(inv) then return false end
        local before=coins(inv)
        if not before or before<price then return false end
        local function refund()
            return E.guard('shape refund',function() restore(inv,before,price) end)
        end
        local ok,paid=E.guard('shape payment',function()
            spend(pc,inv,price)
            return coins(inv)==before-price
        end)
        if ok and paid then return true,refund end
        refund()
        return false
    end
    return P
end
