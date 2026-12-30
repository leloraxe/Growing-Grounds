-- A second recipe using the installed lab class. Keep its own identity in
-- both build and world data, including when an existing world is reloaded.
return function(E)
    local F={id='GG_FieldLab'}
    local function data(dir,name)
        return E.objects.find('/Game/Pal/DataTable/'..dir..'/DT_'..name..'.DT_'..name)
    end
    local function copy(t,overrides,skip)
        local source=t:FindRow('Lab')
        t.RowStruct:ForEachProperty(function(p)
            local k=p:GetFName():ToString()
            if overrides[k]==nil then overrides[k]=source[k] end
        end)
        E.colors.lab.settle(t,F.id,overrides,skip)
    end
    local function text(t,k,value)
        local row=t:FindRow(k)
        if row then row.TextData=FText(value) else t:AddRow(k,{TextData=FText(value)}) end
        assert(t:FindRow(k),'missing lab text '..k)
    end
    function F.prepare()
        local world=data('MapObject','MapObjectMasterDataTable')
        local build=data('MapObject/Building','BuildObjectDataTable')
        local icon=data('MapObject/Building','BuildObjectIconDataTable')
        local tech=data('Technology','TechnologyRecipeUnlock')
        if not (E.valid(world) and E.valid(build) and E.valid(tech)) then return false end
        local unlock=tech:FindRow('Lab')
        if not (world:FindRow('Lab') and build:FindRow('Lab') and unlock) then return false end
        local names=data('Text','MapObjectNameText')
        local descriptions=data('Text','BuildObjectDescText')
        local fr=E.util.read(E.culture)=='fr'
        if E.valid(names) then text(names,'MAPOBJECT_NAME_'..F.id,fr and 'Laboratoire de terrain' or 'Field Research Lab') end
        if E.valid(descriptions) then
            text(descriptions,'BUILDOBJECT_DESC_'..F.id,fr and 'Améliore le butin et la pêche de toute la guilde. Un projet à la fois entre les deux labos.'
                or 'Research better wild Pal drops and fishing for your guild. Both labs share one active project.')
        end
        copy(world,{},{BlueprintClassSoft=true})
        if E.valid(icon) and icon:FindRow('Lab') then copy(icon,{},{SoftIcon=true}) end
        copy(build,{MapObjectId=FName(F.id),SortId=build:FindRow('Lab').SortId+1})
        local list=unlock.UnlockBuildObjects
        for i=1,#list do if list[i]:ToString()==F.id then return true end end
        local nextIndex=#list+1
        list[nextIndex]=FName(F.id)
        return #list==nextIndex and list[nextIndex]:ToString()==F.id
    end
    function F.isField(model)
        return E.valid(model) and model.BuildObjectId:ToString()==F.id
    end
    function F.owner(concrete)
        local manager=E.objects.first('PalMapObjectManager')
        if E.valid(manager) then return manager:FindModel(concrete:GetModelInstanceId()) end
    end
    return F
end
