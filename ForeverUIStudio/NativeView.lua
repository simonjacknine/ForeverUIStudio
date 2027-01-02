local _, S=...
local L = S.L
local G=S.geometry

-- Read one visible Blizzard tree once. All setters below receive newly created Studio objects.
-- Do not run original OnLoad, secure handlers, navigation, or unit/action button scripts.
local roots={player="PlayerFrame",target="TargetFrame",minimap="MinimapCluster",
    quests="ObjectiveTrackerFrame",actions="MainActionBar",xp="MainStatusTrackingBarContainer"}
S.nativeRoots=roots
-- The four bars, override bars, page tracker and prompts share this root.
-- Capturing the PageUnit's children separately loses their relative anchors.
local gamepad={root="GamepadMainActionBarFrame",
    guide=L("Enable the gamepad UI in WoW, close the binding editor and retry /foreverui gamepad.")}
S.gamepadBars=gamepad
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
    if issecretvalue and issecretvalue(v) then error(L("Protected client value"),0) end
    return v
end
local function values(...)
    for i=1,select("#",...) do public(select(i,...)) end
    return ...
end
local function readObject(o)
    public(o)
    if public(o:IsForbidden()) then error(L("Region is restricted"),0) end
end

function gamepad.preferred()
    local function visible(name)
        local frame=public(_G[name])
        if not frame then return false end
        readObject(frame)
        return public(frame:IsVisible())
    end
    local ok,padOnly=pcall(function() return visible(gamepad.root) and not visible(roots.actions) end)
    return ok and padOnly
end

local function nativeChild(o,includeHidden,includeAddon)
    readObject(o)
    if not includeHidden and not public(o:IsShown()) then return false end
    local location=o.GetSourceLocation and public(o:GetSourceLocation()) or ""
    local addon=location:gsub("\\","/"):match("[Aa]dd[Oo]ns/([^/]+)")
    return not addon or addon:match("^Blizzard_") or addon==includeAddon
end

local function visibleLayer(o,frame)
    if public(o:GetAlpha())==0 then return end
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
    return layer,sub
end

-- Cheap existence check, not a capture. Stop at the first drawable branch.
-- A full capture still validates geometry, masks and resources before use.
function S.hasCatalogContent(o,parent)
    if parent then
        if not nativeChild(o) then return false end
    else readObject(o) end
    local kind=public(o:GetObjectType())
    if kind=="Texture" or kind=="FontString" then
        parent=parent or public(o:GetParent())
        readObject(parent)
        if not visibleLayer(o,parent) then return false end
        if kind=="FontString" then return (public(o:GetText()) or "")~="" end
        return public(o:GetAtlas()) or public(o:GetTextureFileID()) or public(o:GetTexture())
    end
    if kind=="Minimap" then return true end
    if not o.GetRegions or public(o:GetEffectiveAlpha())==0 then return false end
    local function any(...)
        for i=1,select("#",...) do
            local obj=select(i,...)
            local ok,found=pcall(S.hasCatalogContent,obj,o)
            if ok and found then return true end
        end
    end
    return any(o:GetRegions()) or any(o:GetChildren())
end

local function sourceAnchors(o,paths)
    local anchors={}
    for i=1,public(o:GetNumPoints()) do
        local point,relative,to,dx,dy=values(o:GetPoint(i))
        relative=relative or public(o:GetParent())
        readObject(relative)
        anchors[i]={point=point,relative=public(relative:GetName()) or public(relative:GetParentKey())
            or S.unavailable("Unbenannter nativer Elternanker"),relativeId=paths and paths[relative],
            relativePoint=to,dxUI=dx,dyUI=dy}
    end
    return anchors[1] and anchors or S.unavailable("Impliziter nativer Anker")
end
local function owned(target,parent)
    assert(target and target:GetParent()==parent,L("No isolated widget available"))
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
    assert(map~=Minimap,L("No second map renderer available"))
    assert(info.file,L("Map mask has no FileDataID"))
    map:SetMaskTexture(info.file)
    map:EnableMouse(false)
    map:EnableMouseWheel(false)
    return map
end

-- Only use a visible container with the requested bar. XP and reputation may
-- switch places when tracking a faction, reaching max level or changing HUD mode.
function S.statusContainer(kind)
    for _,name in ipairs({"MainStatusTrackingBarContainer","SecondaryStatusTrackingBarContainer"}) do
        local ok,found=pcall(function()
            local obj=resolvePath(name)
            if not obj then return end
            readObject(obj)
            if not public(obj:IsVisible()) then return end
            if kind=="xp" then
                local shown=obj:GetShownBar()
                return shown and public(shown.isExpBar)
            end
            local bars=StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum
            return bars and public(obj.shownBarIndex)==bars.Reputation
        end)
        if ok and found then return name end
    end
end

local function moduleRoots(flags,tracking)
    local targets={
        main="MainActionBar",micro="MicroMenuContainer",bags="BagsBar",keyring="KeyRingButton",
        bar2="MultiBarBottomLeft",bar3="MultiBarBottomRight",page="MainActionBar.ActionBarPageNumber",
        left="MainActionBar.EndCaps.LeftEndCap",right="MainActionBar.EndCaps.RightEndCap",
    }
    if flags.xp then targets.xp=S.statusContainer("xp") end
    local sources,missing,names={},S.array(),{}
    local modules=S.actionModules
    if tracking then
        targets.reputation=S.statusContainer("reputation")
        modules={{id="reputation",label=L("Reputation bar")},{id="xp",label=L("XP bar")}}
    end
    for _,module in ipairs(modules) do
        local key=module.id
        if flags[key] then
            local path=targets[key]
            local ok,frame=pcall(function()
                local f=path and resolvePath(path)
                assert(f,L("Missing original"))
                readObject(f)
                assert(public(f:IsVisible()) and G.rect(f),L("Original hidden"))
                return f
            end)
            if ok then
                sources[#sources+1]={key=key,path=path,frame=frame}
                names[#names+1]=path
            else
                missing[#missing+1]={region=key,status="Nicht verfügbar",reason=module.label.." · "..tostring(frame)}
            end
        end
    end
    return sources,missing,table.concat(names," + ")
end

-- Keep the capture failure distinct from an arbitrary client error or frame name.
function S.restrictedCapture(err)
    return err==L("Protected client value") or err==L("Region is restricted")
        or err==L("All readable regions are protected")
end

-- UIPanelManager anchors some LoadOnDemand windows only when they open.
-- Reconstruct their local layout without moving, showing or running scripts
-- on the originals. All coordinates here use the same space as G.rect.
local function catalogLayout(root,sample,includeAddon)
    local boxes={}
    local function resolve(o)
        readObject(o)
        if boxes[o]~=nil then return boxes[o] or nil end
        boxes[o]=false -- also breaks cyclic anchor dependencies
        local rect=G.rect(o,values)
        if rect then boxes[o]=rect return rect end
        local scale=public(o:GetEffectiveScale())
        if not G.number(scale) or scale<=0 then return end
        local w,h=public(o:GetWidth()),public(o:GetHeight())
        w=G.number(w) and w*scale or 0
        h=G.number(h) and h*scale or 0
        local x,y,u,v
        for i=1,public(o:GetNumPoints()) do
            local point,relative,to,dx,dy=values(o:GetPoint(i))
            local uv=G.points[point]
            local ref=resolve(relative or public(o:GetParent()))
            if not (uv and ref and G.points[to or point] and G.number(dx) and G.number(dy)) then return end
            local p=G.point(ref,to or point)
            local px,py=p.x+dx*scale,p.y-dy*scale
            if not x then
                x,y,u,v=px,py,uv[1],uv[2]
            else
                if uv[1]~=u then w=(px-x)/(uv[1]-u) end
                if uv[2]~=v then h=(py-y)/(uv[2]-v) end
            end
        end
        if not (w>0 and h>0 and G.number(w) and G.number(h)) then return end
        if not x then
            -- Only a selected object or its unplaced top-level panel may
            -- supply a local origin. Never stack unanchored children at (0,0).
            if o~=root and public(o:GetParent())~=UIParent then return end
            x,y,u,v=0,0,0,0
        end
        local l,t=x-w*u,y-h*v
        boxes[o]={left=l,top=t,right=l+w,bottom=t+h}
        sample.geometrySource=sample.geometrySource or "anchors"
        return boxes[o]
    end
    local origin=resolve(root)
    if not origin and root.GetRegions then
        -- Layout containers can have zero area even while their children
        -- are independently anchored to other parts of the UI.
        local function collect(child)
            if not nativeChild(child,false,includeAddon) or public(child:GetObjectType())=="MaskTexture" then return end
            local box=resolve(child)
            if box then
                origin=G.union(origin,box)
            elseif child.GetRegions then
                for _,obj in ipairs({child:GetRegions()}) do pcall(collect,obj) end
                for _,obj in ipairs({child:GetChildren()}) do pcall(collect,obj) end
            end
        end
        for _,obj in ipairs({root:GetRegions()}) do pcall(collect,obj) end
        for _,obj in ipairs({root:GetChildren()}) do pcall(collect,obj) end
        if origin then
            sample.geometrySource="children"
            boxes[root]=origin
        end
    end
    return origin,resolve
end

local function capture(s,_,sourceFrame)
    if InCombatLockdown() then error(L("Paused in combat"),0) end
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
    s.sample={mode="Nativer sichtbarer Zustand bei der Erfassung",omissions={}}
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
    local customObj=sourceFrame or (s.variant and s.variant.customFrameObj)
    local customTarget=s.variant and s.variant.customTarget
    local name=customTarget or roots[s.item.id] or s.item.native
    local bbfUnit=s.item.bbfUnit
    local sources,missing,original
    if s.variant.compareModules then
        sources,missing,name=moduleRoots(s.variant.compareModules,s.variant.tracking)
        assert(sources[1],L("No matching original bar visible"))
        original=sources[1].frame
    else
        if not customTarget and not customObj and s.item.id=="xp" then
            name=S.statusContainer("xp")
            if not name and s.variant.allowReputation then name=S.statusContainer("reputation") end
            assert(name,s.variant.allowReputation and L("No active XP or reputation bar") or L("XP bar is hidden"))
        end
        if s.item.catalog then original=S.resolveCatalogFrame(s.item,not s.noLoad)
        else original=customObj or resolvePath(name) end
    end
    local guide=s.variant.guide
    local includeAddon=s.variant.includeAddon
    if guide and not public(original) then error(guide,0) end
    assert(original,L("Missing original frame: ")..tostring(name))
    readObject(original)
    local hidden=not public(original:IsVisible())
    if guide and hidden then error(guide,0) end
    if hidden and not s.item.catalog then error(L("Original frame is hidden: ")..tostring(name)) end
    local origin,rect
    if s.item.catalog or guide then origin,rect=catalogLayout(original,s.sample,includeAddon)
    else origin,rect=G.rect(original),G.rect end
    if not origin then error(L("Native frame geometry unavailable"),0) end
    for _,src in ipairs(sources or {}) do origin=G.union(origin,G.rect(src.frame)) end
    local unit=public(original:GetEffectiveScale())
    if not G.number(unit) or unit<=0 then error(L("Native frame geometry unavailable"),0) end
    s.root:SetSize((origin.right-origin.left)/unit,(origin.bottom-origin.top)/unit)
    s.native=name
    s.sample.hidden=hidden or nil
    if hidden then s.sample.mode="Nativer Layoutzustand eines ausgeblendeten Frames" end
    if missing then s.sample.omissions=missing end
    local omitted=s.sample.omissions
    local moduleKey
    -- Keep only plain data after capture. Resolve anchor targets after visiting
    -- siblings so unnamed frames and forward references get their actual path.
    local paths,objects,nodes={},{},{}
    s.hierarchy=s.inspect and S.array() or nil
    local function remember(o,id,parent,shown,blocked)
        if not s.hierarchy or nodes[id] then return end
        local node={id=id,parent=parent,shown=shown,blocked=blocked}
        if o then
            node.kind=public(o:GetObjectType())
            paths[o],objects[id]=paths[o] or id,o
        end
        nodes[id]=node
        s.hierarchy[#s.hierarchy+1]=node
    end
    local function childPath(child,id,n)
        local key=public(child:GetParentKey())
        if s.variant.childKey and (not key or key=="") then key=s.variant.childKey(child) end
        if not key or key=="" then key=public(child:GetName()) or (child:GetObjectType()..n) end
        return uniqueId(id.."."..tostring(key))
    end
    -- Hidden descendants still belong to the hierarchy, but never create
    -- drawables, reserve pixels, or influence the measured bounds.
    local function hidden(o,id,parent)
        remember(o,id,parent,false)
        if not o.GetChildren then return end
        local function collect(child,i)
            if nativeChild(child,true,includeAddon) then hidden(child,childPath(child,id,i),id) end
        end
        for i,v in ipairs({o:GetRegions()}) do pcall(collect,v,i) end
        for i,v in ipairs({o:GetChildren()}) do pcall(collect,v,i) end
    end
    local layers,levels={},{}
    local function issue(id,reason)
        omitted[#omitted+1]={region=id,status="Nicht verfügbar",reason=tostring(reason)}
    end
    local function addLayer(z,frame)
        layers[#layers+1]={z=z,frame=frame}
        levels[z]=true
    end
    local function locate(o,copy,id,asset,role,reserve)
        local box=assert(rect(o),L("No readable area"))
        local k=public(o:GetEffectiveScale())/unit
        copy:SetScale(k)
        copy:SetSize((box.right-box.left)/unit/k,(box.bottom-box.top)/unit/k)
        s:place(id,copy,asset,role,"TOPLEFT","native","TOPLEFT",
            (box.left-origin.left)/unit/k,(origin.top-box.top)/unit/k,reserve)
        local part=s.parts[#s.parts]
        part.module=moduleKey
        if s.hierarchy then
            if not nodes[id] then remember(o,id,paths[o:GetParent()],true) end
            part.sourceId=paths[o] or id
        else
            local ok,anchors=pcall(sourceAnchors,o)
            part.sourceAnchors=ok and anchors or S.unavailable("Geschützter nativer Anker")
        end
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
                error(L("Cannot resolve native texture"))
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
        local layer,sub=visibleLayer(o,frame)
        if not layer then return end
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
            asset=assert(public(font),L("Missing font file"))
            copy=take("FontString",targetOwner)
            assert(copy:SetFont(font,public(size),flags),L("Font unavailable"))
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
                local token=s.item.unitToken or s.item.id
                local flarePortrait=includeAddon=="FlareUI" and s.item.unitToken and id:match("%.Portrait%.Tex$")
                    and not public(o:GetAtlas())
                if flarePortrait or (token=="player" and id:match("%.PlayerPortrait$")) or (token=="target" and id:match("%.TargetFrameContainer%.Portrait$")) then
                    if bbfUnit and (public(o:GetAtlas()) or public(o:GetTexture())) then return texture(o,copy) end
                    if flarePortrait then
                        -- FlareUI draws the player's portrait in its settings samples.
                        if sourceFrame then token="player" end
                        SetPortraitTexture(copy,token,true)
                    else
                        SetPortraitTexture(copy,token)
                    end
                    if includeAddon then
                        -- Addons can flip the portrait without changing the unit.
                        copy:SetTexCoord(values(o:GetTexCoord()))
                        copy:SetDesaturation(public(o:GetDesaturation()))
                    end
                    copy:SetVertexColor(values(o:GetVertexColor()))
                    local key="portrait:"..token
                    s.resources[key]={type="unitPortrait",unit=token}
                    return key
                end
                return texture(o,copy)
            end)
            if not success then copy:Hide() error(result) end
            asset=result
        else
            error(L("Region type ")..kind)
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
                assert(b:SetStatusBarTexture(copy),L("Native fill unavailable"))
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
                    s.parts[#s.parts].maskOwner=id
                    copy:AddMaskTexture(mask)
                end
            end
        end
        local ok,err=pcall(finish)
        if not ok then copy:Hide() error(err) end
    end
    local function walk(frame,parent,id)
        readObject(frame)
        if s.hierarchy then remember(frame,id,paths[frame:GetParent()],public(frame:IsShown())) end
        if frame~=original and not public(frame:IsShown()) then return end
        local alpha=public(frame:GetEffectiveAlpha())
        if alpha==0 then
            if s.hierarchy then nodes[id].shown=false hidden(frame,id) end
            return
        end
        local kind=frame:GetObjectType()
        if kind=="Cooldown" then
            if public(frame:GetCooldownDuration())>0 then issue(id,"Zeitabhängige Cooldown-Überlagerung") end
        end
        local holder=take("Frame",parent)
        -- Ignore parent scale here; every copied region is placed from common native coordinates.
        holder:SetAllPoints(s.root)
        if public(frame:DoesClipChildren()) then
            local box=assert(rect(frame),L("Missing clipping area"))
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
        elseif kind=="PlayerModel" or kind=="ModelScene" or kind=="Model" or kind=="DressUpModel"
            or kind=="CinematicModel" or kind=="TabardModel" or kind=="ModelFFX" then
            issue(id,"Dynamischer 3D-Inhalt")
        elseif kind=="MovieFrame" or kind=="Browser" then
            issue(id,"Externer Bildinhalt")
        elseif kind=="ScrollingMessageFrame" or kind=="MessageFrame" or kind=="EditBox" or kind=="SimpleHTML" then
            issue(id,"Dynamischer Textinhalt")
        end
        local function visit(child,n,isFrame)
            if not nativeChild(child,s.hierarchy,includeAddon) then return end
            -- End caps, page controls and the key ring are independent switches.
            if moduleKey=="main" and (child==frame.EndCaps or child==frame.ActionBarPageNumber
                or child==frame.VehicleLeaveButton) then return end
            if moduleKey=="bags" and child==KeyRingButton then return end
            local childId=childPath(child,id,n)
            if s.hierarchy and not public(child:IsShown()) then hidden(child,childId,id) return end
            if isFrame then walk(child,holder,childId)
            else
                remember(child,childId,id,true)
                region(child,holder,childId,alpha,frame,barInfo)
            end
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
            local failed=paths[child] or id..(isFrame and ".frame" or ".region")..i
            if nodes[failed] then nodes[failed].blocked=true
            else remember(nil,failed,id,false,true) end
            issue(failed,err)
        end
        for i,o in ipairs({frame:GetRegions()}) do guarded(o,i,false) end
        for i,f in ipairs({frame:GetChildren()}) do guarded(f,i,true) end
    end
    if sources then
        s.sample.modules={}
        for _,src in ipairs(sources) do
            moduleKey=src.key
            local before=#s.parts
            local ok,err=pcall(walk,src.frame,s.root,src.path)
            if ok and #s.parts>before then s.sample.modules[moduleKey]=src.path
            else issue(moduleKey,err or "Keine sichtbaren Regionen") end
        end
    elseif original:GetObjectType()=="Texture" or original:GetObjectType()=="FontString" then
        local parent=original:GetParent()
        readObject(parent)
        region(original,s.root,name,public(parent:GetEffectiveAlpha()),parent)
    else
        walk(original,s.root,name)
    end
    for i=#s.parts,1,-1 do
        if not s.parts[i].obj:IsShown() then
            s.nodes[s.parts[i].id]=nil
            table.remove(s.parts,i)
        end
    end
    if #s.parts==0 then
        for _,entry in ipairs(omitted) do
            if S.restrictedCapture(entry.reason) then
                error(L("All readable regions are protected"),0)
            end
        end
        error(L("No readable visible regions"),0)
    end
    if s.hierarchy then
        for _,node in ipairs(s.hierarchy) do
            local obj=objects[node.id]
            if obj and not node.blocked then
                local ok,a=pcall(sourceAnchors,obj,paths)
                node.anchors=ok and a or S.unavailable("Geschützter nativer Anker")
                if node.shown or obj==original then
                    local valid,r=pcall(rect,obj)
                    if valid and r then node.boundsUI=G.map(r,origin,1/unit,1/unit) end
                end
            end
        end
        for _,part in ipairs(s.parts) do
            local source=nodes[part.sourceId]
            part.sourceAnchors=source and source.anchors
        end
    end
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
    label=tostring(label or L("Unknown"))
    -- Old IDs folded punctuation to underscores. Reserve a disjoint namespace
    -- for paths and literal underscores so neither can overwrite a legacy ID.
    local variantId="frame_"..label
    if label:find("[^%w%-]") then
        variantId="frame."..label:gsub("[^%w_%-]",function(c) return (".%02X"):format(c:byte()) end)
    end
    local sources={
        mode="Freier Frame-Inspektor",
        files=S.array(),
    }
    local variant={
        id=variantId,
        label=L("Custom frame · ")..label, exportLabel="Freier Frame · "..label,
        capture=capture,
        isNative=true,
        customTarget=frameName,
        customFrameObj=frameObj,
        sources=sources,
    }
    return {
        id="custom",
        label=L("Custom frame"),
        native=label,
        templates={},
        variants={variant},
        sources=sources,
    },variant
end

S.captureOriginal=capture

local nativeSourceFiles={
    quests={"Blizzard_ObjectiveTracker/Blizzard_ObjectiveTracker.lua"},
}
for i,item in ipairs(S.items) do
    if item.id=="actions" then
        local label="Gamepad · Full native view"
        local meta={}
        for k,v in pairs(item.sources) do meta[k]=v end
        meta.files={"Blizzard_GamepadActionBars/MainActionBarFrame.xml","Blizzard_GamepadActionBars/MainActionBarFrame.lua",
            "Blizzard_GamepadActionBars/ActionBarTemplates.xml","Blizzard_GamepadActionBars/PageUnit.lua",
            "Blizzard_GamepadActionBars/ActionBar.lua","Blizzard_GamepadActionBars/ActionBarButton.xml"}
        gamepad.itemIndex,gamepad.variantIndex=i,#item.variants+1
        gamepad.variant={id="gamepad",label=L(label),exportLabel=S.schemaText(label),capture=capture,
            isNative=true,customTarget=gamepad.root,sources=meta,guide=gamepad.guide}
        item.variants[gamepad.variantIndex]=gamepad.variant
    end
    local sources={}
    for k,v in pairs(item.sources) do sources[k]=v end
    sources.files={}
    for _,file in ipairs(item.sources.files) do sources.files[#sources.files+1]=file end
    for _,file in ipairs(nativeSourceFiles[item.id] or {}) do sources.files[#sources.files+1]=file end
    item.variants[#item.variants+1]={id="native",label=L("Full native view"),exportLabel="Nativer Gesamtzustand",capture=capture,isNative=true,
        allowReputation=item.id=="xp",sources=sources}
end
