-- Load a fresh client after logout with only the saved variables and mock
-- game state carried over. No timers, live ads, or UI objects survive.
local M,Z,W
local n=0
local name,key="Azure Light","azure light"
local who,left,answer
local function check(ok,why) assert(ok,why) n=n+1 end
local function start(group,clock,customize)
    if M then
        for _,f in ipairs(M.frames) do
            if f.name and _G[f.name]==f then _G[f.name]=nil end
        end
    end
    M=dofile("tests/Client.lua")
    M.group=group or {}
    M.serverStart=clock or M.serverStart
    if customize then customize() end
    C_SummonInfo={
        ConfirmSummon=function() error("never accept automatically") end,
        GetSummonConfirmSummoner=function() return who end,
        GetSummonConfirmTimeLeft=function() return left end,
    }
    function hooksecurefunc(owner,method,callback)
        if owner==C_SummonInfo and method=="ConfirmSummon" then answer=callback end
    end
    Z=M.load()
    W=Z.ui
    M.login()
end
local function reload(group,delta,customize)
    M.event("PLAYER_LOGOUT")
    local clock=GetServerTime()
    start(group,clock+(delta or 3),customize)
end
local function send(kind,...)
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode(kind,...),"WHISPER",name)
end
local function request()
    M.group={}
    M.advance(6)
    local f={"Ironforge",1455,500,520,15000,"","open",3,2,"A"}
    f[29],f[40]=Z.World(),"Z1"
    send("D",unpack(f,1,40))
    assert(Z.Request(Z.rows[key]))
    return Z.ride
end
local function join()
    local r=request()
    send("A",r.id,12500,20)
    send("S",r.id,"invited")
    M.group={name}
    M.event("GROUP_ROSTER_UPDATE")
    M.advance(3)
    return r
end
local function quiet()
    return #M.sent==0 and #M.chat==0 and #M.invites==0 and not Z.trade
end
start()
local r=join()
r.saved=true
reload({name})
check(Z.ride and Z.ride.restored and Z.ride.id==r.id and Z.ride.joined and Z.ride.state=="invited","live ride resumes with the original group")
check(Z.ride.price==12500 and Z.ride.d.price==15000 and Z.ride.d.dest=="Ironforge" and Z.ride.d.reviews,"restore actual fare, location and feedback support")
check(Z.ride.saved and not Z.char.resume and not next(Z.rows) and W.tracker:IsVisible(),"single-use recovery keeps the saved filter without publishing old ads")
W.tracker:Click()
check(W.view=="trip" and W.trip.price:GetText()=="1g 25s" and W.trip.back:IsVisible(),"tracker opens usable trip")
M.event("PLAYER_ENTERING_WORLD")
M.advance(10)
check(quiet() and not Z.ride.body and not Z.db.pass.history[1],"no replay or automatic payment")
send("S","WrongX","arrived")
check(Z.ride.state=="invited","reject stages for a different request")
send("S",r.id,"portal")
who,left=name,30
M.event("CONFIRM_SUMMON")
reload({name})
check(quiet() and Z.ride.summonAt and Z.aura:IsVisible(),"active matching game prompt resumes")
answer()
check(#M.sent==1 and M.sent[1].text==Z.Encode("Y",r.id),"manual answer acknowledged once")
who,left=nil,0
reload({name})
check(quiet() and Z.ride.acceptedSummon and not Z.aura,"in-transit receipt never replays a confirmation")
M.map,M.x,M.y=1455,.5,.52
M.event("PLAYER_ENTERING_WORLD")
check(Z.ride.landed and #M.sent==1 and M.sent[1].text==Z.Encode("L",r.id),"destination verified after reload")
reload({name},3,function() M.map,M.x,M.y=1455,.5,.52 end)
check(quiet() and Z.ride.landed and Z.ride.state=="arrived","landing notification is not repeated")
M.npc=name
function GetPlayerTradeMoney() return 12500 end
function GetTargetTradeMoney() return 0 end
M.event("TRADE_SHOW")
check(Z.trade.covered,"matching new trade still works")
reload({})
check(quiet() and not Z.ride and not Z.summary.receipt and Z.summary.trip.state=="arrived","interrupted trade is unresolved")
M.event("UI_INFO_MESSAGE",1,"Trade complete.")
check(Z.db.pass.count==0 and not Z.trade,"stale trade event cannot issue a receipt")
M.npc=name
M.event("TRADE_SHOW")
check(not Z.trade,"a new trade cannot settle an interrupted trade")
W.tracker:Click()
check(W.trip.manual:IsVisible() and W.trip.book.label:GetText()=="Find a ride","review screen avoids another payment")
W.trip.manual:Click()
check(not Z.summary.receipt,"manual payment still needs a second confirmation")
M.advance(1)
W.trip.manual:Click()
check(Z.db.pass.count==1 and Z.summary.receipt.manual and #Z.char.pendingRatings==1,"manual completion issues one receipt")
local _,reliability=Z.Reliability(key)
check(reliability and reliability.arrived==1 and #Z.char.rideOutcomes==1,"reload and manual confirmation record only a single arrival")
reload({})
check(quiet() and Z.summary and Z.summary.receipt==Z.db.pass.history[1] and Z.db.pass.count==1 and #Z.char.pendingRatings==1,"unrated receipt survives without duplicating credit")
W.tracker:Click()
W.trip.stars[4]:Click()
check(#M.sent==1 and M.sent[1].text==Z.Encode("T",r.id,4) and Z.db.pass.history[1].stars==4,"click rates the original booking")
reload({})
check(quiet() and not Z.summary and not Z.ride and Z.db.pass.count==1,"rated receipt does not reappear")

join()
reload({})
M.advance(2)
check(not Z.ride,"defer until a roster appears")
M.group={name}
M.advance(2)
check(quiet() and Z.ride and Z.ride.joined,"late roster can restore one ride")
reload({"Other Person"})
M.advance(6)
check(quiet() and not Z.ride and not Z.summary,"unrelated group is not a match")
request()
reload({})
M.advance(12)
check(quiet() and not Z.ride,"orphaned request never resubmitted")
join()
reload({name},121)
check(quiet() and not Z.ride,"stale save rejected")
join()
reload({name},3,function() M.player="Other Rider" end)
check(quiet() and not Z.ride,"mismatched character rejected")
join()
reload({name},3,function() ZuberCharacter.resume.price=80000 end)
check(quiet() and not Z.ride,"price above quote rejected")
join()
reload({name},3,function() ZuberCharacter.resume.wire="Invalid|c010101" end)
check(quiet() and not Z.ride,"unsafe labels rejected")
join()
reload({name},3,function() ZuberCharacter.resume.driver="Player-7001-0000DADE" end)
check(quiet() and not Z.ride,"same driver name but different GUID rejected")
join()
reload({name},3,function() C_AddOns={IsAddOnLoaded=function() return true end} end)
check(quiet() and not Z.ride,"no recovery while another manager is active")
C_AddOns=nil
local a=join()
send("S",a.id,"portal")
who,left="Strange Caster",33
reload({name})
check(quiet() and not Z.aura and not Z.ride.summonAt,"wrong game prompt cannot trigger the effect")
Z.Cancel()
reload({name})
check(quiet() and not Z.ride,"cancelled ride cannot revive")
who,left=nil,0
join()
reload({name},3,function()
    M.realm=""
    local original=UnitGUID
    UnitGUID=function(unit) if GetTime()>1 then return original(unit) end end
end)
check(not Z.ride,"wait for unknown realm and player GUID")
M.realm="CAMWOW US1 Realm 1 PvE"
M.advance(3)
check(quiet() and Z.ride and Z.ride.joined,"late realm and player identity support a safe resume")
reload({name},3,function() M.realm="CAMWOW EU1 Realm 1 PvE" end)
check(quiet() and not Z.ride,"different realm rejected")
local tradeRide=join()
send("S",tradeRide.id,"arrived")
M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("T",tradeRide.id,5),"WHISPER",name)
reload({name},3,function() M.realm="CAMWOW EU1 Realm 1 PvE" end)
check(quiet() and Z.ride and Z.ride.review==5 and not Z.char.riderRatings,"feedback held across reload without premature credit")
M.npc=name
M.event("TRADE_SHOW")
M.event("UI_INFO_MESSAGE",1,"Trade complete.")
check(Z.char.riderRatings.count==1 and Z.db.pass.count==2,"verified new trade after recovery credits pending review and receipt")
reload({},3,function()
    M.realm="CAMWOW EU1 Realm 1 PvE"
    ZuberDB.pass.history[1].stars=4
end)
check(quiet() and not Z.summary and Z.db.pass.count==2,"a separately rated receipt cannot be rated again")
print(("Passed %d reload and reconnect checks under %s"):format(n,_VERSION))
