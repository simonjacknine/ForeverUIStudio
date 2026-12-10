-- Minimal headless layout fixture. No renderer or game data is simulated.
local api={screen={1920,1080}, timers={}, objects={}, build="71139"}
local frames={}
frames.__index=frames
local function new(kind,parent)
    local f=setmetatable({kind=kind,parent=parent,anchors={},scripts={},shown=true,scale=1},frames)
    api.objects[#api.objects+1]=f
    return f
end
local function anchorFraction(p)
    local x=p:find("LEFT") and 0 or p:find("RIGHT") and 1 or .5
    local y=p:find("BOTTOM") and 0 or p:find("TOP") and 1 or .5
    return x,y
end
function frames:SetParent(p) self.parent=p end
function frames:GetObjectType() return self.kind end
function frames:GetParentKey() return self.key end
function frames:GetName() return self.name end
function frames:IsForbidden() return self.forbidden or false end
function frames:GetSourceLocation() return "Interface/AddOns/Blizzard_UnitFrame/fixture.xml" end
function frames:GetEffectiveAlpha() return self.alpha or 1 end
function frames:GetAlpha() return self.alpha or 1 end
function frames:SetAlpha(a) self.alpha=a end
function frames:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function frames:GetFrameStrata() return "LOW" end
function frames:DoesClipChildren() return false end
function frames:IsDrawLayerEnabled() return true end
function frames:IsIgnoringParentAlpha() return false end
function frames:IsHighlightLocked() return false end
local function contents(self,framesOnly)
    local list={}
    for _,obj in ipairs(api.objects) do
        local isFrame=obj.kind~="Texture" and obj.kind~="MaskTexture" and obj.kind~="FontString"
        if obj.parent==self and framesOnly==isFrame then list[#list+1]=obj end
    end
    return (unpack or table.unpack)(list)
end
function frames:GetRegions() return contents(self,false) end
function frames:GetChildren() return contents(self,true) end
function frames:GetDrawLayer() return "ARTWORK",0 end
function frames:GetTextureFileID() return self.file end
function frames:GetTexture() return self.file end
function frames:SetTexture(id) self.file=id end
function frames:GetTexCoord() return 0,0,0,1,1,0,1,1 end
function frames:GetBlendMode() return "BLEND" end
function frames:GetTextureSliceMargins() return nil end
function frames:GetTextureSliceMode() return nil end
function frames:GetVertexOffset() return 0,0 end
function frames:GetTextScale() return 1 end
function frames:GetRotation() return 0 end
function frames:GetDesaturation() return 0 end
function frames:GetTexelSnappingBias() return 0 end
function frames:GetHorizTile() return false end
function frames:GetVertTile() return false end
function frames:IsSnappingToPixelGrid() return false end
function frames:GetVertexColor() return 1,1,1,1 end
function frames:GetNumMaskTextures() return self.masks and #self.masks or 0 end
function frames:GetMaskTexture(i) return self.masks[i] end
function frames:RemoveMaskTexture(mask)
    for i,m in ipairs(self.masks) do if m==mask then table.remove(self.masks,i) return end end
end
function frames:AddMaskTexture(mask)
    self.masks=self.masks or {}
    self.masks[#self.masks+1]=mask
end
function frames:SetFont() return true end
function frames:GetJustifyH() return "CENTER" end
function frames:GetJustifyV() return "MIDDLE" end
function frames:GetTextColor() return 1,1,1,1 end
function frames:GetShadowColor() return 0,0,0,1 end
function frames:GetShadowOffset() return 0,0 end
function frames:GetSpacing() return 0 end
function frames:CanWordWrap() return true end
function frames:CanNonSpaceWrap() return false end
function frames:GetMaxLines() return 0 end
function frames:GetOrientation() return "HORIZONTAL" end
function frames:GetReverseFill() return false end
function frames:GetValue() return self.value end
function frames:GetMinMaxValues() return 0,100 end
function frames:SetCollapsed(v)
    self.collapsed=v
    if self.MinimizeButton then
        self.MinimizeButton.normal:SetAtlas(v and "ui-questtrackerbutton-expand-all" or "ui-questtrackerbutton-collapse-all")
    end
end
function frames:GetParent() return self.parent end
function frames:GetScale() return self.scale end
function frames:SetScale(s) self.scale=s end
function frames:GetEffectiveScale() return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1) end
function frames:SetSize(w,h) self.w,self.h=w,h end
function frames:SetWidth(w) self.w=w end
function frames:SetVerticalScroll(offset) self.scrollOffset=offset end
function frames:GetVerticalScroll() return self.scrollOffset or 0 end
function frames:SetIgnoreParentAlpha(value) self.ignoreAlpha=value end
function frames:SetHeight(h) self.h=h end
function frames:SetPoint(p,rel,rp,x,y)
    if type(rel)=="number" then x,y,rel,rp=rel,rp,self.parent,p end
    self.anchors[p]={rel or self.parent,rp or p,x or 0,y or 0}
end
function frames:GetNumPoints()
    local n=0
    for _ in pairs(self.anchors) do n=n+1 end
    return n
end
function frames:GetPoint(index)
    for p,a in pairs(self.anchors) do
        index=index-1
        if index==0 then return p,a[1],a[2],a[3],a[4] end
    end
end
function frames:ClearAllPoints() self.anchors={} self.all=nil end
function frames:SetAllPoints(parent) self.all=parent or self.parent end
function frames:GetRect()
    if api.emptyBarFill and self.fillOwner and self.fillOwner:GetValue()==0 then return end
    if self==UIParent then return 0,0,self.w,self.h end
    if self.all then return self.all:GetRect() end
    local qs=self:GetEffectiveScale()
    local x1,y1,x2,y2,ax1,ay1,ax2,ay2
    for p,a in pairs(self.anchors) do
        local r,key,dx,dy=a[1],a[2],a[3],a[4]
        local x,y,w,h=r:GetRect()
        local rx,ry=anchorFraction(key)
        local k=r:GetEffectiveScale()/qs
        local px,py=(x+w*rx)*k+dx,(y+h*ry)*k+dy
        local u,v=anchorFraction(p)
        if not x1 then x1,y1,ax1,ay1=px,py,u,v
        else x2,y2,ax2,ay2=px,py,u,v end
    end
    local w,h=self.w or 0,self.h or 0
    if x2 and ax1~=ax2 then w=(x2-x1)/(ax2-ax1) end
    if y2 and ay1~=ay2 then h=(y2-y1)/(ay2-ay1) end
    return (x1 or 0)-w*(ax1 or 0),(y1 or 0)-h*(ay1 or 0),w,h
end
function frames:GetWidth() return select(3,self:GetRect()) end
function frames:GetHeight() return select(4,self:GetRect()) end
function frames:GetStringHeight() return 12 end -- intentionally synthetic
function frames:GetStringWidth() return #tostring(self.text or "")*6 end
function frames:GetFont() return "fixture-font",12 end
function frames:GetFrameLevel() return self.level or 1 end
function frames:SetFrameLevel(n) self.level=n end
function frames:SetScript(key,fn) self.scripts[key]=fn end
function frames:SetShown(v) if v then self:Show() else self:Hide() end end
function frames:Show() if not self.shown then self.shown=true if self.scripts.OnShow then self.scripts.OnShow(self) end end end
function frames:Hide() if self.shown then self.shown=false if self.scripts.OnHide then self.scripts.OnHide(self) end end end
function frames:IsShown() return self.shown end
function frames:IsObjectLoaded() return true end
function frames:SetText(s)
    self.text=s
    if self.kind=="FontString" and not self.w then self:SetSize(self:GetStringWidth(),12) end
end
function frames:GetText() return self.text or "" end
function frames:SetColorTexture(...) self.color={...} end
function frames:SetVertexColor(...) self.vertex={...} end
function frames:CreateTexture(name,layer,template)
    local obj=new("Texture",self)
    if template=="PlayerLevelBackgroundCircleTemplate" or template=="LevelBackgroundCircleTemplate" then
        local info=C_Texture.GetAtlasInfo("UI-HUD-UnitFrame-SmallCircle")
        obj:SetAtlas("UI-HUD-UnitFrame-SmallCircle")
        obj:SetSize(info.width,info.height)
    end
    return obj
end
function frames:CreateMaskTexture() return new("MaskTexture",self) end
function frames:CreateFontString() return new("FontString",self) end
function frames:SetStatusBarTexture(atlas)
    if type(atlas)=="table" then
        self.fill=atlas
        self.fill.fillOwner=self
        self.fill:SetAllPoints(self)
        return true
    end
    self.fill=self:CreateTexture()
    self.fill:SetAllPoints(self)
    self.fill:SetAtlas(atlas)
    return true
end
function frames:GetStatusBarTexture() return self.fill end
function frames:GetNormalTexture() return self.normal end
function frames:SetValue(n) self.value=n if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,n) end end
function frames:SetAtlas(atlas) assert(C_Texture.GetAtlasInfo(atlas),atlas) self.atlas=atlas end
function frames:GetAtlas() return self.atlas end
for _,k in ipairs({"SetTextScale","SetVertexOffset","ClearTextureSlice","SetTextureSliceMode","SetTextureSliceMargins","EnableMouseWheel","SetMaskTexture","SetRotation","SetTexCoord","SetBlendMode","SetDesaturation","SetHorizTile","SetVertTile",
    "SetJustifyV","SetShadowColor","SetShadowOffset","SetSpacing","SetWordWrap","SetNonSpaceWrap","SetMaxLines",
    "SetReverseFill","SetJustifyH","SetTextColor","EnableMouse","SetSnapToPixelGrid","SetTexelSnappingBias",
    "SetMinMaxValues","SetClipsChildren","SetDrawLayer","SetFrameStrata","SetAutoFocus",
    "SetMaxLetters","SetOrientation","SetValueStep","SetObeyStepOnDrag","SetMultiLine","SetFontObject",
    "SetScrollChild","RegisterEvent","SetFocus","ClearFocus","HighlightText"}) do frames[k]=function() end end
local atlas=dofile("tests/atlases.lua")
C_Texture={GetAtlasInfo=function(name)
    local a=atlas[name:lower()]
    if not a or api.missing==name then return end
    return {width=a[1],height=a[2],leftTexCoord=a[3],rightTexCoord=a[4],topTexCoord=a[5],bottomTexCoord=a[6],file=a[7]}
end}
C_XMLUtil={GetTemplateInfo=function() return {} end}
function CreateFrame(kind,name,parent,template)
    if kind=="Minimap" and api.denyMap then error("Minimap is singleton") end
    local f=new(kind,parent)
    if name then _G[name]=f f.name=name end
    local function child(name,kind,w,h,p,rel,rp,x,y)
        local c=new(kind,f)
        c:SetSize(w,h)
        c:SetPoint(p,rel or f,rp or p,x,y)
        f[name]=c
        return c
    end
    if template=="StatusBarDividerTemplate" then
        f:SetSize(3,10)
        f.BarDividerTexture=f:CreateTexture()
        f.BarDividerTexture:SetAtlas("ui-hud-experiencebar-divider")
        f.BarDividerTexture:SetAllPoints()
    elseif template=="ForeverUIStudioXPBackgroundTemplate" or template=="ForeverUIStudioXPBorderTemplate" then
        local t=f:CreateTexture()
        t:SetAtlas(template=="ForeverUIStudioXPBorderTemplate" and "UI-HUD-ExperienceBar-Frame" or "UI-HUD-ExperienceBar-Background")
        t:SetAllPoints()
        f[template=="ForeverUIStudioXPBorderTemplate" and "BarFrameTexture" or "Background"]=t
    elseif template=="ObjectiveTrackerContainerHeaderTemplate" then
        f:SetSize(260,32)
        child("Background","Texture",300,40,"CENTER")
        child("Text","FontString",208,14,"LEFT",f,"LEFT",7,0)
        local b=child("MinimizeButton","Button",18,19,"RIGHT",f,"RIGHT",-1,0)
        b.normal=b:CreateTexture()
        b.normal:SetAllPoints()
        f.Background:SetAtlas("ui-questtracker-primary-objective-header")
        child("FilterButton","Button",18,19,"RIGHT",f,"RIGHT",-21,0)
    elseif template=="ObjectiveTrackerModuleHeaderTemplate" then
        f:SetSize(260,26)
        child("Background","Texture",300,30,"CENTER")
        child("Text","FontString",200,14,"LEFT",f,"LEFT",7,0)
        local b=child("MinimizeButton","Button",16,16,"RIGHT",f,"RIGHT",1,0)
        b.normal=b:CreateTexture()
        b.normal:SetAllPoints()
        f.Background:SetAtlas("UI-QuestTracker-Secondary-Objective-Header")
        b.normal:SetAtlas("ui-questtrackerbutton-secondary-collapse")
    elseif template=="ObjectiveTrackerLineTemplate" then
        child("Dash","FontString",6,12,"TOPLEFT",f,"TOPLEFT",0,1)
        child("Text","FontString",234,12,"TOPLEFT",f,"TOPLEFT",6,0)
    end
    return f
end
UIParent=new("Frame")
function api.screenLayout(global)
    UIParent:SetScale(global)
    UIParent:SetSize(768*api.screen[1]/api.screen[2]/global,768/global)
end
api.screenLayout(1)
function GetPhysicalScreenSize() return api.screen[1],api.screen[2] end
function GetBuildInfo() return "1.60.1",api.build,"",16001 end
function SetPortraitTextureFromCreatureDisplayID(t,id) t.displayID=id end
function InCombatLockdown() return api.combat end
TRACKER_HEADER_QUESTS="Quests"
TRACKER_ALL_OBJECTIVES="Ziele"
C_Spell={GetSpellTexture=function() return 132223 end}
function SetPortraitTexture(t) t.displayID=892 end
OBJECTIVE_TRACKER_COLOR={Normal={r=1,g=1,b=1},Header={r=1,g=.82,b=0}}
QuestDifficultyColors={standard={r=1,g=1,b=0}}
PixelUtil={SetPoint=function(r,p,rel,rp,x,y) r:SetPoint(p,rel,rp,x,y) end}
WOW_PROJECT_ID=18
SlashCmdList,UISpecialFrames={},{}
C_Timer={After=function(t,fn) api.timers[#api.timers+1]=fn end}
function api.flush()
    local limit=100
    while #api.timers>0 do
        limit=limit-1 assert(limit>0,"Timer loop")
        table.remove(api.timers,1)()
    end
end
function api.findButton(text)
    for _,obj in ipairs(api.objects) do if obj.kind=="Button" and obj.text==text then return obj end end
    error("Button fehlt: "..text)
end
function api.click(text)
    local b=api.findButton(text)
    b.scripts.OnClick(b)
    api.flush()
end
return api
