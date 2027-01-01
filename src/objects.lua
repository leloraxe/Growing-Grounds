-- One initial lookup for these small sets; construction notifications add new
-- objects and validity/name checks remove destroyed or recycled wrappers.
-- This module is local to Growing Grounds and never replaces UE4SS globals.
return function(E)
    local O={}
    local definitions={
        PalBaseCampModel='/Script/Pal.PalBaseCampModel',
        BP_BuildObject_PalBoxV2_C='/Game/Pal/Blueprint/MapObject/BuildObject/BP_BuildObject_PalBoxV2.BP_BuildObject_PalBoxV2_C',
        WBP_IngameMenu_Mission_C='/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Task/WBP_IngameMenu_Mission.WBP_IngameMenu_Mission_C',
        WBP_ItemChest_C='/Game/Pal/Blueprint/UI/MapObject/ItemChest/WBP_ItemChest.WBP_ItemChest_C',
        PalGameInstance='/Script/Pal.PalGameInstance',
        PalMasterDataTableAccess_BaseCampLevelData='/Script/Pal.PalMasterDataTableAccess_BaseCampLevelData',
        PalMapObjectItemChestModel='/Script/Pal.PalMapObjectItemChestModel',
        PalMapObjectTorchModel='/Script/Pal.PalMapObjectTorchModel',
        PalMapObjectModel='/Script/Pal.PalMapObjectModel',
        PalMapObjectPalFoodBoxModel='/Script/Pal.PalMapObjectPalFoodBoxModel',
        PalGroupGuild='/Script/Pal.PalGroupGuild',
        PalPlayerState='/Script/Pal.PalPlayerState',
        -- Monitoring Stand: the stands, characters near bases, raids and the game clock.
        PalMapObjectBaseCampPassiveWorkHardModel='/Script/Pal.PalMapObjectBaseCampPassiveWorkHardModel',
        PalCharacter='/Script/Pal.PalCharacter',
        PalInvaderIncidentBase='/Script/Pal.PalInvaderIncidentBase',
        -- Base glyphs: a raid's info names the base it reaches (the shield's deed, src/glyph.lua).
        PalInvaderInfo='/Script/Pal.PalInvaderInfo',
        PalTimeManager='/Script/Pal.PalTimeManager',
        -- Eat their fill: a base Pal's meal under way (src/stand.lua X.eatPass).
        PalAIActionBaseCampRecoverHungry='/Script/Pal.PalAIActionBaseCampRecoverHungry',
        -- Working Pal limit: the game makes one for each map it loads (src/worker_limit.lua).
        PalOptionSubsystem='/Script/Pal.PalOptionSubsystem',
    }
    if E.config and E.config.ascension==true then
        definitions.BP_BuildObject_Lab_C='/Game/Pal/Blueprint/MapObject/BuildObject/BP_BuildObject_Lab.BP_BuildObject_Lab_C'
    end
    local sets,paths={},{}
    local function current(record)
        return record and E.valid(record.object) and record.object:GetFullName()==record.name
    end
    function O.find(path)
        local record=paths[path]
        if current(record) then return record.object end
        local object=StaticFindObject(path)
        paths[path]=E.valid(object) and {object=object,name=object:GetFullName()} or nil
        return object
    end
    local function state(name)
        if not sets[name] then sets[name]={seeded=false,watched=false,records={},pending={}} end
        return sets[name]
    end
    local function add(s,object,expectedClass)
        if E.valid(object) and not object:HasAnyFlags(0x30) then
            -- A queued address can already belong to a different class by the next refresh.
            if expectedClass and not object:IsA(expectedClass) then return end
            local name=object:GetFullName()
            s.records[name]={object=object,name=name}
        end
    end
    -- The set brought up to date: seeded on first use, then the objects notified since.
    local function filled(name)
        local s=state(name)
        -- If a notification could not be registered, preserve correctness with
        -- the original lookup; never silently freeze membership at startup.
        if not s.seeded or not s.watched then
            s.records={}
            for _,object in ipairs(FindAllOf(name) or {}) do add(s,object) end
            s.seeded=true
        end
        for _,object in ipairs(s.pending) do add(s,object,definitions[name]) end
        s.pending={}
        return s
    end
    function O.all(name)
        if not definitions[name] then return FindAllOf(name) or {} end
        local s=filled(name)
        -- names[i] is the full name current() has just compared for result[i]:
        -- a frequent observer can use it instead of asking the engine again.
        local result,names={},{}
        for name,record in pairs(s.records) do
            if current(record) then result[#result+1]=record.object;names[#result]=name
            else s.records[name]=nil end
        end
        return result,names
    end
    -- A set read in slices (structure_health.lua: thousands of map objects): its records as they are, unchecked, so the full
    -- names are not all asked in one frame. Each record is checked when its slice reads it (O.keep).
    function O.records(name)
        local list={}
        for _,record in pairs(filled(name).records) do list[#list+1]=record end
        return list
    end
    -- True when a record from O.records is still its object (valid, same full name); a stale one leaves the set.
    function O.keep(name,record)
        if current(record) then return true end
        local s=sets[name]
        if s and s.records[record.name]==record then s.records[record.name]=nil end
        return false
    end
    function O.first(name) return O.all(name)[1] end
    -- Frequent observers must never activate the global-search fallback. The
    -- ordinary reconciliation seeds this set and remains responsible for
    -- discovery if construction notifications are unavailable.
    function O.tracked(name)
        local s=sets[name]
        if not s or not s.seeded or not s.watched then return end
        return O.all(name)
    end
    function O.install(onCreated)
        for name,path in pairs(definitions) do
            local s=state(name)
            if not s.watched then
                local ok=E.guard('object notifications '..name,function()
                    NotifyOnNewObject(path,function(object)
                        -- Defer inspection until the next game-thread refresh:
                        -- the constructed object may still be initializing.
                        -- An unseeded set finds every live object on its first use,
                        -- so queueing for it would only grow when nobody reads it.
                        if s.seeded then s.pending[#s.pending+1]=object end
                        if onCreated then onCreated(name,object) end
                    end)
                end)
                s.watched=ok
            end
        end
    end
    return O
end
