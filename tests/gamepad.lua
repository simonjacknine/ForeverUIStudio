local api=dofile("tests/client.lua")
function GetLocale() return "enUS" end
local S={}
for line in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
    if line:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..line))("ForeverUIStudio",S) end
end
local function command()
    SlashCmdList.FOREVERUISTUDIO("gamepad")
    api.flush()
end
local function profile()
    api.click("Copy JSON")
    for _,obj in ipairs(api.objects) do
        if obj.box and obj:IsVisible() then
            local p=S.design.decodeJSON(obj.box:GetText())
            api.click("Close")
            return p
        end
    end
    error("No profile")
end
local function selectVariant(owner,label)
    api.click(owner)
    for _,choice in ipairs(api.lastMenu.items) do
        if choice.text==label then choice.click() api.flush() return end
    end
    error(label)
end
local root=api.gamepadBars()
local pad="Gamepad · Full native view"
local keyboard=CreateFrame("Frame","MainActionBar",UIParent)
keyboard:SetSize(400,50)
keyboard:SetPoint("BOTTOM")
local texture=keyboard:CreateTexture()
texture:SetAllPoints()
texture:SetTexture(8080)
keyboard:Hide()
command()
local p=profile()
assert(p.profileId=="actions.gamepad",p.profileId)
assert(p.nativeFrame=="GamepadMainActionBarFrame" and #p.regions==6)
assert(p.widthUI==480 and p.heightUI==170)
assert(p.sources.files[1]=="Blizzard_GamepadActionBars/MainActionBarFrame.xml")
local nodes={}
for _,v in ipairs(p.nativeHierarchy) do nodes[v.id]=v end
local path=p.nativeFrame..".PageUnit."
for _,side in ipairs({"Top","Bottom","Left","Right"}) do
    local bar=path..side.."CenteredAnchor.Bar"
    assert(nodes[bar..".Icon"].parent==bar)
end
assert(not nodes[path.."TopCenteredAnchor.PossessBar"].shown)
assert(not p.resources["file:50107"] and not p.resources["file:8080"])
assert(S.storage.db().settings.variantId=="gamepad")
assert(S.items[S.searchItems("controller action bars",1)[1]].native==p.nativeFrame)
assert(S.items[S.searchItems("gamepad",1)[1]].native==p.nativeFrame)
root.PageUnit.LeftCenteredAnchor.Bar:Hide()
api.click("Measure again")
assert(#profile().regions==5)
root.PageUnit.RightCenteredAnchor.Bar.forbidden=true
api.click("Measure again")
local partial=profile()
assert(#partial.regions==4 and #partial.sample.omissions>0)
root.PageUnit.RightCenteredAnchor.Bar.forbidden=false
root:Hide()
api.click("Measure again")
assert(profile().stale,"Losing gamepad input must preserve the previous capture as stale")
root:Show()
api.click("Measure again")
assert(not profile().stale)
root:Hide()
keyboard:Show()
selectVariant(pad,"Full native view")
assert(profile().nativeFrame=="MainActionBar")
selectVariant("Full native view",pad)
local guide
for _,obj in ipairs(api.objects) do
    if obj.kind=="FontString" and obj:IsVisible() and tostring(obj:GetText()):find("/foreverui gamepad",1,true) then guide=true end
end
assert(guide,"Unavailable gamepad needs an actionable hint")
assert(profile().profileId=="actions.native","Inactive gamepad must not replace the keyboard capture")
root:Show()
keyboard:Hide()
selectVariant("Full native view","Full native view")
assert(profile().profileId=="actions.gamepad","Native view should follow the active input")
keyboard:Show()
selectVariant(pad,"Full native view")
assert(profile().nativeFrame=="MainActionBar")
selectVariant("Full native view",pad)
assert(profile().profileId=="actions.gamepad")
assert(root:IsVisible() and keyboard:IsVisible() and not root.PageUnit.LeftCenteredAnchor.Bar:IsShown())
assert(root:GetParent()==UIParent and root.PageUnit:GetParent()==root)
api.click("Frame tree")
local tree
for _,obj in ipairs(api.objects) do
    if obj.selection and obj.sync and obj:IsVisible() then tree=obj end
end
assert(tree and tree.selection.id=="GamepadMainActionBarFrame")
api.combat=true
command()
assert(ForeverUIStudioWindow:IsShown())
print("OK: native gamepad action bars, hierarchy, visibility and input changes")
