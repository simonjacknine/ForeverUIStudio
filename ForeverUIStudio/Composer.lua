local _,S=...
local L = S.L
local Stage,G=S.design.Stage,S.geometry

-- Compact history stores authoring data only. It never keeps widgets or native data alive.
function Stage:document()
    local d={type="ForeverUIStudioDesign",schemaVersion=1,designName=self.name,
        gridSnap=self.gridSnap,magnet=self.magnet or false,nodes=S.array()}
    for i,n in ipairs(self.nodes) do
        local src=n.source
        d.nodes[i]={id=n.id,label=n.label,zIndex=i,source={itemId=src.itemId,variantId=src.variantId,
            frameName=src.frameName,subElement=src.subElement,
            modules=src.modules and S.copyActionModules(src.modules)},group=n.group,
            nativeSizeUI={width=n.nativeWidth,height=n.nativeHeight},reserved=n.reserved,
            scale=n.scale,alpha=n.alpha,visible=n.visible,hiddenParts=S.array({unpack(n.hiddenParts)}),
            anchor={point=n.anchor.point,targetNode=n.anchor.targetNode,targetPart=n.anchor.targetPart,
                relativePoint=n.anchor.relativePoint,dx=n.anchor.dx,dy=n.anchor.dy}}
    end
    return d
end

local function push(stack,doc)
    stack[#stack+1]=doc
    if #stack>40 then table.remove(stack,1) end
end

function Stage:checkpoint()
    local snapshot=S.json(self:document())
    if snapshot==self.current then return end
    self.undo=self.undo or {}
    self.redo={}
    if self.current then push(self.undo,self.current) end
    self.current=snapshot
    local db=S.storage.db()
    if #self.nodes>0 and db.autoRecovery~=false then db.draft=snapshot end
end

function Stage:travel(forward)
    local from=forward and self.redo or self.undo
    local to=forward and self.undo or self.redo
    if not from or #from==0 then return false,L("No more steps") end
    local ok,err=pcall(function()
        return self:loadData(S.design.decodeJSON(from[#from]),true)
    end)
    if not ok then return false,err end
    push(to,self.current)
    table.remove(from)
    self.current=S.json(self:document())
    local db=S.storage.db()
    if #self.nodes>0 and db.autoRecovery~=false then db.draft=self.current end
    return true,forward and L("Redone") or L("Undone")
end

function Stage:pick(id,extend)
    if not extend then return self:select(id) end
    local n=self.byId[id]
    if not n then return end
    self.selection=self.selection or {}
    local had=self:isSelected(n)
    local nextId
    for _,other in ipairs(self.nodes) do
        local selected=self:isSelected(other)
        if other==n or (n.group and other.group==n.group) then selected=not had end
        self.selection[other.id]=selected or nil
        if selected then nextId=other.id end
    end
    self.selectedId=had and nextId or (not had and id or nil)
    return self:getSelected()
end

function Stage:groupSelection()
    local nodes={}
    for _,n in ipairs(self.nodes) do if self:isSelected(n) then nodes[#nodes+1]=n end end
    if #nodes<2 then return L("Ctrl + click to select more layers") end
    local group=nodes[1].group
    for _,n in ipairs(nodes) do if n.group~=group then group=nil break end end
    local key
    if not group then key=self:uniqueId(L("Group")) end
    for _,n in ipairs(nodes) do n.group=key end
    self.selection={}
    return key or L("Group dissolved")
end

function Stage:tree()
    local children,rows={},{}
    for i=#self.nodes,1,-1 do
        local n=self.nodes[i]
        local parent=n.anchor.targetNode
        children[parent]=children[parent] or {}
        table.insert(children[parent],n)
    end
    local function collect(parent,depth)
        for _,n in ipairs(children[parent] or {}) do
            local tag=string.rep("  ",depth)..(depth>0 and "↳ " or "")..n.id
            if n.anchor.targetPart then tag=tag.." -> "..n.anchor.targetPart end
            if n.group then tag=tag.." ["..n.group.."]" end
            if not n.visible then tag=tag..L(" (off)") end
            rows[#rows+1]={node=n,label=tag}
            collect(n.id,depth+1)
        end
    end
    collect("canvas",0)
    return rows
end

local function axes(r)
    return {r.left,(r.left+r.right)/2,r.right},{r.top,(r.top+r.bottom)/2,r.bottom}
end

-- Cache the guide set once at drag start. Linked children already follow their parents.
function Stage:dragStart()
    local d={moving={},xs={},ys={}}
    local follows={}
    local function guide(obj)
        local r=G.rect(obj)
        if r then
            local x,y=axes(r)
            for i=1,3 do d.xs[#d.xs+1]=x[i] d.ys[#d.ys+1]=y[i] end
        end
    end
    if self.magnet then
        guide(self.root)
        local r=G.rect(self.canvas)
        local scale=self.canvas:GetEffectiveScale()
        if r then
            for _,g in ipairs(self.guides or {}) do
                if g.axis=="x" then d.xs[#d.xs+1]=(r.left+r.right)/2+g.pos*scale
                else d.ys[#d.ys+1]=(r.top+r.bottom)/2+g.pos*scale end
            end
        end
    end
    for _,n in ipairs(self:topologicalOrder()) do
        local selected=self:isSelected(n)
        local parentMoves=follows[n.anchor.targetNode]
        follows[n.id]=selected or parentMoves
        if selected and not parentMoves then
            local r=G.rect(n.frame)
            if r then
                d.rect=G.union(d.rect,r)
                d.moving[#d.moving+1]={node=n,x=n.anchor.dx,y=n.anchor.dy,scale=n.frame:GetEffectiveScale()}
            end
        elseif self.magnet and n.visible and not follows[n.id] then
            guide(n.frame)
            for _,part in ipairs(n.visibleParts) do guide(part.obj) end
        end
    end
    return d
end

local function nearest(points,guides,shift,tolerance)
    local adjustment=0
    for _,v in ipairs(points) do
        for _,g in ipairs(guides) do
            local delta=g-v-shift
            if math.abs(delta)<tolerance then adjustment=delta tolerance=math.abs(delta) end
        end
    end
    return shift+adjustment
end

function Stage:dragMove(d,dx,dy)
    if not d.rect then return end
    local main=d.moving[1]
    if self.gridSnap>0 then
        local function snap(value,start)
            return (math.floor((start+value/main.scale)/self.gridSnap+.5)*self.gridSnap-start)*main.scale
        end
        dx,dy=snap(dx,main.x),-snap(-dy,main.y)
    end
    if self.magnet then
        local xs,ys=axes(d.rect)
        local tolerance=5*self.root:GetEffectiveScale()
        dx,dy=nearest(xs,d.xs,dx,tolerance),nearest(ys,d.ys,dy,tolerance)
    end
    for _,entry in ipairs(d.moving) do
        entry.node.anchor.dx=entry.x+dx/entry.scale
        entry.node.anchor.dy=entry.y-dy/entry.scale
    end
    self:applyLayout()
end

local function components()
    local db=S.storage.db()
    db.components=db.components or {}
    return db.components
end

function Stage:saveComponent(name)
    local part={nodes=S.array()}
    local origin=G.point(G.rect(self.root),"CENTER")
    for _,spec in ipairs(self:document().nodes) do
        local n=self.byId[spec.id]
        if self:isSelected(n) then
            local parent=self.byId[spec.anchor.targetNode]
            if not parent or not self:isSelected(parent) then
                local c=G.point(G.rect(n.frame),"CENTER")
                local k=n.frame:GetEffectiveScale()
                spec.anchor={point="CENTER",targetNode="canvas",relativePoint="CENTER",
                    dx=(c.x-origin.x)/k,dy=(origin.y-c.y)/k}
            end
            part.nodes[#part.nodes+1]=spec
        end
    end
    if #part.nodes==0 then return L("Select layers first") end
    components()[name]=S.json(part)
    return L("Component saved · ")..name
end

function Stage:componentNames()
    local names={}
    for name in pairs(components()) do names[#names+1]=name end
    table.sort(names)
    return names
end

function Stage:insertComponent(name)
    local d=self:document()
    local part=S.design.decodeJSON(assert(components()[name]))
    local ids,groups={},{}
    for _,n in ipairs(part.nodes) do ids[n.id]=self:uniqueId(n.source.itemId or L("Part")) end
    for _,n in ipairs(part.nodes) do
        n.id=ids[n.id]
        n.zIndex=#d.nodes+1
        if n.group then
            groups[n.group]=groups[n.group] or self:uniqueId(L("Group"))
            n.group=groups[n.group]
        end
        local a=n.anchor
        if ids[a.targetNode] then a.targetNode=ids[a.targetNode]
        else a.dx=a.dx+18/n.scale a.dy=a.dy-18/n.scale end
        d.nodes[#d.nodes+1]=n
    end
    self:loadData(d)
    self:select(part.nodes[1].id)
    for _,n in ipairs(part.nodes) do self.selection[n.id]=true end
    return L("Component inserted · ")..name
end

-- Rebuild out of sight. A module required by a connected anchor cannot disappear.
function Stage:setActionModules(id,flags)
    local node=assert(self.byId[id],L("Missing layer"))
    assert(node.source.modules and not node.source.subElement,L("Select the entire modular bar"))
    local doc=self:document()
    doc.nodes[node.zIndex].source.modules=S.copyActionModules(flags)
    self:loadData(doc)
    self:select(id)
end

local fieldNames={visible=L("Visibility"),alpha=L("Opacity"),scale=L("Scale"),
    group=L("Group"),zIndex=L("Layer order"),anchor=L("Anchor"),hiddenParts=L("Hidden parts")}
function Stage:compareSaved(json)
    local saved=S.design.decodeJSON(json)
    local before,lines={},{}
    for _,n in ipairs(saved.nodes) do before[n.id]=n end
    for _,n in ipairs(self:document().nodes) do
        local old=before[n.id]
        if not old then lines[#lines+1]="+ "..n.id
        else
            local changes={}
            for _,key in ipairs({"visible","alpha","scale","group","zIndex","anchor","hiddenParts"}) do
                local a,b=old[key],n[key]
                if key=="hiddenParts" then a=S.array(a or {}) end
                if S.json(a)~=S.json(b) then changes[#changes+1]=fieldNames[key] end
            end
            for _,key in ipairs({"itemId","variantId","frameName","subElement","modules"}) do
                if S.json(old.source[key])~=S.json(n.source[key]) then changes[#changes+1]=L("Source") break end
            end
            if #changes>0 then lines[#lines+1]=n.id.."  ·  "..table.concat(changes,", ") end
        end
        before[n.id]=nil
    end
    for id in pairs(before) do lines[#lines+1]="– "..id end
    table.sort(lines)
    return #lines>0 and table.concat(lines,"\n") or L("Identical layers and connections")
end
