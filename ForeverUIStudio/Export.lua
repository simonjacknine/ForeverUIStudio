local _, S = ...
local L = S.L
local G = S.geometry
local function unavailable(reason) return {status="Nicht verfügbar",reason=reason} end
S.unavailable = unavailable
local arrayMT = {}
function S.array(t) return setmetatable(t or {}, arrayMT) end
local escaped = {['"']='\\"',['\\']='\\\\',['\n']='\\n',['\r']='\\r',['\t']='\\t'}
local function quote(s)
    return '"'..tostring(s):gsub('[%z\1-\31\\"]',function(c)
        return escaped[c] or string.format("\\u%04x",c:byte())
    end)..'"'
end
local function encode(v,multiline)
    local separator=multiline and ",\n" or ","
    if v==nil then return "null" end
    if type(v)=="string" then return quote(v) end
    if type(v)=="boolean" then return tostring(v) end
    if type(v)=="number" then
        assert(G.number(v),L("Invalid JSON number"))
        if v==0 then v=0 end
        return (("%.15g"):format(v):gsub(",","."))
    end
    assert(type(v)=="table",L("Invalid JSON value: ")..type(v))
    local out={}
    if getmetatable(v)==arrayMT or v[1]~=nil then
        for i=1,#v do out[i]=encode(v[i],multiline) end
        return "["..table.concat(out,separator).."]"
    end
    for key,item in pairs(v) do out[#out+1]=quote(key)..":"..encode(item,multiline) end
    table.sort(out)
    return "{"..table.concat(out,separator).."}"
end
S.json=encode

local function coordinates(r, ref, view, scale, factor)
    local normalized=G.map(r,ref,1/(ref.right-ref.left),1/(ref.bottom-ref.top))
    local raw=factor and G.mapPixels(r,view,factor)
    return {localUI=G.map(r,ref,1/scale,1/scale), normalized=normalized,
        previewPx=raw or {status="Nicht verifiziert",reason="Pixelkalibrierung"},
        pixelRange=raw and G.cover(raw) or {status="Nicht verifiziert",reason="Pixelkalibrierung"}}
end

function S.profile(scene,canvas,target)
    local view=assert(G.rect(canvas),L("Missing preview area"))
    local sw,sh,factor=G.screen()
    local physicalFactor=factor
    local zoom=canvas.cameraZoom or 1
    local baseFactor=factor
    local fitScale=zoom
    if factor then factor=factor/zoom end
    if target then
        baseFactor=target.height/768
        fitScale=canvas:GetScale()
        factor=baseFactor/fitScale
    end
    local scale=scene.root:GetEffectiveScale()
    local ref,rects=scene:bounds()
    local version,build,_,interface=GetBuildInfo()
    local client={version=version,build=build,interface=interface}
    if GetLocale then client.locale=GetLocale() end
    if scene.buildStatus then client.buildStatus=scene.buildStatus end
    local missing={status="Nicht verifiziert",reason="Pixelkalibrierung"}
    local hasRoot,screenRoot=pcall(G.rect,UIParent)
    local absolute=physicalFactor and hasRoot and screenRoot and G.mapPixels(view,screenRoot,physicalFactor)
    local originPx=absolute and {x=absolute.left,y=absolute.top} or missing
    local function area(r)
        local a=coordinates(r,ref,view,scale,factor)
        if absolute and target then
            -- Do not scale or round a virtual pixel range back to screen pixels.
            a.captureRange=G.cover(G.map(r,screenRoot,physicalFactor,physicalFactor))
        end
        return a
    end
    local p={schemaVersion=1,profileId=scene.item.id.."."..scene.variant.id,
        capturedAt=scene.capturedAt,stale=scene.stale or nil,staleReason=scene.staleReason,
        verification="Nicht verifiziert",alphaContour={status="Nicht verifiziert",method="Nativer Screenshot erforderlich"},
        client=client,sources=scene.variant.sources or scene.item.sources,
        nativeFrame=scene.native or scene.item.native,templates=scene.item.templates[1] and scene.item.templates or unavailable("Kein virtuelles Template für diese Region"),variant=scene.variant.exportLabel or scene.variant.label,
        resources=scene.resources,referenceAnchor="TOPLEFT",referenceBox="Vereinigung der sichtbaren Teilregions-Bounds",
        widthUI=(ref.right-ref.left)/scale,heightUI=(ref.bottom-ref.top)/scale,
        previewSizeUI={width=canvas:GetWidth(),height=canvas:GetHeight()},
        previewOriginPx=originPx,
        previewScale=scene.root:GetScale(),effectiveScale=scale/fitScale,globalUIScale=UIParent:GetEffectiveScale(),
        previewResolution=factor and G.cover(G.map(view,view,factor,factor)) or missing,
        screenResolution=(G.number(sw) and G.number(sh)) and {width=sw,height=sh} or missing,
        baseUnitToPixels=baseFactor or missing,reference=area(ref),nativeFrameBounds=area(assert(G.rect(scene.root))),
        regions={},anchors={},protection={},sample=scene.sample,nativeHierarchy=scene.hierarchy,
        coordinates="TOPLEFT; x/u rechts, y/v unten; dx=u*widthUI, dy=-v*heightUI; Pixelbereiche halboffen",
        protectionRule="Geometrische Reservierungsflächen für Skycoat, einschließlich transparenter Pixel"}
    if target then
        p.simulation={mode=target.label,width=target.width,height=target.height,fitScale=fitScale}
        p.captureViewport=absolute or missing
        p.previewResolution={left=0,top=0,right=target.width,bottom=target.height,width=target.width,height=target.height}
    end
    if zoom~=1 or canvas.cameraMoved then p.camera={zoom=zoom} end
    for _,key in ipairs(G.order) do
        local uv=G.points[key]
        p.anchors[key]={u=uv[1],v=uv[2],dx=uv[1]*p.widthUI,dy=-uv[2]*p.heightUI,
            previewPx=factor and G.point(p.reference.previewPx,key) or missing}
    end
    local bounds=p.reference.previewPx
    if bounds.left then
        p.clipped=bounds.left < -.00001 or bounds.top < -.00001
            or bounds.right > p.previewResolution.width+.00001 or bounds.bottom > p.previewResolution.height+.00001
    end
    local nodeIds={}
    for id,node in pairs(scene.nodes) do nodeIds[node]=id end
    for i,part in ipairs(scene.parts) do
        local a=area(rects[i])
        a.id,a.resource,a.role=part.id,part.resource,part.role
        a.module=part.module
        a.maskOwner=part.maskOwner
        a.layoutAnchor=part.anchor
        a.layoutAnchors=part.layoutAnchors
        a.nativeAnchors=part.sourceAnchors
        a.nativeSource=part.sourceId
        local nativePoints={}
        local pointScale=part.obj:GetEffectiveScale()/scale
        for j=1,part.obj:GetNumPoints() do
            local which,relative,to,dx,dy=part.obj:GetPoint(j)
            local target=nodeIds[relative]
            local pos=G.point(a.normalized,which)
            nativePoints[j]={point=which,relative=target or S.unavailable("Impliziter Vorlagenanker"),
                relativePoint=to,dxUI=(dx or 0)*pointScale,dyUI=(dy or 0)*pointScale,u=pos.x,v=pos.y,
                previewPx=factor and G.point(a.previewPx,which) or missing}
        end
        a.frameAnchors=nativePoints[1] and nativePoints or S.unavailable("Kein expliziter Regionsanker")

        local key=part.anchor.point
        a.anchor={point=key,localUI=G.point(a.localUI,key),normalized=G.point(a.normalized,key),
            previewPx=factor and G.point(a.previewPx,key) or missing}
        p.regions[i]=a
        if part.reserve then p.protection[#p.protection+1]={region=part.id,normalized=a.normalized} end
    end
    if #p.protection==0 then p.protection=unavailable("Keine Schutzfläche belegt") end
    return p
end
