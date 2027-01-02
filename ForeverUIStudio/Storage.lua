local _, S = ...
local L = S.L
local Store = {}
S.storage = Store

local function ensureDB()
    if type(ForeverUIStudioDB) ~= "table" then
        ForeverUIStudioDB = {}
    end
    local db = ForeverUIStudioDB
    db.schemaVersion = 1
    if type(db.settings) ~= "table" then db.settings = {} end
    if type(db.profiles) ~= "table" then db.profiles = {} end
    if type(db.alphaPairs) ~= "table" then db.alphaPairs = {} end
    if type(db.designs) ~= "table" then db.designs = {} end
    return db
end

local function timestamp()
    if type(date) == "function" then
        local ok, stamp = pcall(date, "!%Y-%m-%dT%H:%M:%SZ")
        if ok and type(stamp) == "string" then return stamp end
    end
    return "unknown"
end

Store.timestamp=timestamp
function Store.db()
    return ensureDB()
end

function Store.loadSettings(defaults)
    local db = ensureDB()
    local saved = db.settings
    local out = {}
    for k, v in pairs(defaults) do
        if saved[k] ~= nil and type(saved[k]) == type(v) then
            out[k] = saved[k]
        else
            out[k] = v
        end
    end
    if db.rememberInputs~=true then out.customFrame=defaults.customFrame end
    if type(saved.itemId)=="string" then
        out.item,out.variant=1,1
        for i,item in ipairs(S.items) do
            if item.id==saved.itemId then
                out.item=i
                local variantId=item.bbfUnit and S.bbf.styleId(saved.variantId) or saved.variantId
                for j,v in ipairs(item.variants) do
                    if v.id==variantId then out.variant=j break end
                end
                break
            end
        end
    elseif not saved.idVersion then
        -- Legacy 0.2.0 stored indexes. Its native view was always the last variant.
        local oldNative={3,3,3,3,7,3}
        if S.items[out.item] and oldNative[out.item]==out.variant then out.variant=#S.items[out.item].variants end
    end
    return out
end

function Store.saveSettings(state)
    local db = ensureDB()
    local s = db.settings
    local item = S.items[state.item]
    local variant = item and item.variants[state.variant]
    s.idVersion = 1
    s.itemId = item and item.id
    s.variantId = variant and variant.id
    s.item = state.item
    s.variant = state.variant
    s.scale = state.scale
    s.measure = state.measure
    s.compare = state.compare
    s.hex = state.hex
    s.customFrame = db.rememberInputs == true and state.customFrame or nil
    s.mode = state.mode or "inspect"
    return s
end

function Store.saveProfile(profile)
    assert(type(profile) == "table" and profile.profileId, L("Cannot save an invalid profile"))
    local db = ensureDB()
    local jsonText = S.json(profile, false)
    local entry = {
        profileId = profile.profileId,
        variant = profile.variant,
        nativeFrame = profile.nativeFrame,
        verification = profile.verification,
        savedAt = timestamp(),
        stale = profile.stale,
        capturedAt = profile.capturedAt,
        client = profile.client,
        widthUI = profile.widthUI,
        heightUI = profile.heightUI,
        json = jsonText,
    }
    db.profiles[profile.profileId] = entry
    db.lastSaved = profile.profileId
    db.lastSavedAt = entry.savedAt
    return entry
end

function Store.recordAlphaPair(profile)
    assert(type(profile) == "table" and profile.profileId, L("Invalid profile for alpha pair"))
    assert(not profile.stale,L("Stale"))
    local db = ensureDB()
    local entry = Store.saveProfile(profile)
    local record = {
        profileId = profile.profileId,
        capturedAt = entry.savedAt,
        backgrounds = {"000000", "FFFFFF"},
        previewScale = profile.previewScale,
        effectiveScale = profile.effectiveScale,
        referencePixelRange = profile.reference and profile.reference.pixelRange or nil,
        json = entry.json,
    }
    db.alphaPairs[profile.profileId] = record
    return record
end

-- A pinned measurement must survive the next ordinary save of the same frame.
function Store.saveSnapshot(profile)
    local profiles=ensureDB().profiles
    local copy={}
    for k,v in pairs(profile) do copy[k]=v end
    local i=1
    repeat
        copy.profileId=profile.profileId..".snapshot"..i
        i=i+1
    until not profiles[copy.profileId]
    copy.sourceProfileId=profile.profileId
    local entry=Store.saveProfile(copy)
    entry.snapshot=true
    return entry
end

function Store.measurement(id)
    local record=ensureDB().profiles[id]
    assert(type(record)=="table" and type(record.json)=="string",L("Invalid measurement profile"))
    local data=S.design.decodeJSON(record.json)
    assert(type(data)=="table" and data.profileId==id,L("Invalid measurement profile"))
    return data
end

function Store.countProfiles()
    local db = ensureDB()
    local n = 0
    for _ in pairs(db.profiles) do n = n + 1 end
    return n
end

function Store.saveDesign(stage)
    assert(type(stage) == "table" and stage.serialize, L("Cannot save an invalid canvas"))
    local db = ensureDB()
    local data = stage:serialize()
    local key = tostring(data.designName or L("Untitled layout")):match("^%s*(.-)%s*$")
    if key == "" then key = L("Untitled layout") end
    data.designName = key
    local entry = {
        designName = key,
        savedAt = timestamp(),
        nodeCount = data.nodeCount,
        connectionCount = data.connectionCount,
        json = S.json(data, false),
        lua = stage:exportLua(),
    }
    db.designs[key] = entry
    db.lastDesign = key
    return entry
end

function Store.listDesigns()
    local db = ensureDB()
    local names = {}
    for k in pairs(db.designs) do names[#names + 1] = k end
    table.sort(names)
    return names
end

function Store.loadDesign(name)
    local db = ensureDB()
    return db.designs[name]
end

function Store.deleteDesign(name)
    local db = ensureDB()
    if db.designs[name] then
        db.designs[name] = nil
        if db.lastDesign == name then db.lastDesign = nil end
        return true
    end
    return false
end

function Store.countDesigns()
    local db = ensureDB()
    local n = 0
    for _ in pairs(db.designs) do n = n + 1 end
    return n
end

function Store.bundleJSON()
    local db = ensureDB()
    local keys = {}
    for id in pairs(db.profiles) do keys[#keys + 1] = id end
    table.sort(keys)
    local parts = {}
    for i, id in ipairs(keys) do
        local entry = db.profiles[id]
        if type(entry) == "table" and type(entry.json) == "string" then
            parts[#parts + 1] = entry.json
        end
    end
    return "[\n" .. table.concat(parts, ",\n") .. "\n]", #parts
end

local exportScenes = setmetatable({}, {__mode="k"})
function Store.exportAll(canvas, scale, buildStatus, target, modules)
    exportScenes[canvas] = exportScenes[canvas] or {}
    local cache = exportScenes[canvas]
    local saved, skipped, profiles = {}, {}, {}
    for _, item in ipairs(S.items) do
        if item.catalog then break end -- Catalog includes lazy-loaded Blizzard panels, not curated export profiles.
        for _, v in ipairs(item.variants) do
            local key = item.id .. "." .. v.id
            local temp = cache[key]
            local ok, err = pcall(function()
                for _, template in ipairs(item.templates) do
                    assert(C_XMLUtil.GetTemplateInfo(template), L("Missing template: ") .. template)
                end
                local rebuild = not temp or v.isNative or v.id == "modular"
                temp = temp or S.newScene(canvas, item, v)
                -- A hidden native frame may become available on the next export.
                if v.isNative or v.id == "modular" then cache[key] = temp end
                if v.id=="modular" then temp.modules=S.copyActionModules(modules) end
                temp.root:SetScale(scale or 1)
                temp.root:Show()
                if rebuild then (v.capture or item.build)(temp, v) end
                if v.id=="modular" then
                    assert(#temp.parts>0,temp.sample.xpHiddenReason or L("No active modules"))
                end
                cache[key] = temp
                temp.buildStatus = buildStatus
                if temp.onScale then temp:onScale() end
                temp:center()
                local prof = S.profile(temp, canvas, target)
                temp.root:Hide()
                Store.saveProfile(prof)
                saved[#saved + 1] = prof.profileId
                profiles[#profiles + 1] = prof
            end)
            if temp then temp.root:Hide() end
            if not ok then
                skipped[#skipped + 1] = {profileId = key, reason = tostring(err)}
            end
        end
    end
    local jsonParts = {}
    for i, p in ipairs(profiles) do
        jsonParts[i] = S.json(p, false)
    end
    return {
        saved = saved,
        skipped = skipped,
        json = "[\n" .. table.concat(jsonParts, ",\n") .. "\n]",
    }
end
