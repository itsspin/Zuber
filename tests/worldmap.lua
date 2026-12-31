-- WorldMapFrame is load-on-demand on some clients. Start without a map, then
-- add a stock canvas and an optional stitched view in the same session.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
ZuberDB={setupDone=true}
M.login()
M.advance(15)
assert(Z.db.mapPins,"map pins should be on for a first-time install")
W.MapTick(GetTime())
local map=CreateFrame("Frame","WorldMapFrame",UIParent)
map:SetSize(900,540)
map:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT")
map:Hide()
local art=CreateFrame("Frame",nil,map)
art:SetSize(900,540)
art:SetPoint("TOPLEFT",map,"TOPLEFT")
map.ScrollContainer=map
local host=1444
function map:GetMapID() return host end
function map:GetCanvas() return art end
function map:OnCanvasScaleChanged() end
function map:OnCanvasPanChanged() end
local hooks={}
function hooksecurefunc(frame,method,fn)
    assert(frame==map and not hooks[method],"duplicate hooks")
    hooks[method]=fn
end
local opened=0
function ToggleWorldMap() opened=opened+1 map:SetShown(not map:IsShown()) end
local function ad(name,dest,x,y,fare,state,id,realm)
    local f={dest,tostring(id or 1444),x,y,tostring(fare),"",state or "open","3","2","A"}
    f[29]=realm or "F"
    assert(Z.Advert("D",f,name,Z.Key(name),240))
    return Z.rows[Z.Key(name)]
end
local function pins()
    local result={}
    for _,c in ipairs(art.children) do
        if c.kind=="Button" and c:IsVisible() then result[#result+1]=c end
    end
    return result
end
local function hover(pin)
    pin:GetScript("OnEnter")(pin)
    assert(GameTooltip:IsOwned(pin))
    return table.concat(GameTooltip.lines,"\n")
end
local function near(a,b) return math.abs(a-b)<.001 end
local function at(pin,x,y)
    local point,parent,origin,dx,dy=pin:GetPoint()
    return point=="CENTER" and parent==art and origin=="TOPLEFT" and near(dx,x) and near(dy,-y)
end

local east=ad("Pear Mint","Dire Maul East","400","300",0)
ad("Sky Blue","Dire Maul East","406","302",5000)
ad("Red Gate","Dire Maul West","412","302",12000)
ad("Tea Leaf","Dire Maul North","410","304",8500)
ad("River Fox","Dire Maul","414","302",18000)
ad("Moon Lake","Feathermoon","720","700",9500,"busy")
ad("Low Edge","Outside","001","530",0)
ad("No Point","Unknown","","",0)
ad("No Place","No location","0","0",0)
ad("Away City","Elsewhere","600","510",0,"open",1444,"A")
ad("Pause Cast","On break","750","300",0,"paused")
ad("Gray Lake","Outdated","800","100",0).seen=GetTime()-121
ad("Gate One","Stratholme Service Gate","800","600",11000,"open",1423)
ad("Other End","Stratholme Main Gate","200","600",19000,"open",1423)
ad(M.player,"My location","100","180",0)
local checked,original=0,Z.Visible
function Z.Visible(d) checked=checked+1 return original(d) end
local sent,chat=#M.sent,#M.chat
W.MapTick(GetTime())
assert(checked==0 and #art.children==0,"closed map should cost no listing scans or controls")
map:Show()
assert(#pins()==2 and checked>0,"first map opening should show active pins immediately")
map:Hide()
checked=0
SlashCmdList.ZUBER("map off")
Z.Init()
assert(not Z.db.mapPins,"a saved off preference survives initialization")
map:Show()
W.MapTick(GetTime())
assert(#pins()==0 and checked==0)
map:Hide()
SlashCmdList.ZUBER("map on")
assert(Z.db.mapPins and checked==0 and opened==0)
SlashCmdList.ZUBER("map")
assert(opened==1 and checked>0)
local first,second=unpack(pins())
assert(#pins()==2 and at(first,360,162) and at(second,648,378))
assert(first.label:GetText()=="5" and first.rim.color[1]==W.c.mint[1] and first.logo:IsVisible() and first.badge:IsVisible())
assert(first.badge:GetFrameLevel()>first:GetFrameLevel(),"count badge must stay above its Z")
assert(not second.badge:IsVisible())
assert(second.rim.color[1]==W.c.gold[1] and hover(second):find("No openings"))
local tip=hover(first)
assert(tip:find("Dire Maul East") and tip:find("Free") and tip:find("2 open") and tip:find("more destinations"))
first:Click()
local picker=art.children[3]
assert(picker:IsVisible() and picker.rows[1].place=="Dire Maul East")
assert(picker.rows[1].fare:GetText()=="Free" and picker.rows[2].place=="Dire Maul North")
picker.next:Click()
assert(picker.rows[1].place=="Dire Maul" and not picker.rows[2]:IsShown())
picker:GetScript("OnMouseWheel")(picker,1)
assert(picker.rows[1].place=="Dire Maul East" and picker.rows[1].status:GetText()=="Area only")
assert(#M.sent==sent and #M.chat==chat and not Z.ride and not Z.net.scan)
picker.rows[3]:Click()
assert(not picker:IsVisible() and W.spot=="Dire Maul West" and not Z.ride and not Z.net.scan)
W.window:Hide()

-- Normal maps use the game's projected rectangles where available. A missing,
-- private or failed result never fabricates an offer at the centre of a zone.
host=1415
local rectangles=0
function C_Map.GetMapRectOnMap(id,parent)
    rectangles=rectangles+1
    assert(parent==1415)
    if id==1423 then return .5,.9,.2,.6 end
    error("no projection for this map")
end
W.MapTick(GetTime())
assert(#pins()==2 and at(first,.82*900,.44*540) and rectangles==2,"each zone projects once")
art:SetPoint("TOPLEFT",map,"TOPLEFT",220,0)
for i=1,40 do hooks.OnCanvasScaleChanged() hooks.OnCanvasPanChanged() end
M.advance(.15)
assert(#pins()==1 and rectangles==2,"the stock map pans promptly without reprojection")
art:SetPoint("TOPLEFT",map,"TOPLEFT")
hooks.OnCanvasPanChanged()
M.advance(.15)
assert(#pins()==2 and rectangles==2)
first:Click()
assert(W.spot=="Stratholme Service Gate" and not Z.ride)
W.window:Hide()
map:Hide()
M.secret=.5
map:Show()
W.MapTick(GetTime())
assert(#pins()==0)
M.secret=nil
M.combat=true
W.MapTick(GetTime())
assert(#pins()==0)
M.combat=false
host=1444
C_Map.GetMapRectOnMap=nil

-- Late-loaded OpenMap. Simulate the documented callback and projection API.
local menu,registered,refreshes,projections= nil,0,0,0
local callback={}
local mode="stitched"
OpenMapAPI={
    RegisterMenuToggle=function(owner,spec)
        assert(owner=="Zuber" and spec.tab=="show" and spec.id=="summons")
        registered=registered+1
        menu=spec
    end,
    RegisterCallback=function(owner,event,fn) callback[event]=fn end,
    RefreshMenuToggles=function() refreshes=refreshes+1 end,
    Showing=function() return mode end,
    IsStitched=function() return mode=="stitched" end,
    ArtTopLevel=function() return 40 end,
    WorldFromMap=function(id,x,y)
        projections=projections+1
        assert(id==1423)
        return x,y
    end,
    MapFromWorld=function(id,u,v)
        assert(id==1444)
        return u+.35,v
    end,
}
W.MapTick(GetTime())
assert(menu and menu.get() and registered==1)
assert(#pins()==3 and projections==2 and first:GetFrameLevel()>40)
assert(menu.onRightClick and menu.rightClickTip and callback.OpenMap_Showing)
assert(at(pins()[3],.55*900,.6*540))
local before=checked
local frames=#M.frames
local network=#M.sent
for i=1,100 do callback.OpenMap_ViewChanged() end
assert(checked==before and projections==2 and #M.frames==frames and #M.sent==network)
menu.onRightClick()
assert(W.view=="find" and Z.IsOpen() and not Z.ride)
W.window:Hide()
M.shift=true
M.event("MODIFIER_STATE_CHANGED","LSHIFT",1)
assert(#pins()==0 and menu.get())
M.shift=false
M.event("MODIFIER_STATE_CHANGED","LSHIFT",0)
assert(#pins()==3 and checked==before)
-- Pan past the underlying zone's right edge. A marker at u=1.15 is now
-- visible on the stitched map, without being clamped to the wrong place.
first:GetScript("OnMouseDown")(first)
art:SetPoint("TOPLEFT",map,"TOPLEFT",-800,0)
callback.OpenMap_ViewChanged()
assert(#pins()==1 and at(first,1.15*900,.6*540))
first:Click()
assert(not Z.IsOpen(),"a moved pin cannot redirect a click")
assert(projections==2,"cached OpenMap coordinates survive repeated pan and Shift")
assert(hover(first):find("Service Gate"))
mode="pad"
callback.OpenMap_Showing()
assert(#pins()==0 and not GameTooltip:IsVisible())
mode="stitched"
art:SetPoint("TOPLEFT",map,"TOPLEFT")
-- The test frame mock omits WoW's scaled anchor calculations.
local rect=art.GetRect
art:SetScale(2)
function art:GetRect() return 0,-270,900,540 end
callback.OpenMap_ViewChanged()
assert(#pins()==1 and at(first,.4*1800,.3*1080) and first:GetScale()==.5)
art.GetRect=rect
art:SetScale(1)
menu.set(false)
assert(not menu.get() and #pins()==0 and refreshes>0 and not Z.db.mapPins)
before=checked
local requests=projections
callback.OpenMap_ViewChanged()
W.MapTick(GetTime())
assert(checked==before and projections==requests)
menu.set(true)
assert(#pins()==3)
M.combat=true
M.event("PLAYER_REGEN_DISABLED")
assert(#pins()==0,"existing pins vanish immediately on combat entry")
M.combat=false
M.event("PLAYER_REGEN_ENABLED")
assert(#pins()==3)
map:Hide()
before=checked
callback.OpenMap_ViewChanged()
W.MapTick(GetTime())
assert(checked==before and #pins()==0 and registered==1)
map:Show()
assert(#pins()==3)
host=1423
mode=false
OpenMapAPI=nil
M.advance(1.1)
assert(#pins()==2)
Z.Advert("X",{},east.addr,east.key)
M.advance(1.1)
host=1444
W.MapTick(GetTime())
assert(#pins()==2 and first.label:GetText()=="4" and not hover(first):find("Free"))
first:Click()
assert(picker:IsVisible())
ad("Red Gate","Dire Maul West","412","302",5500)
M.advance(1.1)
assert(not picker:IsVisible(),"a changed fare reordered a live picker beneath the cursor")
first:Click()
assert(picker.rows[2].place=="Dire Maul West")
M.shift=true
M.event("MODIFIER_STATE_CHANGED","LSHIFT",1)
assert(not picker:IsVisible() and #pins()==0)
SlashCmdList.ZUBER("map off")
M.shift=false
M.event("MODIFIER_STATE_CHANGED","LSHIFT",0)
assert(not Z.db.mapPins and not GameTooltip:IsVisible() and not picker:IsVisible() and #pins()==0)
assert(not Z.ride and #M.invites==0 and #M.chat==chat)

-- A cheap nearby ride cannot set the card price for a claimed entrance.
-- On a compact stock map the picker must still fit the viewport.
ad("Red Gate","DM East entrance","412","302",16000)
art:SetSize(252,176)
map:SetSize(252,176)
W.SetMapPins(true)
first:Click()
assert(picker:IsVisible() and picker:GetScale()*picker:GetWidth()<=map:GetWidth()-8)
assert(picker:GetScale()*picker:GetHeight()<=map:GetHeight()-8)
assert(picker.rows[1].status:GetText()=="1/2 at door")
assert(picker.rows[1].fare:GetText()=="1g 60s","use the actual door fare")
W.SetMapPins(false)
art:SetSize(900,540)
map:SetSize(900,540)

-- Dense boards remain bounded, even with a different destination per driver.
for i=1,490 do
    ad("City "..i,"Town "..i,tostring(40+i%14*70),tostring(45+math.floor(i/14)%10*95),i)
end
SlashCmdList.ZUBER("map on")
assert(#pins()==16)
local represented=0
for i,pin in ipairs(pins()) do
    represented=represented+pin.count
    for j,other in ipairs(pins()) do
        if i~=j then assert((pin.x-other.x)^2+(pin.y-other.y)^2>=40*40) end
    end
end
assert(represented==495,"a dense view lost a driver at the marker cap")
frames=#M.frames
for i=1,40 do W.MapTick(GetTime()+i) end
assert(#M.frames==frames)
assert(hover(first):find("Zoom in"))
map:Hide()
assert(not GameTooltip:IsShown())
print("Passed default-on stock and stitched maps, grouped fares, explicit opt-out, cached projections and pin reuse.")
