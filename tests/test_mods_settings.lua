local say=print -- the harness takes print over (the loader logs through it)
-- Growing Grounds' tab in the shared Mod Settings menu of the Settings window, through the real src/mods_settings.lua and the real
-- Scripts/mods_tab.lua on a fake engine that does what the game's Blueprints do (the harness below is Palished's, from its
-- tests/test_settings_tab.lua, read in the game's files on 2026-12-11), with the game's own classes held to the names of the
-- Blueprint dumps (tests/fixtures/game_widgets.lua: a name a class lacks gives a dead object in game, not nil).
-- Values come from the live config table and go to config.lua when the game applies.
local root=arg[1] or './'
local function withUtil(e) if not e.util then e.util=dofile(root..'src/util.lua')(e) end return e end   -- the shared helpers (src/util.lua) a module reads from its env
local SRC=root..'src/mods_settings.lua'
local TEXTS=dofile(root..'src/texts.lua')
local MODS=assert(io.open(root..'Scripts/mods_tab.lua')):read('a')
local SHIPPED=assert(io.open(root..'config.lua')):read('a')
local dir=os.tmpname();os.remove(dir);assert(os.execute('mkdir -p "'..dir..'/Scripts"'))
local function put(text) local f=assert(io.open(dir..'/config.lua','wb'));f:write(text);f:close() end
local function get() local f=io.open(dir..'/config.lua','rb');local t=f:read('a');f:close();return t end
do local f=assert(io.open(dir..'/Scripts/mods_tab.lua','wb'));f:write(MODS);f:close() end
-- The tab reads the crowd ladder and the localized shape labels from its own directory.
assert(os.execute('mkdir -p "'..dir..'/src"'))
for _,name in ipairs({'crowd_ladder.lua','shape_ui_texts.lua'}) do
    local input=assert(io.open(root..'src/'..name,'rb'))
    local f=assert(io.open(dir..'/src/'..name,'wb'))
    f:write(input:read('a'));f:close();input:close()
end
-- The game's classes take only their own names: a stand-in that declares, reads or writes any other capitalized name is a guess.
local gameNames=dofile(root..'tests/fixtures/game_widgets.lua')
local NATIVE={Slot=true,WidgetTree=true}
local unknownNames={}
local function strict(w,class)
    local names={}
    for _,list in ipairs({gameNames[class].variables,gameNames[class].functions,gameNames[class].inherited or {}}) do for _,k in ipairs(list) do names[k]=true end end
    local function foreign(k,v) return type(k)=='string' and k:match('^%u') and type(v)~='function' and not names[k] and not NATIVE[k] end
    for k,v in pairs(w) do assert(not foreign(k,v),class..' has no variable '..tostring(k)) end
    local mt=getmetatable(w) or {};local base=mt.__index
    mt.__index=function(t,k)
        if foreign(k) then unknownNames[#unknownNames+1]=class..'.'..k end
        if type(base)=='function' then return base(t,k) elseif base then return base[k] end
    end
    mt.__newindex=function(t,k,v)
        if foreign(k,v) then unknownNames[#unknownNames+1]=class..'.'..k..' (written)' end
        rawset(t,k,v)
    end
    return setmetatable(w,mt)
end
-- HARNESS BEGIN: the fake game, as the game's Blueprints do it (WBP_OptionSettings, _Tab, _TabButton, _MenuButton, read in the
-- game's files on 2026-12-11): the left column of five designer buttons, the scroll list the pages are added to, the five pages
-- shown and hidden by visibility, the tab bar with its three designer tabs and its Q/E icons, 'Set Tab Action', the click of a
-- left button (the animation and Switching when another page is shown), SetupTabs, NextTab and PreTab.
local OPT='/Game/Pal/Blueprint/UI/UserInterface/MainMenu/Option/'
local WINDOW=OPT..'WBP_OptionSettings.WBP_OptionSettings_C'
local MENU=OPT..'WBP_OptionSettings_MenuButton.WBP_OptionSettings_MenuButton_C'
local TAB=OPT..'WBP_OptionSettings_Tab.WBP_OptionSettings_Tab_C'
local TAB_BUTTON=OPT..'WBP_OptionSettings_TabButton.WBP_OptionSettings_TabButton_C'
local MENU_CLICK=MENU..':BndEvt__WBP_OptionSettings_MenuButton_WBP_PalInvisibleButton_K2Node_ComponentBoundEvent_2_CommonButtonBaseClicked__DelegateSignature'
local MENU_HOVER=MENU..':BndEvt__WBP_OptionSettings_MenuButton_WBP_PalInvisibleButton_K2Node_ComponentBoundEvent_0_CommonButtonBaseClicked__DelegateSignature'
local TAB_CLICK=TAB_BUTTON..':BndEvt__WBP_OptionSettings_TabButton_WBP_PalCommonButton_K2Node_ComponentBoundEvent_0_CommonButtonBaseClicked__DelegateSignature'
local LEFT={graphic={'Graphic',0},sound={'Sound',1},game={'Control',2},other={'Other',3},key={'Key',4}}
local function leftPath(which) return WINDOW..':BndEvt__WBP_OptionSettings_WBP_OptionSettings_MenuButton_'..LEFT[which][1]..'_K2Node_ComponentBoundEvent_'..LEFT[which][2]..'_OnClicked__DelegateSignature' end

local E,n
local function obj(t) t=t or {};n=n+1;t.address=t.address or n;t.alive=true
    function t:IsValid() return self.alive end
    function t:GetAddress() return self.address end
    function t:GetFName() local s=self.name or 'X';return {ToString=function() return s end} end
    function t:HasAnyFlags(f) return self.flags and (self.flags&f)~=0 or false end
    function t:SetVisibility(v) self.visibility=v end
    function t:GetVisibility() return self.visibility or 0 end
    function t:IsVisible() return (self.visibility or 0)~=1 and (self.visibility or 0)~=2 end
    function t:GetParent() return self.parent end
    function t:GetOuter() return self.outer end
    function t:GetClass() return self.class end
    function t:IsA(c) return self.kind==c end
    function t:SetFocus() E.focused=self end
    return t end
local function array(items) -- a game array as UE4SS shows it: 1-based, # is its length
    local data={};for i,v in ipairs(items or {}) do data[i]=v end
    return setmetatable({},{__len=function() return #data end,__index=function(_,i) return data[i] end,
        __newindex=function(_,i,v) if i<1 or i>#data+1 then error('array index out of range') end data[i]=v end,
        __pairs=function() return next,data,nil end})
end
local function slot(kind) local s=obj({kind=kind,Padding={Left=0,Top=0,Right=0,Bottom=0},Size={Value=1,SizeRule=0},HorizontalAlignment=0,VerticalAlignment=0})
    function s:SetLayout(v) assert(v.Offsets and v.Anchors and v.Alignment,'a whole layout');self.offsets=v.Offsets;self.anchors=v.Anchors;self.alignment=v.Alignment end
    function s:GetLayout() return {Offsets=self.offsets,Anchors=self.anchors,Alignment=self.alignment} end
    function s:SetAutoSize(v) self.auto=v end;function s:GetAutoSize() return self.auto end
    function s:SetZOrder(v) self.z=v end;function s:GetZOrder() return self.z end
    function s:SetPosition(v) self.Position=v end
    function s:SetPadding(v) self.Padding=v end;function s:SetSize(v) self.Size=v end
    function s:SetHorizontalAlignment(v) self.HorizontalAlignment=v end;function s:SetVerticalAlignment(v) self.VerticalAlignment=v end
    return s end
local function panel(name) local p=obj({name=name,children={}})
    function p:GetFullName() return 'Widget /Transient.'..tostring(self.name) end
    -- a widget put (back) into the tree has its Construct run, and its children's: the game's rows reset their label there
    local function construct(w) if w.Construct then w:Construct();w.constructs=(w.constructs or 0)+1 end for _,c in ipairs(w.children or {}) do construct(c) end end
    local function add(w,kind) p.children[#p.children+1]=w;w.parent=p;w.Slot=slot(kind);construct(w);return w.Slot end
    function p:AddChild(w) return add(w,'generic') end
    function p:AddChildToCanvas(w) return add(w,'canvas') end
    function p:AddChildToVerticalBox(w) return add(w,'vertical') end
    function p:AddChildToHorizontalBox(w) return add(w,'horizontal') end
    function p:AddChildToOverlay(w) return add(w,'overlay') end
    function p:GetChildrenCount() return #self.children end
    function p:GetChildAt(i) return self.children[i+1] end
    function p:RemoveFromParent() local par=self.parent;if not par then return end for i,c in ipairs(par.children) do if c==self then table.remove(par.children,i);break end end self.parent=nil end
    function p:RemoveChildAt(i) local w=table.remove(self.children,i+1);if w then w.parent=nil;E.removed[#E.removed+1]=w end return w~=nil end
    return p end
local function text(name) local t=obj({name=name,Font={Size=18},ColorAndOpacity={R=1}})
    function t:SetText(v) self.text=v end;function t:GetText() local s=self.text;return {ToString=function() return s end} end
    function t:SetFont(f) self.font=f.Size;self.Font={Size=f.Size} end
    function t:SetColorAndOpacity(c) self.color=c end
    return t end
local function image(name) local i=obj({name=name,kind='/Script/UMG.Image',Brush={id=name},ColorAndOpacity={R=1,G=0.8}})
    function i:SetBrush(b) self.brush=b end
    function i:SetBrushFromTexture(t,match) assert(match==true,'pictures at their own size');assert(t.alive,'a live texture');self.texture=t;self.resource=nil end
    function i:SetColorAndOpacity(c) self.color=c end
    function i:SetBrushResourceObject(t) assert(t.alive,'a live media texture');self.resource=t end
    return i end
local function row(name) -- WBP_OptionSettings_ListContent: its Construct sets the label to the class's default text
    local r=obj({name=name or 'row'});r.BP_PalTextBlock_Name=text('BP_PalTextBlock_Name');r.Button=obj({name='Button'})
    r.WBP_OptionSettings_ListContentSwitch=obj({name='Switch'});r.WBP_OptionSettings_ListContentLR=obj({name='LR',Current=0})
    function r:Construct() self.BP_PalTextBlock_Name.text='default' end
    function r:SetInteractable(v) self.interactable=v end
    function r:SetSwitcher(on) self.WBP_OptionSettings_ListContentSwitch.CurrentIsOn=on end
    function r:SetSelecter_String(list,i) self.selections=list;self.WBP_OptionSettings_ListContentLR.Current=i end
    -- the slider row: the game's SetSlider(CurrentValue, Min, Max, FixedChangeValue, UseFixedValue), read in the game on 2026-12-19
    r.WBP_OptionSettings_ListContentSlider=obj({name='Slider',CurrentValue=0})
    function r.WBP_OptionSettings_ListContentSlider:SetValueInt(v,low,high) self.CurrentValue=v;self.whole={v,low,high} end
    function r:SetSlider(v,low,high,step,fixed) self.slid={v,low,high,step,fixed};self.WBP_OptionSettings_ListContentSlider.CurrentValue=v end
    return r end
local function tabButton(name)
    local b=obj({name=name,class=E.buttonClass,lit=0})
    b.WidgetTree={RootWidget=panel('CanvasPanel_0')};b.WidgetTree.RootWidget:AddChildToCanvas(panel('CanvasPanel_69')).Size={X=280,Y=36}
    function b:SetName(t,i) self.label=t;self.Index=i end
    function b:SetTabActive(a) if a~=self.active then self.active=a;self.lit=self.lit+1 end end
    function b:width() return self.WidgetTree.RootWidget.children[1].Slot.Size.X end
    return b end
local function menuButton(name,class)
    local b=obj({name=name,class=class or E.menuClass,IsFocusing=false});b.BP_PalTextBlock_Name=text('BP_PalTextBlock_Name');b.WBP_PalInvisibleButton=obj({name='Invisible '..name})
    function b:Construct() self.BP_PalTextBlock_Name.text='default' end
    return b end

local function fire(path,object)
    for _,fn in ipairs(E.hooks[path] or {}) do E.inHook=true;fn({get=function() return object end});E.inHook=false end
end
local NAMES3={'Common','Keyboard','Controller Pad'}
-- the Settings window, as the game builds it for an opening
local function newWindow(opts)
    opts=opts or {}
    local w=obj({name='WBP_OptionSettings_C_1',Switching=false,qe=0,switches=0});local tree=obj({name='WidgetTree',outer=w});w.WidgetTree=tree
    E.windows=(E.windows or 0)+1;local serial=E.windows;function tree:GetFullName() return 'WidgetTree /Transient.WBP_OptionSettings_C_'..serial..'.WidgetTree' end
    if opts.address then w.address=opts.address end
    w.Anm_List_OutToIn=obj({name='Anm_List_OutToIn'});function w:IsAnimationPlaying(a) return E.fading==true and a==self.Anm_List_OutToIn end
    local col=panel('VerticalBox_0');w.column=col
    w.leftButtons={}
    for which,k in pairs({graphic='Graphic',sound='Sound',game='Game',other='Other',key='Key'}) do w.leftButtons[which]=menuButton('WBP_OptionSettings_MenuButton_'..k) end
    for _,which in ipairs({'graphic','sound','game','other','key'}) do
        local b=w.leftButtons[which];col:AddChildToVerticalBox(b);b.Slot.Padding={Left=0,Top=0,Right=0,Bottom=28}
        w[b.name]=b
    end
    w.leftButtons.other:SetVisibility(1)
    local lower=panel('VerticalBox_137');for _,nm in ipairs({'S_Mod','S_Form','S_EULA'}) do lower:AddChildToVerticalBox(menuButton('WBP_OptionSettings_MenuButton_'..nm,E.menuSClass)) end
    -- the tab bar
    local tab=obj({name='WBP_OptionSettings_Tab',outer=tree});tab.Slot=slot('vertical');tab.Slot.Size={Value=0.08,SizeRule=1};w.WBP_OptionSettings_Tab=tab;w.tab=tab
    local cur=0;local writes=0
    setmetatable(tab,{__index=function(t,k) if k=='Current' then return cur end if k=='writes' then return writes end end,
        __newindex=function(t,k,v) if k=='Current' then cur=v;writes=writes+1 else rawset(t,k,v) end end})
    local root=panel('CanvasPanel_0');local bar=panel('HorizontalBox_0');root:AddChildToCanvas(bar);tab.bar=bar;tab.root=root
    local left,right=obj({name='WBP_PalKeyGuideIcon_Left',class=E.iconClass}),obj({name='WBP_PalKeyGuideIcon_Right',class=E.iconClass})
    function left:GetDesiredSize() return {X=E.iconW,Y=36} end
    local b0,b1,b2=tabButton('WBP_OptionSettings_TabButton'),tabButton('WBP_OptionSettings_TabButton_1'),tabButton('WBP_OptionSettings_TabButton_2')
    for _,x in ipairs({left,b0,b1,b2,right}) do bar:AddChildToHorizontalBox(x) end
    b0.Slot.Padding={Left=0,Top=0,Right=1,Bottom=0};b1.Slot.Padding={Left=0,Top=0,Right=1,Bottom=0};right.Slot.Padding={Left=20,Top=0,Right=0,Bottom=0};left.Slot.Padding={Left=0,Top=0,Right=20,Bottom=0}
    tab.Tabs=array({b0,b1,b2});tab.ActiveTabs=array({})
    function tab:SetupTabs(names) -- the game's SetupTabs, then the mods' hooks, then what an old-style mod does one moment after
        local active={}
        for i=1,#self.Tabs do self.Tabs[i]:SetTabActive(false);self.Tabs[i]:SetVisibility(1) end
        for i,nm in ipairs(names) do if i<=#self.Tabs then local b=self.Tabs[i];b:SetName(nm,i-1);b:SetVisibility(4);active[#active+1]=b end end
        self.ActiveTabs=array(active);self.ActiveTabs[1]:SetTabActive(true);self.Current=0
        fire(TAB..':SetupTabs',self)
        for _,f in ipairs(E.afterSetup) do f(self) end
    end
    function tab:SwitchTabTo(i) if i~=self.Current then self.ActiveTabs[self.Current+1]:SetTabActive(false);self.Current=i;self.ActiveTabs[i+1]:SetTabActive(true) end end
    function tab:SwitchTab(nx) local c=self.Current
        if nx and c<#self.ActiveTabs-1 then self:SwitchTabTo(c+1) elseif not nx and c>0 then self:SwitchTabTo(c-1) end end
    -- the five pages, added to the scroll list, collapsed
    local scroll=panel('ScrollBox_0');w.scroll=scroll
    local list=obj({name='WBP_PalCommonScrollList'});w.WBP_PalCommonScrollList=list
    function list:AddWidget(x) if E.addWidgetFails then error('AddWidget refused a plain VerticalBox') end
        if E.wrapAdd then local wrap=panel('Wrapper');scroll:AddChildToVerticalBox(wrap);wrap:AddChildToVerticalBox(x) else scroll:AddChildToVerticalBox(x) end end
    local game=panel('WBP_Control_Settings_C_1');game.SomethingChanged=false;game.Current=0;game.flags=opts.flags
    game.WidgetTree=obj({name='WidgetTree',outer=game})
    local base=panel('CanvasPanel_175');game.base=base
    local common,km,gp=panel('VerticalBox_Common'),panel('VerticalBox_KM'),panel('VerticalBox_GP')
    for _,b in ipairs({common,km,gp}) do base:AddChildToCanvas(b) end
    game.VerticalBox_Common=common
    if not opts.noHeader then local h=text('BP_PalTextBlock_C_1');h.class=E.textClass;common:AddChildToVerticalBox(h);h.Slot.Padding={Left=0,Top=6,Right=0,Bottom=6} end
    if not opts.noTips then
        local tips=panel('Overlay_Language_Tips');common:AddChildToVerticalBox(tips);tips.Slot.Padding={Left=30,Top=4,Right=30,Bottom=12}
        local bg,tx,ic=image('Image_52'),text('Text_Language_tips'),image('Image_105')
        tx.class=E.textClass;tx.Font={Size=E.tipsSize or 14};tx.ColorAndOpacity={yellow=true}
        for _,x in ipairs({bg,tx,ic}) do tips:AddChildToOverlay(x) end
        tx.Slot.Padding={Left=40,Top=0,Right=12,Bottom=0};ic.Slot.Padding={Left=6,Top=0,Right=0,Bottom=0};ic.Slot.HorizontalAlignment=1
    end
    local sample=row('WBP_OptionSettings_Common_HideCraftExpLog');common:AddChildToVerticalBox(sample);sample.Slot.Padding={Left=0,Top=0,Right=0,Bottom=4}
    local boxes={common,km,gp}
    game.VerticalBoxs=array(opts.notReady and {} or boxes)
    function game:SwitchPanel(i) self.Current=i;for k=1,#self.VerticalBoxs do self.VerticalBoxs[k]:SetVisibility(1) end;self.VerticalBoxs[i+1]:SetVisibility(4) end
    function game:SwitchTab(nx) local c=self.Current
        if nx and c<#self.VerticalBoxs-1 then self:SwitchPanel(c+1) elseif not nx and c>0 then self:SwitchPanel(c-1) end end
    w.GameSettings=game;w.base=base
    w.GraphicSettings,w.AudioSettings,w.OtherSettings,w.KeySettings=panel('WBP_Graphic_Settings_C'),panel('WBP_Sound_Settings_C'),panel('WBP_Other_Settings_C'),panel('WBP_Key_Settings_C')
    for _,x in ipairs({w.GraphicSettings,w.AudioSettings,game,w.OtherSettings,w.KeySettings}) do list:AddWidget(x);x:SetVisibility(1) end
    w.CanvasPanel_Settings=obj({name='CanvasPanel_Settings'});w.CanvasPanel_Settings:SetVisibility(1);w.canvas=w.CanvasPanel_Settings
    w.BP_PalTextBlock_Default,w.WBP_PalKeyGuideIcon_Default=obj({name='Default text'}),obj({name='Default icon'})
    w.pageOf={graphic=w.GraphicSettings,sound=w.AudioSettings,game=game,other=w.OtherSettings,key=w.KeySettings}
    w['Set Tab Action']=function(self,on) E.tabActions[#E.tabActions+1]=on;self.qe=on and self.qe+1 or 0 end
    function w:ResetScroll() E.scrolls=E.scrolls+1 end
    function w:SwitchTabTo(i) self.switches=self.switches+1;self.tab:SwitchTabTo(i);if self.GameSettings:IsVisible() then self.GameSettings:SwitchPanel(i) else E.keyCalls=E.keyCalls+1 end end
    -- what a click on a left button shows, as the game's blocks do (Game Settings and Controls set up the tabs)
    function w:showBlock(which)
        for _,p in pairs(self.pageOf) do p:SetVisibility(1) end
        self.canvas:SetVisibility(4);self.pageOf[which]:SetVisibility(4)
        self.BP_PalTextBlock_Default:SetVisibility(which=='other' and 1 or 4);self.WBP_PalKeyGuideIcon_Default:SetVisibility(which=='other' and 1 or 4)
        if which=='game' or which=='key' then
            tab:SetVisibility(4);tab:SetupTabs(which=='key' and {'Common','Keyboard'} or NAMES3)
            if which=='game' then game:SwitchPanel(0) end
            self['Set Tab Action'](self,which=='game' or true)
        else tab:SetVisibility(1);self['Set Tab Action'](self,false) end
        self.LastFocus=self.leftButtons[which].WBP_PalInvisibleButton
    end
    function w:clickLeft(which) -- the window's own handler for the button, then the hooks of its function
        if not (self.pageOf[which]:IsVisible() or self.Switching) then
            if not self.canvas:IsVisible() then self:showBlock(which)
            else self.Switching=true;self.pending=function() self.Switching=false;self:showBlock(which) end end
        end
        fire(leftPath(which),self)
    end
    function w:finish() local f=self.pending;self.pending=nil;if f then f() end end
    function w:clickMenu(b) -- a click on a left button (the invisible button's click, then OnClicked for the game's own)
        for which,x in pairs(self.leftButtons) do if x==b then self:clickLeft(which) end end
        fire(MENU_CLICK,b)
    end
    function w:clickTab(b) -- the game's three tabs are bound to the window's SwitchTabTo; clones are not
        for i=1,#self.tab.Tabs do if self.tab.Tabs[i]==b then self:SwitchTabTo(b.Index) end end
        fire(TAB_CLICK,b)
    end
    function w:NextTab() if self.GameSettings:IsVisible() or self.KeySettings:IsVisible() then self.tab:SwitchTab(true);if self.GameSettings:IsVisible() then self.GameSettings:SwitchTab(true) end end fire(WINDOW..':NextTab',self) end
    function w:PreTab() if self.GameSettings:IsVisible() or self.KeySettings:IsVisible() then self.tab:SwitchTab(false);if self.GameSettings:IsVisible() then self.GameSettings:SwitchTab(false) end end fire(WINDOW..':PreTab',self) end
    function w:press(forward) E.frame=E.frame+1;for _=1,self.qe do if forward then self:NextTab() else self:PreTab() end end end -- one press, once for each registration
    function w:back() fire(WINDOW..':BackAction',self) end
    function w:hover(b) b.IsFocusing=true;fire(MENU_HOVER,b) end
    w.afterIcons={left,right}
    strict(game,'WBP_Control_Settings_C')
    return strict(w,'WBP_OptionSettings_C')
end

-- the loader's globals and the game's objects; fresh for each test
local function world(opts)
    opts=opts or {};n=0
    E={named={},inputType=0,logs={},hooks={},afterSetup={},tabActions={},removed={},scrolls=0,keyCalls=0,frame=100,iconW=opts.iconW or 40,vpw=opts.vpw or 1920,scale=opts.scale or 1,created=0,wrapAdd=opts.wrapAdd,tipsSize=opts.tipsSize,minFont=opts.minFont}
    E.buttonClass=obj({name='WBP_OptionSettings_TabButton_C'});E.menuClass=obj({name='WBP_OptionSettings_MenuButton_C'});E.menuSClass=obj({name='WBP_OptionSettings_MenuButton_S_C'})
    E.iconClass=obj({name='WBP_PalKeyGuideIcon_C'});E.textClass=obj({name='BP_PalTextBlock_C'});E.rowClass=obj({name='ListContent_C'})
    E.vertical=obj({name='VerticalBox'});E.horizontal=obj({name='HorizontalBox'});E.imageClass=obj({name='Image'});E.overlayClass=obj({name='Overlay'});E.switcherClass=obj({name='WidgetSwitcher'});E.textblock=obj({name='TextBlock'})
    E.sizeBoxClass=obj({name='SizeBox'})
    -- the engine's media player (src/mods_settings.lua, a clip): E.players in the order made; opts.noVideo: it cannot play
    E.media={MediaPlayer=obj({name='MediaPlayer'}),FileMediaSource=obj({name='FileMediaSource'}),MediaTexture=obj({name='MediaTexture'})}
    E.players,E.frameWidth={},0
    FName=function(s) return s end;FText=function(s) return s end
    print=function(s) E.logs[#E.logs+1]=tostring(s):gsub('\n$','') end
    E.pc=obj({})
    local widgets,utility,layout,statics,rendering,kismet,subsystems=obj({}),obj({}),obj({}),obj({}),obj({}),obj({}),obj({})
    E.commonInput=obj({name='CommonInputSubsystem'})
    function kismet:GetFrameCount() if E.noFrameCount then error('no GetFrameCount') end return E.frame end
    function subsystems:GetLocalPlayerSubsystem(c,class) assert(c.alive and class==E.commonInput,'the common input subsystem');if E.noInput then error('no subsystem') end return {GetCurrentInputType=function() return E.inputType end} end
    function utility:GetLocalPlayerController(c) assert(c.alive);return E.pc end
    function utility:GetOptionSubsystem(c) assert(c.alive);return {GetUISettings=function() return {MinFontSize=E.minFont or 0} end} end
    function layout:GetViewportSize(c) assert(c.alive);if E.noViewport then error('no viewport') end return {X=E.vpw,Y=1080} end
    function layout:GetViewportScale(c) return E.scale end
    function statics:GetRealTimeSeconds(c) assert(c.alive);if E.noRealTime then error('no real time') end return E.frame/10 end
    function rendering:ImportFileAsTexture2D(c,file) assert(c.alive);E.imports=E.imports or {};E.imports[#E.imports+1]=file;if opts.refuse then return nil end return obj({name=file:match('([%w%-]+)%.%a+$')}) end
    function widgets:Create(owner,class,pc)
        assert(owner.alive and pc==E.pc,'made for the local player');E.created=E.created+1
        if class==E.buttonClass then return tabButton('ours') end
        if class==E.menuClass then return menuButton('menu clone') end
        if class==E.rowClass then local r=row('row');strict(r.WBP_OptionSettings_ListContentSwitch,'WBP_OptionSettings_ListContentSwitch_C');strict(r.WBP_OptionSettings_ListContentSlider,'WBP_OptionSettings_ListContentSlider_C');return strict(r,'WBP_OptionSettings_ListContent_C') end
        error('unexpected class '..tostring(class and class.name))
    end
    StaticFindObject=function(p)
        if p=='/Script/UMG.Default__WidgetBlueprintLibrary' then return widgets end
        if p=='/Script/Pal.Default__PalUtility' then return utility end
        if p=='/Script/UMG.Default__WidgetLayoutLibrary' then return layout end
        if p=='/Script/Engine.Default__GameplayStatics' then return statics end
        if p=='/Script/Engine.Default__KismetSystemLibrary' then return kismet end
        if p=='/Script/Engine.Default__SubsystemBlueprintLibrary' then return subsystems end
        if p=='/Script/CommonInput.CommonInputSubsystem' then return E.commonInput end
        if p:find('^/Transient%.') then return E.named[p] end -- an object of a window's tree, by path; nil when none
        if p=='/Script/Engine.Default__KismetRenderingLibrary' then return rendering end
        if p=='/Script/UMG.VerticalBox' then return E.vertical end
        if p=='/Script/UMG.HorizontalBox' then return E.horizontal end
        if p=='/Script/UMG.Image' then return E.imageClass end
        if p=='/Script/UMG.Overlay' then return E.overlayClass end
        if p=='/Script/UMG.WidgetSwitcher' then return E.switcherClass end
        if p=='/Script/UMG.TextBlock' then return E.textblock end
        if p=='/Script/UMG.SizeBox' then return E.sizeBoxClass end
        local media=p:match('^/Script/MediaAssets%.(%a+)$');if media and E.media[media] then return E.media[media] end
        error('unexpected find '..p)
    end
    LoadAsset=function(p)
        assert(not E.inHook,'no LoadAsset inside a hook: '..p)
        if p==OPT..'WBP_OptionSettings_ListContent.WBP_OptionSettings_ListContent_C' then return E.rowClass end
        if p=='/Game/Pal/Blueprint/UI/PalTextBlock/BP_PalTextBlock.BP_PalTextBlock_C' then E.textLoads=(E.textLoads or 0)+1;return E.textClass end
        error('unexpected load '..p)
    end
    StaticConstructObject=function(class,outer,name)
        assert(outer.alive)
        if class==E.media.MediaPlayer then
            local m=obj({name='player'});m.state='made';E.players[#E.players+1]=m
            function m:GetFullName() return 'MediaPlayer /Transient.'..self.name..self.address end
            function m:SetLooping(v) self.looping=v end
            function m:OpenSource(src) assert(src.FilePath,'a file to play');self.source=src;if opts.noVideo then return false end self.state='playing';return true end
            function m:Play() if E.playFails then error('Play failed') end self.state='playing' end
            function m:Pause() self.state='paused' end
            function m:Close() self.state='closed' end
            return m
        elseif class==E.media.FileMediaSource then return obj({name='source'})
        elseif class==E.media.MediaTexture then
            local t=obj({name='media'})
            function t:SetMediaPlayer(m) self.player=m end
            function t:UpdateResource() end
            function t:GetWidth() return E.frameWidth end
            return t
        end
        local full=outer.GetFullName and outer:GetFullName():match('^%S+%s+(.+)$');local path=full and full..'.'..name
        assert(not (path and E.named[path]),'a name taken in the window\'s tree is never constructed again (the engine would rebuild the old widget in place): '..tostring(path))
        local o
        if class==E.switcherClass then
            o=panel(name);o.active=0
            function o:SetActiveWidgetIndex(i) assert(i>=0 and i<#self.children,'an index the switcher has: '..i);self.active=i end
            function o:GetFullName() return 'WidgetSwitcher '..name end
        elseif class==E.sizeBoxClass then
            o=panel(name);o.kind='/Script/UMG.SizeBox'
            function o:SetWidthOverride(v) self.width=v end;function o:SetHeightOverride(v) self.height=v end
            function o:SetClipping(v) assert(not self.parent,'cut before it enters the tree');self.clipping=v end
        elseif class==E.vertical or class==E.overlayClass or class==E.horizontal then o=panel(name)
        elseif class==E.imageClass then o=image(name)
        else assert(class==E.textClass or class==E.textblock,'a text');o=text(name) end
        if path then E.named[path]=o end
        return o
    end
    return E
end
local function logged(t) local c=0 for _,l in ipairs(E.logs) do if l:find(t,1,true) then c=c+1 end end return c end
local function walk(box,fn) for _,c in ipairs(box.children or {}) do fn(c);if c.children then walk(c,fn) end end end
local function named(box,name) local f;walk(box,function(c) if c.name==name and not f then f=c end end);return f end
local function childNames(p) local t={} for _,c in ipairs(p.children) do t[#t+1]=c.name end return table.concat(t,',') end
local function count(parent,name) local k=0 for _,c in ipairs(parent.children) do if c.name==name then k=k+1 end end return k end
-- HARNESS END

local PAGE=OPT..'WBP_Control_Settings.WBP_Control_Settings_C'
local SWITCH=OPT..'WBP_OptionSettings_ListContentSwitch.WBP_OptionSettings_ListContentSwitch_C:ExecuteUbergraph_WBP_OptionSettings_ListContentSwitch'
local CHOICE=OPT..'WBP_OptionSettings_ListContentLR.WBP_OptionSettings_ListContentLR_C:ExecuteUbergraph_WBP_OptionSettings_ListContentLR'
local SLIDE=OPT..'WBP_OptionSettings_ListContentSlider.WBP_OptionSettings_ListContentSlider_C:BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_0_OnFloatValueChangedEvent__DelegateSignature'
local APPLY,RESET,SETUP=PAGE..':ApplySettings',WINDOW..':ResetInnerSettingWidgets',TAB..':SetupTabs'
local GG,Mod,errors
local function start(opts)
    opts=opts or {}
    world(opts)
    E.jobs={};E.registers={};E.dedicated=opts.dedicated;errors={}
    RegisterHook=function(p,fn)
        E.registers[p]=(E.registers[p] or 0)+1
        E.hooks[p]=E.hooks[p] or {};assert(#E.hooks[p]==0,'one hook each: '..p);E.hooks[p][1]=fn
    end
    NotifyOnNewObject=function(p,fn) assert(p==WINDOW,'the window is the creation watched: '..p);E.notify=fn end
    RegisterLoadMapPreHook=function(fn) E.mapHook=fn end
    ExecuteInGameThreadWithDelay=function(ms,fn) E.jobs[#E.jobs+1]={ms=ms,fn=fn} end
    local config={}
    for k,v in pairs(opts.config or {}) do config[k]=v end
    GG={root=dir..'/',config=config,version='0.2.5-beta',valid=function(o) return o and o:IsValid() end,
        log=function(m) E.logs[#E.logs+1]='[GG] '..m end,
        guard=function(label,fn) local ok,r=pcall(fn);if not ok then errors[#errors+1]=label..': '..tostring(r) end;return ok,r end,
        runtime={dedicatedServer=function() return E.dedicated==true end},
        footprint=dofile(root..'src/footprint.lua'),culture=function() return TEXTS.match(opts.language or 'en') end,
        texts=function() return TEXTS.get(opts.language or 'en') end}
    dofile(root..'src/widgets.lua')(withUtil(GG))
    Mod=dofile(SRC)(GG)
    return assert(Mod.install(),'installs')
end
local function run(ms) local jobs=E.jobs;E.jobs={} for _,j in ipairs(jobs) do if j.ms==ms then j.fn() else E.jobs[#E.jobs+1]=j end end end
local function page(w) return named(w.scroll,'ModSettingsPage') end
local function ours(w) local p=page(w);return p and named(p,'ModPanel_GrowingGrounds') end
local function button(w) for _,c in ipairs(w.column.children) do if c.name=='menu clone' then return c end end end
local function row1(w) return named(w.tab.bar,'ModSettingsTabRow1') end
local function rowsOf(box) local r={};walk(box,function(c) if c.name=='row' then r[#r+1]=c end end);return r end
local function byLabel(box,start) for _,r in ipairs(rowsOf(box)) do if r.BP_PalTextBlock_Name.text:sub(1,#start)==start then return r end end end
local function titles(box) local t={} for _,c in ipairs(box.children) do if c.name and c.name:find('^GrowingGroundsSection') then t[#t+1]=c.text end end return table.concat(t,',') end
local function appear(opts) local w=newWindow(opts);E.notify(w);run(100);return w end
local function switchOf(r) return r.WBP_OptionSettings_ListContentSwitch end
local function noErrors(where) assert(#errors==0,where..': '..table.concat(errors,'; ')) end
local function noGuesses(where) assert(#unknownNames==0,where..' used names no dump has: '..table.concat(unknownNames,', ')) end
local function lines(text) local t={} for l in (text..'\n'):gmatch('(.-)\r?\n') do t[#t+1]=l end return t end

-- 0. The shared menu file is Palished's contract 2, whole; the shipped config names the new keys
do
    assert(MODS:find('local CONTRACT = 2\n',1,true) and MODS:find('The shared "Mod Settings" menu of the game\'s Settings window: contract version 2.',1,true),'contract version 2')
    assert(SHIPPED:find('    standPanel = true,\n',1,true) and SHIPPED:find('    standBreaks = true,\n',1,true),'the shipped config.lua has both stand keys')
    assert(SHIPPED:find("    dockEffect = 'catch',\n",1,true),"the shipped config.lua has dockEffect = 'catch'")
    assert(SHIPPED:find("each player's own choice",1,true) and SHIPPED:find("'close'",1,true) and SHIPPED:find("'sparkles'",1,true) and SHIPPED:find("'off'",1,true),'its comment gives the four values and whose choice it is')
    say('PASS: Scripts/mods_tab.lua is contract 2; the shipped config.lua names standPanel, standBreaks and dockEffect')
end

-- 1. Rewriting config.lua: only the six keys' lines change; a missing key is added; a file of another shape is refused
do
    start()
    local on={standPanel=true,standBreaks=true,upgradeAnimation=true,upgradeRibbon=true,upgradeWave=true,placementPulse=true}
    local function with(t) local v={} for k,x in pairs(on) do v[k]=x end for k,x in pairs(t) do v[k]=x end return v end
    -- the shipped file, the six keys turned off: exactly those lines differ, and only by their value
    local off=with({standPanel=false,standBreaks=false,upgradeAnimation=false,upgradeRibbon=false,upgradeWave=false,placementPulse=false})
    local out=assert(Mod.rewrite(SHIPPED,off))
    local a,b=lines(SHIPPED),lines(out);assert(#a==#b,'same number of lines')
    local changed=0
    for i=1,#a do if a[i]~=b[i] then changed=changed+1;assert(a[i]:gsub('true','false')==b[i],'only the value moved: '..a[i]) end end
    assert(changed==6,'six lines changed, not '..changed)
    assert(Mod.rewrite(SHIPPED,on)==SHIPPED,'the same values: the same bytes')
    -- an older file: no stand keys, last entry without a comma, a comment of the player's, CRLF, no newline at the end
    local old='-- mine\r\nreturn {\r\n    growthPercentPerLevel = 4, -- my gain\r\n    upgradeWave = true,   -- keep\r\n    placementPulse = true\r\n}'
    local got=assert(Mod.rewrite(old,with({upgradeWave=false,standPanel=false})))
    local expected='-- mine\r\nreturn {\r\n    growthPercentPerLevel = 4, -- my gain\r\n    upgradeWave = false,   -- keep\r\n    placementPulse = true,\r\n    standPanel = false,\r\n    standBreaks = true,\r\n    upgradeAnimation = true,\r\n    upgradeRibbon = true,\r\n}'
    assert(got==expected,'the old file: its bytes kept, the missing keys added, the comma of the last entry, CRLF and the missing final newline kept\n'..got:gsub('\r','<CR>'))
    assert(assert(load(got,'=t','t',{}))().standBreaks==true,'it still loads')
    -- the last entry before the brace is a table; its comma goes before its comment
    local nested=assert(Mod.rewrite('return {\n    standBreakHours = {12, 13} -- noon\n}\n',{standPanel=false}))
    assert(nested=='return {\n    standBreakHours = {12, 13}, -- noon\n    standPanel = false,\n}\n','comma after a table, before its comment')
    -- a key of a nested table is not ours
    local deep='return {\n    standGroupBreakHours = {\n        A = {},\n        upgradeWave = false,\n    },\n    upgradeWave = true,\n}\n'
    local moved=deep:gsub('    upgradeWave = true,','    upgradeWave = false,')
    assert(Mod.rewrite(deep,{upgradeWave=false})==moved,'only the top-level line moves')
    -- shapes it will not touch
    for what,text in pairs({['one line']='return { upgradeWave = true }\n',['not a table']='local x = 1\nreturn {\n}\n',['twice']='return {\n  upgradeWave = true,\n  upgradeWave = false,\n}\n',
        ['a value that is not a switch']='return {\n  upgradeWave = 1,\n}\n',['no brace']='return {\n  upgradeWave = true,\n',['text after']='return {\n}\nlocal x\n',['empty']='',
        ['not a literal']='return {\n  upgradeWave = not false,\n}\n',['two keys on a line']='return {\n  upgradeRibbon = true, upgradeWave = true,\n}\n',
        ['a bracketed key']='return {\n  ["upgradeWave"] = true,\n}\n'}) do
        local r,why=Mod.rewrite(text,{upgradeWave=false});assert(r==nil and why,what..' is refused: '..tostring(r))
    end
    -- the docking effect is a word in quotes (PK, 2026-12-12): rewritten in place under its comment, added when absent, and
    -- only one of the four words; a value that is not a word is refused, the file untouched
    local dock=assert(Mod.rewrite(SHIPPED,with({dockEffect='sparkles'})))
    local d1,d2=lines(SHIPPED),lines(dock);local moved=0
    for i=1,#d1 do if d1[i]~=d2[i] then moved=moved+1;assert(d1[i]:gsub("'catch'","'sparkles'")==d2[i],'only the word moved: '..d1[i]) end end
    assert(#d1==#d2 and moved==1,'one line changed')
    assert(Mod.rewrite(dock,with({dockEffect='catch'}))==SHIPPED,'and back: the same bytes')
    assert(Mod.rewrite("return {\n    dockEffect = \"close\", -- mine\n}\n",{dockEffect='off'})=="return {\n    dockEffect = 'off', -- mine\n}\n",'a double-quoted word and its comment')
    assert(Mod.rewrite("return {\n    dockEffect = 'zzz',\n}\n",{dockEffect='close'})=="return {\n    dockEffect = 'close',\n}\n",'an unknown word in the file is replaced')
    assert(Mod.rewrite("return {\n    standPanel = true\n}\n",{dockEffect='close'})=="return {\n    standPanel = true,\n    dockEffect = 'close',\n}\n",'a missing line is added, the comma of the last entry too')
    for what,text in pairs({['a switch value']='return {\n  dockEffect = true,\n}\n',['a number']='return {\n  dockEffect = 2,\n}\n',['a call']='return {\n  dockEffect = tostring(1),\n}\n',
        ['twice']="return {\n  dockEffect = 'off',\n  dockEffect = 'off',\n}\n",['two keys on a line']="return {\n  standPanel = true, dockEffect = 'off',\n}\n"}) do
        local r,why=Mod.rewrite(text,{dockEffect='close'});assert(r==nil and why,what..' is refused: '..tostring(r))
    end
    local bad,why=Mod.rewrite(SHIPPED,{dockEffect='rainbow'});assert(bad==nil and why:find('dockEffect'),'a word outside the four is refused: '..tostring(why))
    assert(Mod.rewrite(SHIPPED,{dockEffect=true})==nil,'a switch value for it is refused')
    assert(Mod.dockEffect('close')=='close' and Mod.dockEffect('off')=='off' and Mod.dockEffect('sparkles')=='sparkles' and Mod.dockEffect('catch')=='catch','the four words read as themselves')
    assert(Mod.dockEffect(nil)=='catch' and Mod.dockEffect('rainbow')=='catch' and Mod.dockEffect(true)=='catch' and Mod.dockEffect('')=='catch','absent or unknown reads as catch')
    local order=table.concat(Mod.DOCK_EFFECTS,',');assert(order=='catch,close,sparkles,off','the four values, the default first: '..order)
    -- PK, 16 Dec 2026: every setting but the six bonuses, in the tab's order
    local keys=table.concat(Mod.KEYS,',')
    assert(keys=='standPanel,standBreaks,standMinFightLevel,standIgnoreLuckyPals,standRestSanity,standEatFill,'
        ..'upgradeAnimation,upgradeRibbon,upgradeWave,upgradeEffectHeight,placementPulse,dockEffect,dockSpheres,'
        ..'showBaseColors,showBaseGlyphs,baseColors,colorResearch,baseGlyphs,versionWarning,researchColors,researchParallax,ascension,'
        ..'chestLabel,chestMemory,bedSnap,stuckPals,bedCount,basePanel,crowdRelief,baseShapes,baseShapeDefault,baseShapePerBase,baseShapeSizing,baseShapePrice',keys)
    -- every key the shipped config.lua has, and every line of it the tab leaves alone is one of the bonuses or the way back
    local shipped=load(SHIPPED,'=config.lua','t',{})()
    for _,k in ipairs(Mod.KEYS) do assert(shipped[k]~=nil,'the shipped config.lua names '..k) end
    local inTab={};for _,k in ipairs(Mod.KEYS) do inTab[k]=true end
    local outside={growthPercentPerLevel=1,maxRangeBonusPercent=1,maxChestBonusSlots=1,chestStartLevel=1,startingPalboxBoxes=1,
        maxPalboxBoxes=1,palboxStartLevel=1,maxTorchBonusPercent=1,torchStartLevel=1,maxPalExpBonusPercent=1,palExpStartLevel=1,
        maxStructureHealthBonusPercent=1,structureStartLevel=1,resetToVanilla=1,standBreakHours=1,standGroupBreakHours=1}
    for k in pairs(shipped) do assert(inTab[k] or outside[k],k..' is in config.lua and not in the tab') end
    -- numbers: read as the stand reads them, rounded down and kept in range; written back bare
    assert(Mod.choice('standRestSanity',32.7)==32 and Mod.choice('standRestSanity',120)==95 and Mod.choice('standRestSanity','x')==30,'SAN read as the stand reads it')
    assert(Mod.choice('standEatFill',10)==50 and Mod.choice('standMinFightLevel',0/0)==1 and Mod.choice('upgradeEffectHeight',nil)==600,'out of range or unreadable')
    local num=Mod.rewrite("return {\n    standRestSanity = 30, -- SAN\n}\n",{standRestSanity=45})
    assert(num=="return {\n    standRestSanity = 45, -- SAN\n}\n",tostring(num))
    assert(Mod.rewrite("return {\n    standRestSanity = 'x',\n}\n",{standRestSanity=45})==nil,'a number line that is not a number is refused')
    assert(Mod.rewrite("return {\n    standRestSanity = 30,\n}\n",{standRestSanity=33})=="return {\n    standRestSanity = 33,\n}\n",'a number between the steps is written as it is')
    assert(Mod.rewrite("return {\n    standRestSanity = 30,\n}\n",{standRestSanity=200})==nil,'a number out of range is refused')
    say('PASS: config.lua is rewritten in place: every tab line, every other byte kept, numbers bare, a missing key added, a file of another shape refused; the docking word likewise, only one of four')
end

-- 2. Saving: a new file read back, then in config.lua's place; a refused file stays whole and nothing is left beside it
do
    start()
    put(SHIPPED);assert(Mod.save({standPanel=false,placementPulse=false,dockEffect='close'}))
    local t=get();assert(t:find('    standPanel = false,',1,true) and t:find('    placementPulse = false,',1,true) and t:find('    upgradeWave = true,',1,true),'written')
    assert(t:find("    dockEffect = 'close',",1,true) and assert(load(t,'=t','t',{}))().dockEffect=='close','the word written and read back')
    assert(not io.open(dir..'/config.lua.new'),'no new file left')
    put('return {\n    upgradeWave = 7,\n}\n');local ok,why=Mod.save({upgradeWave=false});assert(not ok and why:find('upgradeWave'),'refused: '..tostring(why))
    assert(get()=='return {\n    upgradeWave = 7,\n}\n' and not io.open(dir..'/config.lua.new'),'left whole')
    -- the new text must read back as asked: a second spelling of the key (which wins in the table) is not trusted
    local twice='return {\n    upgradeWave = true,\n    ["upgradeWave"] = true,\n}\n'
    put(twice);ok,why=Mod.save({upgradeWave=false});assert(not ok and get()==twice,'a second spelling is refused: '..tostring(why))
    -- a line that only looks like the key (inside a long string) is caught when the text is read back
    local inString='return {\n    note = [[\nupgradeWave = true\n]],\n}\n'
    put(inString);ok,why=Mod.save({upgradeWave=false});assert(not ok and why:find('read back') and get()==inString,'read back: '..tostring(why))
    os.remove(dir..'/config.lua');ok,why=Mod.save({upgradeWave=false});assert(not ok and why,'no file: nothing written');assert(not io.open(dir..'/config.lua'),'and none made')
    say('PASS: saving replaces config.lua atomically, refuses and leaves it whole when it cannot')
end

-- 3. The window made: the left button, the page and our panel with its note, ten titles and thirty-four rows from the live config (an
--    absent key is on); our tab in row 1; every hook once; nothing uses a name the dumps lack
do
    put(SHIPPED);start({config={upgradeWave=false,placementPulse=false,dockEffect='sparkles'}})
    local w=appear()
    local box=ours(w);assert(box and box.parent==page(w) and box.visibility==1 and button(w) and #w.column.children==6,'our panel in the shared page, the button under Controls')
    local note=box.children[2].children[2]
    assert(note.text=='Growing Grounds 0.2.5-beta: your display choices, and the rules of the worlds you host (a dedicated server reads its own config.lua). A base\'s own stand settings win.','the note in the tips box: '..tostring(note.text))
    -- PK, 16 Dec 2026: every setting but the six bonuses, in seven parts, one per topic ("all stand monitor related shoudl be
    -- togheter")
    assert(titles(box)=='Monitoring Stand,Base upgrade,Pal spheres,Base colours and glyphs,Research lab,Chests,Base care (from the next start),Base panel,Crowded bases,Base shapes (experimental, restart required)','ten titles: '..titles(box))
    local rows=rowsOf(box);assert(#rows==34,'thirty-four rows, nothing else (no glyph look rows: the look is the base\'s, set at its Palbox)')
    local order={'Base settings panel','Work hours and break groups','Fight wild Pals from level (host)','Fight Lucky Pals (host)','Rest below SAN (host)','Eat until % full (host)',
        'Upgrade celebration','Rising glow','Ground wave','Glow height','Pulse when a Palbox','Sphere docking effect','Thrown sphere shown in the Palbox (host)',
        'Show base colours','Show base glyphs','Base colours (host)','Colour research (host)','Base glyphs (host)','Note when the server runs another version',
        "Research lab in each work's colour",'Research lab background in motion','Field Research Lab (test copies only)','Bonus slots on the chest screen','Chests remember their items (host)',
        'Sleepy Pals laid on their bed (host)','Stuck base Pals freed (host)','Beds counted only for Pals that sleep',
        'Needs, timers and work in the base panel','Ease Pals out of view (0 = off)',
        'Enable base shapes (host)','Default shape (host)','Allow changes at each Palbox (host)','Default sizing (host)','Shape change price (host)'}
    -- only the rows that act where the world is hosted receive the host mark
    for i,r in ipairs(rows) do
        local marked=r.BP_PalTextBlock_Name.text:find(' (host)',1,true)~=nil
        assert(marked==(order[i]:find(' (host)',1,true)~=nil),'row '..i..' marked as host only if it is: '..r.BP_PalTextBlock_Name.text)
    end
    for i,r in ipairs(rows) do
        assert(r.BP_PalTextBlock_Name.text:find(order[i],1,true),'row '..i..' is '..order[i]..': '..r.BP_PalTextBlock_Name.text)
        assert(r.interactable and r.Slot.Padding.Bottom==4 and r.constructs==1 and r.parent==box,'row '..i..' like the game\'s, its label kept')
    end
    local want={[1]=true,[2]=true,[7]=true,[8]=true,[9]=false,[11]=false}
    for i,on in pairs(want) do assert(switchOf(rows[i]).CurrentIsOn==on,'row '..i..' shows the live config') end
    for _,i in ipairs({14,15,23,24,19,20,21,16,17,18,13,4,25,26,27,28}) do assert(switchOf(rows[i]).CurrentIsOn==true,'row '..i..' is on when the config has no line') end
    assert(switchOf(rows[22]).CurrentIsOn==false,'Ascension requires opt-in')
    local enabled=assert(Mod.rewrite(SHIPPED,{ascension=true}))
    assert(enabled:find('ascension = true,',1,true) and Mod.rewrite(enabled,{ascension=false})==SHIPPED)
    -- the numbers: choices of steps, on the default when the config has no line; Fight Lucky Pals on (the game fights them)
    local function picks(r) return table.concat(r.selections,'|') end
    assert(picks(rows[10])=='1 m|2 m|3 m|4 m|6 m|8 m|10 m|12 m|15 m|20 m' and rows[10].WBP_OptionSettings_ListContentLR.Current==4,'glow height: '..picks(rows[10]))
    assert(picks(rows[3]):find('^1|5|10|15|') and picks(rows[3]):find('|95|99$') and rows[3].WBP_OptionSettings_ListContentLR.Current==0,'fight level: '..picks(rows[3]))
    assert(picks(rows[5]):find('^Off|5|10|') and rows[5].WBP_OptionSettings_ListContentLR.Current==6,'SAN: '..picks(rows[5]))
    assert(picks(rows[6]):find('^50 %%|55 %%') and rows[6].WBP_OptionSettings_ListContentLR.Current==0,'eat fill: '..picks(rows[6]))
    -- the docking effect: the last row of Effects, a left/right choice of four words, on the player's own value
    local dock=rows[12];assert(dock.parent==box and rows[13].BP_PalTextBlock_Name.text=='Thrown sphere shown in the Palbox (host)','the docking choice, then the sphere shown in the Palbox')
    assert(table.concat(dock.selections,'|')=='Catch success|Catch sparkles|Golden sparkles|Off','four values, in order: '..tostring(dock.selections and table.concat(dock.selections,'|')))
    assert(dock.WBP_OptionSettings_ListContentLR.Current==2,'shows the live config: sparkles is the third')
    assert(#row1(w).children==1 and row1(w).children[1].label=='Growing Grounds','our tab, named for the mod')
    for _,p in ipairs({MENU_CLICK,MENU_HOVER,MENU..':Construct',SETUP,TAB_CLICK,WINDOW..':NextTab',WINDOW..':PreTab',WINDOW..':BackAction',RESET,APPLY,SWITCH,CHOICE,SLIDE}) do
        assert(E.registers[p]==1,'hooked once: '..p) end
    assert(E.registers[PAGE..':SetDefault']==nil,'Restore to Default is not hooked')
    assert(logged('[GG] Mod Settings tab: ready in the Mod Settings menu, 34 rows')==1)
    -- crowd relief (PK, 19 Dec 2026): row 29 is the game's own slider, 0 to 10 by whole steps, on 3 without a line
    local crowd=rows[29];local knob=crowd.WBP_OptionSettings_ListContentSlider
    assert(table.concat(crowd.slid,',',1,4)=='3,0,10,1' and crowd.slid[5]==true and table.concat(knob.whole,',')=='3,0,10','the slider row: '..table.concat(crowd.slid,',',1,4))
    assert(crowd.selections==nil and switchOf(crowd).CurrentIsOn==nil,'neither a choice nor a switch')
    -- 300 ms later the values again, unless something changed
    local r5=rows[9];r5:SetSwitcher(true);dock.WBP_OptionSettings_ListContentLR.Current=0;run(300)
    assert(switchOf(r5).CurrentIsOn==false and dock.WBP_OptionSettings_ListContentLR.Current==2,'settled from the live config')
    E.window,E.rows,E.box=w,rows,box
    noErrors('the window made');noGuesses('the window made')
    say('PASS: the window made: our panel, tab and thirty-four rows with the game\'s words; the hooks once; only the dumps\' names')
end

-- 4. A hover is not a change; a change marks the Game Settings page; Apply saves the six keys and updates the live table
do
    local w,rows,box=E.window,E.rows,E.box
    w:clickLeft('game');w:clickMenu(button(w));assert(box:IsVisible() and row1(w).children[1].active,'our panel and tab shown')
    local panel,column,celebration,glow,wave,height,pulse,dock=rows[1],rows[2],rows[7],rows[8],rows[9],rows[10],rows[11],rows[12]
    local lr=dock.WBP_OptionSettings_ListContentLR
    w.GameSettings.SomethingChanged=false
    fire(SWITCH,switchOf(panel));assert(w.GameSettings.SomethingChanged==false,'a hover: nothing to apply')
    fire(SWITCH,obj({}));assert(w.GameSettings.SomethingChanged==false,'a game row is the game\'s')
    panel:SetSwitcher(false);fire(SWITCH,switchOf(panel));assert(w.GameSettings.SomethingChanged==true,'a moved value is a change')
    w.GameSettings.SomethingChanged=false;fire(SWITCH,switchOf(panel));assert(w.GameSettings.SomethingChanged==false,'the same value again is a hover')
    -- the choice row: its hook fires on hover too; a moved word is a change, the same word again is not
    w.GameSettings.SomethingChanged=false;fire(CHOICE,lr);assert(w.GameSettings.SomethingChanged==false,'a hover on the choice: nothing to apply')
    lr.Current=1;fire(CHOICE,lr);assert(w.GameSettings.SomethingChanged==true,'a moved choice is a change')
    w.GameSettings.SomethingChanged=false;fire(CHOICE,lr);assert(w.GameSettings.SomethingChanged==false,'the same word again is a hover')
    wave:SetSwitcher(true);column:SetSwitcher(false)
    local before=get()
    fire(APPLY,w.KeySettings);assert(get()==before and GG.config.standPanel==nil and GG.config.dockEffect=='sparkles','not the Game Settings page: nothing written')
    fire(APPLY,w.GameSettings)
    local t=get()
    assert(t:find("    dockEffect = 'close',",1,true) and GG.config.dockEffect=='close','the word written, the live table follows at once')
    assert(t:find('    standPanel = false,',1,true) and t:find('    standBreaks = false,',1,true) and t:find('    upgradeWave = true,',1,true) and t:find('    placementPulse = false,',1,true)
        and t:find('    upgradeAnimation = true,',1,true) and t:find('    upgradeRibbon = true,',1,true),'the six values written: '..t:sub(-700))
    local a,b=lines(before),lines(t);assert(#a==#b)
    local n=0 for i=1,#a do if a[i]~=b[i] then n=n+1 end end
    assert(n==4,'only the four lines that moved changed ('..n..')')
    assert(GG.config.standPanel==false and GG.config.standBreaks==false and GG.config.upgradeWave==true and GG.config.placementPulse==false and GG.config.upgradeAnimation==true,'the live table follows at once')
    assert(logged('[GG] Mod Settings tab: config.lua saved; off: standPanel, standBreaks, placementPulse, ascension, baseShapes; dock effect: close')==1,'saved line')
    -- applying again without a change writes nothing
    put(t..'-- marker\n');fire(APPLY,w.GameSettings);assert(get():find('-- marker',1,true) and logged('config.lua saved')==1,'no change: no write')
    -- a word the file does not hold yet and a later move: rewritten in place
    put(t);lr.Current=3;fire(CHOICE,lr);fire(APPLY,w.GameSettings)
    assert(get():find("    dockEffect = 'off',",1,true) and GG.config.dockEffect=='off' and not get():find("dockEffect = 'close'",1,true),'a second choice rewrites the same line')
    -- a file it cannot edit: refused, said, and the live table keeps its values
    put('return { standPanel = true }\n');pulse:SetSwitcher(true)
    lr.Current=0;fire(CHOICE,lr);fire(APPLY,w.GameSettings);assert(get()=='return { standPanel = true }\n' and GG.config.placementPulse==false and GG.config.dockEffect=='off' and logged('config.lua not saved')==1,'refused: nothing changed')
    noErrors('apply');noGuesses('apply')
    say('PASS: a hover is not a change; apply saves the six keys, updates the live table, refuses a file of another shape')
end

-- 5. A key absent from an older config.lua shows as on (the docking choice: Catch success), and is added when the player applies
do
    local old='return {\n    growthPercentPerLevel = 4,\n    upgradeAnimation = true\n}\n'
    put(old);start();local w=appear();local box=ours(w);local rows=rowsOf(box)
    for _,i in ipairs({1,2,7,8,9,11}) do assert(switchOf(rows[i]).CurrentIsOn==true,'row '..i..' on without its line') end
    assert(rows[12].WBP_OptionSettings_ListContentLR.Current==0,'the docking choice shows Catch success without its line')
    assert(get()==old,'nothing written by looking')
    rows[2]:SetSwitcher(false);fire(SWITCH,switchOf(rows[2]));fire(APPLY,w.GameSettings)
    local t=get();assert(t:find('    standBreaks = false,',1,true) and t:find('    standPanel = true,',1,true) and t:find('    upgradeAnimation = true,',1,true) and t:find('growthPercentPerLevel = 4,',1,true),'added: '..t)
    assert(t:find("    dockEffect = 'catch',",1,true) and assert(load(t,'=t','t',{}))().dockEffect=='catch','the absent docking line is added as catch')
    -- a word the file holds that is not one of the four reads as catch, and a moved choice replaces it
    put("return {\n    dockEffect = 'rainbow',\n}\n");start({config={dockEffect='rainbow'}});w=appear();rows=rowsOf(ours(w))
    assert(rows[12].WBP_OptionSettings_ListContentLR.Current==0,'an unknown word reads as catch')
    rows[12].WBP_OptionSettings_ListContentLR.Current=1;fire(CHOICE,rows[12].WBP_OptionSettings_ListContentLR);fire(APPLY,w.GameSettings)
    assert(get():find("dockEffect = 'close',",1,true) and not get():find('rainbow',1,true),'the unknown word is replaced')
    -- an unknown word, nothing moved: the choice shows catch, and applying writes nothing (catch is what it already means)
    put("return {\n    dockEffect = 'rainbow',\n}\n");start({config={dockEffect='rainbow'}});w=appear();fire(APPLY,w.GameSettings)
    assert(get()=="return {\n    dockEffect = 'rainbow',\n}\n",'looking and applying changed nothing')
    assert(assert(load(t,'=t','t',{}))().standBreaks==false,'and it loads')
    noErrors('older config');noGuesses('older config')
    say('PASS: a config.lua without the new keys shows them on, and gets them when the player applies')
end

-- 5b. The two base looks switches (PK, 2026-12-12): per player, on by default, display only. They are written and read like the other
-- switches; the glyph's own look rows of the first build are gone (the look is the base's, set in the colour card).
do
    assert(SHIPPED:find('    showBaseColors = true,\n',1,true) and SHIPPED:find('    showBaseGlyphs = true,\n',1,true),'the shipped config.lua names both, on')
    assert(not SHIPPED:find('glyphSize',1,true) and not SHIPPED:find('glyphHeight',1,true) and not SHIPPED:find('glyphBrightness',1,true) and not SHIPPED:find('glyphFaceYou',1,true),'and none of the four per-player look keys')
    assert(SHIPPED:find('    baseColors = true,\n',1,true) and SHIPPED:find('    baseGlyphs = true,\n',1,true),'the host\'s two keys, on')
    -- a player file that still has the old keys: not read, not touched
    local old='return {\n    glyphSize = 14,\n    showBaseGlyphs = true\n}\n'
    assert(Mod.rewrite(old,{showBaseGlyphs=false})=='return {\n    glyphSize = 14,\n    showBaseGlyphs = false\n}\n','an old glyphSize line is left as it is')
    assert(Mod.rewrite(SHIPPED,{glyphSize=20,glyphFaceYou=true})==SHIPPED,'the old keys are not ours any more: ignored')
    assert(Mod.rewrite(SHIPPED,{showBaseColors=1})==nil,'a number is not a switch')
    local off=assert(Mod.rewrite(SHIPPED,{showBaseColors=false,showBaseGlyphs=false}))
    local a,b=lines(SHIPPED),lines(off);local moved=0
    for i=1,#a do if a[i]~=b[i] then moved=moved+1 end end
    assert(#a==#b and moved==2 and off:find('    showBaseColors = false,\n',1,true) and off:find('    showBaseGlyphs = false,\n',1,true),'two lines moved, their values only')
    assert(Mod.rewrite(off,{showBaseColors=true,showBaseGlyphs=true})==SHIPPED,'and back: the same bytes')
    -- the tab: on from the live config, off when it says so, a line you do not have is on
    put(SHIPPED);start({config={showBaseColors=false}});local w=appear();local rows=rowsOf(ours(w))
    assert(#rows==34 and switchOf(rows[14]).CurrentIsOn==false and switchOf(rows[15]).CurrentIsOn==true,'colours off, glyphs on, from the live config')
    assert(rows[14].BP_PalTextBlock_Name.text:find('Show base colours',1,true) and rows[15].BP_PalTextBlock_Name.text:find('Show base glyphs',1,true),'their labels')
    -- Apply: both written, the live table follows at once, said among the switches turned off
    put(SHIPPED);rows[15]:SetSwitcher(false);fire(SWITCH,switchOf(rows[15]));fire(APPLY,w.GameSettings)
    local t=get()
    assert(t:find('    showBaseColors = false,\n',1,true) and t:find('    showBaseGlyphs = false,\n',1,true),'written: '..t)
    assert(GG.config.showBaseColors==false and GG.config.showBaseGlyphs==false,'the live table follows')
    assert(logged('off: showBaseColors, showBaseGlyphs')==1,'said with the switches that are off')
    -- since 16 Dec 2026 the host's switches are rows too: written as they show (on)
    assert(GG.config.baseColors==true and GG.config.baseGlyphs==true,'the host\'s keys written as their rows show')
    -- an older config.lua without the lines: both on, and added when applying
    local older='return {\n    upgradeAnimation = true\n}\n'
    put(older);start();w=appear();rows=rowsOf(ours(w))
    assert(switchOf(rows[14]).CurrentIsOn==true and switchOf(rows[15]).CurrentIsOn==true and get()==older,'on without their lines, nothing written by looking')
    rows[2]:SetSwitcher(false);fire(SWITCH,switchOf(rows[2]));fire(APPLY,w.GameSettings)
    t=get();assert(t:find('    showBaseColors = true,',1,true) and t:find('    showBaseGlyphs = true,',1,true) and assert(load(t,'=t','t',{}))().showBaseGlyphs==true,'added as on: '..t)
    -- the two research lab switches (moved from Palished, PK 2026-12-15): on in the shipped file, in rows 20 and 21, written and read like the others
    assert(SHIPPED:find('    researchColors = true,\n',1,true) and SHIPPED:find('    researchParallax = true,\n',1,true),'the shipped config.lua names both, on')
    put(SHIPPED);start({config={researchColors=false}});w=appear();rows=rowsOf(ours(w))
    assert(#rows==34 and switchOf(rows[20]).CurrentIsOn==false and switchOf(rows[21]).CurrentIsOn==true,'lab colours off, background on, from the live config')
    local offr=assert(Mod.rewrite(SHIPPED,{researchColors=false,researchParallax=false}))
    assert(offr:find('    researchColors = false,\n',1,true) and offr:find('    researchParallax = false,\n',1,true) and Mod.rewrite(offr,{researchColors=true,researchParallax=true})==SHIPPED,'both lines rewritten in place and back')
    put(SHIPPED);rows[21]:SetSwitcher(false);fire(SWITCH,switchOf(rows[21]));fire(APPLY,w.GameSettings)
    t=get();assert(t:find('    researchParallax = false,\n',1,true) and t:find('    researchColors = false,\n',1,true),'written: '..t)
    assert(GG.config.researchColors==false and GG.config.researchParallax==false and logged('off: researchColors, researchParallax')==1,'the live table follows, said among the switches turned off')
    put(older);start();w=appear();rows=rowsOf(ours(w))
    assert(switchOf(rows[20]).CurrentIsOn==true and switchOf(rows[21]).CurrentIsOn==true and get()==older,'on without their lines, nothing written by looking')
    rows[2]:SetSwitcher(false);fire(SWITCH,switchOf(rows[2]));fire(APPLY,w.GameSettings)
    t=get();assert(assert(load(t,'=t','t',{}))().researchColors==true and assert(load(t,'=t','t',{}))().researchParallax==true,'added as on: '..t)
    noErrors('base looks');noGuesses('base looks')
    say('PASS: the base looks switches: on by default, written like the others, the old glyph keys ignored, display only')
end

-- Shape settings use stable ids on disk even if the player changes language.
do
    local previous="return {\n    crowdRelief = 3, -- preserve this line\n}\n"
    put(previous);start()
    local w=appear()
    local r=rowsOf(ours(w))
    assert(not switchOf(r[30]).CurrentIsOn and switchOf(r[32]).CurrentIsOn)
    assert(table.concat(r[31].selections,'|')=='Circle|Square|Hexagon|Octagon|Pentagon|Triangle|Rounded|Rectangle|Oval|Capsule')
    assert(table.concat(r[33].selections,'|')=='Same area|Enclose circle|Fit inside')
    local shape,size=r[31].WBP_OptionSettings_ListContentLR,r[33].WBP_OptionSettings_ListContentLR
    assert(shape.Current==0 and size.Current==0)
    local price=r[34].WBP_OptionSettings_ListContentLR
    assert(r[34].selections[price.Current+1]=='1000 Gold Coins' and r[34].selections[1]=='Free')
    assert(r[34].selections[#r[34].selections]=='1000000 Gold Coins')
    fire(APPLY,w.GameSettings)
    assert(get()==previous,'opening and applying without changes leaves older configs alone')
    r[30]:SetSwitcher(true);fire(SWITCH,switchOf(r[30]))
    r[32]:SetSwitcher(false);fire(SWITCH,switchOf(r[32]))
    shape.Current=9;fire(CHOICE,shape)
    size.Current=2;fire(CHOICE,size)
    fire(APPLY,w.GameSettings)
    local saved=assert(load(get(),'=saved','t',{}))()
    assert(get():find('crowdRelief = 3, -- preserve this line',1,true))
    assert(saved.baseShapes and saved.baseShapePerBase==false and saved.baseShapeDefault=='capsule' and saved.baseShapeSizing=='inside')
    assert(logged('restart the game for base shape settings')==1)
    start({config=saved,language='fr'})
    w=appear();r=rowsOf(ours(w))
    assert(switchOf(r[30]).CurrentIsOn and not switchOf(r[32]).CurrentIsOn)
    assert(r[31].WBP_OptionSettings_ListContentLR.Current==9 and r[31].selections[2]=='Carré')
    assert(r[33].WBP_OptionSettings_ListContentLR.Current==2 and r[33].selections[1]=='Même aire')
    assert(saved.baseShapePrice==1000 and Mod.HOST.baseShapePrice)
    assert(Mod.choice('baseShapePrice',nil)==1000 and Mod.choice('baseShapePrice','0')==1000)
    assert(Mod.choice('baseShapePrice',-1)==0 and Mod.choice('baseShapePrice',1000001)==1000000)
    assert(Mod.choice('baseShapePrice',1234.5)==1234)
    assert(not Mod.rewrite(SHIPPED,{baseShapePrice=-1}))
    assert(not Mod.rewrite(SHIPPED,{baseShapePrice=1000001}))
    assert(not Mod.rewrite(SHIPPED,{baseShapePrice=1.5}))
    local customPrice=assert(Mod.rewrite(SHIPPED,{baseShapePrice=1234}))
    put(customPrice);start({config={baseShapePrice=1234},language='fr'})
    w=appear();r=rowsOf(ours(w));price=r[34].WBP_OptionSettings_ListContentLR
    local selections=table.concat(r[34].selections,'|')
    assert(selections:find('1000 pièces d’or|1234 pièces d’or|2500 pièces d’or',1,true))
    assert(r[34].selections[price.Current+1]=='1234 pièces d’or' and r[34].selections[1]=='Gratuit')
    fire(APPLY,w.GameSettings)
    assert(get()==customPrice,'an in-between price stays unchanged')
    price.Current=0;fire(CHOICE,price);fire(APPLY,w.GameSettings)
    assert(assert(load(get(),'=saved','t',{}))().baseShapePrice==0 and logged('restart the game for base shape settings')==1)
    local shapeTexts=dofile(root..'src/shape_ui_texts.lua')
    for _,culture in ipairs({'en','fr','de','es','es-MX','it','pt-BR','pl','ru','tr','id','vi','th','ja','ko','zh-Hans','zh-Hant'}) do
        local words=shapeTexts.get(culture)
        for _,key in ipairs({'modsShapePrice','free','unavailable'}) do
            assert(type(words[key])=='string' and words[key]~='',culture..' '..key)
        end
        for _,key in ipairs({'price','shortfall'}) do
            local _,formats=words[key]:gsub('%%d','')
            assert(formats==1 and words[key]:format(1234):find('1234',1,true),culture..' '..key)
        end
    end
    assert(Mod.choice('baseShapeDefault','missing')=='circle' and Mod.choice('baseShapeSizing','missing')=='equal')
    assert(not Mod.rewrite(SHIPPED,{baseShapeDefault='missing'}))
    assert(not Mod.rewrite(SHIPPED,{baseShapeSizing='missing'}))
    assert(not Mod.rewrite(SHIPPED,{baseShapes='true'}))
    local legacy=assert(Mod.rewrite(previous,{baseShapes=false,baseShapeDefault='circle',baseShapePerBase=true,baseShapeSizing='equal'}))
    assert(Mod.rewrite(legacy,{baseShapes=false,baseShapeDefault='circle',baseShapePerBase=true,baseShapeSizing='equal'})==legacy)
    noErrors('base shapes');noGuesses('base shapes')
    say('PASS: host-only shape rows, opt-in, local labels and old config migration')
end

-- 5c. The rows of 16 Dec 2026 (PK: every setting but the six bonuses): numbers written bare, Fight Lucky Pals the other way
-- round from its key, base care said to wait for the next start; a number set by hand between two steps is a place of its own.
do
    put(SHIPPED);start();local w=appear();local rows=rowsOf(ours(w))
    local height,lucky,san,bed=rows[10],rows[4],rows[5],rows[25]
    height.WBP_OptionSettings_ListContentLR.Current=6;fire(CHOICE,height.WBP_OptionSettings_ListContentLR)
    lucky:SetSwitcher(false);fire(SWITCH,switchOf(lucky))
    san.WBP_OptionSettings_ListContentLR.Current=0;fire(CHOICE,san.WBP_OptionSettings_ListContentLR)
    fire(APPLY,w.GameSettings)
    local t=get()
    assert(t:find('    upgradeEffectHeight = 1000,',1,true) and t:find('    standIgnoreLuckyPals = true,',1,true) and t:find('    standRestSanity = 0,',1,true),'written: '..t)
    assert(GG.config.upgradeEffectHeight==1000 and GG.config.standIgnoreLuckyPals==true and GG.config.standRestSanity==0,'the live table follows')
    assert(logged('off: standIgnoreLuckyPals, ascension, baseShapes;')==1,'Fight Lucky Pals is off alongside experimental research')
    assert(logged('next start')==0,'base care untouched: no restart line')
    bed:SetSwitcher(false);fire(SWITCH,switchOf(bed));fire(APPLY,w.GameSettings)
    assert(GG.config.bedSnap==false and logged('base care switches take effect at the next start')==1,'base care waits for the next start')
    -- a number set by hand between two steps: its own place in the row, kept when nothing moves
    put((SHIPPED:gsub('standRestSanity = 30','standRestSanity = 33')));start({config={standRestSanity=33}});w=appear();rows=rowsOf(ours(w))
    local picks=table.concat(rows[5].selections,'|')
    assert(picks:find('|30|33|35|',1,true) and rows[5].selections[rows[5].WBP_OptionSettings_ListContentLR.Current+1]=='33','33 shown in its place: '..picks)
    local before=get();fire(APPLY,w.GameSettings);assert(get()==before,'nothing moved: nothing written')
    noErrors('new rows');noGuesses('new rows')
    say('PASS: the rows of 16 Dec: numbers written bare, Fight Lucky Pals inverted, base care at the next start, a hand-set number kept')
end

-- 6. A dedicated server has no window: if one is announced all the same, nothing is made
do
    put(SHIPPED);start({dedicated=true});local w=newWindow();E.notify(w);run(100);run(500)
    assert(not page(w) and #E.jobs==0 and E.created==0 and not E.registers[APPLY] and not E.registers[SWITCH],'a dedicated server makes nothing: no page, no widget, no hook, no timer')
    noErrors('dedicated')
    say('PASS: a dedicated server makes no tab, no hook and no timer')
end

-- 7. A window closed and another made at the same address (the engine reuses memory): the panel is built again in the new one
do
    put(SHIPPED);start();local w=appear();assert(ours(w))
    local w2=appear({address=w.address});assert(ours(w2) and ours(w2)~=ours(w) and #rowsOf(ours(w2))==34,'the new window has its panel and rows')
    for _,r in ipairs(rowsOf(ours(w2))) do assert(r.constructs==1 and r.BP_PalTextBlock_Name.text~='default') end
    -- the game builds its pages again: ours again after it, once
    local made=E.created;fire(RESET,w2);run(100);assert(E.created==made,'a ResetInnerSettingWidgets that kept our panel builds nothing twice')
    noErrors('reuse');noGuesses('reuse')
    say('PASS: a new window at an old address gets its own panel; a reset that kept it builds nothing twice')
end

-- 8. The window not ready at 100 ms: tried again at 600; never ready: said once
do
    put(SHIPPED);start();local w=newWindow({notReady=true});E.notify(w);run(100)
    assert(not ours(w),'not yet')
    w.GameSettings.VerticalBoxs=array({panel('a'),panel('b'),panel('c')});run(500);assert(ours(w),'made on the second try')
    start();w=newWindow({notReady=true});E.notify(w);run(100);run(500)
    assert(not ours(w) and logged('Mod Settings tab: the Settings window was not ready')==1,'said once')
    noErrors('not ready')
    say('PASS: a window not ready is tried again, then said once')
end

-- 9. The words follow the game's language
do
    put(SHIPPED);start({language='fr'});local w=appear();local box=ours(w)
    assert(titles(box)=='Poste de surveillance,Amélioration de la base,Sphères,Couleurs et glyphes des bases,Laboratoire de recherche,Coffres,Soins de la base (au prochain démarrage),Panneau de la base,Bases très peuplées,Formes des bases (expérimental, redémarrage requis)' and byLabel(box,'Alléger les Pals hors de vue (0 = désactivé)') and byLabel(box,'Couleurs des bases (hôte)') and byLabel(box,'Panneau des réglages') and byLabel(box,'Afficher les couleurs des bases') and byLabel(box,'Afficher les glyphes des bases'),'French titles and labels')
    local dockRow=byLabel(box,"Effet de l'arrimage");assert(dockRow and table.concat(dockRow.selections,'|')=='Capture réussie|Étincelles de capture|Étincelles dorées|Désactivé','French docking row and its four words')
    local height=byLabel(box,'Hauteur de la lueur');assert(height and table.concat(height.selections,'|'):find('^1 m|2 m'),'the height in metres')
    local san=byLabel(box,'Repos sous la SAN');assert(san and san.selections[1]=='Désactivé','SAN 0 reads as the French Off')
    noErrors('french')
    say('PASS: the tab speaks the game\'s language')
end

-- 3b. The pictures (PK: "the picture in the settings"; 2026-12-12: "make both gif the same sizing ... Sizing also for the
--     monitoring stand", "when i load those settings i have a lag spike"): each section has a centred row of two boxes of
--     one size, 350 x 220, 12 apart, between its title and its rows; nothing is imported while the window opens; once our
--     tab is on screen the pictures come in, one a step; a missing file or one the engine refuses leaves an empty box, said once
local function shipTo(rel)
    local f=assert(io.open(root..rel,'rb'),'shipped: '..rel);local b=f:read('a');f:close()
    os.execute('mkdir -p "'..dir..'/assets"')
    local o=assert(io.open(dir..'/'..rel,'wb'));o:write(b);o:close()
end
local SHEETS={'assets/settings-stand-panel.jpg','assets/settings-stand-pals.jpg','assets/settings-upgrade.jpg','assets/settings-upgrade-game.jpg',
    'assets/settings-dock.jpg','assets/settings-base-look.jpg','assets/settings-colour-card.jpg','assets/settings-lab-colours.jpg',
    'assets/settings-bed-count.jpg'}
local VIDEOS={'assets/settings-upgrade.mp4','assets/settings-upgrade-game.mp4','assets/settings-dock.mp4'}
local function rowOf(box,si) for i,c in ipairs(box.children) do if c.name=='GrowingGroundsPictures'..si then return c,i end end end
local function imageOf(frame) local c=frame.children[1];if c and c.children then return c.children[1] end return c end
local function showOurs(w) w:clickLeft('game');w:clickMenu(button(w)) end
do
    for _,rel in ipairs(SHEETS) do shipTo(rel) end
    put(SHIPPED);start()
    local w=appear();local box=ours(w)
    assert(#(E.imports or {})==0,'nothing imported while the window opens')
    for _,si in ipairs({1,2,4}) do
        local row,at=rowOf(box,si)
        assert(row and box.children[at-1].name=='GrowingGroundsSection'..si and row.Slot.HorizontalAlignment==2,'section '..si..': one centred row under its title')
        assert(#row.children==2 and row.children[2].Slot.Padding.Left==12,'two pictures, 12 apart')
        for k,frame in ipairs(row.children) do
            assert(frame.name=='GrowingGroundsPicture'..si..(k>1 and '_'..k or '') and frame.kind=='/Script/UMG.SizeBox' and frame.width==350 and frame.height==220,'a box of one size: '..frame.name)
            local img=imageOf(frame);assert(img and img.visibility==1 and not img.texture,'empty until its picture is in')
        end
    end
    assert(rowOf(box,1)==box.children[select(2,rowOf(box,1))] and rowsOf(box)[1]==box.children[select(2,rowOf(box,1))+1],'the stand row right above the stand rows')
    assert(rowsOf(box)[7]==box.children[select(2,rowOf(box,2))+1],'the upgrade row right above the upgrade rows')
    assert(rowsOf(box)[14]==box.children[select(2,rowOf(box,4))+1],'the colours and glyphs row right above their rows')
    -- PK, 2026-12-16 ("some visual would be nice to have in the settings"): the spheres, the lab and base care have one
    -- picture each, alone under their title, centred, of the same size; the chests none
    for _,c in ipairs(box.children) do assert(not c.name:find('^GrowingGroundsPictures?6'),'no picture for the chests') end
    for _,si in ipairs({3,5,7}) do
        local at;for i,c in ipairs(box.children) do if c.name=='GrowingGroundsPicture'..si then at=i end end
        local frame=box.children[at]
        assert(at and box.children[at-1].name=='GrowingGroundsSection'..si and frame.Slot.HorizontalAlignment==2,'section '..si..': one centred picture under its title')
        assert(frame.kind=='/Script/UMG.SizeBox' and frame.width==350 and frame.height==220 and not rowOf(box,si),'alone, of one size')
    end
    local stand=rowOf(box,1)
    assert(stand.children[1].clipping==nil and imageOf(stand.children[1]).parent==stand.children[1],'a still sits in its box')
    -- on screen: one a step, in the sections' order
    showOurs(w);run(100)
    assert(#E.imports==1 and E.imports[1]==dir..'/assets/settings-stand-panel.jpg','one a step, from the mod folder')
    for _=1,8 do run(100) end
    for i,rel in ipairs(SHEETS) do assert(E.imports[i]==dir..'/'..rel,'imported in order: '..rel) end
    assert(imageOf(stand.children[1]).texture.name=='settings-stand-panel' and imageOf(stand.children[1]).visibility==4,'the panel shown')
    assert(imageOf(stand.children[2]).texture.name=='settings-stand-pals' and imageOf(stand.children[2]).visibility==4,'the Pal list shown')
    assert(logged('Mod Settings tab: 9 pictures in, ')==1,'the time it took, said once')
    assert(#rowsOf(box)==34,'the rows still')
    -- refused by the engine, then absent: an empty box, said once, the rows there
    put(SHIPPED);start({refuse=true})
    w=appear();box=ours(w);showOurs(w);for _=1,10 do run(100) end
    local pic=imageOf(rowOf(box,1).children[1])
    assert(pic.visibility==1 and not pic.texture and #rowsOf(box)==34 and logged('the engine refused assets/settings-stand-panel.jpg')==1,'refused: empty, said')
    os.remove(dir..'/assets/settings-stand-panel.jpg')
    put(SHIPPED);start()
    w=appear();box=ours(w);showOurs(w);for _=1,10 do run(100) end
    pic=imageOf(rowOf(box,1).children[1])
    assert(pic.visibility==1 and #rowsOf(box)==34 and logged('picture not found: assets/settings-stand-panel.jpg')==1,'absent: empty, said')
    assert(imageOf(rowOf(box,1).children[2]).texture,'the other picture comes in')
    shipTo('assets/settings-stand-panel.jpg')
    say('PASS: two boxes of one size per section; nothing imported as the window opens; one a step once shown; missing or refused, an empty box, said')
end

-- 3c. The Effects clips (PK: "put the gif ... like 3 to 4 seconds of it"): each is a video over its still, played by the
--     game's media player once the stills are in, one opened a step; the video takes the still's place once it has drawn a
--     frame; it plays while our tab is on screen, pauses else, and closes with its window; a video missing, refused or
--     failing leaves its still, said once, and the other plays on
do
    for _,rel in ipairs(SHEETS) do shipTo(rel) end
    for _,rel in ipairs(VIDEOS) do shipTo(rel) end
    put(SHIPPED);start()
    local w=appear();local box=ours(w);local row=rowOf(box,2)
    local glowBox,gameBox=row.children[1],row.children[2]
    local glow,game=imageOf(glowBox),imageOf(gameBox)
    assert(glow.parent==glowBox and glowBox.clipping==nil,'the still sits in its box: no sheet, nothing cut')
    -- hidden, then our panel visible with the page not on screen: nothing loads
    box:SetVisibility(1);run(100);run(500)
    assert(#(E.imports or {})==0 and #E.players==0,'hidden: nothing loads')
    box:SetVisibility(4);run(500)
    assert(#(E.imports or {})==0 and #E.players==0,'the page not shown: nothing loads')
    showOurs(w);assert(box:IsVisible(),'our tab on screen')
    run(500);for _=1,8 do run(100) end
    assert(#E.imports==9 and glow.texture.name=='settings-upgrade' and game.texture.name=='settings-upgrade-game' and #E.players==0,'both stills in, no video yet')
    run(100)
    assert(#E.players==1 and E.players[1].source.FilePath==dir..'/assets/settings-upgrade.mp4' and E.players[1].looping==true,'then the glow video, looping')
    run(100)
    assert(#E.players==2 and E.players[2].source.FilePath==dir..'/assets/settings-upgrade-game.mp4','then the game video')
    assert(logged('settings-upgrade.mp4 opened in ')==1 and logged('settings-upgrade-game.mp4 opened in ')==1,'each opening timed in the log')
    run(100)
    assert(#E.players==3 and E.players[3].source.FilePath==dir..'/assets/settings-dock.mp4','then the docked spheres (Pal spheres)')
    run(100);run(500)
    assert(not glow.resource and not game.resource,'no frame drawn yet: the stills stay')
    E.frameWidth=350;run(500)
    assert(glow.resource and glow.resource.player==E.players[1] and game.resource.player==E.players[2],'a frame drawn: each video takes its still\'s place')
    assert(logged('settings-upgrade.mp4 plays')==1,'said once')
    run(500);assert(#E.players==3 and logged('settings-upgrade.mp4 plays')==1,'nothing made again')
    box:SetVisibility(1);run(500)
    assert(E.players[1].state=='paused' and E.players[2].state=='paused','hidden: paused')
    box:SetVisibility(4);run(500)
    assert(E.players[1].state=='playing' and E.players[2].state=='playing','shown again: playing')
    -- A re-used address must never make a stale queued call safe. Count
    -- even calls hidden by pcall or by the settings timer's guard.
    local touches=0
    local function stale() touches=touches+1;error('retired object') end
    local function retire(owner)
        owner.GetAddress,owner.IsValid=stale,stale
        for _,m in ipairs(E.players) do
            m.IsValid,m.GetFullName,m.Close,m.Play,m.Pause=stale,stale,stale,stale,stale
        end
    end
    E.notify(newWindow({address=w.address}))
    retire(w);run(500);run(300)
    assert(touches==0,'replaced window was accessed')
    put(SHIPPED);start();w=appear();showOurs(w);for _=1,14 do run(100) end
    assert(#E.players==3,'travel with three active previews')
    E.mapHook();retire(w);run(500);run(300);run(100)
    assert(touches==0 and #E.jobs==0,'a stale callback touched the old window or player after travel')
    w=appear();showOurs(w);for _=1,14 do run(100) end
    assert(#E.players==6 and E.players[4].state=='playing','a fresh page can play videos after travel')
    E.players[4].name='recycled';E.players[5].alive=false
    run(500)
    assert(E.players[4].state~='closed' and E.players[5].state~='closed','no close on invalid or recycled players')
    -- a video missing: its still stays, said once; the other plays
    os.remove(dir..'/assets/settings-upgrade.mp4')
    put(SHIPPED);start();w=appear();box=ours(w);showOurs(w);for _=1,14 do run(100) end
    row=rowOf(box,2);glow,game=imageOf(row.children[1]),imageOf(row.children[2])
    E.frameWidth=350;run(500)
    assert(#E.players==2 and glow.texture.name=='settings-upgrade' and not glow.resource and game.resource,'missing video: the still stays, the others play')
    assert(logged('video not found: assets/settings-upgrade.mp4; its still stays')==1,'said')
    shipTo('assets/settings-upgrade.mp4')
    -- a game that cannot play it: the stills stay, said once each
    put(SHIPPED);start({noVideo=true});w=appear();box=ours(w);showOurs(w);for _=1,14 do run(100) end
    row=rowOf(box,2);glow=imageOf(row.children[1]);E.frameWidth=350;run(500)
    assert(glow.texture.name=='settings-upgrade' and not glow.resource and logged('the game cannot play assets/settings-upgrade.mp4; its still stays')==1,'refused: the still stays, said')
    -- a player that fails while it plays: that clip closes, its still is back, said once; the panel lives on
    put(SHIPPED);start();w=appear();box=ours(w);showOurs(w);for _=1,14 do run(100) end
    row=rowOf(box,2);glow=imageOf(row.children[1]);E.frameWidth=350;run(500)
    assert(glow.resource,'playing')
    box:SetVisibility(1);run(500);E.playFails=true;box:SetVisibility(4);run(500);E.playFails=nil
    assert(E.players[1].state=='closed' and logged('settings-upgrade.mp4 stopped: ')==1 and #errors==0,'a failing player: closed, said, no error out of the timer')
    assert(not glow.resource and glow.texture.name=='settings-upgrade','its still is back')
    run(500);assert(#rowsOf(box)==34,'the panel lives on')
    say('PASS: previews pause while hidden, ignore retired windows and players, restart after travel and fall back to stills')
end

-- 12. The crowd relief slider (review of 20 Dec 2026): a drag marks the window, and so does a keyboard or gamepad step, which
--     goes through the slider widget's AddConstantValue / AddPercent and not through its "moved" event; Apply writes the whole step
do
    local STEP_A,STEP_P=OPT..'WBP_OptionSettings_ListContentSlider.WBP_OptionSettings_ListContentSlider_C:AddConstantValue',
        OPT..'WBP_OptionSettings_ListContentSlider.WBP_OptionSettings_ListContentSlider_C:AddPercent'
    put(SHIPPED);start();local w=appear();local box=ours(w);local rows=rowsOf(box)
    w:clickLeft('game');w:clickMenu(button(w))
    local knob=rows[29].WBP_OptionSettings_ListContentSlider
    assert(E.registers[STEP_A]==1 and E.registers[STEP_P]==1,'the two step functions are hooked once')
    w.GameSettings.SomethingChanged=false
    fire(SLIDE,knob);fire(STEP_A,knob);run(50);assert(w.GameSettings.SomethingChanged==false,'a hover, or a step that moved nothing: nothing to apply')
    fire(STEP_A,obj({}));run(50);assert(w.GameSettings.SomethingChanged==false,'a slider of the game or of another panel is not ours')
    knob.CurrentValue=6;fire(STEP_A,knob);assert(w.GameSettings.SomethingChanged==true,'a keyboard or gamepad step is a change')
    w.GameSettings.SomethingChanged=false;run(50);assert(w.GameSettings.SomethingChanged==false,'the second look finds the same value')
    fire(STEP_P,knob);knob.CurrentValue=7;assert(w.GameSettings.SomethingChanged==false,'a hook that ran before the widget took its value')
    run(50);assert(w.GameSettings.SomethingChanged==true,'is caught a moment later')
    knob.CurrentValue=9.6;fire(SLIDE,knob);fire(APPLY,w.GameSettings)
    assert(get():find('    crowdRelief = 10,\n',1,true) and GG.config.crowdRelief==10,'a drag to 9.6 is saved as the whole step 10; the live table follows: '..get():sub(-200))
    noErrors('slider');noGuesses('slider')
    say('PASS: the slider row: a drag, a keyboard or a gamepad step mark the window; apply writes the whole step')
end
