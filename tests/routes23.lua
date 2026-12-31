-- Route planning stays private until a player chooses Review or Scan.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local n=0
local function check(value,why) assert(value,why) n=n+1 end
local function click(b)
    assert(b:IsVisible() and b:IsEnabled(),"expected live control")
    b:Click()
end
local function ad(who,where,price,queue)
    local f={where,1428,513,600,price,"","open",3,2,"A",Z.VERSION}
    f[13]=queue or 0
    f[29],f[32],f[40]="F","F7001","Z1:487:39"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",who)
    return assert(Z.rows[Z.Key(who)])
end
W.Show("find")
check(not W.routes and not Z.char.route,"route is opt-in and UI lazy")
local sent=#M.sent
click(W.routesButton)
local p=W.routes
local function add(where) p.input:SetText(where) click(p.add) end
check(W.view=="routes" and p.presets:IsVisible() and not p.save:IsEnabled(),"empty plan")
add("Definitely Unknown")
check(p.presets:IsVisible(),"unrecognized input stays local")
for i=1,4 do
    click(p.presets.rows[i])
    check(p.rows[3]:IsVisible(),"preset "..i)
    while p.rows[1]:IsVisible() do click(p.rows[1].remove) end
end
add("BRD")
add("IF")
add("Scholo")
add("UC")
add("DM East")
check(not p.add:IsEnabled() and p.rows[5].name:GetText()=="Dire Maul East","five canonical stops")
click(p.rows[4].remove)
click(p.rows[4].remove)
click(p.any)
click(p.save)
check(not Z.char.route,"any stop requires explicit finite budget")
p.budget:SetText("1.00001")
click(p.save)
check(not Z.char.route,"reject precision loss")
p.budget:SetText("2.25")
click(p.save)
local plan=Z.char.route
check(plan.any and plan.budget==22500 and #plan.stops==3,"custom route saved")
local area=ad("Old Hill","Blackrock Mountain",100)
local near=ad("Orange Flame","Blackrock Depths",1500)
local hot=ad("Red Fire","BRD entrance",9500)
local fast=ad("Snow Flake","Ironforge",8999,0)
local low=ad("Silver Bell","Ironforge",8500,12)
local other=ad("Blue Mist","Scholomance",24000)
Z.db.lowestMatch=false
W.Draw()
check(p.pick==2 and p.rows[2].driver==low,"lowest eligible across stops even with SmartMatch")
check(Z.RouteLimit(area)==nil and Z.RouteLimit(near)==nil and Z.RouteLimit(hot)==22500,"door claims exact")
check(not Z.Request(other) and not Z.ride,"enforce private cap even for direct requests")
Z.char.fareLimit=8000
W.Draw()
check(not p.rows[2].driver and not Z.Request(low),"stricter per-fare cap always wins")
Z.char.fareLimit=nil
M.money=100
W.Draw()
check(not p.rows[1].driver and not p.rows[2].driver,"unaffordable openings not promoted")
M.money=2000000
W.Draw()
check(#M.sent==sent and not Z.ride and not Z.net.scan,"no planning traffic or automatic request")
p.action:GetScript("OnMouseDown")(p.action)
p.rows[2].action:GetScript("OnMouseDown")(p.rows[2].action)
Z.rows[low.key]=nil
W.Draw()
click(p.action)
click(p.rows[2].action)
check(W.view=="routes" and p.rows[2].driver==fast,"press cannot follow a cheaper fare to another driver")
Z.rows[low.key]=low
W.Draw()
Z.rows[low.key]=nil
click(p.action)
check(W.view=="routes" and p.rows[2].driver==fast,"recheck changing openings before review")
click(p.action)
check(W.view=="trip" and W.quote==fast and not Z.ride,"inspect before booking")
assert(Z.Request(fast))
W.OpenRoutes()
check(not p.change:IsEnabled() and not p.clear:IsEnabled() and not p.edit:IsVisible(),"locked during a booking")
click(p.action)
check(W.view=="trip","active ride is reachable")
Z.Cancel()
check(not plan.stops[2].paid,"cancellation preserves plan")
M.advance(5)
assert(Z.Request(hot))
local ride=Z.ride
ride.state,ride.tip="arrived",2500
Z.RouteComplete(ride)
check(not plan.stops[1].paid,"landing alone never charges a stop")
local receiveDone="S~1~"..ride.id.."~done"
M.event("CHAT_MSG_ADDON","ZUBER",receiveDone,"WHISPER",ride.addr)
W.OpenRoutes()
check(not Z.ride and Z.summary.trip==ride and not p.change:IsEnabled() and not plan.stops[1].paid,
    "pending receipt remains locked after driver closes the ride")
assert(Z.Complete(ride))
Z.RouteComplete(ride)
check(plan.stops[1].paid==9500 and plan.stops[1].tip==2500 and Z.RouteLimit(fast)==10500,"settle once including tip")
check(not Z.RouteLimit(hot),"settled stops no longer constrain fares")
Z.InitRoute()
W.OpenRoutes()
check(p.spent:GetText()=="1g 20s" and p.left:GetText()=="1g 5s","restore private balance")
click(p.change)
p.budget:SetText("5")
click(p.cancel)
check(Z.char.route.budget==22500,"cancel draft edits")
click(p.change)
click(p.order)
click(p.save)
check(not Z.RouteLimit(other) and Z.RouteLimit(fast)==10500,"ordered route only constrains next stop")
check(not p.rows[3].action:IsVisible() and p.rows[3].later:IsVisible(),"future stops clearly separated")
click(p.clear)
check(Z.char.route~=nil,"require second click to clear progress")
click(p.clear)
check(not Z.char.route and p.edit:IsVisible(),"clear restarts editor")
add("IF")
add("IF")
p.budget:SetText("0")
click(p.save)
check(Z.RouteLimit(fast)==0 and not Z.Request(fast),"explicit zero is free rides only")
M.advance(4)
local free=ad("Glacier Sun","Ironforge",0)
assert(Z.Request(free))
local r=Z.ride
r.state="arrived"
assert(Z.Complete(r))
Z.RouteComplete(r)
W.OpenRoutes()
check(p.counter:GetText()=="1 of 2 complete" and Z.char.route.stops[1].paid==0,"free ride consumes exactly one duplicate")
click(p.change)
p.budget:SetText("")
click(p.save)
check(not Z.RouteLimit(fast) and Z.char.route.stops[1].paid==0,"optional budget in ordered mode")
M.advance(5)
assert(Z.Request(fast))
Z.ride.state="arrived"
assert(Z.Complete(Z.ride))
W.OpenRoutes()
check(p.counter:GetText()=="2 of 2 complete" and not p.action:IsVisible(),"completed journey")
for _,bad in ipairs({
    {budget=0/0,stops={{dest="Ironforge"}}},
    {any=true,stops={{dest="Ironforge"}}},
    {stops={{dest="|Hbad|h"}}},
    {stops={{dest="Ironforge",paid=-1,tip=0}}},
    {stops={{dest="Ironforge",paid=5000,tip="tip"}}},
    {stops={{},{},{},{},{},{}}},
}) do
    Z.char.route=bad
    Z.InitRoute()
    check(not Z.char.route,"malformed route rejected")
end
print(("Passed %d journey planner checks under %s"):format(n,_VERSION))
