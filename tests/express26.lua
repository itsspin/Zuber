local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,expressLaunch=true}
ZuberCharacter={pinnedStops={"Undercity","Ironforge","Blackrock Depths"}}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local slash=SlashCmdList.ZUBER
local function ad(name,price,queue,pace)
    local f={"Undercity",1458,525,628,price,"","open",3,6,"A",Z.VERSION}
    f[13],f[29],f[32],f[39],f[40]=queue,"F","F7001",pace,"Z1"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
    return Z.rows[Z.Key(name)]
end
assert(not W.express and not W.window)
local low=ad("Winter Sky",6900,7,"P1:4:9:10")
local fast=ad("Summer Moon",8300,1,"P1:3:12:15")
ZuberLauncher:Click()
local p=assert(W.express)
assert(not W.window and W.ExpressShown() and p.home.cards[1].place=="Undercity")
local count=#M.sent
p.home.input:SetText("free text please")
assert(p.home.empty:IsVisible() and not Z.net.scan and #M.sent==count)
local input=p.home.input
input:SetText("brd")
local c=p.home.cards[1]
c:GetScript("OnMouseDown")(c)
input:SetText("uc")
c:Click()
assert(p.home:IsVisible() and not Z.ride and #M.sent==count)
input:GetScript("OnEnterPressed")(input)
local b=p.offer
assert(b:IsVisible() and b.d==low and Z.net.scan and not W.window)
b.tabs[2]:Click()
assert(b.d==fast and b.choice=="fastest")
b.go:GetScript("OnMouseDown")(b.go)
local new=ad("Moon Stone",11600,0,"P1:4:6:8")
M.advance(.3)
assert(b.d==new)
b.go:Click()
assert(p:IsVisible() and not W.window)
b.go:Click()
assert(not p:IsVisible() and W.view=="trip" and W.quote==new and W.quoteMode=="fastest" and not Z.ride)
assert(not Z.net.scan)
W.trip.back:Click()
assert(p:IsVisible() and not W.window:IsVisible() and b.d==new and not Z.net.scan)
p.extra:Click()
assert(W.view=="nearby" and W.nearby.empty:IsVisible())
W.nearby.back:Click()
assert(W.ExpressShown() and b.d==new)
b.back:Click()
assert(p.home:IsVisible())
p.alerts:Click()
assert(W.view=="alerts" and W.alerts:IsVisible())
slash("express brd")
assert(b.action=="alert" and not b.d)
b.go:Click()
assert(W.view=="alerts" and W.alerts.place:GetText():find("BRD"))
slash("express uc")
p.board:Click()
assert(W.view=="find" and W.spot=="Undercity")
ZuberLauncher:Click()
assert(W.ExpressShown())
ZuberLauncher:Click()
assert(not W.ExpressShown() and not Z.IsOpen())
slash("minimal")
ZuberFloatingButton:Click()
assert(p:IsVisible())
p:GetScript("OnDragStop")(p)
assert(Z.char.expressX)
slash("reset")
assert(not W.ExpressShown() and not Z.char.expressX)
W.window:Hide()
M.advance(5)
local frames=#M.frames
Z.db.reducedMotion=true
for i=1,12 do
    slash("express uc")
    assert(p:GetAlpha()==1 and not p:GetScript("OnUpdate"))
    slash("")
end
assert(#M.frames==frames and not Z.ride and #M.chat==0)
local reads,amount=0,200000
GetMoney=function() reads=reads+1 return amount end
M.advance(8)
reads=0
count=#M.sent
M.advance(90)
assert(reads==0 and count==#M.sent and not W.ExpressShown())
low=ad("Winter Sky",6900,7)
slash("express UC")
assert(b.d==low)
amount=4400
b.go:Click()
assert(not Z.ride and b.action=="alert")
amount=8200
M.event("PLAYER_MONEY")
M.advance(2)
assert(b.d==low)
b.go:Click()
W.trip.book:Click()
assert(Z.ride and #M.chat==1)
W.window:Hide()
ZuberFloatingButton:Click()
assert(W.view=="trip" and Z.IsOpen() and not W.ExpressShown())
print("Passed actual Express launcher, search, review, stale press, balance, movement, idle and ride routing.")
