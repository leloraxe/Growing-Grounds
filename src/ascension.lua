-- Endgame research. The guild's replicated lab entries are the only progress record.
-- Field has a chain. The four Labor projects are independent roots and share one work rank.
local A = {category = 6, baseCategory = 14, rows = {}, final = {}, rewards = {}, mastery = {}, fishing = 'GG_Water_DeepAngling'}
A.pages={[13]={'Exploration','Exploration'},[9]={'Hunting','Chasse'},[12]={'Fishing','Pêche'},[6]={'Ascension','Ascension'},[14]={'Ascension','Ascension'}}
A.byId={}
A.labor={rank='Handcraft1_6',level=10,height=200}
A.projects={[A.category]={},[A.baseCategory]={}}
function A.isFieldPage(page)
    return A.pages[page]~=nil and page~=A.baseCategory
end
local trees={'Handcraft','EmitFlame','Watering','Seeding','GenerateEnergy','Deforest','Mining','Cool','Medicine'}
local function add(row)
    row.page=row.page or A.category
    A.byId[row.id:lower()]=row
    A.rows[#A.rows+1] = row
    if row.stage then A.rewards[row.stage] = row end
    return row.id
end
-- Keep the original IDs. Three parallel tracks use the same work ranks
-- as the first three levels of their corresponding labor subjects.
for i,tree in ipairs(trees) do
    local tier=math.ceil(i/3)
    local job=({'Handcraft','EmitFlame','Watering'})[(i-1)%3+1]
    local rank=(job=='EmitFlame' and tier==2) and 'EmitFlame3_2' or job..({'2','2_2','1_3'})[tier]
    local title=({'Field Dressing','Heat Treatment','Cold Rinse'})[(i-1)%3+1]
    local french=({'Dépeçage','Traitement thermique','Rinçage'})[(i-1)%3+1]
    local skill=({'Handiwork','Kindling','Watering'})[(i-1)%3+1]
    local skillFr=({'Travaux manuels','Allumage de feu','Arrosage'})[(i-1)%3+1]
    local level=' '..({'I','II','III'})[tier]
    A.mastery[i] = add{
        id='GG_Mastery_'..tree, page=9, parent=A.mastery[i-3] or 'None', rank=rank,
        work=({100000,400000,1200000})[tier],
        en={title..level, skill..' Lv.'..tier..' · Gain 2% more items from defeated wild Pals. Stacks up to 18%.'},
        fr={french..level, skillFr..' Niv. '..tier..' · +2 % de butin sur les Pals sauvages vaincus. Cumulable jusqu’à 18 %.'}
    }
end
add{
    id=A.fishing, page=12, parent='None', rank='Watering1', work=600000,
    en={'Deep Angling', 'Watering Lv.1 · Adds 10 percentage points to the chance of extra fishing loot.'},
    fr={'Pêche en profondeur', 'Chaque prise gagne 10 points de chance de butin supplémentaire, jusqu’à 100 % avec l’appât.'}
}
A.treasure=add{
    id='GG_Field_Scavenger', page=13, parent='None', rank='Handcraft1', work=600000,
    en={'Scavenger','Handiwork Lv.1 · Up to +10 percentage points for optional loot in identified field chests.'},
    fr={'Chasseur de trésors','Jusqu’à +10 points de chance de butin facultatif dans les coffres de terrain identifiés.'}
}
local rewards = {
    {'Abundance', 'Abondance', 'Double the quantity of loot from wild Pal defeats, including masteries.',
        'Double le butin des Pals sauvages vaincus, maîtrises comprises.', 'Handcraft2_4'},
    {'Fortune', 'Fortune', 'Double the chance of schematic drops from wild Pal defeats.',
        'Double les chances de trouver un plan sur un Pal sauvage vaincu.', 'Handcraft1_4'},
    {'DeepWaters', 'Eaux profondes', 'Each catch draws from the fishing loot table twice.',
        'Chaque prise donne deux tirages de butin de pêche.', 'Handcraft1_5'},
    {'Prosperity', 'Prospérité', 'Halve expedition time and add 100% of base expedition rewards.',
        'Divise la durée des expéditions par deux et ajoute 100 % des récompenses de base.', A.labor.rank},
    {'Overdrive', 'Surmultiplication', 'Increase base Pal work speed by 100% of its base value.',
        'Ajoute 100 % de la vitesse de travail de base des Pals du camp.', A.labor.rank},
    {'Genesis', 'Genèse', 'Halve breeding and egg incubation times.',
        'Divise par deux la durée de reproduction et d’incubation des œufs.', A.labor.rank},
    {'Eden', 'Éden', 'Double crop growth speed before other base bonuses.',
        'Double la croissance des cultures avant les autres bonus du camp.', A.labor.rank}
}
for i,r in ipairs(rewards) do
    local page=i<=3 and A.category or A.baseCategory
    local projects=A.projects[page]
    local labor=page==A.baseCategory
    A.final[i] = add{
        id = 'GG_Ascension_'..r[1], page=page, parent=labor and 'None' or projects[#projects] or 'None',
        step=#projects+1, level=labor and A.labor.level or i+3, rank=r[5],
        work = 20000000, stage = i, en = {i==3 and 'Deep Waters' or r[1], r[3]}, fr = {r[2], r[4]}
    }
    projects[#projects+1]=A.final[i]
end
local stages = {}
for i,id in ipairs(A.final) do stages[id:lower()] = i end
function A.stage(id) return stages[id:lower()] end

-- An incomplete replication snapshot must never open Ascension. Require the actual
-- IDs read from the table, not a saved count or the current selection on the client.
function A.progress(entries, required)
    local done, listed, n = {}, {}, 0
    for _,entry in ipairs(entries) do
        local id = entry.id
        if not id or listed[id] then return nil end
        listed[id] = true
        if entry.required and entry.required>0 and entry.work and entry.work>=entry.required then
            done[id] = true
        end
    end
    for id in pairs(required) do if not listed[id] then return nil end end
    for _,row in ipairs(A.rows) do if not listed[row.id] then return nil end end
    -- The regular requirements are shared. A guild can finish any subset
    -- of the Labor page, including the prefixes stored by earlier builds.
    local unlocked=true
    for id in pairs(listed) do
        if not done[id] and not A.stage(id) then unlocked=false;break end
    end
    for _,id in ipairs(A.mastery) do if done[id] then n=n+1 end end
    local stage,labor=0,{}
    if unlocked then
        for _,id in ipairs(A.projects[A.category]) do
            if not done[id] then break end
            stage=stage+1
        end
        for _,id in ipairs(A.projects[A.baseCategory]) do labor[id]=done[id] end
    end
    return {unlocked=unlocked, stage=stage, labor=labor,
        count=n, treasure=done[A.treasure]==true, fishing=done[A.fishing]==true}
end

function A.allowed(progress, id)
    local spec=A.byId[id:lower()]
    if not spec or not spec.stage then return true end
    if not progress or not progress.unlocked then return false end
    if spec.page==A.baseCategory then return not progress.labor[spec.id] end
    return progress.stage+1==spec.step
end

-- One shared rounding draw for min and max preserves their order. Fractional
-- gains on small stacks pay out over time instead of disappearing to rounding.
function A.quantity(amount, progress, draw)
    local percent = (100+progress.count*2) * (progress.stage>=1 and 2 or 1)
    return math.min(2147483647, math.floor((amount*percent+draw)/100))
end
function A.chance(item, rate, progress)
    if progress.stage>=2 and item:lower():match('^blueprint_') and rate>0 and rate<100 then
        return math.min(100,rate*2)
    end
    return rate
end
function A.bait(percent, progress)
    if progress.stage>=3 then return 100 end
    if progress.fishing then return math.min(100,percent+10) end
    return percent
end
return A
