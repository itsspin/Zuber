-- Delayed summon prompts, payment identities and recovery across loading screens.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local name,key,alt="Azure Light","azure light","Moon Sky"
local who,left,answer
C_SummonInfo={
    ConfirmSummon=function() error("Never accept in an addon") end,
    GetSummonConfirmSummoner=function() return who end,
    GetSummonConfirmTimeLeft=function() return left end,
}
function hooksecurefunc(owner,method,callback)
    if owner==C_SummonInfo and method=="ConfirmSummon" then answer=callback end
end
function GetPlayerTradeMoney() return M.given end
function GetTargetTradeMoney() return M.received or 0 end
function InitiateTrade(unit) M.trading=unit end
local originalGUID,alias=UnitGUID,nil
function UnitGUID(unit) return unit==alias and "Player-7001-0000DEAD" or originalGUID(unit) end
local Z=M.load()
M.login()
M.advance(15)
local W,n=Z.ui,0
local function check(ok,msg) assert(ok,msg) n=n+1 end
local function send(kind,...)
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode(kind,...),"WHISPER",name)
end
local function book()
    M.group,M.map,M.x,M.y={},1453,.41,.58
    M.advance(6)
    local f={"Ironforge",1455,500,520,15000,"","open",3,2,"A",Z.VERSION}
    f[17],f[29],f[40]=alt,Z.World(),"Z1"
    send("D",unpack(f,1,40))
    assert(Z.Request(assert(Z.rows[key])))
    M.group={name}
    M.event("GROUP_ROSTER_UPDATE")
    return Z.ride
end
local function prompt(caster)
    who,left=caster,90
    M.event("CONFIRM_SUMMON")
end
local function arrive()
    M.map,M.x,M.y=1455,.50,.52
    M.event("PLAYER_ENTERING_WORLD")
end
local function trade(peer,given,received)
    M.npc,M.given,M.received=peer,given,received
    M.event("TRADE_SHOW")
end
local function success()
    M.event("UI_INFO_MESSAGE",0,"Trade complete.")
end

local originalName=UnitName
function UnitName(unit)
    if unit=="sample" then return name,"CAMWOW7001" end
    return originalName(unit)
end
local user,full=Z.UnitIdentity("sample")
check(user==key and full==name.."-CAMWOW7001" and select("#",Z.UnitKey("sample"))==1,
    "realm returned separately retains both address and single key lookup")
M.npc=name
check(select(2,Z.UnitIdentity("npc"))==name,"split surnames remain part of the name")
UnitName=originalName
local r=book()
M.group[2]="Unknown"
send("S",r.id,"portal",alt)
prompt(alt)
check(r.pending and not r.summoner,"defer a known alternate until group membership resolves")
M.group[2]=alt
M.event("GROUP_ROSTER_UPDATE")
M.advance(1.5)
check(r.summoner=="moon sky" and Z.aura:IsVisible(),"late group name recovers the active prompt")
M.event("CANCEL_SUMMON")
M.group[2]="Unknown"
prompt(alt)
who=name
M.advance(1.5)
check(not r.pending and not r.summonAt,"a different name cannot take over a pending prompt")
prompt(alt)
M.group[2]=alt
left=0
M.advance(1.5)
check(not r.pending and not r.summonAt,"a closed prompt cannot start the aura")
M.group[2]="Unknown"
prompt(alt.."-CAMWOW7001")
who=alt
M.group[2]=alt.."-CAMWOW7002"
M.advance(1.5)
check(not r.pending and not r.summonAt,"an intervening short name cannot erase a realm conflict")
M.group[2]=alt
prompt(alt)
answer()
left=0
alias="party2"
function CheckInteractDistance() return true end
M.map=1454
M.event("ZONE_CHANGED_NEW_AREA")
check(not r.landed,"a replaced party unit cannot verify landing in the wrong zone")
CheckInteractDistance=nil
alias=nil
arrive()
check(r.landed and Z.Trader(r)=="moon sky","verified alternate is the recipient")
alias="party2"
check(not Z.OpenTrade("moon sky") and not M.trading,"same name with a different GUID cannot receive a trade")
alias="npc"
trade(alt,r.price)
check(Z.trade.invalid and W.toast.title:GetText()=="Check trade partner","changed GUID rejected for a trade started in game")
success()
check(not r.receipt,"identity mismatch cannot credit the fare")
alias=nil
trade(alt,r.price)
M.npc="Unknown"
M.event("TRADE_MONEY_CHANGED")
check(not Z.trade.covered and not Z.trade.matched,"an unavailable partner cannot retain a matched amount")
M.npc=alt
M.advance(.3)
check(Z.trade.matched and Z.trade.covered,"temporary missing name recovers without a new offer")
M.event("TRADE_CLOSED")
trade(alt,r.price+5000)
success()
check(not r.receipt and not r.traded and not Z.trade,"a delayed success cannot settle an open replacement trade")
Z.SaveRide()
Z.ride=nil
M.group={name}
Z.RestoreRide()
M.advance(6)
check(not Z.ride and Z.summary.reviewOnly and not Z.summary.receipt,"missing caster after landing can only reopen manual review")
trade(name,r.price)
check(not Z.trade,"do not redirect a recovered payment to the dispatcher")
W.Show("trip")
check(W.trip.manual:IsVisible() and W.trip.book.label:GetText()=="Find a ride","the review cannot open a new trade")

r=book()
r.addr=name.."-CAMWOW7001"
send("S",r.id,"arrived")
trade(name.."-CAMWOW7002",r.price)
check(Z.trade.invalid and not W.toast.fare:IsVisible(),"different explicit realms never satisfy a matching short name")
success()
trade(name,r.price)
check(Z.trade.covered,"an omitted suffix can still identify the expected character")
M.npc=name.."-CAMWOW7002"
M.event("TRADE_UPDATE")
success()
check(not r.receipt,"later conflicting explicit identity invalidates the trade")
trade(name,r.price)
M.npc="Wrong Player"
M.event("TRADE_CLOSED")
success()
check(not r.receipt,"a changed partner at close invalidates the last matching amount")
trade(name,r.price)
M.npc="Unknown"
M.event("TRADE_UPDATE")
success()
check(not r.receipt,"unresolved identity at last update earns no receipt")
trade(name,r.price)
M.npc=nil
M.event("TRADE_CLOSED")
success()
check(r.receipt and Z.db.pass.count==1,"normal token removal at closure leaves the captured trade intact")
Z.Cancel()

r=book()
send("S",r.id,"gift")
prompt(name)
send("T",r.id,2)
check(not r.review,"no early score before a genuine acceptance")
answer()
left=0
send("T",r.id,5)
send("T",r.id,4)
check(r.review==5 and not Z.Received("rider"),"one free-ride review is held during travel")
arrive()
send("T",r.id,1)
check(r.receipt and r.receipt.price==0 and Z.Received("rider")==5 and select(2,Z.Received("rider"))==1,
    "the free receipt credits the held review once")
r=book()
prompt(name)
left=0
M.advance(2)
check(r.promptClosedAt and not r.acceptedSummon,"timer-only client starts an arrival grace period")
-- Simulate a loading screen with no timer tick before the zone event.
r.promptClosedAt=r.promptClosedAt-10
arrive()
check(r.landed and r.state=="arrived","observe verified travel before expiring a silent prompt")
M.group={}
M.event("GROUP_LEFT")
Z.SaveRide()
Z.ride=nil
Z.RestoreRide()
M.advance(6)
check(not Z.ride and Z.summary.reviewOnly and not Z.summary.receipt and Z.db.pass.count==2,
    "disbanding after a real landing preserves a payment check without awarding credit")

Z.summary=nil
M.advance(6)
assert(Z.StartDrive("Ironforge",15000))
Z.char.autoInvite=false
for i,peer in ipairs({"Ash Wind","Oak Cloud"}) do
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("R","Pilot"..string.char(64+i),Z.drive.dest,15000),"WHISPER",peer)
    Z.drive.queue[i].state="arrived"
end
local a,b=unpack(Z.drive.queue)
trade(a.name,0,a.price)
M.event("TRADE_CLOSED")
check(not Z.OpenTrade(b.key),"hold new trades until a previous covered result resolves")
trade(b.name,0,b.price)
M.event("TRADE_CLOSED")
success()
check(a.live and b.live and Z.drive.shift.count==0,"an ambiguous outcome cannot credit the next rider")
trade(a.name,0,a.price)
success()
check(not a.live and b.live and Z.drive.shift.count==1,"a separate matching trade still settles normally")
print(("Passed %d delayed prompt, payment identity and reconnect checks under %s"):format(n,_VERSION))
