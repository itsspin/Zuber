-- Exercise the actual clicker board, addon dispatcher, roster and receipt hooks.
local M,Z,W,p,first,P
local checks=0
local function check(ok,msg) assert(ok,msg) checks=checks+1 end
local function start()
    if M then
        for _,f in ipairs(M.frames) do
            if f.name and _G[f.name]==f then _G[f.name]=nil end
        end
    end
    ZuberDB,ZuberCharacter=nil,nil
    M=dofile("tests/Client.lua")
    Z=M.load()
    W,P=Z.ui,Z.ClickerPay
    M.login()
    M.advance(15)
    W.Show("clickers")
    p=W.clickers
    first=p.rows[1]
end
local function click(b)
    assert(b:IsVisible() and b:IsEnabled(),"expected live control")
    b:Click()
end
local function receive(peer,body,dist,prefix)
    M.event("CHAT_MSG_ADDON",prefix or "ZUBER",body,dist or "WHISPER",peer,nil,nil,M.channels.ZuberA,"ZuberA")
end
local function packet(pattern,peer)
    for i=#M.sent,1,-1 do
        local s=M.sent[i]
        if s.text:match(pattern) and (not peer or s.target==peer) then return s.text,s end
    end
end
local function group(...)
    M.group={...}
    M.event("GROUP_ROSTER_UPDATE")
    M.advance(2)
end

start()
check(not P.Terms("z00x15:ABCDEFGH") and not P.Terms("z31x15:ABCDEFGH")
    and not P.Terms("z10x16:ABCDEFGH") and not P.Terms("z20x60:A1B2C3D4"),"reject malformed terms")
click(p.recruit)
check(p.rate.label:GetText()=="Split off" and not p.length:IsEnabled(),"no agreement by default")
click(p.rate)
click(p.length)
click(p.post)
local post=assert(packet("^H~1~A~Stormwind~1453~2~A~30~z20x45:"))
local terms=post:match("(z20x45:%a+)$")
local offer="H~1~O~A~C1~"..P.Terms(terms).id
check(not p.rate:IsEnabled() and not p.length:IsEnabled(),"terms locked while listed")
local a,b="Aqua Sky","Violet Rose"
receive(a,offer,"CHANNEL")
receive(a,offer,nil,"WUBER")
receive(a,"H~1~O~A~C1~badtoken")
M.advance(2)
check(p.empty:IsVisible(),"ignore public, wrong network and stale offers")
receive(a,offer)
receive(b,offer)
M.advance(2)
check(first.go.label:GetText()=="Invite + terms","explicit offer")
click(first.go)
click(p.rows[2].go)
local contract,send=packet("^H~1~HC~",a)
check(contract and send.distribution=="WHISPER" and send.prefix=="ZUBER" and #M.invites==2,"terms are private")
local id=contract:match("^H~1~HC~(%a+)~")
local id2=packet("^H~1~HC~",b):match("^H~1~HC~(%a+)~")
receive(b,"H~1~HA~"..id)
receive(a,"H~1~HA~"..id,"CHANNEL")
receive(a,"H~1~HA~"..id,nil,"WUBER")
local one,two=unpack(P.Records())
check(not one.accepted and not two.accepted,"agreement bound to helper and private prefix")
receive(a,"H~1~HA~"..id)
M.advance(2)
check(one.accepted and not one.started,"acceptance alone earns nothing")
assert(Z.StartDrive("Stormwind",10000))
local function receipt(price,paid,shift)
    local row={key="iris dew",name="Iris Dew",addr="Iris Dew",state="arrived",dest="Stormwind",id=Z.Id(6),
        shift=shift or Z.drive.shift,price=price,amount=paid}
    Z.RecordFare(row)
    return row
end
receipt(10000,10000)
check(one.base==0 and not one.started,"no crew membership")
group(a,b)
local row=receipt(10003,12000)
Z.ClickerReceipt(row)
Z.SettleFare(row,15000)
receipt(10000,nil)
receipt(10000,9999)
receipt(0,5000)
receipt(10000,10000,{count=0,returns=0,total=0,tips=0})
check(one.started and one.count==1 and one.base==10003 and P.Amount(one)==2000,"count only settled base once")
check(not two.accepted and two.count==0,"membership without acceptance earns nothing")
receive(b,"H~1~HA~"..id2)
receive(b,"H~1~HA~"..id2)
receipt(10003,22222)
function UnitIsConnected(unit) return unit~="party1" end
receipt(10000,10000)
UnitIsConnected=nil
check(one.count==2 and P.Amount(one)==4001 and two.count==2 and P.Amount(two)==4000,"independent earnings and rounding")
M.advance(6)
local body,statement=packet("^H~1~HP~"..id.."~%d+~live~20006~2~%d+$",a)
check(body and statement.distribution=="WHISPER" and statement.prefix=="ZUBER","private cumulative update")
click(p.pay)
check(first.share:GetText()=="40s 1c" and p.payout:GetText()=="80s 1c","driver estimates")
group(b)
receipt(10000,10000)
M.advance(4)
check(one.ended and one.count==2 and two.count==3,"no accrual during roster grace or after departure")
Z.StopDrive()
M.advance(6)
check(two.ended and packet("^H~1~HP~"..id2.."~%d+~end~30003~3~%d+$",b),"shift closure settles privately")
check(not Z.trade and not Z.ride,"no automated payment or passenger action")
for _,s in ipairs(M.sent) do
    assert(#s.text<=255)
    if s.text:match("^H~1~H") then assert(s.distribution=="WHISPER" and not s.text:find("Iris")) end
end

start()
local captain="Winter Sun"
M.class="MAGE"
receive(captain,post,"CHANNEL")
M.advance(2)
check(first.note:GetText()=="20% each   /   45 min","helper sees terms")
local function draftCaptain()
    local draft
    ChatFrame_OpenChat=function(line) draft=line end
    click(first.chat)
    check(draft=="/w Winter-Sun [Zuber] Hi Winter, ready to click!" and #M.chat==0,"draft to the right captain")
end
assert(Z.SaveWhisper("warlock","Hi {name}, ready to click!"))
draftCaptain()
receive(captain,contract)
M.advance(2)
check(not first.decline:IsVisible(),"no unsolicited agreement")
click(first.go)
check(packet("^"..offer.."$",captain),"respond to exact posting")
receive(captain,contract:gsub("z20x45","z25x45"),"WHISPER")
receive("Winter Rain",contract)
receive(captain,contract,"CHANNEL")
M.advance(2)
check(not first.decline:IsVisible(),"terms cannot be raised or replaced")
receive(captain,contract)
M.advance(2)
check(first.decline:IsVisible() and not P.Helping(),"review private request")
click(first.go)
check(packet("^H~1~HA~"..id.."$",captain) and #M.invites==0 and P.Helping(),"no automatic party action")
draftCaptain()
check(not Z.StartDrive("Stormwind",10000) and not Z.Request({}),"an accepted helper stays in the crew until leaving")
local r=P.Records()[1]
local clock=GetServerTime()
local function snapshot(seq,stage,base,count)
    return Z.Encode("H","HP",id,seq,stage,base,count,clock)
end
local live=snapshot(2,"live",20006,2)
receive(captain,live)
M.advance(2)
check(r.seq==0,"no pre-party earnings")
group(captain)
receive("Wrong Peer",live)
receive(captain,live,"CHANNEL")
receive(captain,live,nil,"WUBER")
receive(captain,snapshot(1,"live",10000,0))
check(r.seq==0,"ignore unrelated and inconsistent updates")
receive(captain,live)
receive(captain,snapshot(1,"live",50000,5))
receive(captain,snapshot(3,"live",19000,3))
receive(captain,snapshot(3,"live",30000,2))
click(p.pay)
check(r.seq==2 and p.earned:GetText()=="40s 1c","last valid estimate only")
draftCaptain()
receive(captain,snapshot(3,"end",30000,3))
receive(captain,snapshot(4,"end",50000,5))
M.advance(3)
check(r.ended and r.final and p.earned:GetText()=="60s" and not P.Helping(),"final snapshot is immutable")
click(p.pay)
check(p.post:IsVisible() and not Z.trade and not Z.ride,"helper released without touching party or payment")

start()
click(p.recruit)
click(p.rate)
for i=1,3 do click(p.length) end
click(p.post)
local ticket=packet("^H~1~A~"):match("z20x15:(%a+)$")
receive(a,"H~1~O~A~C1~"..ticket)
M.advance(2)
click(first.go)
local approval=packet("^H~1~HC~",a):match("^H~1~HC~(%a+)~")
receive(a,"H~1~HA~"..approval)
group(a,b)
assert(Z.StartDrive("Stormwind",10000))
M.advance(2)
local shift=P.Records()[1]
local started=shift.started
receipt(10000,13000)
M.advance(900-(GetServerTime()-started))
receipt(10000,13000)
check(shift.ended and shift.count==1 and shift.base==10000,"shift time is exclusive at exactly 15 minutes")
M.advance(3)
check(packet("^H~1~HP~"..approval.."~%d+~end~10000~1~%d+$",a),"expired agreement sends final statement")

-- A listing can arrive between press and release. Recycled controls must
-- never transfer the click to another helper, crew offer, or pending seat.
local function press(b)
    assert(b:IsVisible() and b:IsEnabled())
    b:GetScript("OnMouseDown")(b)
end
start()
click(p.recruit)
click(p.rate)
click(p.post)
local request="H~1~O~A~C1~"..packet("^H~1~A~"):match("z20x30:(%a+)$")
local willow,ashley="Willow Moon","Ashley River"
receive(willow,request)
M.advance(2)
local chats=0
W.Chat=function() chats=chats+1 end
press(first.go)
press(first.chat)
receive(ashley,request)
W.Draw()
click(first.go)
click(first.chat)
check(first.entry.name==ashley and #M.invites==0 and #P.Records()==0 and chats==0,
    "invite and whisper cannot transfer to a new top offer")
click(first.go)
click(p.rows[2].go)
click(p.pay)
press(first.withdraw)
receive(ashley,"H~1~HX~"..first.entry.id)
W.Draw()
click(first.withdraw)
check(first.entry.name==willow and P.Pending(Z.Key(willow)) and not packet("^H~1~HX~",willow),
    "withdraw cannot switch to the next pending contract")

start()
receive(willow,post,"CHANNEL")
W.Draw()
click(first.go)
receive(ashley,post,"CHANNEL")
W.Draw()
click(first.go)
receive(willow,contract)
W.Draw()
press(first.go)
press(first.decline)
receive(ashley,contract)
W.Draw()
click(first.go)
click(first.decline)
check(first.entry.name==ashley and first.decline:IsVisible() and #P.Records()==0 and not packet("^H~1~H[AX]~"),
    "accept and decline remain bound to the original invitation")

local function closeWhileTrading()
    start()
    click(p.recruit)
    click(p.rate)
    click(p.post)
    local code=packet("^H~1~A~"):match("z20x30:(%a+)$")
    receive(a,"H~1~O~A~C1~"..code)
    M.advance(2)
    click(first.go)
    local token=packet("^H~1~HC~",a):match("^H~1~HC~(%a+)~")
    receive(a,"H~1~HA~"..token)
    group(a,b)
    Z.char.autoInvite=false
    assert(Z.StartDrive("Stormwind",10000))
    M.advance(6)
    local seat=P.Records()[1]
    M.npc="Cedar Ash"
    receive(M.npc,"R~1~wOnDer~Stormwind~10000","WHISPER","WUBER")
    local fare=assert(Z.drive.queue[1])
    fare.state="arrived"
    function GetPlayerTradeMoney() return 0 end
    function GetTargetTradeMoney() return 13000 end
    M.event("TRADE_SHOW")
    M.event("TRADE_CLOSED")
    Z.StopDrive()
    local final="^H~1~HP~"..token.."~%d+~end~"
    check(seat.ended and seat.hold and seat.base==0 and not packet(final,a),
        "wait on a matched, closed trade without assuming success")
    return seat,final
end
local held,pattern=closeWhileTrading()
M.group={}
M.advance(1)
assert(Z.StartDrive("Ironforge",0))
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
M.advance(5)
check(not held.hold and held.count==1 and P.Amount(held)==2000 and Z.drive.shift.total==0
    and packet(pattern.."10000~1~",a),"late settlement credits the prior crew exactly once without tips")
held,pattern=closeWhileTrading()
M.advance(8)
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
check(not held.hold and held.count==0 and packet(pattern.."0~0~",a),"timeout closes without unverified funds")
print(("Passed %d private clicker pay checks under %s"):format(checks,_VERSION))
