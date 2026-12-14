local _, S = ...
local G=S.geometry
-- The overlay owns a bounded pool. Only explicit layout changes redraw it.
function S.rulers(canvas)
    local f=CreateFrame("Frame",nil,canvas)
    f:SetAllPoints()
    f:SetFrameLevel(canvas:GetFrameLevel()+16)
    f:SetClipsChildren(true)
    local lines,labels,anchorLines={},{},{}
    local hoverEdges,hoverBg,hoverLabel={}
    local function clear(pool)
        for _,w in ipairs(pool) do w:Hide() end
    end
    local function newLine(parent,layer)
        local t=parent:CreateTexture(nil,layer or "ARTWORK")
        t:SetSnapToPixelGrid(false)
        t:SetTexelSnappingBias(0)
        return t
    end
    local function placeLine(t,x,y,width,height,k,r,g,b,a)
        if width<=0 or height<=0 then t:Hide() return end
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT",f,"TOPLEFT",x/k,-y/k)
        t:SetSize(width/k,height/k)
        t:SetColorTexture(r,g,b,a)
        t:Show()
    end
    function f:clearHover()
        for _,e in ipairs(hoverEdges) do e:Hide() end
        if hoverBg then hoverBg:Hide() end
        if hoverLabel then hoverLabel:Hide() end
    end
    local function pixelsPerUnit(profile)
        local factor=profile.baseUnitToPixels
        if type(factor)~="number" or factor<=0 then return end
        return factor*f:GetEffectiveScale()/(profile.simulation and canvas:GetScale() or canvas.cameraZoom or 1)
    end
    function f:drawHover(profile,region)
        self:clearHover()
        if not profile or not region then return end
        local b=region.pixelRange
        local k=pixelsPerUnit(profile)
        if not k or k<=0 or not b or not b.left then return end
        local w,h=self:GetWidth()*k,self:GetHeight()*k
        if w<=0 or h<=0 then return end
        for i=1,4 do
            hoverEdges[i]=hoverEdges[i] or newLine(self,"OVERLAY")
        end
        local l,t,r,d=b.left,b.top,b.right,b.bottom
        placeLine(hoverEdges[1],l,t,b.width,2,k,.25,.95,.7,1)
        placeLine(hoverEdges[2],l,d-2,b.width,2,k,.25,.95,.7,1)
        placeLine(hoverEdges[3],l,t,2,b.height,k,.25,.95,.7,1)
        placeLine(hoverEdges[4],r-2,t,2,b.height,k,.25,.95,.7,1)
        hoverBg=hoverBg or newLine(self,"OVERLAY")
        hoverLabel=hoverLabel or self:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        local text=("%s  ·  %d×%d px"):format(tostring(region.id or ""),b.width,b.height)
        if type(region.resource)=="string" then
            text=text.."  ·  "..region.resource
        end
        hoverLabel:SetText(text)
        local lw=math.max(90,(hoverLabel:GetStringWidth() or 120)+12)*k
        local lh=18*k
        local lx=math.max(4*k,math.min(w-lw-4*k,l))
        local ly=t-lh-4*k
        if ly<18*k then ly=math.min(h-lh-4*k,d+4*k) end
        placeLine(hoverBg,lx,ly,lw,lh,k,.04,.07,.1,.92)
        hoverLabel:ClearAllPoints()
        hoverLabel:SetJustifyH("LEFT")
        hoverLabel:SetPoint("TOPLEFT",self,"TOPLEFT",(lx+6*k)/k,-(ly+3*k)/k)
        hoverLabel:Show()
    end
    -- Connect only measured endpoints. An external or protected target stays
    -- in the text list without a guessed position on the canvas.
    function f:drawAnchors(profile,tree,node)
        clear(anchorLines)
        local k=pixelsPerUnit(profile)
        local b=node.box
        if not k or not b or not b.left then return end
        local used=0
        local function line(x,y,w,h,endpoint)
            used=used+1
            local t=anchorLines[used] or newLine(self,"OVERLAY")
            anchorLines[used]=t
            placeLine(t,x,y,w,h,k,endpoint and 1 or .24,endpoint and .43 or .95,.86,.96)
        end
        local w,h=b.right-b.left,b.bottom-b.top
        line(b.left,b.top,w,1) line(b.left,b.bottom,w,1)
        line(b.left,b.top,1,h) line(b.right,b.top,1,h)
        for _,anchor in ipairs(node.anchors or {}) do
            local target=tree.byId[anchor.relativeId or (not tree.native and anchor.relative)]
            local r=target and target.box
            local to=anchor.relativePoint or anchor.point
            if G.points[anchor.point] and G.points[to] then
                local a=G.point(b,anchor.point)
                if r and r.left then
                    local z=G.point(r,to)
                    line(math.min(a.x,z.x),a.y,math.abs(z.x-a.x),2)
                    line(z.x,math.min(a.y,z.y),2,math.abs(z.y-a.y))
                    line(z.x-4,z.y-4,9,9,true)
                end
                line(a.x-2,a.y-2,5,5)
            end
        end
    end
    function f:draw(profile,area,point,compareRange)
        clear(anchorLines)
        clear(lines)
        clear(labels)
        local k=pixelsPerUnit(profile)
        if not k or k<=0 then return end
        local w,h=self:GetWidth()*k,self:GetHeight()*k
        if w<=0 or h<=0 then return end
        local nl,nt=0,0
        local function line(x,y,width,height,r,g,b,a)
            if width<=0 or height<=0 then return end
            nl=nl+1
            local t=lines[nl]
            if not t then
                t=newLine(self,"ARTWORK")
                lines[nl]=t
            end
            placeLine(t,x,y,width,height,k,r,g,b,a)
        end
        local function label(text,x,y,anchorPoint,justify)
            nt=nt+1
            local t=labels[nt] or self:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            labels[nt]=t
            t:ClearAllPoints()
            t:SetJustifyH(justify or "LEFT")
            t:SetPoint(anchorPoint or "TOPLEFT",self,"TOPLEFT",x/k,-y/k)
            if t.SetTextColor then
                local c=self.lightBackground and .07 or 1
                t:SetTextColor(c,c,c)
            end
            t:SetText(text)
            t:Show()
        end
        local ink=self.lightBackground and .05 or 1
        local major=16
        while major/k<55 do major=major*2 end
        local minor=major/4
        for x=0,w,minor do
            local main=x%major==0
            line(x,0,1,h,ink,ink,ink,main and .25 or .09)
            line(x,0,1,main and 9 or 4,.7,.8,.9,1)
            if main then label(x,x+3,2) end
        end
        for y=0,h,minor do
            local main=y%major==0
            line(0,y,w,1,ink,ink,ink,main and .25 or .09)
            line(0,y,main and 9 or 4,1,.7,.8,.9,1)
            if main and y>0 then
                label(y,3,y+1)
                -- The sidebar overlays the left edge of the full-screen canvas.
                label(y,w-44*k,y+1)
            end
        end
        -- Optional live native comparison outline (dashed magenta) for Soll/Ist-Abgleich.
        if compareRange and compareRange.left and compareRange.width>0 and compareRange.height>0 then
            local cl,ct,cr,cd=compareRange.left,compareRange.top,compareRange.right,compareRange.bottom
            local step=8
            for x=cl,cr-1,step do
                local seg=math.min(4,cr-x)
                line(x,ct,seg,2,1,.25,.85,.95)
                line(x,cd-2,seg,2,1,.25,.85,.95)
            end
            for y=ct,cd-1,step do
                local seg=math.min(4,cd-y)
                line(cl,y,2,seg,1,.25,.85,.95)
                line(cr-2,y,2,seg,1,.25,.85,.95)
            end
        end
        local cmp=profile.comparison
        if cmp and cmp.matched then
            for _,m in ipairs(cmp.matched) do
                local r=m.nativePixelRange
                if r and r.left and S.inspection.exceeds(m,cmp.tolerancePx or 0) and (not area.id or area.id==m.referenceRegion) then
                    local function edge(x,y,w,h) line(x,y,w,h,1,.28,.16,.95) end
                    edge(r.left,r.top,r.width,2)
                    edge(r.left,r.bottom-2,r.width,2)
                    edge(r.left,r.top,2,r.height)
                    edge(r.right-2,r.top,2,r.height)
                end
            end
        end
        local b=area.pixelRange
        local l,t,r,d=b.left,b.top,b.right,b.bottom
        local function mark(x,y,width,height)
            if self.lightBackground then line(x,y,width,height,.4,.15,.02,1)
            else line(x,y,width,height,1,.74,.18,1) end
        end
        mark(l,t,b.width,1)
        mark(l,d-1,b.width,1)
        mark(l,t,1,b.height)
        mark(r-1,t,1,b.height)
        -- Dimension lines with inward arrowheads, kept inside the visible canvas.
        local ay,ayBelow=t-12*k,false
        if ay<20*k then ay,ayBelow=d+12*k,true end
        ay=math.max(20*k,math.min(h-18*k,ay))
        local ax,axLeft=r+12*k,false
        if ax>w-48*k then ax,axLeft=l-12*k,true end
        ax=math.max(44*k,math.min(w-48*k,ax))
        mark(l,ay,b.width,1)
        mark(ax,t,1,b.height)
        for i=0,3 do
            mark(l+i,ay-i,1,2*i+1)
            mark(r-i-1,ay-i,1,2*i+1)
            mark(ax-i,t+i,2*i+1,1)
            mark(ax-i,d-1-i,2*i+1,1)
        end
        local wx=math.max(40*k,math.min(w-40*k,(l+r)/2))
        local wy=ayBelow and (ay+4*k) or (ay-14*k)
        label(b.width.." px",wx,wy,"TOP","CENTER")
        local hx=axLeft and (ax-4*k) or (ax+4*k)
        local hy=math.max(20*k,math.min(h-16*k,(t+d)/2))
        label(b.height.." px",hx,hy,axLeft and "RIGHT" or "LEFT",axLeft and "RIGHT" or "LEFT")
        for _,key in ipairs(G.order) do
            local p=G.point(area.previewPx,key)
            local size=key==point and 7 or 3
            line(p.x-size/2,p.y-size/2,size,size,.15,.9,1,1)
        end
        -- Local single-pixel ticks at the selected anchor on both axes, drawn at their actual spacing.
        if profile.previewScale>=1.5 then
            local p=G.point(area.previewPx,point)
            local px,py=math.floor(p.x),math.floor(p.y)
            local ty=(py-5>=0) and (py-5) or (py+2)
            for i=px-8,px+8 do
                line(i,ty,1,i%2==0 and 4 or 2,.2,.9,1,1)
            end
            local tx=(px-5>=0) and (px-5) or (px+2)
            for j=py-8,py+8 do
                line(tx,j,j%2==0 and 4 or 2,1,.2,.9,1,1)
            end
        end
    end
    function f:drawDesign(data)
        clear(anchorLines)
        clear(lines)
        clear(labels)
        self:clearHover()
        if not data or not data.showLinks then return end
        local factor=data.baseUnitToPixels
        if type(factor)~="number" or factor<=0 then return end
        local k=factor*self:GetEffectiveScale()
        if k<=0 then return end
        local w,h=self:GetWidth()*k,self:GetHeight()*k
        if w<=0 or h<=0 then return end
        local nl,nt=0,0
        local function line(x,y,width,height,r,g,b,a)
            if width<=0 or height<=0 then return end
            nl=nl+1
            local t=lines[nl]
            if not t then
                t=newLine(self,"ARTWORK")
                lines[nl]=t
            end
            placeLine(t,x,y,width,height,k,r,g,b,a)
        end
        local function label(text,x,y,anchorPoint,justify)
            nt=nt+1
            local t=labels[nt] or self:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            labels[nt]=t
            t:ClearAllPoints()
            t:SetJustifyH(justify or "LEFT")
            t:SetPoint(anchorPoint or "TOPLEFT",self,"TOPLEFT",x/k,-y/k)
            if t.SetTextColor then
                local c=self.lightBackground and .07 or 1
                t:SetTextColor(c,c,c)
            end
            t:SetText(text)
            t:Show()
        end
        -- Subtle design grid (highlights snap step if enabled).
        local stepPx=(data.gridSnap and data.gridSnap>0) and math.max(8,math.floor(data.gridSnap*k+0.5)) or math.max(24,math.floor(32*k+0.5))
        local ink=self.lightBackground and 0 or 1
        for x=0,w,stepPx do line(x,0,1,h,ink,ink,ink,.1) end
        for y=0,h,stepPx do line(0,y,w,1,ink,ink,ink,.1) end
        -- Center crosshairs for Canvas origin.
        line(math.floor(w/2),0,1,h,.5,.75,1,.22)
        line(0,math.floor(h/2),w,1,.5,.75,1,.22)

        -- Node bounding boxes and labels.
        for _,node in ipairs(data.nodes or {}) do
            local b=node.pixelRange
            if b and b.width>0 and b.height>0 then
                local r,g,bl,a,th
                if node.selected then
                    r,g,bl,a,th=1,.76,.18,1,2
                elseif node.isSubElement then
                    r,g,bl,a,th=.25,.92,.72,.65,1
                else
                    r,g,bl,a,th=.55,.78,1,.55,1
                end
                line(b.left,b.top,b.width,th,r,g,bl,a)
                line(b.left,b.bottom-th,b.width,th,r,g,bl,a)
                line(b.left,b.top,th,b.height,r,g,bl,a)
                line(b.right-th,b.top,th,b.height,r,g,bl,a)
                if node.selected then
                    for _,key in ipairs(G.order) do
                        local p=G.point(node.previewPx,key)
                        local sz=(key==node.anchorPoint) and 7 or 3
                        line(p.x-sz/2,p.y-sz/2,sz,sz,.15,.95,1,1)
                    end
                    local ly=b.top-14*k
                    if ly<4*k then ly=b.bottom+3*k end
                    label(("%s (%d×%d px)"):format(node.id,b.width,b.height),math.max(4*k,b.left),ly)
                end
            end
        end

        -- Orthogonal connector lines between linked elements & sub-elements.
        for _,link in ipairs(data.links or {}) do
            local x1,y1=link.fromPx.x,link.fromPx.y
            local x2,y2=link.toPx.x,link.toPx.y
            local r,g,b,a=link.highlighted and .2 or .3, link.highlighted and .95 or .72, link.highlighted and .85 or .9, link.highlighted and 1 or .55
            local th=link.highlighted and 2 or 1
            local mx=(x1+x2)/2
            line(math.min(x1,mx),y1-th/2,math.max(th,math.abs(mx-x1)),th,r,g,b,a)
            line(mx-th/2,math.min(y1,y2),th,math.max(th,math.abs(y2-y1)),r,g,b,a)
            line(math.min(mx,x2),y2-th/2,math.max(th,math.abs(x2-mx)),th,r,g,b,a)
            -- Endpoint markers (emerald on child anchor, magenta on parent/sub-element anchor).
            line(x1-3,y1-3,6,6,.25,1,.7,1)
            line(x2-3,y2-3,6,6,1,.35,.85,1)
            if link.highlighted then
                local targetTag=link.toPart and (link.toId.."."..link.toPart) or link.toId
                label(("%s -> %s:%s (%+.0f,%+.0f)"):format(link.fromPoint,targetTag,link.toPoint,link.dx,link.dy),
                    math.max(6*k,math.min(w-180*k,mx+4*k)),math.max(6*k,math.min(h-16*k,(y1+y2)/2-7*k)))
            end
        end
    end
    return f
end
