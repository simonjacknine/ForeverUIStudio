-- Minimal headless layout fixture. No renderer or game data is simulated.
local api={screen={1920,1080}, timers={}, objects={}, build="71139", interface=16001, pixelSnaps=0}
local frames={}
frames.__index=frames
local unpackList=unpack or table.unpack
local function new(kind,parent)
    local f=setmetatable({kind=kind,parent=parent,anchors={},scripts={},shown=true,scale=1,minVal=0,maxVal=100,value=100},frames)
    api.objects[#api.objects+1]=f
    return f
end
local function anchorFraction(p)
    local x=p:find("LEFT") and 0 or p:find("RIGHT") and 1 or .5
    local y=p:find("BOTTOM") and 0 or p:find("TOP") and 1 or .5
    return x,y
end
local function updateBarFill(bar)
    local fill=bar.fill
    if not fill then return end
    local span=(bar.maxVal or 100)-(bar.minVal or 0)
    local frac=span>0 and math.max(0,math.min(1,((bar.value or 0)-(bar.minVal or 0))/span)) or 0
    fill:ClearAllPoints()
    if frac<=0 then
        fill:SetPoint("TOPLEFT",bar,"TOPLEFT",0,0)
        fill:SetSize(0,0)
    elseif (bar.orientation or "HORIZONTAL")=="VERTICAL" then
        fill:SetPoint("BOTTOMLEFT",bar,"BOTTOMLEFT",0,0)
        fill:SetSize(bar.w or 0,(bar.h or 0)*frac)
    else
        fill:SetPoint("TOPLEFT",bar,"TOPLEFT",0,0)
        fill:SetSize((bar.w or 0)*frac,bar.h or 0)
    end
end
function frames:SetParent(p) self.parent=p end
function frames:GetObjectType() return self.kind end
function frames:GetParentKey() return self.key end
function frames:GetName() return self.name end
function frames:IsForbidden() return self.forbidden or false end
function frames:GetSourceLocation() return self.sourceLocation or "Interface/AddOns/Blizzard_UnitFrame/fixture.xml" end
function frames:GetEffectiveAlpha() return self.alpha or 1 end
function frames:GetAlpha() return self.alpha or 1 end
function frames:SetAlpha(a) self.alpha=a end
function frames:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function frames:GetFrameStrata() return self.strata or "LOW" end
function frames:SetFrameStrata(s) self.strata=s end
function frames:DoesClipChildren() return self.clips or false end
function frames:SetClipsChildren(v) self.clips=v end
function frames:IsDrawLayerEnabled() return true end
function frames:IsIgnoringParentAlpha() return self.ignoreParentAlpha or false end
function frames:IsHighlightLocked() return self.highlightLocked or false end
function frames:GetButtonState() return self.buttonState or "NORMAL" end
function frames:IsEnabled() return self.enabled~=false end
function frames:SetEnabled(enabled) self.enabled=enabled end
function frames:GetPushedTexture() return self.pushed end
function frames:GetDisabledTexture() return self.disabled end
local function contents(self,framesOnly)
    local list={}
    for _,obj in ipairs(api.objects) do
        local isFrame=obj.kind~="Texture" and obj.kind~="MaskTexture" and obj.kind~="FontString"
        if obj.parent==self and framesOnly==isFrame then list[#list+1]=obj end
    end
    return unpackList(list)
end
function frames:GetRegions() return contents(self,false) end
function frames:GetChildren() return contents(self,true) end
function frames:SetDrawLayer(layer,sub) self.drawLayer=layer self.drawSub=sub or 0 end
function frames:GetDrawLayer() return self.drawLayer or "ARTWORK",self.drawSub or 0 end
function frames:GetTextureFileID() return type(self.file)=="number" and self.file or nil end
function frames:GetTexture() return self.file end
function frames:SetTexture(id) self.file=id self.atlas=nil end
function frames:SetTexCoord(...) self.texCoord={...} end
function frames:GetTexCoord() return unpackList(self.texCoord or {0,0,0,1,1,0,1,1}) end
function frames:SetBlendMode(m) self.blendMode=m end
function frames:GetBlendMode() return self.blendMode or "BLEND" end
function frames:SetTextureSliceMargins(l,t,r,b) self.slice={l,t,r,b} self.sliced=true end
function frames:GetTextureSliceMargins()
    if self.slice then return unpackList(self.slice) end
    return 0,0,0,0
end
function frames:ClearTextureSlice() self.slice=nil self.sliced=false end
function frames:SetTextureSliceMode(m) self.sliceMode=m end
function frames:GetTextureSliceMode() return self.sliceMode end
function frames:SetVertexOffset(v,x,y) self.voff=self.voff or {} self.voff[v]={x,y} end
function frames:GetVertexOffset(v)
    local o=self.voff and self.voff[v]
    return o and o[1] or 0, o and o[2] or 0
end
function frames:GetTextScale() return self.textScale or 1 end
function frames:SetTextScale(s) self.textScale=s end
function frames:SetRotation(r) self.rotation=r end
function frames:GetRotation() return self.rotation or 0 end
function frames:SetDesaturation(d) self.desaturation=d end
function frames:GetDesaturation() return self.desaturation or 0 end
function frames:SetTexelSnappingBias(b) self.snapBias=b end
function frames:GetTexelSnappingBias() return self.snapBias or 0 end
function frames:SetHorizTile(v) self.horizTile=v end
function frames:GetHorizTile() return self.horizTile or false end
function frames:SetVertTile(v) self.vertTile=v end
function frames:GetVertTile() return self.vertTile or false end
function frames:SetSnapToPixelGrid(v) self.snapGrid=v end
function frames:IsSnappingToPixelGrid() return self.snapGrid or false end
function frames:GetVertexColor() return unpackList(self.vertex or {1,1,1,1}) end
function frames:GetNumMaskTextures() return self.masks and #self.masks or 0 end
function frames:GetMaskTexture(i) return self.masks[i] end
function frames:RemoveMaskTexture(mask)
    for i,m in ipairs(self.masks or {}) do if m==mask then table.remove(self.masks,i) return end end
end
function frames:AddMaskTexture(mask)
    self.masks=self.masks or {}
    self.masks[#self.masks+1]=mask
end
function frames:SetFont() return true end
function frames:GetJustifyH() return self.justifyH or "CENTER" end
function frames:SetJustifyH(j) self.justifyH=j end
function frames:GetJustifyV() return "MIDDLE" end
function frames:GetTextColor() return unpackList(self.textColor or {1,1,1,1}) end
function frames:SetTextColor(...) self.textColor={...} end
function frames:GetShadowColor() return 0,0,0,1 end
function frames:GetShadowOffset() return 0,0 end
function frames:GetSpacing() return 0 end
function frames:CanWordWrap() return true end
function frames:CanNonSpaceWrap() return false end
function frames:GetMaxLines() return 0 end
function frames:SetOrientation(o) self.orientation=o if self.kind=="StatusBar" then updateBarFill(self) end end
function frames:GetOrientation() return self.orientation or "HORIZONTAL" end
function frames:SetReverseFill(v) self.reverseFill=v end
function frames:GetReverseFill() return self.reverseFill or false end
function frames:GetValue() return self.value end
function frames:SetMinMaxValues(lo,hi) self.minVal,self.maxVal=lo,hi if self.kind=="StatusBar" then updateBarFill(self) end end
function frames:GetMinMaxValues() return self.minVal or 0,self.maxVal or 100 end
function frames:SetMaskTexture(val)
    assert(self.kind=="Minimap","SetMaskTexture erfordert Minimap")
    assert(type(val)=="number" or (type(val)=="string" and not C_Texture.GetAtlasInfo(val)),
        "Minimap:SetMaskTexture erwartet FileID/Pfad, keinen Atlasnamen: "..tostring(val))
    self.maskFile=val
end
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
function frames:SetSize(w,h) self.w,self.h=w,h if self.kind=="StatusBar" then updateBarFill(self) end end
function frames:SetWidth(w) self.w=w if self.kind=="StatusBar" then updateBarFill(self) end end
function frames:SetHeight(h) self.h=h if self.kind=="StatusBar" then updateBarFill(self) end end
function frames:SetIgnoreParentAlpha(value) self.ignoreAlpha=value end
function frames:SetPoint(p,rel,rp,x,y)
    if type(rel)=="number" then x,y,rel,rp=rel,rp,self.parent,p end
    self.anchorOrder=self.anchorOrder or {}
    if not self.anchors[p] then table.insert(self.anchorOrder,p) end
    self.anchors[p]={rel or self.parent,rp or p,x or 0,y or 0}
end
function frames:GetNumPoints()
    local n=0
    for _ in pairs(self.anchors) do n=n+1 end
    return n
end
function frames:GetPoint(index)
    local p=self.anchorOrder and self.anchorOrder[index]
    local a=self.anchors[p]
    if a then return p,a[1],a[2],a[3],a[4] end
end
function frames:ClearAllPoints() self.anchors={} self.anchorOrder={} self.all=nil end
function frames:SetAllPoints(parent) self.all=parent or self.parent end
function frames:GetRect()
    if api.emptyBarFill and self.fillOwner and self.fillOwner:GetValue()==0 then return end
    if self==UIParent then return 0,0,self.w,self.h end
    if self.all then return self.all:GetRect() end
    local qs=self:GetEffectiveScale()
    if self.anchors.TOP and self.anchors.LEFT and self.anchors.RIGHT then
        -- ObjectiveTrackerLineTemplate sizes the text between the dash and line edge.
        local x,y,w,h=self.anchors.TOP[1]:GetRect()
        local dx,_,dw=self.anchors.LEFT[1]:GetRect()
        return dx+dw,y+h-self.h,x+w-dx-dw,self.h
    end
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
function frames:GetSize() return self:GetWidth(),self:GetHeight() end
function frames:GetStringHeight() return 12 end -- intentionally synthetic
function frames:GetStringWidth() return #tostring(self.text or "")*6 end
function frames:GetFont() return "fixture-font",12 end
function frames:GetFrameLevel() return self.level or 1 end
function frames:SetFrameLevel(n) self.level=n end
function frames:EnableKeyboard(enabled) self.keyboard=enabled end
function frames:SetPropagateKeyboardInput(value) self.propagate=value end
function frames:Click() self.scripts.OnClick(self) end
function frames:SetNormalTexture(t) self.normal=t end
function frames:SetPushedTexture(t) self.pushed=t end
function frames:SetHighlightTexture(t) self.highlight=t end
function frames:SetNormalFontObject(font) self.normalFont=font end
function frames:SetHighlightFontObject(font) self.highlightFont=font end
function frames:SetCooldown(start,duration,rate) self.cooldown={start,duration,rate} end
function frames:SetDrawBling(v) self.bling=v end
function frames:SetDrawEdge(v) self.edge=v end
function frames:SetSwipeColor(...) self.swipe={...} end
function frames:SetScript(key,fn) self.scripts[key]=fn end
function frames:SetShown(v) if v then self:Show() else self:Hide() end end
function frames:Show() if not self.shown then self.shown=true if self.scripts.OnShow then self.scripts.OnShow(self) end end end
function frames:Hide() if self.shown then self.shown=false if self.scripts.OnHide then self.scripts.OnHide(self) end end end
function frames:IsShown() return self.shown end
function frames:IsObjectLoaded() return true end
function frames:SetText(s)
    self.text=type(s)=="number" and tostring(s) or s
    if self.kind=="FontString" and not self.w then self:SetSize(self:GetStringWidth(),12) end
end
function frames:GetText() return self.text or "" end
function frames:SetColorTexture(r,g,b,a)
    a=a or 1
    self.color={r,g,b,a}
    self.atlas=nil
    self.file=("Color-%02x%02x%02x%02x"):format(
        math.floor((r or 0)*255+.5),math.floor((g or 0)*255+.5),
        math.floor((b or 0)*255+.5),math.floor(a*255+.5))
end
function frames:SetVertexColor(...) self.vertex={...} end
function frames:CreateTexture(name,layer,template,sub)
    local obj=new("Texture",self)
    obj:SetDrawLayer(layer or "ARTWORK",sub or 0)
    if template=="PlayerLevelBackgroundCircleTemplate" or template=="LevelBackgroundCircleTemplate" then
        local info=C_Texture.GetAtlasInfo("UI-HUD-UnitFrame-SmallCircle")
        obj:SetAtlas("UI-HUD-UnitFrame-SmallCircle")
        obj:SetSize(info.width,info.height)
    end
    return obj
end
function frames:CreateMaskTexture() return new("MaskTexture",self) end
function frames:CreateFontString(name,layer)
    local obj=new("FontString",self)
    obj:SetDrawLayer(layer or "OVERLAY",0)
    return obj
end
function frames:SetStatusBarTexture(atlas)
    if atlas==nil then self.fill=nil return true end
    if type(atlas)=="table" then
        self.fill=atlas
        updateBarFill(self)
        return true
    end
    self.fill=self:CreateTexture()
    self.fill:SetAtlas(atlas)
    updateBarFill(self)
    return true
end
function frames:GetStatusBarTexture() return self.fill end
function frames:GetNormalTexture() return self.normal end
function frames:SetValue(n)
    self.value=n
    if self.kind=="StatusBar" then updateBarFill(self) end
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,n) end
end
function frames:SetAtlas(atlas) assert(C_Texture.GetAtlasInfo(atlas),atlas) self.atlas=atlas self.file=nil end
function frames:GetAtlas() return self.atlas end
function frames:UpdateScrollChildRect() self.scrollUpdated=(self.scrollUpdated or 0)+1 end
function frames:SetVerticalScroll(v) self.verticalScroll=v end
function frames:GetVerticalScroll() return self.verticalScroll or 0 end
for _,k in ipairs({"EnableMouseWheel","SetJustifyV","SetShadowColor","SetShadowOffset","SetSpacing",
    "SetWordWrap","SetNonSpaceWrap","SetMaxLines","EnableMouse","SetAutoFocus","SetMaxLetters",
    "SetValueStep","SetObeyStepOnDrag","SetMultiLine","SetFontObject","SetScrollChild",
    "RegisterEvent","SetFocus","ClearFocus","HighlightText"}) do frames[k]=function() end end
local atlas=dofile("tests/atlases.lua")
C_Texture={GetAtlasInfo=function(name)
    local a=atlas[name:lower()]
    if not a or api.missing==name then return end
    return {width=a[1],height=a[2],leftTexCoord=a[3],rightTexCoord=a[4],topTexCoord=a[5],bottomTexCoord=a[6],file=a[7]}
end}
C_XMLUtil={GetTemplateInfo=function() return {} end}
MenuUtil={CreateContextMenu=function(owner,builder)
    local menu={items={},scrollHeight=nil}
    function menu:SetScrollMode(h) self.scrollHeight=h end
    function menu:CreateButton(text,fn) self.items[#self.items+1]={text=text,click=fn} end
    function menu:CreateRadio(text,isSelected,fn) self.items[#self.items+1]={text=text,selected=isSelected,click=fn} end
    menu.CreateCheckbox=menu.CreateRadio
    builder(owner,menu)
    api.lastMenu=menu
    return menu
end}
local partsXml=assert(io.open("ForeverUIStudio/Parts.xml")):read("*a")
local function xmlTemplateHasAllPoints(templateName)
    local block=partsXml:match('<Frame%s+name="'..templateName..'"(.-)</Frame>')
    assert(block,"XML-Vorlage fehlt in Parts.xml: "..templateName)
    return block:find('setAllPoints="true"',1,true)~=nil
end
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
        local atlasName=template=="ForeverUIStudioXPBorderTemplate" and "UI-HUD-ExperienceBar-Frame" or "UI-HUD-ExperienceBar-Background"
        local t=f:CreateTexture()
        t:SetAtlas(atlasName)
        if xmlTemplateHasAllPoints(template) then
            t:SetAllPoints()
        else
            local info=C_Texture.GetAtlasInfo(atlasName)
            t:SetSize(info.width,info.height)
            t:SetPoint("TOPLEFT",f,"TOPLEFT",0,0)
        end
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
    elseif template=="ObjectiveTrackerProgressBarTemplate" then
        f:SetSize(192,25)
        local bar=child("Bar","StatusBar",180,15,"RIGHT",f,"RIGHT",15,0)
        local function region(name,kind,w,h,x,y)
            local o=new(kind,bar)
            o:SetSize(w,h)
            o:SetPoint("CENTER",bar,"CENTER",x,y)
            bar[name]=o
        end
        region("Label","FontString",38,12,0,-1)
        region("BorderLeft","Texture",9,22,-88.5,0)
        region("BorderMid","Texture",168,22,0,0)
        region("BorderRight","Texture",9,22,88.5,0)
        bar.BorderLeft:ClearAllPoints()
        bar.BorderLeft:SetPoint("LEFT",bar,"LEFT",-3,0)
        bar.BorderRight:ClearAllPoints()
        bar.BorderRight:SetPoint("RIGHT",bar,"RIGHT",3,0)
        bar.BorderMid:ClearAllPoints()
        bar.BorderMid:SetPoint("TOPLEFT",bar.BorderLeft,"TOPRIGHT",0,0)
        bar.BorderMid:SetPoint("BOTTOMRIGHT",bar.BorderRight,"BOTTOMLEFT",0,0)
    elseif template=="ObjectiveTrackerLineTemplate" then
        child("Dash","FontString",6,12,"TOPLEFT",f,"TOPLEFT",0,1)
        local label=child("Text","FontString",234,12,"TOP",f,"TOP",0,0)
        label:SetPoint("LEFT",f.Dash,"RIGHT",0,0)
        label:SetPoint("RIGHT",f,"RIGHT",0,0)
    end
    return f
end
UIParent=new("Frame")
WorldFrame=new("Frame")
api.cursor={0,0}
api.mouseFoci={}
function GetCursorPosition() return api.cursor[1],api.cursor[2] end
function IsControlKeyDown() return api.control or false end
function GetCurrentKeyBoardFocus() return api.focus end
function IsShiftKeyDown() return api.shift or false end
function GetMouseFoci() return api.mouseFoci end
function date() return "2026-12-11T12:00:00Z" end
function api.screenLayout(global)
    UIParent:SetScale(global)
    UIParent:SetSize(768*api.screen[1]/api.screen[2]/global,768/global)
end
api.screenLayout(1)
function GetPhysicalScreenSize() return api.screen[1],api.screen[2] end
function GetBuildInfo() return "1.60.1",api.build,"",api.interface end
function SetPortraitTextureFromCreatureDisplayID(t,id) t.displayID=id end
function InCombatLockdown() return api.combat end
MINIMAP_PLAYER_COORDS_INTEGER="%d, %d"
FACTION_BAR_COLORS={[2]={r=1,g=0,b=0},[4]={r=1,g=1,b=0},[5]={r=0,g=1,b=0}}
TRACKER_HEADER_QUESTS="Quests"
TRACKER_ALL_OBJECTIVES="Ziele"
C_Spell={GetSpellTexture=function() return 132223 end}
function SetPortraitTexture(t) t.displayID=892 end
OBJECTIVE_TRACKER_COLOR={Normal={r=1,g=1,b=1},Header={r=1,g=.82,b=0}}
QuestDifficultyColors={standard={r=.25,g=.75,b=.25},difficult={r=1,g=.82,b=0}}
Enum=Enum or {}
Enum.RelativeContentDifficulty={Easy=1,Fair=2}
function GetDifficultyColor(difficulty)
    assert(difficulty==1 or difficulty==2)
    return difficulty==1 and QuestDifficultyColors.standard or QuestDifficultyColors.difficult
end
PixelUtil={GetPixelToUIUnitFactor=function() return 1 end,SetPoint=function(r,p,rel,rp,x,y)
    api.pixelSnaps=api.pixelSnaps+1
    r:SetPoint(p,rel,rp,x,y)
end}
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
    local hidden
    for _,obj in ipairs(api.objects) do
        if obj.kind=="Button" and obj.text==text then
            if obj:IsVisible() then return obj end
            hidden=hidden or obj
        end
    end
    if hidden then return hidden end
    error("Button fehlt: "..text)
end
function api.click(text)
    local b=api.findButton(text)
    b.scripts.OnClick(b)
    api.flush()
end
-- Four visible bars share a single PageUnit. Positions and file IDs are synthetic.
function api.gamepadBars()
    local root=CreateFrame("Frame","GamepadMainActionBarFrame",UIParent)
    root:SetSize(656,202)
    root:SetPoint("BOTTOM",UIParent,"BOTTOM",0,20)
    local function attach(parent,key,x,y,w,h,texture)
        local obj=texture and parent:CreateTexture(nil,"ARTWORK") or CreateFrame("Frame",nil,parent)
        parent[key],obj.key=obj,key
        if texture then obj:SetTexture(texture) end
        obj:SetSize(w,h)
        obj:SetPoint("CENTER",parent,"CENTER",x,y)
        return obj
    end
    local page=attach(root,"PageUnit",0,0,656,202)
    for i,dir in ipairs({{"Top",0,50},{"Left",-216,0},{"Right",216,0},{"Bottom",0,-50}}) do
        local anchor=attach(page,dir[1].."CenteredAnchor",dir[2],dir[3],1,1)
        local bar=attach(anchor,"Bar",0,0,192,60)
        attach(bar,"Icon",0,0,48,48,50100+i)
    end
    attach(page,"LeftShoulderIcon",-112,86,20,20,50105)
    attach(page,"PageTracker",0,0,80,16,50106)
    attach(page.TopCenteredAnchor,"PossessBar",0,0,500,500,50107):Hide()
    return root
end
return api
