-- Smart chests, the game's side (PK, 16 Dec 2026, the rules in src/chest_memory.lua; built for 0.2.9, 18 Dec 2026:
-- "Build it for 0.2.9"). Seen in the solo test copy (17 and 18 Dec 2026, probes in Growing Grounds/.local/colorful-base-
-- 20261212/probe/runs/chest-*.lua, smart-*.lua and r-*.lua):
--  * R in the inventory screen opens the game's "Easy Bulk Storage": it stows into nearby base chests the items some chest
--    already holds, minus the player's exclusion list (kept on the player's own machine). The client calls
--    PalBaseCampUtility:RequestMoveInventoryItemToBaseCamp(context, base id, slots, true); the server gets
--    PalNetworkBaseCampComponent:RequestMoveInventoryItemToBaseCamp_ToServer(slots, base id, true) on the player's
--    transmitter. Sent every slot, the server still stows only items a nearby chest holds.
--  * No request puts a stack into a chosen chest (RequestMoveToContainer_ToServer and RequestMove_ToServer do nothing
--    there). The host writing both slots itself (ItemId.StaticId, StackCount), then OnUpdateSlotContent on both
--    containers, keeps the inventory weight, the base's count and the save right; the game's own quick stack then tops
--    the stack up like any other.
--  * Every item move is told on the server by PalEventNotify_ItemContainer:OnItemOperationMove_ServerInternal; its
--    ExecutorIndividualId is the player's own character (PlayerState.IndividualHandleId) for a move by hand; a Pal moves
--    with its owner's PlayerUId and its own InstanceId, the base itself with neither. Out by hand means into the
--    player's inventory or another base chest; anything else (a workbench, the lab, a build) uses it up.
-- The host's part (solo, co-op host, dedicated server): it reads the base chests a few a second (what they hold, their
-- filter), forgets an item a player took out by hand once the chest has none left, and after the game's quick stack
-- sends each stack it was sent to the chest that remembers it. Only stackable items without data of their own (no weapon,
-- armour or egg); never into a chest privately locked by another player, nor one whose guild roles leave this player out.
-- The player's part (any game with a player and this mod): after the game's request, the other main-inventory slots not
-- on the exclusion list go in a second request, so the host also sees what no nearby chest holds now.
-- config.lua chestMemory (Mod Settings, Chests, host row) switches both.
return function(E)
    local S = {}
    local valid, read, guid = E.valid, E.util.read, E.util.guid
    local Memory = E.chestMemory or dofile(E.root .. 'src/chest_memory.lua')(E)
    S.memory = Memory
    S.SCAN_STEP = 20  -- chests read a second; a full pass then sweeps the gone ones
    S.SAVE_S = 30     -- the memory file written at least this often when it changed (the backstop)
    S.SAVE_SOON_S = 5 -- and this long after the last change, so a stop or a quit loses little
    S.ANSWER_MS = 300 -- one quick stack a Stow: the game's request and GG's within this are one
    S.RADIUS = 3500   -- a base's radius when its AreaRange is not read (the game's own)
    local SCREEN = '/Game/Pal/Blueprint/UI/UserInterface/MainMenu/InventoryEquipment/WBP_InventoryEquipment.WBP_InventoryEquipment_C'
    local MAIN = 0    -- the player's main inventory (EPalPlayerInventoryType: 45 slots in the test copy)
    local UTILITY, BASE_UTILITY = '/Script/Pal.Default__PalUtility', '/Script/Pal.Default__PalBaseCampUtility'
    local ITEMS = '/Script/Pal.Default__PalItemUtility'
    local function on() return E.config.chestMemory ~= false end
    local function zero(g) return g == nil or (g.A == 0 and g.B == 0 and g.C == 0 and g.D == 0) end
    local function same(a, b) return a ~= nil and b ~= nil and a.A == b.A and a.B == b.B and a.C == b.C and a.D == b.D end
    local function host(context)
        return read(function() return E.objects.find(UTILITY):IsServer(context) end) == true
    end
    -- An array's elements: a game array read from a property (ForEach), or a plain Lua table when the array came inside a
    -- struct a function returned (GetFilterSettings, seen 18 Dec 2026: no ForEach on its lists, the read failed quietly).
    local function each(array, fn)
        if type(array) == 'table' and array.ForEach == nil then
            for i, v in pairs(array) do fn(v, i) end
        elseif array then
            read(function() array:ForEach(function(i, e) fn(e:get(), i) end) end)
        end
    end
    local function text(v)
        if type(v) ~= 'userdata' and type(v) ~= 'table' then return tostring(v) end
        return read(function() return v:ToString() end) or tostring(v)
    end

    -- Reading a chest ---------------------------------------------------------------------------------------------------
    local known = {}   -- chest (container) id -> its last read: {id, model, container, base, present, list}
    -- A list's elements as text, or nil when the list or any element cannot be read (a stand-in text would differ read to
    -- read, and look like a filter change).
    local function listOf(array)
        if not array then return nil end
        local out, bad, ok = {}, false, nil
        local function add(v)
            -- inside a returned struct each element is a wrapped value (RemoteUnrealParam, seen 18 Dec 2026): unwrap it
            if type(v) == 'userdata' then
                local got = read(function() return v:get() end)
                if got ~= nil then v = got end
            end
            local t = (type(v) == 'number' or type(v) == 'string') and tostring(v)
                or (type(v) == 'userdata' or type(v) == 'table') and read(function() return v:ToString() end)
            if t then out[#out + 1] = t else bad = true end
        end
        if type(array) == 'table' and array.ForEach == nil then
            ok = true
            for _, v in pairs(array) do add(v) end
        else
            ok = read(function() array:ForEach(function(_, e) add(e:get()) end); return true end)
        end
        if ok ~= true or bad then return nil end
        return out
    end
    -- The filter as text (any text that changes with it), and its rule: mode, the categories it shuts out, the items it
    -- lets in by name. Both nil when any part cannot be read: that is no change of filter, and it lets nothing in.
    local function setOf(list)
        local set = {}
        for _, v in ipairs(list) do set[v] = true end
        return set
    end
    local function filterOf(c)
        local f = read(function() return c:GetFilterSettings() end)
        if not f then return nil end
        local mode = read(function() return f.ActiveMode end)
        local off = listOf(read(function() return f.CategoryFilterPreference.FilterOffList end))
        local by = listOf(read(function() return f.IndividualAllowedItemStaticIds end))
        if type(mode) ~= 'number' or not off or not by then return nil end
        table.sort(off); table.sort(by)
        return mode .. ':' .. table.concat(off, ',') .. ':' .. table.concat(by, ','), {mode = mode, off = setOf(off), by = setOf(by)}
    end
    -- An item's categories (a set), as the game's filter names them. One game call an item for the session: the game's
    -- table does not change. A read that fails or comes back empty is not kept, so the next look asks again. A chest model
    -- serves as the world context.
    local cats = {}
    local function categoriesOf(item, context)
        if cats[item] then return cats[item] end
        local list = listOf(read(function()
            return E.objects.find(ITEMS):GetItemFilterPreferenceIdsForStaticItems(context, {FName(item)})
        end))
        if not list or #list == 0 then return nil end
        cats[item] = setOf(list)
        return cats[item]
    end
    -- Whether a chest's filter lets an item in, as the game's own quick stack decides: mode 0 lets in an item with none of
    -- its categories shut out, mode 1 one named in the list. true or false; nil when it cannot be told (a part of the
    -- filter or of the item's categories not read, or a mode this code does not know): that lets nothing in, but is no
    -- proof the item is shut out, so the memory is not wiped on it.
    local function lets(x, item)
        local rule = x.rule
        if not rule then return nil end
        if rule.mode == 1 then return rule.by[item] == true end
        if rule.mode ~= 0 then return nil end
        local kinds = categoriesOf(item, x.model)
        if not kinds then return nil end
        for kind in pairs(kinds) do
            if rule.off[kind] then return false end
        end
        return true
    end
    local function itemOf(slot)
        if not valid(slot) or read(function() return slot:IsEmpty() end) ~= false then return nil end
        return read(function() return slot:GetItemId().StaticId:ToString() end)
    end
    local function readChest(m)
        local base = read(function() return m:GetBaseCampIdBelongTo() end)
        if zero(base) then return nil end
        local c = read(function() return m:GetItemContainerModule():GetContainer() end)
        if not valid(c) then return nil end
        local cid = read(function() return c:GetId().ID end)
        if not cid then return nil end
        local present, list = {}, {}
        for i = 0, (read(function() return c:Num() end) or 0) - 1 do
            local item = itemOf(read(function() return c:Get(i) end))
            if item and not present[item] then present[item] = true; list[#list + 1] = item end
        end
        local x = {id = guid(cid), model = m, container = c, base = guid(base), present = present, list = list}
        local filter
        filter, x.rule = filterOf(c)
        known[x.id] = x
        -- only what the filter lets in is learned; a held item it shuts out is not
        local held = {}
        for _, item in ipairs(list) do
            if lets(x, item) == true then held[#held + 1] = item end
        end
        Memory.learn(x.id, held, x.base)
        if filter then Memory.filterSeen(x.id, filter, function(item) return lets(x, item) end) end
        return x
    end

    -- The host's scan: a few chests a second; a full pass sweeps the chests gone from their base ---------------------------
    local pass, loaded, lastSave = nil, false, os.time()
    local isHost = nil -- whether this world is hosted here, decided once a world (S.forget starts it over)
    local seenChanges, changedAt = 0, 0
    -- The players' own characters (PlayerState.IndividualHandleId), each with its inventory's containers: a move is by
    -- hand only when one of them made it. A Pal a player owns moves with that player's id and its own instance (seen
    -- 18 Dec 2026), so the id alone says nothing.
    local hands = {}
    local function players()
        local out = {}
        for _, st in ipairs(E.objects.all('PalPlayerState')) do
            local id = read(function() return guid(st.IndividualHandleId.InstanceId) end)
            local inv = read(function() return st:GetInventoryData() end)
            if id then
                local mine = {}
                for kind = 0, 5 do
                    local o = {}
                    read(function() return inv:TryGetContainerFromInventoryType(kind, o) end)
                    local c = o.OutContainer or o[1]
                    local cid = valid(c) and read(function() return guid(c:GetId().ID) end)
                    if cid then mine[cid] = true end
                end
                out[id] = mine
            end
        end
        return out
    end
    local screenHooked, hookScreen = false, nil
    function S.tick()
        if not on() then return end
        if not screenHooked then hookScreen() end
        if not pass then
            if isHost == false then return end -- a guest: no chest list to read, ever
            local list = E.objects.all('PalMapObjectItemChestModel')
            if #list == 0 then return end
            if isHost == nil then isHost = host(list[1]) end
            if not isHost then return end
            if not loaded then
                loaded = true
                local n = Memory.load(E.fs)
                E.log('Smart chests: ' .. n .. ' chests remembered from ' .. Memory.FILE:match('[^/\\]+$'))
            end
            pass = {list = list, at = 1, seen = {}, bases = {}}
            hands = players() -- a player who joined counts from the next pass
        end
        local stop = math.min(#pass.list, pass.at + S.SCAN_STEP - 1)
        for i = pass.at, stop do
            local m = pass.list[i]
            if valid(m) then
                local x = readChest(m)
                if x then pass.seen[x.id] = true; pass.bases[x.base] = true end
            end
        end
        pass.at = stop + 1
        if pass.at > #pass.list then
            Memory.sweep(pass.seen, pass.bases)
            for id in pairs(known) do if not pass.seen[id] then known[id] = nil end end
            pass = nil
        end
        if Memory.dirty() then
            local now = os.time()
            if Memory.changes() ~= seenChanges then seenChanges = Memory.changes(); changedAt = now end
            if now - changedAt >= S.SAVE_SOON_S or now - lastSave >= S.SAVE_S then lastSave = now; Memory.save(E.fs) end
        end
    end
    -- A world left: the file written, the chests forgotten until the next world's first pass.
    function S.forget()
        if Memory.dirty() then Memory.save(E.fs) end
        known, pass, isHost = {}, nil, nil
    end

    -- A player's hand removal: the chest forgets the item once it has none left ----------------------------------------
    function S.onMove(operations)
        if not on() then return end
        if next(hands) == nil then hands = players() end
        each(operations, function(op)
            local who = read(function() return op.ExecutorIndividualId end)
            if zero(read(function() return who.PlayerUId end)) then return end -- the base itself
            local mine = hands[read(function() return guid(who.InstanceId) end) or '']
            if not mine then return end -- a Pal: never forgotten
            -- into the player's inventory or another base chest; a workbench, the lab or a build uses it up: remembered
            local to = read(function() return guid(op.ToContainerId.ID) end) or ''
            if not (mine[to] or known[to]) then return end
            local items = {}
            each(read(function() return op.ItemIds end), function(v) items[#items + 1] = read(function() return v.StaticId:ToString() end) end)
            each(read(function() return op.FromSlotIds end), function(v, i)
                local id = read(function() return guid(v.ContainerId.ID) end)
                local x = id and known[id]
                local item = items[i] or items[1]
                if x and item and Memory.remembers(id, item) and valid(x.container)
                    and read(function() return x.container:GetItemStackCount(FName(item)) end) == 0 then
                    Memory.forget(id, item)
                    E.log('Smart chests: ' .. item .. ' taken out of a chest by hand; it forgets it')
                end
            end)
        end)
    end

    -- The host sends stacks home ------------------------------------------------------------------------------------------
    local maxOf = {} -- item -> its stack size (its static data)
    local function stackable(slot, item)
        local dynamic = read(function() return slot:GetItemId().DynamicId.LocalIdInCreatedWorld end)
        if dynamic and not zero(dynamic) then return nil end
        if not maxOf[item] then
            local out = {}
            read(function() return slot:TryGetStaticItemData(out) end)
            local d = out.OutStaticItemData or out[1]
            maxOf[item] = valid(d) and read(function() return d.MaxStackCount end) or 0
        end
        return maxOf[item] > 1 and maxOf[item] or nil
    end
    -- A chest this player may fill: not locked by another player, not password locked (every chest has the lock module;
    -- LockState 1 is unlocked, 0 locked), and its guild roles (every chest has them; the game allows roles 1 to 3 by
    -- default) let the player's role in. A lock or role not read leaves the chest alone.
    local UNLOCKED = 1
    local function open(x, player, role)
        local lock = read(function() return x.model.PrivateLockPlayerUId end)
        if lock and not zero(lock) and not same(lock, player) then return false end
        local password = read(function() return x.model:GetPasswordLockModule() end)
        if valid(password) and read(function() return password.LockState end) ~= UNLOCKED then return false end
        local guard = read(function() return x.model:GetGuildSecurityModule() end)
        if not valid(guard) then return false end
        return role ~= nil and read(function() return guard:IsRoleAllowed(role) end) == true
    end
    -- What fits of `count` items in the chest: its stacks of the item first, then empty slots.
    local function plan(c, item, count, max)
        local fills, room = {}, count
        for pass = 1, 2 do
            for i = 0, (read(function() return c:Num() end) or 0) - 1 do
                if room <= 0 then break end
                local s = read(function() return c:Get(i) end)
                local here = itemOf(s)
                if pass == 1 and here == item then
                    local n = math.min(room, max - (read(function() return s:GetStackCount() end) or max))
                    if n > 0 then fills[#fills + 1] = {slot = s, n = n}; room = room - n end
                elseif pass == 2 and here == nil and valid(s) then
                    local n = math.min(room, max)
                    fills[#fills + 1] = {slot = s, n = n, new = true}; room = room - n
                end
            end
        end
        return fills, count - room
    end
    -- The stack written into the chest and taken off the player's slot, then both containers told. The chest is filled
    -- first and the player's slot debited last, only by what the chest took: a write that fails halfway can leave the
    -- stack in both places for a moment, never lose it. Returns what the chest took, and the error that stopped it.
    local function put(c, from, fromContainer, item, fills, moved)
        local count = from:GetStackCount()
        local rot = read(function() return from.CorruptionProgressValue end) or 0
        local name = FName(item)
        local credited, filled, failure = 0, {}, nil
        for _, f in ipairs(fills) do
            local s = f.slot
            -- the count is written last: a fill counts once it is whole
            local ok, err = pcall(function()
                if f.new then
                    s.ItemId.StaticId = name; s.CorruptionProgressValue = rot; s.StackCount = f.n
                else
                    local was = s:GetStackCount()
                    if rot > (read(function() return s.CorruptionProgressValue end) or 0) then s.CorruptionProgressValue = rot end
                    s.StackCount = was + f.n
                end
            end)
            if not ok then failure = err; break end
            credited = credited + f.n; filled[#filled + 1] = f
        end
        credited = math.min(credited, moved, count)
        if credited >= count then
            from.ItemId.StaticId = FName('None'); from.StackCount = 0; from.CorruptionProgressValue = 0
        elseif credited > 0 then
            from.StackCount = count - credited
        end
        fills = filled
        -- the container's handler (weight, the base's count), then the slot's own notices: on a guest they come with the
        -- change, on the host only these redraw an open inventory or chest (the grid kept the old stack, 18 Dec 2026)
        local function told(container, s)
            read(function() container:OnUpdateSlotContent(s) end)
            read(function() s:OnRep_ItemId() end)
            read(function() s:OnRep_StackCount() end)
            read(function() s:OnRep_CorruptionProgressValue() end)
        end
        for _, f in ipairs(fills) do told(c, f.slot) end
        told(fromContainer, from)
        return credited, failure
    end
    -- The player who asked: the owner of the component's transmitter, else the controller holding that transmitter.
    local function playerOf(component)
        local transmitter = read(function() return component:GetOwner() end)
        if not valid(transmitter) then return nil end
        local pc = read(function() return transmitter:GetOwner() end)
        if valid(pc) and valid(read(function() return pc.PlayerState end)) then return pc end
        local name = read(function() return transmitter:GetFullName() end)
        for _, c in ipairs(FindAllOf('PalPlayerController') or {}) do
            if read(function() return c.Transmitter:GetFullName() end) == name then return c end
        end
    end
    -- The host checks its own footprint. Only a nil result uses the circular fallback.
    local function near(b, at)
        local l = read(function() return b:GetTransform().Translation end)
        if not l then return false end
        local dx, dy = at.X - l.X, at.Y - l.Y
        local footprint = E.shapes and E.shapes.hasCustom() and E.shapes.visible(b)
        if footprint then return footprint:contains(dx, dy) end
        local r = read(function() return b.AreaRange end)
        if type(r) ~= 'number' or r <= 0 then r = S.RADIUS end
        return dx * dx + dy * dy <= r * r
    end
    -- A quick stack left to the game alone, said once a reason.
    local told = {}
    local function why(reason)
        if not told[reason] then told[reason] = true; E.log('Smart chests: a quick stack left to the game: ' .. reason) end
    end
    function S.onQuickStack(component, slots, baseId)
        if not on() or not host(component) then return end
        local pc = playerOf(component)
        local state = valid(pc) and read(function() return pc.PlayerState end)
        local inv = valid(state) and read(function() return state:GetInventoryData() end)
        if not valid(inv) then return why('its player is not found') end
        local out = {}
        read(function() return inv:TryGetContainerFromInventoryType(MAIN, out) end)
        local main = out.OutContainer or out[1]
        if not valid(main) then return why('the player\'s inventory is not found') end
        local mainId = guid(main:GetId().ID)
        local base = guid(baseId)
        -- the player's guild owns this base
        local guild = read(function() return state.GuildBelongTo:GetId() end)
        local model
        for _, b in ipairs(E.objects.all('PalBaseCampModel')) do
            if read(function() return guid(b:GetId()) end) == base then model = b end
        end
        if not valid(model) then return why('its base is not found') end
        if not same(read(function() return model:GetGroupIdBelongTo() end), guild) then return why('the base is not the player\'s guild\'s') end
        -- the player is at the base: the client names the base, so a stale or forged id must not send stacks from afar
        local pawn = read(function() return pc.Pawn end)
        local at = valid(pawn) and read(function() return pawn:K2_GetActorLocation() end)
        if not at then return why('the player\'s position is not read') end
        if not near(model, at) then return why('the player is not at the base') end
        local player = read(function() return state.PlayerUId end)
        local role = read(function() return state.GuildBelongTo:GetPlayerRole(player) end)
        -- the base's chests as they are now
        local chests, seen = {}, 0
        for _, x in pairs(known) do
            if x.base == base and valid(x.model) then
                local now = readChest(x.model)
                if now then
                    seen = seen + 1
                    if open(now, player, role) then chests[#chests + 1] = now end
                end
            end
        end
        if seen == 0 then return why('the base has no chest read yet') end
        if #chests == 0 then return why('no chest of the base lets this player in (lock or guild role ' .. tostring(role) .. ')') end
        local sent, kinds = 0, {}
        each(slots, function(v)
            if read(function() return guid(v.ContainerId.ID) end) ~= mainId then return end
            local s = read(function() return main:Get(v.SlotIndex) end)
            local item = itemOf(s)
            local max = item and stackable(s, item)
            if not max then return end
            local count = s:GetStackCount()
            -- only the chests that remember the item are planned (reading a chest's slots is the cost); one whose filter
            -- does not let it in is left to the game's own quick stack
            local candidates, byId, shut = {}, {}, false
            for _, x in ipairs(chests) do
                if Memory.remembers(x.id, item) then
                    if lets(x, item) == true then
                        local fills, fit = plan(x.container, item, count, max)
                        byId[x.id] = {x = x, fills = fills, fit = fit}
                        candidates[#candidates + 1] = {id = x.id, holds = x.present[item] == true, room = fit > 0, accepts = true}
                    else
                        shut = true
                        candidates[#candidates + 1] = {id = x.id, accepts = false}
                    end
                end
            end
            local home = Memory.home(item, candidates)
            if not home then
                if shut then why('the chest that remembers ' .. item .. ' has a filter that does not let it in') end
                return
            end
            local h = byId[home]
            local ok, credited, err = pcall(put, h.x.container, s, main, item, h.fills, h.fit)
            if not ok then
                E.log('Smart chests: ' .. item .. ' could not be sent home: ' .. tostring(credited))
            else
                if err then E.log('Smart chests: ' .. item .. ' only partly sent home: ' .. tostring(err)) end
                if credited > 0 then
                    sent = sent + credited
                    h.x.present[item] = true
                    kinds[#kinds + 1] = item .. ' x' .. credited
                end
            end
        end)
        if sent > 0 then E.log('Smart chests: sent home ' .. table.concat(kinds, ', ')) end
    end

    -- The player's part: the other main-inventory slots after the game's request -----------------------------------------
    local ours = false     -- GG's own request is under way: the hook on the utility leaves it alone
    local answered = false -- a quick stack was asked during this tick (by the game or by GG): one per Stow
    local function mark()
        if answered then return end
        answered = true
        ExecuteInGameThreadWithDelay(S.ANSWER_MS, function() answered = false end)
    end
    -- The items the player put on the exclusion list: PlayerState.LocalRecordData, kept on their own machine.
    local function excluded(pc)
        local out = {}
        each(read(function() return pc.PlayerState.LocalRecordData.Local_ItemQuickMoveExceptionIDList end),
            function(v) out[text(v)] = true end)
        return out
    end
    local function mainOf(pc)
        local inv = valid(pc) and read(function() return pc.PlayerState:GetInventoryData() end)
        if not valid(inv) then return nil end
        local out = {}
        read(function() return inv:TryGetContainerFromInventoryType(MAIN, out) end)
        local main = out.OutContainer or out[1]
        return valid(main) and main or nil
    end
    -- Ask the host to quick stack the main inventory's slots not in `asked` and not excluded, to base `baseId`.
    local function ask(pc, main, baseId, asked)
        local id = read(function() return main:GetId().ID end)
        local skip, slots = excluded(pc), {}
        for i = 0, main:Num() - 1 do
            local item = itemOf(read(function() return main:Get(i) end))
            if item and not asked[i] and not skip[item] then
                slots[#slots + 1] = {ContainerId = {ID = {A = id.A, B = id.B, C = id.C, D = id.D}}, SlotIndex = i}
            end
        end
        if #slots == 0 then return end
        local b = {A = baseId.A, B = baseId.B, C = baseId.C, D = baseId.D}
        ExecuteInGameThreadWithDelay(0, function()
            ours = true
            local ok, err = pcall(function() E.objects.find(BASE_UTILITY):RequestMoveInventoryItemToBaseCamp(pc, b, slots, true) end)
            ours = false
            if not ok then E.log('Smart chests: the request failed: ' .. tostring(err)) end
        end)
    end
    -- After the game's own quick stack request: the other slots, so the host also sees what no nearby chest holds now.
    function S.afterGameRequest(context, baseId, slots, quick)
        if ours or not on() or quick ~= true then return end
        mark()
        local pc = read(function() return E.objects.find(UTILITY):GetLocalPlayerController(context) end)
        local main = mainOf(pc)
        if not main then return end
        local id = read(function() return main:GetId().ID end)
        local asked = {}
        each(slots, function(v) if same(read(function() return v.ContainerId.ID end), id) then asked[v.SlotIndex] = true end end)
        ask(pc, main, baseId, asked)
    end
    -- The base the player stands in: their guild's, within its radius.
    local function baseHere(pc)
        local pawn = read(function() return pc.Pawn end)
        local at = valid(pawn) and read(function() return pawn:K2_GetActorLocation() end)
        local guild = read(function() return pc.PlayerState.GuildBelongTo:GetId() end)
        if not at or not guild then return nil end
        for _, b in ipairs(E.objects.all('PalBaseCampModel')) do
            if same(read(function() return b:GetGroupIdBelongTo() end), guild) and near(b, at) then
                return read(function() return b:GetId() end)
            end
        end
    end
    -- The Stow button with the pop-up off, or the pop-up's Yes. With nothing a nearby chest holds, the game sends no
    -- request at all (seen 18 Dec 2026): then GG asks itself, with every slot.
    function S.afterStow(screen)
        if ours or not on() or answered then return end
        mark()
        local pc = read(function() return screen:GetOwningPlayer() end)
        local main = mainOf(pc)
        if not main then return why('Stow: the player\'s inventory is not found') end
        local base = baseHere(pc)
        if not base then return why('Stow outside the bases of the player\'s guild') end
        ask(pc, main, base, {})
    end
    -- A Stow or Yes seen by a hook: one check a tick later, when the game has sent its request or not. UE4SS runs a
    -- Blueprint function's first hook callback after the function (seen 18 Dec 2026), so both callbacks call this.
    local checking = false
    function S.stowSeen(screen)
        if checking or not on() then return end
        checking = true
        ExecuteInGameThreadWithDelay(0, function()
            checking = false
            local ok, err = pcall(S.afterStow, screen)
            if not ok then E.log('Smart chests: Stow: ' .. tostring(err)) end
        end)
    end

    -- Hooks, once ---------------------------------------------------------------------------------------------------------
    -- The inventory screen's Stow and Yes, once its class is loaded (a game with a player; never on a dedicated server).
    local guardOf
    hookScreen = function()
        if not guardOf or not valid(StaticFindObject(SCREEN .. ':OnConfirmQuickStack')) then return end
        screenHooked = true
        guardOf('smart chests Stow hook', function()
            local function stow(self)
                guardOf('smart chests Stow', function()
                    local screen = self:get()
                    if read(function() return screen.ShouldQuickStackDialogPop end) == false then S.stowSeen(screen) end
                end)
            end
            local function yes(self, confirm)
                guardOf('smart chests Yes', function() if confirm:get() == true then S.stowSeen(self:get()) end end)
            end
            RegisterHook(SCREEN .. ':QuickStackButtonAct', stow, stow)
            RegisterHook(SCREEN .. ':OnConfirmQuickStack', yes, yes)
            E.log('Smart chests: the inventory\'s Stow and Yes hooked')
        end)
    end
    function S.install(guard)
        guardOf = guard
        guard('smart chests quick stack hook', function()
            RegisterHook('/Script/Pal.PalNetworkBaseCampComponent:RequestMoveInventoryItemToBaseCamp_ToServer', function() end,
                function(self, slots, baseId, quick)
                    if quick:get() ~= true then return end
                    guard('smart chests send', function() S.onQuickStack(self:get(), slots:get(), baseId:get()) end)
                end)
        end)
        guard('smart chests move hook', function()
            RegisterHook('/Script/Pal.PalEventNotify_ItemContainer:OnItemOperationMove_ServerInternal', function() end,
                function(_, operations) guard('smart chests hand removal', function() S.onMove(operations:get()) end) end)
        end)
        guard('smart chests client hook', function()
            RegisterHook('/Script/Pal.PalBaseCampUtility:RequestMoveInventoryItemToBaseCamp', function() end,
                function(_, context, baseId, slots, quick)
                    guard('smart chests second request', function() S.afterGameRequest(context:get(), baseId:get(), slots:get(), quick:get()) end)
                end)
        end)
    end
    return S
end
