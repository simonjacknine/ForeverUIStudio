local _,S=...
local I,G,L=S.inspection,S.geometry,S.L
local function move(o,parent,x,y)
    o:ClearAllPoints()
    o:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
end

local function stripe(parent)
    local t=parent:CreateTexture(nil,"OVERLAY")
    t:SetSize(3,19)
    t:SetPoint("LEFT",parent,"LEFT")
    return t
end

-- A small independent preview. It never loads an addon, calls an opener,
-- updates Recent, or takes ownership of an active measurement.
function I.preview(ui,controls,side)
    local f=CreateFrame("Frame",nil,controls)
    local holder=CreateFrame("Frame",nil,f)
    f:SetPoint("TOPLEFT",side,"TOPRIGHT",8,-96)
    f:SetSize(236,156)
    f:SetClipsChildren(true)
    ui.color(f,.035,.065,.09,.98)
    ui.at(holder,8,28)
    holder:SetSize(220,98)
    holder:SetClipsChildren(true)
    ui.color(holder,.11,.14,.18,1)
    local unavailable=ui.label(holder,"","GameFontHighlight")
    unavailable:SetPoint("CENTER")
    unavailable:SetWidth(200)
    unavailable:SetJustifyH("CENTER")
    local title=ui.at(ui.label(f,"","GameFontNormalSmall"),9,8)
    local text=ui.at(ui.label(f,"","GameFontHighlightSmall"),9,134)
    title:SetWidth(218) title:SetWordWrap(false)
    text:SetWidth(218) text:SetWordWrap(false)
    local cache,serial={},0
    function f:cancel()
        serial=serial+1
        self:Hide()
        if self.current then self.current.root:Hide() self.current=nil end
    end
    function f:queue(row)
        self:cancel()
        local index=row and row.item
        if not index then return end
        local token=serial
        C_Timer.After(.18,function()
            if token~=serial or not row:IsVisible() or row.item~=index or not ui.canPreview() then return end
            local item=S.items[index]
            local action,status,key=I.status(item)
            title:SetText(item.bbfUnit and item.label or item.native)
            self:SetFrameLevel(controls:GetFrameLevel()+16)
            self:Show()
            unavailable:Hide()
            if action=="preview" then
                local variant=item.variants[S.bbf.initialVariant(item)]
                local id=variant.isNative and "native" or item.id
                local copy=cache[id] or S.newScene(holder,item,variant)
                copy.item,copy.variant,copy.noLoad=item,variant,true
                self.current=copy
                copy.root:SetScale(1)
                copy.root:Show()
                local ok=pcall(function()
                    if item.catalog then S.captureOriginal(copy)
                    elseif variant.isNative or not cache[id] then (variant.capture or item.build)(copy,variant) end
                    local box=copy:bounds()
                    local unit=copy.root:GetEffectiveScale()
                    local w,h=(box.right-box.left)/unit,(box.bottom-box.top)/unit
                    copy.root:SetScale(math.min(1,212/w,90/h))
                    copy:center()
                    status=(copy.partial and L("Incomplete") or (copy.sample.hidden or copy.sample.geometrySource)
                        and L("Layout only") or L("Available"))
                    key=I.sceneStatus(copy)
                    status=(item.bbfUnit and variant.label or status)..("  ·  %.0f × %.0f UI"):format(w,h)
                end)
                if ok or variant.isNative then cache[id]=copy end
                if not ok then
                    copy.root:Hide()
                    status,key=L("No readable content"),"blocked"
                end
            end
            if not self.current or not self.current.root:IsShown() then
                unavailable:SetText(action=="original" and S.guide(item) or status)
                unavailable:Show()
                status=item.addon or item.label
            end
            text:SetText(status)
            text:SetTextColor(unpack(I.colors[key]))
        end)
    end
    f:cancel()
    return f
end

-- Both long native anchor lists and the properties panel can scroll.
function I.scrollText(parent)
    local sf=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate")
    local body=CreateFrame("Frame",nil,sf)
    local text=body:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    text:SetPoint("TOPLEFT")
    text:SetJustifyH("LEFT")
    body:SetSize(100,20)
    sf:SetScrollChild(body)
    sf:EnableMouseWheel(true)
    local function scroll(y)
        sf:SetVerticalScroll(math.max(0,math.min(y,body:GetHeight()-sf:GetHeight())))
    end
    sf:SetScript("OnMouseWheel",function(_,d) scroll(sf:GetVerticalScroll()-24*d) end)
    function sf:SetText(value)
        local width=math.max(40,self:GetWidth()-4)
        body:SetWidth(width)
        text:SetWidth(width)
        text:SetText(value)
        body:SetHeight(math.max(16,text:GetStringHeight()+6))
        if self.UpdateScrollChildRect then self:UpdateScrollChildRect() end
        scroll(self.last==value and self:GetVerticalScroll() or 0)
        self.last=value
    end
    return sf
end

-- Reuse just the visible rows even on large native windows.
function I.treePanel(ui,detail,properties,pick)
    local panel=CreateFrame("Frame",nil,detail)
    panel:SetPoint("TOPLEFT",detail,"TOPLEFT",8,-44)
    panel:SetPoint("BOTTOMRIGHT",detail,"BOTTOMRIGHT",-8,6)
    local info=I.scrollText(panel)
    local page=ui.label(panel,"","GameFontHighlightSmall")
    local rows,collapsed,offset={}, {},0
    local tree,flat,selected,profileId,region,capacity
    local render
    ui.at(ui.label(panel,L("Search"),"GameFontHighlightSmall"),0,6)
    local query=ui.edit(panel,100,52,1)
    query:SetScript("OnTextChanged",function(o)
        if tree then
            flat=I.flatten(tree,collapsed,o:GetText())
            offset=0
            render()
        end
    end)
    local function scroll(by)
        offset=offset+by
        render()
    end
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel",function(_,d) scroll(-3*d) end)
    local prev=ui.button(panel,"‹",30,0,0,function() scroll(-capacity) end)
    local nextPage=ui.button(panel,"›",30,0,0,function() scroll(capacity) end)
    local function rowAt(index)
        if rows[index] then return rows[index] end
        local row={}
        row.toggle=ui.button(panel,"",20,0,0,function()
            local id=row.node.id
            collapsed[id]=not collapsed[id] or nil
            flat=I.flatten(tree,collapsed)
            render()
        end)
        row.name=ui.button(panel,"",100,0,0,function()
            selected=row.node.id
            region=row.node.index or 0
            pick(region)
        end)
        row.name:SetScript("OnEnter",function() ui.hoverNode(tree,row.node) end)
        row.name:SetScript("OnLeave",function() ui.hoverNode(tree,tree and tree.byId[selected]) end)
        row.mark=stripe(row.name)
        rows[index]=row
        return row
    end
    render=function()
        local w,h=panel:GetWidth(),panel:GetHeight()
        query:SetWidth(math.max(50,w-54))
        local height=math.max(56,math.min(150,math.floor(h*.32)))
        capacity=math.max(1,math.floor((h-height-62)/24))
        local y=capacity*24+28
        move(prev,panel,0,y)
        move(nextPage,panel,w-30,y)
        move(page,panel,38,y+6)
        move(info,panel,3,y+32)
        info:SetSize(math.max(30,w-30),math.max(30,h-y-35))
        offset=math.max(0,math.min(offset,#flat-capacity))
        prev:SetEnabled(offset>0)
        nextPage:SetEnabled(offset+capacity<#flat)
        page:SetText(("%d–%d / %d"):format(#flat==0 and 0 or offset+1,math.min(#flat,offset+capacity),#flat))
        for i=1,math.max(#rows,math.min(capacity,#flat)) do
            local data=i<=capacity and flat[i+offset]
            local row=rowAt(i)
            row.name:SetShown(not not data)
            row.toggle:SetShown(not not (data and #data.node.children>0 and query:GetText()==""))
            if data then
                local node=data.node
                row.node=node
                local x=math.min(w*.32,12*data.depth)
                move(row.toggle,panel,x,(i-1)*24+28)
                row.toggle:SetText(collapsed[node.id] and "+" or "−")
                move(row.name,panel,x+22,(i-1)*24+28)
                row.name:SetSize(w-x-22,22)
                local font=row.name.GetFontString and row.name:GetFontString()
                if font then font:SetWidth(w-x-30) font:SetJustifyH("LEFT") end
                local name=node.id:match("([^.]+)$") or node.id
                if node.id=="native" then name=tree.title end
                row.name:SetText((selected==node.id and "  > " or "  ")..name)
                row.mark:SetColorTexture(unpack(I.colors[node.status]))
            end
        end
        local node=tree and tree.byId[selected]
        info:SetText(node and I.anchorText(tree,node) or L("No measurement"))
        panel.selection=node
    end
    function panel:clear()
        tree,flat,selected,profileId=nil,{},nil,nil
        render()
    end
    function panel:sync(scene,profile,index)
        if not profile or not scene then self:clear() return end
        tree=I.tree(scene,profile)
        tree.title=scene.item.label
        if profileId~=profile.profileId then
            selected,region,collapsed,offset=nil,nil,{},0
            profileId=profile.profileId
        end
        local follow=region~=index or not tree.byId[selected]
        region=index
        if follow then
            local node=tree.byIndex[index] or tree.roots[1]
            selected=node and node.id
            while node and node.parent do
                collapsed[node.parent]=nil
                node=tree.byId[node.parent]
            end
        end
        flat=I.flatten(tree,collapsed,query:GetText())
        if follow and capacity then
            for i,v in ipairs(flat) do
                if v.node.id==selected and (i<=offset or i>offset+capacity) then offset=i-1 break end
            end
        end
        render()
        return tree,tree.byId[selected]
    end
    local props=ui.button(detail,L("Properties"),98,8,9,function()
        ui.treeOpen=false ui.details() ui.later()
    end)
    local browse=ui.button(detail,L("Frame tree"),108,110,9,function()
        ui.treeOpen=true ui.details() ui.later()
    end)
    function panel:mode(inspect)
        local w=(detail:GetWidth()-20)/2
        props:SetWidth(w) browse:SetWidth(w)
        move(browse,detail,w+12,9)
        browse:SetShown(inspect)
        local active=inspect and ui.treeOpen
        self:SetShown(active)
        properties:SetShown(not active)
        props:SetAlpha(active and .65 or 1)
        browse:SetAlpha(active and 1 or .65)
        return active
    end
    panel:Hide()
    return panel
end
