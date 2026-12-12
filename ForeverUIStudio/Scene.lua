local _, S = ...
local L = S.L
local G = S.geometry
local Scene = {}
Scene.__index=Scene
function S.newScene(parent,item,variant)
    local root=CreateFrame("Frame",nil,parent)
    root:SetPoint("CENTER")
    return setmetatable({root=root,item=item,variant=variant,parts={},resources={},nodes={native=root},sample={}},Scene)
end

function Scene:atlasInfo(atlas)
    local info=C_Texture.GetAtlasInfo(atlas)
    assert(info and info.width>0 and info.height>0,L("Missing atlas: ")..atlas)
    self.resources[atlas]={type="atlas",width=info.width,height=info.height,
        fileID=info.file or S.unavailable("Keine FileDataID gemeldet"),
        texCoords={left=info.leftTexCoord,right=info.rightTexCoord,top=info.topTexCoord,bottom=info.bottomTexCoord}}
    return info
end

function Scene:register(id,obj,resource,role,anchor,reserve)
    self.nodes[id]=obj
    self.parts[#self.parts+1]={id=id,obj=obj,resource=resource,role=role,anchor=anchor,reserve=reserve}
    return obj
end

-- Anchor offsets are native WoW offsets, with positive Y upwards.
function Scene:place(id,obj,resource,role,point,relative,other,x,y,reserve)
    relative=relative or "native"
    other=other or point
    obj:ClearAllPoints()
    obj:SetPoint(point,assert(self.nodes[relative]),other,x or 0,y or 0)
    return self:register(id,obj,resource,role,{point=point,relative=relative,relativePoint=other,
        dx=x or 0,dy=y or 0},reserve)
end

function Scene:texture(id,atlas,layer,sub,w,h,...)
    local info=self:atlasInfo(atlas)
    local t=self.root:CreateTexture(nil,layer,nil,sub)
    t:SetAtlas(atlas)
    t:SetSize(w or info.width,h or info.height)
    return self:place(id,t,atlas,"texture",...)
end

function Scene:font(id,font,text,w,h,justify,...)
    local f=self.root:CreateFontString(nil,"OVERLAY",font)
    assert(f:GetFont(),L("Missing font: ")..font)
    f:SetJustifyH(justify)
    if w then f:SetWidth(w) end
    f:SetText(text)
    if h then
        f:SetHeight(h)
    elseif w then
        f:SetHeight(math.ceil(f:GetStringHeight()))
    end
    self.resources[font]={type="font"}
    return self:place(id,f,font,"font",...)
end

function Scene:mask(id,owner,atlas,w,h,relative,point,x,y,ownerId)
    local info=self:atlasInfo(atlas)
    local mask=self.root:CreateMaskTexture()
    mask:SetAtlas(atlas,false,nil,true,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    mask:SetSize(w or info.width,h or info.height)
    owner:AddMaskTexture(mask)
    self:place(id,mask,atlas,"mask",point,relative,point,x,y)
    -- The positioning anchor can differ from the texture that is being masked.
    self.parts[#self.parts].maskOwner=ownerId or relative
end

function Scene:bar(id,atlas,w,h,value,...)
    self:atlasInfo(atlas)
    local b=CreateFrame("StatusBar",nil,self.root)
    b:SetSize(w,h)
    assert(b:SetStatusBarTexture(atlas),L("Missing bar texture: ")..atlas)
    local fill=assert(b:GetStatusBarTexture(),L("Missing bar texture: ")..atlas)
    fill:SetSnapToPixelGrid(false)
    fill:SetTexelSnappingBias(0)
    b:SetMinMaxValues(0,100)
    b:SetValue(value)
    self:place(id,b,atlas,"statusbar",...)
    return fill
end

function Scene:bounds()
    local ref,rects=nil,{}
    for i,part in ipairs(self.parts) do
        local r=assert(G.rect(part.obj),L("Missing geometry: ")..part.id)
        rects[i]=r
        if part.role~="mask" and part.role~="layout" then ref=G.union(ref,r) end
    end
    return assert(ref,L("Missing reference")),rects
end

function Scene:center()
    if self.onScale then self:onScale() end
    local r=self:bounds()
    local root=self.root
    local native=assert(G.rect(root))
    local s=root:GetEffectiveScale()
    local scale=root:GetScale()
    root:ClearAllPoints()
    root:SetPoint("CENTER",root:GetParent(),"CENTER",
        (native.left+native.right-r.left-r.right)/(2*s)+(self.offsetX or 0)/scale,
        (r.top+r.bottom-native.top-native.bottom)/(2*s)+(self.offsetY or 0)/scale)
end
