-- Exercise the interactive inspector through the same scripts used in game.
local api=dofile("tests/client.lua")
function GetLocale() return "enUS" end
function IsAltKeyDown() return api.alt or false end
local S={}
for line in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
    if line:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..line))("ForeverUIStudio",S) end
end
local I,G=S.inspection,S.geometry
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a).." vs "..tostring(b)) end
local function find(predicate)
    for _,obj in ipairs(api.objects) do if predicate(obj) then return obj end end
    error("Missing test control")
end
local function textLike(value,kind)
    return find(function(o)
        return o.kind==(kind or "FontString") and o:IsVisible() and o:GetText():find(value,1,true)
    end)
end
local function click(name)
    local b=api.findButton(name)
    assert(b:IsVisible() and b:IsEnabled(),name)
    api.click(name)
end
local function menu(owner,value)
    click(owner)
    for _,item in ipairs(api.lastMenu.items) do
        if item.text==value then item.click() api.flush() return end
    end
    error(value)
end
local function tick()
    ForeverUIStudioWindow.scripts.OnUpdate(ForeverUIStudioWindow,1.1)
    api.flush()
end
local function make(name)
    local root=CreateFrame("Frame",name,UIParent)
    root:SetSize(200,100)
    root:SetPoint("CENTER")
    local child=CreateFrame("Frame",nil,root)
    child.key="Inner"
    child:SetSize(140,72)
    child:SetPoint("TOPLEFT",root,"TOPLEFT",10,-5)
    local first=child:CreateTexture()
    first.key="Icon"
    first:SetTexture(45678)
    first:SetSize(28,28)
    local other=child:CreateTexture()
    other.key="Track"
    other:SetTexture(45679)
    other:SetSize(100,24)
    other:SetPoint("LEFT",child,"LEFT",2,-3)
    first:SetPoint("RIGHT",other,"LEFT",-8,3)
    local hidden=CreateFrame("Frame",nil,root)
    hidden.key="Hidden"
    hidden:Hide()
    local t=hidden:CreateTexture()
    t.key="HiddenIcon"
    t:SetTexture(400)
    t:SetAllPoints()
    return root,child,first,other
end
local root,child,icon,track=make("ProfessionsFrame")
local locked=CreateFrame("Frame",nil,root)
locked.forbidden=true
locked.GetPoint=function() error("Protected region was read") end
SlashCmdList.FOREVERUISTUDIO("")
api.flush()
local win=ForeverUIStudioWindow
local canvas=find(function(o) return o.inspectHover end)
local preview=find(function(o) return o.queue and o.cancel end)
local keys=find(function(o) return o.parent==win and o.keyboard end)
local export=find(function(o) return o.box end)
local settings=ForeverUIStudioDB.workspace
local function key(k,pass)
    keys.scripts.OnKeyDown(keys,k)
    api.flush()
    assert(keys.propagate==(pass==true),k)
end
local function profile()
    click("Copy JSON")
    assert(export:IsVisible())
    local data=S.design.decodeJSON(export.box:GetText())
    click("Close")
    return data
end
local search=find(function(o) return o.kind=="EditBox" and o.scripts.OnEditFocusLost and o:IsVisible() end)
local function query(value)
    search:SetText(value)
    search.scripts.OnTextChanged(search,true)
    api.flush()
end
local function testSearch()
    local recent=S.storage.db().recent[1]
    query("ProfessionsFrame")
    assert(preview:IsVisible() and preview.current and #preview.current.parts==2)
    assert(S.storage.db().recent[1]==recent and S.storage.db().settings.itemId=="player")
    assert(S.previewStatus(S.catalogItem("frame.ProfessionsFrame"))=="Unchecked")
    preview:cancel()
    assert(profile().profileId=="player.full")
    menu("Any availability","Unchecked")
    local row=api.findButton("Professions  ·  Unchecked")
    assert(row:IsVisible() and row.stripe.color[2]==I.colors.unchecked[2])
    click(row:GetText())
    assert(profile().profileId=="frame.ProfessionsFrame.native")
    menu("Unchecked","Incomplete")
    local partial=api.findButton("› Professions  ·  Incomplete")
    assert(partial:IsVisible() and partial.stripe.color[2]==I.colors.partial[2])
    menu("Incomplete","Blocked")
    assert(not partial:IsVisible() or partial.item~=S.searchItems("ProfessionsFrame",1)[1])
    root.forbidden=true
    query("ProfessionsFrame")
    local blocked=textLike("Protected  ·  Professions","Button")
    assert(not blocked:IsEnabled() and blocked.stripe.color[2]==I.colors.blocked[2])
    root.forbidden=false
    menu("Blocked","Any availability")
    query("")
    -- Discard stale work even when a full availability pass is pending.
    menu("Any availability","Incomplete")
    search:SetText("")
    search.scripts.OnTextChanged(search,true)
    query("ProfessionsFrame")
    assert(textLike("Professions  ·  Incomplete","Button"))
    menu("Incomplete","Any availability")
    query("")
end
local function testTree()
    local p=profile()
    local nodes={}
    for _,node in ipairs(p.nativeHierarchy) do nodes[node.id]=node end
    local branch=nodes["ProfessionsFrame.Inner"]
    assert(branch.parent=="ProfessionsFrame" and branch.anchors[1].dxUI==10)
    local anchor=nodes["ProfessionsFrame.Inner.Icon"].anchors[1]
    assert(anchor.relativeId=="ProfessionsFrame.Inner.Track" and anchor.dxUI==-8 and anchor.dyUI==3)
    assert(not nodes["ProfessionsFrame.Hidden.HiddenIcon"].shown)
    assert(#p.regions==2 and nodes["ProfessionsFrame.frame3"].blocked)
    click("Frame tree")
    local panel=find(function(o) return o.selection and o.sync end)
    assert(panel.selection.id=="ProfessionsFrame")
    local query=find(function(o) return o.kind=="EditBox" and o.parent==panel end)
    query:SetText("hiddenicon")
    query.scripts.OnTextChanged(query)
    assert(textLike("HiddenIcon","Button") and textLike("Hidden","Button"))
    assert(not pcall(textLike,"  Icon","Button"))
    query:SetText("")
    query.scripts.OnTextChanged(query)
    local toggle=find(function(o) return o.kind=="Button" and o.parent==panel and o:GetText()=="−" end)
    toggle:Click()
    assert(not api.findButton("  Icon"):IsVisible())
    toggle:Click()
    click("  Icon")
    assert(panel.selection.id=="ProfessionsFrame.Inner.Icon")
    assert(textLike("RIGHT -> ProfessionsFrame.Inner.Track"))
    assert(api.findButton("ProfessionsFrame.Inner.Icon"):IsVisible())
    assert(textLike("Blizzard anchors"))
    return panel
end
local function testLive(panel)
    icon:SetTexture(8888)
    tick()
    assert(profile().resources["file:8888"])
    assert(panel.selection.id=="ProfessionsFrame.Inner.Icon")
    click("[x] Live updates")
    icon:SetTexture(9999)
    tick()
    assert(profile().resources["file:8888"])
    click("Live updates")
    click("Copy JSON")
    tick()
    assert(export.box:GetText():find("file:8888",1,true))
    click("Close")
    root:Hide()
    child:Hide()
    tick()
    local old=profile()
    assert(old.resources["file:8888"] and old.stale and old.capturedAt and old.staleReason)
    click("Save snapshot")
    local stored=S.storage.measurement(S.storage.db().lastSaved)
    assert(stored.stale and stored.capturedAt==old.capturedAt)
    root:Show()
    child:Show()
    tick()
    assert(profile().resources["file:9999"] and not profile().stale and stored.stale)
    tick()
    local count=#api.objects
    for i=1,5 do tick() end
    assert(#api.objects==count,"Live refresh must reuse its UI objects")
    api.combat=true
    icon:SetTexture(7777)
    tick()
    api.combat=false
    assert(profile().resources["file:9999"])
    tick()
    assert(profile().resources["file:7777"])
    click("Details")
end
local function testDiff()
    click("Save snapshot")
    local a=S.storage.db().lastSaved
    local stored=S.storage.measurement(a)
    icon:ClearAllPoints()
    icon:SetPoint("RIGHT",track,"LEFT",-14,3)
    tick()
    click("Saved (2)")
    local b=S.storage.db().lastSaved
    local current=S.storage.measurement(b)
    assert(a~=b and stored.sourceProfileId==b)
    local diff=I.diff(stored,current,0)
    assert(diff.changed>0 and diff.added==0 and diff.removed==0)
    local max=0
    for _,r in ipairs(diff.rows) do max=math.max(max,r.delta) end
    assert(I.diff(stored,current,max).changed==0)
    assert(I.exceeds({deltaLeftPx=3,deltaTopPx=-4,deltaWidthPx=0,deltaHeightPx=2},3))
    assert(not I.exceeds({deltaLeftPx=3,deltaTopPx=-4,deltaWidthPx=0,deltaHeightPx=2},4))
    current.regions[1].resource="changed"
    assert(I.diff(stored,current,max).changed==1)
    current.regions[1].pixelRange={}
    assert(I.diff(stored,current,max).unknown==1)
    current.regions[1].id="Elsewhere"
    local separate=I.diff(stored,current,0)
    assert(separate.added==1 and separate.removed==1)
    click("Compare saved profiles")
    menu("A   "..b,a)
    menu("B   [Stale] "..b..".snapshot1",b)
    local colored=find(function(o)
        return o:IsVisible() and o.color and o.color[1]==1 and o.color[2]==.72 and o.color[3]==.23 and o.color[4]==.13
    end)
    local box=find(function(o) return o:IsVisible() and o.kind=="EditBox" and o:GetText()=="0" end)
    box:SetText(tostring(max))
    box.scripts.OnEnterPressed(box)
    assert(settings.tolerance==max)
    click("Changes only")
    assert(textLike("No differences above tolerance"))
    assert(not colored:IsVisible())
    key("ESCAPE")
    assert(not box:IsVisible())
    key("F8") key("ESCAPE")
    assert(win:IsShown())
end
local function testLiveBars()
    local page=1
    C_ActionBar={
        GetActionBarPage=function() return page end,
        GetActionTexture=function(slot) return 1000+slot end,
    }
    click("Action Bars  ·  Unverified")
    menu("Horizontal · 6","Action bar modules")
    assert(profile().sample.actions.mainSlot1.slot==1)
    page=2
    tick()
    local updated=profile()
    assert(updated.sample.actions.mainSlot1.slot==13 and updated.sample.actions.mainSlot12.slot==24)
    tick()
    local count=#api.objects
    page=3
    tick()
    assert(profile().sample.actions.mainSlot1.slot==25 and #api.objects==count)
    api.mouseFoci={root}
    SlashCmdList.FOREVERUISTUDIO("here")
    api.flush()
    page=4
    icon:SetTexture(1234)
    tick()
    assert(profile().resources["file:1234"])
    C_ActionBar=nil
end
local function testNavigation()
    local p=profile()
    local bounds=G.rect(canvas)
    local x,y=bounds.left+125,bounds.top+175
    api.cursor={x,-y}
    canvas.scripts.OnMouseWheel(canvas,1)
    api.flush()
    near((x-G.rect(canvas).left)/canvas:GetScale(),125)
    near((y-G.rect(canvas).top)/canvas:GetScale(),175)
    canvas.scripts.OnMouseWheel(canvas,-1)
    api.flush()
    assert(not profile().camera)
    api.cursor={(bounds.left+bounds.right)/2,-(bounds.top+bounds.bottom)/2}
    canvas.scripts.OnMouseWheel(canvas,1)
    api.flush()
    local z=profile()
    assert(z.camera.zoom==1.25)
    near(z.widthUI,p.widthUI)
    near(z.reference.previewPx.left,p.reference.previewPx.left)
    near(z.effectiveScale,p.effectiveScale)
    near(z.previewResolution.width,p.previewResolution.width)
    local old=G.rect(canvas)
    canvas.scripts.OnMouseDown(canvas,"MiddleButton")
    api.cursor[1]=api.cursor[1]+35
    tick()
    canvas.scripts.OnMouseUp(canvas,"MiddleButton")
    near(G.rect(canvas).left,old.left+35)
    near(profile().reference.previewPx.left,p.reference.previewPx.left)
    click("125%")
    near(G.rect(canvas).left,bounds.left)
    assert(not profile().camera)
    click("4K")
    local original=profile()
    canvas.scripts.OnMouseWheel(canvas,-1)
    api.flush()
    local scaled=profile()
    near(scaled.reference.previewPx.left,original.reference.previewPx.left)
    near(scaled.effectiveScale,original.effectiveScale)
    assert(scaled.previewResolution.width==3840 and scaled.camera.zoom==.8)
    local shots=0
    function Screenshot() shots=shots+1 end
    click("B/W alpha pair")
    assert(shots==0)
    click("80%")
    click("Native")
    menu("View","Vertical guide")
    menu("View","Horizontal guide")
    assert(#settings.guides==2)
    api.cursor[1]=api.cursor[1]-35
    api.cursor[2]=api.cursor[2]+30
    canvas.scripts.OnMouseDown(canvas,"LeftButton")
    api.cursor[1]=api.cursor[1]+64
    tick()
    canvas.scripts.OnMouseUp(canvas,"LeftButton")
    near(settings.guides[1].pos,64)
    canvas.scripts.OnMouseDown(canvas,"RightButton")
    assert(#settings.guides==1)
    menu("View","Clear guides")
    assert(#settings.guides==0)
    click("Details")
    for _,left in ipairs({true,false}) do
        local grip=find(function(o) return o.w==7 and o.scripts.OnMouseDown and o.anchors[left and "TOPRIGHT" or "TOPLEFT"] end)
        local width=canvas:GetWidth()
        grip.scripts.OnMouseDown(grip,"LeftButton")
        api.cursor[1]=api.cursor[1]+(left and 40 or -40)
        tick()
        grip.scripts.OnMouseUp(grip,"LeftButton")
        assert(math.abs(width-canvas:GetWidth()-40)<1)
    end
    menu("View","Reset sidebar widths")
    click("Details")
    local width=canvas:GetWidth()
    menu("View","Compact mode")
    assert(settings.compact and canvas:GetWidth()>width)
    api.screen={1024,768}
    api.screenLayout(1)
    win.scripts.OnEvent(win,"DISPLAY_SIZE_CHANGED")
    api.flush()
    click("Details")
    local function inside(widget)
        local b,r=G.rect(widget),G.rect(win)
        assert(b.left>=r.left and b.right<=r.right+.01 and b.bottom<=r.bottom+.01 and b.top>=r.top-.01)
    end
    inside(api.findButton("Shortcuts"))
    inside(canvas)
    inside(api.findButton("Properties"))
    click("Details")
    click("−   1 · Source and element")
    assert(not search:IsVisible())
    api.control=true key("F") api.control=false
    assert(search:IsVisible())
    api.focus=nil
    menu("Shortcuts","Toggle UI   ·   F8")
    api.control=true key("Z") api.control=false
    assert(textLike("Already assigned"))
    key("F7")
    assert(settings.bindings.toggle=="F7")
    api.focus=search key("F7",true) api.focus=nil
    key("F8",true)
    key("F7")
    assert(api.findButton("Studio · Esc"):IsVisible())
    key("ESCAPE")
    click("Design mode")
    click("+ Element")
    click("−   1 · Elements and parts")
    assert(not api.findButton("+ Element"):IsVisible())
    local d=canvas.designStage
    api.alt=true key("V") api.alt=false
    local guide=settings.guides[1]
    assert(guide.axis=="x")
    d.magnet=true
    local drag=d:dragStart()
    assert(#drag.xs>=4)
    d.magnet=false
    menu("View","Clear guides")
    local before=d:exportJSON()
    click("+")
    assert(d:exportJSON()==before)
    click("125%")
    local saved=S.workspace.options()
    assert(saved.folded.design1 and saved.compact and saved.bindings.toggle=="F7")
end
testSearch()
testLive(testTree())
testDiff()
testLiveBars()
testNavigation()
print("OK: live inspector, frame hierarchy, anchors, profile differences, navigation, guides, panels and shortcuts")
