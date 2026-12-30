-- One native research category per final page, filtered by the stand in use.
return function(E, M)
    local U, valid, read = {}, E.valid, E.util.read
    local A=M.rules
    local menuClass='/Game/Pal/Blueprint/UI/UserInterface/IngameMenu/Research/WBP_ResearchMenu.WBP_ResearchMenu_C'
    local K=E.widgets or dofile(E.root..'src/widgets.lua')(E)
    local maker=K.maker('GG_Ascension_')
    local active
    local WHITE={R=1,G=1,B=1,A=1}
    -- Three staggered channels in a highlight moving along a pearl white base.
    function U.light(t,position,amount)
        local phase=(position-t/5)%1
        local peak=math.max(0,math.cos(phase*math.pi*2))^3
        local function channel(offset)
            return 1-amount*peak*(0.5-0.5*math.cos((phase*2+t/8+offset)*math.pi*2))
        end
        return {R=channel(0),G=channel(-1/3),B=channel(1/3),A=1}
    end
    local function textColor(w,c)
        w:SetColorAndOpacity({SpecifiedColor=c,ColorUseRule=0})
    end
    local function image(parent, owner)
        local img=maker.native(owner,'Image')
        img:SetVisibility(3)
        return img,parent:AddChildToCanvas(img)
    end
    -- The work icon is a green texture. Cover its space with an original
    -- double diamond, hiding the original only while this page is selected.
    local function emblem(holder)
        local root=holder.WidgetTree.RootWidget
        local owner={screen=holder,classes={}}
        local pieces={}
        for i,scale in ipairs({0.64,0.44,0.24}) do
            local img,slot=image(root,owner)
            local edge=(1-scale)/2
            slot:SetAnchors({Minimum={X=edge,Y=edge},Maximum={X=1-edge,Y=1-edge}})
            slot:SetOffsets({Left=0,Top=0,Right=0,Bottom=0})
            img:SetRenderTransformAngle(45)
            img:SetColorAndOpacity(i==2 and {R=0.035,G=0.065,B=0.12,A=1} or WHITE)
            pieces[i]=img
        end
        local original=holder.Icon:GetVisibility()
        return function(on,c)
            holder.Icon:SetVisibility(on and 2 or original)
            for i,img in ipairs(pieces) do
                img:SetVisibility(on and 3 or 1)
                if on and i==3 then img:SetColorAndOpacity(c) end
            end
        end
    end
    local function ribbon(row)
        local root=row.WidgetTree.RootWidget
        local owner={screen=row,classes={}}
        local pieces={}
        for i=1,32 do
            local img,slot=image(root,owner)
            slot:SetAnchors({Minimum={X=(i-1)/32,Y=1},Maximum={X=i/32,Y=1}})
            slot:SetOffsets({Left=0,Top=-3,Right=0,Bottom=2})
            pieces[i]=img
        end
        return pieces
    end
    local function title(n,from,stage)
        local label=maker.make({screen=n},from:GetClass(),'Title')
        label:SetFont(from.Font)
        label:SetVisibility(3)
        local spec=M.rules.rewards[stage]
        label:SetText(FText((spec[read(E.culture) or 'en'] or spec.en)[1]))
        local slot=n.WidgetTree.RootWidget:AddChildToCanvas(label)
        slot:SetAnchors({Minimum={X=0.5,Y=0.5},Maximum={X=0.5,Y=0.5}})
        if spec.page==A.baseCategory then
            label:SetJustification(1)
            slot:SetAlignment({X=0.5,Y=0.5})
            slot:SetPosition({X=0,Y=72})
            slot:SetSize({X=150,Y=36})
            if spec.stage==5 and read(E.culture)=='fr' then label:SetRenderScale({X=0.77,Y=0.77}) end
        else
            slot:SetAlignment({X=0,Y=0.5})
            slot:SetPosition({X=68,Y=0})
            slot:SetSize({X=300,Y=36})
        end
        return label
    end
    -- Keep the real clickable nodes. Only the Field chain has connectors.
    local function compact(tree,from,projects)
        local labor=tree.ResearchType==A.baseCategory
        local levels=tree.WBP_Research_TreeLv_7:GetParent()
        local box,lines=tree.CanvasPanel_Nodes,tree.CanvasPanel_NodeLines
        local count=#projects
        if levels:GetChildrenCount()~=8 or box:GetChildrenCount()~=count or lines:GetChildrenCount()~=(labor and 0 or 2*(count-1)) then return end
        local nodes,byLevel={},{}
        for i=0,count-1 do
            local n=box:GetChildAt(i)
            local key=n['Research Id']:ToString():lower()
            local spec=A.byId[key]
            if not spec or spec.page~=tree.ResearchType or not spec.step or nodes[spec.step] then return end
            nodes[spec.step]=n
            byLevel[labor and 8 or spec.level]=true
        end
        for i=0,7 do
            local b=levels:GetChildAt(i)
            if byLevel[i+1] then
                b:SetLevelHeight(labor and A.labor.level-1 or i,1,5)
                b.Spacer.Slot:SetSize({X=0,Y=labor and A.labor.height or 120})
                b:SetVisibility(4)
            else b:SetVisibility(1) end
        end
        local labels,bands={},{}
        for i,n in ipairs(nodes) do
            local spec=A.byId[projects[i]:lower()]
            if labor then
                n.Slot:SetPosition({X=(i-(count+1)/2)*154,Y=70})
            else
                n.Slot:SetPosition({X=-154,Y=120*i-60})
            end
            labels[i]=title(n,from,spec.stage)
            bands[i]=levels:GetChildAt(labor and 7 or spec.level-1)
        end
        for i=0,lines:GetChildrenCount()-1 do
            local slot=lines:GetChildAt(i).Slot
            slot:SetPosition({X=-154,Y=90+60*i})
            slot:SetSize({X=4,Y=i%2==0 and 64 or 56})
        end
        return {bands=bands,labels=labels,first=box:GetChildAt(0):GetFullName()}
    end
    function U.entry(panel,category)
        for i=0,panel:GetChildrenCount()-1 do
            local entry=panel:GetChildAt(i)
            if valid(entry) and entry['Work Type']==(category or A.category) then return entry end
        end
    end
    local function pageName(kind)
        local pair=M.rules.pages[kind]
        if pair then return pair[read(E.culture)=='fr' and 2 or 1] end
    end
    local function atField(menu)
        local target=menu:GetOwningPlayer().Pawn.InteractComponent.TargetInteractiveObject
        if not valid(target) then return end
        return M.field.isField(target:GetOwner():GetModel())
    end
    local function header(widget,depth)
        if not valid(widget) or depth>5 then return end
        if widget:GetFName():ToString()=='BP_PalRichTextBlock_C_57' then return widget end
        local n=read(function() return widget:GetChildrenCount() end)
        for i=0,(n or 0)-1 do
            local found=header(widget:GetChildAt(i),depth+1)
            if found then return found end
        end
    end
    local pictures={[9]='swords',[12]='swirl',[13]='chest'}
    local function texture(kind,menu)
        if not E.glyph then return end
        for i,item in ipairs(E.glyph.LIST) do
            if item.id==pictures[kind] then return E.glyph.icon(i,menu) end
        end
    end
    local function paint(holder,tex)
        if valid(tex) and valid(holder) and valid(holder.Icon) then
            holder.Icon:SetBrushFromTexture(tex,false)
        end
    end
    -- Import icons from the existing glyph library only in the menu timer.
    -- UI selection and the actual work type belong to different data fields.
    local function decorate(state,menu)
        if not state.field or not E.glyph then return end
        if not state.caption then
            state.caption=header(menu.WidgetTree.RootWidget,0)
            if valid(state.caption) then
                state.caption:SetText(FText(read(E.culture)=='fr' and 'Laboratoire de terrain' or 'Field Research Lab'))
            end
        end
        local tree=menu.WBP_Research_Tree
        local kind=tree.ResearchType
        local panel=menu.Vertical_Research_List
        -- The engine also rebuilds the entries in-place after cancellation.
        -- Recheck their brushes even when the same panel survives.
        local now=math.floor(os.clock()*3)
        if state.panel~=panel:GetFullName() or state.checked~=now or state.page~=kind then
            state.panel,state.checked,state.page=panel:GetFullName(),now,kind
            for i=0,panel:GetChildrenCount()-1 do
                local row=panel:GetChildAt(i)
                local key=row['Work Type']
                if pictures[key] then
                    local tex=texture(key,menu)
                    local held=read(function() return row.WBP_IconPalWork.Icon.Brush.ResourceObject end)
                    if valid(tex) and (not valid(held) or held:GetFullName()~=tex:GetFullName()) then
                        paint(row.WBP_IconPalWork,tex)
                    end
                    local name=pageName(key)
                    if row.Text_PalWorkName:GetText():ToString()~=name then row.Text_PalWorkName:SetText(FText(name)) end
                end
            end
        end
        if not pictures[kind] then state.first=nil;return end
        local box=tree.CanvasPanel_Nodes
        if box:GetChildrenCount()==0 then return end
        local first=box:GetChildAt(0):GetFullName()
        if state.first==first then return end
        local tex=texture(kind,menu)
        if not valid(tex) then return end
        paint(menu.WBP_IconPalWork,tex)
        paint(menu.WBP_ResearchEffectIcon,tex)
        for i=0,box:GetChildrenCount()-1 do paint(box:GetChildAt(i).WBP_ResearchEffectIcon,tex) end
        local levels=tree.WBP_Research_TreeLv_7:GetParent()
        for i=0,levels:GetChildrenCount()-1 do
            paint(levels:GetChildAt(i).WBP_ResearchEffectIcon,tex)
        end
        state.first=first
    end
    local function visible(state,kind)
        if A.projects[kind] then return state.unlocked and kind==state.category end
        return A.isFieldPage(kind)==(state.field==true)
    end
    local function refresh(state,menu,fresh)
        local panel=menu.Vertical_Research_List
        if not valid(panel) then return end
        if fresh then state.first,state.caption,state.panel=nil,nil,nil end
        if fresh or state.field==nil then state.field=read(function() return atField(menu) end) end
        local field=state.field==true
        state.category=field and A.category or A.baseCategory
        local row=U.entry(panel,state.category)
        local progress=M.atWidget(menu,fresh)
        state.hasProgress=progress~=nil
        state.unlocked=row~=nil and progress~=nil and state.field~=nil and progress.unlocked
        if not row or not valid(state.row) or state.row:GetFullName()~=row:GetFullName() then
            state.row,state.pieces,state.icon,state.layout=row,nil,nil,nil
        end
        for i=0,panel:GetChildrenCount()-1 do
            local entry=panel:GetChildAt(i)
            local kind=entry['Work Type']
            local show=visible(state,kind)
            local name=show and pageName(kind)
            if name and entry.Text_PalWorkName:GetText():ToString()~=name then
                entry.Text_PalWorkName:SetText(FText(name))
            end
            entry:SetVisibility(show and 4 or 1)
        end
        local tree=menu.WBP_Research_Tree
        if valid(tree) then
            if not visible(state,tree.ResearchType) then
                menu:OnResearchEntryClicked(field and 9 or 5)
            end
            local name=pageName(tree.ResearchType)
            if name then menu.Text_PalWork:SetText(FText(name)) end
        end
        if state.unlocked then return row end
    end
    function U.tick(state)
        local menu=state.menu
        if not valid(menu) or not menu:IsVisible() then return false end
        local row=state.row
        local tree=menu.WBP_Research_Tree
        if not state.unlocked or not valid(row) or not valid(row:GetParent())
            or (valid(tree) and not visible(state,tree.ResearchType)) then
            row=refresh(state,menu)
        end
        if state.field and state.hasProgress then decorate(state,menu) end
        if state.selected and (not row or not valid(tree) or tree.ResearchType~=state.category) then
            state.header(false)
            state.layout,state.selected=nil,false
        end
        if not row then return false end
        -- On a dedicated join the native widget can fill its "All" label
        -- after Setup. Keep the existing row and restore only the caption.
        local heading=pageName(tree.ResearchType)
        if row.Text_PalWorkName:GetText():ToString()~='Ascension' then
            row.Text_PalWorkName:SetText(FText('Ascension'))
        end
        if heading and menu.Text_PalWork:GetText():ToString()~=heading then menu.Text_PalWork:SetText(FText(heading)) end
        local statics=E.objects.find('/Script/Engine.Default__GameplayStatics')
        local t=statics:GetRealTimeSeconds(menu)
        local glow=U.light(t,0.05,0.96)
        state.icon=state.icon or emblem(row.WBP_IconPalWork)
        state.icon(true,glow)
        state.pieces=state.pieces or ribbon(row)
        textColor(row.Text_PalWorkName,U.light(t,0.36,0.56))
        textColor(row.Text_LevelNum_1,U.light(t,0.92,0.65))
        textColor(row.Text_LevelNum_2,U.light(t,0.98,0.65))
        for i,img in ipairs(state.pieces) do
            img:SetColorAndOpacity(U.light(t,i/32,0.98))
        end
        if valid(tree) and tree.ResearchType==state.category and tree:IsVisible() then
            if menu.Text_PalWork:GetText():ToString()~='Ascension' then menu.Text_PalWork:SetText(FText('Ascension')) end
            state.header=state.header or emblem(menu.WBP_IconPalWork)
            state.header(true,glow)
            state.selected=true
            local box=tree.CanvasPanel_Nodes
            local projects=A.projects[state.category]
            if box:GetChildrenCount()==#projects then
                local layout=state.layout
                if not layout or box:GetChildAt(0):GetFullName()~=layout.first then
                    layout=compact(tree,row.Text_PalWorkName,projects)
                    state.layout=layout
                end
                if layout then
                    for i,label in ipairs(layout.labels) do
                        local c=U.light(t,i/(#projects+1),0.86)
                        textColor(label,U.light(t,i/(#projects+1),0.58))
                        local band=layout.bands[i]
                        if E.config.researchColors~=false and band~=layout.bands[i-1] then
                            band.WBP_ResearchEffectIcon:SetColorAndOpacity(c)
                            c.A=0.11+i*0.049
                            band.Image_Base:SetColorAndOpacity(c)
                        end
                    end
                end
            end
        elseif state.selected then
            state.header(false)
            state.layout,state.selected=nil,false
        end
        return true
    end
    function U.reset() active=nil end
    local function setup(context)
        local menu=context:get()
        if valid(menu) and active and active.name==menu:GetFullName() then refresh(active,menu,true) end
    end
    function U.install()
        NotifyOnNewObject(menuClass,function(menu)
            if not valid(menu) or menu:HasAnyFlags(0x30) then return end
            local name=menu:GetFullName()
            if name:find('Default__',1,true) then return end
            local state={menu=menu,name=name}
            active=state
            -- Collapse the entry before the first painted frame. The timer
            -- also handles delayed replication or a reused menu.
            K.hook(menuClass..':Setup',setup,5,true)
            local function update()
                if state~=active or not valid(menu) or menu:GetFullName()~=name then return end
                local ok,visible=E.guard('Ascension menu',function() return U.tick(state) end)
                ExecuteInGameThreadWithDelay(ok and visible and 67 or 500,update)
            end
            ExecuteInGameThreadWithDelay(1,update)
        end)
    end
    return U
end
