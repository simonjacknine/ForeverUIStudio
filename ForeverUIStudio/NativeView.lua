local _, S=...
local G=S.geometry

-- Read one visible Blizzard tree once. All setters below receive newly created Studio objects.
-- Do not run original OnLoad, secure handlers, navigation, or unit/action button scripts.
local roots={player="PlayerFrame",target="TargetFrame",minimap="MinimapCluster",
    quests="ObjectiveTrackerFrame",actions="MainActionBar",xp="MainStatusTrackingBarContainer"}
S.nativeRoots=roots
S.customPresets={"PlayerCastingBarFrame","BuffFrame","DebuffFrame","PartyFrame","BagsBar","MicroMenuContainer"}
local strata={BACKGROUND=0,LOW=1,MEDIUM=2,HIGH=3,DIALOG=4,FULLSCREEN=5,FULLSCREEN_DIALOG=6,TOOLTIP=7}
local layerRank={BACKGROUND=1,BORDER=2,ARTWORK=3,OVERLAY=4,HIGHLIGHT=5}
local function resolvePath(path)
    if type(path)~="string" or path=="" then return nil end
    if _G[path] then return _G[path] end
    local cur=_G
    for seg in path:gmatch("[^%.]+") do
        if type(cur)~="table" then return nil end
        cur=cur[seg]
        if not cur then return nil end
    end
    return cur
end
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
local function resetTexture(o,isMask)
    o:SetTexCoord(0,1,0,1)
    o:SetHorizTile(false)
    o:SetVertTile(false)
    o:SetRotation(0)
    o:ClearTextureSlice()
    for vertex=1,4 do o:SetVertexOffset(vertex,0,0) end
    if not isMask then
        o:SetBlendMode("BLEND")
        o:SetDesaturation(0)
        o:SetSnapToPixelGrid(false)
        o:SetTexelSnappingBias(0)
        o:SetVertexColor(1,1,1,1)
    end
end

function S.privateMap(scene,parent)
    local info=scene:atlasInfo("ui-hud-minimap-frame-generic-mask")
    local map=owned(CreateFrame("Minimap",nil,parent),parent)
    -- Only configure a distinct renderer. Do not write world zoom, tracking filters or CVars.
    assert(map~=Minimap,"Kein zweiter Kartenrenderer verfügbar")
    assert(info.file,"Kartenmaske ohne FileDataID")
    map:SetMaskTexture(info.file)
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
                resetTexture(o,false)
            elseif kind=="MaskTexture" then
                resetTexture(o,true)
            elseif kind=="StatusBar" then
                pcall(o.SetStatusBarTexture,o,nil)
            end
        end
        bucket.used=0
    end
    s.parts,s.resources,s.nodes,s.partial={},{},{native=s.root},false
    local allocated,seenIds={},{}
    local function uniqueId(base)
        local count=(seenIds[base] or 0)+1
        seenIds[base]=count
        return count==1 and base or (base.."#"..count)
    end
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
        if kind=="Texture" then resetTexture(o,false)
        elseif kind=="MaskTexture" then resetTexture(o,true) end
        allocated[#allocated+1]=o
        o:Show()
        return o
    end
    local customObj=s.variant and s.variant.customFrameObj
    local customTarget=s.variant and s.variant.customTarget
    local name=customTarget or roots[s.item.id] or s.item.native
    local original=customObj or (s.item.catalog and S.resolveCatalogFrame(s.item,true)) or resolvePath(name)
    assert(original,"Originalframe fehlt: "..tostring(name))
    readObject(original)
    if not customTarget and not customObj and s.item.id=="xp" then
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
    if hidden and not s.item.catalog then error("Originalframe ist ausgeblendet: "..tostring(name)) end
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
    local function addLayer(z,frame)
        layers[#layers+1]={z=z,frame=frame}
        levels[z]=true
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
            local raw=public(o:GetTexture())
            if type(file)=="number" and file>0 then
                t:SetTexture(file)
                asset="file:"..file
                s.resources[asset]={type="file",id=file}
            elseif type(raw)=="number" and raw>0 then
                t:SetTexture(raw)
                asset="file:"..raw
                s.resources[asset]={type="file",id=raw}
            elseif type(raw)=="string" and (raw:match("^Color%-") or raw=="Solid Texture") then
                local cr,cg,cb,ca=raw:match("^Color%-(%x%x)(%x%x)(%x%x)(%x%x)$")
                if cr then
                    t:SetColorTexture(tonumber(cr,16)/255,tonumber(cg,16)/255,tonumber(cb,16)/255,tonumber(ca,16)/255)
                else
                    t:SetColorTexture(1,1,1,1)
                end
                asset="color:"..raw
                s.resources[asset]={type="color",value=raw}
            elseif type(raw)=="string" and raw~="" then
                t:SetTexture(raw)
                asset="path:"..raw
                s.resources[asset]={type="filePath",path=raw}
            else
                error("Kein auflösbares natives Texturbild")
            end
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
        if l and top and r and bottom and (l>0 or top>0 or r>0 or bottom>0) then
            t:SetTextureSliceMargins(l,top,r,bottom)
            local mode=public(o:GetTextureSliceMode())
            if mode then t:SetTextureSliceMode(mode) end
        else
            t:ClearTextureSlice()
        end
        for vertex=1,4 do t:SetVertexOffset(vertex,values(o:GetVertexOffset(vertex))) end
        return asset
    end
    local function region(o,owner,id,alpha,frame,barInfo)
        readObject(o)
        if not public(o:IsShown()) or public(o:GetAlpha())==0 then return end
        local layer,sub=values(o:GetDrawLayer())
        if not public(frame:IsDrawLayerEnabled(layer)) then return end
        if layer=="HIGHLIGHT" and not public(frame:IsHighlightLocked()) then return end
        if frame.GetButtonState then
            local state=public(frame:GetButtonState())
            local enabled=public(frame:IsEnabled())
            local pushed=frame.GetPushedTexture and frame:GetPushedTexture()
            local disabled=frame.GetDisabledTexture and frame:GetDisabledTexture()
            local normal=frame.GetNormalTexture and frame:GetNormalTexture()
            if (o==pushed and state~="PUSHED") or
               (o==disabled and enabled) or
               (o==normal and ((state=="PUSHED" and pushed) or (not enabled and disabled))) then return end
        end
        local kind=o:GetObjectType()
        if kind=="MaskTexture" then return end -- Applied to actual owners below.
        local targetOwner=owner
        local isFill=barInfo and o==barInfo.fill
        if barInfo and not isFill then
            local rank=layerRank[layer] or 0
            if rank>barInfo.fillRank or (rank==barInfo.fillRank and (sub or 0)>barInfo.fillSub) then
                targetOwner=barInfo.getOverlay()
            end
        end
        local copy,asset
        if kind=="FontString" then
            local text=public(o:GetText())
            if not text or text=="" then return end
            local font,size,flags=o:GetFont()
            asset=assert(public(font),"Schriftdatei fehlt")
            copy=take("FontString",targetOwner)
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
            copy=take("Texture",targetOwner)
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
            local opacity=public(o:IsIgnoringParentAlpha()) and 1 or alpha
            copy:SetAlpha(public(o:GetAlpha())*opacity)
            if isFill then
                -- Retain native interpolation, fill direction and clipping semantics via a private status bar.
                -- Register only the StatusBar frame so 0%-filled bars still report valid geometry without duplicate protection entries.
                local bar=barInfo.bar
                local b=take("StatusBar",owner)
                addLayer(barInfo.z+0.25,b)
                locate(bar,b,id,asset,"statusbar",true)
                assert(b:SetStatusBarTexture(copy),"Native Füllung nicht verfügbar")
                b:SetOrientation(public(bar:GetOrientation()))
                b:SetReverseFill(public(bar:GetReverseFill()))
                b:SetMinMaxValues(values(bar:GetMinMaxValues()))
                b:SetValue(public(bar:GetValue()))
            else
                locate(o,copy,id,asset,kind=="Texture" and "texture" or "font",true)
            end
            if kind=="Texture" then
                for n=1,public(o:GetNumMaskTextures()) do
                    local source=public(o:GetMaskTexture(n))
                    readObject(source)
                    local mask=take("MaskTexture",targetOwner)
                    local maskAsset=texture(source,mask)
                    locate(source,mask,uniqueId(id..".mask"..n),maskAsset,"mask",false)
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
        if public(frame:DoesClipChildren()) then
            local box=assert(G.rect(frame),"Clipping-Bereich fehlt")
            holder:ClearAllPoints()
            holder:SetSize((box.right-box.left)/unit,(box.bottom-box.top)/unit)
            holder:SetPoint("TOPLEFT",s.root,"TOPLEFT",(box.left-origin.left)/unit,(origin.top-box.top)/unit)
            holder:SetClipsChildren(true)
        end
        local z=(strata[public(frame:GetFrameStrata())] or 0)*100000+public(frame:GetFrameLevel())
        addLayer(z,holder)
        local barInfo
        if kind=="StatusBar" then
            local okFill,fill=pcall(frame.GetStatusBarTexture,frame)
            if okFill and fill then
                local okLayer,fl,fs=pcall(function() return values(fill:GetDrawLayer()) end)
                local overlayHolder
                barInfo={
                    bar=frame,
                    fill=fill,
                    fillRank=okLayer and (layerRank[fl] or 0) or 3,
                    fillSub=okLayer and (fs or 0) or 0,
                    z=z,
                    getOverlay=function()
                        if not overlayHolder then
                            overlayHolder=take("Frame",holder)
                            overlayHolder:SetAllPoints(s.root)
                            addLayer(z+0.5,overlayHolder)
                        end
                        return overlayHolder
                    end,
                }
            end
        end
        if kind=="Minimap" then
            local ok,err=pcall(function()
                local map=take("Minimap",holder)
                locate(frame,map,uniqueId(id..".terrain"),"ui-hud-minimap-frame-generic-mask","nativeRenderer",true)
                addLayer(z,map)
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
            local childId=uniqueId(id.."."..tostring(key))
            if isFrame then walk(child,holder,childId)
            else region(child,holder,childId,alpha,frame,barInfo) end
        end
        local function guarded(child,i,isFrame)
            local firstObject,firstPart,firstLayer=#allocated+1,#s.parts+1,#layers+1
            local ok,err=pcall(visit,child,i,isFrame)
            if ok then return end
            for j=firstObject,#allocated do allocated[j]:Hide() end
            for j=#layers,firstLayer,-1 do table.remove(layers,j) end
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
        if not s.parts[i].obj:IsShown() then
            s.nodes[s.parts[i].id]=nil
            table.remove(s.parts,i)
        end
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

S.captureNative=capture

function S.customItem(frameName,frameObj)
    local label=frameName
    if (not label or label=="") and frameObj then
        label=(frameObj.GetName and frameObj:GetName()) or (frameObj.GetParentKey and frameObj:GetParentKey()) or "PickedFrame"
    end
    label=tostring(label or "Unbekannt")
    local safeId=label:gsub("[^%w_%-]","_")
    local sources={
        mode="Freier Frame-Inspektor",
        files=S.array(),
    }
    local variant={
        id="frame_"..safeId,
        label="Freier Frame · "..label,
        capture=capture,
        isNative=true,
        customTarget=frameName,
        customFrameObj=frameObj,
        sources=sources,
    }
    return {
        id="custom",
        label="Freier Frame",
        native=label,
        templates={},
        variants={variant},
        sources=sources,
    },variant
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
    item.variants[#item.variants+1]={id="native",label="Nativer Gesamtzustand",capture=capture,isNative=true,sources=sources}
end
