local M=dofile("tests/Client.lua")
ZuberCharacter={fareTrends={false,{at=1,price=10,n=4,scope="FA",dest="Stormwind"},
    {at=M.serverStart,price=0/0,n=4,scope="FA",dest="Stormwind"}}}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
assert(#Z.char.fareTrends==0)
local function ad(who,price,place,proxy,world)
    local f={place or "BRD entrance","1428","510","520",tostring(price),"","open","3","3","A"}
    f[17],f[29]=proxy,world or "F"
    assert(Z.Advert("D",f,who,Z.Key(who),660))
    return Z.rows[Z.Key(who)]
end
local clock=date("*t",M.serverStart)
local midnight=M.serverStart-clock.hour*3600-clock.min*60-clock.sec
local function when(days,h)
    M.serverStart=midnight-days*86400+h*3600+1200
end
local brd="Blackrock Depths"
local function current() return Z.FareTrend(brd) end
local sent=#M.sent
when(7,19)
ad("High Star",10000)
ad("Grey Star",7000)
ad("Grey Crew",5000,nil,"Grey Star")
ad("Near Star",20000,brd)
ad("Blue Moon",20000,nil,nil,"G")
ad(M.player,4000)
for i=1,3 do ad("Private "..i,12000,"Private House") end
M.advance(9)
assert(#Z.char.fareTrends==0,"unknowns, wrong realms, self, proxies and area-only ads do not qualify")
ad("New Star",11000)
M.advance(32)
local book=Z.char.fareTrends
assert(#book==1 and book[1].price==10000 and book[1].n==3)
ad("Bright Star",12000)
M.advance(32)
assert(#book==1 and book[1].price==10500 and book[1].n==4,"replace with the broader sample")
local allowed={at=true,dest=true,n=true,price=true,scope=true}
for k in pairs(book[1]) do assert(allowed[k],"no names or raw ads in history") end
local now=current()
assert(now.days[14].n==1 and now.all.n==0 and not now.basis and not Z.UnusualFare(brd,50000))
assert(not Z.FareTrend("Private House") and #M.sent==sent)
Z.Advert("X",{},"Grey Crew","grey crew")
local function sample(day,h,fare)
    when(day,h)
    for _,who in ipairs({"High Star","Grey Star","New Star","Bright Star"}) do ad(who,fare) end
    Z.ObserveFares(Z.Markets())
end
for day=6,2,-1 do
    sample(day,9,6000)
    sample(day,19,12000)
end
sample(1,19,99999999)
sample(0,10,5000)
local t=current()
assert(t.current==2 and t.basis==t.bands[2] and t.basis.median==6000 and t.basis.n==5)
assert(t.all.n==12 and t.bands[4].median==12000 and t.bands[4].days==7)
assert(t.days[12].n==2 and t.days[12].median==9000 and not t.days[1].median)
assert(Z.UnusualFare(brd,9000)=="Above usual" and Z.UnusualFare(brd,3000)=="Below usual")
assert(not Z.UnusualFare(brd,8500) and current()==t)
when(0,14)
t=current()
assert(t.basis==t.all and t.all.n==13 and not t.bands[3].median,"fall back to all hours with sparse data")
sample(0,19,24000)
local d=Z.rows["high star"]
assert(W.QuoteMarket(d):find("Above usual"))
assert(not W.QuoteMarket(Z.rows["near star"]):find("Above usual"),"area-only quotes do not use door history")
assert(Z.Match(brd).price==24000,"historical hints never set a price limit")
Z.char.world=8
assert(not current().basis and not W.QuoteMarket(d))
Z.myFaction,Z.char.world="H",1
assert(not current().basis)
Z.myFaction="A"

W.Show("drive")
W.setup.dest:SetText(brd)
W.setup.door:Click()
local guide=W.setup.guide
assert(guide.value==24000 and guide.trend:IsVisible())
W.setup.fare:SetText("1.37")
guide.trend:Click()
local p=W.market.trend
assert(p:IsVisible() and p.report.basis.median==12000 and p.verdict:GetText():find("above usual"))
local col=p.cols[12]
col:GetScript("OnEnter")(col)
assert(p.readout:GetText():find("90s"))
col:GetScript("OnLeave")(col)
local frames=#M.frames
for i=1,20 do
    p.back:Click()
    assert(W.view=="drive" and W.setup.fare:GetText()=="1.37")
    guide.trend:Click()
end
assert(#M.frames==frames and not Z.drive.active and #M.sent==sent,"local chart never needs a network refresh")
p.back:Click()
W.OpenDemand()
W.demand.markers[6]:Click()
W.demand.trend:Click()
assert(W.market.trendDest==brd)
p.back:Click()
assert(W.view=="demand" and W.demand.stop:GetText()==brd)
W.OpenScout()
Z.TrackSpot(brd)
W.Draw()
local target=W.market.top.trend
target:GetScript("OnMouseDown")(target)
Z.TrackSpot("Stormwind")
W.Draw()
target:Click()
assert(not p:IsVisible(),"changing the stop during a click cancels the navigation")
target:Click()
assert(p:IsVisible() and p.empty:IsVisible())
p.back:Click()
assert(W.market.base:IsVisible())

-- Repeated hours from one day do not establish a typical fare.
local flat={}
for _,dest in ipairs(Z.Places) do flat[dest]={count=3,median=0} end
for i=1,12 do
    when(-1,i)
    Z.ObserveFares(flat)
    if i==7 then assert(not Z.FareTrend("Stormwind").basis) end
end
assert(#Z.char.fareTrends==1024)
when(-16,12)
assert(not current().basis and #Z.char.fareTrends==0)
W.window:Hide()
M.advance(40)
local calls,markets=0,Z.Markets
function Z.Markets() calls=calls+1 return markets() end
M.advance(90)
assert(calls==0,"unchanged idle traffic never scans the market")
for i=1,100 do ad("Driver "..i,10000,"Stormwind") end
M.advance(30)
assert(calls==1,"coalesce incoming listings into one observation")
print("Passed local trend evidence, bounded retention, privacy, day and time bands, unusual prices and chart navigation.")
