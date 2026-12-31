-- Keep mouse-up tied to the rider and action that were visible at mouse-down.
local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)
Z.char.autoInvite=false
assert(Z.StartDrive("Stormwind",15000))
local W=Z.ui
W.Show("drive")
local function tell(name,body) M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",name) end
local function ask(name,id)
    tell(name,Z.Encode("R",id,"Stormwind",15000,1,5,"2.3.0",nil,nil,nil,"Z1","Q1"))
end
ask("June Moon","JuneAa")
ask("Rose Bud","RoseBb")
M.advance(3)
local f=W.service.rows[1]
local function press(b) b:GetScript("OnMouseDown")(b,"LeftButton") end
assert(f.row.key=="june moon")
press(f.remove)
press(f.step)
tell("June Moon",Z.Encode("C","JuneAa"))
W.Draw()
assert(f.row.key=="rose bud")
local network=#M.sent
f.remove:Click()
f.step:Click()
assert(#M.sent==network and #Z.drive.queue==1 and f.row.state=="pending")
press(f.step)
assert(Z.DriverAction(f.row,"accept"))
M.advance(2)
f.step:Click()
assert(f.row.state=="accepted" and #M.invites==0)
press(f.step)
f.step:Click()
assert(f.row.state=="invited" and #M.invites==1)
M.group={"Rose Bud"}
M.event("GROUP_ROSTER_UPDATE")
assert(f.row.joined and Z.SetWindDown(true))
W.window:Hide()
M.advance(125)
assert(Z.drive.active and Z.drive.winding and #Z.drive.queue==1 and f.row.state=="invited",
    "a real group member timed out while waiting in a long queue")
M.advance(480)
assert(not Z.drive.active and #Z.drive.queue==0,"stale grouped ride must eventually expire")
M.group={}
M.event("GROUP_ROSTER_UPDATE")
M.advance(6)
local driver="Iron Lake"
tell(driver,"D~1~Undercity~1458~522~541~15000~~open~3~2~A")
assert(Z.Request(Z.rows[Z.Key(driver)]))
local r=Z.ride
W.Show("trip")
M.advance(1)
press(W.trip.book)
tell(driver,Z.Encode("S",r.id,"arrived"))
W.Draw()
Z.OpenTrade=function() error("a held cancel button must never open a trade") end
W.trip.book:Click()
assert(Z.ride==r and r.state=="arrived" and not Z.trade)
print("Passed driver row movement and changing action checks.")
