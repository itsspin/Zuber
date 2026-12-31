-- Receipts, late settlements, private history and the earnings panel.
local M=dofile("tests/Client.lua")
local Z=M.load("Zuber")
local W,D=Z.ui,Z.drive
M.login()
M.advance(15)
M.group={"Aqua Sky","Violet Rose"}
Z.char.autoInvite=false
local checks=0
local function check(value,why) assert(value,why) checks=checks+1 end

local function request(addr,id)
    M.event("CHAT_MSG_ADDON","WUBER","R~1~"..id.."~"..D.dest.."~"..D.price,"WHISPER",addr)
    local row=assert(D.queue[1],"request received")
    assert(row.shift==D.shift and row.id==id)
    row.state="arrived"
    return row
end
local function payment(addr,id,amount)
    local row=request(addr,id)
    assert(Z.DriverPaid(row.key,amount))
    return row
end
function GetPlayerTradeMoney() return 0 end
function GetTargetTradeMoney() return M.received end
local function trade(row,amount)
    M.npc,M.received=row.name,amount
    M.event("TRADE_SHOW")
    M.event("TRADE_CLOSED")
    assert(Z.trade and Z.trade.row==row and Z.trade.closed)
end

W.Show("drive")
check(not W.hq,"build earnings only when opened")
Z.char.shifts={false,{dest="Stormwind",seconds="invalid"}}
W.shift.hq:Click()
local p=W.hq
check(W.view=="hq" and p.empty:IsVisible() and not p.body:IsVisible(),"clean empty state")
p.back:Click()
check(W.view=="drive" and not p:IsVisible(),"return to drive")
check(not Z.StartDrive("Stormwind",-1) and #Z.Shifts()==0,"invalid shifts do not create history")
assert(Z.StartDrive("Stormwind",10000))
local first=D.shift
local customer="Aria Moon-CAMWOWUS1Realm1PvE"
local one=payment(customer,"qwerTy",10003)
Z.SettleFare(one,30000)
Z.ShiftReceipt(one)
check(first.count==1 and first.returns==0 and first.tips==3 and first.total==10003,"count settled receipt once")
check(not Z.IsRepeatRider({key=one.key,addr="Aria Moon-CAMWOWUS2Realm2PvE"}),"other realm is a different rider")
M.advance(4)
local two=request("Aria Moon","zxcvBn")
check(Z.IsRepeatRider(two),"realm suffix may be omitted on a later trip")
local entry=one.entry
local oldWorld,oldFaction,oldSerial=entry.world,entry.faction,entry.serial
entry.world="G"
check(not Z.IsRepeatRider(two),"another economy is separate")
entry.world,entry.faction=oldWorld,"H"
check(not Z.IsRepeatRider(two),"another faction is separate")
entry.faction,entry.serial=oldFaction,"invalid"
check(not Z.IsRepeatRider(two),"ignore malformed saved records")
entry.serial=oldSerial
check(not Z.DriverPaid(two.key,9999) and first.total==10003,"underpayment is not a receipt")
assert(Z.DriverPaid(two.key,12000))
check(first.returns==1 and first.count==2 and first.tips==2003 and D.earned==22003 and D.paid==2,"return trip with tip")
check(select(2,Z.ShiftPace(first))==nil,"no per-hour extrapolation in first minute")
M.advance(56)
local seconds,rate=Z.ShiftPace(first)
check(seconds==60 and rate==22003*60,"hourly revenue includes idle time")
local manual=request("Misty Fern","PorTal")
assert(Z.DriverAction(manual,"done"))
assert(Z.ResolveFare(manual.entry,"manual"))
check(first.total==22003 and first.count==2 and not Z.IsRepeatRider({key=manual.key,addr=manual.addr}),"manual payment cannot inflate earnings or returns")
local pending=request("Cedar Ash","wOnDer")
trade(pending,10200)
check(first.total==22003,"trade closing alone cannot credit a shift")
Z.StopDrive()
M.advance(1)
check(not D.shift and first.seconds==60 and Z.ShiftPace(first)==60,"closing a shift freezes duration")
assert(Z.StartDrive("Ironforge",0))
local second=D.shift
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
check(first.total==32203 and first.count==3 and first.tips==2203 and first.seconds==60,"late payment credits original shift")
check(D.earned==0 and D.paid==0 and second.total==0,"no credit in new shift")
M.advance(8)
local free=request("Star Field","mayBee")
assert(Z.DriverAction(free,"done"))
check(free.entry.amount==0 and second.count==1 and not Z.ResolveFare(free.entry,"block"),"free Done cannot create debt")
check(second.total==0 and second.tips==0 and not next(Z.char.blocks),"free Done records no gold or tips")
M.advance(6)
Z.StopDrive()
assert(Z.StartDrive("Ironforge",1100))
local third=D.shift
payment("Rory Hill","sUmmon",1111)
check(third.total==1111 and third.tips==11,"small fare plus tip")

SlashCmdList.ZUBER("hq")
check(p.body:IsVisible() and p.place:GetText()=="Ironforge" and p.total:GetText()=="11s 11c","live view follows newest shift")
check(p.each:GetText()=="3s 70c" and p.kept:GetText()=="3s 71c","equal split retains indivisible copper")
local sent,chat,money,frames=#M.sent,#M.chat,M.money,#M.frames
p.next:Click()
check(p.current==second and p.total:GetText()=="0g" and p.kept:GetText()=="0g","zero revenue recap")
p.next:Click()
check(p.current==first and p.pages:GetText()=="3 / 3" and not p.next:IsEnabled(),"page through history")
p.prev:Click()
p.prev:Click()
p.options[3]:Click()
check(p.each:GetText()=="2s 22c" and p.kept:GetText()=="6s 67c","rate per clicker")
for i=1,5 do p.more:Click() end
check(p.helpers:GetText()=="4" and not p.more:IsEnabled(),"upper crew bound")
for i=1,5 do p.less:Click() end
check(p.helpers:GetText()=="1" and not p.less:IsEnabled(),"lower crew bound")
for n=1,4 do
    for _,percent in ipairs({false,10,20,25}) do
        local each,kept=Z.ShiftSplit(first,n,percent)
        check(kept>=0 and each*n+kept==first.total,"conserve all copper")
    end
end
check(not Z.ShiftSplit(first,0,20) and not Z.ShiftSplit(first,4,35),"reject invalid split")
check(#M.sent==sent and #M.chat==chat and M.money==money and #M.frames==frames,"calculator is local and reuses widgets")

-- Repaint under load with the main UI clock. No network calls or scans,
-- and only the two time-dependent fields can change between receipts.
local work=0
local function monitor(object,key)
    local old=object[key]
    object[key]=function(...)
        work=work+1
        return old(...)
    end
end
monitor(Z,"List")
monitor(Z,"IsRepeatRider")
monitor(Z,"ShiftSplit")
monitor(p.image,"SetTexture")
for _,label in ipairs({p.status,p.place,p.total,p.fares,p.tips,p.trips,p.returns,p.kept,p.each}) do
    monitor(label,"SetText")
end
for i=1,300 do
    M.now=M.now+1
    W.Clock()
end
check(work==0 and #M.frames==frames and #M.sent==sent,"300 repaints without scans, static widget writes or new frames")
check(p.elapsed:GetText()=="5m 0s" and p.pace:GetText()==Z.Cost(1111*12),"clock refreshes live pace")
M.event("PLAYER_LOGOUT")
check(not D.shift and third.seconds==300,"logout closes shift")
p.log:Click()
check(W.view=="log","open the detailed ride log")
SlashCmdList.ZUBER("earnings")
check(p.current==third and not p.live,"earnings alias shows recap")

-- Use the history helper directly to avoid broadcasting extra test listings.
for i=1,10 do
    D.dest="Stop "..i
    Z.ShiftStart()
    Z.ShiftStop()
end
local recent=Z.Shifts()
check(#recent==8 and recent[8].dest=="Stop 3" and recent[1].dest=="Stop 10","latest eight saved per character")
local original=Z.char
Z.char={}
check(#Z.Shifts()==0,"history private to this driver")
Z.char=original
check(#Z.Shifts()==8,"saved recaps reload")
print("Earnings: "..checks.." checks passed")
