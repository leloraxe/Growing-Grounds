return function(E)
    local R = {}
    local scale=dofile(E.root..'src/ring.lua')(E)
    local baselines, seen, originalSpacing = {}, {}, {}
    local overlapWarned, previewValues, maximumValues = false, nil, nil
    -- When this machine last saw a Palbox in hand (os.time). A base of the local player's guild
    -- that appears soon after was just placed: its boundary gets one ground pulse. The guild is
    -- asked only inside that window, so the usual refresh reads nothing more.
    local heldAt
    local PLACED_WINDOW = 15
    local util = E.util
    local find, guid = util.find, util.guid
    local function all(name) return E.objects.all(name) end
    local function first(name) return E.objects.first(name) end
    local function utility() return find('/Script/Pal.Default__PalUtility') end
    local function zeroGuid(g) return g.A == 0 and g.B == 0 and g.C == 0 and g.D == 0 end
    local function positive(n) return type(n) == 'number' and n == n and n > 0 and n < math.huge end
    -- Values that cannot change inside one synchronous refresh. The table exists
    -- only while R.refresh runs and is filled lazily, at the first call site.
    local memo
    local function remembered(name, compute)
        if not memo then return compute() end
        local value = memo[name]
        if value == nil then
            value = compute()
            memo[name] = value
        end
        return value
    end
    function R.baseline(model)
        local found = remembered('settings', function()
            local settings = utility():GetGameSetting(model)
            assert(E.valid(settings), 'Game settings unavailable')
            return {settings, settings:GetFullName()}
        end)
        local settings, key = found[1], found[2]
        if not baselines[key] then
            local radius = settings.BaseCampAreaRange
            assert(positive(radius), 'Invalid original base radius')
            baselines[key] = radius
        end
        return baselines[key]
    end
    function R.isAuthority(model) return utility():IsServer(model) end
    -- The policy is per world; the model only gives the context to read it from.
    function R.policy(model)
        -- The game's policy does not depend on the base, so one refresh reads it once.
        return remembered('policy', function()
            return E.range.settings(E.policy and E.policy(model) or E.config)
        end)
    end
    function R.bonuses(model)
        local policy=R.policy(model)
        return {rangeEnabled=not E.config.resetToVanilla and policy.maxRangeBonusPercent>0 and policy.growthPercentPerLevel>0,
            chestCap=E.config.resetToVanilla and 0 or policy.maxChestBonusSlots,
            chestStart=policy.chestStartLevel, palExpStart=policy.palExpStartLevel,
            torchStart=policy.torchStartLevel, structureStart=policy.structureStartLevel,
            palboxStartLevel=policy.palboxStartLevel,
            palboxStart=not E.config.resetToVanilla and policy.startingPalboxBoxes or nil,
            palboxMaximum=not E.config.resetToVanilla and policy.maxPalboxBoxes or nil,
            torchCap=E.config.resetToVanilla and 0 or policy.maxTorchBonusPercent,
            palExpCap=E.config.resetToVanilla and 0 or policy.maxPalExpBonusPercent,
            structureCap=E.config.resetToVanilla and 0 or policy.maxStructureHealthBonusPercent}
    end
    function R.updatePlacement(context, models)
        local settings = utility():GetGameSetting(context)
        assert(E.valid(settings), 'Placement settings unavailable')
        local key = settings:GetFullName()
        local policy = R.policy(context)
        local required = E.range.placementDistance(R.baseline(context), policy)
        local reserve = 1
        if E.shapes and E.shapes.active() and R.isAuthority(context) then
            local incoming = E.shapes.reserve()
            local largest = incoming
            for _,base in ipairs(models or {}) do
                if E.valid(base) and not base.bTemporary and base:IsAvailable() then
                    largest=math.max(largest,E.shapes.reserve(base))
                end
            end
            reserve = (largest+incoming)/2
            required = required*reserve
        end
        -- Native placement validation uses these PvE/PvP settings. Keep any
        -- stronger existing restriction, and never modify the baseline radius.
        if not originalSpacing[key] then
            originalSpacing[key] = {
                BaseCampNeighborMinimumDistance=settings.BaseCampNeighborMinimumDistance,
                BaseCampNeighborMinimumDistance_PVP=settings.BaseCampNeighborMinimumDistance_PVP,
            }
        end
        for field, original in pairs(originalSpacing[key]) do
            assert(type(original)=='number' and original==original and original>=0
                and original<math.huge, 'Invalid native placement distance')
            local target = reserve==1 and not R.bonuses(context).rangeEnabled and original or math.max(original, required)
            if settings[field] ~= target then
                settings[field] = target
                assert(math.abs(settings[field]-target)<0.1, 'Placement setting write did not stick')
                E.log(string.format('%s = %.2f cm',field,target))
            end
        end
    end
    function R.targets(models, nextGroup, nextLevel, fullGrowth)
        local entries, byId = {}, {}
        for _, model in ipairs(models) do
            if E.valid(model) and model:IsAvailable() and not model.bTemporary then
                local baseline = R.baseline(model)
                local policy = R.policy(model)
                local level = model:GetLevel()
                if nextGroup and guid(model:GetGroupIdBelongTo()) == nextGroup then level = nextLevel end
                local position = model:GetTransform().Translation
                local maximum=(E.config.resetToVanilla or policy.growthPercentPerLevel==0) and baseline or baseline * ((100 + policy.maxRangeBonusPercent) / 100)
                local reserve = E.shapes and E.shapes.hasCustom() and E.shapes.reserve(model) or 1
                local desired = fullGrowth and maximum or (E.config.resetToVanilla and baseline or E.range.radius(baseline, level, policy))
                entries[#entries+1] = {
                    id=guid(model:GetId()), baseline=baseline*reserve, x=position.X, y=position.Y,
                    desired=desired*reserve, maximum=maximum*reserve, reserve=reserve,
                }
            end
        end
        local values, conflicts = E.range.separate(entries)
        for i, entry in ipairs(entries) do byId[entry.id] = values[i]/entry.reserve end
        if #conflicts > 0 and not overlapWarned then
            overlapWarned = true
            E.log('existing vanilla-sized bases overlap; growth stopped for those bases; no bases moved or removed')
        end
        return byId
    end
    function R.maxLevel()
        return remembered('maxLevel', function()
            local data = first('PalMasterDataTableAccess_BaseCampLevelData')
            assert(E.valid(data), 'Base-level table not loaded')
            local maximum = data:GetMaxLevel()
            assert(type(maximum) == 'number' and maximum >= 1 and maximum % 1 == 0, 'Invalid max base level')
            return maximum
        end)
    end
    -- The size of the level table, or nil until it loads: Range then assumes its
    -- known 35 levels and the next refresh reconciles.
    function R.levels()
        local ok, maximum = pcall(R.maxLevel)
        return ok and maximum or nil
    end
    function R.snapshot(model)
        local baseline, level = R.baseline(model), model:GetLevel()
        local radius, maximum = E.shapes and E.shapes.radius(model) or model:GetRange(), R.maxLevel()
        assert(positive(radius), 'Base radius not replicated yet')
        assert(level >= 1 and level <= maximum, 'Base level not ready')
        local authority = R.isAuthority(model)
        -- A matching current radius cannot establish a remote server's cap,
        -- growth settings or nearby-base limits. Use a server-authored preview.
        local nextRadius
        local nextPercent
        local maximumPercent
        local bonuses
        local previewPending
        if authority then
            bonuses=R.bonuses(model)
            local models = all('PalBaseCampModel')
            if #models == 0 then models = {model} end
            nextRadius = R.targets(models, guid(model:GetGroupIdBelongTo()), math.min(level+1,maximum))[guid(model:GetId())]
            nextPercent=not E.config.resetToVanilla and nextRadius and nextRadius/baseline*100 or nil
            local outer=R.targets(models,nil,nil,true)[guid(model:GetId())]
            maximumPercent=not E.config.resetToVanilla and outer and outer/baseline*100 or nil
        elseif E.preview then
            nextPercent,bonuses,previewPending=E.preview.read(model,baseline,level,radius)
            maximumPercent=not previewPending and bonuses and bonuses.maximumPercent or nil
        end
        -- The server authors the cap; both sides spread it over the same table.
        local cap=bonuses and bonuses.chestCap
        -- Start levels ride the preview's second record; a 0.2.4 server sends it without them (its
        -- rules: from level 1). A server that sends the Pal EXP cap always sends that record too, so
        -- until it arrives every bonus with a start level waits rather than shows a guess.
        local chestStart=bonuses and bonuses.chestStart
        local startsPending=not authority and bonuses and bonuses.palExpCap~=nil and bonuses.extraRevision==nil
        local function chest(at)
            return not startsPending and cap and cap>0 and E.range.storageAtCap(at,cap,maximum,chestStart) or nil
        end
        local start=bonuses and bonuses.palboxStart
        local palboxLevel=bonuses and bonuses.palboxStartLevel or 1
        local finish=bonuses and bonuses.palboxMaximum
        local function palbox(at)
            return not previewPending and not startsPending and start and finish and E.range.palboxTotal(at,
                {startingPalboxBoxes=start,maxPalboxBoxes=finish,palboxStartLevel=palboxLevel},maximum) or nil
        end
        -- The torch cap rides the same scale field as the Palbox totals: gated alike.
        local torchCap=bonuses and bonuses.torchCap
        local function torch(at)
            return not previewPending and not startsPending and torchCap and torchCap>0
                and E.range.torchBonus(at,torchCap,maximum,bonuses.torchStart) or nil
        end
        -- The Pal EXP cap rides the scale field with the range maximum: gated alike.
        local palExpCap=bonuses and bonuses.palExpCap
        local palExpStart=bonuses and bonuses.palExpStart
        local function palExp(at)
            return not previewPending and not startsPending and palExpCap and palExpCap>0
                and E.range.palExpBonus(at,palExpCap,maximum,palExpStart) or nil
        end
        -- The structure health cap rides the preview's second record.
        local structureCap=bonuses and bonuses.structureCap
        local function structure(at)
            return not previewPending and not startsPending and structureCap and structureCap>0
                and E.range.structureHealthBonus(at,structureCap,maximum,bonuses.structureStart) or nil
        end
        return {
            level=level, maximum=maximum, radius=radius, baseline=baseline,
            currentPercent=radius / baseline * 100,
            nextPercent=nextPercent,
            maximumPercent=maximumPercent,
            previewPending=previewPending,
            -- The Palbox total has no zero to hide: the grid compares it with the boxes before any bonus.
            palboxFirst=start, palboxLast=finish, palboxStartLevel=palboxLevel,
            rangeEnabled=bonuses and bonuses.rangeEnabled,
            chestCurrent=chest(level),
            chestNext=chest(math.min(level+1,maximum)),
            palboxCurrent=palbox(level),
            palboxNext=palbox(math.min(level+1,maximum)),
            torchCurrent=torch(level),
            torchNext=torch(math.min(level+1,maximum)),
            palExpCurrent=palExp(level),
            palExpNext=palExp(math.min(level+1,maximum)),
            structureCurrent=structure(level),
            structureNext=structure(math.min(level+1,maximum)),
            atMaximum=level >= maximum, authority=authority,
        }
    end
    local function reassociate(model, oldRadius, radius)
        if radius <= oldRadius then return end
        local manager = utility():GetBaseCampManager(model)
        if not E.valid(manager) then return end
        local group, base = guid(model:GetGroupIdBelongTo()), guid(model:GetId())
        local changed = 0
        local footprint = E.shapes and E.shapes.geometry(model,radius)
        local center = footprint and model:GetTransform().Translation
        -- Only unassigned structures in this guild are candidates.
        for _, object in ipairs(FindAllOf('PalMapObjectModel') or {}) do
            if E.valid(object) and zeroGuid(object.BaseCampIdBelongTo)
                    and guid(object.GroupIdBelongTo) == group then
                local location
                local inside
                if footprint then
                    location=object.InitialTransformCache.Translation
                    inside=footprint:contains(location.X-center.X,location.Y-center.Y)
                else
                    location=object.WorkableBounds.Location
                    local target = manager:GetInRangedBaseCamp(location, 0)
                    inside=E.valid(target) and guid(target:GetId())==base
                end
                if inside then
                    manager:OnCreateMapObjectModelInServer(object, location)
                    changed = changed + 1
                end
            end
        end
        E.log('rechecked ' .. changed .. ' unassigned guild structures inside expanded base')
    end
    function R.apply(model, planned, changed)
        if not E.valid(model) or not model:IsAvailable() or not R.isAuthority(model) then return false end
        -- Temporary raid arenas use a different lifetime and are excluded.
        if model.bTemporary then return false end
        local baseline, level = R.baseline(model), model:GetLevel()
        if level < 1 or level > R.maxLevel() then return false end
        local targets = planned
        if not targets then
            local models = all('PalBaseCampModel')
            if #models == 0 then models = {model} end
            targets = R.targets(models)
        end
        local target = targets[guid(model:GetId())]
        assert(positive(target), 'Safe radius plan unavailable')
        if E.shapes and E.shapes.hasCustom() then target=E.shapes.nativeRadius(model,target) end
        local current = model:GetRange()
        if math.abs(current - target) < 0.1 then return false end
        model.AreaRange = target
        assert(math.abs(model:GetRange() - target) < 0.1, 'Server radius write did not stick')
        E.log(string.format('authority base %s: level %d, %.2f -> %.2f cm', guid(model:GetId()), level, current, target))
        E.guard('worker status refresh', function()
            local director = model.WorkerDirector
            if E.valid(director) then director:OnUpdateOwnerBaseCampStatus_ServerInternal(model) end
        end)
        if changed then
            changed[#changed+1] = {model=model, previous=current, target=target}
        else
            E.guard('building membership refresh', function() reassociate(model, current, target) end)
        end
        return true
    end
    function R.updateRing(actor, byId)
        if not E.valid(actor) then return end
        local mapModel = actor:GetModel()
        if not E.valid(mapModel) then return end
        local concrete = mapModel:GetConcreteModel(false)
        if not E.valid(concrete) or concrete.bForRaidBossArea then return end
        local base = byId[guid(concrete.BaseCampId)]
        if not E.valid(base) then return end
        local radius = base:GetRange()
        if not positive(radius) then return end
        if E.preview and R.isAuthority(base) then
            E.guard('server preview',function()
                local id=guid(concrete.BaseCampId)
                E.preview.publish(actor,base,previewValues and previewValues[id],maximumValues and maximumValues[id])
            end)
        end
        if E.boundary then
            local ok, pulsed = E.guard('boundary presentation',function()
                return E.boundary.update(actor,base,guid(concrete.BaseCampId),radius,R.justPlaced(concrete))
            end)
            if ok then
                if pulsed then heldAt = nil end -- one pulse per Palbox placed
                return
            end -- unsupported presentation API: exact old path below
        end
        scale(actor,radius)
    end
    -- EPalBuildObjectState.Simulation: the Palbox a player is placing, before a base exists for it.
    local SIMULATION = 1
    local placing = {}
    function R.justPlaced(concrete)
        if not heldAt or os.time() - heldAt > PLACED_WINDOW then return false end
        return concrete:IsSameGuildInLocalPlayer() and true or false
    end
    function R.isPlacing(actor) return E.valid(actor) and actor.CurrentState == SIMULATION end
    -- A process is a dedicated server or not for its whole life: the engine is asked once.
    local dedicated
    function R.isDedicated(context)
        if dedicated == nil then dedicated = utility():IsDedicatedServer(context) and true or false end
        return dedicated
    end
    -- The same answer for any module, found through the world's clock (a tracked object, no global search).
    -- nil while the world is not up yet or the call fails: the caller asks again later, nothing is cached.
    function R.dedicatedServer()
        if dedicated ~= nil then return dedicated end
        local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
        local context = list and list[1]
        if not E.valid(context) then return nil end
        local ok, answer = pcall(R.isDedicated, context)
        if ok then return answer end
    end
    -- True only when the engine says this machine is a client of someone else's world (a guest). A host, a solo player and a
    -- dedicated server own their bases; an unknown answer (no time manager yet, a failed call) is not a guest.
    function R.isGuest()
        local list = E.objects.tracked and E.objects.tracked('PalTimeManager')
        local context = list and list[1]
        if not E.valid(context) then return false end
        local ok, server = pcall(R.isAuthority, context)
        return ok and server == false
    end
    -- The radius a new base of the local player's guild gets: it takes the guild's level at once.
    local function placementRadius(boxes, byId, context)
        local best
        for _, actor in ipairs(boxes) do
            local mapModel = E.valid(actor) and actor:GetModel()
            local concrete = E.valid(mapModel) and mapModel:GetConcreteModel(false)
            if E.valid(concrete) and not concrete.bForRaidBossArea and concrete:IsSameGuildInLocalPlayer() then
                local base = byId[guid(concrete.BaseCampId)]
                local radius = E.valid(base) and base:GetRange()
                if positive(radius) and (not best or radius > best) then best = radius end
            end
        end
        -- The guild's bases already have it, written by the server. The largest is the one no
        -- neighbour holds back, as a new base stands clear of every other.
        if best then return best end
        -- Away from the guild's bases a client has their models but not their Palboxes:
        -- the local player's guild names its bases among the models.
        local found, group = pcall(function()
            local id = utility():GetLocalPlayerUID(context)
            local guild = utility():GetGuildByPlayerUId(context, {A=id.A, B=id.B, C=id.C, D=id.D})
            return E.valid(guild) and guid(guild:GetId()) or nil
        end)
        if found and group then
            for _, base in pairs(byId) do
                local ok, radius = pcall(function()
                    if guid(base:GetGroupIdBelongTo()) == group then return base:GetRange() end
                end)
                if ok and positive(radius) and (not best or radius > best) then best = radius end
            end
            if best then return best end
        end
        -- No base to read it from: only the machine that holds the rules can work it out.
        if not E.valid(context) or not R.isAuthority(context) then return end
        local id = utility():GetLocalPlayerUID(context)
        local guild = utility():GetGuildByPlayerUId(context, {A=id.A, B=id.B, C=id.C, D=id.D})
        if not E.valid(guild) then return end
        local baseline = R.baseline(context)
        return E.config.resetToVanilla and baseline or E.range.radius(baseline, guild:GetBaseCampLevel(), R.policy(context))
    end
    -- While a Palbox is being placed the game draws its boundary at the native radius.
    -- Show the radius the base will have once placed. Display only: nothing is written to a base.
    function R.updatePlacing(boxes, byId, context)
        local inHand = {}
        for _, actor in ipairs(boxes) do
            if R.isPlacing(actor) then inHand[#inHand+1] = actor end
        end
        -- Nobody is placing a Palbox, as always on a dedicated server: nothing else is read.
        if #inHand == 0 then placing = {}; return end
        heldAt = os.time()
        local radius = placementRadius(boxes, byId, context)
        local live = {}
        for _, actor in ipairs(inHand) do
            local name = actor:GetFullName()
            live[name] = true
            if radius then
                scale(actor, radius)
                if placing[name] ~= radius then
                    placing[name] = radius
                    E.log(string.format('Palbox being placed: boundary shown at %.2f cm', radius))
                end
            elseif placing[name] ~= false then
                placing[name] = false
                E.log('Palbox being placed: the guild radius is unknown here; the game\'s boundary stays')
            end
        end
        for name in pairs(placing) do if not live[name] then placing[name] = nil end end
    end
    local function refresh()
        if E.boundary then E.boundary.beginRefresh() end
        if E.preview then E.guard('preview discovery',E.preview.refresh) end
        local byId, live = {}, {}
        local models = all('PalBaseCampModel')
        local context = models[1] or first('PalGameInstance')
        if E.valid(context) then E.guard('base placement distance', function() R.updatePlacement(context, models) end) end
        -- Plan every radius before mutating any, so enumeration order never
        -- gives one guild priority or makes the result oscillate across ticks.
        -- Only an authority writes a radius; a client has nothing to plan.
        local anyAuthority = false
        for _,model in ipairs(models) do
            if E.valid(model) and model:IsAvailable() and not model.bTemporary and R.isAuthority(model) then
                anyAuthority = true
                break
            end
        end
        local planned = anyAuthority and R.targets(models) or nil
        if E.preview and E.valid(context) and R.isAuthority(context) then
            E.guard('preview values',function()
                previewValues={};maximumValues={}
                -- Maximum proximity budgets are independent of levels; calculate
                -- once for all bases instead of an O(n^3) per-base prediction pass.
                local limits=R.targets(models,nil,nil,true)
                for _,model in ipairs(models) do
                    if E.valid(model) and model:IsAvailable() and not model.bTemporary and R.isAuthority(model)
                            and not E.config.resetToVanilla then
                        local id=guid(model:GetId())
                        local baseline=R.baseline(model)
                        local future=E.range.radius(baseline,math.min(model:GetLevel()+1,R.maxLevel()),R.policy(model))
                        previewValues[id]=math.min(limits[id],future)/baseline*100
                        maximumValues[id]=limits[id]/baseline*100
                    end
                end
            end)
        end
        -- Shrink first, then expand; native containment must never see an
        -- expansion against a neighbour that still has its previous radius.
        local ordered, changed = {}, {}
        for _,model in ipairs(models) do
            if E.valid(model) and model:IsAvailable() and not model.bTemporary then ordered[#ordered+1]=model end
        end
        if planned then
            local keyed = {}
            for i,model in ipairs(ordered) do
                local target=planned[guid(model:GetId())]
                if E.shapes and E.shapes.hasCustom() then target=E.shapes.nativeRadius(model,target) end
                keyed[i] = {model=model, delta=target - model:GetRange()}
            end
            table.sort(keyed,function(a,b) return a.delta < b.delta end)
            for i,entry in ipairs(keyed) do ordered[i] = entry.model end
        end
        for _, model in ipairs(ordered) do
            E.guard('base sync', function()
                if not E.valid(model) or not model:IsAvailable() then return end
                local id = guid(model:GetId())
                byId[id] = model
                live[id] = true
                if not seen[id] then
                    seen[id] = true
                    E.log(string.format('base ready: role=%s level=%d radius=%.2f cm',
                        R.isAuthority(model) and 'authority' or 'client', model:GetLevel(), model:GetRange()))
                end
                R.apply(model, planned, changed)
            end)
        end
        for _,change in ipairs(changed) do
            E.guard('building membership refresh',function()
                reassociate(change.model,change.previous,change.target)
            end)
        end
        for id in pairs(seen) do if not live[id] then seen[id] = nil end end
        local boxes = all('BP_BuildObject_PalBoxV2_C')
        if next(byId) then
            for _, actor in ipairs(boxes) do
                E.guard('boundary sync', function() R.updateRing(actor, byId) end)
            end
        end
        E.guard('placement boundary', function() R.updatePlacing(boxes, byId, context) end)
        if E.boundary then E.boundary.endRefresh() end
        if E.preview then E.guard('preview cleanup',E.preview.finish) end
    end
    -- True once a base of this world has been reported ready (the 'base ready' line), until none is left.
    function R.ready() return next(seen) ~= nil end
    function R.refresh()
        if memo then return refresh() end
        memo = {}
        local ok, err = pcall(refresh)
        memo = nil
        if not ok then error(err, 0) end
    end
    return R
end
