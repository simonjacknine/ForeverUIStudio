local _,S=...
local L,I=S.L,S.inspection

-- The two profiles share one pixel coordinate system and one magnification.
-- A is drawn in blue. B uses the status color so movement is distinguishable
-- from a missing region even when both rectangles are the same size.
local palette={
    same={.51,.64,.71}, changed={1,.72,.23}, added={.20,.91,.65},
    removed={1,.38,.32}, unknown={.80,.65,1}, original={.33,.68,1},
}
local tags={same="=",changed="Δ",added="+",removed="−",unknown="?"}
local function diagram(frame)
    local pool,used={},0
    local function line(x,y,w,h,key,a)
        used=used+1
        local t=pool[used] or frame:CreateTexture(nil,"ARTWORK")
        pool[used]=t
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT",frame,"TOPLEFT",x,-y)
        t:SetSize(w,h)
        local c=palette[key]
        t:SetColorTexture(c[1],c[2],c[3],a)
        t:Show()
    end
    return function(diff,rows,selected)
        for i=1,used do pool[i]:Hide() end
        used=0
        local b=diff and diff.bounds
        if not b then return end
        local w,h=frame:GetWidth(),frame:GetHeight()
        local bw,bh=math.max(1,b.right-b.left),math.max(1,b.bottom-b.top)
        local scale=math.min((w-26)/bw,(h-26)/bh)
        local function outline(r,key,focus)
            if not r then return end
            local x=(r.left-b.left)*scale+(w-bw*scale)/2
            local y=(r.top-b.top)*scale+(h-bh*scale)/2
            local rw,rh=math.max(1,(r.right-r.left)*scale),math.max(1,(r.bottom-r.top)*scale)
            local p=focus and 2 or 1
            local a=focus and 1 or key=="same" and .17 or .54
            if focus then line(x,y,rw,rh,key,.13) end
            line(x,y,rw,p,key,a) line(x,y+rh-p,rw,p,key,a)
            line(x,y,p,rh,key,a) line(x+rw-p,y,p,rh,key,a)
        end
        local function draw(row,focus)
            if row.status=="changed" then outline(row.a,"original",focus) end
            outline(row.b or row.a,row.status,focus)
        end
        for _,row in ipairs(rows) do if row~=selected then draw(row,false) end end
        if selected then draw(selected,true) end
    end
end

function I.diffPanel(ui,parent)
    local backdrop=CreateFrame("Frame",nil,parent)
    backdrop:SetAllPoints()
    backdrop:EnableMouse(true)
    backdrop:EnableMouseWheel(true)
    ui.color(backdrop,.01,.025,.04,.62)
    backdrop:Hide()
    local frame=CreateFrame("Frame",nil,backdrop)
    frame:SetPoint("CENTER")
    frame:SetSize(756,486)
    frame:EnableMouse(true)
    frame:Hide()
    local button,at,label,color=ui.button,ui.at,ui.label,ui.color
    color(frame,.032,.06,.085,1)
    local stripe=frame:CreateTexture(nil,"OVERLAY")
    stripe:SetPoint("TOPLEFT") stripe:SetSize(756,2) stripe:SetColorTexture(.16,.85,.72,1)
    at(label(frame,L("Compare saved profiles"),"GameFontNormalLarge"),16,15)
    button(frame,L("Close"),90,650,10,function() frame:Hide() end)
    local selectors,keys,items,visible={},{},{},{}
    local profiles={}
    local function measurement(i)
        local id=items[i]
        if not profiles[i] or profiles[i].profileId~=id then profiles[i]=S.storage.measurement(id) end
        return profiles[i]
    end
    local diff,rows,selected,offset,onlyChanges
    local render,compare
    for i,letter in ipairs({"A","B"}) do
        selectors[i]=button(frame,letter,358,16+(i-1)*366,46,function(owner)
            MenuUtil.CreateContextMenu(owner,function(_,menu)
                if menu.SetScrollMode then menu:SetScrollMode(320) end
                for _,id in ipairs(keys) do
                    local name=id
                    menu:CreateRadio(name,function() return items[i]==name end,function()
                        if not InCombatLockdown() then items[i]=name compare() end
                    end)
                end
            end)
        end)
    end
    local toleranceLabel=at(label(frame,L("Tolerance (px)"),"GameFontHighlightSmall"),16,85)
    toleranceLabel:SetWidth(102)
    local input=ui.edit(frame,50,157,79)
    input:SetMaxLetters(4)
    local function tolerance(value)
        if InCombatLockdown() then return end
        local n=tonumber(value)
        if n and S.geometry.number(n) then ui.options.tolerance=math.min(9999,math.max(0,math.floor(n))) end
        input:SetText(tostring(ui.options.tolerance))
        compare()
        ui.later()
    end
    input:SetScript("OnEnterPressed",function(e) e:ClearFocus() tolerance(e:GetText()) end)
    input:SetScript("OnEscapePressed",function(e) e:ClearFocus() e:SetText(tostring(ui.options.tolerance)) end)
    button(frame,"−",28,119,78,function() tolerance(ui.options.tolerance-1) end)
    button(frame,"+",28,213,78,function() tolerance(ui.options.tolerance+1) end)
    frame:SetScript("OnHide",function()
        input:ClearFocus()
        backdrop:Hide()
        diff,rows,selected=nil,nil,nil
        profiles={}
        for _,b in ipairs(visible) do b.entry=nil end
    end)
    button(frame,L("Changes only"),166,254,78,function(self)
        onlyChanges=not onlyChanges
        self:SetText((onlyChanges and "[x] " or "")..L("Changes only"))
        compare()
    end)
    local count=at(label(frame,"","GameFontHighlightSmall"),434,85)
    count:SetWidth(306)
    local plot=CreateFrame("Frame",nil,frame)
    plot:SetSize(410,256)
    at(plot,16,115)
    plot:SetClipsChildren(true)
    color(plot,.069,.11,.14,1)
    local draw=diagram(plot)
    local legend=at(label(frame,L("|cff54adffA|r  ·  |cffffb83bΔ Changed|r  ·  |cff33e8a6+ Added|r  ·  |cffff6152− Removed|r  ·  ? No pixels"),"GameFontHighlightSmall"),16,383)
    legend:SetWidth(410)
    local note=at(label(frame,"","GameFontHighlightSmall"),16,416)
    note:SetWidth(720)
    local function scroll(by)
        if not rows then return end
        offset=math.max(0,math.min(#rows-10,offset+by))
        render()
    end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel",function(_,d) scroll(-d*3) end)
    for i=1,10 do
        local row=button(frame,"",300,440,115+26*(i-1),function(self)
            selected=self.entry
            render()
        end)
        row.mark=row:CreateTexture(nil,"OVERLAY")
        row.mark:SetSize(4,22)
        row.mark:SetPoint("LEFT")
        visible[i]=row
    end
    local prev=button(frame,"‹",38,440,378,function() scroll(-10) end)
    local nextPage=button(frame,"›",38,702,378,function() scroll(10) end)
    local pages=at(label(frame,"","GameFontHighlightSmall"),502,384)
    local function title(row) return row.id=="" and L("Whole element") or row.id end
    local function rect(r)
        if not r then return "–" end
        return ("%d, %d  ·  %d × %d px"):format(r.left,r.top,r.right-r.left,r.bottom-r.top)
    end
    render=function()
        prev:SetEnabled(offset>0)
        nextPage:SetEnabled(offset+10<#rows)
        pages:SetText(("%d–%d / %d"):format(#rows>0 and offset+1 or 0,math.min(#rows,offset+10),#rows))
        for i,b in ipairs(visible) do
            local row=rows[offset+i]
            b.entry=row
            b:SetShown(row~=nil)
            if row then
                local text=(selected==row and "> " or "")..tags[row.status].."  "..title(row)
                b:SetText(text..(row.delta and (" · %d px"):format(row.delta) or ""))
                b.mark:SetColorTexture(unpack(palette[row.status]))
            end
        end
        draw(diff,rows,selected)
        if not diff then count:SetText("") return end
        count:SetText(("= %d     Δ %d     + %d     − %d     ? %d"):format(
            diff.same,diff.changed,diff.added,diff.removed,diff.unknown))
        if not selected then note:SetText(L("No differences above tolerance")) return end
        local delta=selected.delta and ("ΔX %+d   ΔY %+d   ΔW %+d   ΔH %+d px"):format(
            selected.dx,selected.dy,selected.dw,selected.dh) or ""
        note:SetText(title(selected).."  ·  "..delta..(selected.asset and L(" · Resource changed") or "")
            .."\nA   "..rect(selected.a).."       B   "..rect(selected.b))
    end
    compare=function()
        rows,selected,offset,diff={},nil,0,nil
        for i,letter in ipairs({"A","B"}) do
            local ok,p=pcall(measurement,i)
            local warning=ok and type(p)=="table" and p.stale and ("["..L("Stale").."] ") or ""
            selectors[i]:SetText(letter.."   "..warning..(items[i] or "–"))
        end
        if not items[2] or items[1]==items[2] then
            note:SetText(L("Choose two different profiles. Save a snapshot to keep a second measurement."))
        else
            local ok,result=pcall(function()
                return I.diff(measurement(1),measurement(2),ui.options.tolerance)
            end)
            if not ok then note:SetText(L("Invalid measurement profile"))
            else
                diff=result
                for _,row in ipairs(diff.rows) do
                    if row.status~="same" or not onlyChanges then
                        rows[#rows+1]=row
                        if not selected and row.status~="same" then selected=row offset=math.floor((#rows-1)/10)*10 end
                    end
                end
                selected=selected or rows[1]
            end
        end
        render()
    end
    function frame:fit()
        self:SetScale(math.min(1,(parent:GetWidth()-20)/756,(parent:GetHeight()-20)/486))
    end
    function frame:open()
        local db=S.storage.db()
        keys={}
        for id,record in pairs(db.profiles) do
            if type(id)=="string" and type(record)=="table" and record.json then keys[#keys+1]=id end
        end
        table.sort(keys)
        if not db.profiles[items[1]] then items[1]=keys[1] end
        if not db.profiles[items[2]] or items[1]==items[2] then
            items[2]=items[1]~=db.lastSaved and db.lastSaved or nil
            if not db.profiles[items[2]] then
                items[2]=keys[1]
                if items[1]==items[2] then items[2]=keys[2] end
            end
        end
        input:SetText(tostring(ui.options.tolerance))
        self:fit()
        backdrop:SetFrameLevel(parent:GetFrameLevel()+40)
        self:SetFrameLevel(backdrop:GetFrameLevel()+1)
        backdrop:Show()
        self:Show()
        compare()
    end
    return frame
end
