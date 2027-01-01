-- Smart chests, the game's side (src/smart_chests.lua) on a fake engine: the host learns what base chests hold, forgets
-- on a player's hand removal and a filter change, sends a quick-stacked stack home; the player's game sends the other
-- slots in a second request. Run: lua tests/test_smart_chests.lua ./
local root = arg[1] or './'

-- A file system in memory
local files = {}
local fs = {open = function(path, mode)
    if mode == 'r' then
        if not files[path] then return nil end
        local text = files[path]
        return {lines = function() return text:gmatch('([^\n]*)\n') end, close = function() return true end}
    end
    local buffer = {}
    return {write = function(_, s) buffer[#buffer + 1] = s; return true end, close = function() files[path] = table.concat(buffer); return true end}
end, rename = function(a, b) if not files[a] then return false end files[b], files[a] = files[a], nil; return true end,
    remove = function(p) files[p] = nil; return true end}

-- A fake engine --------------------------------------------------------------------------------------------------------
_G.FName = function(s) return s end
local function g(a, d) return {A = a, B = 0, C = 0, D = d or 0} end
local function arr(list)
    return {ForEach = function(_, fn) for i, v in ipairs(list) do fn(i, {get = function() return v end}) end end, list = list}
end
local MAX = {PalSphere = 20, Coal = 9999, Wood = 9999, Stone = 9999, Sulfur = 9999, Fiber = 9999, PalEgg = 1, Sword = 1}
-- Values as the game gives them: a struct a function returns holds plain Lua tables whose elements are wrapped values
-- (userdata: get() is the value), and an FName is userdata with ToString. Real userdata, so type() says so.
local function userdata(methods) local u = io.tmpfile(); debug.setmetatable(u, {__index = methods}); return u end
local function fname(s) return userdata({ToString = function() return s end}) end
local function wrapped(v) return userdata({get = function() return v end}) end
local function names(list) local out = {}; for i, s in ipairs(list) do out[i] = wrapped(fname(s)) end; return out end
-- the game's item categories (GetItemFilterPreferenceIdsForStaticItems), a call counted, a read made to fail on demand
local CATS = {PalSphere = {'PalSphere'}, Coal = {'Ore'}, Wood = {'Wood'}, Stone = {'Stone'}, Sulfur = {'Ore'}, Fiber = {'MaterialOther'},
    PalEgg = {'Palegg'}, Sword = {'Weapon'}}
local catCalls, catFail = {}, {}
local itemUtility = {GetItemFilterPreferenceIdsForStaticItems = function(_, context, wanted)
    assert(context ~= nil and #wanted == 1, 'one item a call, with a world context')
    local item = wanted[1]
    catCalls[item] = (catCalls[item] or 0) + 1
    if catFail[item] == 'error' then error('not read') end
    if catFail[item] == 'empty' then return {} end
    return names(CATS[item])
end}
local function slot(item, count, extra)
    local s = {ItemId = {StaticId = item or 'None', DynamicId = {LocalIdInCreatedWorld = g(extra and extra.dynamic or 0)}},
        StackCount = count or 0, CorruptionProgressValue = extra and extra.rot or 0}
    function s:IsValid() return true end
    s.notices = 0
    function s:OnRep_ItemId() self.notices = self.notices + 1 end
    function s:OnRep_StackCount() self.notices = self.notices + 1 end
    function s:OnRep_CorruptionProgressValue() self.notices = self.notices + 1 end
    function s:IsEmpty() return self.ItemId.StaticId == 'None' or self.StackCount <= 0 end
    function s:GetStackCount() return self.StackCount end
    function s:GetItemId()
        local me = self
        return {StaticId = {ToString = function() return me.ItemId.StaticId end}, DynamicId = me.ItemId.DynamicId}
    end
    function s:TryGetStaticItemData(out)
        out.OutStaticItemData = {MaxStackCount = MAX[self.ItemId.StaticId], IsValid = function() return true end}
        return true
    end
    return s
end
local updates = {}
local function container(id, slots, filter)
    local c = {id = g(id), slots = slots, filter = filter or {mode = 0, off = {}, by = {}}}
    function c:IsValid() return true end
    function c:Num() return #self.slots end
    function c:Get(i) return self.slots[i + 1] end
    function c:GetId() return {ID = self.id} end
    function c:GetFilterSettings()
        local f, fail = self.filter, self.filterFail
        if fail == 'all' then return nil end
        return {ActiveMode = fail ~= 'mode' and f.mode or nil,
            -- a struct a function returns comes as Lua tables, its lists too (no ForEach), as the game gives it
            CategoryFilterPreference = {FilterOffList = fail ~= 'off' and names(f.off) or nil},
            IndividualAllowedItemStaticIds = fail ~= 'by' and names(f.by) or nil}
    end
    function c:GetItemStackCount(name)
        local n = 0
        for _, s in ipairs(self.slots) do if not s:IsEmpty() and s.ItemId.StaticId == name then n = n + s.StackCount end end
        return n
    end
    function c:OnUpdateSlotContent(s) updates[#updates + 1] = {container = self, slot = s} end
    return c
end
local BASE, OTHER_BASE, GUILD = g(1), g(2), g(7)
local function chest(id, base, slots, t)
    local c = container(id, slots)
    local m = {container = c, PrivateLockPlayerUId = (t and t.lock) or g(0), lockState = 1}
    function m:IsValid() return true end
    -- every chest has a password lock module: LockState 1 unlocked, 0 locked
    function m:GetPasswordLockModule()
        local me = self
        return setmetatable({IsValid = function() return true end}, {__index = function(_, k) if k == 'LockState' then return me.lockState end end})
    end
    function m:GetBaseCampIdBelongTo() return base end
    function m:GetItemContainerModule() return {GetContainer = function() return c end} end
    -- every chest has guild roles; the game allows roles 1 to 3 by default
    local roles = (t and t.roles) or {[1] = true, [2] = true, [3] = true}
    function m:GetGuildSecurityModule()
        return {IsValid = function() return true end, IsRoleAllowed = function(_, r) return roles[r] == true end}
    end
    return m
end
local coalChest = chest(101, BASE, {slot('Coal', 10), slot()})
local sphereChest = chest(102, BASE, {slot('PalSphere', 5)})          -- one slot: room for a stack of 20
local lockedChest = chest(103, BASE, {slot('Wood', 3), slot()}, {lock = g(0, 99)})
local sulfurChest = chest(104, BASE, {slot('Sulfur', 2), slot()})
local staffChest = chest(105, BASE, {slot('Stone', 1), slot()}, {roles = {[1] = true}})   -- the guild's master only
local theirChest = chest(201, OTHER_BASE, {slot('PalSphere', 1), slot()})
local chests = {coalChest, sphereChest, lockedChest, sulfurChest, staffChest, theirChest}
local function baseModel(id, guild, x)
    return {IsValid = function() return true end, GetId = function() return id end, GetGroupIdBelongTo = function() return guild end,
        GetTransform = function() return {Translation = {X = x, Y = 0, Z = 0}} end, AreaRange = 4000}
end
local bases = {baseModel(BASE, GUILD, 0), baseModel(OTHER_BASE, g(8), 100000)}

-- The player: main inventory 900; slot 0 Pal Spheres going bad, Wood, an egg, Stone, a sword
local main = container(900, {slot('PalSphere', 30, {rot = 0.3}), slot('Wood', 7), slot('PalEgg', 1), slot('Stone', 4), slot('Sword', 1, {dynamic = 5})})
local inv = {IsValid = function() return true end}
function inv:TryGetContainerFromInventoryType(kind, out) if kind ~= 0 then return false end; out.OutContainer = main; return true end
local pc = {IsValid = function() return true end,
    PlayerState = {IsValid = function() return true end, PlayerUId = g(0, 1),
        GuildBelongTo = {GetId = function() return GUILD end, GetPlayerRole = function(_, uid) return uid.D == 1 and 3 or nil end},
        GetInventoryData = function() return inv end}}
local at = {X = 1000, Y = 2000, Z = 0}  -- the player stands in their base
pc.Pawn = {IsValid = function() return true end, K2_GetActorLocation = function() return at end}
local ME = g(55)  -- the player's own character
pc.PlayerState.IndividualHandleId = {PlayerUId = g(0, 1), InstanceId = ME}
local transmitter = {IsValid = function() return true end, GetOwner = function() return pc end}
local component = {GetOwner = function() return transmitter end}

local isServer, requests, excluded = true, {}, {}
local listings = 0
local S
local utility = {IsServer = function() return isServer end, GetLocalPlayerController = function() return pc end}
local baseUtility = {RequestMoveInventoryItemToBaseCamp = function(_, who, base, slots, quick)
    requests[#requests + 1] = {who = who, base = base, slots = slots, quick = quick}
    S.afterGameRequest(who, base, arr(slots), quick) -- the hook sees our own call too: it must not answer it
end}
pc.PlayerState.LocalRecordData = {}
setmetatable(pc.PlayerState.LocalRecordData, {__index = function(_, k)
    if k == 'Local_ItemQuickMoveExceptionIDList' then return arr(excluded) end
end})
local later = {}  -- the game thread's next tick
_G.ExecuteInGameThreadWithDelay = function(_, fn) later[#later + 1] = fn end
local function nextTick() local now = later; later = {}; for _, fn in ipairs(now) do fn() end end
local logs = {}
local E = {root = root, fs = fs, config = {}, log = function(m) logs[#logs + 1] = m end}
E.valid = function(o) return o ~= nil and type(o) == 'table' and o.IsValid ~= nil and o:IsValid() end
E.util = dofile(root .. 'src/util.lua')(E)
E.objects = {all = function(name)
    if name == 'PalMapObjectItemChestModel' then listings = listings + 1; return chests end
    if name == 'PalPlayerState' then return {pc.PlayerState} end
    assert(name == 'PalBaseCampModel', name); return bases
end, find = function(path)
    if path:find('PalBaseCampUtility', 1, true) then return baseUtility end
    if path:find('PalItemUtility', 1, true) then return itemUtility end
    return utility
end}
S = dofile(root .. 'src/smart_chests.lua')(E)
local M = S.memory
local function said(text) for _, m in ipairs(logs) do if m:find(text, 1, true) then return true end end end

-- 1. The host learns what base chests hold -------------------------------------------------------------------------------
isServer = false; S.tick()
assert(M.count() == 0, 'a guest\'s game reads nothing')
local before = listings
S.tick(); S.tick()
assert(listings == before, 'a guest decided once a world: no chest listed again')
S.forget() -- a new world: decided again
isServer = true; S.SAVE_S = 0; S.tick()
assert(said('Smart chests: 0 chests remembered'), 'the file read once')
assert(M.remembers('102:0:0:0', 'PalSphere') and M.remembers('101:0:0:0', 'Coal'), 'what the chests hold')
assert(files[root .. 'chest-memory.txt']:find('chest 102:0:0:0 1:0:0:0 PalSphere', 1, true), files[root .. 'chest-memory.txt'])
sphereChest.container.slots[1] = slot()    -- used up by a build
S.tick()
assert(M.remembers('102:0:0:0', 'PalSphere'), 'used up: still remembered')
print('PASS: the host reads its base chests and keeps what they held in chest-memory.txt; used up is remembered; a guest reads nothing')

-- 2. Hand removal -------------------------------------------------------------------------------------------------------
local function move(player, item, chestId, instance, to)
    return arr({{ExecutorIndividualId = {PlayerUId = player, InstanceId = instance or g(0)}, ToContainerId = {ID = to or g(900)}, ItemIds = arr({{StaticId = {ToString = function() return item end}}}),
        FromSlotIds = arr({{ContainerId = {ID = g(chestId)}, SlotIndex = 0}})}})
end
coalChest.container.slots[1].StackCount = 4
S.onMove(move(g(0, 1), 'Coal', 101, ME))
assert(M.remembers('101:0:0:0', 'Coal'), 'some taken out, some left: remembered')
coalChest.container.slots[1] = slot()
S.onMove(move(g(0), 'Coal', 101))
assert(M.remembers('101:0:0:0', 'Coal'), 'the base took the last: remembered')
S.onMove(move(g(0, 1), 'Coal', 101, g(66)))
assert(M.remembers('101:0:0:0', 'Coal'), 'the player\'s own Pal took the last (their id, its instance): remembered')
S.onMove(move(g(0, 1), 'Coal', 101, ME, g(777)))
assert(M.remembers('101:0:0:0', 'Coal'), 'the player\'s own move into a workbench (used up): remembered')
S.onMove(move(g(0, 1), 'Coal', 101, ME))
assert(not M.remembers('101:0:0:0', 'Coal') and said('Coal taken out of a chest by hand'), 'a player took the last: forgotten')
coalChest.container.slots[1] = slot('Coal', 2); S.tick()
assert(M.remembers('101:0:0:0', 'Coal'), 'put back: learnt again')
coalChest.container.slots[1] = slot()
S.onMove(move(g(0, 1), 'Coal', 101, ME, g(102)))
assert(not M.remembers('101:0:0:0', 'Coal'), 'the player moved the last into another base chest: forgotten')
print('PASS: a player taking the last of an item out by hand makes the chest forget it; their Pal, the base, or some left, does not')

-- 3. The quick stack sends a stack home ------------------------------------------------------------------------------------
local everything = arr({})
for i = 0, 4 do everything.list[#everything.list + 1] = {ContainerId = {ID = g(900)}, SlotIndex = i} end
-- another guild's base: nothing
S.onQuickStack(component, everything, OTHER_BASE)
assert(main.slots[1].StackCount == 30 and #updates == 0, 'not this player\'s base')
-- a filter changed in the game on the Sulfur chest, now empty: forgotten at the next read
sulfurChest.container.slots[1] = slot(); S.tick()
sulfurChest.container.filter = {mode = 1, off = {}, by = {'Coal'}}
main.slots[4] = slot('Sulfur', 4)
S.onQuickStack(component, everything, BASE)
assert(not M.remembers('104:0:0:0', 'Sulfur') and main.slots[4].StackCount == 4, 'filter changed: forgotten, left with the player')
-- the spheres: 20 fit in their chest's one slot, 10 stay; their rot comes along
local sphere = sphereChest.container.slots[1]
assert(sphere.ItemId.StaticId == 'PalSphere' and sphere.StackCount == 20 and sphere.CorruptionProgressValue == 0.3, 'sent home')
assert(main.slots[1].StackCount == 10 and main.slots[1].ItemId.StaticId == 'PalSphere', 'the rest stays')
assert(#updates == 2 and updates[1].container == sphereChest.container and updates[2].container == main, 'both containers told')
assert(sphere.notices == 3 and main.slots[1].notices == 3, 'both slots told, so an open screen redraws them')
assert(said('sent home PalSphere x20'))
-- the Wood's only home is locked by another player; the egg and the sword are no stacks
assert(main.slots[2].StackCount == 7 and main.slots[3].StackCount == 1 and main.slots[5].StackCount == 1, 'left with the player')
-- Stone's home lets the guild's master in only: a member keeps it; the master sends it
main.slots[4] = slot('Stone', 4)
S.onQuickStack(component, everything, BASE)
assert(main.slots[4].StackCount == 4 and staffChest.container.slots[1].StackCount == 1, 'closed to a member')
local role = pc.PlayerState.GuildBelongTo.GetPlayerRole
pc.PlayerState.GuildBelongTo.GetPlayerRole = function() return 1 end
S.onQuickStack(component, everything, BASE)
assert(main.slots[4]:IsEmpty() and staffChest.container.slots[1].StackCount == 5, 'open to the master')
pc.PlayerState.GuildBelongTo.GetPlayerRole = role
updates = {}
-- room again: the rest goes, and the player's slot is emptied
sphere.StackCount = 5
S.onQuickStack(component, everything, BASE)
assert(sphere.StackCount == 15 and main.slots[1]:IsEmpty() and main.slots[1].StackCount == 0, 'all of it sent: the slot is empty')
-- switched off: nothing
E.config.chestMemory = false
main.slots[1] = slot('PalSphere', 3)
S.onQuickStack(component, everything, BASE)
assert(main.slots[1].StackCount == 3, 'off: the game alone')
E.config.chestMemory = nil
print('PASS: a quick-stacked stack goes to the chest that remembers it, as much as fits, its rot kept; never another guild\'s base, a locked chest, one closed to the player\'s guild role, an egg or a weapon')

-- 3b. What a chest does not let a stack into, and a write that fails -------------------------------------------------------
local only0 = arr({{ContainerId = {ID = g(900)}, SlotIndex = 0}})
local SPHERE = '102:0:0:0'
local function reset(count) sphereChest.container.slots = {slot('PalSphere', 5)}; main.slots[1] = slot('PalSphere', count or 8) end
local function untouched(what) assert(main.slots[1].StackCount == 8 and sphereChest.container.slots[1].StackCount == 5, what) end
-- a password lock: locked (0) or not read, the chest is left to the game; unlocked (1), it is filled
reset(); sphereChest.lockState = 0
S.onQuickStack(component, only0, BASE); untouched('a password locked chest is not filled')
sphereChest.lockState = nil
S.onQuickStack(component, only0, BASE); untouched('a lock state not read leaves the chest alone')
sphereChest.lockState = 1
S.onQuickStack(component, only0, BASE)
assert(main.slots[1]:IsEmpty() and sphereChest.container.slots[1].StackCount == 13, 'unlocked: filled')
-- the guild security module not read: refused, since every chest has one
reset()
local guardOf = sphereChest.GetGuildSecurityModule
sphereChest.GetGuildSecurityModule = function() return nil end
S.onQuickStack(component, only0, BASE); untouched('no security module read: refused')
sphereChest.GetGuildSecurityModule = guardOf
-- the chest's filter is followed exactly; back() puts the chest at mode 0 with nothing shut out and holding spheres, read
local function setFilter(f) sphereChest.container.filter = f end
local function back()
    sphereChest.container.filterFail = nil; setFilter({mode = 0, off = {}, by = {}}); reset(); S.tick()
    assert(M.remembers(SPHERE, 'PalSphere'), 'remembered again')
end
local function sent(what) assert(main.slots[1]:IsEmpty() and sphereChest.container.slots[1].StackCount == 13, what) end
-- mode 0: a category shut out that is not the item's counts for nothing, and so does the individual list
back(); setFilter({mode = 0, off = {'Ore', 'Weapon'}, by = {'Coal'}})
S.onQuickStack(component, only0, BASE); sent('mode 0: only the item\'s own categories matter')
-- mode 0: one of the item's categories shut out: left to the game, forgotten though the chest holds it, never learned back
back(); setFilter({mode = 0, off = {'PalSphere'}, by = {'PalSphere'}})
S.onQuickStack(component, only0, BASE); untouched('a category shut out: left to the game')
assert(not M.remembers(SPHERE, 'PalSphere'), 'a held item the new filter shuts out is forgotten')
S.tick(); S.tick()
assert(not M.remembers(SPHERE, 'PalSphere'), 'a held item the filter shuts out is not learned')
-- mode 1: the item named lets in (the category list means nothing); one not named is shut out and forgotten
back(); setFilter({mode = 1, off = {'PalSphere'}, by = {'PalSphere'}})
S.onQuickStack(component, only0, BASE); sent('mode 1: the item is in the list')
assert(M.remembers(SPHERE, 'PalSphere'), 'a filter that lets it in keeps it')
back(); setFilter({mode = 1, off = {}, by = {'Coal'}})
S.onQuickStack(component, only0, BASE); untouched('mode 1: the item is not in the list')
assert(not M.remembers(SPHERE, 'PalSphere'), 'forgotten')
-- any other mode lets nothing in, and is no proof the item is shut out: the memory stays
back(); setFilter({mode = 2, off = {}, by = {'PalSphere'}})
S.onQuickStack(component, only0, BASE); untouched('another mode: left to the game')
assert(M.remembers(SPHERE, 'PalSphere'), 'another mode: kept')
assert(said('PalSphere has a filter that does not let it in'), 'the reason said')
-- a filter loosened keeps what was used up, and the chest takes the stack home
back(); sphereChest.container.slots = {slot()}
setFilter({mode = 1, off = {}, by = {'PalSphere'}}); S.tick()
setFilter({mode = 0, off = {}, by = {}}); S.tick()
assert(M.remembers(SPHERE, 'PalSphere'), 'loosened: kept')
S.onQuickStack(component, only0, BASE)
assert(main.slots[1]:IsEmpty() and sphereChest.container.slots[1].StackCount == 8, 'and it takes the stack home')
-- a filter tightened forgets what was used up too (held or not)
sphereChest.container.slots = {slot()}
setFilter({mode = 1, off = {}, by = {'Coal'}}); S.tick()
assert(not M.remembers(SPHERE, 'PalSphere'), 'tightened: forgotten, held or not')
-- a filter read that fails in any part is no change, and lets nothing in; read again, it counts
back(); sphereChest.container.slots = {slot()}
setFilter({mode = 1, off = {}, by = {'PalSphere'}}); S.tick()
for _, fail in ipairs({'by', 'off', 'mode', 'all'}) do
    sphereChest.container.filterFail = fail
    setFilter({mode = 1, off = {}, by = {'Coal'}})      -- the game changed it, the read fails
    S.onQuickStack(component, only0, BASE)
    assert(M.remembers(SPHERE, 'PalSphere') and main.slots[1].StackCount == 8 and sphereChest.container.slots[1]:IsEmpty(),
        'a filter not read (' .. fail .. '): no change, nothing let in')
    setFilter({mode = 1, off = {}, by = {'PalSphere'}})
end
sphereChest.container.filterFail = nil
S.onQuickStack(component, only0, BASE)                   -- the filter back as it was noted: no change, lets it in
assert(M.remembers(SPHERE, 'PalSphere') and main.slots[1]:IsEmpty() and sphereChest.container.slots[1].StackCount == 8, 'read again')
-- the player must be at the base the client names
reset(); at = {X = 50000, Y = 0, Z = 0}
S.onQuickStack(component, only0, BASE); untouched('a player far from the base: refused')
assert(said('the player is not at the base'), 'said')
do
    local square = dofile(root .. 'src/footprint.lua').new('square', 4000, 'inside')
    E.shapes = {hasCustom = function() return true end, visible = function(b)
        assert(b == bases[1])
        return square
    end}
    at = {X = 3400, Y = 0, Z = 0}
    S.onQuickStack(component, only0, BASE); untouched('inside circle, outside square')
    at = {X = 2400, Y = 2400, Z = 0}
    S.onQuickStack(component, only0, BASE); sent('inside square')
    E.shapes = nil
end
at = {X = 1000, Y = 2000, Z = 0}
-- only the chests that remember the item are planned: a chest that does not remember it is read once, not planned
local reads = 0
local num = coalChest.container.Num
coalChest.container.Num = function(self) reads = reads + 1; return num(self) end
reset()
S.onQuickStack(component, only0, BASE)
coalChest.container.Num = num
assert(reads == 1 and main.slots[1]:IsEmpty(), 'a chest that does not remember the item: read, never planned (' .. reads .. ')')
-- a write that fails: the chest is filled first and the player debited only by what it took
local function trapped(item, count)
    local t = slot(item, count)
    local real = t.StackCount
    t.StackCount = nil
    return setmetatable(t, {__index = function(_, k) if k == 'StackCount' then return real end end,
        __newindex = function(self, k, v) if k == 'StackCount' then error('boom') end rawset(self, k, v) end})
end
sphereChest.container.slots = {trapped('PalSphere', 5)}; main.slots[1] = slot('PalSphere', 8)
S.onQuickStack(component, only0, BASE)
assert(main.slots[1].StackCount == 8 and said('only partly sent home'), 'the chest took nothing: the player keeps the stack')
sphereChest.container.slots = {slot('PalSphere', 15), trapped()}; main.slots[1] = slot('PalSphere', 30)
S.onQuickStack(component, only0, BASE)
assert(sphereChest.container.slots[1].StackCount == 20 and main.slots[1].StackCount == 25,
    'the second fill failed: the player is debited only the 5 the chest took: ' .. main.slots[1].StackCount)
reset(3)
print('PASS: a password locked chest, one whose security module is not read, a filter that does not let the item in (category, individual, other mode, not read), and a player away from the base are left to the game; a filter follows exactly, loosened keeps, tightened forgets, not read is no change; only chests that remember an item are planned; a failed write never loses the stack')

-- 3c. Learning follows the filter; each item's categories are read once ----------------------------------------------------
-- a chest holding Stone (lets in) and Coal (category Ore, shut out): only Stone is learned
local mixChest = chest(107, BASE, {slot('Stone', 2), slot('Coal', 4)})
mixChest.container.filter = {mode = 0, off = {'Ore'}, by = {}}
table.insert(chests, mixChest); S.tick()
local MIX = '107:0:0:0'
assert(M.remembers(MIX, 'Stone') and not M.remembers(MIX, 'Coal'), 'a held item the filter shuts out is not learned')
-- the filter changes: Stone, held, is shut out and forgotten; Coal is let in and learned
mixChest.container.filter = {mode = 0, off = {'Stone'}, by = {}}; S.tick()
assert(not M.remembers(MIX, 'Stone') and M.remembers(MIX, 'Coal'), 'a changed filter forgets the held item it shuts out')
-- a held item whose categories are not read is not learned, and the read is asked again next time (never kept)
local FIBER = '106:0:0:0'
local fiberChest = chest(106, BASE, {slot('Fiber', 3), slot()})
table.insert(chests, fiberChest)
catFail.Fiber = 'empty'; S.tick()
assert(not M.remembers(FIBER, 'Fiber') and catCalls.Fiber == 1, 'empty categories: not learned')
catFail.Fiber = 'error'; S.tick()
assert(not M.remembers(FIBER, 'Fiber') and catCalls.Fiber == 2, 'a failed read: not learned, asked again (' .. tostring(catCalls.Fiber) .. ')')
catFail.Fiber = nil; S.tick()
assert(M.remembers(FIBER, 'Fiber') and catCalls.Fiber == 3, 'read at last: learned')
-- kept for the session: no more game calls however often it is read, or sent
S.tick(); S.tick()
main.slots[1] = slot('Fiber', 8)
S.onQuickStack(component, only0, BASE)
assert(catCalls.Fiber == 3 and main.slots[1]:IsEmpty() and fiberChest.container.slots[1].StackCount == 11,
    'categories read once an item: ' .. tostring(catCalls.Fiber))
assert(catCalls.PalSphere == 1 and catCalls.Coal == 1 and catCalls.Stone == 1, 'one call an item for the whole session')
table.remove(chests); table.remove(chests)
reset(3)
print('PASS: a chest learns only what its filter lets in; a changed filter forgets the held items it shuts out; an item\'s categories are read once for the session, a failed or empty read asked again')

-- 4. The player's second request ------------------------------------------------------------------------------------------
excluded = {'Wood'}
local game = arr({{ContainerId = {ID = g(900)}, SlotIndex = 3}})     -- the game sent the Stone
S.afterGameRequest(pc, BASE, game, false)
assert(#requests == 0, 'not a quick stack: nothing')
S.afterGameRequest(pc, BASE, game, true)
nextTick()
assert(#requests == 1, 'one second request, not answered by itself: ' .. #requests)
local got = {}
for _, v in ipairs(requests[1].slots) do got[#got + 1] = v.SlotIndex end
assert(table.concat(got, ',') == '0,2,4', 'every other slot but the excluded Wood: ' .. table.concat(got, ','))
assert(requests[1].quick == true and requests[1].base.A == 1, 'a quick stack to the same base')
E.config.chestMemory = false
S.afterGameRequest(pc, BASE, game, true)
nextTick()
assert(#requests == 1, 'off: no second request')
print('PASS: after the game\'s quick stack, the player\'s other slots but the excluded ones go in one second request')

-- 4b. Stow (pop-up off) or Yes, with nothing a nearby chest holds: the game sends nothing, GG asks itself ----------------
E.config.chestMemory = nil
local screen = {GetOwningPlayer = function() return pc end}
local function slotsOf(r) local t = {}; for _, v in ipairs(r.slots) do t[#t + 1] = v.SlotIndex end; return table.concat(t, ',') end
requests = {}
S.stowSeen(screen); S.stowSeen(screen) -- both hook callbacks: one check
nextTick(); nextTick()
assert(#requests == 1 and slotsOf(requests[1]) == '0,2,4' and requests[1].base.A == 1 and requests[1].quick == true,
    'every slot but the excluded Wood, to the base the player stands in')
-- the game asked in the same tick (items a nearby chest holds): its request and the second one only
requests = {}
S.stowSeen(screen)                        -- a callback before the game's own code
S.afterGameRequest(pc, BASE, game, true)  -- the game asks
S.stowSeen(screen)                        -- the callback after
nextTick(); nextTick()
assert(#requests == 1, 'one Stow, one second request: ' .. #requests)
-- outside the base's radius: nothing
requests = {}
at = {X = 5000, Y = 0, Z = 0}
S.afterStow(screen)
nextTick()
assert(#requests == 0, 'outside every base: nothing')
at = {X = 1000, Y = 2000, Z = 0}
E.config.chestMemory = false
S.afterStow(screen)
nextTick()
assert(#requests == 0, 'off: nothing')
print('PASS: Stow or Yes with nothing the game would stow: GG asks with every slot but the excluded, once, in a base only')

-- 5. A chest gone, a world left ------------------------------------------------------------------------------------------
E.config.chestMemory = nil
table.remove(chests, 1) -- the Coal chest destroyed (it remembers nothing now anyway); the sphere chest stays
S.forget()
for _ = 1, M.GONE_SCANS + 1 do S.tick() end
assert(M.remembers('102:0:0:0', 'PalSphere'), 'kept')
print('PASS: a world left writes the memory and starts over')

-- 6. Saved soon after a change, the periodic save a backstop ---------------------------------------------------------------
local clock = os.time() + 1000
local realTime = os.time
os.time = function() return clock end
S.SAVE_S, S.SAVE_SOON_S = 30, 5
local function saved(text) return (files[root .. 'chest-memory.txt'] or ''):find(text, 1, true) ~= nil end
M.learn('ZZ', {'Wood'}, 'basez'); S.tick()
assert(saved('chest ZZ basez Wood'), 'the first change after a long quiet: written at once (backstop)')
local at0 = clock
M.learn('ZZ', {'Coal'}, 'basez'); clock = at0 + 1; S.tick()
clock = at0 + 5; S.tick()
assert(not saved('Wood,Coal'), 'four seconds after the change: not yet')
clock = at0 + 6; S.tick()
assert(saved('Wood,Coal'), 'five seconds after the last change: written')
S.SAVE_SOON_S = 1000
M.learn('ZZ', {'Fiber'}, 'basez'); clock = at0 + 7; S.tick()
assert(not saved('Fiber'), 'not yet')
clock = at0 + 6 + 30; S.tick()
assert(saved('Fiber'), 'the periodic save still comes')
os.time = realTime
print('PASS: the memory file is written SAVE_SOON_S after the last change; SAVE_S stays the backstop')
