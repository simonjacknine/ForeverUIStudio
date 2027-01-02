local _, S = ...
local L = S.L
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
    local item = S.catalogItem and S.catalogItem(itemId)
    if not item then
        for i=1,(S.catalogStart or #S.items+1)-1 do
            if S.items[i].id==itemId then item=S.items[i] break end
        end
    end
    if item then
        if not variantId then return item,item.variants[1] end
        if item.bbfUnit then variantId=S.bbf.styleId(variantId) end
        for _,v in ipairs(item.variants) do
            if v.id==variantId then return item,v end
        end
    end
    return nil, nil
end

local function partMasksFor(scene, partId)
    local keep = {[partId] = true}
    if not scene or not scene.parts then return keep end
    for _, part in ipairs(scene.parts) do
        if part.role == "mask" and part.maskOwner == partId then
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
    return string.format("%q", tostring(s):gsub("[\r\n]", " "))
end

local Stage = {}
Design.Stage = Stage
Stage.__index = Stage

function Design.new(canvas)
    local root = CreateFrame("Frame", nil, canvas)
    root:SetAllPoints(canvas)
    root:Hide()
    return setmetatable({
        canvas = canvas,
        root = root,
        name = L("My HUD layout"),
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
        local used = self.byId[candidate]
        if not used then
            for _, n in ipairs(self.nodes) do
                if n.group == candidate then used = true break end
            end
        end
        if not used then return candidate end
    end
end

function Stage:listSubElements(itemId, variantId, modules)
    local item, v = findItemAndVariant(itemId, variantId)
    if not item or not v then return {} end
    self.samples = self.samples or {}
    local key = item.id .. "." .. v.id
    local temp = self.samples[key] or S.newScene(self.root, item, v)
    temp.modules = modules
    local cached = self.samples[key] and not v.isNative and v.id ~= "modular"
    temp.root:Show()
    local ok,err = cached,nil
    if not cached then ok,err=pcall(v.capture or item.build, temp, v) end
    if ok or v.isNative or v.id == "modular" then self.samples[key] = temp end
    local list = {}
    if ok then
        for _, part in ipairs(temp.parts) do
            if part.role ~= "mask" and part.role ~= "layout" then
                list[#list + 1] = {id = part.id, role = part.role, resource = part.resource}
            end
        end
    end
    temp.root:Hide()
    return list,err or S.displayText(temp.sample.xpHiddenReason)
end

function Stage:buildNodeVisual(node)
    local item, v
    if node.source.kind == "custom" then
        local targetObj = node.source.frameObj
        item, v = S.customItem(node.source.frameName, targetObj)
    else
        item, v = findItemAndVariant(node.source.itemId, node.source.variantId)
    end
    assert(item and v, L("Source not found: ") .. tostring(node.source.itemId or node.source.frameName))

    for _, template in ipairs(item.templates or {}) do
        assert(C_XMLUtil.GetTemplateInfo(template), L("Missing template: ") .. template)
    end

    local key = item.id .. "." .. v.id
    self.pool = self.pool or {}
    local bucket = self.pool[key] or {}
    self.pool[key] = bucket
    local scene = table.remove(bucket)
    local holder = scene and scene.root:GetParent() or CreateFrame("Frame", nil, self.root)
    node.frame, node.poolKey = holder, key
    holder:SetParent(self.root)
    holder:SetScale(1)
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", self.root, "CENTER", 0, 0)
    holder:SetSize(64, 64)
    holder:Show()
    local build = not scene or v.isNative or v.id == "modular"
    scene = scene or S.newScene(holder, item, v)
    scene.item, scene.variant, scene.modules = item, v, node.source.modules
    scene.root:Show()
    -- Live capture clears its mutable regions before retrying. Keep even a failed
    -- native scene in the pool so repeated attempts do not leak new WoW frames.
    if v.isNative or v.id == "modular" then node.scene = scene end
    if build then (v.capture or item.build)(scene, v) end
    node.scene = scene
    assert(#scene.parts>0,S.displayText(scene.sample.xpHiddenReason) or L("Select at least one visible module"))

    local hiddenSet = {}
    for _, hid in ipairs(node.hiddenParts or {}) do hiddenSet[hid] = true end

    for id in pairs(hiddenSet) do assert(scene.nodes[id], L("Unknown region: ") .. id) end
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
        assert(found, L("Part not found: ") .. tostring(node.source.subElement))
    else
        for _, part in ipairs(scene.parts) do
            if hiddenSet[part.id] or (part.maskOwner and hiddenSet[part.maskOwner]) then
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
    -- Keep the original anchor box when a child is detached, also after loading.
    for _, part in ipairs(node.source.subElement and visibleParts or scene.parts) do
        local r = part.role ~= "mask" and part.role ~= "layout" and G.rect(part.obj)
        if r then ref = G.union(ref, r) end
    end
    local rootRect = assert(G.rect(scene.root), L("Missing root geometry"))
    ref = ref or rootRect
    local s = scene.root:GetEffectiveScale()
    -- Anchors and exports use the unpadded rectangle, even for narrow dividers.
    local w, h = (ref.right - ref.left) / s, (ref.bottom - ref.top) / s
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
        assert(st ~= 1, L("Cyclic connection not allowed (") .. node.id .. ")")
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

function Stage:applyLayout(ordered)
    ordered = ordered or self:topologicalOrder()
    local baseLevel = self.root:GetFrameLevel() + 2
    for idx, node in ipairs(self.nodes) do
        node.zIndex = idx
    end
    for _, node in ipairs(ordered) do
        local f = node.frame
        if f then
            f:SetScale(node.scale or 1)
            if node.scene.onScale then node.scene:onScale() end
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

function Stage:release(node)
    if not node.frame then return end
    node.frame:Hide()
    node.frame:ClearAllPoints()
    if node.scene and node.poolKey then
        local bucket = self.pool[node.poolKey]
        bucket[#bucket + 1] = node.scene
    end
    node.frame = nil
end

-- History contains only authoring data. If a deleted live source disappears
-- before Undo, keep its ID, size and links until the user can load it again.
local function missingVisual(self, node, size)
    local key = "history-placeholder"
    self.pool[key] = self.pool[key] or {}
    local scene = table.remove(self.pool[key])
    if not scene then
        local holder = CreateFrame("Frame", nil, self.root)
        scene = S.newScene(holder)
        scene.root:ClearAllPoints()
        scene.root:SetAllPoints(holder)
        scene.caption = scene.root:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        scene.caption:SetAllPoints()
    end
    local holder = scene.root:GetParent()
    holder:SetParent(self.root)
    node.nativeWidth, node.nativeHeight = size.width, size.height
    holder:SetSize(size.width, size.height)
    local notice = L("Source not found: ") .. node.label
    scene.caption:SetText(notice)
    scene.partial = true
    scene.sample.omissions = {{region=node.id,reason=notice}}
    node.frame, node.scene, node.poolKey = holder, scene, key
    node.partMap, node.visibleParts, node.placeholder = {}, {}, true
end

local function appendNode(self, opts, history)
    assert(type(opts) == "table", L("Invalid layer options"))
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
            local baseLabel = item and item.label or tostring(opts.itemId)
            label = opts.subElement and (baseLabel .. " · " .. opts.subElement) or baseLabel
        end
    end
    local node = {
        id = id,
        label = label,
        group = opts.group,
        reserved = opts.reserved or nil,
        source = {
            kind = opts.frameName and "custom" or "catalog",
            itemId = opts.itemId,
            variantId = opts.variantId,
            modules = opts.variantId=="modular" and S.copyActionModules(opts.modules) or nil,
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

    local previous = history and history.byId[id]
    if previous and not previous.placeholder and not previous.source.frameObj
        and S.json(previous.source) == S.json(node.source)
        and S.json(previous.hiddenParts) == S.json(node.hiddenParts) then
        -- Transfer the visual only after the entire graph passes validation.
        node.borrowed = previous
        node.partMap = previous.partMap
    else
        local ok, err = pcall(self.buildNodeVisual, self, node)
        if not ok then
            self:release(node)
            if not history or not opts.nativeSizeUI then error(err, 0) end
            missingVisual(self, node, opts.nativeSizeUI)
        end
    end
    self.nodes[#self.nodes + 1] = node
    self.byId[id] = node
    return node
end

function Stage:addNode(opts)
    local node = appendNode(self, opts)
    self.selectedId, self.selection = node.id, {}
    self:applyLayout()
    return node
end

function Stage:getSelected()
    return self.selectedId and self.byId[self.selectedId] or nil
end

function Stage:select(id)
    self.selection = {}
    if id and self.byId[id] then
        self.selectedId = id
    else
        self.selectedId = nil
    end
    return self:getSelected()
end

function Stage:connect(nodeId, point, targetNodeId, targetPart, relativePoint, dx, dy)
    local node = self.byId[nodeId]
    if not node then return false, L("Element not found") end
    targetNodeId = targetNodeId or "canvas"
    if targetNodeId ~= "canvas" then
        if not self.byId[targetNodeId] then return false, L("Target element not found") end
        if self:wouldCreateCycle(nodeId, targetNodeId) then
            return false, L("Cyclic connection not allowed (") .. nodeId .. " -> " .. targetNodeId .. ")"
        end
        if targetPart and targetPart ~= "" then
            local target = self.byId[targetNodeId]
            if not (target.partMap and target.partMap[targetPart]) then
                return false, L("Target part not found: ") .. tostring(targetPart)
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
    if not node or not node.frame then return false, L("Element not found") end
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
    if not G.number(dx) or not G.number(dy) then return false end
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
    if not source then return nil, L("Source element not found") end
    if source.source.subElement then
        return nil, L("Element is already a single part")
    end
    local part = source.partMap and source.partMap[partId]
    if not part then return nil, L("Part not found: ") .. tostring(partId) end

    -- Measure relative position of part to source frame so the detached sub-element stays aligned or offsets cleanly.
    local partRect = G.rect(part.obj)
    local srcRect = G.rect(source.frame)
    local dx, dy = 16, 0
    if partRect and srcRect then
        local s = source.frame:GetEffectiveScale()
        dx = (partRect.left - srcRect.left) / s
        dy = (srcRect.top - partRect.top) / s
    end

    local created = self:addNode({
        itemId = source.source.itemId,
        variantId = source.source.variantId,
        modules = source.source.modules,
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
    if hideInSource ~= false then
        source.hiddenParts = source.hiddenParts or {}
        local exists = false
        for _, h in ipairs(source.hiddenParts) do if h == partId then exists = true break end end
        if not exists then source.hiddenParts[#source.hiddenParts + 1] = partId end
        if part.obj and part.obj.Hide then part.obj:Hide() end
        source.partMap[partId] = nil
        for i, v in ipairs(source.visibleParts) do
            if v.id == partId then table.remove(source.visibleParts, i) break end
        end
        for _, other in ipairs(self.nodes) do
            local a = other.anchor
            if a.targetNode == source.id and a.targetPart == partId then
                a.targetNode, a.targetPart = created.id, nil
            end
        end
        self:applyLayout()
    end
    return created
end

function Stage:duplicate(nodeId)
    local src = self.byId[nodeId]
    if not src then return nil, L("Element not found") end
    return self:addNode({
        itemId = src.source.itemId,
        variantId = src.source.variantId,
        modules = src.source.modules,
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
    self:release(removed)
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
        self:release(n)
    end
    self.nodes = {}
    self.selection = {}
    self.byId = {}
    self.selectedId = nil
end

function Stage:hitTest(rx, ry, wholeOnly)
    local hits = {}
    for i = #self.nodes, 1, -1 do
        local node = self.nodes[i]
        if node.visible ~= false and node.frame and (not wholeOnly or not node.source.subElement) then
            local r = G.rect(node.frame)
            if r then
                local minSize = 8 * node.frame:GetEffectiveScale()
                local px = math.max(0, minSize - (r.right - r.left)) / 2
                local py = math.max(0, minSize - (r.bottom - r.top)) / 2
                if rx >= r.left-px and rx < r.right+px and ry >= r.top-py and ry < r.bottom+py then
                    hits[#hits + 1] = node.id
                end
            end
        end
    end
    return hits
end

function Stage:isSelected(node)
    local primary = self:getSelected()
    return primary and (node == primary or (primary.group and node.group == primary.group)
        or (self.selection and self.selection[node.id])) or false
end

function Stage:overlayData()
    local view = G.rect(self.canvas)
    local _, _, factor = G.screen()
    if not view or not factor then return nil end
    if self.canvas.simulation then factor=self.canvas.simulation.height/768 end
    factor=factor/self.canvas:GetScale()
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
                local px = G.mapPixels(r, view, factor)
                out.nodes[#out.nodes + 1] = {
                    id = node.id,
                    label = node.label,
                    selected = self:isSelected(node),
                    isSubElement = node.source.subElement ~= nil,
                    pixelRange = G.cover(px),
                    previewPx = px,
                    anchorPoint = node.anchor.point,
                }
                if node.anchor and node.anchor.targetNode and node.anchor.targetNode ~= "canvas" then
                    local relObj = self:resolveAnchorTarget(node.anchor)
                    local tr = G.rect(relObj)
                    if tr then
                        local tpx = G.mapPixels(tr, view, factor)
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
    local simulation=self.canvas.simulation
    local baseFactor = simulation and simulation.height/768 or factor
    if baseFactor then factor=baseFactor/self.canvas:GetScale() end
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
            local rawPx = (factor and view) and G.mapPixels(r, view, factor) or nil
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
            group = node.group,
            reserved = node.reserved,
            zIndex = node.zIndex or idx,
            source = {
                kind = node.source.kind,
                itemId = node.source.itemId,
                variantId = node.source.variantId,
                modules = node.source.modules,
                frameName = node.source.frameName,
                subElement = node.source.subElement,
            },
            scale = node.scale or 1,
            alpha = node.alpha or 1,
            visible = node.visible ~= false,
            partial = node.scene.partial or false,
            omissions = node.scene.sample.omissions and copyTable(node.scene.sample.omissions) or S.array(),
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
        designName = self.name or L("Untitled layout"),
        simulation = simulation and {width=simulation.width,height=simulation.height,mode=simulation.label} or nil,
        client = {version = version, build = build, interface = interface},
        screenResolution = (G.number(sw) and G.number(sh)) and {width = sw, height = sh} or S.unavailable("Pixelkalibrierung"),
        baseUnitToPixels = baseFactor or S.unavailable("Pixelkalibrierung"),
        gridSnap = self.gridSnap,
        magnet = self.magnet or false,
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
        L("-- Forever UI Studio · Design export (") .. tostring(data.designName):gsub("[%c]", " ") .. ")",
        L("-- Sorted so parents are positioned before their linked children."),
        "local function ApplyForeverUIDesign(root, resolver)",
        L("    -- resolver(nodeSpec) must return the target frame or part for each entry."),
        "    local frames = {}",
    }
    local list = type(data.nodes) == "table" and data.nodes or {}
    for _, n in ipairs(list) do
        local srcDesc = n.source.subElement
            and (tostring(n.source.itemId or n.source.frameName) .. "." .. tostring(n.source.subElement))
            or tostring(n.source.itemId or n.source.frameName)
        local hidden = {}
        for i, id in ipairs(n.hiddenParts) do hidden[i] = luaQuote(id) end
        local modules = {}
        if n.source.modules then
            for _,m in ipairs(S.actionModules) do
                modules[#modules+1] = m.id.." = "..tostring(n.source.modules[m.id])
            end
        end
        local flags = #modules>0 and (", modules = {"..table.concat(modules,", ").."}") or ""
        lines[#lines + 1] = ("    frames[%s] = resolver({ id = %s, source = %s, variant = %s, subElement = %s, zIndex = %d, hiddenParts = {%s}%s })"):format(
            luaQuote(n.id),
            luaQuote(n.id),
            luaQuote(srcDesc),
            luaQuote(n.source.variantId or ""),
            n.source.subElement and luaQuote(n.source.subElement) or "nil", n.zIndex, table.concat(hidden, ", "), flags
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
        lines[#lines + 1] = ("        if %s.SetFrameLevel then %s:SetFrameLevel(root:GetFrameLevel() + %d) end"):format(fvar, fvar, 2+n.zIndex*4)
        for _, id in ipairs(n.hiddenParts) do
            lines[#lines + 1] = ("        do local part = resolver({ id = %s, subElement = %s, parentFrame = %s }) if part then part:Hide() end end"):format(luaQuote(n.id),luaQuote(id),fvar)
        end
        lines[#lines + 1] = ("        %s:SetScale(%.15g)"):format(fvar, n.scale or 1)
        lines[#lines + 1] = ("        %s:SetAlpha(%.15g)"):format(fvar, n.alpha or 1)
        if not n.visible then
            lines[#lines + 1] = ("        %s:Hide()"):format(fvar)
        else
            lines[#lines + 1] = ("        %s:Show()"):format(fvar)
        end
        lines[#lines + 1] = ("        %s:ClearAllPoints()"):format(fvar)
        lines[#lines + 1] = ("        %s:SetPoint(%s, %s or root, %s, %.15g, %.15g)"):format(
            fvar, luaQuote(a.point), targetExpr, luaQuote(a.relativePoint), a.dx or 0, a.dy or 0
        )
        lines[#lines + 1] = "    end"
    end
    lines[#lines + 1] = "    return frames"
    lines[#lines + 1] = "end"
    lines[#lines + 1] = "return ApplyForeverUIDesign"
    return table.concat(lines, "\n")
end

local function assemble(self, data, history)
    self.name = data.designName or L("Imported layout")
    self.gridSnap = data.gridSnap or 0
    self.magnet = data.magnet == true
    local layerOrder = {}
    local historySizes = history and {}
    for index, spec in ipairs(data.nodes) do
        local z = tonumber(spec.zIndex)
        layerOrder[#layerOrder + 1] = {spec = spec, index = index, z = G.number(z) and z or index}
        if history then historySizes[spec.id] = spec.nativeSizeUI end
    end
    table.sort(layerOrder, function(a, b)
        if a.z == b.z then return a.index < b.index end
        return a.z < b.z
    end)
    for _, item in ipairs(layerOrder) do
        local spec = item.spec
        local src = spec.source or {}
        appendNode(self, {
            nativeSizeUI = spec.nativeSizeUI,
            id = spec.id,
            label = spec.label,
            group = spec.group,
            reserved = spec.reserved==true,
            itemId = src.itemId,
            variantId = src.variantId,
            modules = src.modules,
            frameName = src.frameName,
            subElement = src.subElement,
            scale = spec.scale or 1,
            alpha = spec.alpha or 1,
            visible = spec.visible ~= false,
            hiddenParts = spec.hiddenParts,
            anchor = spec.anchor,
        }, history)
    end
    -- All forward references now exist. Check targets, then detect cycles in
    -- one graph traversal instead of relaying out every prefix of the document.
    for _, node in ipairs(self.nodes) do
        local a = node.anchor
        if a.targetNode == "canvas" or a.targetPart == "" then a.targetPart = nil end
        if a.targetNode ~= "canvas" then
            local parent = assert(self.byId[a.targetNode], L("Target element not found"))
            if a.targetPart and not parent.partMap[a.targetPart] and not parent.placeholder then
                -- A live panel can return with different regions. Preserve the
                -- missing anchor for history, but reject it in an external import.
                local size = history and historySizes[parent.id]
                if not size then error(L("Target part not found: ") .. a.targetPart, 0) end
                parent.borrowed = nil
                self:release(parent)
                missingVisual(self, parent, size)
            end
        end
    end
    local ordered = self:topologicalOrder()
    self.selectedId = self.nodes[1] and self.nodes[1].id or nil
    if history then
        for _, node in ipairs(self.nodes) do
            local old = node.borrowed
            if old then
                node.frame, node.scene, node.poolKey = old.frame, old.scene, old.poolKey
                node.visibleParts = old.visibleParts
                node.nativeWidth, node.nativeHeight = old.nativeWidth, old.nativeHeight
                node.frame:ClearAllPoints()
                node.frame:SetParent(self.root)
            end
        end
    end
    self:applyLayout(ordered)
    return ordered
end

local function optionalString(value)
    return value == nil or type(value) == "string"
end

local function isObject(value)
    return type(value) == "table" and getmetatable(value) == nil
end

local function validateDocument(data)
    assert(type(data) == "table" and type(data.nodes) == "table", L("Invalid design data"))
    assert(data.schemaVersion == nil or data.schemaVersion == 1, L("Unknown layout version"))
    assert(data.nodeCount == nil or data.nodeCount == #data.nodes, L("Incomplete layer list"))
    assert(optionalString(data.designName) and (data.magnet == nil or type(data.magnet) == "boolean"), L("Invalid design data"))
    assert(data.gridSnap == nil or G.number(data.gridSnap) and data.gridSnap >= 0, L("Invalid grid"))
    local ids = {}
    local count = 0
    for i, n in pairs(data.nodes) do
        assert(G.number(i) and i >= 1 and i % 1 == 0 and i <= #data.nodes and type(n) == "table", L("Invalid layer"))
        count = count + 1
        assert(type(n.id) == "string" and n.id == sanitizeId(n.id) and n.id ~= "canvas" and not ids[n.id], L("Invalid or duplicate ID"))
        ids[n.id] = true
        assert(optionalString(n.group), L("Invalid group"))
        assert(optionalString(n.label), L("Invalid layer name"))
        assert(n.zIndex == nil or G.number(n.zIndex) and n.zIndex % 1 == 0 and n.zIndex > 0, L("Invalid layer"))
        assert(n.visible == nil or type(n.visible) == "boolean", L("Invalid visibility"))
        assert(n.hiddenParts == nil or type(n.hiddenParts) == "table", L("Invalid regions"))
        local hidden = {}
        for index,id in pairs(n.hiddenParts or {}) do
            assert(type(index)=="number" and index>=1 and index<=#n.hiddenParts and index%1==0
                and type(id)=="string" and id~="native" and not hidden[id],L("Invalid region"))
            hidden[id]=true
        end
        assert(n.anchor == nil or isObject(n.anchor), L("Invalid anchor"))
        local a = n.anchor or {}
        assert((a.point == nil or G.points[a.point]) and (a.relativePoint == nil or G.points[a.relativePoint])
            and optionalString(a.targetNode) and optionalString(a.targetPart), L("Invalid anchor"))
        assert((a.dx == nil or G.number(a.dx)) and (a.dy == nil or G.number(a.dy)), L("Invalid offset"))
        assert((n.scale == nil or G.number(n.scale) and n.scale >= .25 and n.scale <= 3)
            and (n.alpha == nil or G.number(n.alpha) and n.alpha >= 0 and n.alpha <= 1), L("Invalid scale or opacity"))
        local src = n.source
        assert(type(src) == "table" and optionalString(src.itemId) and optionalString(src.frameName)
            and (src.itemId or src.frameName) and optionalString(src.variantId)
            and optionalString(src.subElement), L("Missing source"))
        assert(src.kind == nil or src.kind == (src.frameName and "custom" or "catalog"), L("Invalid frame"))
        assert(src.modules == nil or src.variantId == "modular" and isObject(src.modules), L("Invalid action bar modules"))
    end
    assert(count == #data.nodes, L("Incomplete layer list"))
end

-- Ordinary imports build off screen. Only internal history can borrow existing
-- visuals or recover an unavailable layer from its recorded dimensions.
function Stage:loadData(data, fromHistory)
    validateDocument(data)
    self.pool = self.pool or {}
    local temp = self.spare or Design.new(self.canvas)
    temp.pool, temp.nextSeq = self.pool, self.nextSeq
    local ok, ordered = pcall(assemble, temp, data, fromHistory and self)
    -- Assign ownership only once the layout succeeds. If the client rejects a
    -- frame operation, restore the borrowed holders before recycling the rest.
    local moved = false
    if fromHistory then
        for _, node in ipairs(temp.nodes) do
            if node.borrowed and node.frame then
                if ok then
                    node.borrowed.frame = nil
                else
                    node.frame:ClearAllPoints()
                    node.frame:SetParent(self.root)
                    node.frame = nil
                    moved = true
                end
                node.borrowed = nil
            end
        end
    end
    if not ok then
        temp:clear()
        self.spare = temp
        if moved then self:applyLayout() end
        error(ordered, 0)
    end
    local visible = self.root:IsShown()
    self:clear()
    self.root:Hide()
    self.root, temp.root = temp.root, self.root
    self.nodes, self.byId, self.selectedId = temp.nodes, temp.byId, temp.selectedId
    self.name, self.gridSnap, self.nextSeq, self.magnet = temp.name, temp.gridSnap, temp.nextSeq, temp.magnet
    temp.nodes, temp.byId, temp.selectedId = {}, {}, nil
    self.spare = temp
    self.root:SetShown(visible)
    return #ordered
end

-- Minimal Lua-5.1 JSON decoder so users can import shared ForeverUIStudioDesign JSON directly in-game.
local function decodeJSON(str, rejectNull)
    assert(type(str) == "string", L("Expected JSON text"))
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
                    assert(code and hex:match("^%x%x%x%x$"), L("Invalid \\u escape"))
                    pos = pos + 4
                    if code >= 0xD800 and code <= 0xDBFF then
                        assert(str:sub(pos+1,pos+2) == "\\u", L("Incomplete Unicode pair"))
                        local lo = tonumber(str:sub(pos+3,pos+6),16)
                        assert(lo and lo >= 0xDC00 and lo <= 0xDFFF, L("Invalid Unicode pair"))
                        code, pos = 65536 + (code-0xD800)*1024 + lo-0xDC00, pos+6
                    end
                    assert(code < 0xD800 or code > 0xDFFF, L("Invalid Unicode character"))
                    local function cont(n) return 128 + math.floor(n) % 64 end
                    if code < 128 then out[#out+1] = string.char(code)
                    elseif code < 2048 then out[#out+1] = string.char(192+math.floor(code/64),cont(code))
                    elseif code < 65536 then out[#out+1] = string.char(224+math.floor(code/4096),cont(code/64),cont(code))
                    else out[#out+1] = string.char(240+math.floor(code/262144),cont(code/4096),cont(code/64),cont(code)) end
                else
                    error(L("Unknown escape sequence: \\") .. tostring(esc))
                end
                pos = pos + 1
            else
                assert(c:byte() >= 32, L("Invalid Unicode character"))
                out[#out + 1] = c
                pos = pos + 1
            end
        end
        error(L("Unterminated JSON string"))
    end
    local function parseNumber()
        local start = pos
        local function digits()
            local last = str:match("^%d+()", pos)
            assert(last, L("Invalid JSON number at position ") .. pos)
            pos = last
        end
        if str:sub(pos,pos) == "-" then pos = pos + 1 end
        if str:sub(pos,pos) == "0" then pos = pos + 1 else digits() end
        if str:sub(pos,pos) == "." then pos = pos + 1 digits() end
        if str:find("^[eE]",pos) then
            pos = pos + 1
            if str:find("^[+-]",pos) then pos = pos + 1 end
            digits()
        end
        local value = tonumber(str:sub(start,pos-1))
        assert(G.number(value), L("Invalid JSON number at position ") .. start)
        return value
    end
    local function parseArray()
        pos = pos + 1
        local arr = S.array()
        skipWS()
        if str:sub(pos, pos) == "]" then pos = pos + 1 return arr end
        while true do
            skipWS()
            local value = parseValue()
            assert(value ~= nil, L("Empty JSON array entry"))
            arr[#arr + 1] = value
            skipWS()
            local c = str:sub(pos, pos)
            if c == "]" then pos = pos + 1 return arr end
            assert(c == ",", L("Expected ',' or ']' in JSON array"))
            pos = pos + 1
        end
    end
    local function parseObject()
        pos = pos + 1
        local obj, keys = {}, {}
        skipWS()
        if str:sub(pos, pos) == "}" then pos = pos + 1 return obj end
        while true do
            skipWS()
            assert(str:sub(pos, pos) == '"', L("Expected a string key in JSON object"))
            local key = parseString()
            assert(not keys[key], L("Duplicate JSON key: ") .. key)
            keys[key] = true
            skipWS()
            assert(str:sub(pos, pos) == ":", L("Expected ':' in JSON object"))
            pos = pos + 1
            skipWS()
            obj[key] = parseValue()
            skipWS()
            local c = str:sub(pos, pos)
            if c == "}" then pos = pos + 1 return obj end
            assert(c == ",", L("Expected ',' or '}' in JSON object"))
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
        elseif str:sub(pos, pos + 3) == "null" then
            assert(not rejectNull, L("Invalid design data"))
            pos = pos + 4
            return nil
        else return parseNumber() end
    end
    local res = parseValue()
    skipWS()
    assert(pos > len, L("Unexpected characters after JSON"))
    return res
end

Design.decodeJSON = decodeJSON

function Stage:importJSON(text)
    local parsed = decodeJSON(text, true)
    assert(type(parsed) == "table" and parsed.type == "ForeverUIStudioDesign", L("Invalid ForeverUIStudioDesign JSON"))
    local arrayType = getmetatable(S.array())
    assert(type(parsed.nodes)=="table" and getmetatable(parsed.nodes)==arrayType, L("Missing layer list"))
    for _, node in ipairs(parsed.nodes) do
        assert(isObject(node), L("Invalid layer"))
        assert(node.hiddenParts == nil or getmetatable(node.hiddenParts) == arrayType, L("Invalid regions"))
    end
    return self:loadData(parsed)
end
