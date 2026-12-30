local root = assert(arg[1], 'pass the mod root with trailing slash')
local Texts = dofile(root .. 'src/texts.lua')

local cultures = {'en','ja','de','es','es-MX','fr','id','it','ko','pl','pt-BR','ru','th','tr','vi','zh-Hans','zh-Hant'}
local keys = {'rangeRow','chestRow','rangeGrowthTitle','rangeGrowthTip','rangeCapTitle','rangeCapTip','chestCapTitle','chestCapTip','palboxRow','palboxCapTitle','palboxCapTip','palboxStartTitle','palboxStartTip','torchRow','torchCapTitle','torchCapTip','palExpRow','palExpCapTitle','palExpCapTip','structureRow','structureCapTitle','structureCapTip','chestBonus','off','chestCapValue','palboxBoxesValue','chestStartTitle','chestStartTip','palExpStartTitle','palExpStartTip','palboxStartLevelTitle','palboxStartLevelTip','torchStartTitle','torchStartTip','structureStartTitle','structureStartTip','standGroupTip','standPanelTitle','standFightLevel','standFightLucky','standRestSanity','standEatFill','standWorkHours','standGroupAll','standLegend','modsNote','modsStandTitle','modsUpgradeTitle','modsSpheresTitle','modsStandPanel','modsBreaks','modsCelebration','modsGlow','modsWave','modsPulse','modsDock','modsDockCatch','modsDockClose','modsDockSparkles','modsLooksTitle','modsShowColors','modsShowGlyphs','modsResearchColors','modsResearchParallax','modsAscension','modsEffectHeight','modsChestLabel','modsVersionWarning','modsLabTitle','modsChestsTitle','modsDockSpheres','modsHostMark','modsCareTitle','modsBedSnap','modsStuckPals','modsBedCount','modsBaseColors','modsColorResearch','modsBaseGlyphs','on','timersTitle','timersEgg','timersBench','timersExpedition','timersReady','timersWaiting','timersMore','modsPanelTitle','modsBasePanel','cardNeeds','cardAllFine','cardHungry','cardInjured','cardSick','cardSan','cardWork','cardWorking','cardIdle','cardAsleep','modsChestMemory','modsCrowdTitle','modsCrowdRelief'}

local function same(a, b, what)
    assert(#a == #b, what .. ': ' .. #a .. ' items, expected ' .. #b)
    for i = 1, #b do assert(a[i] == b[i], what .. ' item ' .. i .. ': ' .. tostring(a[i]) .. ' != ' .. b[i]) end
end
local function has(text, part) return text:find(part, 1, true) ~= nil end

same(Texts.cultures, cultures, 'cultures')
same(Texts.keys, keys, 'keys')
print('PASS: the 17 cultures and all text keys are listed in order')

-- The chest and Palbox values read with their unit in every language (PK, 2026-12-11: "+25 slots"): one %d, nothing else.
for _, culture in ipairs(cultures) do
    local texts = Texts.get(culture)
    for _, key in ipairs({'chestCapValue', 'palboxBoxesValue'}) do
        local shape = texts[key]
        local _, slots = shape:gsub('%%d', '')
        assert(slots == 1 and not shape:gsub('%%d', ''):find('%', 1, true), culture .. ' ' .. key .. ' must hold one %d: ' .. shape)
        assert(string.format(shape, 25):find('25', 1, true), culture .. ' ' .. key)
    end
end
assert(string.format(Texts.get('en').chestCapValue, 25) == '+25 slots' and string.format(Texts.get('en').palboxBoxesValue, 64) == '64 boxes')
print('PASS: chest and Palbox values carry one number and their unit in all 17 cultures')

-- Every culture has exactly the declared keys, each one a trimmed single line.
for _, culture in ipairs(cultures) do
    local texts = Texts.get(culture)
    local count = 0
    for key, text in pairs(texts) do
        count = count + 1
        local where = culture .. '.' .. tostring(key)
        local known = false
        for _, k in ipairs(keys) do known = known or k == key end
        assert(known, where .. ' is not a known key')
        assert(type(text) == 'string' and #text > 0, where .. ' is empty')
        assert(utf8.len(text), where .. ' is not valid UTF-8')
        assert(not text:find('[%c]'), where .. ' has a control character or line break')
        assert(not text:find('^%s') and not text:find('%s$'), where .. ' has a leading or trailing space')
        assert(not text:find('  ', 1, true), where .. ' has a double space')
    end
    assert(count == #keys, culture .. ' has ' .. count .. ' keys, expected ' .. #keys)
end
print('PASS: every culture has exactly the declared keys, non-empty, single-line and trimmed')

-- English is the source text, verbatim.
local english = Texts.get('en')
assert(english.rangeRow == 'Base Range Bonus')
assert(english.chestRow == 'Bonus Chest Slots')
assert(english.rangeCapTitle == 'Growing Grounds: Maximum range bonus')
assert(has(english.rangeCapTip, 'independent of the gain per upgrade'))
assert(english.chestCapTitle == 'Growing Grounds: Maximum bonus chest slots')
assert(english.chestCapTip == 'Bonus slots for every chest and feed box of your base at the last base level, spread evenly over the levels after the start level. 0 disables them. Default: 25 (+1 per level from level 11); maximum: 50. Guild Chests share one bonus. Occupied extra slots remain until emptied.')
assert(english.palExpCapTip == 'Extra EXP for the Pals working at your base at the last base level, spread evenly over the levels after the start level. Default: +150% (+6% per level from level 11); maximum: +350%. 0 disables it. The player and the Pals in the party are not changed.')
assert(english.chestStartTitle == 'Growing Grounds: Chest slot bonus start level')
assert(english.chestStartTip == 'Base level where the bonus chest slots begin. Up to this level chests keep their native size; from the next level they gain slots evenly, up to the maximum at the last base level. Default: 10 (with 25 slots, +1 slot per level from level 11). Range: 1–34.')
assert(english.palExpStartTitle == 'Growing Grounds: Base Pal EXP bonus start level')
assert(english.palExpStartTip == 'Base level where the EXP bonus of base Pals begins. Up to this level there is no bonus; from the next level it grows evenly, up to the maximum at the last base level. Default: 10 (with +150%, +6% per level from level 11). Range: 1–34.')
assert(english.palboxStartLevelTitle == 'Growing Grounds: Palbox boxes start level')
assert(english.torchStartTitle == 'Growing Grounds: Torch burn time bonus start level')
assert(english.structureStartTitle == 'Growing Grounds: Structure health bonus start level')
assert(has(english.palboxStartLevelTip, 'Default: 1 (the climb starts at level 2)') and has(english.torchStartTip, 'Default: 5')
    and has(english.structureStartTip, 'Default: 5') and has(english.torchStartTip, 'Range: 1–34.'))
assert(english.standGroupTip == 'Break group: each group takes its own break hours, so the base never stops all at once. Click to change. Monitoring Stand: A to C; High Quality Monitoring Stand: A to D; Ancient Monitoring Stand: A to F.')
assert(english.off == 'Off')
print('PASS: English is the final text, verbatim')

-- A culture that kept the English text was never translated.
for _, culture in ipairs(cultures) do
    if culture ~= 'en' then
        local texts = Texts.get(culture)
        for _, key in ipairs(keys) do
            assert(texts[key] ~= english[key], culture .. '.' .. key .. ' is still the English text')
        end
    end
end
print('PASS: no other culture keeps an English text')

-- The numbers, their plus sign and the mod name must survive translation. The percent sign moves with
-- the language (French "100 %", Turkish "%100"), so the number is searched on its own.
for _, culture in ipairs(cultures) do
    local texts = Texts.get(culture)
    assert(has(texts.rangeGrowthTitle,'Growing Grounds') and has(texts.rangeGrowthTip,'4') and has(texts.rangeGrowthTip,'20'))
    assert(has(texts.rangeCapTitle, 'Growing Grounds'), culture .. ' range title lost the mod name')
    assert(has(texts.chestCapTitle, 'Growing Grounds'), culture .. ' chest title lost the mod name')
    for _, number in ipairs({'100', '300', '0'}) do
        assert(has(texts.rangeCapTip, number), culture .. ' range tip lost ' .. number)
    end
    for _, number in ipairs({'25', '50', '0'}) do
        assert(has(texts.chestCapTip, number), culture .. ' chest tip lost ' .. number)
    end
    assert(texts.rangeCapTip:find('%+%%?100') and texts.rangeCapTip:find('%+%%?300'),
        culture .. ' range tip lost the signs of +100 and +300')
end
-- The three later start levels name their default and their range in every culture.
for _, culture in ipairs(cultures) do
    local texts = Texts.get(culture)
    for _, key in ipairs({'palboxStartLevelTitle', 'torchStartTitle', 'structureStartTitle'}) do
        assert(has(texts[key], 'Growing Grounds'), culture .. '.' .. key .. ' lost the mod name')
    end
    assert(has(texts.palboxStartLevelTip, '1') and has(texts.palboxStartLevelTip, '34'), culture .. ' Palbox start tip lost its numbers')
    for _, key in ipairs({'torchStartTip', 'structureStartTip'}) do
        assert(has(texts[key], '5') and has(texts[key], '34') and has(texts[key], '350'), culture .. '.' .. key .. ' lost its numbers')
    end
end
print('PASS: the Palbox, torch and structure health start-level texts name their defaults and range in all 17 cultures')

print('PASS: both titles keep "Growing Grounds" and the tips keep their numbers in every culture')

-- Row labels sit next to the game's two rows of the Base Upgrade screen: they must not run much longer.
-- Each entry: the game's "Max Pals Working at Base", "Max Number of Bases" and the game's "Off".
local game = {
    ["en"]     = {"Max Pals Working at Base", "Max Number of Bases", "Off"},
    ["ja"]     = {"拠点の作業パル最大数", "建築可能な拠点数", "オフ"},
    ["de"]     = {"Max. Anzahl von Arbeitspals im Lager", "Anzahl möglicher Lager", "Aus"},
    ["es"]     = {"Máximo de Pals trabajando en la base", "Número de bases que se pueden construir", "Desactivado"},
    ["es-MX"]  = {"Máximo de Pals de trabajo en la base", "Número de bases que puedes construir", "Desactivado"},
    ["fr"]     = {"Nombre max de Pals actifs à la base", "Nombre de bases pouvant être construites", "Désactivé"},
    ["id"]     = {"Jumlah maksimal Pal bekerja di markas", "Jumlah markas yang bisa dibangun", "Mati"},
    ["it"]     = {"Numero massimo di Pal attivi nella base", "Numero di basi possibili da costruire", "Spento"},
    ["ko"]     = {"거점 작업 팰 최대 수", "건축 가능한 거점 수", "끄기"},
    ["pl"]     = {"Maksymalna liczba Pali pracujących w bazie", "Maksymalna liczba baz", "Wyłączone"},
    ["pt-BR"]  = {"Máximo de Pals trabalhando na base", "Bases que podem ser construídas", "Desligado"},
    ["ru"]     = {"Макс. кол-во рабочих Палов на базе", "Макс. число баз", "Выкл."},
    ["th"]     = {"จำนวนพาลสูงสุดที่ทำงานในฐาน", "จำนวนฐานที่สร้างได้", "ปิด"},
    ["tr"]     = {"Üste Çalışan Maks. Pal", "Maks. Üs Sayısı", "Kapalı"},
    ["vi"]     = {"Số lượng Pal làm việc tối đa tại căn cứ", "Số lượng căn cứ có thể xây dựng", "Tắt"},
    ["zh-Hans"]= {"可分派至据点工作的帕鲁数量上限", "可建造的据点数量", "关闭"},
    ["zh-Hant"]= {"據點工作帕魯數量上限", "可建造據點數量", "關閉"},
}
for _, culture in ipairs(cultures) do
    local native = math.max(utf8.len(game[culture][1]), utf8.len(game[culture][2]))
    local limit = math.floor(native * 4 / 3)
    local texts = Texts.get(culture)
    for _, key in ipairs({'rangeRow', 'chestRow', 'palboxRow', 'torchRow'}) do
        local length = utf8.len(texts[key])
        assert(length <= limit, culture .. '.' .. key .. ' is ' .. length .. ' characters, the limit is ' .. limit)
    end
end
print('PASS: row labels stay within a third of the longer game label, counted in characters')

-- "Off" is the game's own word for it in that culture.
for _, culture in ipairs(cultures) do
    assert(Texts.get(culture).off == game[culture][3], culture .. ' off is not the game word ' .. game[culture][3])
end
print('PASS: "off" is the game\'s own word in every culture')

-- Each culture's three group ranges, as its tip writes them (Monitoring Stand, High Quality, Ancient).
local function abc(fmt) return {fmt:format('A', 'C'), fmt:format('A', 'D'), fmt:format('A', 'F')} end
local groupRanges = {
    ["en"] = abc('%s to %s'), ["ja"] = abc('%s～%s'), ["de"] = abc('%s bis %s'),
    ["es"] = abc('de la %s a la %s'), ["es-MX"] = abc('de la %s a la %s'), ["fr"] = abc('de %s à %s'),
    ["id"] = abc('%s sampai %s'), ["it"] = abc('da %s a %s'), ["ko"] = abc('%s~%s'), ["pl"] = abc('od %s do %s'),
    ["pt-BR"] = abc('de %s a %s'), ["ru"] = abc('от %s до %s'), ["th"] = abc('%s ถึง %s'),
    ["tr"] = {"A'dan C'ye", "A'dan D'ye", "A'dan F'ye"}, ["vi"] = abc('từ %s đến %s'),
    ["zh-Hans"] = abc('%s至%s'), ["zh-Hant"] = abc('%s至%s'),
}

-- The new start-level texts keep the mod name, their numbers and the new defaults.
for _, culture in ipairs(cultures) do
    local texts = Texts.get(culture)
    for _, key in ipairs({'chestStartTitle', 'palExpStartTitle'}) do
        assert(has(texts[key], 'Growing Grounds'), culture .. '.' .. key .. ' lost the mod name')
    end
    for _, key in ipairs({'chestStartTip', 'palExpStartTip'}) do
        for _, number in ipairs({'10', '11', '1', '34'}) do
            assert(has(texts[key], number), culture .. '.' .. key .. ' lost ' .. number)
        end
    end
    assert(has(texts.chestStartTip, '25'), culture .. ' chest start tip lost 25')
    assert(has(texts.palExpStartTip, '150') and has(texts.palExpStartTip, '6'), culture .. ' EXP start tip lost 150 or 6')
    assert(has(texts.palExpCapTip, '150') and has(texts.palExpCapTip, '350') and has(texts.palExpCapTip, '6'),
        culture .. ' EXP tip lost its numbers')
    assert(not has(texts.palExpCapTip, '70'), culture .. ' EXP tip keeps the old default 70')
    assert(has(texts.chestCapTip, '11'), culture .. ' chest tip lost level 11')
    -- Groups per stand (PK, 2026-12-10): A to C, then A to D, then A to F, in the stands' order.
    local ranges = groupRanges[culture]
    assert(ranges, culture .. ' has no group ranges to check')
    local at = 0
    for _, range in ipairs(ranges) do
        local found = texts.standGroupTip:find(range, at + 1, true)
        assert(found, culture .. ' group tip lost or misordered ' .. range)
        at = found
    end
end
print('PASS: the start-level texts keep their mod name and numbers')

-- The base and Guild Chest words come from the game (stems cover case and plural). Each entry: base
-- alternatives, Guild Chest alternatives.
local words = {
    ["en"]     = {{'Base', 'base'}, {'Guild Chest'}},
    ["ja"]     = {{'拠点'}, {'ギルドチェスト'}},
    ["de"]     = {{'Lager'}, {'Gildentruhe'}},
    ["es"]     = {{'base'}, {'cofres de gremio'}},
    ["es-MX"]  = {{'base'}, {'cofres de gremio'}},
    ["fr"]     = {{'base'}, {'coffres de guilde'}},
    ["id"]     = {{'Markas', 'markas'}, {'Peti Guild'}},
    ["it"]     = {{'base'}, {'forzieri della gilda'}},
    ["ko"]     = {{'거점'}, {'길드 상자'}},
    ["pl"]     = {{'baz', 'Baz'}, {'krzynie gildii'}},
    ["pt-BR"]  = {{'base'}, {'Baús de Guilda'}},
    ["ru"]     = {{'баз'}, {'ундуки гильдии'}},
    ["th"]     = {{'ฐาน'}, {'หีบกิลด์'}},
    ["tr"]     = {{'Üs', 'üs'}, {'Lonca Sandık'}},
    ["vi"]     = {{'căn cứ', 'Căn cứ'}, {'Rương Bang Hội'}},
    ["zh-Hans"]= {{'据点'}, {'公会箱子'}},
    ["zh-Hant"]= {{'據點'}, {'公會箱子'}},
}
local function hasAny(text, list)
    for _, part in ipairs(list) do if has(text, part) then return true end end
    return false
end
for _, culture in ipairs(cultures) do
    local texts = Texts.get(culture)
    assert(hasAny(texts.rangeRow, words[culture][1]), culture .. ' range row does not use the game word for base')
    assert(hasAny(texts.rangeCapTip, words[culture][1]), culture .. ' range tip does not use the game word for base')
    assert(hasAny(texts.chestCapTip, words[culture][1]), culture .. ' chest tip does not use the game word for base')
    assert(hasAny(texts.chestCapTip, words[culture][2]), culture .. ' chest tip does not use the game word for Guild Chest')
end
print('PASS: base and Guild Chest use the game\'s own words in every culture')

-- A repeated tip is a copy-paste. The two Spanish and the two Chinese are written differently, so they
-- differ too.
for i = 1, #cultures do
    for j = i + 1, #cultures do
        local a, b = Texts.get(cultures[i]), Texts.get(cultures[j])
        for _, key in ipairs({'rangeCapTip', 'chestCapTip', 'torchCapTip'}) do
            assert(a[key] ~= b[key], cultures[i] .. ' and ' .. cultures[j] .. ' share the same ' .. key)
        end
    end
end
print('PASS: no two cultures share a tip')

-- Culture matching: the engine's string is not verified, so every plausible spelling is covered.
local cases = {
    -- an exact culture wins, in any case
    {'en', 'en'}, {'ja', 'ja'}, {'de', 'de'}, {'es', 'es'}, {'es-MX', 'es-MX'}, {'fr', 'fr'}, {'id', 'id'},
    {'it', 'it'}, {'ko', 'ko'}, {'pl', 'pl'}, {'pt-BR', 'pt-BR'}, {'ru', 'ru'}, {'th', 'th'}, {'tr', 'tr'},
    {'vi', 'vi'}, {'zh-Hans', 'zh-Hans'}, {'zh-Hant', 'zh-Hant'},
    {'FR', 'fr'}, {'ES-MX', 'es-MX'}, {'es-mx', 'es-MX'}, {'PT-br', 'pt-BR'}, {'ZH-HANS', 'zh-Hans'},
    {'zh-hant', 'zh-Hant'},
    -- separators
    {'fr_FR', 'fr'}, {'fr-FR', 'fr'}, {'es_MX', 'es-MX'}, {'pt_BR', 'pt-BR'}, {'zh_Hant', 'zh-Hant'},
    {'zh_Hans_CN', 'zh-Hans'}, {'fr_FR.UTF-8', 'fr'}, {' fr ', 'fr'},
    -- Chinese: the script decides, then the region, then Simplified
    {'zh-Hans-CN', 'zh-Hans'}, {'zh-Hans-TW', 'zh-Hans'}, {'zh-Hant-TW', 'zh-Hant'}, {'zh-Hant-CN', 'zh-Hant'},
    {'zh-Hant-HK', 'zh-Hant'}, {'zh-CN', 'zh-Hans'}, {'zh-SG', 'zh-Hans'}, {'zh-MY', 'zh-Hans'},
    {'zh-TW', 'zh-Hant'}, {'ZH-TW', 'zh-Hant'}, {'zh-HK', 'zh-Hant'}, {'zh-MO', 'zh-Hant'}, {'zh', 'zh-Hans'},
    {'zh-XX', 'zh-Hans'}, {'zh_TW', 'zh-Hant'}, {'zh-CHT', 'zh-Hant'}, {'zh-CHS', 'zh-Hans'},
    -- Spanish: Spain is es, every other region is es-MX
    {'es-ES', 'es'}, {'es_ES', 'es'}, {'ES-es', 'es'}, {'es-419', 'es-MX'}, {'es-AR', 'es-MX'}, {'es-CO', 'es-MX'},
    {'es-US', 'es-MX'}, {'es-Latn-ES', 'es'}, {'es-Latn-MX', 'es-MX'}, {'es-Latn', 'es'},
    -- Portuguese is always pt-BR
    {'pt', 'pt-BR'}, {'pt-PT', 'pt-BR'}, {'pt_PT', 'pt-BR'}, {'PT-AO', 'pt-BR'},
    -- the language part, when it is a culture
    {'ja-JP', 'ja'}, {'de-AT', 'de'}, {'de_CH', 'de'}, {'en-US', 'en'}, {'en_GB', 'en'}, {'ko-KR', 'ko'},
    {'it-CH', 'it'}, {'ru-RU', 'ru'}, {'th-TH', 'th'}, {'tr-TR', 'tr'}, {'vi-VN', 'vi'}, {'id-ID', 'id'},
    {'pl-PL', 'pl'}, {'fr-CA', 'fr'}, {'fr_BE', 'fr'},
    -- anything else is English
    {'xx', 'en'}, {'sv-SE', 'en'}, {'ar', 'en'}, {'', 'en'}, {'-', 'en'}, {'_', 'en'}, {'  ', 'en'},
    {'frfr', 'en'}, {'zhx', 'en'}, {'ptbr', 'en'}, {'english', 'en'},
}
for _, case in ipairs(cases) do
    local got = Texts.match(case[1])
    assert(got == case[2], 'match(' .. string.format('%q', case[1]) .. ') = ' .. tostring(got) .. ', expected ' .. case[2])
end
for _, odd in ipairs({42, true, false, {}, print, 0/0}) do
    assert(Texts.match(odd) == 'en', 'match of a ' .. type(odd) .. ' must be en')
end
assert(Texts.match(nil) == 'en' and Texts.match() == 'en')
-- whatever match returns is one of the cultures
local listed = {}
for _, culture in ipairs(cultures) do listed[culture] = true end
for _, case in ipairs(cases) do assert(listed[Texts.match(case[1])]) end
print('PASS: match covers exact cultures, separators, Chinese, Spanish, Portuguese, language parts and fallbacks')

-- get never returns nil or a missing key, whatever it is given, and each call is a fresh table.
for _, odd in ipairs({'', 'xx', 'zh-TW', 'es-419', 42, true, {}}) do
    local texts = Texts.get(odd)
    assert(type(texts) == 'table', 'get returned no table')
    for _, key in ipairs(keys) do
        assert(type(texts[key]) == 'string' and #texts[key] > 0, 'get(' .. tostring(odd) .. ') lacks ' .. key)
    end
end
local nothing = Texts.get(nil)
assert(nothing.rangeRow == english.rangeRow and nothing.off == 'Off')
assert(Texts.get('zh-TW').off == Texts.get('zh-Hant').off and Texts.get('zh-TW').off ~= Texts.get('zh-Hans').off)
assert(Texts.get('fr_FR').off == Texts.get('fr').off)
local first = Texts.get('de')
first.off = 'changed'
assert(Texts.get('de').off == 'Aus', 'get must hand out a copy')
print('PASS: get returns all declared keys for odd input and a fresh table each time')

-- The language reader: asks the engine each time, follows a change, reads
-- English when the engine cannot answer, and logs only when the answer changes.
do
    local answer, asked, lines = 'fr', 0, {}
    local library = {GetCurrentLanguage = function() asked = asked + 1; return answer end}
    local E = {log = function(message) lines[#lines + 1] = message end,
        objects = {find = function(path)
            assert(path == '/Script/Engine.Default__KismetInternationalizationLibrary')
            return library
        end}}
    local current = dofile(root .. 'src/language.lua')(E, Texts)
    local french = current()
    assert(french.off == 'Désactivé' and french.rangeRow == Texts.get('fr').rangeRow)
    assert(current() == french and asked == 2 and #lines == 1, 'same language: same texts, engine asked, nothing logged again')
    assert(lines[1] == 'texts: game language "fr" -> fr', lines[1])
    answer = {ToString = function() return 'zh-Hant-TW' end}
    assert(current().off == Texts.get('zh-Hant').off, 'an engine string object is read through ToString')
    answer = 'pt-PT'
    assert(current().off == Texts.get('pt-BR').off and lines[#lines] == 'texts: game language "pt-PT" -> pt-BR')
    answer = 'xx'
    assert(current().off == 'Off' and lines[#lines] == 'texts: game language "xx" -> en')
    local before = #lines
    library.GetCurrentLanguage = function() error('not exported by this build') end
    local fallback = current()
    assert(fallback.off == 'Off' and fallback.rangeRow == 'Base Range Bonus', 'an unreadable language reads English')
    assert(lines[#lines] == 'texts: game language unreadable -> en' and #lines == before + 1)
    current(); current()
    assert(#lines == before + 1, 'a persistent failure is reported once')
    E.objects.find = function() return nil end
    assert(current().off == 'Off' and #lines == before + 1, 'a missing library is the same unreadable case')
    library.GetCurrentLanguage = function() return 'ja' end
    E.objects.find = function() return library end
    assert(current().off == Texts.get('ja').off, 'the language is picked up again once readable')
end
print('PASS: the language reader follows the engine, falls back to English and logs each change once')

for _,culture in ipairs(cultures) do
    local t=Texts.get(culture)
    assert(has(t.palboxCapTitle,'Growing Grounds') and has(t.palboxStartTitle,'Growing Grounds'))
    for _,n in ipairs({'1','32'}) do assert(has(t.palboxStartTip,n)) end
    for _,number in ipairs({'1','96','64'}) do assert(has(t.palboxCapTip,number),culture..' Palbox tip lost '..number) end
end
print('PASS: Palbox settings and reward labels provided in all 17 cultures')

for _,culture in ipairs(cultures) do
    local label=Texts.get(culture).chestBonus
    local _,count=label:gsub("%%d", "")
    assert(count==1 and string.format(label,10):find("+10",1,true)==1,culture)
end
assert(Texts.get('en').torchRow=='Torch Burn Time')
for _,culture in ipairs(cultures) do
    local t=Texts.get(culture)
    assert(has(t.torchCapTitle,'Growing Grounds'),culture..' torch title lost the mod name')
    for _,number in ipairs({'350','1000','0'}) do assert(has(t.torchCapTip,number),culture..' torch tip lost '..number) end
    assert(t.torchCapTip:find('%+%%?350') and t.torchCapTip:find('%+%%?1000'),culture..' torch tip lost the signs')
    assert(t.torchRow~=Texts.get('en').torchRow or culture=='en',culture..' torch row left in English')
end
print('PASS: torch row and setting texts provided in all 17 cultures')

print("PASS: chest bonus labels start with the extra count in all 17 cultures")

-- The Mod Settings tab (Growing Grounds' part of the game's shared Settings menu): thirteen words in every culture, short enough for
-- one line, with the Monitoring Stand under the game's own name for it (the one the group tip already names).
do
    local mods = {'modsNote','modsStandTitle','modsUpgradeTitle','modsStandPanel','modsBreaks','modsCelebration','modsGlow','modsWave','modsPulse','modsDock','modsDockCatch','modsDockClose','modsDockSparkles'}
    local en = Texts.get('en')
    assert(en.modsStandTitle == 'Monitoring Stand' and en.modsUpgradeTitle == 'Base upgrade')
    assert(en.modsStandPanel == 'Base settings panel on the stand screen' and en.modsBreaks == 'Work hours and break groups')
    assert(en.modsCelebration == 'Upgrade celebration' and en.modsGlow == 'Rising glow (needs the celebration)')
    assert(en.modsWave == 'Ground wave (needs the glow)' and en.modsPulse == 'Pulse when a Palbox is placed')
    -- PK, 2026-12-12: the docking effect is a choice of four; its first value is the one at the end of a catch
    assert(en.modsDock == 'Sphere docking effect' and en.modsDockCatch == 'Catch success' and en.modsDockClose == 'Catch sparkles')
    assert(en.modsDockSparkles == 'Golden sparkles' and en.off == 'Off', 'the four value names: the fourth is the mod\'s Off')
    -- PK, 16 Dec 2026: every setting but the six bonuses is in the tab, so the note names the worlds you host too
    assert(has(en.modsNote, 'your display choices') and has(en.modsNote, 'worlds you host') and has(en.modsNote, 'config.lua'))
    for _, culture in ipairs(cultures) do assert(has(Texts.get(culture).modsNote, 'config.lua'), culture .. ' names config.lua') end
    for _, culture in ipairs(cultures) do
        local texts = Texts.get(culture)
        for _, key in ipairs(mods) do
            local length = utf8.len(texts[key])
            assert(not texts[key]:find('%%'), culture .. '.' .. key .. ' has a format code')
            assert(length <= (key == 'modsNote' and 150 or 64), culture .. '.' .. key .. ' is ' .. length .. ' characters: not one line')
        end
        local names = {texts.modsDockCatch, texts.modsDockClose, texts.modsDockSparkles, texts.off}
        for i = 1, 4 do
            for j = i + 1, 4 do assert(names[i] ~= names[j], culture .. ' gives two docking values one name: ' .. names[i]) end
        end
        if culture ~= 'en' then
            assert(texts.modsDock ~= en.modsDock and texts.modsDockCatch ~= en.modsDockCatch, culture .. ' has its own docking words, not English')
        end
        assert(has(texts.standGroupTip, texts.modsStandTitle), culture .. ' names the Monitoring Stand otherwise than its group tip')
    end
    print('PASS: the Mod Settings tab has its thirteen texts in all 17 cultures, one line each, the four docking names apart, the stand under the game\'s own name')
end

-- The tab's rows beyond the first thirteen texts (PK, 2026-12-12: the looks; 15 Dec: the research lab rows from Palished; 16 Dec:
-- every setting but the six bonuses, the three World Settings switches among them). Their 16 translations are Claude's, not
-- checked by a speaker. In every culture: one line, each its own words, none left in English, and the On word.
do
    -- every row of the tab added on 16 Dec 2026 too (PK: "All settings and feature, exept the main one, needs to be 100% on
    -- the settings tab"): the three World Settings switches, without their "Growing Grounds:" now that the tab names the mod
    local rows = {'modsLooksTitle','modsShowColors','modsShowGlyphs','modsResearchColors','modsResearchParallax',
        'modsEffectHeight','modsChestLabel','modsVersionWarning','modsSpheresTitle','modsLabTitle','modsChestsTitle','modsDockSpheres',
        'modsCareTitle','modsBedSnap','modsStuckPals','modsBedCount',
        'modsBaseColors','modsColorResearch','modsBaseGlyphs','modsPanelTitle','modsBasePanel','modsCrowdTitle','modsCrowdRelief'}
    local en = Texts.get('en')
    assert(en.modsLooksTitle == 'Base colours and glyphs' and en.modsShowColors == 'Show base colours' and en.modsShowGlyphs == 'Show base glyphs'
        and en.modsResearchColors == "Research lab in each work's colour" and en.modsResearchParallax == 'Research lab background in motion')
    assert(en.modsColorResearch == 'Colour research' and en.modsBaseColors == 'Base colours' and en.modsBaseGlyphs == 'Base glyphs' and en.on == 'On')
    -- PK, 16 Dec 2026: one part per topic ("all stand monitor related shoudl be togheter"), the host's rows marked
    assert(en.modsSpheresTitle == 'Pal spheres' and en.modsLabTitle == 'Research lab' and en.modsChestsTitle == 'Chests'
        and en.modsCareTitle == 'Base care (from the next start)' and en.modsHostMark == '(host)')
    for _, culture in ipairs(cultures) do
        local texts = Texts.get(culture)
        local seen = {}
        for _, key in ipairs(rows) do
            local text = texts[key]
            assert(type(text) == 'string' and text ~= '', culture .. '.' .. key .. ' is missing')
            assert(utf8.len(text) and utf8.len(text) <= 64 and not text:find('[%%\n]'), culture .. '.' .. key .. ' is not one plain line')
            assert(not seen[text], culture .. ' gives two rows one name: ' .. text)
            seen[text] = true
            if culture ~= 'en' then assert(text ~= en[key], culture .. '.' .. key .. ' is still the English text') end
        end
        assert(not has(texts.modsBaseColors, 'Growing Grounds'), culture .. ': the tab already names the mod')
        -- the host mark follows a label: a word in brackets, short ("host" is the word of some cultures, as in English)
        local mark = texts.modsHostMark
        assert(type(mark) == 'string' and utf8.len(mark) <= 20 and mark:sub(1, 1) == '(' and mark:sub(-1) == ')' and not mark:find('[%%\n]'),
            culture .. '.modsHostMark is not a short bracketed word')
        assert(texts.on ~= '' and texts.on ~= texts.off, culture .. ' needs an On that is not its Off')
        if culture ~= 'en' then assert(texts.on ~= en.on, culture .. '.on is still English') end
    end
    print('PASS: the tab\'s other rows have their texts in all 17 cultures, one line each, none left in English')
end
