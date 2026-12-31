-- Verification is local evidence. Private feedback and public aggregates
-- cannot substitute for a landing and, on a paid ride, a game trade.
local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui
local name="Aurora Isle"
local function tell(text)
    M.event("CHAT_MSG_ADDON","ZUBER",text,"WHISPER",name)
end
local function ad(price)
    local f={"Ironforge",1455,500,520,price,"","open",3,5,"A",Z.VERSION}
    f[13],f[22],f[29],f[32],f[40]=0,765,"F","F7001","Z1:485:80"
    tell(Z.Encode("D",unpack(f,1,40)))
    return Z.rows[Z.Key(name)]
end
local function book(price)
    M.map,M.x,M.y,M.group=1453,.43,.55,{}
    M.advance(3)
    local d=ad(price)
    assert(Z.Request(d))
    local r=Z.ride
    tell(Z.Encode("S",r.id,"invited"))
    M.group={name}
    M.event("GROUP_ROSTER_UPDATE")
    assert(r.joined)
    return r
end
C_SummonInfo={GetSummonConfirmSummoner=function() return name end}
local function land(price)
    local r=book(price)
    tell(Z.Encode("S",r.id,"summoning"))
    M.event("CONFIRM_SUMMON")
    M.advance(1.5)
    assert(r.summonAt)
    M.map,M.x,M.y=1455,.50,.52
    M.event("PLAYER_ENTERING_WORLD",false,false)
    assert(r.landed)
    return r
end
function GetPlayerTradeMoney() return M.paid end
function GetTargetTradeMoney() return 0 end
ERR_TRADE_COMPLETE="Trade complete."
local function trade(who,amount)
    M.npc,M.paid=who,amount
    M.event("TRADE_SHOW")
    M.event("TRADE_MONEY_CHANGED")
    M.event("TRADE_CLOSED")
    M.event("UI_INFO_MESSAGE",1,ERR_TRADE_COMPLETE)
end
W.Show("find")
local d=ad(10000)
assert(d.landings==765 and d.reported==4.85 and Z.VerifiedTrips(d)==0)
local first=book(10000)
tell(Z.Encode("S",first.id,"arrived"))
assert(Z.VerifiedTrips(d)==0)
assert(Z.Complete(first,true))
assert(Z.Rate(4))
assert(not first.receipt.verified and Z.VerifiedTrips(d)==0)
local paid=land(10000)
trade("Somebody Else",10000)
trade(name,9000)
assert(Z.ride==paid and not paid.receipt and Z.VerifiedTrips(d)==0)
trade(name,11000)
assert(not Z.ride and paid.receipt.verified=="trade" and Z.VerifiedTrips(d)==1)
M.event("UI_INFO_MESSAGE",1,ERR_TRADE_COMPLETE)
assert(Z.VerifiedTrips(d)==1)
local free=land(0)
assert(not Z.ride and free.receipt.verified=="free" and Z.VerifiedTrips(d)==2)
local third=land(8500)
assert(Z.Complete(third,true) and not third.receipt.verified and Z.VerifiedTrips(d)==2)
assert(Z.VerifiedTrips({addr=name,key=d.key,node=7002,world=d.world})==0)
assert(Z.VerifiedTrips({addr=name,key=d.key,node=d.node,world="E"})==0)
assert(Z.VerifiedTrips({addr=name,key=d.key,node=d.node,world=""})==0)
W.Show("find")
local b=W.rows[1]
b:GetScript("OnEnter")(b)
local p=W.ratingCard
assert(p:IsVisible() and p.proof:GetText():find("2 trips") and p.history:GetText():find("With you"))
assert(p.shared.bar.score==4.85 and p.personal.bar.score==4)
assert(Z.Received("rider")==nil)
assert(Z.ShareScore("driver")=="Z1","proof counts must stay local")
-- Driver-side receipts distinguish actual trades from manual settlement.
local function testFare(traded,amount)
    local row={completed=true,name=name,addr=name,key=d.key,price=10000,amount=amount,traded=traded,dest=d.dest}
    Z.RecordFare(row)
    return row
end
local rider=testFare(nil,10000)
assert(Z.VerifiedFares(rider)==0)
testFare(true,8500)
assert(Z.VerifiedFares(rider)==0)
testFare(true,10500)
assert(Z.VerifiedFares(rider)==1)
print("Passed real mock summon and trade events, separate ratings, free and paid proof, manual and partial exclusions, realm scope and duplicate events.")
