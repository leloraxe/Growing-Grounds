-- The reflected names and the canvas layout are from an actual lab menu.
local root=assert(arg[1])
local A=dofile(root..'src/ascension.lua')
local now,unlocked=0,false
local widget={}
function widget:GetFullName() return self.name end
function widget:GetClass() return 'Text' end
function widget:GetParent() return self.parent end
function widget:GetChildrenCount() return #self end
function widget:GetChildAt(i) return self[i+1] end
function widget:SetVisibility(v) self.visibility=v end
function widget:GetVisibility() return self.visibility or 4 end
function widget:IsVisible() return self:GetVisibility()~=1 end
function widget:SetColorAndOpacity(c) self.tint=c.SpecifiedColor or c end
function widget:SetLevelHeight(level,_,job) self.level,self.job=level,job end
function widget:SetPosition(p) self.pos=p end
function widget:SetSize(s) self.size=s end
function widget:SetFont(_) end
function widget:SetJustification(j) self.justification=j end
function widget:SetText(s) self.text=s end
function widget:GetText() return {ToString=function() return self.text end} end
function widget:SetAnchors(_) end
function widget:SetAlignment(_) end
function widget:SetOffsets(_) end
function widget:SetRenderTransformAngle(_) end
local function make(name) return setmetatable({name=name},{__index=widget}) end
function widget:AddChildToCanvas(w)
    self[#self+1]=w
    w.parent,w.Slot=self,make()
    return w.Slot
end
local function canvas(name)
    local w=make(name)
    w.WidgetTree={RootWidget=make()}
    w.Icon=make()
    return w
end
function FText(text) return text end
local E={
    valid=function(w) return w~=nil end, culture=function() return 'en' end, config={},
    util={read=function(f) return f() end},
    objects={find=function() return {GetRealTimeSeconds=function() return now end} end},
    widgets={maker=function() return {make=make,native=make} end}
}
local U=dofile(root..'src/ascension_ui.lua')(E,{rules=A,atWidget=function() return {unlocked=unlocked} end})
local menu,tree,row=make(),make(),canvas('Ascension entry')
menu.Vertical_Research_List,menu.WBP_Research_Tree=make(),tree
menu.WBP_IconPalWork,menu.Text_PalWork=canvas(),make()
row['Work Type']=6
row.Text_LevelNum_1,row.Text_LevelNum_2,row.Text_PalWorkName=make(),make(),make()
row.WBP_IconPalWork=canvas()
menu.Vertical_Research_List:AddChildToCanvas(row)
local baseRow=canvas('Labor Ascension entry')
baseRow['Work Type']=A.baseCategory
baseRow.Text_LevelNum_1,baseRow.Text_LevelNum_2,baseRow.Text_PalWorkName=make(),make(),make()
baseRow.WBP_IconPalWork=canvas()
menu.Vertical_Research_List:AddChildToCanvas(baseRow)
local bands=make()
tree.CanvasPanel_Nodes,tree.CanvasPanel_NodeLines=make(),make()
for i=1,8 do
    local b=make()
    b.Spacer,b.Image_Base,b.WBP_ResearchEffectIcon={Slot=make()},make(),make()
    bands:AddChildToCanvas(b)

end
tree.WBP_Research_TreeLv_7=bands[7]
local function build(category)
tree.CanvasPanel_Nodes,tree.CanvasPanel_NodeLines=make(),make()
for i,id in ipairs(A.projects[category]) do
    if category==A.category and i>1 then for _=1,2 do tree.CanvasPanel_NodeLines:AddChildToCanvas(make()) end end
    local node=canvas(id)
    node['Research Id']={ToString=function() return id end}
    tree.CanvasPanel_Nodes:AddChildToCanvas(node)
end
end
build(A.category)
local labor,hunt=make(),make()
labor['Work Type'],hunt['Work Type']=5,9
hunt.Text_PalWorkName=make()
menu.Vertical_Research_List:AddChildToCanvas(labor)
menu.Vertical_Research_List:AddChildToCanvas(hunt)
function menu:OnResearchEntryClicked(k) tree.ResearchType=k end
local state={menu=menu,field=false}
assert(not U.tick(state) and labor.visibility==4 and hunt.visibility==1)
assert(baseRow.visibility==1 and row.visibility==1)
state.field=true
tree.ResearchType=2
assert(not U.tick(state) and row.visibility==1)
assert(labor.visibility==1 and hunt.visibility==4 and tree.ResearchType==9)
unlocked=true
assert(U.tick(state) and row.visibility==4 and row.Text_PalWorkName.text=='Ascension')
assert(#state.pieces==32 and not state.layout)
tree.ResearchType=6
assert(U.tick(state) and menu.Text_PalWork.text=='Ascension' and menu.WBP_IconPalWork.Icon.visibility==2)
local first=state.pieces[1].tint
now=2.5
assert(U.tick(state) and state.pieces[1].tint.G~=first.G and #row.WidgetTree.RootWidget==32)
for i,node in ipairs(tree.CanvasPanel_Nodes) do
    assert(node.Slot.pos.Y==120*i-60 and bands[i+3].level==i+2 and bands[i+3].job==5)
    assert(#node.WidgetTree.RootWidget==1 and state.layout.labels[i].text==A.rewards[i].en[1])
end
assert(baseRow.visibility==1 and bands[7].visibility==1 and bands[8].visibility==1)
tree.ResearchType=14
assert(U.tick(state) and tree.ResearchType==9 and not state.layout and menu.WBP_IconPalWork.Icon.visibility==4)
state={menu=menu,field=false}
unlocked=false
assert(not U.tick(state) and row.visibility==1 and baseRow.visibility==1 and tree.ResearchType==5)
unlocked=true
assert(U.tick(state) and baseRow.visibility==4 and row.visibility==1 and hunt.visibility==1)
baseRow.Text_PalWorkName:SetText('All')
assert(U.tick(state) and baseRow.Text_PalWorkName.text=='Ascension' and #baseRow.WidgetTree.RootWidget==32)
build(A.baseCategory)
tree.ResearchType=14
assert(U.tick(state) and #state.layout.labels==4 and state.layout.labels[1].text=='Prosperity'
    and state.layout.labels[2].text=='Overdrive' and state.layout.labels[3].text=='Genesis'
    and state.layout.labels[4].text=='Eden')
assert(bands[8].level==9 and bands[8].job==5 and bands[8].Spacer.Slot.size.Y==200)
assert(bands[6].visibility==1 and bands[7].visibility==1 and bands[8].visibility==4)
assert(#tree.CanvasPanel_NodeLines==0)
for i,node in ipairs(tree.CanvasPanel_Nodes) do
    assert(node.Slot.pos.Y==70 and node.Slot.pos.X==(i-2.5)*154)
    local label=state.layout.labels[i]
    assert(label.justification==1 and label.Slot.pos.Y>0 and label.Slot.pos.X==0)
end
tree.ResearchType=6
assert(U.tick(state) and tree.ResearchType==5 and not state.layout)
print('Independent Ascension tabs, stage labels, locked states, focus redirection and animation passed')
