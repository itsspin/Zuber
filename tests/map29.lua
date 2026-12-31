-- A visible world map should be cheap to leave open, and cannot open
-- a different stop when a control is recycled beneath a press.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
ZuberDB={setupDone=true}
M.login()
M.advance(15)
local map=CreateFrame("Frame","WorldMapFrame",UIParent)
map:SetSize(900,540)
map:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT")
local art=CreateFrame("Frame",nil,map)
art:SetSize(900,540)
art:SetPoint("TOPLEFT",map,"TOPLEFT")
local host=1444
function map:GetMapID() return host end
function map:GetCanvas() return art end
local function ad(i,dest,price,x,y,id,realm)
    local f={dest,tostring(id or 1444),tostring(x or 500),tostring(y or 500),tostring(price),"","open","3","2","A"}
    f[29]=realm or "F"
    local name="Warlock "..i
    assert(Z.Advert("D",f,name,Z.Key(name),240))
    return Z.rows[Z.Key(name)]
end
local function del(i)
    local name="Warlock "..i
    Z.Advert("X",{},name,Z.Key(name))
end
local function press(button)
    button:GetScript("OnMouseDown")(button,"LeftButton")
end
local function tick()
    W.MapTick(GetTime(),true)
end
local sent,chat=#M.sent,#M.chat
ad(1,"Undercity",5000)
ad(2,"Stormwind",10000)
tick()
local pin=art.children[1]
assert(pin.n==2)
press(pin)
del(2)
-- The first stop has the same name, but a picker click must not
-- silently turn into a click on a single destination.
pin:Click()
assert(pin.n==1 and not Z.IsOpen())
press(pin)
del(1)
pin:Click()
assert(not pin:IsVisible() and not Z.IsOpen())
local d=ad(1,"Undercity",5000)
ad(2,"Stormwind",10000)
tick()
pin:Click()
local picker=art.children[2]
local row=picker.rows[1]
assert(row:IsVisible() and row.place==d.dest)
press(row)
d=ad(1,"Undercity",7500)
row:Click()
assert(row:IsVisible() and row.fare:GetText()=="75s" and not Z.IsOpen())
press(row)
Z.char.world=2
row:Click()
assert(not picker:IsVisible() and not pin:IsVisible() and not Z.IsOpen())
Z.char.world=1
tick()
assert(pin:IsVisible())
press(pin)
M.shift=true
M.event("MODIFIER_STATE_CHANGED","LSHIFT",1)
M.shift=false
M.event("MODIFIER_STATE_CHANGED","LSHIFT",0)
pin:Click()
assert(not picker:IsVisible())
press(pin)
pin:Click()
assert(picker:IsVisible())
press(row)
del(2)
row:Click()
assert(not picker:IsVisible() and not Z.IsOpen())
-- A previously checking quote can age out without another advert.
d.checkAt=GetTime()
Z.InvalidateMarket()
tick()
pin:GetScript("OnEnter")(pin)
assert(table.concat(GameTooltip.lines," "):find("Checking"))
M.advance(7.5)
assert(pin:IsVisible())
M.advance(.5)
assert(not pin:IsVisible() and not GameTooltip:IsShown())
d=ad(1,"Undercity",9000)
d.seen=GetTime()-119
tick()
assert(pin:IsVisible())
M.advance(1)
assert(not pin:IsVisible())
d=ad(1,"Undercity",9000)
d.expires=GetTime()+.5
tick()
press(pin)
M.advance(.6)
pin:Click()
assert(not pin:IsVisible() and not Z.IsOpen())
del(1)
assert(#M.sent==sent and #M.chat==chat and not Z.ride and not Z.net.scan)

local visible=Z.Visible
local checks,projected,rects=0,0,0
function Z.Visible(entry) checks=checks+1 return visible(entry) end
function C_Map.GetMapRectOnMap(id,parent)
    assert(id==1453 and parent==host)
    rects=rects+1
    return 0,1,0,1
end
local function offer(i,delta,move)
    return ad(i,"Stormwind",100+i+delta,60+(i%15)*62+(move or 0),60+math.floor(i/15)%11*87,1453)
end
for i=1,512 do offer(i,0) end
tick()
assert(rects==1 and checks==512)
local function count()
    local n=0
    for _,child in ipairs(art.children) do
        if child.kind=="Button" and child:IsVisible() then n=n+child.count end
    end
    return n
end
assert(count()==512)
local frames=#M.frames
local function stationary()
    checks=0
    for i=1,50 do W.MapTick(GetTime()+i) end
    assert(checks==0 and #M.frames==frames and count()==512)
end
stationary()
for i=1,50 do offer(i,10) W.MapTick(GetTime()+i) end
assert(rects==1 and count()==512)
offer(1,10,1)
tick()
assert(rects==2)
local callbacks={}
OpenMapAPI={
    Showing=function() return "stitched" end,
    IsStitched=function() return true end,
    RegisterCallback=function(_,name,fn) callbacks[name]=fn end,
    WorldFromMap=function(id,x,y) assert(id==1453) projected=projected+1 return x,y end,
    MapFromWorld=function(id,u,v) assert(id==host) return u,v end,
}
tick()
assert(projected==512 and count()==512)
stationary()
projected=0
for i=1,50 do offer(i,20,i==1 and 1 or 0) W.MapTick(GetTime()+i) end
assert(projected==0 and #M.frames==frames)
offer(2,20,5)
tick()
assert(projected==1 and count()==512)
host=1415
callbacks.OpenMap_ViewChanged()
assert(projected==513 and count()==512)
press(pin)
art:SetPoint("TOPLEFT",map,"TOPLEFT",-2,0)
callbacks.OpenMap_ViewChanged()
pin:Click()
assert(not Z.IsOpen() and projected==513 and #M.sent==sent and #M.chat==chat)
press(pin)
pin:Click()
assert(Z.IsOpen() and W.spot=="Stormwind" and not Z.ride)
print("Passed stale map presses, late checking and timeout boundaries. 512 drivers on stock and OpenMap, 50 idle refreshes with zero scans, 50 fare changes with zero reprojections.")
