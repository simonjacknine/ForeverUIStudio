local _, S = ...
local G=S.geometry
-- The overlay owns a bounded pool. Only explicit layout changes redraw it.
function S.rulers(canvas)
    local f=CreateFrame("Frame",nil,canvas)
    f:SetAllPoints()
    f:SetFrameLevel(canvas:GetFrameLevel()+16)
    f:SetClipsChildren(true)
    local lines,labels={},{}
    local function clear(pool)
        for _,w in ipairs(pool) do w:Hide() end
    end
    function f:draw(profile,area,point)
        clear(lines)
        clear(labels)
        local factor=profile.baseUnitToPixels
        if type(factor)~="number" then return end
        local k=factor*self:GetEffectiveScale()/(profile.simulation and canvas:GetScale() or 1)
        local w,h=self:GetWidth()*k,self:GetHeight()*k
        local nl,nt=0,0
        local function line(x,y,width,height,r,g,b,a)
            if width<=0 or height<=0 then return end
            nl=nl+1
            local t=lines[nl] or self:CreateTexture(nil,"ARTWORK")
            lines[nl]=t
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT",self,"TOPLEFT",x/k,-y/k)
            t:SetSize(width/k,height/k)
            t:SetColorTexture(r,g,b,a)
            t:Show()
        end
        local function label(text,x,y)
            nt=nt+1
            local t=labels[nt] or self:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            labels[nt]=t
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT",self,"TOPLEFT",x/k,-y/k)
            t:SetText(text)
            t:Show()
        end
        local major=16
        while major/k<55 do major=major*2 end
        local minor=major/4
        for x=0,w,minor do
            local main=x%major==0
            line(x,0,1,h,1,1,1,main and .25 or .09)
            line(x,0,1,main and 9 or 4,.7,.8,.9,1)
            if main then label(x,x+3,2) end
        end
        for y=0,h,minor do
            local main=y%major==0
            line(0,y,w,1,1,1,1,main and .25 or .09)
            line(0,y,main and 9 or 4,1,.7,.8,.9,1)
            if main and y>0 then
                label(y,3,y+1)
                -- The sidebar overlays the left edge of the full-screen canvas.
                label(y,w-44*k,y+1)
            end
        end
        local b=area.pixelRange
        local l,t,r,d=b.left,b.top,b.right,b.bottom
        local function mark(x,y,width,height) line(x,y,width,height,1,.74,.18,1) end
        mark(l,t,b.width,1)
        mark(l,d-1,b.width,1)
        mark(l,t,1,b.height)
        mark(r-1,t,1,b.height)
        -- Dimension lines with inward arrowheads.
        local ay,ax=t-12*k,r+12*k
        mark(l,ay,b.width,1)
        mark(ax,t,1,b.height)
        for i=0,3 do
            mark(l+i,ay-i,1,2*i+1)
            mark(r-i-1,ay-i,1,2*i+1)
            mark(ax-i,t+i,2*i+1,1)
            mark(ax-i,d-1-i,2*i+1,1)
        end
        label(b.width.." px",(l+r)/2,ay-14*k)
        label(b.height.." px",ax+4*k,(t+d)/2)
        for _,key in ipairs(G.order) do
            local p=G.point(area.previewPx,key)
            local size=key==point and 7 or 3
            line(p.x-size/2,p.y-size/2,size,size,.15,.9,1,1)
        end
        -- Local single-pixel ticks at the selected anchor, drawn at their actual spacing.
        if profile.previewScale>=1.5 then
            local p=G.point(area.previewPx,point)
            for i=math.floor(p.x)-8,math.floor(p.x)+8 do
                line(i,t-5,1,i%2==0 and 4 or 2,.2,.9,1,1)
            end
        end
    end
    return f
end
