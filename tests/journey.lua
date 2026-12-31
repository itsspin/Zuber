local M=dofile("tests/Client.lua")
local Z=M.load("Zuber")
M.login()
M.advance(15)
local W, checks = Z.ui,0
local function check(condition,why)
    assert(condition,why)
    checks=checks+1
end
local function message(text)
    M.event("CHAT_MSG_ADDON","WUBER",text,"WHISPER","Aster Star")
end
local function stage(what)
    message(Z.Encode("S",Z.ride.id,what))
end
local function book()
    M.group,M.map,M.x,M.y={},1453,.47,.58
    M.advance(5)
    message("D~1~Ironforge~1455~500~520~25000~~open~3~2~A~~~~~~~Moon Sky")
    W.Show("find")
    W.rows[1].book:Click()
    W.trip.book:Click()
    assert(Z.ride)
    M.group={"Aster Star","Moon Sky"}
    M.event("GROUP_ROSTER_UPDATE")
end
local function finish()
    M.event("TRADE_CLOSED")
    M.event("TRADE_CLOSED")
    M.event("UI_INFO_MESSAGE",1,ERR_TRADE_COMPLETE)
end
ERR_TRADE_COMPLETE="Échange terminé."
ERR_TRADE_CANCELLED="Échange annulé."
function GetPlayerTradeMoney() return M.given end
function GetTargetTradeMoney() return M.received end
function InitiateTrade(unit) M.trading=unit end
C_SummonInfo={GetSummonConfirmSummoner=function() return M.who end}
local function trade(person,given,received)
    M.npc,M.given,M.received=person,given,received
    M.event("TRADE_SHOW")
    M.event("TRADE_MONEY_CHANGED")
end
check(Z.char.autoInvite,"auto-invite defaults on for new shifts")
W.Show("drive")
W.setup.auto:Click()
check(not Z.char.autoInvite,"disable automatic invites")
W.setup.auto:Click()
check(Z.char.autoInvite,"restore automatic invites")
W.Show("find")
M.advance(24)
local public="Q~1~~~~~~~Zuber-"..Z.VERSION.."~~F7001"
local seen={}
for _,packet in ipairs(M.sent) do if packet.text==public then seen[packet.target]=true end end
check(Z.net.shared==2 and seen[M.channels.WuberRideA] and seen[M.channels.WuberLiftA],
    "shared discovery checks each faction route once")
M.advance(50)
local questions,legacy=#M.sent,0
for _,packet in ipairs(M.sent) do
    if packet.target==M.channels.WuberNet and packet.text==public then legacy=legacy+1 end
    check(packet.distribution=="CHANNEL" and (packet.text==public or packet.text:match("~%a%a%a%a~F7001$")),
        "only public queries or quick private reply requests")
end
check(legacy==1 and Z.net.shared==3,"one legacy fallback when no drivers answer")
check(questions==12 and Z.net.nativeQueries==1 and Z.net.alternates==3 and Z.net.stops==4 and Z.net.quiet and not Z.net.searching,
    "one bounded search on a quiet board")
M.advance(35)
check(#M.sent==questions,"no repeated public polling")
book()
check(Z.net.directAds==1 and Z.ride.joined,"direct beacon and actual join")
message(Z.Encode("A",Z.ride.id,15000,5))
check(Z.ride.price==15000 and Z.ride.state=="invited","late acceptance lowers fare without state regression")
stage("summoning")
check(W.toast:IsVisible() and W.toast.title:GetText()=="Summoning started","cast display")
stage("portal")
check(not Z.aura,"remote packet alone cannot play aura")
M.who="Stranger"
M.event("CONFIRM_SUMMON")
check(not Z.aura and not Z.ride.summoner,"unrelated summon ignored")
M.who=""
M.event("CONFIRM_SUMMON")
M.event("CANCEL_SUMMON")
M.who="Aster Star"
M.advance(2)
check(not Z.aura and Z.ride.state=="invited","cancel invalidates pending retry")
M.who=nil
M.event("CONFIRM_SUMMON")
M.who="Moon Sky"
M.advance(1.4)
check(Z.aura:IsVisible() and Z.ride.summoner=="moon sky","delayed grouped summoner and aura")
M.event("CONFIRM_SUMMON")
check(Z.aura.time>.2,"no duplicate restart")
M.event("CANCEL_SUMMON")
check(not Z.aura:IsVisible() and not Z.aura:GetScript("OnUpdate"),"cancel stops animation")
M.event("CONFIRM_SUMMON")
M.advance(3)
check(Z.aura:IsVisible() and not Z.aura:GetScript("OnUpdate"),"normal aura holds following its opening pulse")
M.map=1455
M.x,M.y=.03,.88
M.event("ZONE_CHANGED")
check(not Z.ride.landed,"wrong location in correct zone")
M.x,M.y=.50,.52
M.event("PLAYER_ENTERING_WORLD",false,false)
check(Z.ride.state=="arrived" and Z.ride.landed,"confirmed landing")
W.Show("trip")
W.trip.book:Click()
check(M.trading=="party2","trade opens with game-confirmed alternate")
trade("Unrelated",15000,0)
check(not Z.trade.matched and W.toast:IsVisible(),"wrong trade partner")
finish()
check(Z.db.pass.count==0 and Z.ride,"wrong partner earns no credit")
trade("Moon Sky",15000,0)
M.event("TRADE_REQUEST_CANCEL")
finish()
check(Z.db.pass.count==0,"cancelled trade")
trade("Moon Sky",15000,500)
finish()
check(Z.db.pass.count==0,"money on both sides")
trade("Moon Sky",14000,0)
finish()
check(Z.db.pass.count==0,"short payment")
trade("Moon Sky",15000,0)
M.event("TRADE_CLOSED")
M.advance(5.2)
M.event("UI_INFO_MESSAGE",1,ERR_TRADE_COMPLETE)
check(Z.db.pass.count==0,"status outside the grace period")
trade("Moon Sky",15000,0)
M.event("UI_ERROR_MESSAGE",1,ERR_TRADE_CANCELLED)
finish()
check(Z.db.pass.count==0,"localized trade cancellation")
trade("Moon Sky",15000,0)
message(Z.Encode("A",Z.ride.id,10000,5))
finish()
check(Z.db.pass.count==0,"amount changed while trading")
trade("Moon Sky","10000","0")
M.event("TRADE_CLOSED")
M.advance(1)
M.event("UI_ERROR_MESSAGE",34,ERR_TRADE_COMPLETE)
M.advance(1)
check(Z.db.pass.count==1 and W.trip.rating:IsVisible(),"localized completion after close")
check(not Z.Rate(0) and not Z.Rate(6) and not Z.Rate(1.5),"integer stars only")
M.sendResult=7
W.trip.stars[4]:Click()
check(not Z.summary.receipt.stars and W.trip.stars[4]:IsEnabled() and not W.trip.send,"unsent rating stays editable")
M.sendResult=nil
M.advance(4)
W.trip.stars[4]:Click()
local msg=M.sent[#M.sent]
check(msg.text=="T~1~"..Z.summary.trip.id.."~4" and msg.target=="Aster Star","rating goes to original dispatcher")
check(not Z.Rate(5) and Z.db.pass.history[1].stars==4,"exactly one rating")
book()
stage("arrived")
stage("done")
M.advance(60)
trade("Aster Star",25000,0)
finish()
check(Z.db.pass.count==1 and not Z.trade,"expired driver summary cannot absorb another trade")
book()
stage("arrived")
W.Draw()
W.trip.manual:Click()
check(Z.ride and Z.db.pass.count==1,"explicit manual confirmation")
M.advance(1)
W.trip.manual:Click()
check(not Z.ride and Z.db.pass.history[1].manual and Z.db.pass.count==2,"manual entry identified")
book()
M.who="Aster Star"
stage("gift")
M.event("CONFIRM_SUMMON")
M.map,M.x,M.y=1455,.50,.52
M.event("ZONE_CHANGED_NEW_AREA")
check(Z.summary.earned==1 and Z.db.pass.count==3 and Z.summary.price==0,"free landing unlocks Bronze")
for i=4,25 do
    book()
    stage("arrived")
    trade("Aster Star",25000,0)
    finish()
    check(Z.db.pass.count==i,"single credit for trip "..i)
end
check(Z.summary.earned==3 and #Z.db.pass.history==20,"Gold with bounded history")
book()
local _,f=Z.Decode(Z.ride.body)
check(f[4]=="3" and f[5]=="25" and f[6]==Z.VERSION,"next request sends actual tier, count, and version")
Z.Cancel()
W.Show("settings")
W.options.effect:Click()
W.options.preview:Click()
check(Z.aura.quiet and Z.aura:IsVisible(),"reduced motion preview")
W.options.effect:Click()
check(not Z.PlayAura() and not Z.aura:IsVisible(),"disabled effects")
W.options.effect:Click()
check(Z.PlayAura() and not Z.aura.quiet,"full animation")
M.advance(3)
W.passButton:Click()
for i=1,6 do W.pass.next:Click() end
check(W.pass.pages:GetText():find("7") and W.pass.tier:GetText()=="Gold","full trip history pages")
print(("Passed %d journey checks under %s"):format(checks,_VERSION))
