-- Shared, game-independent calculation. This is NOT a UE4SS entry point.
-- Runtime integration must supply the original (unmodified) radius and the
-- server-authoritative guild/base level. Never feed the modified radius back in.
local Range = {}

-- The one source of the setting maxima: clamps, sliders and the preview decoder derive from it.
Range.limits = {growthPercentPerLevel=20,maxRangeBonusPercent=300, maxChestBonusSlots=50, maxPalboxBoxes=96,
    maxTorchBonusPercent=1000, maxPalExpBonusPercent=350, maxStructureHealthBonusPercent=1000,
    startLevel=34, flag=1}
-- Any whole number of chest slots since 2026-12-10 (PK: 25 slots, one per level from level 10).
Range.chestSlotStep = 1

-- Canonical world settings in persistence/UI order. Historical migration and
-- wire constants stay separate: a new default must never rewrite old meaning.
local definitions = {
    {key='growthPercentPerLevel', default=4, min=0, limit='growthPercentPerLevel', step=1,
        format='%.6g', display='+%g%%', title='rangeGrowthTitle', tip='rangeGrowthTip'},
    {key='maxRangeBonusPercent', default=100, min=0, limit='maxRangeBonusPercent', step=1,
        format='%.6g', display='+%g%%', title='rangeCapTitle', tip='rangeCapTip'},
    {key='maxChestBonusSlots', default=25, min=0, limit='maxChestBonusSlots', stepKey='chestSlotStep',
        format='%d', displayText='chestCapValue', title='chestCapTitle', tip='chestCapTip'},
    {key='chestStartLevel', default=10, min=1, limit='startLevel', step=1,
        format='%d', display='Lv %d', title='chestStartTitle', tip='chestStartTip'},
    {key='startingPalboxBoxes', default=32, min=1, limit='maxPalboxBoxes', step=1,
        format='%d', displayText='palboxBoxesValue', title='palboxStartTitle', tip='palboxStartTip'},
    {key='maxPalboxBoxes', default=64, min=1, limit='maxPalboxBoxes', step=1,
        format='%d', displayText='palboxBoxesValue', title='palboxCapTitle', tip='palboxCapTip'},
    {key='palboxStartLevel', default=1, min=1, limit='startLevel', step=1,
        format='%d', display='Lv %d', title='palboxStartLevelTitle', tip='palboxStartLevelTip'},
    {key='maxTorchBonusPercent', default=350, min=0, limit='maxTorchBonusPercent', step=10,
        format='%d', display='+%g%%', title='torchCapTitle', tip='torchCapTip'},
    {key='torchStartLevel', default=5, min=1, limit='startLevel', step=1,
        format='%d', display='Lv %d', title='torchStartTitle', tip='torchStartTip'},
    {key='maxPalExpBonusPercent', default=150, min=0, limit='maxPalExpBonusPercent', step=5,
        format='%d', display='+%g%%', title='palExpCapTitle', tip='palExpCapTip'},
    {key='palExpStartLevel', default=10, min=1, limit='startLevel', step=1,
        format='%d', display='Lv %d', title='palExpStartTitle', tip='palExpStartTip'},
    {key='maxStructureHealthBonusPercent', default=350, min=0, limit='maxStructureHealthBonusPercent', step=10,
        format='%d', display='+%g%%', title='structureCapTitle', tip='structureCapTip'},
    {key='structureStartLevel', default=5, min=1, limit='startLevel', step=1,
        format='%d', display='Lv %d', title='structureStartTitle', tip='structureStartTip'},
    -- The two cosmetic switches of a world (PK, 2026-12-12): 0 or 1, shown as Off / On. config.lua's true / false is the value
    -- of a world that has no line of its own (a boolean there reads as 1 / 0).
    {key='baseColors', default=1, min=0, limit='flag', step=1, flag=true,
        format='%d', title='baseColorsTitle', tip='baseColorsTip'},
    -- The colour lock (PK, 2026-12-13: "have an option in the world settings to desactivated the lock, which also effectivly
    -- remove them from the research facility"): 1 = each colour is a research of the lab, 0 = every colour is free to pick and
    -- the colour researches are not in the lab.
    {key='colorResearch', default=1, min=0, limit='flag', step=1, flag=true,
        format='%d', title='colorResearchTitle', tip='colorResearchTip'},
    {key='baseGlyphs', default=1, min=0, limit='flag', step=1, flag=true,
        format='%d', title='baseGlyphsTitle', tip='baseGlyphsTip'},
}
local byKey = {}
for _, spec in ipairs(definitions) do byKey[spec.key] = spec end

-- Consumers get their own metadata; a menu cannot mutate calculation defaults.
-- Resolve the shared limits at call time, as the previous slider setup did.
function Range.settingFields()
    local fields = {}
    for i, definition in ipairs(definitions) do
        local spec = {}
        for key,value in pairs(definition) do spec[key] = value end
        spec.max = Range.limits[spec.limit]
        spec.step = spec.stepKey and Range[spec.stepKey] or spec.step
        fields[i] = spec
    end
    return fields
end

local function finite(value)
    return type(value) == "number" and value == value
        and value ~= math.huge and value ~= -math.huge
end

local function validLevel(level)
    assert(finite(level) and level >= 1 and level % 1 == 0,
        "base level must be a positive integer")
end

-- Independent growth per upgrade and maximum radius bonus. Legacy total caps
-- retain the old clamp; growth 0 disables range without erasing the chosen cap.
function Range.settings(settings)
    settings = settings or {}
    local cap = settings.maxRangeBonusPercent
    if cap == nil and finite(settings.maxRangePercent) then
        cap = math.max(100, math.min(200, settings.maxRangePercent)) - 100
    end
    if not finite(cap) then cap = byKey.maxRangeBonusPercent.default end
    local growth = settings.growthPercentPerLevel
    if not finite(growth) then growth = byKey.growthPercentPerLevel.default end
    growth = math.max(byKey.growthPercentPerLevel.min,math.min(Range.limits.growthPercentPerLevel,growth))
    local slots = settings.maxChestBonusSlots
    if not finite(slots) then slots = byKey.maxChestBonusSlots.default end
    local limits = Range.limits
    slots = math.max(byKey.maxChestBonusSlots.min, math.min(limits.maxChestBonusSlots, slots))
    slots = math.floor(slots / Range.chestSlotStep + 0.5) * Range.chestSlotStep
    -- Legacy bonus caps become total caps once; new explicit totals win.
    local maximum = settings.maxPalboxBoxes
    if maximum == nil and finite(settings.maxPalboxBonusPages) then
        maximum = 32 + math.floor(math.max(0, math.min(64, settings.maxPalboxBonusPages)) + 0.5)
    end
    if not finite(maximum) then maximum = byKey.maxPalboxBoxes.default end
    maximum = math.floor(math.max(byKey.maxPalboxBoxes.min, math.min(limits.maxPalboxBoxes, maximum)) + 0.5)
    local start = settings.startingPalboxBoxes
    if not finite(start) then start = byKey.startingPalboxBoxes.default end
    start = math.floor(math.max(byKey.startingPalboxBoxes.min, math.min(maximum, start)) + 0.5)
    -- Torch burn time: whole percent, 0 switches it off.
    local torch = settings.maxTorchBonusPercent
    if not finite(torch) then torch = byKey.maxTorchBonusPercent.default end
    torch = math.floor(math.max(byKey.maxTorchBonusPercent.min, math.min(limits.maxTorchBonusPercent, torch)) + 0.5)
    -- EXP of the Pals working at a base: whole percent, 0 switches it off.
    local exp = settings.maxPalExpBonusPercent
    if not finite(exp) then exp = byKey.maxPalExpBonusPercent.default end
    exp = math.floor(math.max(byKey.maxPalExpBonusPercent.min, math.min(limits.maxPalExpBonusPercent, exp)) + 0.5)
    -- HP of the structures of a base: whole percent, 0 switches it off.
    local structure = settings.maxStructureHealthBonusPercent
    if not finite(structure) then structure = byKey.maxStructureHealthBonusPercent.default end
    structure = math.floor(math.max(byKey.maxStructureHealthBonusPercent.min,
        math.min(limits.maxStructureHealthBonusPercent, structure)) + 0.5)
    -- A whole number from its definition's minimum to its limit; anything unreadable takes the default.
    local function whole(key)
        local spec, value = byKey[key], settings[key]
        if spec.flag then
            if value == true then value = 1 elseif value == false then value = 0 end
        end
        if not finite(value) then value = spec.default end
        return math.floor(math.max(spec.min, math.min(limits[spec.limit], value)) + 0.5)
    end
    return {growthPercentPerLevel=growth, maxRangeBonusPercent=math.max(byKey.maxRangeBonusPercent.min, math.min(limits.maxRangeBonusPercent, cap)),
        maxChestBonusSlots=slots, chestStartLevel=whole('chestStartLevel'), startingPalboxBoxes=start, maxPalboxBoxes=maximum,
        palboxStartLevel=whole('palboxStartLevel'),
        maxTorchBonusPercent=torch, torchStartLevel=whole('torchStartLevel'),
        maxPalExpBonusPercent=exp, palExpStartLevel=whole('palExpStartLevel'),
        maxStructureHealthBonusPercent=structure, structureStartLevel=whole('structureStartLevel'),
        baseColors=whole('baseColors'), colorResearch=whole('colorResearch'), baseGlyphs=whole('baseGlyphs')}
end

-- The game's level table: maxLevel is its size; 35 in Palworld 1.0.
local function tableSize(maxLevel)
    if finite(maxLevel) and maxLevel >= 2 and maxLevel % 1 == 0 then return maxLevel end
    return 35
end

function Range.percent(level, settings)
    validLevel(level)
    local policy=Range.settings(settings)
    local bonus=math.min(policy.maxRangeBonusPercent,policy.growthPercentPerLevel*(level-1))
    return 100 + math.min(policy.maxRangeBonusPercent,math.floor(bonus+0.5))
end

-- A cap that starts after a chosen base level (PK, 2026-12-10: "start at a minimum base level"):
-- nothing up to and including the start level, then an even climb to the whole cap at the last
-- level, each level rounded to the nearest whole unit. With a start of 1 level 1 gives 0 and the
-- climb covers every level (the Palbox rule of 0.2.4). A start at or past the last level gives
-- the cap at the last level only.
local function ramp(cap, level, maxLevel, start)
    validLevel(level)
    maxLevel = tableSize(maxLevel)
    assert(finite(start) and start >= 1 and start % 1 == 0, 'start level must be a positive integer')
    start = math.min(start, maxLevel - 1)
    if level <= start then return 0 end
    if level >= maxLevel then return cap end
    local span, done = maxLevel - start, level - start
    -- Integer numerators keep an exact half rounding up.
    return math.min(cap, math.floor((2 * cap * done + span) / (2 * span)))
end

-- A replicated cap is already server-authored. Do not round a legacy server's
-- 20 or 40 to our new settings grid and display slots it did not grant.
-- No start level (an older server) means level 1, the rule those servers used.
function Range.storageAtCap(level, cap, maxLevel, start)
    assert(finite(cap) and cap >= 0 and cap % 1 == 0 and cap <= Range.limits.maxChestBonusSlots,
        'invalid chest bonus cap')
    return ramp(cap, level, maxLevel, start or 1)
end

function Range.storageBonus(level, settings, maxLevel)
    local policy = Range.settings(settings)
    return Range.storageAtCap(level, policy.maxChestBonusSlots, maxLevel, policy.chestStartLevel)
end

-- Total regular Palbox boxes, including the game's original capacity: the starting boxes up to the
-- Palbox start level, then the extra boxes climb evenly to the maximum at the last level. Start 1
-- spreads them over every level. Identical start/end values give a fixed capacity at every level.
function Range.palboxTotal(level, settings, maxLevel)
    local policy = Range.settings(settings)
    return policy.startingPalboxBoxes
        + ramp(policy.maxPalboxBoxes-policy.startingPalboxBoxes, level, maxLevel, policy.palboxStartLevel)
end

-- A percent cap shared over all maxLevel levels counting from level 1: level 1
-- already gives cap/maxLevel and the last level gives the whole cap (with 70 over
-- 35 levels, +2% per level). A replicated cap is server-authored, so it is only
-- bounded, never snapped to the settings step.
local function share(level, cap, maxLevel, limit, name)
    validLevel(level)
    assert(finite(cap) and cap >= 0 and cap % 1 == 0 and cap <= limit, 'invalid '..name..' bonus cap')
    if not (finite(maxLevel) and maxLevel >= 1 and maxLevel % 1 == 0) then maxLevel = 35 end
    if level >= maxLevel then return cap end
    -- Integer numerators keep an exact half rounding up.
    return math.min(cap, math.floor((2 * cap * level + maxLevel) / (2 * maxLevel)))
end

-- A percent bonus with a start level: it climbs from the level after it (150 from level 10: +6% per
-- level, +150% at 35). Start level 1, or none (an older server's preview), is the 0.2.4 rule, +cap/35
-- from level 1: what an older config.lua or world section keeps (src/settings.lua keepOldRule).
local function started(level, cap, maxLevel, start, limit, name)
    if start == nil or start == 1 then return share(level, cap, maxLevel, limit, name) end
    assert(finite(cap) and cap >= 0 and cap % 1 == 0 and cap <= limit, 'invalid '..name..' bonus cap')
    return ramp(cap, level, maxLevel, start)
end

-- Torch burn-time bonus in percent at a base level.
function Range.torchBonus(level, cap, maxLevel, start)
    return started(level, cap, maxLevel, start, Range.limits.maxTorchBonusPercent, 'torch')
end

-- EXP bonus in percent for the Pals working at a base of this level.
function Range.palExpBonus(level, cap, maxLevel, start)
    return started(level, cap, maxLevel, start, Range.limits.maxPalExpBonusPercent, 'Pal EXP')
end

-- Extra HP in percent for the structures of a base of this level.
function Range.structureHealthBonus(level, cap, maxLevel, start)
    return started(level, cap, maxLevel, start, Range.limits.maxStructureHealthBonusPercent, 'structure health')
end

function Range.radius(originalRadius, level, settings)
    assert(finite(originalRadius) and originalRadius > 0,
        "original radius must be finite and positive")
    local result = originalRadius * (Range.percent(level, settings) / 100)
    assert(finite(result), "calculated radius overflow")
    return result
end

-- Reserve full-sized bases, including future upgrades, at placement time.
function Range.placementDistance(originalRadius, settings)
    assert(finite(originalRadius) and originalRadius > 0, 'invalid original radius')
    return originalRadius * (1 + Range.settings(settings).maxRangeBonusPercent / 100) * 2
end

-- Legacy worlds can already contain nearby bases. Share only the free space
-- between their vanilla circles, proportionally to maximum possible growth.
-- Reserve future growth too: one guild upgrading cannot shrink its neighbour.
-- Never use previous results: order/reloads cannot ratchet the radius down.
-- XY distance is intentional: vertically stacked bases must not bypass spacing.
function Range.separate(bases)
    local targets, conflicts = {}, {}
    for i, b in ipairs(bases) do
        assert(finite(b.baseline) and b.baseline > 0 and finite(b.desired)
            and b.desired >= b.baseline and finite(b.maximum) and b.maximum >= b.desired
            and finite(b.x) and finite(b.y), 'invalid base geometry')
        targets[i] = b.desired
    end
    for i = 1, #bases do
        for j = i + 1, #bases do
            local a, b = bases[i], bases[j]
            local dx, dy = a.x - b.x, a.y - b.y
            local distance = math.sqrt(dx * dx + dy * dy)
            local free = distance - a.baseline - b.baseline
            local ga, gb = a.maximum - a.baseline, b.maximum - b.baseline
            if free < 0 then
                -- Never shrink below vanilla or destroy/move somebody's base.
                targets[i], targets[j] = a.baseline, b.baseline
                conflicts[#conflicts + 1] = {i=i, j=j, distance=distance}
            elseif ga + gb > free then
                targets[i] = math.min(targets[i], a.baseline + free * ga / (ga + gb))
                targets[j] = math.min(targets[j], b.baseline + free * gb / (ga + gb))
            end
        end
    end
    return targets, conflicts
end

return Range
