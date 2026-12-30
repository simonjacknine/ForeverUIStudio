local api=dofile("tests/client.lua")
function GetLocale() return "enUS" end
local S={}
for line in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
    if line:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..line))("ForeverUIStudio",S) end
end
local function command(msg) SlashCmdList.FOREVERUISTUDIO(msg) api.flush() end
local function click(name)
    local btn=api.findButton(name)
    assert(btn:IsVisible() and btn:IsEnabled(),name)
    api.click(name)
end
local function menu(owner,value)
    click(owner)
    for _,v in ipairs(api.lastMenu.items) do
        if v.text==value then v.click() api.flush() return end
    end
    error(value)
end
local failed=0
local function test(name,fn)
    local ok,err=pcall(fn)
    if not ok then print(name,err) failed=failed+1 end
end
command("")
local canvas
for _,o in ipairs(api.objects) do if o.inspectHover then canvas=o end end
local path="AchievementFrame.SearchResults.ScrollBox"
test("search",function()
    for _,q in ipairs({"Spieler","Haendler","Händler","erfolgssuche","Erfolge Suchergebnisse","ProfessionsFrame",path}) do
        local hits=S.searchItems(q,1)
        assert(#hits>0,q)
        if q==path then assert(S.items[hits[1]].native==path) end
    end
end)
test("hierarchy",function()
    local hits=S.searchItems(path,1)
    local roots=S.libraryRows(hits,"")
    assert(#roots==1 and roots[1].branch=="AchievementFrame")
    local nextLevel=S.libraryRows(hits,roots[1].branch)
    assert(nextLevel[1].branch=="AchievementFrame.SearchResults")
    local leaf=S.libraryRows(hits,nextLevel[1].branch)[1]
    if leaf.branch then leaf=S.libraryRows(hits,leaf.branch)[1] end
    assert(leaf.index==hits[1])
    assert(S.guide(S.items[hits[1]]):find("All results",1,true))
    assert(S.searchItems("erfolgssuche",1)[1]==hits[1])
end)
test("guided load",function()
    local requested=0
    function ToggleAchievementFrame()
        requested=requested+1
        local f=CreateFrame("Frame","AchievementFrame",UIParent)
        f:SetSize(400,200)
        f:SetPoint("CENTER")
    end
    local item=S.catalogItem("frame."..path)
    local action=S.catalogAction(item)
    assert(action=="original" and requested==0)
    click("Hierarchy")
    assert(api.findButton("Flat list"):IsVisible())
    click("Flat list")
    assert(not S.openCatalogOriginal(item) and requested==1)
    local i=S.catalogParent(item)
    assert(i and S.items[i].native=="AchievementFrame")
    local search=CreateFrame("Frame",nil,AchievementFrame)
    AchievementFrame.SearchResults=search
    search:SetAllPoints()
    local scroll=CreateFrame("Frame",nil,search)
    search.ScrollBox=scroll
    scroll:SetAllPoints()
    local icon=scroll:CreateTexture()
    icon:SetTexture(1293)
    icon:SetAllPoints()
    local copy=S.newScene(canvas,item,item.variants[1])
    item.variants[1].capture(copy)
    copy.root:Hide()
    assert(select(3,S.inspection.status(item))=="ready")
    scroll:Hide()
    assert(select(3,S.inspection.status(item))~="ready")
    scroll:Show()
    search.ScrollBox=CreateFrame("Frame",nil,search)
    search.ScrollBox:SetSize(0,0)
    local art=search.ScrollBox:CreateTexture()
    art:SetTexture(45678)
    art:SetAllPoints()
    assert(select(3,S.inspection.status(item))~="ready")
end)
test("fixed",function()
    menu("View","Fixed canvas")
    local w=canvas:GetWidth()
    click("Details")
    assert(w==canvas:GetWidth() and w==ForeverUIStudioWindow:GetWidth())
    click("Details")
end)
test("transfer",function()
    menu("To designer","Current element")
    local stage=canvas.designStage
    assert(#stage.nodes==1 and stage.nodes[1].source.itemId=="player")
    assert(stage:travel(false) and #stage.nodes==0)
    assert(stage:travel(true) and #stage.nodes==1)
end)
test("projects",function()
    click("Projects")
    local panel=ForeverUIStudioProjects
    panel.nameBox:SetText("My HUD")
    click("Save project")
    assert(S.storage.db().projects["My HUD"])
    local stage=canvas.designStage
    stage:nudge(stage.nodes[1].id,30,0)
    click("Projects")
    menu("Load project","My HUD")
    assert(math.abs(stage.nodes[1].anchor.dx)<.001)
end)
test("checks",function()
    local stage=canvas.designStage
    local old=canvas:GetWidth()
    stage:nudge(stage.nodes[1].id,6000,0)
    click("Check resolutions")
    local result=ForeverUIStudioChecks.report
    assert(#result==3 and result[1].issues[1].kind=="clip" and result[3].width==3840)
    assert(old==canvas:GetWidth())
end)
test("designer simulations",function()
    local stage=canvas.designStage
    click("x")
    menu("View","1440p")
    assert(stage:serialize().simulation.width==2560)
    assert(#stage:overlayData().nodes==1)
    menu("View","Native")
    assert(not stage:serialize().simulation)
end)
test("manual skycode",function()
    local panel=ForeverUIStudioSkycode
    assert(not panel or not panel:IsVisible())
    command("Skycode")
    panel=ForeverUIStudioSkycode
    assert(panel:IsVisible() and not panel.start:IsEnabled())
    command("")
    command("")
    assert(not panel:IsVisible())
end)
test("skycode series",function()
    api.build="71427"
    local root=CreateFrame("Frame","StudioReferenceTest",UIParent)
    root:SetSize(150,90)
    root:SetPoint("CENTER")
    local art=root:CreateTexture()
    art:SetTexture(54321)
    art:SetAllPoints()
    command("inspect StudioReferenceTest")
    command("skycode")
    local panel=ForeverUIStudioSkycode
    assert(panel.start:IsEnabled() and panel.info:GetText():find("Unverified build",1,true))
    local count=0
    local win=ForeverUIStudioWindow
    function Screenshot()
        count=count+1
        win.scripts.OnEvent(win,"SCREENSHOT_SUCCEEDED")
    end
    click("Start series")
    assert(count==0 and ForeverUIStudioRawCapture:IsVisible())
    click("Allow this capture")
    assert(count==4 and not panel:IsVisible())
    local db=S.storage.db()
    local saved=db.references[db.lastReference]
    local p=S.design.decodeJSON(saved.json)
    assert(not p.skycode.buildVerified and p.client.build=="71427" and p.client.buildStatus)
    assert(p.skycode.id==db.lastReference and #p.skycode.images==4 and p.resources["file:54321"])
    local stale=S.design.decodeJSON(saved.json)
    stale.stale=true
    assert(not pcall(S.storage.recordAlphaPair,stale))
    local previous=db.lastReference
    command("skycode")
    function Screenshot() win.scripts.OnEvent(win,"SCREENSHOT_FAILED") end
    click("Start series")
    click("Allow this capture")
    assert(panel:IsVisible() and db.lastReference==previous)
    function Screenshot()
        count=count+1
        art:SetTexture(1234)
        win.scripts.OnEvent(win,"SCREENSHOT_SUCCEEDED")
    end
    click("Start series")
    click("Allow this capture")
    assert(count==5 and db.lastReference==previous and panel:IsVisible())
    api.build="71139"
end)
test("multiple active elements",function()
    command("")
    command("")
    click("[x] PlayerFrame  ·  Measurable")
    click("125")
    click("Minimap  ·  Unverified")
    click("Lock")
    click("1440p")
    click("Projects")
    ForeverUIStudioProjects.nameBox:SetText("Two elements")
    click("Save project")
    local record=S.storage.db().projects["Two elements"]
    local d=S.design.decodeJSON(record.json)
    assert(#d.slots==2 and d.selected=="minimap" and d.simulation==2560)
    assert(d.slots[2].scale==1.25 and d.slots[2].locked and d.options.fixed)
    for _,obj in ipairs(api.objects) do
        if obj:IsVisible() and obj:GetText()=="×" and obj:GetParent().item then obj.scripts.OnClick(obj) api.flush() break end
    end
    click("Native")
    click("Projects")
    menu("Load project","Two elements")
    assert(api.findButton("Unlock"):IsVisible() and api.findButton("› Minimap"):IsVisible())
    menu("To designer","All visible elements")
    local stage=canvas.designStage
    local n=#stage.nodes
    assert(n==3 and stage:travel(false) and #stage.nodes==1)
    assert(stage:travel(true))
    stage:select(stage.nodes[2].id)
    click("Reserved area")
    click("Check resolutions")
    local report=ForeverUIStudioChecks.report
    local overlap=false
    for _,issue in ipairs(report[1].issues) do if issue.kind=="overlap" then overlap=true end end
    assert(overlap and stage:document().nodes[2].reserved)
end)
test("module transfer, undo and project restore",function()
    click("x")
    click("Inspector")
    click("Action Bars  ·  Unverified")
    menu("Horizontal · 6","Action bar modules")
    menu("Action bar modules","Left gryphon")
    click("Projects")
    ForeverUIStudioProjects.nameBox:SetText("Bars")
    click("Save project")
    menu("Action bar modules","Left gryphon")
    click("Projects")
    menu("Load project","Bars")
    local stage=canvas.designStage
    local count=#stage.nodes
    menu("To designer","Current element")
    local bar=stage:getSelected()
    assert(bar.source.itemId=="actions" and not bar.source.modules.left and bar.source.modules.right)
    assert(stage:travel(false) and #stage.nodes==count)
    click("Inspector")
    menu("Whole element","mainSlot1")
    menu("To designer","Selected region")
    assert(stage:getSelected().source.subElement=="mainSlot1")
    click("Projects")
    menu("Delete project","Bars")
    assert(S.storage.db().projects.Bars)
    menu("Delete project","Bars")
    assert(not S.storage.db().projects.Bars)
end)
test("restore after reload",function()
    local db=S.storage.db()
    local json=db.projects["Two elements"].json
    local reopened={}
    for line in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
        if line:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..line))("ForeverUIStudio",reopened) end
    end
    ForeverUIStudioWindow:Hide()
    command("")
    click("Projects")
    menu("Load project","Two elements")
    assert(api.findButton("Unlock"):IsVisible() and api.findButton("› Minimap"):IsVisible())
    assert(reopened.storage.db().projects["Two elements"].json==json)
end)
assert(failed==0,failed.." workflow tests failed")
print("Studio workflows OK")
