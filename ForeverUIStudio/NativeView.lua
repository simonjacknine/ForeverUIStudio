local _, S=...
local G=S.geometry

-- Read one visible Blizzard tree once. All setters below receive newly created Studio objects.
-- Do not run original OnLoad, secure handlers, navigation, or unit/action button scripts.
local roots={player="PlayerFrame",target="TargetFrame",minimap="MinimapCluster",
    quests="ObjectiveTrackerFrame",xp="MainStatusTrackingBarContainer"}
local strata={BACKGROUND=0,LOW=1,MEDIUM=2,HIGH=3,DIALOG=4,FULLSCREEN=5,FULLSCREEN_DIALOG=6,TOOLTIP=7}
local function public(v)
    assert(not (issecretvalue and issecretvalue(v)),"Geschützter Clientwert")
    return v
end
local function values(...)
    for i=1,select("#",...) do public(select(i,...)) end
    return ...
end
local function readObject(o)
    public(o)
    assert(not public(o:IsForbidden()),"Region ist gesperrt")
end
local function sourceAnchors(o)
    local anchors={}
    for i=1,public(o:GetNumPoints()) do
        local point,relative,to,dx,dy=values(o:GetPoint(i))
        readObject(relative)
        anchors[i]={point=point,relative=public(relative:GetName()) or public(relative:GetParentKey())
            or S.unavailable("Unbenannter nativer Elternanker"),relativePoint=to,dxUI=dx,dyUI=dy}
    end
    return anchors[1] and anchors or S.unavailable("Impliziter nativer Anker")
end
local function owned(target,parent)
    assert(target and target:GetParent()==parent,"Kein isoliertes Widget verfügbar")
    return target
end

function S.privateMap(scene,parent)
    scene:atlasInfo("ui-hud-minimap-frame-generic-mask")
    local map=owned(CreateFrame("Minimap",nil,parent),parent)
    -- Only configure a distinct renderer. Do not write world zoom, tracking filters or CVars.
    assert(map~=Minimap,"Kein zweiter Kartenrenderer verfügbar")
    map:SetMaskTexture("ui-hud-minimap-frame-generic-mask")
    map:EnableMouse(false)
    map:EnableMouseWheel(false)
    return map
end

local function capture(s)
    assert(not InCombatLockdown(),"Im Kampf pausiert")
    s.pool=s.pool or {}
    for kind,bucket in pairs(s.pool) do
        for i=1,bucket.used do
            local o=bucket[i]
            o:Hide()
            if kind=="Texture" then
                for j=o:GetNumMaskTextures(),1,-1 do o:RemoveMaskTexture(o:GetMaskTexture(j)) end
            end
        end
        bucket.used=0
    end
    s.parts,s.resources,s.nodes,s.partial={},{},{native=s.root},false
    local allocated={}
    local function take(kind,parent)
        local bucket=s.pool[kind] or {used=0}
        s.pool[kind]=bucket
        local i=bucket.used+1
        local o=bucket[i]
        if o then
            o:SetParent(parent)
            o:ClearAllPoints()
            o:SetScale(1)
            o:SetAlpha(1)
        elseif kind=="Texture" then o=parent:CreateTexture()
        elseif kind=="FontString" then o=parent:CreateFontString()
        elseif kind=="MaskTexture" then o=parent:CreateMaskTexture()
        elseif kind=="Minimap" then o=S.privateMap(s,parent)
        else o=CreateFrame(kind,nil,parent) end
        bucket[i],bucket.used=o,i
        if kind=="Frame" then o:SetClipsChildren(false) end
        if kind=="Texture" or kind=="MaskTexture" then o:SetRotation(0) end
        allocated[#allocated+1]=o
        o:Show()
        return o
    end
    local name=roots[s.item.id] or s.item.native
    local original
    if s.item.catalog then
        original=S.resolveCatalogFrame(s.item,true)
        assert(original and original.GetRegions and original.GetChildren,
            "Dieses Original ist noch nicht verfügbar. Öffne es im Spiel und wähle Neu vermessen.")
    else
        original=assert(_G[name],"Originalframe fehlt: "..name)
    end
    readObject(original)
    if s.item.id=="xp" then
        local shown=original:GetShownBar()
        if not shown or not public(shown.isExpBar) then
            original=assert(SecondaryStatusTrackingBarContainer,"XP-Leiste ist ausgeblendet")
            readObject(original)
            shown=original:GetShownBar()
            assert(shown and public(shown.isExpBar),"XP-Leiste ist ausgeblendet")
            name="SecondaryStatusTrackingBarContainer"
        end
    end
    local hidden=not public(original:IsVisible())
    local origin=assert(G.rect(original),"Native Framegeometrie nicht verfügbar")
    local unit=public(original:GetEffectiveScale())
    s.root:SetSize((origin.right-origin.left)/unit,(origin.bottom-origin.top)/unit)
    s.native=name
    s.sample={mode="Nativer sichtbarer Zustand bei der Erfassung",omissions={}}
    if hidden then s.sample.mode="Nativer Layoutzustand eines ausgeblendeten Frames" end
    local omitted=s.sample.omissions
    local layers,levels={},{}
    local function issue(id,reason)
        omitted[#omitted+1]={region=id,status="Nicht verfügbar",reason=tostring(reason)}
    end
    local function locate(o,copy,id,asset,role,reserve)
        local box=assert(G.rect(o),"Keine lesbare Fläche")
        local k=public(o:GetEffectiveScale())/unit
        copy:SetScale(k)
        copy:SetSize((box.right-box.left)/unit/k,(box.bottom-box.top)/unit/k)
        s:place(id,copy,asset,role,"TOPLEFT","native","TOPLEFT",
            (box.left-origin.left)/unit/k,(origin.top-box.top)/unit/k,reserve)
        local ok,anchors=pcall(sourceAnchors,o)
        s.parts[#s.parts].sourceAnchors=ok and anchors or S.unavailable("Geschützter nativer Anker")
    end
    local function texture(o,t)
        local atlas=public(o:GetAtlas())
        local asset
        if atlas then
            s:atlasInfo(atlas)
            t:SetAtlas(atlas)
            asset=atlas
        else
            local file=public(o:GetTextureFileID())
            if not file or file==0 then file=public(o:GetTexture()) end
            local path=type(file)=="string" and file~=""
            assert(path or (type(file)=="number" and file>0),"Kein auflösbares natives Texturbild")
            t:SetTexture(file)
            asset="file:"..file
            s.resources[asset]=path and {type="file",path=file} or {type="file",id=file}
        end
        t:SetTexCoord(values(o:GetTexCoord()))
        t:SetBlendMode(values(o:GetBlendMode()))
        t:SetDesaturation(public(o:GetDesaturation()))
        t:SetHorizTile(public(o:GetHorizTile()))
        t:SetVertTile(public(o:GetVertTile()))
        t:SetSnapToPixelGrid(public(o:IsSnappingToPixelGrid()))
        t:SetTexelSnappingBias(public(o:GetTexelSnappingBias()))
        t:SetVertexColor(values(o:GetVertexColor()))
        local rotation,pivot=values(o:GetRotation())
        t:SetRotation(rotation,pivot)
        local l,top,r,bottom=values(o:GetTextureSliceMargins())
        if l then t:SetTextureSliceMargins(l,top,r,bottom) else t:ClearTextureSlice() end
        local mode=public(o:GetTextureSliceMode())
        if mode then t:SetTextureSliceMode(mode) end
        for vertex=1,4 do t:SetVertexOffset(vertex,values(o:GetVertexOffset(vertex))) end
        return asset
    end
    local function region(o,owner,id,alpha,frame,bar)
        readObject(o)
        if not public(o:IsShown()) or public(o:GetAlpha())==0 then return end
        local layer,sub=o:GetDrawLayer()
        if not public(frame:IsDrawLayerEnabled(layer)) then return end
        if layer=="HIGHLIGHT" and not frame:IsHighlightLocked() then return end
        if frame.GetButtonState then
            local state=public(frame:GetButtonState())
            if (o==frame:GetPushedTexture() and state~="PUSHED") or
               (o==frame:GetDisabledTexture() and frame:IsEnabled()) or
               (o==frame:GetNormalTexture() and (state=="PUSHED" or not frame:IsEnabled())) then return end
        end
        local kind=o:GetObjectType()
        if kind=="MaskTexture" then return end -- Applied to actual owners below.
        local copy,asset
        if kind=="FontString" then
            local text=public(o:GetText())
            if not text or text=="" then return end
            local font,size,flags=o:GetFont()
            asset=assert(public(font),"Schriftdatei fehlt")
            copy=take("FontString",owner)
            assert(copy:SetFont(font,public(size),flags),"Schrift nicht verfügbar")
            copy:SetText(text)
            copy:SetJustifyH(values(o:GetJustifyH()))
            copy:SetJustifyV(values(o:GetJustifyV()))
            copy:SetTextColor(values(o:GetTextColor()))
            copy:SetShadowColor(values(o:GetShadowColor()))
            copy:SetShadowOffset(values(o:GetShadowOffset()))
            copy:SetSpacing(values(o:GetSpacing()))
            copy:SetWordWrap(values(o:CanWordWrap()))
            copy:SetNonSpaceWrap(values(o:CanNonSpaceWrap()))
            copy:SetMaxLines(values(o:GetMaxLines()))
            copy:SetTextScale(public(o:GetTextScale()))
            copy:SetRotation(public(o:GetRotation()))
            s.resources[asset]={type="fontFile",path=font}
        elseif kind=="Texture" then
            copy=take("Texture",owner)
            local success,result=pcall(function()
                if (s.item.id=="player" and id:match("%.PlayerPortrait$")) or (s.item.id=="target" and id:match("%.TargetFrameContainer%.Portrait$")) then
                    SetPortraitTexture(copy,s.item.id)
                    copy:SetVertexColor(values(o:GetVertexColor()))
                    local key="portrait:"..s.item.id
                    s.resources[key]={type="unitPortrait",unit=s.item.id}
                    return key
                end
                return texture(o,copy)
            end)
            if not success then copy:Hide() error(result) end
            asset=result
        else
            error("Regionstyp "..kind)
        end
        local function finish()
            copy:SetDrawLayer(layer,sub)
            local opacity=o:IsIgnoringParentAlpha() and 1 or alpha
            copy:SetAlpha(public(o:GetAlpha())*opacity)
            if bar and o==bar:GetStatusBarTexture() then
                -- Retain the native interpolation, fill direction and clipping semantics via a private status bar.
                local b=take("StatusBar",owner)
                layers[#layers+1]={z=(strata[frame:GetFrameStrata()] or 0)*100000+frame:GetFrameLevel(),frame=b}
                locate(bar,b,id..".statusBar",asset,"statusbar",true)
                b:SetOrientation(bar:GetOrientation())
                b:SetReverseFill(public(bar:GetReverseFill()))
                b:SetMinMaxValues(values(bar:GetMinMaxValues()))
                b:SetValue(public(bar:GetValue()))
                assert(b:SetStatusBarTexture(copy),"Native Füllung nicht verfügbar")
                s:register(id,copy,asset,"texture",{point="TOPLEFT",relative=id..".statusBar",relativePoint="TOPLEFT",dx=0,dy=0},true)
            else
                locate(o,copy,id,asset,kind=="Texture" and "texture" or "font",true)
            end
            if kind=="Texture" then
                for n=1,public(o:GetNumMaskTextures()) do
                    local source=public(o:GetMaskTexture(n))
                    readObject(source)
                    local mask=take("MaskTexture",owner)
                    local maskAsset=texture(source,mask)
                    locate(source,mask,id..".mask"..n,maskAsset,"mask",false)
                    copy:AddMaskTexture(mask)
                end
            end
        end
        local ok,err=pcall(finish)
        if not ok then copy:Hide() error(err) end
    end
    local function walk(frame,parent,id)
        readObject(frame)
        if frame~=original and not public(frame:IsShown()) then return end
        local alpha=public(frame:GetEffectiveAlpha())
        if alpha==0 then return end
        local kind=frame:GetObjectType()
        if kind=="Cooldown" then
            if public(frame:GetCooldownDuration())>0 then issue(id,"Zeitabhängige Cooldown-Überlagerung") end
        end
        local holder=take("Frame",parent)
        -- Ignore parent scale here; every copied region is placed from common native coordinates.
        holder:SetAllPoints(s.root)
        if frame:DoesClipChildren() then
            local box=assert(G.rect(frame),"Clipping-Bereich fehlt")
            holder:ClearAllPoints()
            holder:SetSize((box.right-box.left)/unit,(box.bottom-box.top)/unit)
            holder:SetPoint("TOPLEFT",s.root,"TOPLEFT",(box.left-origin.left)/unit,(origin.top-box.top)/unit)
            holder:SetClipsChildren(true)
        end
        local z=(strata[frame:GetFrameStrata()] or 0)*100000+frame:GetFrameLevel()
        layers[#layers+1]={z=z,frame=holder}
        levels[z]=true
        if kind=="Minimap" then
            local ok,err=pcall(function()
                local map=take("Minimap",holder)
                locate(frame,map,id..".terrain","ui-hud-minimap-frame-generic-mask","nativeRenderer",true)
                layers[#layers+1]={z=z,frame=map}
            end)
            if not ok then issue(id..".terrain",err) end
        elseif kind=="PlayerModel" or kind=="ModelScene" or kind=="Model" then
            issue(id,"Dynamischer 3D-Inhalt")
        end
        local function visit(child,n,isFrame)
            readObject(child)
            if not public(child:IsShown()) then return end
            local location=child.GetSourceLocation and public(child:GetSourceLocation()) or ""
            local addon=location:gsub("\\","/"):match("[Aa]dd[Oo]ns/([^/]+)")
            if addon and not addon:match("^Blizzard_") then return end
            local key=public(child:GetParentKey())
            if not key or key=="" then key=public(child:GetName()) or (child:GetObjectType()..n) end
            local childId=id.."."..tostring(key)

            if isFrame then walk(child,holder,childId)
            else region(child,holder,childId,alpha,frame,kind=="StatusBar" and frame) end
        end
        local function guarded(child,i,isFrame)
            local firstObject,firstPart=#allocated+1,#s.parts+1
            local ok,err=pcall(visit,child,i,isFrame)
            if ok then return end
            for j=firstObject,#allocated do allocated[j]:Hide() end
            for j=#s.parts,firstPart,-1 do
                s.nodes[s.parts[j].id]=nil
                table.remove(s.parts,j)
            end
            issue(id..(isFrame and ".frame" or ".region")..i,err)
        end
        for i,o in ipairs({frame:GetRegions()}) do guarded(o,i,false) end
        for i,f in ipairs({frame:GetChildren()}) do guarded(f,i,true) end
    end
    walk(original,s.root,name)
    for i=#s.parts,1,-1 do
        if not s.parts[i].obj:IsShown() then table.remove(s.parts,i) end
    end
    assert(#s.parts>0,"Keine lesbaren sichtbaren Regionen")
    local order={}
    for z in pairs(levels) do order[#order+1]=z end
    table.sort(order)
    for i,z in ipairs(order) do levels[z]=i end
    for _,l in ipairs(layers) do l.frame:SetFrameLevel(s.root:GetFrameLevel()+levels[l.z]) end
    s.frontLevel=s.root:GetFrameLevel()+#order+1
    if #omitted==0 then s.sample.omissions=nil else s.partial=true end
end

S.captureOriginal=capture

local nativeSourceFiles={
    quests={"Blizzard_ObjectiveTracker/Blizzard_ObjectiveTracker.lua"},
    minimap={"Blizzard_Minimap/Camelot/MinimapIndicatorFrameTemplate.xml"},
}
for _,item in ipairs(S.items) do
    local sources={}
    for k,v in pairs(item.sources) do sources[k]=v end
    sources.files={}
    for _,file in ipairs(item.sources.files) do sources.files[#sources.files+1]=file end
    for _,file in ipairs(nativeSourceFiles[item.id] or {}) do sources.files[#sources.files+1]=file end
    if item.id~="actions" then
        item.variants[#item.variants+1]={id="native",label="Nativer Gesamtzustand",capture=capture,sources=sources}
    end
end
