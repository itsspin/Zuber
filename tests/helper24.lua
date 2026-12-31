-- Helper shifts report only peer-confirmed terms and cumulative estimates.
local M,Z,W,p,f,P
local count=0
local function check(value,why) assert(value,why) count=count+1 end
local function start()
    if M then
        for _,v in ipairs(M.frames) do if v.name and _G[v.name]==v then _G[v.name]=nil end end
    end
    ZuberDB,ZuberCharacter=nil,nil
    M=dofile("tests/Client.lua")
    Z=M.load()
    W,P=Z.ui,Z.ClickerPay
    M.login()
    M.advance(15)
    W.Show("clickers")
    p=W.clickers
    f=p.rows[1]
end
local function click(button)
    assert(button:IsVisible() and button:IsEnabled(),"expected a live control")
    button:Click()
end
local driver,helper="Summer Rain","Winter Thaw"
local function msg(who,body,dist,prefix)
    M.event("CHAT_MSG_ADDON",prefix or "ZUBER",body,dist or "WHISPER",who,nil,nil,M.channels.ZuberA,"ZuberA")
end
local function packets(pattern,who)
    local n,last=0
    for _,s in ipairs(M.sent) do
        if s.text:match(pattern) and (not who or s.target==who) then
            n,last=n+1,s
            if who then assert(s.prefix=="ZUBER" and s.distribution=="WHISPER") end
        end
    end
    return n,last
end
local function step(sec)
    M.advance(sec)
    W.Draw()
end

start()
check(not p.shift and not P.Tracker(),"no tracker or shift controls before accepting")
M.class="MAGE"
local id="QwerTyui"
local terms="z20x45:AsDfGhJK"
msg(driver,"H~1~A~Stormwind~1453~2~A~30~"..terms,"CHANNEL")
step(1)
click(f.go)
msg(driver,"H~1~HC~"..id.."~"..terms)
step(1)
click(f.go)
local r=P.Records()[1]
local s=p.shift
local frames=#M.frames
check(s:IsVisible() and not p.recruit:IsVisible() and not p.rate:IsVisible(),"dedicated shift view")
check(P.Tracker()=="Confirming split" and not s.sync:IsEnabled(),"do not promise a live shift before confirmation")
step(9)
check(s.phase:GetText()=="No confirmation yet" and s.sync:IsEnabled(),"recovery after missing acceptance")
click(s.sync)
check(packets("^H~1~HA~"..id.."$",driver)==2 and not s.sync:IsEnabled(),"one explicit retry")
check(not P.Sync(r) and packets("^H~1~HA~"..id.."$",driver)==2,"retry cooldown")
local function statement(seq,state,base,n,clock)
    msg(driver,Z.Encode("H","HP",id,seq,state,base,n,clock or 0))
end
statement(1,"ready",0,0)
step(1)
check(P.Tracker()=="Join the party" and s.left:GetText()=="Waiting","confirmation still requires joining")
M.group={driver}
M.event("GROUP_ROSTER_UPDATE")
step(1)
check(P.Tracker()=="Crew ready" and s.phase:GetText()=="Your crew is together","await an actual shift")
local clock=GetServerTime()
statement(2,"live",30000,3,clock)
step(21)
check(s.amount:GetText()=="60s" and s.left:GetText()=="44:39 left" and s.elapsed:GetText()=="0:21 elapsed",
    "clock follows driver start and reports estimated base-fare share")
local title,note=P.Tracker()
check(title:find("44:39",1,true) and note:find("60s",1,true),"compact status")
click(p.pay)
check(not f.mark:IsVisible() and not s:IsVisible(),"settlement disabled during active agreement")
W.window:Hide()
M.advance(2)
local tracker=W.tracker
check(tracker:IsVisible() and tracker.title:GetText()==P.Tracker() and tracker.note:GetText()==note,
    "compact tracker shows active helper estimate while closed")
local previous=tracker.title:GetText()
M.advance(3)
check(tracker.title:GetText()~=previous and tracker.title:GetText()==P.Tracker(),"compact countdown runs without packets")
tracker:GetScript("OnDragStart")(tracker)
tracker:Click()
check(not Z.IsOpen() and tracker.dragging,"dragging cannot open the shift")
tracker:GetScript("OnDragStop")(tracker)
tracker:Click()
check(not Z.IsOpen() and not tracker.dragging and Z.char.trackerX and Z.char.trackerY,"park without opening")
M.advance(.2)
tracker:Click("RightButton")
M.advance(3)
check(not tracker:IsVisible() and P.Helping() and not Z.IsOpen(),"right-click mutes without ending a shift")
W.Show("clickers")
W.window:Hide()
M.advance(2)
click(tracker)
check(W.view=="clickers" and s:IsVisible() and not p.totals:IsVisible(),"left-click opens the live shift from Crew pay")
step(105)
check(P.Phase(r,GetTime())=="quiet" and s.next:GetText():find("whisper")
    and packets("^H~1~HR~")==0,"quiet shifts only suggest manual sync")
click(s.sync)
check(packets("^H~1~HR~"..id.."$",driver)==1 and not P.Sync(r),"private sync once per interval")
statement(2,"live",70000,7,clock)
check(P.Amount(r)==6000 and P.Phase(r,GetTime())=="quiet","old sequence cannot fake activity")
statement(3,"live",40000,4,clock)
step(2)
check(P.Phase(r,GetTime())=="live" and s.amount:GetText()=="80s","lost statements recovered cumulatively")
function UnitIsConnected(unit) return false end
step(2)
check(P.Phase(r,GetTime())=="group" and P.Tracker()=="Check your group","disconnected driver")
UnitIsConnected=nil
step(2)
check(P.Phase(r,GetTime())=="live" and #M.frames==frames,"reconnected without allocation")
M.group={}
M.event("GROUP_ROSTER_UPDATE")
step(5)
check(not P.Tracker() and f.mark:IsVisible() and f.sync:IsVisible(),"group departure opens missing final record")
step(65)
click(f.sync)
check(packets("^H~1~HR~"..id.."$",driver)==2,"recover a missing final after the original grace period")
local before=#M.sent
click(f.mark)
check(r.settled and #M.sent==before and not Z.trade and #M.chat==0,"settled is a private note")
f.mark:GetScript("OnMouseDown")(f.mark)
statement(4,"end",50000,5,clock)
W.Draw()
click(f.mark)
check(r.final and not r.settled and not f.sync:IsVisible() and f.share:GetText()=="1g",
    "corrected total clears the note and prevents a stale click")
click(f.mark)
check(r.settled and not P.Sync(r),"sealed final cannot be requested again")
click(f.mark)
check(not r.settled and #M.sent==before,"private note can be undone")
check(not Z.char.clickerPay and not Z.char.crew and not Z.trade,"no public debt history or automatic trade")

start()
click(p.recruit)
click(p.rate)
click(p.post)
local _,ad=packets("^H~1~A~")
msg(helper,"H~1~O~A~C1~"..ad.text:match("z20x30:(%a+)$"))
step(2)
click(f.go)
local seat=P.Records()[1]
local sync="H~1~HR~"..seat.id
local statementPattern="^H~1~HP~"..seat.id.."~"
msg(helper,sync)
step(2)
check(packets(statementPattern,helper)==0 and not seat.accepted,"sync cannot accept a contract")
msg(helper,"H~1~HA~"..seat.id)
M.group={helper,"Other Helper"}
M.event("GROUP_ROSTER_UPDATE")
step(5)
assert(Z.StartDrive("Stormwind",10000))
step(5)
local sent=packets(statementPattern,helper)
local started=seat.started
msg(helper,sync,"CHANNEL")
msg(helper,sync,nil,"WUBER")
msg(helper,sync.."~extra")
msg("Other Helper",sync)
msg(helper,"H~1~HR~AsDfGhJK")
step(2)
check(packets(statementPattern,helper)==sent,"unrelated, malformed and public recovery ignored")
for i=1,12 do msg(helper,sync) end
step(6)
check(packets(statementPattern,helper)==sent+1 and seat.started==started,"replay coalesced with original clock")
msg(helper,sync)
step(4)
check(packets(statementPattern,helper)==sent+1,"driver enforces reply cooldown")
Z.RecordFare({key="iris dew",name="Iris Dew",addr="Iris Dew",state="arrived",dest="Stormwind",
    id=Z.Id(6),price=10000,amount=14000,shift=Z.drive.shift})
step(3)
Z.StopDrive()
step(55)
local final=statementPattern.."%d+~end~10000~1~"..started.."$"
check(packets(final,helper)==1,"original final excludes tips")
msg(helper,sync)
step(4)
check(packets(final,helper)==2 and not P.Pending(seat.key) and seat.count==1,
    "recover final without reopening agreement")
step(130)
msg(helper,sync)
step(3)
check(packets(final,helper)==2 and #M.chat==0,"stop private recovery after three minutes")
print(("Passed %d live helper checks under %s"):format(count,_VERSION))
