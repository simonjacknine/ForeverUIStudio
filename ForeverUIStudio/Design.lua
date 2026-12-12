local _, S = ...
local G = S.geometry

local Design = {}
S.design = Design

local function copyTable(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = copyTable(v) end
    return out
end

local function findItemAndVariant(itemId, variantId)
    for _, item in ipairs(S.items) do
        if item.id == itemId then
            for _, v in ipairs(item.variants) do
                if v.id == variantId then return item, v end
            end
            return item, item.variants[1]
        end
    end
    return nil, nil
end

local function partMasksFor(scene, partId)
    local keep = {[partId] = true}
    if not scene or not scene.parts then return keep end
    for _, part in ipairs(scene.parts) do
        if part.role == "mask" and part.anchor and part.anchor.relative == partId then
            keep[part.id] = true
        end
    end
    return keep
end

local function sanitizeId(raw, fallback)
    local s = tostring(raw or ""):gsub("[^%w_%-]", "_")
    if s == "" then s = fallback or "node" end
    return s
end

local function luaQuote(s)
    return '"' .. tostring(s):gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
end

local Stage = {}
Stage.__index = Stage

function Design.new(canvas)
    local root = CreateFrame("Frame", nil, canvas)
    root:SetAllPoints(canvas)
    root:Hide()
    return setmetatable({
        canvas = canvas,
        root = root,
        name = "Mein HUD-Layout",
        nodes = {},        -- ordered array of node descriptors + live frames
        byId = {},         -- id -> node
        selectedId = nil,
        gridSnap = 0,      -- 0 (off), 4, 8, 16
        showLinks = true,
        nextSeq = 1,
    }, Stage)
end

function Stage:uniqueId(base)
    local prefix = sanitizeId(base, "node")
    while true do
        local candidate = prefix .. "_" .. self.nextSeq
        self.nextSeq = self.nextSeq + 1
        if not self.byId[candidate] then return candidate end
    end
end

function Stage:listSubElements(itemId, variantId)
    local item, v = findItemAndVariant(itemId, variantId)
    if not item or not v then return {} end
    local temp = S.newScene(self.root, item, v)
    temp.root:Show()
    local ok = pcall(v.capture or item.build, temp, v)
    local list = {}
    if ok then
        for _, part in ipairs(temp.parts) do
            if part.role ~= "mask" and part.role ~= "layout" then
                list[#list + 1] = {id = part.id, role = part.role, resource = part.resource}
            end
        end
    end
    temp.root:Hide()
    return list
end

function Stage:buildNodeVisual(node)
    local item, v
    if node.source.kind == "custom" then
        local targetObj = node.source.frameObj
        item, v = S.customItem(node.source.frameName, targetObj)
    else
        item, v = findItemAndVariant(node.source.itemId, node.source.variantId)
    end
    assert(item and v, "Quelle nicht gefunden: " .. tostring(node.source.itemId or node.source.frameName))

    for _, template in ipairs(item.templates or {}) do
        assert(C_XMLUtil.GetTemplateInfo(template), "Vorlage fehlt: " .. template)
    end

    local holder = CreateFrame("Frame", nil, self.root)
    holder:SetPoint("CENTER", self.root, "CENTER", 0, 0)
    holder:SetSize(64, 64)

    local scene = S.newScene(holder, item, v)
    scene.root:Show()
    local ok, err = pcall(v.capture or item.build, scene, v)
    if not ok then
        holder:Hide()
        error(err)
    end

    local hiddenSet = {}
    for _, hid in ipairs(node.hiddenParts or {}) do hiddenSet[hid] = true end

    local visibleParts = {}
    if node.source.subElement then
        local keep = partMasksFor(scene, node.source.subElement)
        local found = false
        local ancestors = {}
        local function keepParents(obj)
            local parent = obj and obj.GetParent and obj:GetParent()
            while parent and parent ~= scene.root and not ancestors[parent] do
                ancestors[parent] = true
                parent = parent:GetParent()
            end
        end
        for _, part in ipairs(scene.parts) do
            if keep[part.id] then keepParents(part.obj) end
        end
        for _, part in ipairs(scene.parts) do
            if keep[part.id] then
                if part.id == node.source.subElement then found = true end
                if part.obj and part.obj.Show then part.obj:Show() end
                if part.role ~= "mask" and part.role ~= "layout" then
                    visibleParts[#visibleParts + 1] = part
                end
            elseif ancestors[part.obj] then
                part.obj:Show()
            else
                if part.obj and part.obj.Hide then part.obj:Hide() end
            end
        end
        assert(found, "Sub-Element nicht gefunden: " .. tostring(node.source.subElement))
    else
        for _, part in ipairs(scene.parts) do
            if hiddenSet[part.id] then
                if part.obj and part.obj.Hide then part.obj:Hide() end
            else
                if part.obj and part.obj.Show then part.obj:Show() end
                if part.role ~= "mask" and part.role ~= "layout" then
                    visibleParts[#visibleParts + 1] = part
                end
            end
        end
    end

    -- Compute tight bounding box of the visible parts inside scene.root and align holder tightly to it.
    local ref
    for _, part in ipairs(visibleParts) do
        local r = G.rect(part.obj)
        if r then ref = G.union(ref, r) end
    end
    local rootRect = assert(G.rect(scene.root), "Wurzel-Geometrie fehlt")
    ref = ref or rootRect
    local s = scene.root:GetEffectiveScale()
    local w = math.max(8, (ref.right - ref.left) / s)
    local h = math.max(8, (ref.bottom - ref.top) / s)
    holder:SetSize(w, h)

    local dx = (rootRect.left - ref.left) / s
    local dy = (ref.top - rootRect.top) / s
    scene.root:ClearAllPoints()
    scene.root:SetPoint("TOPLEFT", holder, "TOPLEFT", dx, dy)

    node.frame = holder
    node.scene = scene
    node.visibleParts = visibleParts
    node.nativeWidth = w
    node.nativeHeight = h
    node.partMap = {}
    for _, part in ipairs(visibleParts) do
        node.partMap[part.id] = part
    end
    return node
end

function Stage:wouldCreateCycle(nodeId, targetNodeId)
    if not targetNodeId or targetNodeId == "canvas" then return false end
    if targetNodeId == nodeId then return true end
    local visited = {[nodeId] = true}
    local cur = targetNodeId
    while cur and cur ~= "canvas" do
        if visited[cur] then return true end
        visited[cur] = true
        local n = self.byId[cur]
        cur = n and n.anchor and n.anchor.targetNode or nil
    end
    return false
end

function Stage:topologicalOrder()
    local ordered, state = {}, {}
    local function visit(node)
        local st = state[node.id]
        if st == 2 then return end
        if st == 1 then return end
        state[node.id] = 1
        local targetId = node.anchor and node.anchor.targetNode
        if targetId and targetId ~= "canvas" and self.byId[targetId] then
            visit(self.byId[targetId])
        end
        state[node.id] = 2
        ordered[#ordered + 1] = node
    end
    for _, node in ipairs(self.nodes) do visit(node) end
    return ordered
end

function Stage:resolveAnchorTarget(anchor)
    if not anchor or not anchor.targetNode or anchor.targetNode == "canvas" then
        return self.root, "canvas", nil
    end
    local targetNode = self.byId[anchor.targetNode]
    if not targetNode or not targetNode.frame then
        return self.root, "canvas", nil
    end
    if anchor.targetPart and anchor.targetPart ~= "" and targetNode.partMap and targetNode.partMap[anchor.targetPart] then
        local part = targetNode.partMap[anchor.targetPart]
        if part and part.obj then
            return part.obj, targetNode.id, anchor.targetPart
        end
    end
    return targetNode.frame, targetNode.id, nil
end

function Stage:applyLayout()
    local ordered = self:topologicalOrder()
    local baseLevel = self.root:GetFrameLevel() + 2
    for idx, node in ipairs(self.nodes) do
        node.zIndex = idx
    end
    for _, node in ipairs(ordered) do
        local f = node.frame
        if f then
            f:SetScale(node.scale or 1)
            f:SetAlpha(node.alpha or 1)
            f:SetFrameLevel(baseLevel + (node.zIndex or 1) * 4)
            if node.visible == false then
                f:Hide()
            else
                f:Show()
            end
            local relObj = self:resolveAnchorTarget(node.anchor)
            local pt = (node.anchor and node.anchor.point) or "CENTER"
            local relPt = (node.anchor and node.anchor.relativePoint) or "CENTER"
            local dx = (node.anchor and node.anchor.dx) or 0
            local dy = (node.anchor and node.anchor.dy) or 0
            f:ClearAllPoints()
            f:SetPoint(pt, relObj, relPt, dx, dy)
        end
    end
end

function Stage:addNode(opts)
    assert(type(opts) == "table", "Ungültige Baustein-Optionen")
    local baseName = opts.id or opts.label
        or (opts.subElement and ((opts.itemId or "frame") .. "_" .. opts.subElement))
        or opts.itemId or opts.frameName or "element"
    local id = (opts.id and not self.byId[opts.id]) and sanitizeId(opts.id) or self:uniqueId(baseName)
    local label = opts.label
    if not label then
        if opts.frameName then
            label = opts.subElement and (opts.frameName .. " · " .. opts.subElement) or opts.frameName
        else
            local item = findItemAndVariant(opts.itemId, opts.variantId)
            local baseLabel = item and item.name or tostring(opts.itemId)
            label = opts.subElement and (baseLabel .. " · " .. opts.subElement) or baseLabel
        end
    end
    local node = {
        id = id,
        label = label,
        source = {
            kind = opts.frameName and "custom" or "catalog",
            itemId = opts.itemId,
            variantId = opts.variantId,
            frameName = opts.frameName,
            frameObj = opts.frameObj,
            subElement = opts.subElement,
        },
        anchor = {
            point = (opts.anchor and opts.anchor.point) or "CENTER",
            targetNode = (opts.anchor and opts.anchor.targetNode) or "canvas",
            targetPart = (opts.anchor and opts.anchor.targetPart) or nil,
            relativePoint = (opts.anchor and opts.anchor.relativePoint) or "CENTER",
            dx = (opts.anchor and opts.anchor.dx) or 0,
            dy = (opts.anchor and opts.anchor.dy) or 0,
        },
        scale = opts.scale or 1,
        alpha = opts.alpha or 1,
        visible = opts.visible ~= false,
        hiddenParts = copyTable(opts.hiddenParts or {}),
    }

    self:buildNodeVisual(node)
    self.nodes[#self.nodes + 1] = node
    self.byId[id] = node
    self.selectedId = id
    self:applyLayout()
    return node
end

function Stage:getSelected()
    return self.selectedId and self.byId[self.selectedId] or nil
end

function Stage:select(id)
    if id and self.byId[id] then
        self.selectedId = id
    else
        self.selectedId = nil
    end
    return self:getSelected()
end

function Stage:connect(nodeId, point, targetNodeId, targetPart, relativePoint, dx, dy)
    local node = self.byId[nodeId]
    if not node then return false, "Element nicht gefunden" end
    targetNodeId = targetNodeId or "canvas"
    if targetNodeId ~= "canvas" then
        if not self.byId[targetNodeId] then return false, "Zielelement nicht gefunden" end
        if self:wouldCreateCycle(nodeId, targetNodeId) then
            return false, "Zyklische Verbindung nicht erlaubt (" .. nodeId .. " -> " .. targetNodeId .. ")"
        end
        if targetPart and targetPart ~= "" then
            local target = self.byId[targetNodeId]
            if not (target.partMap and target.partMap[targetPart]) then
                return false, "Ziel-Sub-Element nicht gefunden: " .. tostring(targetPart)
            end
        else
            targetPart = nil
        end
    else
        targetPart = nil
    end

    node.anchor = {
        point = point or node.anchor.point or "CENTER",
        targetNode = targetNodeId,
        targetPart = targetPart,
        relativePoint = relativePoint or node.anchor.relativePoint or "CENTER",
        dx = tonumber(dx) or 0,
        dy = tonumber(dy) or 0,
    }
    self:applyLayout()
    return true
end

function Stage:unlinkToCanvas(nodeId)
    local node = self.byId[nodeId]
    if not node or not node.frame then return false, "Element nicht gefunden" end
    local r = G.rect(node.frame)
    local rootR = G.rect(self.root)
    local dx, dy = 0, 0
    if r and rootR then
        local s = node.frame:GetEffectiveScale()
        local cx = (r.left + r.right) / 2
        local cy = (r.top + r.bottom) / 2
        local rcx = (rootR.left + rootR.right) / 2
        local rcy = (rootR.top + rootR.bottom) / 2
        dx = math.floor(((cx - rcx) / s) * 10 + 0.5) / 10
        dy = math.floor(((rcy - cy) / s) * 10 + 0.5) / 10
    end
    return self:connect(nodeId, "CENTER", "canvas", nil, "CENTER", dx, dy)
end

function Stage:setOffset(nodeId, dx, dy, snap)
    local node = self.byId[nodeId]
    if not node then return false end
    local step = snap and self.gridSnap or 0
    if step and step > 0 then
        dx = math.floor(dx / step + 0.5) * step
        dy = math.floor(dy / step + 0.5) * step
    else
        dx = math.floor(dx * 10 + 0.5) / 10
        dy = math.floor(dy * 10 + 0.5) / 10
    end
    node.anchor.dx = dx
    node.anchor.dy = dy
    self:applyLayout()
    return true
end

function Stage:nudge(nodeId, ddx, ddy)
    local node = self.byId[nodeId]
    if not node then return false end
    return self:setOffset(nodeId, (node.anchor.dx or 0) + ddx, (node.anchor.dy or 0) + ddy, false)
end

function Stage:setScale(nodeId, scale)
    local node = self.byId[nodeId]
    if not node then return false end
    scale = math.max(0.25, math.min(3, tonumber(scale) or 1))
    node.scale = scale
    self:applyLayout()
    return true
end

function Stage:setAlpha(nodeId, alpha)
    local node = self.byId[nodeId]
    if not node then return false end
    alpha = math.max(0.1, math.min(1, tonumber(alpha) or 1))
    node.alpha = alpha
    self:applyLayout()
    return true
end

function Stage:toggleVisible(nodeId)
    local node = self.byId[nodeId]
    if not node then return false end
    node.visible = not (node.visible ~= false)
    self:applyLayout()
    return node.visible
end

function Stage:moveOrder(nodeId, delta)
    local idx
    for i, n in ipairs(self.nodes) do
        if n.id == nodeId then idx = i break end
    end
    if not idx then return false end
    local targetIdx = math.max(1, math.min(#self.nodes, idx + delta))
    if targetIdx == idx then return false end
    local node = table.remove(self.nodes, idx)
    table.insert(self.nodes, targetIdx, node)
    self:applyLayout()
    return true
end

function Stage:extractSubElement(nodeId, partId, hideInSource)
    local source = self.byId[nodeId]
    if not source then return nil, "Quell-Element nicht gefunden" end
    if source.source.subElement then
        return nil, "Element ist bereits ein einzelnes Sub-Element"
    end
    local part = source.partMap and source.partMap[partId]
    if not part then return nil, "Sub-Element nicht gefunden: " .. tostring(partId) end

    -- Measure relative position of part to source frame so the detached sub-element stays aligned or offsets cleanly.
    local partRect = G.rect(part.obj)
    local srcRect = G.rect(source.frame)
    local dx, dy = 16, 0
    if partRect and srcRect then
        local s = source.frame:GetEffectiveScale()
        dx = math.floor(((partRect.left - srcRect.left) / s) * 10 + 0.5) / 10
        dy = math.floor(((srcRect.top - partRect.top) / s) * 10 + 0.5) / 10
    end

    if hideInSource ~= false then
        source.hiddenParts = source.hiddenParts or {}
        local exists = false
        for _, h in ipairs(source.hiddenParts) do if h == partId then exists = true break end end
        if not exists then source.hiddenParts[#source.hiddenParts + 1] = partId end
        if part.obj and part.obj.Hide then part.obj:Hide() end
    end

    local created = self:addNode({
        itemId = source.source.itemId,
        variantId = source.source.variantId,
        frameName = source.source.frameName,
        frameObj = source.source.frameObj,
        subElement = partId,
        scale = source.scale,
        alpha = source.alpha,
        anchor = {
            point = "TOPLEFT",
            targetNode = source.id,
            targetPart = nil,
            relativePoint = "TOPLEFT",
            dx = dx,
            dy = dy,
        },
    })
    return created
end

function Stage:duplicate(nodeId)
    local src = self.byId[nodeId]
    if not src then return nil, "Element nicht gefunden" end
    return self:addNode({
        itemId = src.source.itemId,
        variantId = src.source.variantId,
        frameName = src.source.frameName,
        frameObj = src.source.frameObj,
        subElement = src.source.subElement,
        scale = src.scale,
        alpha = src.alpha,
        hiddenParts = src.hiddenParts,
        anchor = {
            point = src.anchor.point,
            targetNode = src.anchor.targetNode,
            targetPart = src.anchor.targetPart,
            relativePoint = src.anchor.relativePoint,
            dx = (src.anchor.dx or 0) + 18,
            dy = (src.anchor.dy or 0) - 18,
        },
    })
end

function Stage:remove(nodeId)
    local idx
    for i, n in ipairs(self.nodes) do
        if n.id == nodeId then idx = i break end
    end
    if not idx then return false end
    local removed = self.nodes[idx]
    -- Re-anchor any children referencing the removed node to canvas so nothing breaks.
    for _, other in ipairs(self.nodes) do
        if other.id ~= nodeId and other.anchor and other.anchor.targetNode == nodeId then
            self:unlinkToCanvas(other.id)
        end
    end
    if removed.frame then removed.frame:Hide() end
    table.remove(self.nodes, idx)
    self.byId[nodeId] = nil
    if self.selectedId == nodeId then
        self.selectedId = self.nodes[#self.nodes] and self.nodes[#self.nodes].id or nil
    end
    self:applyLayout()
    return true
end

function Stage:clear()
    for _, n in ipairs(self.nodes) do
        if n.frame then n.frame:Hide() end
    end
    self.nodes = {}
    self.byId = {}
    self.selectedId = nil
end

function Stage:hitTest(rx, ry, wholeOnly)
    local hits = {}
    for i = #self.nodes, 1, -1 do
        local node = self.nodes[i]
        if node.visible ~= false and node.frame and (not wholeOnly or not node.source.subElement) then
            local r = G.rect(node.frame)
            if r and rx >= r.left and rx <= r.right and ry >= r.top and ry <= r.bottom then
                hits[#hits + 1] = node.id
            end
        end
    end
    return hits
end

function Stage:overlayData()
    local view = G.rect(self.canvas)
    local _, _, factor = G.screen()
    if not view or not factor then return nil end
    local out = {
        baseUnitToPixels = factor,
        selectedId = self.selectedId,
        showLinks = self.showLinks,
        gridSnap = self.gridSnap,
        nodes = {},
        links = {},
    }
    for _, node in ipairs(self.nodes) do
        if node.visible ~= false and node.frame then
            local r = G.rect(node.frame)
            if r then
                local px = G.map(r, view, factor, factor)
                out.nodes[#out.nodes + 1] = {
                    id = node.id,
                    label = node.label,
                    selected = (node.id == self.selectedId),
                    isSubElement = node.source.subElement ~= nil,
                    pixelRange = G.cover(px),
                    previewPx = px,
                    anchorPoint = node.anchor.point,
                }
                if node.anchor and node.anchor.targetNode and node.anchor.targetNode ~= "canvas" then
                    local relObj = self:resolveAnchorTarget(node.anchor)
                    local tr = G.rect(relObj)
                    if tr then
                        local tpx = G.map(tr, view, factor, factor)
                        local fromP = G.point(px, node.anchor.point or "CENTER")
                        local toP = G.point(tpx, node.anchor.relativePoint or "CENTER")
                        out.links[#out.links + 1] = {
                            fromId = node.id,
                            toId = node.anchor.targetNode,
                            toPart = node.anchor.targetPart,
                            fromPoint = node.anchor.point,
                            toPoint = node.anchor.relativePoint,
                            dx = node.anchor.dx or 0,
                            dy = node.anchor.dy or 0,
                            fromPx = fromP,
                            toPx = toP,
                            highlighted = (node.id == self.selectedId or node.anchor.targetNode == self.selectedId),
                        }
                    end
                end
            end
        end
    end
    return out
end

function Stage:serialize()
    local view = G.rect(self.canvas)
    local sw, sh, factor = G.screen()
    local version, build, _, interface = GetBuildInfo()
    local ordered = self:topologicalOrder()

    local compositeRef
    local nodeRects = {}
    for _, node in ipairs(ordered) do
        if node.visible ~= false and node.frame then
            local r = G.rect(node.frame)
            if r then
                nodeRects[node.id] = r
                compositeRef = G.union(compositeRef, r)
            end
        end
    end
    local rootScale = self.root:GetEffectiveScale()
    local compW = compositeRef and ((compositeRef.right - compositeRef.left) / rootScale) or 0
    local compH = compositeRef and ((compositeRef.bottom - compositeRef.top) / rootScale) or 0

    local exportedNodes = {}
    local exportedConnections = {}
    for idx, node in ipairs(ordered) do
        local r = nodeRects[node.id]
        local geom
        if r and compositeRef and compW > 0 and compH > 0 then
            local rawPx = (factor and view) and G.map(r, view, factor, factor) or nil
            geom = {
                localUI = G.map(r, compositeRef, 1 / rootScale, 1 / rootScale),
                normalized = G.map(r, compositeRef, 1 / (compositeRef.right - compositeRef.left), 1 / (compositeRef.bottom - compositeRef.top)),
                previewPx = rawPx or S.unavailable("Pixelkalibrierung"),
                pixelRange = rawPx and G.cover(rawPx) or S.unavailable("Pixelkalibrierung"),
            }
        end
        local subIds = {}
        for _, part in ipairs(node.visibleParts or {}) do
            subIds[#subIds + 1] = part.id
        end
        exportedNodes[idx] = {
            id = node.id,
            label = node.label,
            zIndex = node.zIndex or idx,
            source = {
                kind = node.source.kind,
                itemId = node.source.itemId,
                variantId = node.source.variantId,
                frameName = node.source.frameName,
                subElement = node.source.subElement,
            },
            scale = node.scale or 1,
            alpha = node.alpha or 1,
            visible = node.visible ~= false,
            nativeSizeUI = {width = node.nativeWidth or 0, height = node.nativeHeight or 0},
            hiddenParts = node.hiddenParts and node.hiddenParts[1] and copyTable(node.hiddenParts) or S.array(),
            availableSubElements = subIds[1] and subIds or S.array(),
            anchor = {
                point = node.anchor.point,
                targetNode = node.anchor.targetNode,
                targetPart = node.anchor.targetPart,
                relativePoint = node.anchor.relativePoint,
                dx = node.anchor.dx or 0,
                dy = node.anchor.dy or 0,
            },
            geometry = geom or S.unavailable("Ausgeblendet"),
        }
        if node.anchor.targetNode and node.anchor.targetNode ~= "canvas" then
            exportedConnections[#exportedConnections + 1] = {
                fromNode = node.id,
                fromPoint = node.anchor.point,
                toNode = node.anchor.targetNode,
                toSubElement = node.anchor.targetPart,
                toPoint = node.anchor.relativePoint,
                dx = node.anchor.dx or 0,
                dy = node.anchor.dy or 0,
            }
        end
    end

    return {
        schemaVersion = 1,
        type = "ForeverUIStudioDesign",
        designName = self.name or "Unbenanntes Layout",
        client = {version = version, build = build, interface = interface},
        screenResolution = (G.number(sw) and G.number(sh)) and {width = sw, height = sh} or S.unavailable("Pixelkalibrierung"),
        baseUnitToPixels = factor or S.unavailable("Pixelkalibrierung"),
        gridSnap = self.gridSnap,
        compositeBoundsUI = {width = compW, height = compH},
        nodeCount = #exportedNodes,
        connectionCount = #exportedConnections,
        nodes = exportedNodes[1] and exportedNodes or S.array(),
        connections = exportedConnections[1] and exportedConnections or S.array(),
    }
end

function Stage:exportJSON(multiline)
    return S.json(self:serialize(), multiline)
end

function Stage:exportLua()
    local data = self:serialize()
    local lines = {
        "-- Forever UI Studio · Design-Modus Export (" .. tostring(data.designName) .. ")",
        "-- Topologisch sortiert: Eltern-Elemente werden immer vor verknüpften Kindern positioniert.",
        "local function ApplyForeverUIDesign(root, resolver)",
        "    -- resolver(nodeSpec) muss den Ziel-Frame bzw. das Sub-Element für jeden Eintrag zurückgeben.",
        "    local frames = {}",
    }
    local list = type(data.nodes) == "table" and data.nodes or {}
    for _, n in ipairs(list) do
        local srcDesc = n.source.subElement
            and (tostring(n.source.itemId or n.source.frameName) .. "." .. tostring(n.source.subElement))
            or tostring(n.source.itemId or n.source.frameName)
        lines[#lines + 1] = ("    frames[%s] = resolver({ id = %s, source = %s, variant = %s, subElement = %s })"):format(
            luaQuote(n.id),
            luaQuote(n.id),
            luaQuote(srcDesc),
            luaQuote(n.source.variantId or ""),
            n.source.subElement and luaQuote(n.source.subElement) or "nil"
        )
    end
    lines[#lines + 1] = ""
    for _, n in ipairs(list) do
        local fvar = ("frames[%s]"):format(luaQuote(n.id))
        local a = n.anchor
        local targetExpr
        if a.targetNode == "canvas" then
            targetExpr = "root"
        elseif a.targetPart then
            targetExpr = ("resolver({ id = %s, subElement = %s, parentFrame = frames[%s] })"):format(
                luaQuote(a.targetNode), luaQuote(a.targetPart), luaQuote(a.targetNode)
            )
        else
            targetExpr = ("frames[%s]"):format(luaQuote(a.targetNode))
        end
        lines[#lines + 1] = ("    if %s then"):format(fvar)
        lines[#lines + 1] = ("        %s:SetScale(%.3g)"):format(fvar, n.scale or 1)
        lines[#lines + 1] = ("        %s:SetAlpha(%.3g)"):format(fvar, n.alpha or 1)
        if not n.visible then
            lines[#lines + 1] = ("        %s:Hide()"):format(fvar)
        else
            lines[#lines + 1] = ("        %s:Show()"):format(fvar)
        end
        lines[#lines + 1] = ("        %s:ClearAllPoints()"):format(fvar)
        lines[#lines + 1] = ("        %s:SetPoint(%s, %s or root, %s, %.2f, %.2f)"):format(
            fvar, luaQuote(a.point), targetExpr, luaQuote(a.relativePoint), a.dx or 0, a.dy or 0
        )
        lines[#lines + 1] = "    end"
    end
    lines[#lines + 1] = "    return frames"
    lines[#lines + 1] = "end"
    return table.concat(lines, "\n")
end

function Stage:loadData(data)
    assert(type(data) == "table" and type(data.nodes) == "table", "Ungültige Design-Daten")
    self:clear()
    self.name = tostring(data.designName or "Geladenes Layout")
    self.gridSnap = tonumber(data.gridSnap) or 0
    local pendingAnchors = {}
    local layerOrder = {}
    for index, spec in ipairs(data.nodes) do
        local z = tonumber(spec.zIndex)
        layerOrder[#layerOrder + 1] = {spec = spec, index = index, z = G.number(z) and z or index}
    end
    table.sort(layerOrder, function(a, b)
        if a.z == b.z then return a.index < b.index end
        return a.z < b.z
    end)
    for _, item in ipairs(layerOrder) do
        local spec = item.spec
        local src = spec.source or {}
        local node = self:addNode({
            id = spec.id,
            label = spec.label,
            itemId = src.itemId,
            variantId = src.variantId,
            frameName = src.frameName,
            subElement = src.subElement,
            scale = spec.scale or 1,
            alpha = spec.alpha or 1,
            visible = spec.visible ~= false,
            hiddenParts = spec.hiddenParts,
            anchor = {point = "CENTER", targetNode = "canvas", relativePoint = "CENTER", dx = 0, dy = 0},
        })
        if spec.anchor then
            pendingAnchors[#pendingAnchors + 1] = {id = node.id, anchor = spec.anchor}
        end
    end
    for _, item in ipairs(pendingAnchors) do
        local a = item.anchor
        self:connect(item.id, a.point, a.targetNode, a.targetPart, a.relativePoint, a.dx, a.dy)
    end
    self.selectedId = self.nodes[1] and self.nodes[1].id or nil
    self:applyLayout()
    return #self.nodes
end

-- Minimal Lua-5.1 JSON decoder so users can import shared ForeverUIStudioDesign JSON directly in-game.
local function decodeJSON(str)
    assert(type(str) == "string", "JSON-Text erwartet")
    local pos, len = 1, #str
    local function skipWS()
        while pos <= len do
            local c = str:sub(pos, pos)
            if c == " " or c == "\t" or c == "\n" or c == "\r" then pos = pos + 1 else break end
        end
    end
    local parseValue
    local function parseString()
        pos = pos + 1 -- skip opening quote
        local out = {}
        while pos <= len do
            local c = str:sub(pos, pos)
            if c == '"' then
                pos = pos + 1
                return table.concat(out)
            elseif c == "\\" then
                pos = pos + 1
                local esc = str:sub(pos, pos)
                if esc == '"' or esc == "\\" or esc == "/" then out[#out + 1] = esc
                elseif esc == "n" then out[#out + 1] = "\n"
                elseif esc == "r" then out[#out + 1] = "\r"
                elseif esc == "t" then out[#out + 1] = "\t"
                elseif esc == "b" then out[#out + 1] = "\b"
                elseif esc == "f" then out[#out + 1] = "\f"
                elseif esc == "u" then
                    local hex = str:sub(pos + 1, pos + 4)
                    local code = tonumber(hex, 16)
                    assert(code, "Ungültige \\u-Sequenz")
                    out[#out + 1] = code < 128 and string.char(code) or "?"
                    pos = pos + 4
                else
                    error("Unbekannte Escape-Sequenz: \\" .. tostring(esc))
                end
                pos = pos + 1
            else
                out[#out + 1] = c
                pos = pos + 1
            end
        end
        error("Nicht abgeschlossener JSON-String")
    end
    local function parseNumber()
        local numStr = str:match("^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
        assert(numStr and tonumber(numStr), "Ungültige JSON-Zahl an Position " .. pos)
        pos = pos + #numStr
        return tonumber(numStr)
    end
    local function parseArray()
        pos = pos + 1
        local arr = {}
        skipWS()
        if str:sub(pos, pos) == "]" then pos = pos + 1 return arr end
        while true do
            skipWS()
            arr[#arr + 1] = parseValue()
            skipWS()
            local c = str:sub(pos, pos)
            if c == "]" then pos = pos + 1 return arr end
            assert(c == ",", "Erwartet ',' oder ']' in JSON-Array")
            pos = pos + 1
        end
    end
    local function parseObject()
        pos = pos + 1
        local obj = {}
        skipWS()
        if str:sub(pos, pos) == "}" then pos = pos + 1 return obj end
        while true do
            skipWS()
            assert(str:sub(pos, pos) == '"', "Erwartet Schlüssel-String in JSON-Objekt")
            local key = parseString()
            skipWS()
            assert(str:sub(pos, pos) == ":", "Erwartet ':' in JSON-Objekt")
            pos = pos + 1
            skipWS()
            obj[key] = parseValue()
            skipWS()
            local c = str:sub(pos, pos)
            if c == "}" then pos = pos + 1 return obj end
            assert(c == ",", "Erwartet ',' oder '}' in JSON-Objekt")
            pos = pos + 1
        end
    end
    parseValue = function()
        skipWS()
        local c = str:sub(pos, pos)
        if c == '"' then return parseString()
        elseif c == "{" then return parseObject()
        elseif c == "[" then return parseArray()
        elseif str:sub(pos, pos + 3) == "true" then pos = pos + 4 return true
        elseif str:sub(pos, pos + 4) == "false" then pos = pos + 5 return false
        elseif str:sub(pos, pos + 3) == "null" then pos = pos + 4 return nil
        else return parseNumber() end
    end
    local res = parseValue()
    skipWS()
    assert(pos > len, "Unerwartete Zeichen nach JSON-Ende")
    return res
end

Design.decodeJSON = decodeJSON

function Stage:importJSON(text)
    local parsed = decodeJSON(text)
    assert(type(parsed) == "table" and parsed.type == "ForeverUIStudioDesign", "Kein gültiges ForeverUIStudioDesign-JSON")
    return self:loadData(parsed)
end
