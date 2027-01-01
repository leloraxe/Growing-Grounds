-- Server-authored UI data on a mod-owned native SceneComponent. It replicates
-- through the existing Palbox actor channel; a standalone TargetPoint was not
-- delivered to the live client. No game component is repurposed.
-- X/Y are hundredths of current/next percent. Z carries a version marker, level,
-- range-enabled flag and chest cap as exact integers. No extra replicated object.
-- Legacy scale stores a maximum radius and repeated radius/policy stamp.
-- Total-cap scale stores maximum radius, packed start/end/torch cap and a repeated revision.
-- Scale.Y = start + 97*maximum + 9409*torchCap (third radix digit; an older server
-- sends Y < 9409, which reads as no torch cap and is never inferred locally).
-- Scale.X = 100*maximumPercent + 46080*palExpCap (an older server sends X <= 40001,
-- which reads as no Pal EXP cap; 46080*351 stays below 2^24, and the range maximum
-- keeps room up to +360%).
-- Split replication never borrows the client's own settings.
return function(E)
    local P = {}
    local marker, records, reported = {}, {}, {}
    local MAGIC, LEGACY, MAX_LEVEL = 400000, 232000, 1000
    -- Fixed wire radix: 7 bits hold chest cap + range flag; Palbox cap follows.
    -- The largest encoded position stays below 2^24 (exact float integers).
    local PALBOX_MAGIC, FLAGS_RADIX = 1000000, 128
    -- Version 4 uses a negative stamp (old clients reject it). Scale.Y packs
    -- start/total; scale.Z repeats the stamp so split property updates are hidden.
    -- A 7-bit revision changes with either policy or preview. All stamps < 2^24.
    local TOTAL_RADIX, REVISIONS = 97, 128
    local TORCH_RADIX = TOTAL_RADIX * TOTAL_RADIX
    local EXP_RADIX = 46080
    assert((100+E.range.limits.maxRangeBonusPercent)*100+1 < EXP_RADIX
        and EXP_RADIX*(E.range.limits.maxPalExpBonusPercent+1) < 2^24, 'Pal EXP cap does not fit the preview')
    local function maximumField(value)
        return value>=9999 and value<=(100+E.range.limits.maxRangeBonusPercent)*100+1
    end
    local componentPath='/Script/Engine.SceneComponent'
    -- Second record: one more hidden component on the same Palbox, for bonuses the first record
    -- has no room for. Location = {X=structure health cap and two start levels, Y=three start levels,
    -- Z=EXTRA_BASE+revision}: a single vector, so it never arrives split. Older decoders read this Z as
    -- no record at all (below LEGACY+1 and not negative), so they keep only their own record.
    -- Y = chest start + START_RADIX*(Pal EXP start + START_RADIX*torch start); 0 from a 0.2.4 server,
    -- which had no start levels.
    -- X = structure health cap + CAP_RADIX*(structure start + START_RADIX*Palbox start level); the cap
    -- alone (X <= 1000) from a 0.2.4 server. Every field is a whole number and each start is 1..34,
    -- so X stays below 2^24 (exact float integers). A 0.2.4 decoder wants Y = 0, so it drops this
    -- record (the structure row) from a newer server: server and clients update together.
    local EXTRA_BASE, START_RADIX, CAP_RADIX = 100000, 64, 1024
    assert(E.range.limits.startLevel < START_RADIX, 'start level does not fit the preview')
    assert(E.range.limits.maxStructureHealthBonusPercent < CAP_RADIX
        and CAP_RADIX*START_RADIX*START_RADIX < 2^24, 'start levels do not fit the preview')
    local extraMarker, extraRecords = {}, {}
    local util = E.util
    local find, guid, read, u32 = util.find, util.guid, util.read, util.u32
    local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end
    local function authority(actor)
        return find('/Script/Pal.Default__PalUtility'):IsServer(actor)
    end
    local function decode(location)
        if not location then return end
        local x,y,z=location.X,location.Y,location.Z
        if not finite(x) or not finite(y) or not finite(z) then return end
        local limits=E.range.limits
        local payload=z-MAGIC
        local level,rangeEnabled,chestCap,palboxCap,revision
        if z<0 then
            if z%1~=0 then return end
            payload=-z-1
            local packed=math.floor(payload/(MAX_LEVEL+1))
            local flags=packed%FLAGS_RADIX
            revision=math.floor(packed/FLAGS_RADIX)
            level=payload-packed*(MAX_LEVEL+1)
            if revision>=REVISIONS or flags>limits.maxChestBonusSlots*2+1 then return end
            rangeEnabled,chestCap=flags%2==1,math.floor(flags/2)
        elseif z>=PALBOX_MAGIC then
            payload=z-PALBOX_MAGIC
            local packed=math.floor(payload/(MAX_LEVEL+1))
            palboxCap=math.floor(packed/FLAGS_RADIX)
            local flags=packed%FLAGS_RADIX
            if palboxCap>64 or flags>limits.maxChestBonusSlots*2+1 then return end
            level=payload-packed*(MAX_LEVEL+1)
            rangeEnabled,chestCap=flags%2==1,math.floor(flags/2)
        elseif payload>=1 then
            local flags=math.floor(payload/(MAX_LEVEL+1))
            if flags<0 or flags>limits.maxChestBonusSlots*2+1 then return end
            level=payload-flags*(MAX_LEVEL+1)
            rangeEnabled,chestCap=flags%2==1,math.floor(flags/2)
        else
            level=z-LEGACY -- older servers provide radius preview only
        end
        if level<1 or level>MAX_LEVEL or math.abs(level-math.floor(level+0.5))>0.01 then return end
        level=math.floor(level+0.5)
        local maxPercent=(100+limits.maxRangeBonusPercent)*100+1
        if x<9999 or x>maxPercent or (y~=-100 and (y<9999 or y>maxPercent)) then return end
        return {level=level,current=x/100,nextPercent=y~=-100 and y/100 or nil,
            rangeEnabled=rangeEnabled,chestCap=chestCap,palboxCap=palboxCap,totalRevision=revision}
    end
    -- The tests: a new record's location must not read as this record (an older client runs this same decoder).
    P.decode=decode
    local function extraDecode(location)
        if not location then return end
        local x,y,z=location.X,location.Y,location.Z
        if not finite(x) or not finite(y) or not finite(z) then return end
        if z%1~=0 or z<EXTRA_BASE or z>=EXTRA_BASE+REVISIONS or y%1~=0 or y<0 then return end
        if x%1~=0 or x<0 then return end
        local cap=x
        local record={revision=z-EXTRA_BASE}
        if y>0 then
            local top=E.range.limits.startLevel
            cap=x%CAP_RADIX
            local palbox,structure=math.floor(x/CAP_RADIX/START_RADIX),math.floor(x/CAP_RADIX)%START_RADIX
            local torch,palExp=math.floor(y/START_RADIX/START_RADIX),math.floor(y/START_RADIX)%START_RADIX
            local chest=y%START_RADIX
            for _,v in ipairs({chest,palExp,torch,structure,palbox}) do
                if v<1 or v>top then return end
            end
            record.chestStart,record.palExpStart,record.torchStart=chest,palExp,torch
            record.structureStart,record.palboxStartLevel=structure,palbox
        end
        if cap>E.range.limits.maxStructureHealthBonusPercent then return end
        record.structureCap=cap>0 and cap or nil
        return record
    end
    local function baseOf(owner)
        if not E.valid(owner) then return end
        if not owner:IsA(find('/Script/Pal.PalBuildObjectBaseCampPoint')) then return end
        local model=owner:GetModel()
        if not E.valid(model) then return end
        local concrete=model:GetConcreteModel(false)
        if not E.valid(concrete) or concrete.bForRaidBossArea then return end
        return guid(concrete.BaseCampId),owner
    end
    local function ownerBase(component)
        return baseOf(component:GetOwner())
    end
    local function ours(component)
        if not E.valid(component) then return end
        -- Only our bare scene component may carry this protocol, never one of
        -- the game's meshes or a component belonging to another actor type.
        if component:GetClass():GetFullName()~='Class '..componentPath then return end
        return decode(component.RelativeLocation)
    end
    local function extraOurs(component)
        if not E.valid(component) then return end
        if component:GetClass():GetFullName()~='Class '..componentPath then return end
        return extraDecode(component.RelativeLocation)
    end
    local function state(model)
        local id=guid(model:GetId())
        local record=records[id]
        if not record or not E.valid(record.component) then return end
        if record.component:GetFullName()~=record.path then return end
        -- P.refresh proved the owner and class when it recorded this component;
        -- the 250 ms watcher only needs the identity and the current value.
        local location=record.component.RelativeLocation
        local value=decode(location)
        local scale=record.component.RelativeScale3D
        if value and value.totalRevision~=nil then
            if scale and finite(scale.X) and finite(scale.Y) and scale.Z==location.Z
                    and scale.Y%1==0 and scale.Y>=0
                    and scale.Y<TORCH_RADIX*(E.range.limits.maxTorchBonusPercent+1) then
                local pair=scale.Y%TORCH_RADIX
                local start,maximum=pair%TOTAL_RADIX,math.floor(pair/TOTAL_RADIX)
                -- A cap of 0 and an older server both leave the torch absent.
                local torch=math.floor(scale.Y/TORCH_RADIX)
                if torch>=1 then value.torchCap=torch end
                if start>=1 and maximum>=start and maximum<=E.range.limits.maxPalboxBoxes then
                    value.palboxStart,value.palboxMaximum=start,maximum
                end
                -- The Pal EXP cap is the radix digit above the range maximum.
                local exp=math.floor(scale.X/EXP_RADIX)
                local rest=scale.X-exp*EXP_RADIX
                if exp>=1 and exp<=E.range.limits.maxPalExpBonusPercent then value.palExpCap=exp end
                if exp>=0 and exp<=E.range.limits.maxPalExpBonusPercent and maximumField(rest) then
                    value.maximumPercent=rest/100
                end
            end
        end
        if value then
            local extra=extraRecords[id]
            local decoded=extra and E.valid(extra.component) and extra.component:GetFullName()==extra.path
                and extraDecode(extra.component.RelativeLocation)
            if decoded then
                value.structureCap,value.extraRevision=decoded.structureCap,decoded.revision
                value.chestStart,value.palExpStart=decoded.chestStart,decoded.palExpStart
                value.torchStart,value.structureStart=decoded.torchStart,decoded.structureStart
                value.palboxStartLevel=decoded.palboxStartLevel
            end
        end
        if value and value.totalRevision==nil and scale and finite(scale.X) and finite(scale.Y) and finite(scale.Z)
                and math.abs(scale.Y-location.X)<=0.01 and scale.Z==location.Z
                and scale.X>=9999 and scale.X<=(100+E.range.limits.maxRangeBonusPercent)*100+1 then
            value.maximumPercent=scale.X/100
        end
        return value
    end
    function P.revision(model)
        local value=state(model)
        if not value then return end
        return table.concat({value.level,value.current,tostring(value.nextPercent),
            tostring(value.rangeEnabled),tostring(value.chestCap),tostring(value.palboxCap),
            tostring(value.maximumPercent),tostring(value.palboxStart),tostring(value.palboxMaximum),tostring(value.torchCap),
            tostring(value.palExpCap),tostring(value.structureCap),tostring(value.extraRevision),
            tostring(value.chestStart),tostring(value.palExpStart),tostring(value.torchStart),
            tostring(value.structureStart),tostring(value.palboxStartLevel)},':')
    end
    function P.read(model,baseline,level,radius)
        -- Policy remains server-authored during split replication. The UI must
        -- wait for a coherent level/radius/preview before replacing its values.
        local value=state(model)
        if not value or value.level~=level or math.abs(value.current-radius/baseline*100)>0.05 then
            return nil,value,true
        end
        local id=guid(model:GetId())
        local signature=table.concat({level,value.current,tostring(value.nextPercent),tostring(value.maximumPercent),tostring(value.palboxStart),tostring(value.palboxMaximum),tostring(value.torchCap),tostring(value.palExpCap),tostring(value.structureCap),tostring(value.chestStart),tostring(value.palExpStart),tostring(value.torchStart),tostring(value.structureStart),tostring(value.palboxStartLevel)},':')
        if reported[id]~=signature then
            reported[id]=signature
            E.log(string.format('received server preview: level=%d current=%.2f next=%s maximum=%s Palbox=%s..%s torch=%s Pal EXP=%s structure health=%s start levels: chest=%s Pal EXP=%s torch=%s structure health=%s Palbox=%s',
                level,value.current,tostring(value.nextPercent),tostring(value.maximumPercent),tostring(value.palboxStart),tostring(value.palboxMaximum),tostring(value.torchCap),tostring(value.palExpCap),tostring(value.structureCap),tostring(value.chestStart),tostring(value.palExpStart),tostring(value.torchStart),tostring(value.structureStart),tostring(value.palboxStartLevel)))
        end
        return value.nextPercent,value
    end
    function P.refresh()
        records,extraRecords={},{}
        local boxes=E.objects.all('BP_BuildObject_PalBoxV2_C')
        local class=find(componentPath)
        if E.valid(class) then
            for _,box in ipairs(boxes) do
                if E.valid(box) then
                    -- UE4SS (2281fa31 and 4.0.0) returns a Lua array of RemoteUnrealParam here,
                    -- unlike a reflected TArray property with a ForEach method.
                    for _,item in ipairs(box:K2_GetComponentsByClass(class)) do
                        local component=item:get()
                        if ours(component) then
                            local id=ownerBase(component)
                            if id then
                                records[id]={component=component,path=component:GetFullName()}
                            end
                        elseif extraOurs(component) then
                            local id=ownerBase(component)
                            if id then
                                extraRecords[id]={component=component,path=component:GetFullName()}
                            end
                        end
                    end
                end
            end
        end
        for _,state in pairs(marker) do state.live=false end
        for _,state in pairs(extraMarker) do state.live=false end
    end
    -- A hidden, replicated, non-ticking scene component on the Palbox; destroyed again if its
    -- first value does not read back.
    local function newComponent(palbox,location,scale,check)
        assert(palbox.bReplicates,'Palbox actor is not replicated')
        local class=find(componentPath)
        assert(E.valid(class),'Native preview component class unavailable')
        -- Wake the existing channel before creating or modifying its
        -- replicated subobject. Do not change the Palbox's dormancy policy.
        palbox:FlushNetDormancy()
        local component=palbox:AddComponentByClass(class,true,{
            Rotation={X=0,Y=0,Z=0,W=1},Translation={X=0,Y=0,Z=0},Scale3D={X=1,Y=1,Z=1},
        },false)
        assert(E.valid(component),'Native preview component creation failed')
        local ok,err=pcall(function()
            component:SetMobility(2)
            component:SetComponentTickEnabled(false)
            component:SetVisibility(false,false)
            component:SetHiddenInGame(true,false)
            component:K2_SetRelativeLocation(location,false,{},true)
            component:SetRelativeScale3D(scale)
            component:SetIsReplicated(true)
            assert(check(component),'Preview component setup did not stick')
        end)
        if not ok then component:K2_DestroyComponent(palbox);error(err) end
        palbox:ForceNetUpdate()
        return component
    end
    -- The second record of one base: the structure health cap and the five start levels, with its own
    -- 7-bit revision.
    local function publishExtra(palbox,id,cap,starts)
        local state=extraMarker[id]
        local component=state and state.component
        if not E.valid(component) or component:GetFullName()~=state.path then
            local old=extraRecords[id]
            component=old and old.component
            state=nil
        end
        local prior=E.valid(component) and extraDecode(component.RelativeLocation)
        local revision=prior and prior.revision or 0
        local x=cap+(starts and CAP_RADIX*(starts.structure+START_RADIX*starts.palbox) or 0)
        local y=starts and starts.chest+START_RADIX*(starts.palExp+START_RADIX*starts.torch) or 0
        local current=prior and component.RelativeLocation
        if prior and (current.X~=x or current.Y~=y) then revision=(revision+1)%REVISIONS end
        local location={X=x,Y=y,Z=EXTRA_BASE+revision}
        assert(extraDecode(location),'Invalid second preview record')
        if not E.valid(component) then
            component=newComponent(palbox,location,{X=1,Y=1,Z=1},extraOurs)
            E.log('server upgrade preview second record created on Palbox channel')
        end
        if not state then state={component=component,path=component:GetFullName()};extraMarker[id]=state end
        state.live=true
        local old=component.RelativeLocation
        if old.X~=location.X or old.Y~=location.Y or old.Z~=location.Z then
            palbox:FlushNetDormancy()
            component:K2_SetRelativeLocation(location,false,{},true)
            palbox:ForceNetUpdate()
        end
    end
    function P.publish(palbox,model,nextPercent,maximumPercent)
        if not authority(model) then return end
        local id=guid(model:GetId())
        local baseline=E.runtime.baseline(model)
        local bonuses=E.runtime.bonuses(model)
        local radius=E.shapes and E.shapes.hasCustom() and E.shapes.radius(model) or model:GetRange()
        local location={X=radius/baseline*10000,
            Y=nextPercent and nextPercent*100 or -100}
        local previous=marker[id] or records[id]
        local previousComponent=previous and previous.component
        local prior=E.valid(previousComponent) and decode(previousComponent.RelativeLocation)
        local priorScale=E.valid(previousComponent) and previousComponent.RelativeScale3D
        local packedTotal=0
        if bonuses.palboxStart~=nil then
            local start,maximum=bonuses.palboxStart,bonuses.palboxMaximum
            assert(finite(start) and finite(maximum) and start%1==0 and maximum%1==0
                and start>=1 and start<=maximum and maximum<=E.range.limits.maxPalboxBoxes,'Invalid Palbox totals')
            packedTotal=start+TOTAL_RADIX*maximum
        end
        -- Independent of Palbox: the torch cap is the third radix digit.
        local torch=bonuses.torchCap or 0
        assert(finite(torch) and torch%1==0 and torch>=0 and torch<=E.range.limits.maxTorchBonusPercent,'Invalid torch cap')
        packedTotal=packedTotal+TORCH_RADIX*torch
        local exp=bonuses.palExpCap or 0
        assert(finite(exp) and exp%1==0 and exp>=0 and exp<=E.range.limits.maxPalExpBonusPercent,'Invalid Pal EXP cap')
        if maximumPercent then
            assert(finite(maximumPercent) and maximumPercent>=100 and
                maximumPercent<=100+E.range.limits.maxRangeBonusPercent+0.0001,'Invalid maximum preview')
        end
        local packedMaximum=(maximumPercent and maximumPercent*100 or 0)+EXP_RADIX*exp
        local revision=prior and prior.totalRevision or 0
        if prior and (prior.totalRevision==nil or prior.level~=model:GetLevel()
                or math.abs(prior.current*100-location.X)>0.01
                or math.abs((prior.nextPercent and prior.nextPercent*100 or -100)-location.Y)>0.01
                or prior.rangeEnabled~=bonuses.rangeEnabled or prior.chestCap~=bonuses.chestCap
                or not priorScale or priorScale.Y~=packedTotal
                or math.abs(priorScale.X-packedMaximum)>0.01) then
            revision=(revision+1)%REVISIONS
        end
        location.Z=-(1+model:GetLevel()+(MAX_LEVEL+1)*
            (revision*FLAGS_RADIX+bonuses.chestCap*2+(bonuses.rangeEnabled and 1 or 0)))
        assert(decode(location),'Invalid server preview')
        local scale={X=packedMaximum,Y=packedTotal,Z=location.Z}
        local state=marker[id]
        local component=state and state.component
        if not E.valid(component) or component:GetFullName()~=state.path then
            -- Reuse our own native marker after a Lua reload when possible.
            local old=records[id]
            component=old and old.component
            if not E.valid(component) then
                component=newComponent(palbox,location,scale,ours)
                E.log('server upgrade preview component created on Palbox channel')
            end
            state={component=component,path=component:GetFullName()}
            marker[id]=state
        end
        state.live=true
        local old=component.RelativeLocation
        local oldScale=component.RelativeScale3D
        if math.abs(old.X-location.X)>0.01 or math.abs(old.Y-location.Y)>0.01 or old.Z~=location.Z
                or not oldScale or math.abs(oldScale.X-scale.X)>0.01
                or math.abs(oldScale.Y-scale.Y)>0.01 or oldScale.Z~=scale.Z then
            palbox:FlushNetDormancy()
            component:K2_SetRelativeLocation(location,false,{},true)
            component:SetRelativeScale3D(scale)
            palbox:ForceNetUpdate()
        end
        if bonuses.structureCap~=nil then
            local cap=bonuses.structureCap
            assert(finite(cap) and cap%1==0 and cap>=0 and cap<=E.range.limits.maxStructureHealthBonusPercent,'Invalid structure health cap')
            local starts
            if bonuses.chestStart~=nil and bonuses.palExpStart~=nil and bonuses.torchStart~=nil
                    and bonuses.structureStart~=nil and bonuses.palboxStartLevel~=nil then
                local top=E.range.limits.startLevel
                starts={chest=bonuses.chestStart,palExp=bonuses.palExpStart,torch=bonuses.torchStart,
                    structure=bonuses.structureStart,palbox=bonuses.palboxStartLevel}
                for _,v in pairs(starts) do
                    assert(finite(v) and v%1==0 and v>=1 and v<=top,'Invalid start level')
                end
            end
            publishExtra(palbox,id,cap,starts)
        end
    end
    -- For the Monitoring Stand (src/stand.lua), which shows its settings on the same Palbox: every
    -- Palbox of a base, by base id, and one more hidden component made with the same recipe. This file's
    -- own records stay its own: a stand record's Z is out of every decoder here, and finish() below
    -- destroys only the markers this file made.
    -- Also by base id, the full name objects.all has just compared for each Palbox: a board below (P.board) checks its
    -- Palbox against it instead of asking the engine twice.
    local boxNames={}   -- Palbox -> full name, from the latest P.palboxes() only
    function P.palboxes()
        local out,names,byBox={},{},{}
        local list,listed=E.objects.all('BP_BuildObject_PalBoxV2_C')
        for i,box in ipairs(list) do
            local id=baseOf(box)
            if id then
                out[id]=box
                local name=listed and listed[i]
                if name then names[id]=name;byBox[box]=name end
            end
        end
        boxNames=byBox
        return out,names
    end
    function P.attach(palbox,location,check)
        return newComponent(palbox,location,{X=1,Y=1,Z=1},check)
    end
    -- Hidden Palbox records, shared by the colours, the dock sphere and the glyphs ----------------------
    -- The wire: every mark, op and record Z of GG over RequestRepair_ToServer and the Palbox, in one place so a new
    -- feature sees what is taken (tests/test_records.lua checks that no two share an op or a Z). Saved and sent as they are.
    P.wire={
        MARK=0x47475300,
        stand={ops={minFightLevel=0x10,ignoreLucky=0x11,restSanity=0x12,breakHours=0x13,groupHours=0x14,eatFill=0x15},
            records=12000000,group=4747000},   -- records..+639 on the Palbox (five records); group+1..+6 on a Pal
        color={op=0x20,z=13000001},
        dock={z=13000002},
        -- z: the 0.2.6 glyph record (shapes 1..16); band..bandTop: the record for more shapes, whose Z carries the mask's
        -- bits from 24 up (src/glyph.lua), found as one record under its band's first Z (P.recordKey)
        glyph={op=0x22,lookOp=0x23,z=13000003,band=13100000,bandTop=13165535},
        shape={op=0x24,z=13000005},   -- optional base footprint, distinct from the glyph
        version={z=13000004},   -- the server's Growing Grounds version (src/version_record.lua)
    }
    local GLYPH_BAND,GLYPH_TOP=P.wire.glyph.band,P.wire.glyph.bandTop
    local RECORD_Z={[P.wire.color.z]=true,[P.wire.dock.z]=true,[P.wire.glyph.z]=true,[GLYPH_BAND]=true,[P.wire.version.z]=true,[P.wire.shape.z]=true}
    -- The key a record is found under: its Z, or a band's first Z for any whole Z of that band.
    function P.recordKey(z)
        if type(z)=='number' and z%1==0 and z>=GLYPH_BAND and z<=GLYPH_TOP then return GLYPH_BAND end
        return z
    end
    local PALBOX='BP_BuildObject_PalBoxV2_C'
    local SCENE='Class /Script/Engine.SceneComponent'
    local function nameOf(object) return read(function() return object:GetFullName() end) end
    -- A kept object is {object, name}: held again only while it is valid and still has its name (a stale handle can read
    -- valid as another object, JEU.md). One check for every module that keeps a class, a texture or a record.
    function P.keep(object)
        if E.valid(object) then return {object=object,name=nameOf(object)} end
    end
    function P.held(handle)
        if handle and E.valid(handle.object) and nameOf(handle.object)==handle.name then return handle.object end
    end
    -- The bases this machine is the authority of, by base id: {base, fingerprint, guild} (the fingerprint is what a
    -- request names, the guild what it must belong to).
    function P.ownBases()
        local out={}
        for _,base in ipairs(E.objects.all('PalBaseCampModel')) do
            if E.valid(base) and read(function() return base:IsAvailable() and not base.bTemporary end) and E.runtime.isAuthority(base) then
                local id=read(function() local g=base:GetId();return {A=g.A,B=g.B,C=g.C,D=g.D} end)
                if id then
                    out[guid(id)]={base=base,guild=read(function() return guid(base:GetGroupIdBelongTo()) end),
                        fingerprint=read(function() return u32(id.A)~u32(id.B)~u32(id.C)~u32(id.D) end)}
                end
            end
        end
        return out
    end
    -- Every GG record on one Palbox, by Z (a band's records under its first Z): {[Z]={component, ...}} in the order the
    -- engine lists them.
    local function scan(palbox)
        local found={}
        local class=find(componentPath)
        if not E.valid(class) then return found end
        for _,item in ipairs(read(function() return palbox:K2_GetComponentsByClass(class) end) or {}) do
            local c=read(function() return item:get() end)
            if E.valid(c) and read(function() return c:GetClass():GetFullName() end)==SCENE then
                local z=P.recordKey(read(function() return c.RelativeLocation.Z end))
                if RECORD_Z[z] then
                    found[z]=found[z] or {}
                    table.insert(found[z],c)
                end
            end
        end
        return found
    end
    -- The record of one Z on a Palbox, and the copies of it beyond the first (nil, {} when there is none).
    function P.findRecord(palbox,Z)
        local list=scan(palbox)[Z] or {}
        return list[1],{table.unpack(list,2)}
    end
    -- Server: the one record per Palbox that a module keeps, for its Z (a band's first Z for a band). show() makes it once and then moves it in place;
    -- extra copies are destroyed; hide() takes it away. want is the record's {X, Y, Z}; noCreate is for a request hook,
    -- where nothing is constructed (JEU.md): a missing record is left to the next serve.
    function P.board(Z)
        local B={boards={}}   -- base key -> {record = kept component, palbox, palboxName}
        local boards=B.boards
        -- A board is current while its record is held and its Palbox is still the one asked for: the name kept when the
        -- board was made, against the asked Palbox's name (from the latest P.palboxes() when it listed it, else read).
        local function current(board,name)
            return board and P.held(board.record) and E.valid(board.palbox) and board.palboxName==name
        end
        local function drop(palbox,component)
            pcall(function() palbox:FlushNetDormancy();component:K2_DestroyComponent(palbox);palbox:ForceNetUpdate() end)
        end
        function B.show(key,palbox,want,noCreate)
            local board=boards[key]
            local name=boxNames[palbox] or nameOf(palbox)
            local held=current(board,name)
            local component=held and board.record.object or nil
            if not component then
                local extra
                component,extra=P.findRecord(palbox,Z)
                for _,c in ipairs(extra) do drop(palbox,c) end
            end
            if not component and noCreate then return end
            if not component then
                component=P.attach(palbox,want,function(c)
                    local at=c.RelativeLocation
                    return at and at.X==want.X and at.Y==want.Y and at.Z==want.Z
                end)
            else
                local at=component.RelativeLocation
                if at.X~=want.X or at.Y~=want.Y or at.Z~=want.Z then
                    palbox:FlushNetDormancy()
                    component:K2_SetRelativeLocation(want,false,{},true)
                    palbox:ForceNetUpdate()
                end
            end
            -- a record still held keeps its handle (its name was just compared); another one is kept anew
            boards[key]={record=held and board.record or P.keep(component),palbox=palbox,palboxName=name}
        end
        function B.hide(key)
            local board=boards[key]
            boards[key]=nil
            if board and current(board,board.palboxName) then drop(board.palbox,board.record.object) end
        end
        return B
    end
    -- Clients: one walk of the Palbox class a second for the dock, glyph and colour passes, and one search of a Palbox's
    -- components for all three records. walk(now) -> list of {palbox, name, now, pass} plus .live (names); recordOf(box, Z)
    -- -> record, skipped, its full name. A record is kept by name; one gone or never seen is looked for again at most every
    -- 5 s per Palbox (then skipped is true: the caller keeps what it shows), by the first pass that needs it.
    local index,passes={},0   -- Palbox full name -> {found = {[Z] = kept record}, at = {[Z] = last missed}, pass}
    function P.walk(now)
        passes=passes+1
        local list={now=now,live={}}
        local live=list.live
        local boxes,names=E.objects.all(PALBOX)
        for i,palbox in ipairs(boxes) do
            local name=names and names[i] or nameOf(palbox)
            if name then
                live[name]=true
                index[name]=index[name] or {found={},at={}}
                list[#list+1]={palbox=palbox,name=name,now=now,pass=passes}
            end
        end
        for name in pairs(index) do
            if not live[name] then index[name]=nil end
        end
        return list
    end
    function P.recordOf(box,Z)
        local e=index[box.name]
        if not e then e={found={},at={}}; index[box.name]=e end
        local c=P.held(e.found[Z])
        if c then return c,false,e.found[Z].name end
        e.found[Z]=nil
        if e.pass~=box.pass then
            -- Each record waits 5 s from the last search that missed it, as when each module searched alone: a record held a
            -- long time and then lost is searched for at once. One scan per pass still serves all three.
            if e.at[Z] and box.now-e.at[Z]<5 then return nil,true end
            e.pass=box.pass
            for z in pairs(RECORD_Z) do if not P.held(e.found[z]) then e.at[z]=box.now end end
            for z,list in pairs(scan(box.palbox)) do e.found[z]=P.keep(list[1]) end
        end
        local h=e.found[Z]
        return h and h.object,false,h and h.name
    end
    -- A new world: nothing of the old one is kept.
    function P.forgetRecords() index={} end
    -- At 'base ready' (main.lua): the records' component class, looked up by name (src/objects.lua keeps it), so the first
    -- search of a Palbox's records finds it in hand.
    function P.prewarm() find(componentPath) end
    function P.finish()
        for id,state in pairs(marker) do
            if not state.live then
                if E.valid(state.component) and state.component:GetFullName()==state.path then
                    local owner=state.component:GetOwner()
                    if E.valid(owner) and authority(owner) then
                        owner:FlushNetDormancy()
                        state.component:K2_DestroyComponent(owner)
                        owner:ForceNetUpdate()
                    end
                end
                marker[id]=nil
            end
        end
        for id,state in pairs(extraMarker) do
            if not state.live then
                if E.valid(state.component) and state.component:GetFullName()==state.path then
                    local owner=state.component:GetOwner()
                    if E.valid(owner) and authority(owner) then
                        owner:FlushNetDormancy()
                        state.component:K2_DestroyComponent(owner)
                        owner:ForceNetUpdate()
                    end
                end
                extraMarker[id]=nil
            end
        end
    end
    return P
end
