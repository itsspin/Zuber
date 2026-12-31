-- Five passive exact-stop alerts, one saved-driver alert and several
-- independently reviewable results in the offline WoW client.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local Z=M.load()
local W,N=Z.ui,Z.net
M.login()
M.advance(15)
local function click(b)
    assert(b:IsVisible() and b:IsEnabled(),b.label and b.label:GetText() or "button")
    b:Click()
end
local function press(b)
    local f=assert(b:GetScript("OnMouseDown"))
    f(b)
end
local function silent()
    assert(#M.chat==0 and #M.invites==0 and not Z.ride)
    for _,msg in ipairs(M.sent) do assert(Z.Decode(msg.text)=="Q","unexpected outgoing communication") end
end
local function ad(name,place,price,state,ahead,team,world)
    local f={place,1458,510,419,price or 8200,"",state or "open",team or 3,4,"A",Z.VERSION}
    world=world or "F"
    f[13],f[29],f[32],f[40]=ahead or 0,world,world.."7001","Z1"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
    return Z.rows[Z.Key(name)]
end
assert(not W.alerts and not Z.SetSavedWatch(true))
SlashCmdList.ZUBER("alerts")
local p=W.alerts
local list=assert(p.list)
assert(list:IsVisible() and not p.editor:IsVisible() and not list.favorite:IsEnabled())
assert(not list.clear:IsEnabled() and not W.stops)
list.input:SetText("uc")
click(list.add)
assert(p.editor:IsVisible() and p.place:GetText()=="Undercity")
p.amount:SetText("1.2")
click(p.ahead[2])
click(p.crew)
click(p.save)
local first=Z.WatchFor("Undercity")
assert(first.fare==12000 and first.ahead==0 and first.fullCrew and list:IsVisible())
M.advance(20)
W.OpenAlerts("Ironforge")
assert(p.add:IsVisible())
click(p.add)
assert(#Z.alertSlots==2 and Z.WatchFor("Undercity")==first)
click(p.manage)
local second=Z.WatchFor("Ironforge")
assert(list.rows[2].slot==second)
click(list.rows[2].action)
click(p.back)
assert(list:IsVisible())
-- Renewing one slot keeps its custom rules and the others' exact deadlines.
SlashCmdList.ZUBER("watch UC")
first=Z.WatchFor("Undercity")
assert(first.fare==12000 and first.ahead==0 and first.fullCrew and Z.WatchFor("Ironforge")==second)
assert(#Z.alertSlots==2)
for _,place in ipairs({"Blackrock Depths","Stormwind","Dire Maul"}) do assert(Z.Watch(place,{})) end
assert(#Z.alertSlots==5 and not Z.Watch("Darnassus") and Z.WatchFor("Ironforge")==second)
assert(not Z.Watch("Undercity",{ahead=2}) and Z.WatchFor("Undercity")==first)
Z.char.stars["frost moon"]=true
W.Draw()
assert(not list.add:IsEnabled())
list.input:SetText("uc")
assert(list.add:IsEnabled() and list.add.label:GetText()=="Edit alert")
list.input:SetText("")
click(list.favorite)
assert(N.alertCount==6 and Z.savedWatch and #M.sent==0)
local frames=#M.frames
for i=1,50 do W.DrawAlerts() end
assert(#M.frames==frames)
W.window:Hide()
local wallet,reads=GetMoney,0
GetMoney=function() reads=reads+1 return wallet() end
M.advance(10)
ad("Random Sky","Gadgetzan")
ad("Frost Moon","Unrecognized outpost")
ad("Frost Moon","Darnassus",10000,nil,0,3,"G")
ad("Frost Moon","Darnassus",10000,"busy")
ad("Ruins Only","Blackrock Depths")
ad("Busy Bee","Undercity",13000)
ad("Above Limit","Undercity",10000,nil,2)
ad("Missing Hands","Undercity",10000,nil,0,2)
assert(not N.opening and N.alertCount==6 and reads==0 and #M.sent==0)
GetMoney=wallet
local a=ad("First Chance","Undercity",11500)
local firstOffer=N.opening
assert(firstOffer and firstOffer.d==a and not Z.WatchFor("Undercity"))
assert(not Z.Watch("Undercity") and N.opening==firstOffer,"a pending fare cannot be overwritten")
local b=ad("Second Chance","Ironforge",9500)
local c=ad("Frost Moon","Darnassus",10200)
assert(N.readyAlerts==3 and N.opening==firstOffer and W.toast.basic.offer==firstOffer)
assert(Z.savedWatch.offer.rules.place=="Darnassus" and Z.savedWatch.offer.rules.saved)
assert(Z.AlertOffer(Z.savedWatch.offer)==c)
b=ad("Second Chance","Ironforge",9500)
assert(N.readyAlerts==3 and #M.sent==0)
M.advance(5)
assert(W.tracker.offer==firstOffer)
-- A pending receipt takes precedence over review, without consuming alerts.
Z.summary={reviewOnly=true,d=a,price=a.price,text="Review ride"}
W.ReviewAlert(firstOffer)
assert(W.view=="trip" and N.readyAlerts==3)
Z.summary=nil
W.OpenWatchList()
click(list.favorite)
assert(W.view=="trip" and W.quote==c and W.quoteSaved and W.quoteRules.saved)
assert(N.opening==firstOffer and N.readyAlerts==2 and not Z.savedWatch and not Z.ride)
Z.char.stars["frost moon"]=nil
W.trip.book:Click()
assert(not Z.ride and not Z.AlertQuoteMatches(c,W.quoteRules))
W.OpenWatchList()
click(list.rows[1].action)
assert(W.view=="trip" and W.quote==b and N.opening==firstOffer and N.readyAlerts==1)
-- The old timer must not overwrite another result, even on a stale click.
W.OpenWatchList()
press(list.rows[1].remove)
ad("First Chance","Undercity",14000)
M.advance(2)
assert(not N.opening and not Z.AlertOffer(firstOffer) and N.alertCount==3)
click(list.rows[1].remove)
assert(N.alertCount==3,"mouse-up cannot remove the next watch")
click(list.rows[1].remove)
assert(N.alertCount==2)
-- Changes since the first destructive click always require new confirmation.
click(list.clear)
assert(Z.Watch("Darnassus"))
click(list.clear)
assert(N.alertCount==3)
click(list.clear)
assert(N.alertCount==0 and not N.watch and not Z.savedWatch and not N.opening)
silent()

-- No additional send, inventory read or allocation from five idle alerts.
W.window:Hide()
M.advance(82)
local before=#M.sent
frames,reads=#M.frames,0
GetMoney=function() reads=reads+1 return wallet() end
assert(Z.Watch("Ironforge"))
M.advance(18)
Z.char.stars["summer rain"]=true
assert(Z.SetSavedWatch(true))
for _,dest in ipairs({"Darnassus","Orgrimmar","Undercity","Blackrock Depths"}) do assert(Z.Watch(dest,{})) end
M.advance(582)
assert(not Z.WatchFor("Ironforge") and N.alertCount==5 and Z.savedWatch)
assert(#M.sent==before and reads==0 and #M.frames==frames)
GetMoney=wallet
local door=ad("Summer Rain","BRD entrance")
assert(N.readyAlerts==1 and not Z.savedWatch and N.opening.rules.saved and Z.AlertOffer(N.opening)==door)
M.advance(18)
assert(N.alertCount==1 and N.opening and not N.watch,"each offer has its own 45s review window")
M.advance(28)
assert(N.alertCount==0 and not N.opening and not W.tracker:IsVisible())
assert(#M.sent==before)
silent()

-- Local filters must not leak alerts across realms, rides or shifts.
assert(Z.Watch("Ironforge") and Z.Watch("Undercity") and Z.SetSavedWatch(true))
Z.char.world=2
M.advance(2)
assert(N.alertCount==0 and not N.watch and not Z.savedWatch)
Z.char.world=1
assert(Z.Watch("Darnassus") and Z.SetSavedWatch(true))
ad("Summer Rain","Ironforge")
assert(N.readyAlerts==1 and Z.savedWatch.offer and N.watch.place=="Darnassus")
W.OpenWatchList()
click(list.dismiss)
assert(not Z.savedWatch and not N.opening and Z.WatchFor("Darnassus"))
Z.StopWatch("Darnassus")
assert(Z.Watch("Ironforge") and Z.Watch("Undercity") and Z.SetSavedWatch(true))
ad("Frost Flake","Ironforge")
assert(N.opening)
SlashCmdList.ZUBER("watch off")
assert(N.alertCount==0 and not N.opening and not W.toast:IsVisible())
W.ShowOpening(nil)
click(W.watch)
assert(list:IsVisible())
click(list.back)
W.SelectSpot("Orgrimmar")
assert(Z.Watch("Tarren Mill"))
W.Draw()
assert(W.match.action=="watch" and W.match.go.label:GetText()=="Watch spot")
click(W.match.go)
assert(Z.WatchFor("Tarren Mill") and Z.WatchFor("Orgrimmar"))
click(W.match.go)
assert(Z.WatchFor("Tarren Mill") and not Z.WatchFor("Orgrimmar"))
assert(Z.SetSavedWatch(true))
W.Show("drive")
click(W.setup.start)
assert(Z.drive.active and N.alertCount==0 and not Z.Watch("Undercity") and not Z.SetSavedWatch(true))
W.OpenWatchList()
assert(W.view=="drive")
assert(not Z.ride and #M.chat==0 and #M.invites==0)
print("Passed five private stop alerts, saved driver openings, receipt hold, independent expiry, click races and idle bounds.")
