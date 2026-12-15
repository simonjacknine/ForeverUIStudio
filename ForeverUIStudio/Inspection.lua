local _,S=...
local L,G=S.L,S.geometry
local I={}
S.inspection=I

-- Use a single status palette for the catalog, live preview and frame tree.
I.colors={
    ready={.19,.87,.68}, partial={1,.72,.23}, blocked={1,.39,.33},
    pending={.54,.72,.94}, muted={.51,.60,.68},
    unchecked={.65,.70,.78}, stale={1,.53,.2},
}
I.filters={
    {label=L("Any availability")}, {key="ready",label=L("Available")},
    {key="partial",label=L("Incomplete")}, {key="blocked",label=L("Blocked")},
    {key="pending",label=L("Needs action")},
    {key="unchecked",label=L("Unchecked")},{key="stale",label=L("Stale")},
}
local labels={ready=L("Available"),partial=L("Incomplete"),blocked=L("Blocked"),stale=L("Stale"),unchecked=L("Unchecked"),
    pending=L("Needs action"),muted=L("Hidden")}
function I.badge(status)
    local c=I.colors[status]
    return ("|cff%02x%02x%02x%s|r"):format(c[1]*255,c[2]*255,c[3]*255,labels[status])
end
function I.sceneStatus(scene)
    if not scene then return "pending" end
    if scene.stale then return "stale" end
    if scene.partial or scene.sample.hidden or scene.sample.geometrySource then return "partial" end
    return "ready"
end
function I.status(item,failed,unavailable)
    if not item.catalog then
        return "preview",unavailable or L("Unverified"),unavailable and "blocked" or "unchecked"
    end
    local action,status=S.catalogAction(item,failed)
    local key="unchecked"
    if action=="blocked" then key="blocked"
    elseif action~="preview" or item.captureFailed then key="pending"
    elseif status==L("Ready") then key="ready"
    elseif status==L("Incomplete") or status==L("Layout only") then key="partial" end
    return action,status,key
end

-- Filtering the complete client catalog can involve thousands of object
-- lookups. Only explicit filters do this, and a new query cancels the scan.
function I.scan(indices,key,status,current,done)
    local result,pos={},1
    local function step()
        if not current() then return end
        local start=debugprofilestop and debugprofilestop()
        for j=1,192 do
            local index=indices[pos]
            if not index then done(result) return end
            if status(index)==key then result[#result+1]=index end
            pos=pos+1
            if start and j%8==0 and debugprofilestop()-start>2 then break end
        end
        C_Timer.After(0,step)
    end
    step()
end

-- A tree contains no Blizzard objects. The native walk includes intermediate
-- containers, hidden descendants and unreadable branches. Fixed examples use
-- Studio's own parent objects, mask ownership and action bar modules.
function I.tree(scene,profile)
    local tree={byId={},roots={},byIndex={},native=scene.hierarchy~=nil}
    local ordered={}
    local function add(id,parent,kind,anchors,status,bounds)
        local node={id=id,parent=parent,kind=kind,anchors=anchors,status=status,box=bounds,children={}}
        ordered[#ordered+1]=node
        tree.byId[id]=node
        return node
    end
    local origin=profile.nativeFrameBounds.previewPx
    local function project(r)
        if not r or not origin.left then return end
        local k=profile.effectiveScale*profile.baseUnitToPixels
        return {left=origin.left+r.left*k,right=origin.left+r.right*k,
            top=origin.top+r.top*k,bottom=origin.top+r.bottom*k}
    end
    for _,v in ipairs(scene.hierarchy or {}) do
        add(v.id,v.parent,v.kind,v.anchors,v.blocked and "blocked" or not v.shown and "muted" or "ready",project(v.boundsUI))
    end
    local owners={}
    if not tree.native then
        add("native",nil,scene.item.label,nil,"ready",origin)
        for _,p in ipairs(scene.parts) do owners[p.obj]=p.id end
    end
    for i,area in ipairs(profile.regions) do
        local node=tree.byId[area.id]
        local part=scene.parts[i]
        if not node then
            local parent=part.maskOwner or owners[part.obj:GetParent()]
            if not parent and area.module then
                parent="module."..area.module
                if not tree.byId[parent] then add(parent,"native",L("Module"),nil,"ready") end
            end
            node=add(area.id,parent or "native",area.role,area.nativeAnchors or area.frameAnchors,"ready")
        end
        node.index=i
        node.box=area.previewPx
        tree.byIndex[i]=node
    end
    for _,v in ipairs(scene.sample.omissions or {}) do
        local n=tree.byId[v.region]
        if n and n.status~="blocked" then n.status="partial" end
    end
    for _,node in ipairs(ordered) do
        local parent=tree.byId[node.parent]
        if not parent and node.status~="blocked" then node.status=I.sceneStatus(scene) end
        local group=parent and parent.children or tree.roots
        group[#group+1]=node
    end
    return tree
end

function I.flatten(tree,collapsed,query)
    local rows={}
    local matches
    if query and query~="" then
        query=query:lower()
        matches={}
        for id,node in pairs(tree.byId) do
            if id:lower():find(query,1,true) or (node.kind or ""):lower():find(query,1,true) then
                local cur=node
                while cur and not matches[cur.id] do
                    matches[cur.id]=true
                    cur=tree.byId[cur.parent]
                end
            end
        end
    end
    local function visit(branch,depth)
        for _,node in ipairs(branch) do
            if not matches or matches[node.id] then
                rows[#rows+1]={node=node,depth=depth}
                if matches or not collapsed[node.id] then visit(node.children,depth+1) end
            end
        end
    end
    visit(tree.roots,0)
    return rows
end

function I.anchorText(tree,node)
    local title=tree.native and L("Blizzard anchors") or L("Studio anchors")
    local lines={title.."  ·  "..I.badge(node.status),node.id.."  ·  "..(node.kind or L("Protected"))}
    if not node.anchors or not node.anchors[1] then
        lines[#lines+1]=node.status=="blocked" and L("Protected") or S.displayText(node.anchors and node.anchors.reason) or L("No readable anchors")
    end
    for _,a in ipairs(node.anchors or {}) do
        local target=a.relativeId or (type(a.relative)=="string" and a.relative)
        lines[#lines+1]=("%s -> %s · %s  (%+.2f, %+.2f UI)"):format(
            a.point,target or L("Unnamed target"),a.relativePoint or a.point,a.dxUI or 0,a.dyUI or 0)
    end
    return table.concat(lines,"\n")
end

-- Compare measured, half-open pixel bounds. Matching uses stable region IDs,
-- never a guessed atlas match. Missing pixels are distinct from a zero delta.
local function indexProfile(profile)
    assert(type(profile)=="table" and type(profile.regions)=="table" and type(profile.reference)=="table",
        L("Invalid measurement profile"))
    local byId,order={},{}
    local function put(id,part)
        assert(type(id)=="string" and not byId[id],L("Invalid measurement profile"))
        local r=part.pixelRange
        if type(r)=="table" and r.left~=nil then
            assert(G.number(r.left) and G.number(r.right) and G.number(r.top) and G.number(r.bottom)
                and r.right>=r.left and r.bottom>=r.top,L("Invalid measurement profile"))
        else r=nil end
        byId[id]={rect=r,resource=part.resource,role=part.role}
        order[#order+1]=id
    end
    put("",profile.reference)
    for _,part in ipairs(profile.regions) do put(part.id,part) end
    return byId,order
end

function I.diff(a,b,tolerance)
    assert(G.number(tolerance) and tolerance>=0,L("Invalid tolerance"))
    local first,order=indexProfile(a)
    local second,others=indexProfile(b)
    for _,id in ipairs(others) do if not first[id] then order[#order+1]=id end end
    local out={rows={},same=0,changed=0,added=0,removed=0,unknown=0,tolerance=tolerance}
    for _,id in ipairs(order) do
        local l,r=first[id],second[id]
        local row={id=id,a=l and l.rect,b=r and r.rect}
        if not l then row.status="added"
        elseif not r then row.status="removed"
        elseif not row.a or not row.b then row.status="unknown"
        else
            local x,y=row.a,row.b
            row.dx,row.dy=y.left-x.left,y.top-x.top
            row.dw,row.dh=y.right-x.right-row.dx,y.bottom-x.bottom-row.dy
            row.delta=math.max(math.abs(row.dx),math.abs(row.dy),math.abs(row.dw),math.abs(row.dh))
            row.asset=l.resource~=r.resource or l.role~=r.role
            row.status=(row.asset or row.delta>tolerance) and "changed" or "same"
        end
        if row.a then out.bounds=G.union(out.bounds,row.a) end
        if row.b then out.bounds=G.union(out.bounds,row.b) end
        out[row.status]=out[row.status]+1
        out.rows[#out.rows+1]=row
    end
    return out
end

function I.exceeds(m,tolerance)
    if not m.deltaLeftPx then return m.maxDeltaUI>.01 end
    return math.max(math.abs(m.deltaLeftPx),math.abs(m.deltaTopPx),
        math.abs(m.deltaWidthPx),math.abs(m.deltaHeightPx))>tolerance
end
