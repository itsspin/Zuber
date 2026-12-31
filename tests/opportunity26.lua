local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,reducedMotion=true}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local brd="Blackrock Depths"
local function call(who,where)
    return Z.ReceiveCall("CALL~1~A~F~"..(where or brd),who,Z.Key(who))
end
local function offer(name,place,state)
    local f={place,"1428","501","520","10000","",state or "open","3","5","A"}
    f[13],f[29]="8","F"
    assert(Z.Advert("D",f,name,Z.Key(name),660))
end
local toasts,toast={},W.Toast
function W.Toast(title,note,place,...)
    assert(not place,"driver alerts never route to a rider booking")
    toasts[#toasts+1]={title,note}
    toast(title,note,place,...)
end
assert(not Z.SetOpportunity(true))
offer("Area Mage",brd)
offer("Door Mage","BRD entrance","busy")
assert(call("Dawn Sky"))
W.OpenScout()
local p=W.market
assert(not p.alert:IsVisible() and p.top.dest==brd)
p.top.track:Click()
assert(p.alert:IsVisible() and not Z.OpportunityEnabled())
assert(p.top.open:GetText()=="0 open" and p.top.busy:GetText()=="1 busy","only exact entrance drivers")
p.alert:Click()
assert(Z.OpportunityEnabled() and p.alert.label:GetText()=="Alerts on")
assert(Z.Watch("Ironforge"),"the independent rider alert remains available")
W.window:Hide()
M.advance(12)
local frames,sent=#M.frames,#M.sent
assert(not call("Dawn Sky") and call("Elsewhere","Undercity"))
assert(not Z.ReceiveCall("CALL~1~A~G~"..brd,"Another World","another world"))
M.advance(15)
assert(#toasts==0,"queues, repeats, unrelated calls and a single caller cannot trigger alerts")
assert(call("Blue Sky"))
offer("Door Mage","BRD entrance")
M.advance(15)
assert(#toasts==0,"an open driver covers the stop")
offer("Door Mage","BRD entrance","busy")
M.combat=true
M.advance(12)
assert(#toasts==0)
M.combat=false
Z.DropCall("blue sky")
M.advance(11)
assert(#toasts==0,"caller dropped during combat")
assert(call("Night Sky"))
M.advance(4)
assert(#toasts==0,"brief gaps must settle first")
M.advance(8)
assert(#toasts==1 and toasts[1][1]=="BRD entrance" and toasts[1][2]:find("2 calls"))
assert(not W.toast.basic.view:IsVisible() and not Z.IsOpen())
assert(Z.net.watch and Z.net.watch.place=="Ironforge" and #M.sent==sent and #M.chat==0)
assert(not Z.ride and not Z.drive.active and #M.invites==0 and #M.frames==frames)
M.advance(30)
assert(call("Sun Sky"))
M.advance(10)
assert(#toasts==1,"no repeated alert during the same gap")
offer("Another Mage","BRD entrance")
M.advance(10)
offer("Another Mage","BRD entrance","busy")
M.advance(20)
assert(#toasts==1,"cooldown survives brief driver coverage")
M.advance(303)
assert(#toasts==1 and not next(Z.Calls()),"stale calls cannot fire a deferred alert")
assert(call("Sun Sky") and call("Blue Sky"))
local tick=GetTime()
Z.OpportunityTick(tick)
Z.trade={}
Z.OpportunityTick(tick+10)
Z.trade=nil
Z.ride={}
Z.OpportunityTick(tick+10)
Z.ride=nil
Z.drive.active,Z.drive.dest=true,"Ironforge"
Z.drive.queue[1]={}
Z.OpportunityTick(tick+10)
Z.drive.queue[1],Z.drive.dest=nil,"BRD entrance"
Z.OpportunityTick(tick+10)
Z.drive.active=false
assert(#toasts==1,"current work, trade, ride and own active stop take priority")
M.advance(11)
assert(#toasts==2 and Z.OpportunityEnabled())
W.OpenScout()
p.alert:Click()
assert(not Z.OpportunityEnabled() and Z.TrackedSpot()==brd)
p.alert:Click()
assert(Z.OpportunityEnabled())
p.top.track:Click()
assert(not Z.TrackedSpot() and not Z.OpportunityEnabled())
Z.TrackSpot("Undercity")
W.Draw()
p.alert:GetScript("OnMouseDown")(p.alert)
Z.TrackSpot("Stormwind")
W.Draw()
p.alert:Click()
assert(not Z.OpportunityEnabled(),"click must apply to the original tracked destination")
p.alert:Click()
Z.char.world=8
assert(not Z.OpportunityEnabled() and not Z.TrackedSpot(),"realm changes cancel the session alert")
Z.char.world=1
Z.TrackSpot(brd)
M.class="MAGE"
W.Draw()
assert(not p.alert:IsVisible() and not Z.SetOpportunity(true))
print("Passed distinct tracked calls, entrance coverage, debounce, expired and blocked calls, suppression and cleanup.")
