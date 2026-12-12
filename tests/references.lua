-- Reference regressions on the same six mock native roots mounted in tests/run.lua.
return function(S,canvas)
    local G=S.geometry
    local function near(x,y) assert(math.abs(x-y)<.00001,tostring(x).." vs "..tostring(y)) end
    local function render(index,variant)
        local item=S.items[index]
        for _,v in ipairs(item.variants) do
            if v.id==variant then
                local s=S.newScene(canvas,item,v)
                local build=v.capture or item.build
                build(s,v)
                s:center()
                s.root:Hide()
                return s
            end
        end
        error(variant)
    end
    local stage=S.design.new(canvas)
    stage.root:Show()
    local total,variants=0,0
    for _,item in ipairs(S.items) do
        for _,v in ipairs(item.variants) do
            stage:clear()
            local spec={itemId=item.id,variantId=v.id}
            assert(stage:addNode(spec).frame:IsVisible())
            assert(stage:importJSON(stage:exportJSON())==1)
            assert(stage.nodes[1].source.variantId==v.id)
            assert(loadstring(stage:exportLua()))
            variants=variants+1
            local parts=stage:listSubElements(item.id,v.id)
            assert(#parts>0,item.id.."."..v.id)
            for _,p in ipairs(parts) do
                stage:clear()
                spec.subElement=p.id
                local n=stage:addNode(spec)
                local obj=n.partMap[p.id].obj
                assert(obj:IsVisible(),p.id)
                local r=assert(G.rect(obj))
                near((r.right-r.left)/n.frame:GetEffectiveScale(),n.nativeWidth)
                near((r.bottom-r.top)/n.frame:GetEffectiveScale(),n.nativeHeight)
                local tex=p.role=="statusbar" and obj:GetStatusBarTexture() or obj
                if tex and tex.GetNumMaskTextures then
                    for i=1,tex:GetNumMaskTextures() do
                        assert(tex:GetMaskTexture(i):IsVisible(),p.id)
                    end
                end
                assert(stage:importJSON(stage:exportJSON())==1)
                assert(stage.nodes[1].partMap[p.id].obj:IsVisible())
                total=total+1
            end
        end
    end
    stage:clear()
    local bar=stage:addNode({itemId="xp",variantId="keyboard"})
    local child=stage:addNode({itemId="player",variantId="full"})
    assert(stage:connect(child.id,"LEFT",bar.id,"divider1","RIGHT",0,0))
    local pos=G.rect(child.frame).left
    local part=stage:extractSubElement(bar.id,"divider1",true)
    near(G.rect(child.frame).left,pos)
    near(part.nativeWidth,3)
    stage:clear()
    local protected=PlayerFrame:GetRegions()
    protected.forbidden=true
    stage:addNode({itemId="player",variantId="native"})
    local data=S.design.decodeJSON(stage:exportJSON()).nodes[1]
    assert(data.partial and #data.omissions==1)
    protected.forbidden=false
    stage:clear()
    stage.root:Hide()

    local rest=render(1,"resting")
    local c=G.rect(rest.nodes.corner)
    near(c.left-G.rect(rest.root).left,58.5)
    near(c.top-G.rect(rest.root).top,53.5)
    assert(not rest.nodes.attack and rest.nodes.rest)
    local r,g,b=rest.nodes.status:GetVertexColor()
    near(r,1) near(g,.88) near(b,.25)
    local l,h,t,d=rest.nodes.rest:GetTexCoord()
    local uv=rest.resources["UI-HUD-UnitFrame-Player-Rest-Flipbook"].texCoords
    near(h-l,(uv.right-uv.left)/6) near(d-t,(uv.bottom-uv.top)/7)
    local threat=render(1,"threat")
    assert(threat.nodes.attack and not threat.nodes.corner and not threat.nodes.status)
    local combat=render(1,"combat")
    assert(combat.nodes.attack and not combat.nodes.corner and combat.nodes.status)
    local high=render(2,"high")
    assert(not high.nodes.level and high.nodes.highLevel)
    local easy=render(2,"easy")
    r,g,b=easy.nodes.level:GetTextColor()
    near(r,.25) near(g,.75) near(b,.25)
    local friendly=render(2,"friendly")
    r,g,b=friendly.nodes.level:GetTextColor()
    near(r,1) near(g,.82) near(b,0)
    assert(not friendly.sample.attackable and friendly.sample.reactionSource:find("UnitSelectionColor"))
    local minus=render(2,"minus")
    assert(not minus.nodes.mana and not minus.nodes.manaMask)
    assert(minus.nodes.border:GetAtlas()=="UI-HUD-UnitFrame-Target-MinusMob-PortraitOn")
    assert(render(2,"rare").nodes.border:GetAtlas()=="UI-HUD-UnitFrame-Target-Rare-PortraitOn")
    assert(render(2,"text").nodes.healthLEFT:GetText()=="64%")
    assert(render(1,"text").nodes.manaRIGHT:GetText()=="38")
    local lower=render(3,"bottom")
    near(G.rect(lower.root).bottom-G.rect(lower.nodes.header).bottom,8)
    near(G.rect(lower.root).bottom-G.rect(lower.nodes.compass).bottom,30)
    local map=render(3,"zoom")
    near(map.nodes.zoomIn:GetHeight(),17) near(map.nodes.zoomOut:GetHeight(),9)
    local fixed=render(3,"fixed")
    local live=render(3,"cluster")
    live.root:Show()
    MinimapCompassTexture=live.nodes.compass
    fixed.root:Show()
    local compass=S.compare(fixed,S.profile(fixed,canvas),canvas)
    assert(compass.nativeFrame=="MinimapCompassTexture" and compass.matchedCount==1,compass.reason)
    MinimapCompassTexture=nil
    live.root:Hide()
    fixed.root:Hide()

    local modular=render(5,"modular")
    modular.root:Show()
    local m=S.compare(modular,S.profile(modular,canvas),canvas)
    assert(m.status=="Unvollständig" and m.modules.main.frame=="MainActionBar")
    assert(not m.modules.bags.frame and m.modules.xp.frame=="MainStatusTrackingBarContainer")
    UnitXP=function() return 0 end
    UnitXPMax=function() return 0 end
    S.buildActionBar(modular)
    assert(not modular.nodes.xpTrack and modular.sample.xpHiddenReason)
    UnitXPMax=function() return 100 end
    GameRulesUtil={CanShowExperienceBar=function() return false end}
    S.buildActionBar(modular)
    assert(not modular.nodes.xpTrack and not modular.sample.modules.xp)
    GameRulesUtil=nil
    S.buildActionBar(modular)
    assert(modular.nodes.xpTrack and not modular.nodes.xpFill and modular.sample.xpFraction==0)
    UnitXP,UnitXPMax=nil,nil
    modular.root:Hide()

    local stacked=render(6,"stacked")
    local reputation=render(6,"reputation")
    near(G.rect(stacked.nodes.experience).top-G.rect(stacked.nodes.reputation).top,16)
    local main=MainStatusTrackingBarContainer
    local original=main.GetShownBar
    main.GetShownBar=function() return {isExpBar=false} end
    local single=render(6,"keyboard")
    single.root:Show()
    assert(not pcall(render,6,"native"))
    StatusTrackingBarInfo={BarsEnum={Reputation=2}}
    main.shownBarIndex=2
    assert(render(6,"native").native=="MainStatusTrackingBarContainer")
    assert(S.compare(single,S.profile(single,canvas),canvas).status=="Nicht verfügbar")
    SecondaryStatusTrackingBarContainer=main
    main.GetShownBar=original
    main.shownBarIndex=nil
    MainStatusTrackingBarContainer=reputation.root
    reputation.root.shownBarIndex=2
    reputation.root:Show()
    stacked.root:Show()
    local both=S.compare(stacked,S.profile(stacked,canvas),canvas)
    assert(both.modules.xp.frame=="SecondaryStatusTrackingBarContainer")
    assert(both.modules.reputation.frame=="MainStatusTrackingBarContainer")
    single.root:Hide()
    stacked.root:Hide()
    reputation.root:Hide()
    MainStatusTrackingBarContainer=main
    SecondaryStatusTrackingBarContainer,StatusTrackingBarInfo=nil,nil
    print(("OK: %d Varianten und %d einzelne Teilregionen mit Größen, Masken und Reimport"):format(variants,total))
end
