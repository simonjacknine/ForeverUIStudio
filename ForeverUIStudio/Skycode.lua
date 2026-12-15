local _,S=...
local L,G=S.L,S.geometry
local R={}
S.skycode=R

-- Captures consist exclusively of Studio's local copy. Explicitly label a
-- modular composition so it cannot pass as a native Blizzard screenshot.
function R.check(scene,p)
    if not scene or not p then return L("Select an element in the inspector.") end
    if not scene.variant.isNative and scene.variant.id~="modular" then return L("Choose a native view or modular action bar.") end
    if not p.client.build or p.client.interface~=16001 then return L("Requires Forever 16001") end
    if p.stale then return L("Stale") end
    if p.simulation or p.camera or p.previewScale~=1 then return L("Use native resolution, 100% scale and reset the camera.") end
    if not G.number(p.globalUIScale) or p.globalUIScale<=0 or not p.previewOriginPx.x or p.clipped then
        return L("Check calibration and fit the entire element.")
    end
    if p.sample.hidden or p.sample.geometrySource or p.sample.xpSource=="Beispiel" then return L("Open the visible original first.") end
    if scene.partial or p.sample.omissions and #p.sample.omissions>0 then return L("Incomplete") end
    if p.sample.dynamic then return L("Alpha pair unavailable · Wait for cooldowns to finish, then measure again") end
end

function R.signature(p)
    return S.json({p.profileId,p.client,p.screenResolution,p.globalUIScale,p.previewOriginPx,p.previewScale,
        p.reference,p.regions,p.resources,p.sample,p.protection})
end

function R.begin(p,region,anchor,modular)
    local db=S.storage.db()
    db.references=type(db.references)=="table" and db.references or {}
    db.referenceSeq=(tonumber(db.referenceSeq) or 0)+1
    local stamp=S.storage.timestamp()
    local id="skycode-"..stamp:gsub("[^%d]","").."-"..db.referenceSeq
    local data=S.design.decodeJSON(S.json(p))
    data.skycode={id=id,startedAt=stamp,source=modular and "modular" or "native",
        buildVerified=not p.client.buildStatus,
        anchor=anchor,region=region or "reference",images=S.array()}
    return {data=data,signature=R.signature(p),step=1,order={"clean","measurement","black","white"}}
end

function R.completeShot(series)
    local p=series.data
    local info=p.skycode
    local role=series.order[series.step]
    info.images[series.step]={id=info.id.."-"..role,role=role,capturedAt=S.storage.timestamp()}
    series.step=series.step+1
    if series.order[series.step] then return false end
    local db=S.storage.db()
    info.completedAt=S.storage.timestamp()
    db.references[info.id]={json=S.json(p),savedAt=info.completedAt}
    db.lastReference=info.id
    return true
end

function R.panel(ui,parent,validate,prepare,start,export)
    local f=S.workflows.panel(ui,parent,"Skycode","Skycode  ·  "..L("Reference assistant"),490,242)
    f.info=ui.at(ui.label(f,"","GameFontHighlight"),15,45)
    f.info:SetWidth(460)
    local help=ui.at(ui.label(f,L("Four shots in order: clean, measurement, black, white. Esc cancels. Use lossless screenshots for alpha analysis."),"GameFontHighlightSmall"),15,111)
    help:SetWidth(460)
    ui.button(f,L("Prepare native view"),214,15,160,prepare)
    f.start=ui.button(f,L("Start series"),238,235,160,start)
    ui.button(f,L("Check again"),214,15,192,function() f:update() end)
    f.export=ui.button(f,L("Last reference JSON"),238,235,192,export)
    function f:update(note)
        local reason,description=validate()
        self.start:SetEnabled(not reason)
        self.export:SetEnabled(S.storage.db().lastReference~=nil)
        self.info:SetText(description.."\n"..(note or reason or L("Ready")))
    end
    return f
end
