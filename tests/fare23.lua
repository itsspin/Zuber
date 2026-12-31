local M=dofile("tests/Client.lua")
ZuberCharacter={fareLimit="broken"}
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui
assert(not Z.char.fareLimit)
for _,n in ipairs({0,1,110,7000,9009,10000,10100,99999999}) do
    assert(Z.ParseGold(Z.GoldInput(n))==n)
end
for _,s in ipairs({"","-1",".","12.34567","10000","1.2.3","1e3","1g"}) do assert(not Z.ParseGold(s)) end
assert(Z.ParseGold(".50")==5000)
local function ad(name,fare,queue,score,state)
    local f={"Undercity",1458,513,622,fare,"",state or "open",3,8,"A","2.3.0"}
    f[13],f[29],f[32],f[40]=queue or 0,"F","F7001",score or "Z1"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
    return Z.rows[Z.Key(name)]
end
local a=ad("Low Fare",9500,5)
local b=ad("Quick Trip",10000)
ad("Price High",50000)
ad("Rating Alert",1200,1,"Z1:130:20")
ad("Closed Line",5000,2,nil,"busy")
local report=Z.Compare("Undercity")
assert(report.best==a and report.busy==1 and report.risk==1 and report.open==3 and report.options[2]==b)
Z.db.lowestMatch=false
assert(Z.Match("UC")==b and Z.Match("UC",nil,nil,true)==a)
local reads=0
local wallet=GetMoney
GetMoney=function() reads=reads+1 return 9500 end
assert(Z.Match("UC")==a and reads==1,"balanced matching skipped an affordable fare or checked funds per listing")
GetMoney=wallet
Z.db.lowestMatch=true
W.Show("find")
W.SelectSpot("Undercity")
W.match.go:Click()
assert(W.quote==a and W.trip.compare:IsVisible())
W.trip.compare:Click()
local p=W.compare
local count=#M.sent
assert(p:IsVisible() and p.rows[1].d==a and p.rows[2].d==b)
p.amount:SetText("0.95")
p.save:Click()
assert(Z.char.fareLimit==9500 and Z.Compare("UC").over==2)
assert(not p.rows[2]:IsVisible() and not Z.Request(b))
p.amount:SetText("1e3")
p.save:Click()
assert(Z.char.fareLimit==9500)
p.amount:SetText("0")
p.save:Click()
assert(not Z.Match("UC") and not Z.Request(a) and p.empty:IsVisible())
assert(#M.sent==count and #M.chat==0 and not Z.ride)
assert(Z.Watch("Undercity"))
ad("Offer Change",6000)
assert(Z.net.watch)
ad("Offer Change",0)
assert(not Z.net.watch and Z.Match("UC").price==0)
p.clear:Click()
p.back:Click()
assert(W.view=="trip" and W.quote==a and not Z.char.fareLimit)
M.money=5
W.Draw()
count=#M.sent
assert(not W.trip.book:IsEnabled() and W.trip.info:GetText():find("more"))
assert(not Z.Request(a) and #M.sent==count and #M.chat==0 and not Z.ride)
assert(Z.FareCheck(0) and Z.FareCheck(9500,9500))
GetMoney=function() error("unavailable") end
assert(select(3,Z.FareCheck(9500))=="unknown")
GetMoney=function() return 9500 end
W.Draw()
assert(W.trip.book:IsEnabled())
M.advance(4)
W.trip.compare:Click()
local row=p.rows[1]
row.review:GetScript("OnMouseDown")(row.review)
ad("Offer Change",12000)
W.Draw()
row.review:Click()
assert(W.view=="compare" and not Z.ride,"click rebound to a different driver")
p.back:Click()
assert(Z.Request(a))
local r=Z.ride
M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("S",r.id,"arrived"),"WHISPER",a.addr)
M.npc="Wrong Name"
M.event("TRADE_SHOW")
assert(W.toast.note:GetText():find("Low Fare") and not Z.trade.matched)
M.event("TRADE_CLOSED")
M.advance(3)
M.npc="Low Fare"
function GetPlayerTradeMoney() return 950000 end
function GetTargetTradeMoney() return 0 end
M.event("TRADE_SHOW")
assert(W.toast.fare.note:GetText()=="Check gold vs silver")
function GetPlayerTradeMoney() return 10450 end
M.event("TRADE_MONEY_CHANGED")
assert(W.toast.fare.note:GetText():find("Tip"))
print("Passed private budgets, transparent matching, free openings, quote locking, wallet and trade warnings.")
