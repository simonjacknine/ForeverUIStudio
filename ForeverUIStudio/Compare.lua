local _, S = ...
local L = S.L

local function rectSize(r)
    return r.right - r.left, r.bottom - r.top
end

local function normalizeId(id)
    local tail = tostring(id or ""):match("([^%.]+)$") or tostring(id or "")
    return tail:lower()
end

local slotNames={Icon="icon",Rim="normaltexture",Checked="checkedtexture",Equipped="border",Key="hotkey",
    Name="name",Count="count"}
local function sameAsset(a,b)
    return type(a)=="string" and type(b)=="string" and a:lower()==b:lower()
end

local function findNativeVariant(item)
    for _, v in ipairs(item.variants) do
        if v.id == "native" then return v end
    end
end

-- Render the same measurements for the UI and the stable schema 1 summary.
local function summary(c,translate)
    local text
    if c.deltaWidthPx then
        text=translate("Comparison: ΔW %+d px, ΔH %+d px · %d/%d regions"):format(
            c.deltaWidthPx,c.deltaHeightPx,c.matchedCount,c.referenceRegionCount)
    else
        text=translate("Comparison: ΔW %+.2f, ΔH %+.2f UI · %d/%d regions"):format(
            c.deltaWidthUI,c.deltaHeightUI,c.matchedCount,c.referenceRegionCount)
    end
    return c.status=="Unvollständig" and text..translate(" · Incomplete") or text
end

function S.comparisonText(c)
    if c.summary then return summary(c,L) end
    return L("Comparison: ")..S.displayText(c.reason)
end

function S.compare(scene, profile, canvas, target)
    if not scene or not profile or not canvas then
        return S.unavailable("Kein aktives Profil für Soll/Ist-Abgleich")
    end
    if scene.variant.id == "native" or scene.variant.isNative then
        return S.unavailable("Vergleich nur für feste Referenzvarianten verfügbar")
    end
    if not S.nativeRoots[scene.item.id] then
        return S.unavailable("Keine native Wurzel für diese Kategorie hinterlegt")
    end
    if InCombatLockdown() then
        return S.unavailable("Im Kampf pausiert")
    end
    local nativeVariant = findNativeVariant(scene.item)
    if not nativeVariant then
        return S.unavailable("Native Variante fehlt")
    end

    local shadow = scene.compareScene
    if not shadow then
        shadow = S.newScene(canvas, scene.item, nativeVariant)
        scene.compareScene = shadow
    end
    shadow.variant=nativeVariant
    if scene.variant.id=="tot" then
        shadow.variant={id="native",customTarget="TargetFrameToT"}
    elseif scene.item.id=="minimap" and scene.variant.id=="fixed" then
        shadow.variant={id="native",customTarget="MinimapCompassTexture"}
    elseif scene.variant.id=="reputation" or scene.variant.id=="max" then
        local found=S.statusContainer("reputation")
        if not found then return S.unavailable("Rufleiste ist ausgeblendet") end
        shadow.variant={id="native",customTarget=found}
    elseif scene.variant.id=="stacked" then
        shadow.variant={id="native",tracking=true,compareModules={xp=true,reputation=true}}
    elseif scene.item.id=="xp" then
        shadow.variant={id="native"} -- A lone reputation bar is not an XP comparison.
    elseif scene.variant.id=="modular" then
        shadow.variant={id="native",compareModules=scene.sample.modules}
    end
    shadow.offsetX, shadow.offsetY = scene.offsetX, scene.offsetY
    shadow.root:SetScale(scene.root:GetScale())
    shadow.root:Show()
    local ok, err = pcall(S.captureNative, shadow, nativeVariant)
    if not ok then
        shadow.root:Hide()
        return S.unavailable(err)
    end
    local okProf, nativeProf = pcall(function()
        shadow:center()
        return S.profile(shadow, canvas, target)
    end)
    shadow.root:Hide()
    if not okProf then
        return S.unavailable(nativeProf)
    end

    local dwUI = nativeProf.widthUI - profile.widthUI
    local dhUI = nativeProf.heightUI - profile.heightUI
    local hasPx = profile.reference and profile.reference.pixelRange and profile.reference.pixelRange.width
        and nativeProf.reference and nativeProf.reference.pixelRange and nativeProf.reference.pixelRange.width
    local dwPx = hasPx and (nativeProf.reference.pixelRange.width - profile.reference.pixelRange.width) or nil
    local dhPx = hasPx and (nativeProf.reference.pixelRange.height - profile.reference.pixelRange.height) or nil

    local refNativeW, refNativeH = rectSize(profile.nativeFrameBounds.localUI)
    local liveNativeW, liveNativeH = rectSize(nativeProf.nativeFrameBounds.localUI)

    local usedNative = {}
    local matched, onlyRef, onlyNative = {}, {}, {}
    local maxAbsDeltaUI = math.max(math.abs(dwUI), math.abs(dhUI))

    local function matchRegion(refRegion)
        local refTail = normalizeId(refRegion.id)
        local best, score, ambiguous
        for j, nr in ipairs(nativeProf.regions) do
            if not usedNative[j] and nr.role == refRegion.role and nr.module==refRegion.module then
                local name = normalizeId(nr.id)
                local resource = sameAsset(refRegion.resource,nr.resource)
                local rank = name == refTail and 8 or name:find(refTail,1,true) and 4 or 0
                rank = rank + (resource and 2 or 0)
                -- Atlas names repeat across all 12 slots. Only count a matching
                -- native button index within the same selected module.
                local slot,suffix=refRegion.id:match("[Ss]lot(%d+)(%a*)$")
                local button=slot and (nr.id:match("Button(%d+)%.") or nr.id:match("ButtonContainer(%d+)%.")
                    or nr.id:match("%.slot(%d+)"))
                if button and button~=slot then
                    rank=0
                elseif button then
                    local field=slotNames[suffix] or (suffix=="" and (refRegion.module=="main" and "slotart" or "slotbackground"))
                    if field and name==field then rank=rank+8
                    elseif resource then rank=rank+4 end
                end
                if rank > 0 then
                    if not score or rank > score then
                        best, score, ambiguous = j, rank, false
                    elseif rank == score then ambiguous = true end
                end
            end
        end
        if best and not ambiguous then return best, nativeProf.regions[best] end
        return nil, nil
    end

    local totalRef = 0
    for _, rr in ipairs(profile.regions) do
        if rr.role ~= "mask" and rr.role ~= "layout" then
            totalRef = totalRef + 1
            local j, nr = matchRegion(rr)
            if nr then
                usedNative[j] = true
                local rw, rh = rectSize(rr.localUI)
                local nw, nh = rectSize(nr.localUI)
                local dl = nr.localUI.left - rr.localUI.left
                local dt = nr.localUI.top - rr.localUI.top
                local dw = nw - rw
                local dh = nh - rh
                local localMax = math.max(math.abs(dl), math.abs(dt), math.abs(dw), math.abs(dh))
                if localMax > maxAbsDeltaUI then maxAbsDeltaUI = localMax end
                local item = {
                    module = rr.module,
                    referenceRegion = rr.id,
                    nativeRegion = nr.id,
                    resource = rr.resource,
                    referencePixelRange = rr.pixelRange,
                    nativePixelRange = nr.pixelRange,
                    maxDeltaUI = localMax,
                    deltaLeftUI = dl,
                    deltaTopUI = dt,
                    deltaWidthUI = dw,
                    deltaHeightUI = dh,
                }
                if rr.pixelRange and rr.pixelRange.left and nr.pixelRange and nr.pixelRange.left then
                    item.deltaLeftPx = nr.pixelRange.left - rr.pixelRange.left
                    item.deltaTopPx = nr.pixelRange.top - rr.pixelRange.top
                    item.deltaWidthPx = nr.pixelRange.width - rr.pixelRange.width
                    item.deltaHeightPx = nr.pixelRange.height - rr.pixelRange.height
                end
                matched[#matched + 1] = item
            else
                onlyRef[#onlyRef + 1] = rr.id
            end
        end
    end

    for j, nr in ipairs(nativeProf.regions) do
        if not usedNative[j] and nr.role ~= "mask" and nr.role ~= "layout" then
            onlyNative[#onlyNative + 1] = nr.id
        end
    end

    local incomplete = #matched==0 or #onlyRef>0 or #onlyNative>0 or shadow.partial or scene.partial
    local modules
    if shadow.variant.compareModules then
        modules={}
        for key,on in pairs(shadow.variant.compareModules) do
            if on then
                local entry={frame=shadow.sample.modules[key],matched=0,total=0}
                for _,r in ipairs(profile.regions) do
                    if r.module==key and r.role~="mask" and r.role~="layout" then entry.total=entry.total+1 end
                end
                for _,r in ipairs(matched) do if r.module==key then entry.matched=entry.matched+1 end end
                modules[key]=entry
            end
        end
    end
    local result = {
        status = incomplete and "Unvollständig" or "Abgeglichen",
        modules = modules,
        nativeProfileId = nativeProf.profileId,
        nativeFrame = nativeProf.nativeFrame,
        referenceUI = {width = profile.widthUI, height = profile.heightUI},
        nativeUI = {width = nativeProf.widthUI, height = nativeProf.heightUI},
        deltaLeftPx = hasPx and (nativeProf.reference.pixelRange.left - profile.reference.pixelRange.left) or nil,
        deltaTopPx = hasPx and (nativeProf.reference.pixelRange.top - profile.reference.pixelRange.top) or nil,
        omissions = shadow.sample.omissions,
        deltaWidthUI = dwUI,
        deltaHeightUI = dhUI,
        deltaWidthPx = dwPx,
        deltaHeightPx = dhPx,
        nativeFrameDeltaUI = {width = liveNativeW - refNativeW, height = liveNativeH - refNativeH},
        maxAbsDeltaUI = maxAbsDeltaUI,
        matchedCount = #matched,
        referenceRegionCount = totalRef,
        matched = matched[1] and matched or S.array(),
        onlyInReference = onlyRef[1] and onlyRef or S.array(),
        onlyInNative = onlyNative[1] and onlyNative or S.array(),
        overlayPixelRange = hasPx and nativeProf.reference.pixelRange or nil,
    }
    result.summary=summary(result,S.schemaText)
    return result
end
