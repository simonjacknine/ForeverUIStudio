local _, S = ...

local function rectSize(r)
    return r.right - r.left, r.bottom - r.top
end

local function normalizeId(id)
    local tail = tostring(id or ""):match("([^%.]+)$") or tostring(id or "")
    return tail:lower()
end

local function findNativeVariant(item)
    for _, v in ipairs(item.variants) do
        if v.id == "native" then return v end
    end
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
        -- 1. Prefer exact tail ID match.
        for j, nr in ipairs(nativeProf.regions) do
            if not usedNative[j] and nr.role ~= "mask" and nr.role ~= "layout" then
                local nTail = normalizeId(nr.id)
                if nTail == refTail or nTail:find(refTail, 1, true) then
                    return j, nr
                end
            end
        end
        -- 2. Fallback: shared non-generic resource (atlas/font).
        if type(refRegion.resource) == "string" then
            for j, nr in ipairs(nativeProf.regions) do
                if not usedNative[j] and nr.role ~= "mask" and nr.role ~= "layout" and nr.resource == refRegion.resource then
                    return j, nr
                end
            end
        end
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
                    referenceRegion = rr.id,
                    nativeRegion = nr.id,
                    resource = rr.resource,
                    deltaLeftUI = dl,
                    deltaTopUI = dt,
                    deltaWidthUI = dw,
                    deltaHeightUI = dh,
                }
                if rr.pixelRange and rr.pixelRange.left and nr.pixelRange and nr.pixelRange.left then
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

    local summary
    if hasPx then
        summary = ("Soll/Ist: ΔB %+d px, ΔH %+d px · %d/%d Regionen"):format(dwPx, dhPx, #matched, totalRef)
    else
        summary = ("Soll/Ist: ΔB %+.2f, ΔH %+.2f UI · %d/%d Regionen"):format(dwUI, dhUI, #matched, totalRef)
    end

    return {
        status = "Abgeglichen",
        nativeProfileId = nativeProf.profileId,
        nativeFrame = nativeProf.nativeFrame,
        referenceUI = {width = profile.widthUI, height = profile.heightUI},
        nativeUI = {width = nativeProf.widthUI, height = nativeProf.heightUI},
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
        summary = summary,
    }
end
