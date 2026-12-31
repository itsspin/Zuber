-- One pass, distinct priorities, no automatic booking or invented wait.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
for city,art in pairs({Orgrimmar="Bastion",Stormwind="Crown",["Thunder Bluff"]="Mesa",Darnassus="Moon",Undercity="Blight"}) do
    assert(W.Scene({dest=city,category="City"})=="Stamp"..art and Z.ThemeFor(city)[1]=="Stamp"..art)
end
local function ad(name,fare,line,pace,team,score,spot,state)
    local f={spot or "Undercity",1458,511,606,fare,"",state or "open",team or 3,4,"A",Z.VERSION}
    f[13],f[29],f[32],f[39],f[40]=line,"F","F7001",pace,score or "Z1"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
    return Z.rows[Z.Key(name)]
end
local function click(b)
    assert(b:IsVisible() and b:IsEnabled(),"expected visible button")
    b:Click()
end
SlashCmdList.ZUBER("picks UC")
local p=assert(W.choices)
assert(W.view=="choices" and p.empty:IsVisible() and not W.compare)
local a=ad("Copper Ash",7000,5,"P1:5:16:20")
local b=ad("River Clay",9100,1,"P1:4:11:15")
local c=ad("Frost Moon",13800,0,"P1:3:9:11")
local risk=ad("Quiet Glow",500,0,"P1:5:4:5",3,"Z1:240:20")
ad("Resting Mage",50,0,"P1:5:4:5",3,nil,nil,"busy")
local r=Z.RideChoices("UC")
assert(r.open==3 and r.measured==3 and r.cheapest==a and r.value==b and r.fastest==c)
assert(r.risk==1 and r.busy==1 and Z.Match("UC")==a,"ordinary instant match stays price first")
assert(Z.WaitText(c)=="9s - 11s" and Z.WaitText(b)=="22s - 30s")
for _,raw in ipairs({"","P1:1:9:10","P1:9:1:1","P1:3:3:4","P1:4:5:18","P1:4:40:50e","P2:4:12:14","P1:3:50:78"}) do
    local row={reviews=true}
    Z.ReadPace(row,raw)
    assert(not row.intervals,"accepted invalid pace "..raw)
end
assert(not Z.ReadPace({},'P1:4:8:9'))
local d=ad("Early Haze",16000,nil,"P1:4:6:7")
assert(not d.queueKnown and not Z.WaitRange(d))
ad("No Crew",15000,0,"P1:4:4:4",2)
W.Draw()
assert(p.cards[2].mode=="fastest" and p.cards[2].d==c)
Z.char.stars[a.key]=true
assert(Z.RideChoices("Undercity",true).fastest==a)
Z.char.fareLimit=10000
assert(Z.RideChoices("UC").fastest==b)
Z.char.fareLimit=nil
M.money=8400
assert(Z.RideChoices("UC").fastest==a)
M.money=200000
assert(Z.Compare("Undercity",false,{world="H"}).open==0)
assert(Z.RideChoices("Undercity",false,{world="H"}).open==0)
click(p.limits)
assert(W.view=="compare")
click(W.compare.back)
assert(W.view=="choices")
local go=p.cards[2].go
go:GetScript("OnMouseDown")(go)
local e=ad("New Wind",15000,0,"P1:4:6:7")
W.Draw()
click(go)
assert(W.view=="choices" and p.cards[2].d==e and not Z.ride)
click(go)
assert(W.quote==e and W.quoteMode=="fastest" and W.view=="trip" and not Z.ride)
click(W.trip.back)
assert(W.view=="choices")
click(go)
click(W.trip.compare)
click(W.compare.picks)
click(p.limits)
click(W.compare.back)
assert(W.view=="trip","compare/choice loop")
click(W.trip.back)
click(go)
assert(W.view=="trip" and W.trip.detail:GetText():find("6s"))
-- A new queue arrives between the last redraw and mouse-up on the quote.
W.trip.book:GetScript("OnMouseDown")(W.trip.book)
ad("New Wind",15000,3,"P1:4:6:7")
click(W.trip.book)
assert(not Z.ride and W.trip.alternative:IsVisible() and W.trip.alternative.d==c)
click(W.trip.alternative.go)
assert(W.quote==c and W.quoteMode=="fastest")
click(W.trip.book)
assert(Z.ride and Z.ride.mode=="fastest" and #M.chat==1)
M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("N",Z.ride.id,"busy"),"WHISPER",c.addr)
M.advance(1)
assert(not Z.ride and W.trip.alternative.d==b and Z.summary.mode=="fastest" and #M.chat==1)
W.OpenChoices("Undercity")
M.advance(46)
assert(not Z.WaitText(b) and not p.report.fastest and p.cards[2].mode=="line")
local count=#M.frames
for i=1,20 do W.DrawChoices() end
assert(#M.frames==count and not Z.ride and #M.chat==1)
ad("Near Entrance",2000,0,nil,nil,nil,"Blackrock Depths")
local exact=ad("At Entrance",9900,1,nil,nil,nil,"BRD entrance")
local doors=Z.RideChoices("BRD")
assert(doors.open==1 and doors.cheapest==exact and doors.line==exact)
local market=Z.Market("BRD")
assert(market.count==2 and market.exact.count==1 and market.exact.median==9900)
-- Pace needs three recent consistent intervals from a single busy shift.
local t=GetTime()
GetTime=function() return t end
local D=Z.drive
D.active,D.shift=true,{}
for i=1,3 do
    Z.RecordRitual({shift=D.shift,joinedForLine=0})
    assert(not Z.RitualPace())
    t=t+12
end
Z.RecordRitual({shift=D.shift,joinedForLine=0})
assert(Z.RitualPace()=="P1:3:12:12")
M.combat=true
assert(not Z.RitualPace())
M.combat=false
t=t+20
assert(not Z.RitualPace())
print("Passed pick priorities, price eligibility, timing evidence, quote races, back navigation and fallback.")
