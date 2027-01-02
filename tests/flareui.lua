local api=dofile("tests/client.lua")
local disabled=arg[1]=="--disabled"
function GetLocale() return disabled and "deDE" or "enUS" end
C_AddOns={
    IsAddOnLoaded=function(name) return not disabled and (name=="FlareUI" or name=="BetterBlizzFrames") end,
    IsAddOnLoadOnDemand=function() return false end,
    GetAddOnMetadata=function(name,key) if name=="FlareUI" and key=="Version" then return "7.4.7" end end,
}

-- FlareUI creates its own sample widgets under the supplied parent. These
-- stand-ins expose only the entry points used by its settings pages.
BBF={isForever=true}
local function widget(parent,key,w,h)
    local f=CreateFrame("Frame",nil,parent)
    f.sourceLocation="Interface/AddOns/FlareUI/Modules/UnitFrames.lua:1"
    f:SetSize(w,h)
    f:SetPoint("CENTER")
    f.Art=f:CreateTexture()
    f.Art.key="Art"
    f.Art:SetAllPoints(f)
    f.Art:SetTexture(key)
    f.Art.sourceLocation=f.sourceLocation
    return f
end
local function live(name,asset)
    local root=CreateFrame("Frame",name,UIParent)
    root:SetSize(250,70)
    root:SetPoint("CENTER")
    root.Health=widget(root,asset,190,20)
    local other=widget(root,567,232,99)
    other.sourceLocation="Interface/AddOns/BetterBlizzFrames/test.lua"
    return root
end
local player=live("FlareUI_UF_Player",904)
local target=live("FlareUI_UF_Target",905)
local function portrait(f)
    local face=CreateFrame("Frame",nil,f)
    f.Portrait=face
    face:SetSize(40,40)
    face:SetPoint("LEFT",f,"LEFT")
    face.Tex=face:CreateTexture()
    face.Tex:SetAllPoints(face)
    face.Tex:SetTexCoord(1,0,1,1,0,0,0,1)
end
portrait(target)
target:Hide()
local state={created=0}
local UF={}
function UF.CreateSample(parent,unit)
    state.created=state.created+1
    local f=widget(parent,901,220,60)
    if unit=="target" then portrait(f) end
    f.fuiUnit=unit
    state[unit]=f
    return f
end
function UF.DrawSample(f,style,opts)
    if state.fail then error("simulated failed renderer") end
    local file=({flareui=940,forever=941,addon=942})[style]
    f.Art:SetTexture(opts and opts.preset and file or 943)
    return {width=220,height=60,left=0,top=0}
end
FlareUI={UnitFrames=UF,UFRing={Style=function() return "forever" end}}
local ns=FlareUI
ns.L=setmetatable({},{__index=function(_,k) return k end})
ns.Settings={GetPath=function() return nil end}
local function tile(parent) return widget(parent,711,126,37) end
local function size(f) return f:GetWidth(),f:GetHeight() end
ns.PartyFrames={SampleTile=tile,DrawSampleTile=size}
ns.BossFrames={PreviewCtx={}}
ns.RaidFrames={PreviewCtx={}}
ns.XPBar={CreateSample=function(parent) return widget(parent,710,620,19) end,DrawSample=size}
ns.ResourceBars={CreateSample=function(parent,key)
    if key=="health" then return widget(parent,712,410,20) end
end,DrawSample=size}
ns.Minimap={CreateSample=function(parent,key)
    if key=="map" then return widget(parent,713,180,180) end
end,DrawSample=size}
ns.Nameplates={CreateSample=function(parent) return widget(parent,714,120,24) end,
    DrawSample=function(f,kind)
        if kind=="threat" and f.kind=="enemyNpc" then f.Art:SetTexture(715) end
        return size(f)
    end}
local function standInPreview(canvas,spec)
    canvas.frame:Show()
    local entry=({xp={"xpSample",ns.XPBar},resources={"rb:health",ns.ResourceBars,"health"},
        minimap={"Minimap:map",ns.Minimap,"map"}})[spec.kind]
    if spec.kind=="frames" and spec.key=="uf.party" then
        local f=widget(canvas.frame,711,126,123)
        canvas.objects["tiles:party"]=f
        canvas.samples["tiles:party"]=f
        return true
    end
    if not entry or (spec.kind=="resources" and spec.key~="rb.health") then return false end
    local f=canvas.objects[entry[1]] or entry[2].CreateSample(canvas.frame,entry[3])
    canvas.objects[entry[1]]=f
    canvas.samples[entry[1]]=f
    f:Show()
    return true
end
if arg[1]=="--source" then
    for _,file in ipairs({"Preview","PreviewSamples"}) do
        assert(loadfile(arg[2].."/Settings/"..file..".lua"))("FlareUI",ns)
    end
else
    ns.SettingsPreview={Create=function(parent,w,h)
        local f=CreateFrame("Frame",nil,parent)
        f:SetSize(w,h)
        return {frame=f,objects={},samples={}}
    end,Show=standInPreview}
end
local dataBar=live("FlareUI_DataBar",720)
local actions=live("FlareUI_ActionBar1",721)
-- The party holder can be visible while there are no group members.
local empty=CreateFrame("Frame","FlareUI_Party",UIParent)
empty:SetSize(200,20)
empty:SetPoint("CENTER")
local S={}
for line in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
    if line:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..line))("ForeverUIStudio",S) end
end
S.initializeCatalog()
local function command(text)
    SlashCmdList.FOREVERUISTUDIO(text)
    api.flush()
end
if disabled then
    assert(#S.searchItems("flareui",1)==0)
    local output,old=nil,print
    print=function(msg) output=msg end
    command("flare")
    print=old
    assert(output and output:find("Aktiviere FlareUI",1,true))
    assert(not ForeverUIStudioWindow)
    print("OK: FlareUI disabled")
    return
end
local function card(key)
    local i=S.flare and S.flare[key]
    assert(i,"Missing FlareUI card "..key)
    return S.items[i]
end
local function build(key,style)
    local item=card(key)
    local j=S.flare.variant(S.flare[key],style)
    local v=assert(item.variants[j],key.." "..style)
    local s=S.newScene(UIParent,item,v)
    s.inspect=true
    v.capture(s,v)
    s:center()
    return S.profile(s,UIParent),s
end
local function units()
    local result=S.searchItems("flareui playerframe",1)
    assert(#result==1 and S.items[result[1]].native=="FlareUI_UF_Player","FlareUI PlayerFrame missing from library")
    for _,key in ipairs({"player","target","focus","pet","targettarget","focustarget"}) do
        local p=build(key,"flareui")
        assert(p.sample.mode=="preview" and p.sample.unit==key and p.resources["file:940"])
        assert(p.sample.addonVersion=="7.4.7" and p.widthUI==220)
        assert(build(key,"forever").resources["file:941"])
        assert(build(key,"modern").resources["file:942"])
        assert(build(key,"current").resources["file:943"])
        assert(not state[key]:IsVisible(),"Unmanaged sample left on screen")
    end
    assert(state.created==6,"Changing style must reuse private samples")
    local p=build("player","live")
    assert(p.nativeFrame=="FlareUI_UF_Player" and p.resources["file:904"])
    assert(not p.resources["file:567"] and #p.regions==1 and p.sample.mode=="live")
    assert(not pcall(build,"target","live"))
    local sample,copy=build("target","modern")
    assert(sample.resources["portrait:player"])
    assert(copy.nodes[sample.nativeFrame..".Portrait.Tex"]:GetTexCoord()==1)
    target:Show()
    assert(build("target","live").resources["portrait:target"])
    target:Hide()
    assert(not target:IsShown() and player:GetParent()==UIParent and player:IsVisible())
    state.fail=true
    assert(not pcall(build,"player","forever") and not state.player:IsVisible())
    state.fail=false
    assert(build("player","forever").resources["file:941"])
    api.combat=true
    assert(not pcall(build,"player","forever") and not pcall(build,"player","live"))
    api.combat=false
end
units()
print("OK: FlareUI native unit frames, presets, reuse, isolation and cleanup")
local function modules()
    local xp=build("xp","preview")
    assert(xp.resources["file:710"] and xp.widthUI==620,"Settings thumbnails must retain their native dimensions")
    assert(xp.nativeHierarchy[1].id==xp.nativeFrame)
    assert(build("party","preview").resources["file:711"])
    assert(build("health","preview").resources["file:712"])
    assert(build("minimap","preview").resources["file:713"])
    assert(build("nameplates","threat").resources["file:715"])
    assert(build("data","live").resources["file:720"])
    assert(build("actions","live").resources["file:721"])
    assert(not pcall(build,"power","preview"),"An empty renderer cannot reuse an old specimen")
    for _,key in ipairs({"raid","boss","castbar","auras","reminders","tracker","bags","loot",
        "rolls","feed","chat","meter","threat","tooltip","cooldowns","radial","combo","mana","timer"}) do
        assert(#card(key).variants>0)
    end
    assert(dataBar:IsVisible() and actions:IsVisible())
    local cards,previews=0,0
    for _,i in ipairs(S.searchItems("flareui",1)) do
        local item=S.items[i]
        if item.provider==S.flare and not item.variants[1].isNative then
            cards=cards+1
            for _,v in ipairs(item.variants) do
                if not v.isNative then previews=previews+1 end
            end
        end
    end
    assert(cards==40 and previews==69,"Check FlareUI sample coverage")
end
modules()
print("OK: FlareUI settings samples, resources, nameplates and visible modules")

local function profile()
    api.click("Copy JSON")
    for _,obj in ipairs(api.objects) do
        if obj.box and obj:IsVisible() then
            local p=S.design.decodeJSON(obj.box:GetText())
            api.click("Close")
            return p
        end
    end
    error("Missing inspector export")
end
local function workflow()
    api.combat=true
    command("flare")
    assert(not ForeverUIStudioWindow)
    api.combat=false
    command("flare")
    local p=profile()
    assert(p.profileId=="flare.player.native",p.profileId)
    command("flareui target")
    local t=profile()
    assert(t.profileId=="flare.target.flareui",t.profileId)
    assert(t.reference.pixelRange.left>=p.reference.pixelRange.right)
    command("Flare TARGET modern")
    assert(profile().profileId=="flare.target.modern")
    command("flare target live")
    assert(profile().profileId=="flare.target.modern","Keep the preview when a live source is hidden")
    target:Show()
    command("flare target live")
    assert(profile().resources["file:905"])
    target:Hide()
    api.click("Measure again")
    assert(profile().stale)
    command("flare xp")
    assert(profile().profileId=="flare.xp.preview")
    command("flare party")
    assert(profile().profileId=="flare.party.preview","An empty group must fall back to its sample")
    command("flare player current")
    state.fail=true
    api.click("Measure again")
    assert(profile().stale,"Keep the last preview if a module cannot draw")
    state.fail=false
    api.click("Measure again")
    assert(not profile().stale)
    command("flare data")
    assert(profile().profileId=="flare.data.native")
    local designer=S.design.new(UIParent)
    designer:addNode({itemId="flare.target",variantId="forever"})
    designer:addNode({itemId="flare.health",variantId="preview"})
    assert(designer:importJSON(designer:exportJSON())==2)
    assert(designer.nodes[1].source.itemId=="flare.target" and designer.nodes[2].source.variantId=="preview")
    assert(next(designer.nodes[1].partMap) and next(designer.nodes[2].partMap))
    for _,obj in ipairs(api.objects) do
        if obj.kind=="EditBox" and obj:GetText()=="flareui" and obj:IsVisible() then
            obj:SetText("")
            obj.scripts.OnTextChanged(obj)
            break
        end
    end
    for _,obj in ipairs(api.objects) do
        if obj.item==1 and obj.stripe and obj:IsVisible() then obj:Click() api.flush() break end
    end
    api.click("Full bars")
    local links={}
    for _,option in ipairs(api.lastMenu.items) do links[option.text]=option.click end
    assert(links["BBF · PlayerFrame"] and links["Flare · PlayerFrame"])
    links["Flare · PlayerFrame"]()
    api.flush()
    assert(profile().profileId=="flare.player.current")
end
workflow()
print("OK: FlareUI inspector commands, live updates and designer roundtrip")

-- Optional offline contract check with an installed FlareUI 7.4.7. Use its
-- actual settings router, with stand-ins for the game and module renderers.
if arg[1]=="--source" then
    local frames=getmetatable(UIParent)
    local function noop() end
    for _,k in ipairs({"SetSwipeTexture","SetHideCountdownNumbers","SetBackdrop","SetBackdropColor","SetBackdropBorderColor","SetDesaturated","SetGradient","SetStatusBarColor","Clear"}) do frames[k]=frames[k] or noop end
    function CreateColor(...) return {...} end
    function GetTime() return 20 end
    function LibStub() return {Fetch=function() return "UI-HUD-UnitFrame-SmallCircle" end} end
    function UnitName() return "Player" end
    local atlas=C_Texture.GetAtlasInfo
    function C_Texture.GetAtlasInfo(name)
        if name=="RedButton-Exit" or name:find("^lootroll%-toast%-icon%-") then return atlas("UI-HUD-UnitFrame-SmallCircle") end
        return atlas(name)
    end
    ns.SetFontFamily=function(t,_,h) t:SetHeight(h) end
    ns.GetFontPath,ns.ApplyShadow,ns.BorderEdgeSize=noop,noop,noop
    ns.BORDER_COLOR={r=1,g=1,b=1,a=1}
    ns.Settings.Text=noop
    ns.AuraTimeSample=function(t) return t end
    ns.AuraLook={Style=function(b,opts)
        b:SetSize(opts.size,opts.size)
        b.FlareUI_Icon=b:CreateTexture()
        b.FlareUI_Icon:SetAllPoints()
        b.FlareUI_Border=b:CreateTexture()
        b.FlareUI_Count=b:CreateFontString()
        b.FlareUI_Duration=b:CreateFontString()
        b.FlareUI_PreviewTimer=b:CreateFontString()
        b.FlareUI_Cooldown=CreateFrame("Cooldown",nil,b)
    end}
    local function make(parent) return widget(parent,999,44,44) end
    ns.ActionBars={CreateSampleButton=make,DrawSampleButton=size}
    ns.UnitFrames.CreateCastSample,ns.UnitFrames.DrawCastSample=make,size
    for _,k in ipairs({"Minimap","Tooltips","ResourceBars","BuffReminders","RadialMenu","Bags","ObjectiveTracker","Chat","DamageMeter"}) do
        ns[k]={CreateSample=make,DrawSample=size}
    end
    local P=ns.SettingsPreview
    local show=P.Show
    P.Show=function(c,spec)
        c.quiet=false
        local ok=show(c,spec)
        if not ok then error(P.lastError or "Show failed") end
        return ok
    end
    local total=0
    for _,i in ipairs(S.searchItems("flareui",1)) do
        local item=S.items[i]
        if item.provider==S.flare then
            for _,v in ipairs(item.variants) do
                if not v.isNative then
                    total=total+1
                    local ok,p=pcall(build,item.id:sub(7),v.id)
                    assert(ok and #p.regions>0,item.id.."."..v.id.." "..tostring(p))
                end
            end
        end
    end
    assert(total==69)
    print("OK: 69 styles and settings routes with installed FlareUI preview code")
end
