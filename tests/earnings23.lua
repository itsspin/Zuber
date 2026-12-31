local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)
local D,W=Z.drive,Z.ui
local stock=10
C_Item={GetItemCount=function(id) assert(id==6265) return stock end}
Z.char.autoInvite=false
local function crew(...)
    M.group={...}
    M.event("GROUP_ROSTER_UPDATE")
end
local function ask(id,who)
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("R",id,D.dest,D.price),"WHISPER",who)
    return assert(D.queue[#D.queue])
end
local function check(wall,open,rate)
    local sec,pace,active=Z.ShiftPace(D.shift)
    assert(sec==wall and active==open and pace==rate,
        string.format("got %d elapsed, %s open, %s earned/hour",sec,tostring(active),tostring(pace)))
end
local function old(world,faction,seconds)
    return {at=GetServerTime(),world=world,faction=faction,dest="Stormwind",seconds=120,openSeconds=seconds,
        total=60000,tips=0,count=1,returns=0}
end
Z.char.shifts={old("F","A"),old("F","A",121),old("F","H",120),old("G","A",120)}
assert(#Z.Shifts()==4 and not Z.Shifts()[2].openSeconds)
assert(not Z.Shifts()[1].openSeconds and not select(2,Z.ShiftPace(Z.Shifts()[1])))
assert(#Z.ScoutPace().rows==0,"no mixed realms, factions or guessed durations")
crew("Violet Sky","Ash Moon")
assert(Z.StartDrive("Stormwind",10000))
local first=D.shift
M.advance(10.5)
Z.SetShardReserve(10)
M.advance(8)
check(18,10)
Z.SetShardReserve(0)
M.advance(4.5)
crew("Violet Sky")
M.advance(10)
check(33,15)
crew("Violet Sky","Ash Moon","Forest Dawn","Zephyr Sky")
M.advance(10)
check(43,15)
M.leader=false
crew("Violet Sky","Ash Moon")
M.advance(5)
check(48,15)
M.leader=true
M.event("GROUP_ROSTER_UPDATE")
M.advance(45)
check(93,60,0)
local a=ask("aBcDef","River Sky")
assert(Z.SetWindDown(true))
M.advance(15)
check(108,60,0)
a.state="arrived"
assert(Z.DriverPaid(a.key,12000))
assert(not D.active and first.seconds==108 and first.openSeconds==60)
local summary=Z.ScoutPace()
local sw=summary.index.Stormwind
assert(sw and sw.shifts==1 and sw.rate==720000 and sw.rides==1)
assert(summary==Z.ScoutPace(),"reuse the board while idle")
M.advance(9)
assert(Z.StartDrive("SW",10000))
M.advance(120)
check(120,120,0)
local combined=Z.ScoutPace().index.Stormwind
assert(combined.seconds==180 and combined.total==12000 and combined.shifts==2)
assert(combined.rate==240000,"pool receipts and seconds, include idle time")
Z.StopDrive()
M.advance(9)
assert(Z.StartDrive("Ironforge",0))
M.advance(59)
assert(Z.ScoutPace().index.Ironforge.rate==nil)
M.advance(1)
assert(Z.ScoutPace().index.Ironforge.rate==0,"zero income is still a timed sample")
Z.StopDrive()
W.OpenHQ()
assert(W.hq.open:GetText()=="1m 0s open" and W.hq.pace:GetText()=="0g")
W.hq.scout:Click()
local p=W.market
assert(W.view=="market" and p.top.dest=="Stormwind" and p.top.fare:GetText()=="24g/h")
assert(p.top.note:GetText()=="2 shifts    /    1 ride" and p.top.unit:GetText()=="3m open")
assert(p.rows[1].fare:GetText()=="0g/h")
local frames,sent=#M.frames,#M.sent
for i=1,20 do p.pace:Click() end
assert(#M.frames==frames and #M.sent==sent,"changing the view is entirely local")
p.back:Click()
assert(W.view=="hq")
Z.char.world=8
local other=Z.ScoutPace().index.Stormwind
assert(other.shifts==1 and other.total==60000 and other.rate==1800000)
Z.char.world=1
M.advance(9)
crew("Violet Sky","Ash Moon","Forest Dawn")
assert(Z.StartDrive("BRD",5000))
M.advance(5)
local r=ask("CbaDef","Last Rider")
assert(Z.DriverAction(r,"accept") and Z.DriverAction(r,"invite"))
M.advance(4)
check(9,5)
M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("C",r.id),"WHISPER",r.addr)
M.advance(4)
check(13,9)
Z.StopDrive()
assert(#Z.Shifts()==8)
M.advance(9)
crew("Violet Sky","Ash Moon")
assert(Z.StartDrive("BRD",5000))
M.advance(8)
for i=1,8 do
    local suffix=string.char(64+i)
    ask("qwert"..suffix,"Rider A"..suffix)
end
assert(#D.queue==8)
M.advance(10)
check(18,8)
M.event("PLAYER_LOGOUT")
assert(not D.shift and #Z.Shifts()==8 and Z.Shifts()[1].openSeconds==8)
print("Passed open-hour earnings, idle time, crew, shard, queue and seat pauses, labels, scope and history.")
