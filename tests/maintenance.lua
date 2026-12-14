-- Regressions from the 1.0.2 maintenance review, using the offline WoW client.
local api=dofile("tests/client.lua")
function GetLocale() return "enUS" end
local S={}
for line in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
    if line:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..line))("ForeverUIStudio",S) end
end
local function panel(name)
    local f=CreateFrame("Frame",name,UIParent)
    f:SetSize(125,75)
    f:SetPoint("CENTER")
    local t=f:CreateTexture()
    t:SetAllPoints()
    t:SetTexture(45678)
    return f,t
end
local function find(predicate)
    for _,obj in ipairs(api.objects) do if predicate(obj) then return obj end end
    error("Missing test control")
end
local function click(name)
    local b=api.findButton(name)
    assert(b:IsVisible() and b:IsEnabled(),name)
    api.click(name)
end
local function inspect(name)
    SlashCmdList.FOREVERUISTUDIO("inspect "..name)
    api.flush()
end
local function choose(f)
    api.mouseFoci={f}
    SlashCmdList.FOREVERUISTUDIO("here")
    api.flush()
end
SlashCmdList.FOREVERUISTUDIO("")
api.flush()
local win=ForeverUIStudioWindow
local canvas=find(function(o) return o.inspectHover end)
local out=find(function(o) return o.box end)
local function profile()
    click("Copy JSON")
    assert(out:IsVisible(),"No active measurement")
    local p=S.design.decodeJSON(out.box:GetText())
    click("Close")
    return p
end
local function testNames()
    click("Design mode")
    click("+ Element")
    local d=canvas.designStage
    local box=find(function(o) return o:IsVisible() and o.kind=="EditBox" and o:GetText()==d.name end)
    box:SetText("Raid")
    click("Save")
    box:SetText("PvP")
    click("Copy")
    assert(box:GetText()=="PvP","Copy discarded unconfirmed name")
    click("Save")
    assert(S.storage.loadDesign("Raid").nodeCount==1 and S.storage.loadDesign("PvP").nodeCount==2)
    box:SetText("New draft")
    click("Undo")
    assert(box:GetText()=="New draft","Undo discarded a pending rename")
    click("Redo")
    assert(box:GetText()=="New draft")
    click("Inspector")
end
local function testCustom()
    local before=profile().profileId
    inspect("NotAnExistingFrame")
    local input=find(function(o) return o.kind=="EditBox" and o:GetText()=="NotAnExistingFrame" end)
    assert(input.textColor and input.textColor[1]>input.textColor[2])
    local count=#api.objects
    for i=1,25 do inspect("NotAnExistingFrame"..i) end
    assert(#api.objects==count,"A typo must not allocate a new frame per name")
    assert(profile().profileId==before)
    local db=S.storage.db()
    db.profiles["custom.frame_HUD_Test"]={nativeFrame="HUD.Test",json="legacy"}
    HUD={Test=panel("MyFirstFrame")}
    panel("HUD_Test")
    local ids={}
    for i,name in ipairs({"HUD.Test","HUD_Test"}) do
        inspect(name)
        assert(input:GetText()==name and input.textColor[1]==input.textColor[2])
        local p=profile()
        assert(p.nativeFrame==name and not ids[p.profileId])
        ids[p.profileId]=true
        click("Saved ("..i..")")
    end
    assert(S.storage.countProfiles()==3 and db.profiles["custom.frame_HUD_Test"].json=="legacy")
    local current=profile()
    inspect("NotAnExistingFrame")
    assert(profile().profileId==current.profileId)
    HUD_Test:Hide()
    click("Measure again")
    assert(profile().profileId==current.profileId)
    HUD_Test:Show()
    inspect("HUD.Test")
    inspect("HUD_Test")
    count=#api.objects
    for i=1,5 do inspect("HUD.Test") inspect("HUD_Test") end
    assert(#api.objects==count,"Custom captures must reuse their working copies")
end
local function testCatalog()
    local f,t=panel("ProfessionsFrame")
    choose(f)
    local p=profile()
    assert(p.profileId=="frame.ProfessionsFrame.native")
    api.combat=true
    win.scripts.OnEvent(win,"PLAYER_REGEN_DISABLED")
    api.flush()
    t:Hide()
    api.combat=false
    win.scripts.OnEvent(win,"PLAYER_REGEN_ENABLED")
    api.flush()
    assert(profile().profileId==p.profileId and S.storage.db().settings.itemId=="frame.ProfessionsFrame")
    t:SetTexture(87654)
    t:Show()
    click("Measure again")
    assert(profile().resources["file:87654"])
    local old=panel("MyDynamicPanel")
    S.refreshRuntimeCatalog()
    local item=assert(S.catalogItem("frame.MyDynamicPanel"))
    assert(S.resolveCatalogFrame(item,false)==old)
    old:Hide()
    MyDynamicPanel=nil
    assert(not S.resolveCatalogFrame(item,false))
    MyDynamicPanel=123
    assert(not S.resolveCatalogFrame(item,false))
    MyDynamicPanel=panel("UnrelatedPanel")
    assert(not S.resolveCatalogFrame(item,false))
    local current=panel("MyDynamicPanel")
    S.refreshRuntimeCatalog()
    assert(S.resolveCatalogFrame(item,false)==current)
    return t
end
local function testHistory(texture)
    local stage=S.design.new(canvas)
    stage.root:Show()
    local node=stage:addNode({itemId="frame.ProfessionsFrame",variantId="native"})
    stage:checkpoint()
    stage:nudge(node.id,4,0)
    stage:checkpoint()
    texture:Hide()
    local apply=S.design.Stage.applyLayout
    S.design.Stage.applyLayout=function(self,order)
        if self~=stage then error("Simulated layout error") end
        return apply(self,order)
    end
    assert(not stage:travel(false))
    S.design.Stage.applyLayout=apply
    assert(node.frame and node.frame:GetParent()==stage.root and node.anchor.dx==4)
    assert(stage:travel(false))
    assert(stage.byId[node.id].anchor.dx==0)
    assert(stage:travel(true))
    assert(stage.byId[node.id].anchor.dx==4)
    assert(stage.byId[node.id].scene==node.scene)
    stage:remove(node.id)
    stage:checkpoint()
    assert(stage:travel(false))
    local placeholder=stage.byId[node.id]
    assert(placeholder.placeholder and placeholder.scene.partial and placeholder.nativeWidth==125)
    local json=stage:exportJSON()
    assert(not pcall(stage.importJSON,stage,json),"External imports must still reject missing sources")
    assert(stage:travel(true) and #stage.nodes==0)
    texture:Show()
    assert(stage:travel(false) and not stage.byId[node.id].placeholder)
    local part=stage.byId[node.id].visibleParts[1].id
    local child=stage:addNode({itemId="player",variantId="full"})
    assert(stage:connect(child.id,"CENTER",node.id,part,"CENTER",0,0))
    stage:checkpoint()
    stage:remove(node.id)
    stage:checkpoint()
    texture:Hide()
    assert(stage:travel(false) and stage.byId[node.id].placeholder)
    assert(stage.byId[child.id].anchor.targetPart==part)
    texture:Show()
    assert(stage:importJSON(S.storage.db().draft)==2)
    local target=stage:resolveAnchorTarget(stage.byId[child.id].anchor)
    assert(target==stage.byId[node.id].partMap[part].obj)
end
local function testImport()
    local stage=S.design.new(canvas)
    stage:addNode({itemId="player",variantId="full"})
    local before=stage:exportJSON()
    local function invalid(change)
        local doc=stage:document()
        change(doc.nodes[1])
        assert(not pcall(stage.importJSON,stage,S.json(doc)))
        assert(stage:exportJSON()==before)
    end
    for _,field in ipairs({"scale","alpha","group","label","anchor"}) do
        invalid(function(n) n[field]=false end)
    end
    for _,field in ipairs({"point","relativePoint","targetNode","targetPart","dx","dy"}) do
        invalid(function(n) n.anchor[field]=false end)
    end
    for _,field in ipairs({"itemId","variantId","subElement","frameName","modules"}) do
        invalid(function(n) n.source[field]=false end)
    end
    invalid(function(n) n.anchor=S.array() end)
    invalid(function(n) n.hiddenParts={} end)
    local null=before:gsub('"scale":1','"scale":null')
    assert(null~=before and not pcall(stage.importJSON,stage,null) and stage:exportJSON()==before)
    for _,bad in ipairs({"01","-01","1.","1.e3","1e","1e+","1e9999",'"a\nb"', '"\\u+001"'}) do
        assert(not pcall(S.design.decodeJSON,bad),bad)
    end
    assert(S.design.decodeJSON("[-0.25E+2,0,1e-2]")[1]==-25)
    local original=S.design.Stage.applyLayout
    local visits=0
    S.design.Stage.applyLayout=function(self,order)
        visits=visits+#self.nodes
        return original(self,order)
    end
    local doc={nodes={}}
    for i=1,40 do
        doc.nodes[i]={id="p"..i,source={itemId="player",variantId="full"},
            anchor={targetNode=i==40 and "canvas" or "p"..(i+1),dx=1}}
    end
    assert(stage:loadData(doc)==40 and visits==40,"Import should lay out each layer once")
    S.design.Stage.applyLayout=original
    assert(stage.byId.p1.anchor.targetNode=="p2")
    doc.nodes[40].anchor.targetNode="p1"
    assert(not pcall(stage.loadData,stage,doc))
    doc.nodes[40].anchor.targetNode="canvas"
    assert(stage:loadData(doc)==40)
end
local function testPixelsAndBar()
    local box=S.geometry.cover({left=-108-1e-13,top=-.001,right=3014+5e-13,bottom=3.00001})
    assert(box.left==-108 and box.top==-1 and box.right==3014 and box.bottom==4)
    api.screen={3440,1440}
    api.screenLayout(.8)
    win.scripts.OnEvent(win,"DISPLAY_SIZE_CHANGED")
    api.flush()
    assert(profile().previewResolution.width==3014)
    local item=S.items[5]
    local bar=S.newScene(UIParent,item,item.variants[6])
    local slots,queries={},0
    C_ActionBar={
        GetActionBarPage=function() queries=queries+1 return 2 end,
        GetActionTexture=function(i) slots[#slots+1]=i return 100+i end,
    }
    bar.modules=S.defaultActionModules()
    bar.modules.page=true
    S.buildActionBar(bar)
    assert(bar.labels.pageNumber:GetText()=="2" and slots[1]==13 and slots[12]==24)
    assert(queries==1,"Page and slots should share one snapshot")
    local btn=CreateFrame("Button","ActionButton1",UIParent)
    btn.action=73
    slots={}
    S.buildActionBar(bar)
    assert(slots[1]==73 and slots[2]==14)
    C_ActionBar.GetActionBarPage=nil
    function GetActionBarPage() return 3 end
    slots={}
    S.buildActionBar(bar)
    assert(slots[1]==73 and slots[2]==26 and bar.labels.pageNumber:GetText()=="3")
end
testNames()
testCustom()
testHistory(testCatalog())
testPixelsAndBar()
testImport()
print("OK: Maintenance regressions for naming, inspection, history, measurements, action slots and imports")
