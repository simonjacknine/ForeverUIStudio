local _, S = ...
local G = {}
S.geometry = G
G.points = {TOPLEFT={0,0}, TOP={.5,0}, TOPRIGHT={1,0}, LEFT={0,.5}, CENTER={.5,.5},
    RIGHT={1,.5}, BOTTOMLEFT={0,1}, BOTTOM={.5,1}, BOTTOMRIGHT={1,1}}
G.order = {"TOPLEFT","TOP","TOPRIGHT","LEFT","CENTER","RIGHT","BOTTOMLEFT","BOTTOM","BOTTOMRIGHT"}

function G.number(n)
    return not (issecretvalue and issecretvalue(n)) and type(n) == "number"
        and n == n and math.abs(n) < math.huge
end

-- Common unscaled root space, with Y pointing down. Textures may have their own scale.
function G.rect(region,validate)
    if not region then return nil end
    local x,y,w,h = region:GetRect()
    local s = region:GetEffectiveScale()
    if validate then validate(x,y,w,h,s) end
    if not (G.number(x) and G.number(y) and G.number(w) and G.number(h) and G.number(s))
        or w <= 0 or h <= 0 or s <= 0 then return nil end
    return {left=x*s, top=-(y+h)*s, right=(x+w)*s, bottom=-y*s}
end

function G.map(r, origin, sx, sy)
    return {left=(r.left-origin.left)*sx, right=(r.right-origin.left)*sx,
        top=(r.top-origin.top)*sy, bottom=(r.bottom-origin.top)*sy}
end

function G.union(a,b)
    if not a then return b end
    return {left=math.min(a.left,b.left), top=math.min(a.top,b.top),
        right=math.max(a.right,b.right), bottom=math.max(a.bottom,b.bottom)}
end

-- Scale conversions can turn an integral edge into e.g. 3014.0000000000005.
-- Snap only numerical noise, keeping genuine subpixels in the covered area.
local function pixelEdge(value)
    local nearest=math.floor(value+.5)
    if math.abs(value-nearest)<1e-9 then return nearest end
    return value
end

function G.mapPixels(r,origin,factor)
    local px=G.map(r,origin,factor,factor)
    px.left,px.top=pixelEdge(px.left),pixelEdge(px.top)
    px.right,px.bottom=pixelEdge(px.right),pixelEdge(px.bottom)
    return px
end

function G.cover(r)
    local l,t = math.floor(pixelEdge(r.left)),math.floor(pixelEdge(r.top))
    local h,v = math.ceil(pixelEdge(r.right)),math.ceil(pixelEdge(r.bottom))
    return {left=l,top=t,right=h,bottom=v,width=h-l,height=v-t}
end

function G.point(rect, key)
    local uv = G.points[key]
    return {x=rect.left+uv[1]*(rect.right-rect.left), y=rect.top+uv[2]*(rect.bottom-rect.top)}
end

function G.calibrate(width,height,parent)
    if not (G.number(width) and G.number(height) and width>0 and height>0 and parent) then return end
    -- Forever PixelUtil uses 768 base units vertically. Verify both axes against the observed UIParent.
    local factor = height/768
    if math.abs((parent.right-parent.left)*factor-width)>1 or
       math.abs((parent.bottom-parent.top)*factor-height)>1 then return end
    return factor
end

function G.screen()
    local ok,w,h=pcall(GetPhysicalScreenSize)
    if not ok or not G.number(w) or not G.number(h) or w<=0 or h<=0 then return end
    local hasRect,root=pcall(G.rect,UIParent)
    return w,h,hasRect and G.calibrate(w,h,root) or nil
end
