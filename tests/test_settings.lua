local root=assert(arg[1],'pass mod root with trailing slash')
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local Range=dofile(root..'src/range.lua')
local factory=dofile(root..'src/settings.lua')
local files, failCommit = {}, false
local fs={}
function fs.open(path,mode)
    if mode=='r' then
        if not files[path] then return nil,'missing',2 end
        local content=files[path]
        return {close=function() return true end, lines=function() return content:gmatch('[^\r\n]+') end}
    end
    return {write=function(_,data) files[path]=data; return true end,close=function() return true end}
end
function fs.rename(a,b)
    if failCommit and a:match('%.tmp$') then return nil,'disk unavailable' end
    assert(files[a], 'source must exist')
    files[b], files[a] = files[a], nil
    return true
end
function fs.remove(path) files[path]=nil;return true end
local a,b=string.rep('A',32),string.rep('B',32)
-- A current config.lua names every start level; one without them is an older file (see the migration blocks).
local defaults={maxRangeBonusPercent=100,maxChestBonusSlots=18,chestStartLevel=10,palExpStartLevel=10,
    palboxStartLevel=1,torchStartLevel=5,structureStartLevel=5}
local store=factory('',Range,defaults,fs)
assert(store.get(a).maxRangeBonusPercent==100)
assert(not pcall(store.save,'../../config.lua',defaults))
store.save(a,{maxRangeBonusPercent=80,maxRangePercent=175})
store.save(b,{maxRangeBonusPercent=30,maxRangePercent=125})
store=factory('',Range,defaults,fs)
assert(store.get(a).maxRangeBonusPercent==80 and store.get(b).maxRangeBonusPercent==30)
assert(store.get(nil).maxRangeBonusPercent==100,'server defaults stay independent')
failCommit=true
assert(not pcall(store.save,a,{maxRangeBonusPercent=200}))
assert(store.get(a).maxRangeBonusPercent==80,'failed save never commits cache')
assert(factory('',Range,defaults,fs).get(a).maxRangeBonusPercent==80,'failed rename restores disk')
failCommit=false
files['world-settings.ini.bak'],files['world-settings.ini']=files['world-settings.ini'],nil
assert(factory('',Range,defaults,fs).get(a).maxRangeBonusPercent==80,'interrupted Windows rename recovers backup')
files['world-settings.ini']='['..a..']\ngrowthPercentPerLevel=20\nmaxRangePercent=500\nos.execute("bad")\n'
store=factory('',Range,defaults,fs)
assert(store.get(a).maxRangeBonusPercent==100,'legacy oversize sidecar retains the former hard cap')
assert(store.get(a).growthPercentPerLevel==20,'legacy growth remains an independent setting')
print('PASS: per-world isolation, data-only parsing, traversal rejection, cap, persistence and failed-write recovery')

local objects,hookCallbacks={},{}
local nextRow=0
local function obj(name,data)
    data=data or {};objects[name]=data;data.alive=true
    data.IsValid=function(self) return self.alive end
    data.GetFullName=function() return name end
    return data
end
-- Native transient widget full names cannot be resolved like asset paths.
StaticFindObject=function(path) return path:sub(1,1)=='/' and objects[path] or nil end
FText=function(v) return v end
RegisterHook=function(path,fn) hookCallbacks[path]=fn end
local panel=obj('panel',{children={}})
function panel:GetChildrenCount() return #self.children end
function panel:GetChildAt(i) return self.children[i+1] end
function panel:AddChild(row) self.children[#self.children+1]=row;return {SetPadding=function() end} end
local rowPath='/Game/Pal/Blueprint/UI/UserInterface/Title/WBP_Title_WorldSettings_ListContent.WBP_Title_WorldSettings_ListContent_C'
obj(rowPath)
obj('/Script/UMG.Default__WidgetBlueprintLibrary',{
    Create=function()
        nextRow=nextRow+1
        return obj('row'..nextRow,{Text_OptionTitle={SetText=function(self,v) self.text=v end},
            SetToolTipText=function(self,v) self.tip=v end,
            WBP_OptionSettings_ListContentSlider=obj("slider"..nextRow,{BP_PalTextBlock_Value={SetText=function(self,v) self.text=v end}}),
            SetupIntValue=function(self,v,min,max) self.value=v; self.min=min; self.max=max end})
    end,
})
local menu=obj('menu',{ScrollBox_DifficultySetting=panel,
    WorldSettings_BaseCampWorkerNum=obj('nativeRow',{OptionType=1}),GetOwningPlayer=function() end})
local outer=obj('outer',{WBP_Title_WorldSettings=menu})
local current=a
local logs={}
local onServer=false
local E={runtime={dedicatedServer=function() return onServer end},range=Range,settings=store,worldId=function() return current end,
    valid=function(o) return o and o:IsValid() end,log=function(m) logs[#logs+1]=m end,guard=function(_,fn) return fn() end,root=root}
E.objects={find=function(p) return StaticFindObject(p) end,all=function(n) return FindAllOf and FindAllOf(n) or {} end,first=function(n) return FindFirstOf and FindFirstOf(n) end}
local Texts=dofile(root..'src/texts.lua')
local language='en'
E.texts=function() return Texts.get(language) end
local W=dofile(root..'src/world_settings.lua')(withUtil(E))
W.setup(menu,a,false);assert(#panel.children==16,'World Settings shows sixteen rows: thirteen sliders and the three switches')
assert(logs[#logs]=='World Settings: range growth/cap, chest cap/start level, Palbox start/total/start level, torch cap/start level, Pal EXP cap/start level, structure health cap/start level and base colours/glyphs sliders ready',tostring(logs[#logs]))
assert(panel.children[2].Text_OptionTitle.text=='Growing Grounds: Maximum range bonus')
assert(panel.children[2].tip==Texts.get('en').rangeCapTip)
assert(panel.children[3].Text_OptionTitle.text=='Growing Grounds: Maximum bonus chest slots')
assert(panel.children[3].tip==Texts.get('en').chestCapTip)
W.change(panel.children[2],70)
W.change(panel.children[3],40)
assert(store.get(a).maxChestBonusSlots==18,'chest slider changes only its draft')
assert(menu.IsEditedSettingFlag and menu.IsEditedInCustomSetting)
assert(store.get(a).maxRangeBonusPercent==100,'drag is draft only')
W.saved(outer,false);assert(store.get(a).maxRangeBonusPercent==100,'native save failure must not commit')
W.setup(menu,a,false);assert(#panel.children==16 and panel.children[2].value==100,'cancel/reopen discards draft without duplicates')
assert(panel.children[3].value==18,'cancel discards chest draft')
assert(panel.children[2].min==0 and panel.children[2].max==300)
assert(panel.children[2].OverrideSliderStepValue==1 and panel.children[3].OverrideSliderStepValue==1)
assert(panel.children[3].min==0 and panel.children[3].max==50)
assert(panel.children[2].WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='+100%')
W.change(panel.children[2],65);W.change(panel.children[3],40)
W.saved(outer,true)
assert(store.get(a).maxRangeBonusPercent==65)
assert(store.get(a).maxChestBonusSlots==40)
assert(panel.children[2].WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='+65%')
W.setup(menu,b,false)
W.change(panel.children[2],30);W.saved(outer,true)
assert(store.get(a).maxRangeBonusPercent==65 and store.get(b).maxRangeBonusPercent==30)
W.setup(menu,'',true)
W.change(panel.children[2],999);W.change(panel.children[3],999)
W.newGame(outer);W.refresh()
assert(store.get(a).maxRangeBonusPercent==65,'new world must not overwrite selected old world')
current=string.rep('C',32);W.refresh()
assert(store.get(current).maxRangeBonusPercent==300 and not W.pendingNew)
assert(store.get(current).maxRangeBonusPercent==300 and store.get(current).maxChestBonusSlots==50)
do -- a dedicated server never loads the settings screen: no hook path is looked up, a new world's settings are still saved
    local finds,find=0,E.objects.find
    E.objects.find=function(p) finds=finds+1;return find(p) end
    local fresh=dofile(root..'src/world_settings.lua')(withUtil(E))
    local previous=current;current=string.rep('D',32)
    fresh.pendingNew={draft=Range.settings({maxRangeBonusPercent=77}),previous=previous}
    onServer=true;fresh.refresh()
    assert(finds==0,'a dedicated server looks up no hook path')
    assert(store.get(current).maxRangeBonusPercent==77 and not fresh.pendingNew,'the new world\'s settings are still saved there')
    local register=RegisterHook;RegisterHook=function() end
    onServer=nil;fresh.refresh();assert(finds>0,'before the world\'s clock exists the answer is unknown: hooks are still tried')
    RegisterHook=register;onServer=false;E.objects.find=find;current=previous
end
print('PASS: native menu draft/confirm/failure/cancel, no duplicate rows, correct world and new-world identity')

-- The world's cosmetic switches (PK, 2026-12-12): two 0/1 rows closing the list, shown Off / On, saved per world, and the value of
-- a world with no line is config.lua's baseColors / baseGlyphs (true / false), as for every other setting.
do
    local texts=Texts.get('en')
    W.setup(menu,a,false)
    local colors,research,glyphs=panel.children[14],panel.children[15],panel.children[16]
    assert(colors.Text_OptionTitle.text==texts.baseColorsTitle and glyphs.Text_OptionTitle.text==texts.baseGlyphsTitle,'their titles')
    assert(colors.tip==texts.baseColorsTip and glyphs.tip==texts.baseGlyphsTip,'their tips')
    assert(research.Text_OptionTitle.text==texts.colorResearchTitle and research.tip==texts.colorResearchTip,'the colour research row sits between them')
    assert(research.min==0 and research.max==1 and research.OverrideSliderStepValue==1 and research.value==1
        and research.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='On','a 0..1 switch, on by default, shown On')
    assert(colors.min==0 and colors.max==1 and colors.OverrideSliderStepValue==1 and glyphs.max==1,'integer sliders 0..1, one step')
    assert(colors.value==1 and glyphs.value==1 and colors.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='On','on by default, shown On')
    W.change(glyphs,0)
    assert(glyphs.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='Off' and colors.value==1,'moved to 0: shown Off')
    W.change(colors,0.4)
    assert(colors.value==0 and colors.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='Off','a fraction snaps to a whole step')
    assert(store.get(a).baseColors==1 and store.get(a).baseGlyphs==1,'a draft is not saved')
    W.change(research,0)
    assert(research.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='Off' and store.get(a).colorResearch==1,'colour research moved to 0: shown Off, not saved yet')
    W.saved(outer,true)
    assert(store.get(a).baseColors==0 and store.get(a).baseGlyphs==0 and store.get(a).colorResearch==0,'saved for this world')
    assert(files['world-settings.ini']:find('baseColors=0\ncolorResearch=0\nbaseGlyphs=0',1,true),'written as the last three lines of the section')
    local fresh=factory('',Range,defaults,fs)
    assert(fresh.get(a).baseColors==0 and fresh.get(b).baseColors==1 and fresh.get(nil).baseGlyphs==1,'read back; another world and none keep the default')
    W.setup(menu,a,false)
    assert(panel.children[14].value==0 and panel.children[14].WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='Off','reopened: Off')
    -- no line in the world's section: config.lua's value, true or false (or none: on)
    files['world-settings.ini']='['..a..']\ngrowthPercentPerLevel=5\nbaseGlyphs=0\n'
    local falls=factory('',Range,{baseColors=false,baseGlyphs=true,colorResearch=false},fs)
    assert(falls.get(a).baseColors==0 and falls.get(a).baseGlyphs==0 and falls.get(a).colorResearch==0,'a line of the world wins; a missing one follows config.lua')
    files['world-settings.ini']='['..a..']\ngrowthPercentPerLevel=5\ncolorResearch=1\n'
    local lock=factory('',Range,{colorResearch=false},fs)
    assert(lock.get(a).colorResearch==1 and lock.get(b).colorResearch==0,'the colour research line of the world wins over config.lua; another world follows it')
    assert(falls.get(b).baseColors==0 and falls.get(b).baseGlyphs==1 and falls.get(nil).baseColors==0,'a world with no section follows config.lua')
    assert(factory('',Range,{},fs).get(b).baseColors==1,'no config.lua line: on')
    print('PASS: base colours and base glyphs rows: Off/On, per world, written and read back, config.lua for a world with no line')
end

-- Old totals migrate once; a different world's save must not change their meaning.
files['world-settings.ini']='['..a..']\ngrowthPercentPerLevel=5\nmaxRangePercent=175\n'
local custom=factory('',Range,{maxRangeBonusPercent=300,maxChestBonusSlots=30},fs)
assert(custom.get(a).maxRangeBonusPercent==75 and custom.get(a).maxChestBonusSlots==30)
custom.save(b,{maxRangeBonusPercent=300,maxChestBonusSlots=40,chestStartLevel=10})
assert(not files['world-settings.ini']:find('maxRangePercent='),'write only canonical bonus settings')
custom=factory('',Range,{maxRangeBonusPercent=300,maxChestBonusSlots=30},fs)
assert(custom.get(a).maxRangeBonusPercent==75 and custom.get(a).maxChestBonusSlots==30)
assert(custom.get(b).maxRangeBonusPercent==300 and custom.get(b).maxChestBonusSlots==40)
files['world-settings.ini']='['..a..']\nmaxRangePercent=200\nmaxRangeBonusPercent=150\nmaxChestBonusSlots=-2\n'
custom=factory('',Range,defaults,fs)
assert(custom.get(a).maxRangeBonusPercent==150 and custom.get(a).maxChestBonusSlots==0)
print('PASS: legacy total migration, default inheritance, canonical precedence, +50..+300 display, chest cap 0..50 in whole slots')

-- Older world sections preserve their explicit growth and cap independently.
-- Saving adds the current Palbox defaults without erasing either range choice.
local function lines(text) local n=0 for _ in text:gmatch('[^\n]+') do n=n+1 end return n end
local saved=files['world-settings.ini']
files['world-settings.ini']='['..a..']\ngrowthPercentPerLevel=5\nmaxRangeBonusPercent=80\nmaxChestBonusSlots=12\n'
    ..'['..b..']\ngrowthPercentPerLevel=0\nmaxRangeBonusPercent=100\nmaxChestBonusSlots=24\n'
local old=factory('',Range,defaults,fs)
local read=old.get(a)
assert(read.maxRangeBonusPercent==80 and read.maxChestBonusSlots==12 and read.growthPercentPerLevel==5,'old section: growth preserved')
assert(old.get(b).growthPercentPerLevel==0 and old.get(b).maxChestBonusSlots==24,'old section with growth 0: range stays off, chests stay')
assert(old.get(nil).maxRangeBonusPercent==100,'worlds without a section follow the defaults')
local third=string.rep('C',32)
old.save(third,{maxRangeBonusPercent=40,maxChestBonusSlots=5})
local text=files['world-settings.ini']
assert(text:find('growthPercentPerLevel',1,true),'the rate is persisted with its cap')
assert(text:find('['..b..']\ngrowthPercentPerLevel=0\nmaxRangeBonusPercent=100\nmaxChestBonusSlots=24\nchestStartLevel=1\n',1,true),'the world that was off is written off, its chest rule kept')
assert(text:find('['..a..']\ngrowthPercentPerLevel=5\nmaxRangeBonusPercent=80\nmaxChestBonusSlots=12\n',1,true))
assert(lines(text)==1+3*17,'one comment line and seventeen lines per section, got '..lines(text))
old=factory('',Range,{maxRangeBonusPercent=250,maxChestBonusSlots=20},fs)
assert(old.get(b).growthPercentPerLevel==0,'a world that was off stays off after the rewrite, whatever the default')
assert(old.get(a).maxRangeBonusPercent==80 and old.get(third).maxRangeBonusPercent==40)
-- Growth 0 switches off the legacy total as well, and a saved-again world stays off.
files['world-settings.ini']='['..a..']\ngrowthPercentPerLevel=0\nmaxRangePercent=175\n'
old=factory('',Range,defaults,fs)
assert(old.get(a).growthPercentPerLevel==0 and old.get(a).maxChestBonusSlots==18)
old.save(a,old.get(a))
assert(files['world-settings.ini']:find('growthPercentPerLevel=0\n',1,true) and files['world-settings.ini']:find('maxRangeBonusPercent=75\n',1,true))
assert(factory('',Range,defaults,fs).get(a).growthPercentPerLevel==0,'saving an off world again keeps it off')
-- Existing explicit gains remain independent of their caps.
files['world-settings.ini']='['..a..']\ngrowthPercentPerLevel=20\nmaxRangeBonusPercent=100\nmaxChestBonusSlots=20\n'
assert(factory('',Range,defaults,fs).get(a).maxRangeBonusPercent==100)
local shipped=dofile(root..'config.lua')
assert(shipped.growthPercentPerLevel==4 and shipped.maxRangeBonusPercent==100 and shipped.maxChestBonusSlots==25)
for growth,expected in pairs({[4]=100,[5]=100,[0]=100}) do
    local config=load('return {growthPercentPerLevel='..growth..',maxRangeBonusPercent=100,maxChestBonusSlots=20,resetToVanilla=false}')()
    local fromOld=factory('',Range,config,fs)
    files['world-settings.ini'],files['world-settings.ini.bak']=nil,nil
    assert(fromOld.get(nil).maxRangeBonusPercent==expected and fromOld.get(nil).growthPercentPerLevel==growth,'independent config.lua growth '..growth)
    -- A 0.2.4 config.lua, kept on update, keeps its rule: 20 rounds to 18, from level 1.
    assert(fromOld.get(a).maxRangeBonusPercent==expected and fromOld.get(a).maxChestBonusSlots==18 and fromOld.get(a).chestStartLevel==1)
    files['world-settings.ini']='['..a..']\nmaxRangeBonusPercent=70\nmaxChestBonusSlots=20\n'
    assert(factory('',Range,config,fs).get(a).maxRangeBonusPercent==70,'a world that saved its own cap keeps it')
    assert(factory('',Range,config,fs).get(b).maxRangeBonusPercent==expected)
end
files['world-settings.ini']=saved
print('PASS: legacy world/config growth is preserved, growth 0 stays off, sections persist all thirteen current settings')

W.setup(menu,a,false)
W.change(panel.children[2],0);W.change(panel.children[3],0)
for _,i in ipairs({2,3}) do
    assert(panel.children[i].WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='Off')
end
W.saved(outer,true);W.setup(menu,a,false)
assert(store.get(a).maxRangeBonusPercent==0 and store.get(a).maxChestBonusSlots==0)
assert(panel.children[2].value==0 and panel.children[3].value==0,'disabled caps persist on reopen')
print('PASS: both caps explicitly display Off at zero and persist independently')

W.setup(menu,a,false)
do
    local torch=panel.children[8]
    local function torchText() return torch.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text end
    assert(torch.value==350 and torchText()=='+350%')
    W.change(torch,0);assert(torchText()=='Off','torch 0 shows Off')
    W.saved(outer,true);W.setup(menu,a,false);torch=panel.children[8]
    assert(E.settings.get(a).maxTorchBonusPercent==0 and torch.value==0,'torch Off persists on reopen')
    assert(E.settings.get(b).maxTorchBonusPercent==350,'other worlds keep their torch cap')
    W.change(torch,1000);assert(torchText()=='+1000%');W.saved(outer,true)
    assert(E.settings.get(a).maxTorchBonusPercent==1000)
    W.setup(menu,a,false);torch=panel.children[8]
    W.change(torch,350);W.saved(outer,true)
    assert(E.settings.get(a).maxTorchBonusPercent==350)
end
print('PASS: torch slider shows Off at zero, +% at the limit and persists per world')

W.setup(menu,a,false)
do
    local exp=panel.children[10]
    local function expText() return exp.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text end
    assert(exp.value==150 and expText()=='+150%','the Pal EXP slider, at its +150% default')
    W.change(exp,0);assert(expText()=='Off','Pal EXP 0 shows Off')
    W.saved(outer,true);W.setup(menu,a,false);exp=panel.children[10]
    assert(E.settings.get(a).maxPalExpBonusPercent==0 and exp.value==0,'Pal EXP Off persists on reopen')
    assert(E.settings.get(b).maxPalExpBonusPercent==150,'other worlds keep their Pal EXP cap')
    W.change(exp,352.4);assert(expText()=='+350%','a drag past the limit stops at +350%');W.saved(outer,true)
    assert(E.settings.get(a).maxPalExpBonusPercent==350)
    W.setup(menu,a,false);exp=panel.children[10]
    W.change(exp,73);assert(E.settings.get(a).maxPalExpBonusPercent==350,'drag is draft only')
    assert(expText()=='+75%','the slider snaps to steps of 5');W.saved(outer,true)
    assert(E.settings.get(a).maxPalExpBonusPercent==75)
    W.setup(menu,a,false);exp=panel.children[10]
    W.change(exp,70);W.saved(outer,true)
    assert(E.settings.get(a).maxPalExpBonusPercent==70)
end
print('PASS: Pal EXP slider shows Off at zero, +350% at the limit, steps of 5 and persists per world')

W.setup(menu,a,false)
do
    local row=panel.children[12]
    local function shown() return row.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text end
    assert(row.value==350 and shown()=='+350%','the structure health slider, at its +350% default')
    W.change(row,0);assert(shown()=='Off','structure health 0 shows Off')
    W.saved(outer,true);W.setup(menu,a,false);row=panel.children[12]
    assert(E.settings.get(a).maxStructureHealthBonusPercent==0 and row.value==0,'structure health Off persists on reopen')
    assert(E.settings.get(b).maxStructureHealthBonusPercent==350,'other worlds keep their structure health cap')
    W.change(row,1003);assert(shown()=='+1000%','a drag past the limit stops at +1000%');W.saved(outer,true)
    assert(E.settings.get(a).maxStructureHealthBonusPercent==1000)
    W.setup(menu,a,false);row=panel.children[12]
    W.change(row,347);assert(shown()=='+350%','the slider snaps to steps of 10');W.saved(outer,true)
    assert(E.settings.get(a).maxStructureHealthBonusPercent==350)
end
print('PASS: structure health slider shows Off at zero, +1000% at the limit, steps of 10 and persists per world')

local slider=panel.children[2].WBP_OptionSettings_ListContentSlider
slider.BP_PalTextBlock_Value:SetText('0')
W.sliderUpdated(slider)
assert(slider.BP_PalTextBlock_Value.text=='Off','native numeric rewrite must not erase Off')
W.change(panel.children[2],65);slider.BP_PalTextBlock_Value:SetText('65');W.sliderUpdated(slider)
assert(slider.BP_PalTextBlock_Value.text=='+65%','native numeric rewrite must not erase the range bonus notation')
W.sliderUpdated(obj('unowned slider'))
menu.alive=false;W.refresh();slider.BP_PalTextBlock_Value:SetText('native');W.sliderUpdated(slider)
assert(slider.BP_PalTextBlock_Value.text=='native','cleanup releases slider ownership')
print('PASS: native post-notification rewrites, keyboard/mouse repaint, unowned slider isolation and cleanup')

-- The slider maxima are the shared limits, not copies of them.
-- The cleanup test above closed the menu; reopen it, which builds a fresh row group.
menu.alive=true;W.setup(menu,a,false)
-- The fresh group is the last sixteen rows of the panel; k counts from 1 within it.
local function nth(k) return panel.children[#panel.children-16+k] end
local rows={nth(2),nth(3),nth(5),nth(6)}
local torchRow=nth(8)
local expRow=nth(10)
local structureRow=nth(12)
assert(structureRow.max==Range.limits.maxStructureHealthBonusPercent and structureRow.min==0 and structureRow.OverrideSliderStepValue==10 and structureRow.value==350)
assert(structureRow.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='+350%' and structureRow.tip==Texts.get(language).structureCapTip)
assert(expRow.max==Range.limits.maxPalExpBonusPercent and expRow.min==0 and expRow.OverrideSliderStepValue==5 and expRow.value==70)
assert(expRow.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='+70%' and expRow.tip==Texts.get(language).palExpCapTip)
assert(torchRow.max==Range.limits.maxTorchBonusPercent and torchRow.min==0 and torchRow.OverrideSliderStepValue==10 and torchRow.value==350)
assert(torchRow.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text=='+350%' and torchRow.tip==Texts.get(language).torchCapTip)
assert(rows[1].max==Range.limits.maxRangeBonusPercent and rows[2].max==Range.limits.maxChestBonusSlots,'slider maxima equal Range.limits')
-- One source: with the chest limit raised in a fresh copy of the modules, settings and slider follow.
local raised=dofile(root..'src/range.lua')
raised.limits.maxChestBonusSlots=56
assert(raised.settings({maxChestBonusSlots=56}).maxChestBonusSlots==56 and raised.settings({maxChestBonusSlots=57}).maxChestBonusSlots==56)
assert(Range.settings({maxChestBonusSlots=55}).maxChestBonusSlots==50,'the unraised copy keeps its own limit')
local store2=factory('',raised,defaults,fs)
local panel2=obj('panel2',{children={}})
panel2.GetChildrenCount,panel2.GetChildAt,panel2.AddChild=panel.GetChildrenCount,panel.GetChildAt,panel.AddChild
local menu2=obj('menu2',{ScrollBox_DifficultySetting=panel2,
    WorldSettings_BaseCampWorkerNum=obj('nativeRow2',{OptionType=1}),GetOwningPlayer=function() end})
local outer2=obj('outer2',{WBP_Title_WorldSettings=menu2})
local W2=dofile(root..'src/world_settings.lua')(withUtil({range=raised,settings=store2,worldId=function() return a end,
    objects=E.objects,valid=E.valid,log=E.log,guard=E.guard,texts=E.texts,root=root}))
W2.setup(menu2,a,false)
assert(panel2.children[3].max==56,'slider maximum follows the raised limit')
W2.change(panel2.children[3],56);W2.saved(outer2,true)
assert(store2.get(a).maxChestBonusSlots==56,'a value up to the raised limit is saved')
assert(factory('',raised,defaults,fs).get(a).maxChestBonusSlots==56,'and read back')
print('PASS: slider maxima equal Range.limits and follow it from one source')

-- Start levels (2026-12-10): their place, display and persistence.
W.setup(menu,a,false)
do
    local function text(row) return row.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text end
    local chestStart,expStart=nth(4),nth(11)
    assert(chestStart.value==10 and text(chestStart)=='Lv 10' and chestStart.min==1 and chestStart.max==34,'chest start row')
    assert(chestStart.tip==Texts.get(language).chestStartTip and expStart.tip==Texts.get(language).palExpStartTip)
    assert(expStart.value==10 and text(expStart)=='Lv 10' and expStart.OverrideSliderStepValue==1,'Pal EXP start row')
    W.change(chestStart,15.4)
    W.saved(outer,true);W.setup(menu,a,false)
    local saved=store.get(a)
    assert(saved.chestStartLevel==15,'they persist')
    assert(store.get(b).chestStartLevel==10,'other worlds keep theirs')
    W.change(nth(4),10)
    W.saved(outer,true)
end
-- The Palbox, torch and structure health start levels: their place right after their own bonus, default,
-- display and persistence per world.
W.setup(menu,a,false)
do
    local function text(row) return row.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text end
    local want={{7,'palboxStartLevelTitle','palboxStartLevelTip',1},{9,'torchStartTitle','torchStartTip',5},
        {13,'structureStartTitle','structureStartTip',5}}
    for _,entry in ipairs(want) do
        local row=nth(entry[1])
        assert(row.value==entry[4] and text(row)=='Lv '..entry[4] and row.min==1 and row.max==34 and row.OverrideSliderStepValue==1,entry[2])
        assert(row.Text_OptionTitle.text==Texts.get(language)[entry[2]] and row.tip==Texts.get(language)[entry[3]],entry[2]..' texts')
    end
    assert(nth(6).Text_OptionTitle.text==Texts.get(language).palboxCapTitle and nth(8).Text_OptionTitle.text==Texts.get(language).torchCapTitle
        and nth(12).Text_OptionTitle.text==Texts.get(language).structureCapTitle,'each start row follows its own bonus')
    W.change(nth(7),12.4);W.change(nth(9),20);W.change(nth(13),99)
    W.saved(outer,true);W.setup(menu,a,false)
    local saved=store.get(a)
    assert(saved.palboxStartLevel==12 and saved.torchStartLevel==20 and saved.structureStartLevel==34,'they persist')
    assert(text(nth(7))=='Lv 12' and text(nth(13))=='Lv 34')
    local other=store.get(b)
    assert(other.palboxStartLevel==1 and other.torchStartLevel==5 and other.structureStartLevel==5,'other worlds keep theirs')
    W.change(nth(7),1);W.change(nth(9),5);W.change(nth(13),5)
    W.saved(outer,true)
end
print('PASS: start-level rows: Lv display, persistence per world')

-- Mouse floats round to the nearest whole slot.
W.setup(menu,a,false)
local function drag(index,value)
    W.change(rows[index],value);W.saved(outer,true)
    return store.get(a)
end
assert(drag(2,18.9999).maxChestBonusSlots==19,'18.9999 saves as 19')
assert(drag(2,18.4).maxChestBonusSlots==18,'18.4 saves as 18')
assert(drag(2,18.5).maxChestBonusSlots==19 and drag(2,40.4).maxChestBonusSlots==40 and drag(2,-0.4).maxChestBonusSlots==0)
assert(drag(2,20.9999).maxChestBonusSlots==21 and drag(2,25).maxChestBonusSlots==25,'any whole slot count, 25 included')
assert(drag(2,0.4999).maxChestBonusSlots==0 and drag(2,0.5).maxChestBonusSlots==1,'off-to-one midpoint')
assert(drag(1,64.6).maxRangeBonusPercent==65 and drag(1,64.4).maxRangeBonusPercent==64)
assert(drag(1,999).maxRangeBonusPercent==300 and drag(2,999).maxChestBonusSlots==50,'maxima still clamp')
do
-- An unreadable file: defaults, one log line, a retry only after five seconds, saved values return.
files['world-settings.ini']='['..a..']\nmaxRangeBonusPercent=9\n'
local unreadable,now,logged,opens=true,100,{},0
local readFs={rename=fs.rename,remove=fs.remove}
function readFs.open(path,mode)
    if mode=='r' and path=='world-settings.ini' then
        opens=opens+1
        if unreadable then return nil,'permission denied',13 end
    end
    return fs.open(path,mode)
end
store=factory('',Range,defaults,readFs,function(m)logged[#logged+1]=m end,function()return now end)
for _=1,5 do assert(store.get(a).maxRangeBonusPercent==100,'unreadable file gives config values') end
local staleDraft=store.get(a) -- what a World Settings menu opened now would hold
assert(#logged==1 and logged[1]:find('permission denied',1,true) and opens==1,'logged once, not retried at once')
assert(not pcall(store.save,a,defaults),'save refuses while the file cannot be read')
now=104;store.get(a);assert(opens==1 and #logged==1,'no retry before five seconds')
now=105;store.get(a);assert(opens==2 and #logged==1,'retried after the interval, not logged again')
unreadable=false;now=110
assert(store.get(a).maxRangeBonusPercent==9 and opens==3,'saved values return once readable')
for _=1,3 do store.get(a) end
assert(opens==3 and #logged==1,'a loaded file is not read again')
-- A draft taken while the file was unreadable holds config values. Saving it
-- after the recovery would replace this world's saved 9 by the default.
staleDraft.maxChestBonusSlots=30
local onDisk=files['world-settings.ini']
assert(not pcall(store.save,a,staleDraft),'saving stays refused for the session after a read failure')
assert(files['world-settings.ini']==onDisk and store.get(a).maxRangeBonusPercent==9,'the saved values are untouched')
-- A clock set back does not postpone the next attempt.
unreadable=true;now=1000;opens=0
store=factory('',Range,defaults,readFs,function()end,function()return now end)
store.get(a);assert(opens==1)
now=400;store.get(a);assert(opens==2,'a clock set back retries at once')
now=402;store.get(a);assert(opens==2,'then the five-second interval applies again')
now=405;store.get(a);assert(opens==3)
unreadable=false
-- A missing file stays silent and is not retried.
files['world-settings.ini'],files['world-settings.ini.bak']=nil,nil
opens,logged=0,{}
store=factory('',Range,defaults,readFs,function(m)logged[#logged+1]=m end,function()return now end)
for _=1,3 do now=now+60;assert(store.get(a).maxRangeBonusPercent==100) end
assert(#logged==0 and opens==1,'missing file: silent and read once')
end
print('PASS: range slider rounds to whole percents, chest slider rounds to whole slots')

-- The two rows, their tooltips and Off are shown in the game's language.
do
    local french=Texts.get('fr')
    language='fr'
    W.setup(menu,a,false)
    -- Earlier blocks rebuilt the rows; the live pair is the last one in this mock's panel.
    local range,chest=nth(2),nth(3)
    local function shown(row) return row.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value.text end
    assert(range.Text_OptionTitle.text==french.rangeCapTitle and range.tip==french.rangeCapTip)
    assert(chest.Text_OptionTitle.text==french.chestCapTitle and chest.tip==french.chestCapTip)
    assert(french.rangeCapTitle=='Growing Grounds : bonus de rayon maximal' and french.off=='Désactivé')
    W.change(range,0);W.change(chest,0)
    assert(shown(range)=='Désactivé' and shown(chest)=='Désactivé')
    W.change(range,65);W.change(chest,7)
    assert(shown(range)=='+65%' and shown(chest)=='+7 emplacements')
    -- A language changed while the menu is open is followed at the next paint.
    language='ko'
    W.change(range,0)
    assert(range.Text_OptionTitle.text==Texts.get('ko').rangeCapTitle and shown(range)==Texts.get('ko').off)
    language='en'
    W.setup(menu,a,false)
    assert(range.Text_OptionTitle.text=='Growing Grounds: Maximum range bonus' and chest.tip==Texts.get('en').chestCapTip)
    assert(logs[#logs]=='World Settings: range growth/cap, chest cap/start level, Palbox start/total/start level, torch cap/start level, Pal EXP cap/start level, structure health cap/start level and base colours/glyphs sliders ready','the log stays in English')
end
print('PASS: World Settings rows, tooltips and Off follow the game language')

-- Start/end sliders enforce a consistent pair and only commit on native save.
W.setup(menu,a,false)
local start,pages=nth(5),nth(6)
assert(start.min==1 and start.max==96 and pages.min==1 and pages.max==96)
assert(start.OverrideSliderStepValue==1 and pages.OverrideSliderStepValue==1)
local before=E.settings.get(a)
W.change(start,1);W.change(pages,16)
assert(E.settings.get(a).startingPalboxBoxes==before.startingPalboxBoxes)
W.saved(outer,true)
local persisted=factory('',Range,defaults,fs).get(a)
assert(persisted.startingPalboxBoxes==1 and persisted.maxPalboxBoxes==16)
W.change(start,24);assert(pages.value==24,'raising start raises the maximum')
W.change(pages,8);assert(start.value==8,'lowering maximum lowers the start')
W.setup(menu,a,false);assert(start.value==1 and pages.value==16,'cancel restores both')
W.change(start,0);W.change(pages,0);W.saved(outer,true)
assert(E.settings.get(a).startingPalboxBoxes==1 and E.settings.get(a).maxPalboxBoxes==1)
assert(E.settings.get(b).maxPalboxBoxes==64,'other worlds retain their cap')
files['world-settings.ini']='['..a..']\nmaxPalboxBonusPages=16\n'
local migrated=factory('',Range,{startingPalboxBoxes=8,maxPalboxBoxes=64},fs)
assert(migrated.get(a).startingPalboxBoxes==32 and migrated.get(a).maxPalboxBoxes==48)
migrated.save(a,migrated.get(a))
assert(not files['world-settings.ini']:find('maxPalboxBonusPages',1,true))
assert(factory('',Range,defaults,fs).get(a).maxPalboxBoxes==48,'migration happens once')
print('PASS: Palbox start/total sliders, coupled bounds, draft/cancel, atomic persistence and legacy world migration')

-- Rate and cap are separate controls: editing/disabling one preserves the other.
W.setup(menu,a,false)
local growth,cap=nth(1),nth(2)
W.change(cap,140);W.change(growth,4);W.saved(outer,true)
assert(E.settings.get(a).growthPercentPerLevel==4 and E.settings.get(a).maxRangeBonusPercent==140)
W.change(growth,0);W.saved(outer,true)
assert(E.settings.get(a).growthPercentPerLevel==0 and E.settings.get(a).maxRangeBonusPercent==140)
W.change(growth,7);W.change(cap,0);W.saved(outer,true)
assert(E.settings.get(a).growthPercentPerLevel==7 and E.settings.get(a).maxRangeBonusPercent==0)
assert(growth.min==0 and growth.max==20 and growth.OverrideSliderStepValue==1)
W.change(growth,999);W.setup(menu,a,false)
assert(growth.value==7,'cancel preserves the stored rate')
print('PASS: independent per-upgrade gain/cap sliders, zero, bounds and cancel')

-- The GG group goes after every native row: no native row is ever taken out and added back
-- (Random Pal Mode lost its options that way). Native identities, values, order and styles stay.
local ordered=obj('ordered',{children={},adds=0})
ordered.GetChildrenCount,ordered.GetChildAt=panel.GetChildrenCount,panel.GetChildAt
function ordered:AddChild(row)
    self.adds=self.adds+1;self.children[#self.children+1]=row;row.parent=self
    local slot={Padding={Left=0,Top=0,Right=0,Bottom=0},HorizontalAlignment=0,VerticalAlignment=0}
    function slot:SetPadding(v) self.Padding=v end
    function slot:SetHorizontalAlignment(v) self.HorizontalAlignment=v end
    function slot:SetVerticalAlignment(v) self.VerticalAlignment=v end
    row.Slot=slot
    function row:RemoveFromParent()
        for i,c in ipairs(self.parent.children) do if c==self then table.remove(self.parent.children,i);break end end
    end
    return slot
end
local worker=obj('nativeWorkers',{pending=15,OptionType=1})
local building=obj('nativeBuilding',{pending=444})
local caution=obj('Overlay_Caution_Building')
local random=obj('nativeRandom',{pending=12345})
local travel=obj('nativeTravel',{pending=false})
for _,row in ipairs({worker,building,caution,random,travel}) do
    local slot=ordered:AddChild(row);slot:SetPadding({Left=31,Top=7,Right=29,Bottom=12})
    slot:SetHorizontalAlignment(2);slot:SetVerticalAlignment(1)
end
local menu3=obj('menu3',{ScrollBox_DifficultySetting=ordered,WorldSettings_BaseCampWorkerNum=worker,
    WorldSettings_MaxBuildingLimitNum=building,GetOwningPlayer=function() end})
local before=E.settings.get(a).growthPercentPerLevel
W.setup(menu3,a,false)
assert(#ordered.children==21)
assert(ordered.children[1]==worker and ordered.children[2]==building and ordered.children[3]==caution)
assert(ordered.children[4]==random and ordered.children[5]==travel,'native rows keep their places')
local titles={'rangeGrowthTitle','rangeCapTitle','chestCapTitle','chestStartTitle','palboxStartTitle','palboxCapTitle',
    'palboxStartLevelTitle','torchCapTitle','torchStartTitle','palExpCapTitle','palExpStartTitle','structureCapTitle',
    'structureStartTitle','baseColorsTitle','colorResearchTitle','baseGlyphsTitle'}
for i,key in ipairs(titles) do
    assert(ordered.children[5+i].Text_OptionTitle.text==Texts.get(language)[key],'row '..(5+i)..' is '..key)
end
assert(ordered.adds==21,'each native row added once, by the game: none taken out and added back')
assert(random.pending==12345 and travel.pending==false and building.pending==444)
assert(random.Slot.Padding.Left==31 and random.Slot.Padding.Bottom==12 and random.Slot.HorizontalAlignment==2)
assert(travel.Slot.VerticalAlignment==1)
local adds=ordered.adds
W.setup(menu3,a,false);assert(ordered.adds==adds,'reopening never reparents an already positioned group')
W.change(ordered.children[6],6);assert(ordered.adds==adds,'slider changes never rebuild native rows')
assert(E.settings.get(a).growthPercentPerLevel==before,'layout and draft changes do not save')
print('PASS: group after the native rows; no native row moved; draft values and style preserved; no repeat reparenting')

-- Setup may arrive before the reflected panel, example or row asset is ready.
-- The ordinary reconciliation must complete the same draft without reopening.
for _,missing in ipairs({'panel','example','class'}) do
    local latePanel=obj('late-panel-'..missing,{children={}})
    latePanel.GetChildrenCount,latePanel.GetChildAt,latePanel.AddChild=
        panel.GetChildrenCount,panel.GetChildAt,panel.AddChild
    local example=obj('late-example-'..missing,{OptionType=1})
    local lateMenu=obj('late-menu-'..missing,{ScrollBox_DifficultySetting=latePanel,
        WorldSettings_BaseCampWorkerNum=example,GetOwningPlayer=function() end})
    local delayed=missing=='panel' and latePanel or missing=='example' and example or objects[rowPath]
    delayed.alive=false
    W.setup(lateMenu,a,false)
    assert(#latePanel.children==0)
    delayed.alive=true
    W.refresh()
    assert(#latePanel.children==16,'late '..missing..' retries without reopening the menu')
    local count=#latePanel.children
    W.refresh();assert(#latePanel.children==count,'reconciliation does not duplicate rows')
end
print('PASS: late panel/example/class complete setup through ordinary reconciliation')

local removed=ordered.children[7]
removed:RemoveFromParent()
W.change(ordered.children[6],7)
assert(#ordered.children==21 and ordered.children[7]~=removed)
assert(ordered.children[7].Text_OptionTitle.text==Texts.get(language).rangeCapTitle,
    'a recreated setting returns to its place in the group')
assert(ordered.children[4]==random and ordered.children[5]==travel,
    'repair never moves a native row')
local repaired=ordered.children[7]
local capBefore=repaired.value
W.change(removed,250)
assert(repaired.value==capBefore,'events from a detached old setting cannot change the current draft')
print('PASS: reconstructed settings retain group placement')

-- Persistence is a compatibility surface: preserve byte order, precision and
-- blank lines while obtaining the canonical field list from the shared module.
do
    local previous=files
    files={}
    local current={chestStartLevel=10,palExpStartLevel=10,palboxStartLevel=1,torchStartLevel=5,structureStartLevel=5} -- a config.lua of this version names them all
    local canonical=factory('',Range,current,fs)
    canonical.save(b,{})
    canonical.save(a,{growthPercentPerLevel=0.125,maxRangeBonusPercent=57.3,
        maxChestBonusSlots=40,startingPalboxBoxes=8,maxPalboxBoxes=64,unknownSetting=999})
    local expected='; Growing Grounds per-world settings. Keep when updating.\n\n'
        ..'['..a..']\ngrowthPercentPerLevel=0.125\nmaxRangeBonusPercent=57.3\n'
        ..'maxChestBonusSlots=42\nchestStartLevel=1\nstartingPalboxBoxes=8\nmaxPalboxBoxes=64\npalboxStartLevel=1\nmaxTorchBonusPercent=350\ntorchStartLevel=5\nmaxPalExpBonusPercent=150\npalExpStartLevel=10\n'
        ..'maxStructureHealthBonusPercent=350\nstructureStartLevel=5\nbaseColors=1\ncolorResearch=1\nbaseGlyphs=1\n\n'
        ..'['..b..']\ngrowthPercentPerLevel=4\nmaxRangeBonusPercent=100\n'
        ..'maxChestBonusSlots=25\nchestStartLevel=10\nstartingPalboxBoxes=32\nmaxPalboxBoxes=64\npalboxStartLevel=1\nmaxTorchBonusPercent=350\ntorchStartLevel=5\nmaxPalExpBonusPercent=150\npalExpStartLevel=10\n'
        ..'maxStructureHealthBonusPercent=350\nstructureStartLevel=5\nbaseColors=1\ncolorResearch=1\nbaseGlyphs=1\n'
    assert(files['world-settings.ini']==expected,'canonical serialization changed bytes')
    files['world-settings.ini']=expected..'unknownSetting=999\n'
    local loaded=factory('',Range,current,fs)
    assert(loaded.get(a).growthPercentPerLevel==0.125 and loaded.get(b).unknownSetting==nil)
    loaded.save(b,loaded.get(b))
    assert(files['world-settings.ini']==expected,'canonical read/write must preserve format and ignore unknown fields')
    files=previous
end
print('PASS: canonical world settings retain exact ordering, precision, spacing, defaults and unknown-key rejection')

-- A world saved by 0.2.4 (caps, no start levels) keeps its rule from level 1; a new world starts at 10.
do
    local previous=files
    files={['world-settings.ini']='['..a..']\nmaxChestBonusSlots=18\nmaxPalExpBonusPercent=70\n'}
    local old=factory('',Range,defaults,fs)
    local got=old.get(a)
    assert(got.chestStartLevel==1 and got.palExpStartLevel==1 and got.maxChestBonusSlots==18 and got.maxPalExpBonusPercent==70,'0.2.4 world: from level 1')
    assert(old.get(b).chestStartLevel==10 and old.get(b).palExpStartLevel==10,'a world without a section: the new defaults')
    old.save(a,got)
    assert(factory('',Range,defaults,fs).get(a).chestStartLevel==1,'saved again: still from level 1')
    files={['world-settings.ini']='['..a..']\nmaxChestBonusSlots=18\nchestStartLevel=12\n'}
    got=factory('',Range,defaults,fs).get(a)
    assert(got.chestStartLevel==12 and got.palExpStartLevel==10,'an explicit start wins; no EXP cap saved: the default start')
    files=previous
end
print('PASS: 0.2.4 world sections keep their caps from level 1; new worlds start at level 10')

-- A config.lua kept from 0.2.4 (PK, 2026-12-10: "Will their config retain?"): an update must neither take
-- chest slots away nor add any. Its caps keep their rule: from level 1, chest caps in steps of 6.
do
    local previous=files
    files={}
    local old024={growthPercentPerLevel=4,maxRangeBonusPercent=100,maxChestBonusSlots=18,maxPalExpBonusPercent=70}
    local kept=factory('',Range,old024,fs)
    local policy=kept.get(a)
    assert(policy.chestStartLevel==1 and policy.maxChestBonusSlots==18,'a 0.2.4 config.lua: chests from level 1')
    assert(policy.palExpStartLevel==1 and policy.maxPalExpBonusPercent==70,'and Pal EXP from level 1')
    for level=1,35 do
        -- The 0.2.4 schedule: 18 slots spread over the 34 upgrades, halves rounded up.
        local before=math.floor((2*18*(level-1)+34)/68)
        assert(Range.storageBonus(level,policy,35)==before,'level '..level..': the same slots as 0.2.4')
    end
    assert(Range.storageBonus(2,policy,35)==1 and Range.storageBonus(10,policy,35)==5
        and Range.storageBonus(24,policy,35)==12 and Range.storageBonus(35,policy,35)==18,'1, 5, 12 and 18 as before')
    assert(factory('',Range,{maxChestBonusSlots=20},fs).get(a).maxChestBonusSlots==18,'20 still means 18')
    assert(factory('',Range,{maxChestBonusSlots=40},fs).get(a).maxChestBonusSlots==42,'40 still means 42')
    assert(factory('',Range,{maxChestBonusSlots=50},fs).get(a).maxChestBonusSlots==42,'0.2.4 clamped 50 to 42: still 42, not the new limit')
    -- Older still (0.2.3: no EXP line) or hand-edited: what 0.2.4 made of it, 18 slots and +70% from level 1.
    local old023=factory('',Range,{maxChestBonusSlots=18,maxTorchBonusPercent=350},fs).get(a)
    assert(old023.maxPalExpBonusPercent==70 and old023.palExpStartLevel==1,'a 0.2.3 config.lua: +70% EXP from level 1, as 0.2.4 gave it')
    local empty=factory('',Range,{},fs).get(a)
    assert(empty.maxChestBonusSlots==18 and empty.chestStartLevel==1 and empty.maxPalExpBonusPercent==70 and empty.palExpStartLevel==1,
        'a config.lua naming no start level and no cap: the 0.2.4 defaults')
    for _,bad in ipairs({'40',0/0,math.huge,-math.huge}) do
        local got=factory('',Range,{maxChestBonusSlots=bad,maxPalExpBonusPercent=bad},fs).get(a)
        assert(got.maxChestBonusSlots==18 and got.chestStartLevel==1 and got.maxPalExpBonusPercent==70,
            'an unreadable 0.2.4 cap takes the 0.2.4 default: '..tostring(bad))
    end
    -- The shipped file names both start levels, so a new installation takes the new rule.
    local shipped=dofile(root..'config.lua')
    assert(shipped.chestStartLevel==10 and shipped.palExpStartLevel==10,'the shipped config.lua names both start levels')
    local fresh=factory('',Range,shipped,fs).get(a)
    assert(fresh.chestStartLevel==10 and fresh.maxChestBonusSlots==25 and fresh.palExpStartLevel==10 and fresh.maxPalExpBonusPercent==150)
    assert(Range.storageBonus(10,fresh,35)==0 and Range.storageBonus(11,fresh,35)==1 and Range.storageBonus(24,fresh,35)==14
        and Range.storageBonus(35,fresh,35)==25,'25 slots from level 10: 0, 1, 14, 25')
    -- A world saved with the new rule keeps it under an old config.lua, and the reverse.
    kept.save(a,fresh)
    assert(factory('',Range,old024,fs).get(a).chestStartLevel==10,'a new world section wins over an old config.lua')
    assert(factory('',Range,old024,fs).get(b).chestStartLevel==1,'other worlds follow the old config.lua')
    files=previous
end
print('PASS: a 0.2.4 config.lua keeps its chest schedule level by level (20 -> 18, 40 -> 42); the shipped one starts at 10')

-- The Palbox, torch and structure health start levels came later: a file without one keeps that bonus's
-- old rule, start 1, so an update never changes an existing world (PK, 2026-12-11).
do
    local previous=files
    local function fresh(text,config) files={['world-settings.ini']=text};return factory('',Range,config or defaults,fs) end
    local caps='maxTorchBonusPercent=350\nmaxStructureHealthBonusPercent=350\nstartingPalboxBoxes=32\nmaxPalboxBoxes=64\n'
    -- A world section saved before them, with or without the first two start levels.
    for _,head in ipairs({'','chestStartLevel=10\npalExpStartLevel=10\n'}) do
        local got=fresh('['..a..']\n'..head..caps).get(a)
        assert(got.palboxStartLevel==1 and got.torchStartLevel==1 and got.structureStartLevel==1,'an older world section: start 1 for each')
        for level=1,35 do
            assert(Range.torchBonus(level,got.maxTorchBonusPercent,35,got.torchStartLevel)==math.floor((2*350*level+35)/70),'torch as 0.2.4, level '..level)
            assert(Range.structureHealthBonus(level,got.maxStructureHealthBonusPercent,35,got.structureStartLevel)==10*level,'structure as 0.2.4, level '..level)
            assert(Range.palboxTotal(level,got,35)==32+math.floor((2*32*(level-1)+34)/68),'Palbox as 0.2.4, level '..level)
        end
    end
    -- Each bonus is judged on its own cap: a section naming only the torch cap keeps only the torch rule.
    local got=fresh('['..a..']\nmaxTorchBonusPercent=200\n').get(a)
    assert(got.torchStartLevel==1 and got.maxTorchBonusPercent==200)
    assert(got.structureStartLevel==5 and got.palboxStartLevel==1,'a bonus the section does not name follows the installation')
    got=fresh('['..a..']\nmaxStructureHealthBonusPercent=100\nmaxPalboxBonusPages=10\n').get(a)
    assert(got.structureStartLevel==1 and got.palboxStartLevel==1 and got.torchStartLevel==5)
    -- A start the section names wins; saving writes every start level.
    local store3=fresh('['..a..']\n'..caps..'torchStartLevel=9\nstructureStartLevel=7\npalboxStartLevel=3\n')
    got=store3.get(a)
    assert(got.torchStartLevel==9 and got.structureStartLevel==7 and got.palboxStartLevel==3,'explicit starts win')
    store3.save(b,store3.get(nil))
    local text=files['world-settings.ini']
    assert(text:find('torchStartLevel=5\n',1,true) and text:find('structureStartLevel=5\n',1,true) and text:find('palboxStartLevel=1\n',1,true),'saved with every start level')
    -- A config.lua kept from before them (even one that names the first two start levels): start 1.
    for _,config in ipairs({{maxTorchBonusPercent=350,maxStructureHealthBonusPercent=350,startingPalboxBoxes=32,maxPalboxBoxes=64},
            {chestStartLevel=10,palExpStartLevel=10,maxTorchBonusPercent=350},{}}) do
        local policy=fresh('',config).get(a)
        assert(policy.palboxStartLevel==1 and policy.torchStartLevel==1 and policy.structureStartLevel==1,'an older config.lua: start 1')
    end
    local kept=fresh('',{chestStartLevel=10,palExpStartLevel=10})
    assert(kept.get(a).chestStartLevel==10 and kept.get(a).torchStartLevel==1,'the first two start levels are left alone')
    -- The shipped config.lua names all three with the new defaults.
    local shipped=dofile(root..'config.lua')
    assert(shipped.palboxStartLevel==1 and shipped.torchStartLevel==5 and shipped.structureStartLevel==5)
    local policy=fresh('',shipped).get(a)
    assert(policy.palboxStartLevel==1 and policy.torchStartLevel==5 and policy.structureStartLevel==5)
    assert(Range.torchBonus(5,policy.maxTorchBonusPercent,35,policy.torchStartLevel)==0
        and Range.torchBonus(35,policy.maxTorchBonusPercent,35,policy.torchStartLevel)==350,'torches from level 5')
    -- A new world section wins over an older config.lua.
    local old=fresh('['..a..']\n'..caps..'torchStartLevel=5\n',{maxTorchBonusPercent=350})
    assert(old.get(a).torchStartLevel==5 and old.get(b).torchStartLevel==1)
    files=previous
end
print('PASS: a file without the Palbox, torch or structure health start level keeps start 1; the shipped config.lua names 1, 5 and 5')

do
    -- GG's values with a unit ran over the slider (PK, 15 Dec 2026): once the rows are laid out, every GG value text moves
    -- left by one amount, from the widest value a row can show in this language. Mock layout: the value text at X 0, the
    -- slider at X 50 (both left anchored), 10 px a character once laid out.
    local timers, laidOut, CHAR, measured, n = {}, false, 10, {}, 0
    ExecuteInGameThreadWithDelay = function(_, fn) timers[#timers+1] = fn end
    local function run() local list = timers; timers = {}; for _, fn in ipairs(list) do fn() end end
    local anchorX = 0
    local function slot(x)
        n = n + 1
        local s = obj('slot'..n, {})
        s.IsA = function(_, class) return class == '/Script/UMG.CanvasPanelSlot' end
        s.GetPosition = function() return {X = x, Y = 0} end
        s.GetAlignment = function() return {X = 0, Y = 0.5} end
        s.GetSize = function() return {X = 360, Y = 30} end
        s.GetAnchors = function() return {Minimum = {X = x == 0 and 0 or anchorX, Y = 0}, Maximum = {X = 0, Y = 0}} end
        return s
    end
    local library = objects['/Script/UMG.Default__WidgetBlueprintLibrary']
    local nativeCreate = library.Create
    library.Create = function()
        nextRow = nextRow + 1
        local text = obj('value'..nextRow, {Slot = slot(0)})
        text.SetText = function(self, v) self.text = v end
        text.ForceLayoutPrepass = function() end
        text.GetDesiredSize = function(self)
            measured[self.text] = true
            return {X = laidOut and #self.text * CHAR or 0, Y = 20}
        end
        text.SetRenderTranslation = function(self, v) self.shift = v end
        return obj('row'..nextRow, {Text_OptionTitle = {SetText = function(self, v) self.text = v end},
            SetToolTipText = function(self, v) self.tip = v end,
            WBP_OptionSettings_ListContentSlider = obj('box'..nextRow, {BP_PalTextBlock_Value = text, Slider = obj('bar'..nextRow, {Slot = slot(50)})}),
            SetupIntValue = function(self, v, min, max) self.value = v; self.min = min; self.max = max end})
    end
    local function screen(name)
        local rows = obj('panel'..name, {children = {}})
        function rows:GetChildrenCount() return #self.children end
        function rows:GetChildAt(i) return self.children[i + 1] end
        function rows:AddChild(row) self.children[#self.children + 1] = row; return {SetPadding = function() end} end
        return obj('menu'..name, {ScrollBox_DifficultySetting = rows, WorldSettings_BaseCampWorkerNum = obj('native'..name, {OptionType = 1}),
            GetOwningPlayer = function() end}), rows
    end
    local function value(row) return row.WBP_OptionSettings_ListContentSlider.BP_PalTextBlock_Value end
    local function longest()
        local most = 0
        for text in pairs(measured) do most = math.max(most, #text) end
        return most
    end
    logs = {}
    language = 'en'
    local V = dofile(root..'src/world_settings.lua')(withUtil(E))
    local m1, rows1 = screen('fit1')
    V.setup(m1, a, false)
    assert(#rows1.children == 16 and #timers == 1, 'one fit pass waits for the rows to be laid out')
    V.change(rows1.children[3], 30); V.change(rows1.children[3], 40)
    assert(#timers == 1, 'redrawing the rows does not stack fit passes')
    run()
    assert(#timers == 1 and value(rows1.children[1]).shift == nil, 'not laid out yet: nothing moves, the pass comes back')
    laidOut = true
    run()
    local chest = Texts.get('en').chestCapValue
    assert(measured[string.format(chest, 50)], "the chest row's widest value (its maximum) is measured")
    local shift = longest() * CHAR + 8 - 50
    assert(shift > 0, 'English values with a unit need room')
    for i = 1, 16 do
        local moved = value(rows1.children[i]).shift
        assert(moved and moved.X == -shift and moved.Y == 0, 'every GG value text moves by the same amount, row '..i)
    end
    assert(value(rows1.children[3]).text == string.format(chest, rows1.children[3].value), 'the measured row shows its own value again')
    assert(logs[#logs] == string.format('World Settings: value texts %.0f px left, clear of the sliders', shift))
    assert(#timers == 0, 'one fit per screen')
    V.change(rows1.children[3], 20); run()
    assert(#timers == 0 and value(rows1.children[3]).shift.X == -shift, 'a moved slider keeps the column')
    -- French values are longer: the column moves further.
    measured, language = {}, 'fr'
    local m2, rows2 = screen('fit2')
    V.setup(m2, a, false); run()
    local french = longest() * CHAR + 8 - 50
    assert(measured[string.format(Texts.get('fr').chestCapValue, 50)] and french > shift and value(rows2.children[1]).shift.X == -french,
        'French: '..french..' px')
    -- Short values fit: nothing moves.
    measured, language, CHAR = {}, 'en', 1
    local m3, rows3 = screen('fit3')
    V.setup(m3, a, false); run()
    assert(value(rows3.children[3]).shift.X == 0, 'values that fit stay in place')
    -- A layout not as expected (the slider on another anchor) moves nothing and says so.
    CHAR, anchorX = 10, 0.5
    local m4, rows4 = screen('fit4')
    V.setup(m4, a, false); run()
    assert(value(rows4.children[3]).shift == nil and logs[#logs] == 'World Settings: value texts left in place (the row layout is not the one expected)')
    -- A screen closed before the rows are laid out stops its pass.
    anchorX, laidOut = 0, false
    local m5, rows5 = screen('fit5')
    V.setup(m5, a, false); m5.alive = false; run()
    assert(#timers == 0 and value(rows5.children[3]).shift == nil, 'a closed screen stops its pass')
    library.Create, ExecuteInGameThreadWithDelay, language = nativeCreate, nil, 'en'
end
print('PASS: GG value texts move left as one column, by the widest value a row can show in its language, clear of the sliders')
