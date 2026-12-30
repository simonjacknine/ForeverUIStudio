-- Data-flow and capture tests with synthetic values only. No live client required.
local api=dofile("tests/client.lua")
function GetLocale() return "enUS" end
local S={}
for file in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
    if file:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..file))("ForeverUIStudio",S) end
end
local P,store=S.privacy,S.storage
local db=store.db()
local function command(msg) SlashCmdList.FOREVERUISTUDIO(msg) api.flush() end
local function click(name)
    local button=api.findButton(name)
    assert(button:IsVisible() and button:IsEnabled(),name)
    api.click(name)
end
local function menu(owner,name)
    click(owner)
    for _,item in ipairs(api.lastMenu.items) do
        if item.text==name then item.click() api.flush() return end
    end
    error(name)
end
local function find(fn)
    for _,o in ipairs(api.objects) do if fn(o) then return o end end
    error("Object missing")
end
local function has(s,needle) return s:find(needle,1,true)~=nil end
local function support()
    command("privacy")
    click("Preview support JSON")
    local box=find(function(o) return o.box and o.load end).box
    local text=box:GetText()
    assert(box.readOnly and has(text,"ForeverUIStudioSupport") and not has(text,"CANARY"))
    click("Close")
    return S.design.decodeJSON(text)
end

local f=CreateFrame("Frame","CANARY_Unit",UIParent)
f:SetSize(250,84)
f:SetPoint("CENTER")
local text=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
text.key="CANARY_Child"
text:SetSize(120,20)
text:SetPoint("CENTER")
text:SetText("CANARY_Display")
local art=f:CreateTexture()
art.key="CANARY_Art"
art:SetTexture("Interface\\AddOns\\CANARY_Path\\art.png")
art:SetSize(20,20)
art:SetPoint("LEFT")
command("inspect CANARY_Unit")
local canvas=find(function(o) return o.inspectHover end)
local win=ForeverUIStudioWindow
local keys=find(function(o) return o.parent==win and o.keyboard end)
local function escape() keys.scripts.OnKeyDown(keys,"ESCAPE") api.flush() end
local function clone()
    return find(function(o) return o~=text and o:GetText()=="CANARY_Display" and o:IsVisible() end)
end
local displayed=clone()
local map=CreateFrame("Minimap",nil,canvas)
local neverShown=canvas:CreateFontString()
neverShown:Hide()
assert(not db.settings.customFrame)
click("Copy JSON")
local original=find(function(o) return o.box and o.load end).box:GetText()
assert(has(original,"CANARY_Unit") and has(original,"CANARY_Path") and not has(original,"CANARY_Display"))
click("Close")
local result=support()
assert(result.kind=="measurement" and result.build==api.build and #result.elements==2)
assert(not next(db.profiles))
local profile=S.design.decodeJSON(original)
profile.sample.hotkeys={mainSlot1="CANARY_Taste"}
profile.capturedAt="CANARY_Time"
profile.regions[1].frameAnchors={{point="TOP",relative=profile.regions[2].id,relativePoint="BOTTOM",
    dxUI=1,dyUI=2,unknown="CANARY_Field"}}
profile.regions[1].localUI.unknown="CANARY_unknown"
local raw=S.json(profile)
local report=P.support(profile)
assert(S.json(profile)==raw and not has(S.json(report),"CANARY"))
assert(report.elements[1].anchors[1].target=="e2" and report.elements[1].anchors[1].dx==1)
assert(not report.sample and not report.screenResolution and not report.resources and not report.nativeHierarchy)

-- A mock Screenshot error is caught in the addon, so verify observations outside the callback.
local count,masked,source,back=0
win.back:SetAlpha(.27)
function Screenshot()
    count=count+1
    masked=not displayed:IsVisible()
    source=text:IsVisible()
    back=win.back:GetAlpha()
    win.scripts.OnEvent(win,"SCREENSHOT_SUCCEEDED")
end
command("privacy")
click("Preview protected screenshot · Esc to return")
assert(count==0 and not displayed:IsVisible() and text:IsVisible() and win.back:GetAlpha()==1 and not map:IsShown())
escape()
assert(displayed:IsVisible() and win.back:GetAlpha()==.27 and map:IsShown() and not neverShown:IsShown())
click("Screenshot")
assert(count==1 and masked and source and back==1 and win.back:GetAlpha()==.27 and displayed:IsVisible())
local old=canvas.GetChildren
canvas.GetChildren=function() error("simulated failure") end
click("Screenshot")
canvas.GetChildren=old
assert(count==1 and win.back:GetAlpha()==.27 and displayed:IsVisible())
local success=Screenshot
function Screenshot() win.scripts.OnEvent(win,"SCREENSHOT_FAILED") end
click("Screenshot")
assert(win.back:GetAlpha()==.27 and displayed:IsVisible())
Screenshot=success
command("privacy")
click("[x] Protect screenshots")
click("Close")
click("Screenshot")
assert(count==2 and not masked and back==.27)
menu("View","Privacy and data")
click("[ ] Protect screenshots")
escape()
assert(not ForeverUIStudioPrivacy:active())
click("B/W alpha pair")
assert(count==2 and ForeverUIStudioRawCapture:IsVisible())
escape()
assert(not ForeverUIStudioPrivacy:active() and count==2)
click("B/W alpha pair")
click("Allow this capture")
assert(count==4 and not masked and db.privateScreenshots and win.back:GetAlpha()==.27)
local profileId=db.lastSaved
assert(db.alphaPairs[profileId])
local snap=store.saveSnapshot(store.measurement(profileId))
assert(not P.remove("profiles",snap.profileId))
assert(not P.remove("snapshots",profileId))
assert(P.remove("snapshots",snap.profileId) and not db.lastSaved and not db.lastSavedAt)
assert(#P.entries("profiles")==1 and #P.entries("snapshots")==0)

-- Inspect only the offline test client's edit boxes. Never press Enter.
local function up(fn,key)
    for i=1,60 do
        local name,value=debug.getupvalue(fn,i)
        if name==key then return value end
        if not name then error(key) end
    end
end
click("Projects")
local saveWork=up(up(api.findButton("Save project").scripts.OnClick,"action"),"save")
local search,input,design=up(saveWork,"search"),up(saveWork,"customInput"),up(saveWork,"designUI")
local function typeFields()
    search:SetText("CANARY_Search")
    input:SetText("CANARY_Input")
    design.query:SetText("CANARY_Query")
    design.nameBox:SetText("CANARY_Unconfirmed")
end
typeFields()
ForeverUIStudioProjects.nameBox:SetText("First")
click("Save project")
local doc=S.design.decodeJSON(db.projects.First.json)
assert(not doc.query and not doc.customInput and not doc.designQuery and doc.design.designName~="CANARY_Unconfirmed")
assert(doc.custom.name=="CANARY_Unit") -- an intentionally loaded source is needed for restore
click("Projects")
menu("Load project","First")
assert(not has(db.beforeProject,"CANARY_Search") and not has(db.beforeProject,"CANARY_Input"))
assert(not has(db.beforeProject,"CANARY_Query") and not has(db.beforeProject,"CANARY_Unconfirmed"))
command("privacy")
click("[ ] Remember searches and frame input")
click("Close")
typeFields()
click("Projects")
ForeverUIStudioProjects.nameBox:SetText("Second")
click("Save project")
local opt=S.design.decodeJSON(db.projects.Second.json)
assert(opt.query=="CANARY_Search" and opt.customInput=="CANARY_Input" and opt.designQuery=="CANARY_Query")
command("privacy")
click("[x] Remember searches and frame input")
click("[x] Save draft and previous workspace automatically")
click("Close")
local prior=db.beforeProject
click("Projects")
menu("Load project","Second")
assert(search:GetText()=="" and input:GetText()=="CANARY_Unit" and design.query:GetText()=="")
assert(db.beforeProject==prior and not db.settings.customFrame)
command("design")
local stage=canvas.designStage
local a=stage:addNode({itemId="player",variantId="full"})
local b=stage:addNode({itemId="target",variantId="normal"})
a.label,b.group,stage.name="CANARY_Layer","CANARY_Group","CANARY_Layout"
assert(stage:connect(b.id,"TOP",a.id,nil,"BOTTOM",12,3))
stage:checkpoint()
assert(not db.draft)
local layout=support()
assert(layout.kind=="design" and layout.elements[2].anchor.target=="e1" and layout.elements[2].anchor.dx==12)
local label=a.scene.nodes.name
assert(label:IsVisible())
command("privacy")
click("Preview protected screenshot · Esc to return")
assert(not label:IsVisible() and not a.scene.nodes.portrait:IsVisible())
escape()
assert(label:IsVisible() and a.scene.nodes.portrait:IsVisible())
displayed=label
click("Screenshot")
assert(count==5 and masked and label:IsVisible() and source)
command("datenschutz")
click("[ ] Save draft and previous workspace automatically")
click("Close")
stage:nudge(a.id,1,1)
stage:checkpoint()
assert(has(db.draft,"CANARY_Layout"))
store.saveDesign(stage)
stage:saveComponent("CANARY_Component")
assert(store.deleteDesign(stage.name) and not db.lastDesign and db.draft)
assert(P.remove("components","CANARY_Component") and not next(db.components))
db.references={series={json=original}}
db.lastReference="series"
assert(P.remove("references","series") and not db.lastReference)
command("privacy")
click("Delete entry")
assert(db.profiles[profileId])
click("Delete entry")
assert(not db.profiles[profileId] and db.alphaPairs[profileId])
menu("Measurements (0)","Last draft")
click("Delete entry")
menu("Last draft (1)","Previous workspace")
click("Delete entry")
assert(db.beforeProject and db.draft)
click("Delete entry")
assert(not db.beforeProject and db.draft)
menu("Previous workspace (0)","Last draft")
click("Delete entry")
click("Delete entry")
assert(not db.draft)
menu("Last draft (0)","Projects")
click("Clear category")
assert(db.projects.First and db.projects.Second)
click("Clear category")
assert(not next(db.projects))
assert(P.remove("alphaPairs",profileId) and not next(db.alphaPairs))
escape()
assert(not ForeverUIStudioPrivacy:active() and db.privateScreenshots)
print("OK: privacy defaults, screenshot protection, recovery, support JSON, consent and targeted removal")
