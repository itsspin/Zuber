-- Driver stock and wind-down through the real event bus and buttons.
local M=dofile("tests/Client.lua")
local Z=M.load()
local D,W=Z.drive,Z.ui
local stock,calls=0,0
local function bagCount(id)
    assert(id==6265)
    calls=calls+1
    if stock=="error" then error("Bags unavailable") end
    return stock
end
C_Item={GetItemCount=bagCount}
M.login()
M.advance(15)
assert(calls==0,"a rider's bags should never be read")

local function check(count,reserve,promised,spare)
    local c,r,p,s=Z.ShardStatus()
    assert(c==count and r==reserve and p==promised and s==spare,
        string.format("got %s total, %d reserve, %d promised, %s spare",tostring(c),r,p,tostring(s)))
end
local function listing()
    for i=#M.sent,1,-1 do
        local k,f=Z.Decode(M.sent[i].text)
        if k=="X" then return "closed" end
        if k=="D" then return f[7] end
    end
end
local function ask(name,id,score,updates)
    local body=Z.Encode("R",id,D.dest,D.price,2,40,"","","","",score,updates)
    M.event("CHAT_MSG_ADDON","WUBER",body,"WHISPER",name)
end
local function cancel(row)
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("C",row.id),"WHISPER",row.addr)
end
local function roster(...)
    M.group={"Pine Sky","Autumn Lake",...}
    M.event("GROUP_ROSTER_UPDATE")
end
roster()
W.Show("drive")
Z.char.autoInvite=false
assert(not Z.SetShardReserve(-1) and not Z.SetShardReserve(100) and not Z.SetShardReserve(1.5))
W.setup.stock.more:Click()
check(0,1,0,0)
assert(W.setup.start.label:GetText()=="Start paused")
W.setup.start:Click()
assert(D.active and D.shardPaused and not D.short and listing()=="paused")
assert(not Z.SetWindDown(true),"no queue to drain")
ask("River Song","abcDef")
assert(#D.queue==0)
stock=1
M.advance(2)
assert(D.shardPaused,"reserve is protected")
stock=3
M.advance(10)
assert(not Z.DrivePaused() and listing()=="open")

-- Two requests in the same event cycle must each claim only one shard.
ask("River Song","abcDef","Z1","Q1")
ask("River Song","abcDef","Z1","Q1")
ask("Willow Sky","ghiJkl","","Q1")
ask("Third Rider","mnoPqr")
local first,second=D.queue[1],D.queue[2]
assert(#D.queue==2 and D.shardPaused and first.ritualUpdates and not second.ritualUpdates)
check(3,1,2,0)
local reads=calls
for i=1,50 do
    check(3,1,2,0)
    assert(not Z.ShardHeld(first) and not Z.ShardHeld(second))
end
assert(calls==reads,"repeated UI draws share a bag sample")
W.Draw()
W.service.stock.more:Click()
assert(Z.DriverAction(second,"accept"),"raising a reserve must not displace existing riders")
stock=1
M.advance(1)
assert(Z.ShardHeld(first) and not Z.ShardHeld(second),"accepted bookings take priority")
assert(not Z.DriverAction(first,"accept"))
W.Draw()
assert(not W.service.rows[1].step:IsEnabled() and W.service.rows[2].step:IsEnabled())
W.service.wind:Click()
assert(D.winding and W.service.wind.label:GetText()=="Reopen")
W.service.wind:Click()
assert(not D.winding and D.shardPaused)
stock=9
M.advance(1)
assert(not Z.DrivePaused())
W.service.wind:Click()
M.advance(10)
assert(D.winding and Z.DrivePaused() and listing()=="paused")
ask("Third Rider","stuVwx")
assert(#D.queue==2)
cancel(first)
assert(#D.queue==1 and D.active)
assert(Z.DriverAction(second,"invite"),"the remaining rider can still be invited")
roster(second.name)
assert(second.joined)
M.event("UNIT_SPELLCAST_SENT","player",second.name,"first",698)
M.event("UNIT_SPELLCAST_START","player","first",698)
M.event("UNIT_SPELLCAST_INTERRUPTED","player","first",698)
assert(second.state=="invited" and D.active)
check(9,2,1,6)
M.event("UNIT_SPELLCAST_SENT","player",second.name,"second",698)
M.event("UNIT_SPELLCAST_START","player","second",698)
M.event("UNIT_SPELLCAST_CHANNEL_START","player","second",698)
stock=8
M.advance(2)
assert(D.active and second.state=="summoning")
M.event("UNIT_SPELLCAST_CHANNEL_STOP","player","second",698)
M.advance(2)
assert(second.state=="portal" and D.active)
check(8,2,0,6)
assert(Z.DriverArrived(second.key))
assert(D.winding and D.active)
Z.trade={key=second.key,row=second}
second.since=GetTime()-601
M.advance(1)
assert(D.active and second.live,"an open trade cannot time out the last rider")
Z.trade=nil
assert(Z.DriverPaid(second.key,10000))
assert(not D.active and not D.winding and #D.queue==0 and listing()=="closed")
assert(Z.Shifts()[1].total==10000,"the final payment belongs to the completed shift")

-- Never silently reopen on bad counts. Legacy API and unknown stock work too.
roster()
M.advance(12)
stock=2
assert(Z.StartDrive("Stormwind",0))
assert(D.shardPaused and not D.winding)
for _,bad in ipairs({"error",-1,2.5,"3",9876}) do
    stock,M.secret=bad,9876
    M.advance(1)
    check(nil,2,0,nil)
    assert(D.shardPaused)
end
M.secret=nil
C_Item,GetItemCount=nil,bagCount
stock=3
M.advance(1)
assert(not D.shardPaused)
Z.char.autoInvite=true
ask("Free Rider","yzaBcd")
assert(#D.queue==1 and D.shardPaused)
assert(Z.SetWindDown(true))
stock=0
M.advance(3)
assert(D.queue[1].state=="pending","no auto-invites without a shard")
stock=3
M.advance(4)
local free=D.queue[1]
assert(free.state=="invited" and D.active)
assert(Z.DriverArrived(free.key) and not D.active,"a free landing closes the shift")
M.advance(12)
GetItemCount=nil
assert(Z.SetShardReserve(0) and Z.StartDrive("Stormwind",0))
check(nil,0,0,nil)
assert(not D.shardPaused)
ask("Legacy Rider","efgHij")
assert(#D.queue==1 and Z.SetWindDown(true))
cancel(D.queue[1])
assert(not D.active and not D.winding,"final cancellation also closes the shift")
print("Passed shard reservation, bag failures, queue priorities, cast retry, payment and wind-down.")
