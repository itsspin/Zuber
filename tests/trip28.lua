-- Simulate missing, repeated and reordered game and addon events on a rider.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local name,key,alt="Azure Light","azure light","Moon Sky"
local who,left,answer
C_SummonInfo={
    ConfirmSummon=function() error("Never accept a summon in an addon") end,
    GetSummonConfirmSummoner=function() return who end,
    GetSummonConfirmTimeLeft=function() return left end,
}
function hooksecurefunc(owner,method,callback)
    if owner==C_SummonInfo and method=="ConfirmSummon" then answer=callback end
end
function GetPlayerTradeMoney() return M.given end
function GetTargetTradeMoney() return 0 end
function InitiateTrade(unit) M.trading=unit end
ERR_TRADE_COMPLETE="Trade complete."
local Z=M.load()
M.login()
local W,n=Z.ui,0
local function check(ok,msg) assert(ok,msg) n=n+1 end
local function send(kind,...)
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode(kind,...),"WHISPER",name)
end
local function count(kind)
    local total=0
    for _,p in ipairs(M.sent) do
        if p.text:sub(1,3)==kind.."~1" then total=total+1 end
    end
    return total
end
local function advert(x)
    local f={"Ironforge",1455,x or 500,520,15000,"","open",3,2,"A",Z.VERSION}
    f[17],f[29],f[40]=alt,Z.World(),"Z1"
    send("D",unpack(f,1,40))
    return assert(Z.rows[key])
end
local function book()
    M.group,M.map,M.x,M.y={},1453,.41,.58
    M.advance(6)
    assert(Z.Request(advert()))
    return Z.ride
end
local function trade(partner)
    M.npc,M.given=partner,Z.ride.price
    M.event("TRADE_SHOW")
end
local function success()
    M.event("UI_INFO_MESSAGE",1,ERR_TRADE_COMPLETE)
end

M.advance(15)
local quote=advert()
advert(508)
check(Z.QuoteValid(quote),"slight movement within the landing radius remains eligible")
advert(705)
check(not Z.Request(quote) and count("R")==0,"review a distant move on the same map before sending")
local r=book()
M.group={"Unknown"}
M.event("GROUP_JOINED")
M.advance(9)
check(not r.joined and count("R")==1,"do not resend a booking in a group with unresolved names")
M.group={name}
M.advance(2)
check(r.joined and r.state=="invited" and count("R")==1,"late group names suppress the booking retry")
Z.Cancel()

r=book()
send("A",r.id,15000,10)
M.advance(20)
send("A",r.id,15000,10)
M.advance(6)
check(Z.CheckInLine(r),"duplicate acceptance does not postpone the missing invitation reminder")
M.group={name}
M.event("GROUP_ROSTER_UPDATE")
send("S",r.id,"portal")
M.advance(10)
send("S",r.id,"summoning")
M.advance(11)
check(r.noPrompt and count("V")==1,"an old cast stage cannot reset a newer portal timer")
send("S",r.id,"summoning",alt)
check(r.caster=="moon sky" and r.state=="summoning" and not r.noPrompt,"a new attempt may specify a new caster")
send("S",r.id,"portal")
M.advance(19)
M.group={name,alt}
M.event("CONFIRM_SUMMON")
send("S",r.id,"failed")
send("N",r.id,"busy")
send("S",r.id,"done")
M.advance(2)
check(Z.ride==r and r.pending and count("V")==1,"unresolved game prompt survives racing driver messages without a false retry")
who,left=alt,120
M.advance(1.5)
check(r.summoner=="moon sky" and Z.aura:IsVisible(),"real prompt still resolves")
M.advance(95)
answer()
left=0
Z.SaveRide()
check(Z.char.resume.acceptedAt==GetServerTime(),"recovery clock starts on acceptance, not when the prompt appeared")
Z.ride=nil
Z.RestoreRide()
r=Z.ride
check(r and r.acceptedSummon and r.summoner=="moon sky" and count("Y")==1,"late acceptance survives reconnect without a second acknowledgement")
M.map,M.x,M.y=1455,.50,.52
M.event("PLAYER_ENTERING_WORLD")
check(r.landed and Z.Trader(r)=="moon sky","arrival keeps the verified alternate")
trade(name)
check(not Z.trade.matched and W.toast.note:GetText():find(alt),"another party member cannot replace the named payee")
M.group={name}
M.event("GROUP_ROSTER_UPDATE")
M.event("TRADE_MONEY_CHANGED")
check(not Z.trade.matched,"the payee cannot switch midway through a trade")
success()
check(Z.db.pass.count==0,"a different recipient earns no credit")
trade(alt)
check(not Z.trade.matched and W.toast.note:GetText():find(name),"departed alternate cannot silently redirect a trade")
M.event("TRADE_REQUEST_CANCEL")
trade(name)
M.event("TRADE_CLOSED")
check(not Z.OpenTrade(key) and not M.trading,"block a second payment while a covered trade awaits its result")
send("S",r.id,"paid")
success()
success()
check(Z.db.pass.count==1 and Z.summary.receipt and r.traded,"driver acknowledgement and repeated success issue one receipt")
check(Z.Rate(5) and not Z.Rate(2) and count("T")==1,"receipt can only be rated once")

r=book()
M.group={name}
who,left=name,60
M.event("CONFIRM_SUMMON")
check(r.joined and r.summonAt,"a genuine prompt can precede both the roster update and the first rider tick")
M.event("CANCEL_SUMMON")
r.addr=name.."-CAMWOW7001"
who=name.."-CAMWOW7002"
M.event("CONFIRM_SUMMON")
check(not r.summonAt and not Z.aura:IsVisible(),"conflicting explicit realm suffixes do not match")
r.addr=name
send("S",r.id,"arrived")
W.Show("trip")
W.trip.manual:Click()
M.advance(1)
send("A",r.id,10000,5)
W.trip.manual:Click()
check(not r.receipt and r.price==10000 and r.askPaid==GetTime(),"changed amount requires a fresh confirmation")
M.advance(1)
trade(name)
M.event("TRADE_REQUEST_CANCEL")
W.Show("trip")
W.trip.manual:Click()
check(not r.receipt and r.askPaid==GetTime(),"manual confirmation cannot carry across a cancelled trade")
M.advance(1)
W.trip.manual:Click()
check(r.receipt.manual and r.receipt.price==10000 and Z.db.pass.count==2,"two fresh clicks record the revised amount once")

r=book()
send("S",r.id,"arrived")
trade(nil)
send("A",r.id,10000,0)
M.npc=name
M.advance(.6)
check(Z.trade.changedFare and Z.trade.quote==15000 and not W.toast.fare:IsVisible(),"late partner resolution cannot relabel a price cut as a tip")
success()
check(not r.receipt and not r.tip,"stale fare earns neither a receipt nor a tip")
trade(name)
Z.Cancel()
check(not Z.trade and not W.toast.fare:IsVisible(),"ending the booking clears the old fare display")
success()
check(Z.db.pass.count==2 and not Z.summary.receipt,"late trade success cannot revive a cancelled ride")

r=book()
M.group={name}
M.event("GROUP_ROSTER_UPDATE")
send("S",r.id,"gift")
who=nil
M.event("CONFIRM_SUMMON")
who="Other Driver"
answer()
M.advance(1)
check(not r.pending and not r.summonAt and count("Y")==1,"unrelated quick acceptance is ignored")
who=nil
M.event("CONFIRM_SUMMON")
who=name
answer()
M.advance(2)
check(r.acceptedSummon and not Z.aura:IsVisible() and count("Y")==2,"a name resolved at acceptance is verified immediately without replaying the aura")
send("S",r.id,"arrived")
send("S",r.id,"done")
check(Z.ride==r and not r.receipt,"the driver cannot close an accepted free ride while the rider is still loading")
M.map,M.x,M.y=1455,.50,.52
M.event("PLAYER_ENTERING_WORLD")
check(r.landed and count("L")==2 and r.receipt.price==0,"a fast acceptance still tracks the landing and confirms the free ride")
print(("Passed %d booking, prompt recovery, trade and receipt checks under %s"):format(n,_VERSION))
