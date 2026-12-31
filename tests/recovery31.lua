-- Failed requests and stale quotes can offer another ride, but only the
-- rider can choose that quote, ask for an alert or send another request.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local stop="Undercity"
local function ad(who,price,spot,score,line,team)
    local f={spot or stop,1458,511,606,price,"","open",team or 3,4,"A",Z.VERSION}
    f[13],f[29],f[32],f[40]=line or 0,"F","F7001",score or "Z1"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",who)
    return Z.rows[Z.Key(who)]
end
local function click(b)
    assert(b:IsVisible() and b:IsEnabled(),b.label:GetText())
    b:Click()
end
local function busy(r)
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("N",r.id,"busy"),"WHISPER",r.addr)
    W.Draw()
    assert(not Z.ride and Z.summary.fallback)
end
local first=ad("Ash Grove",7800)
W.Review(first)
local trip=W.trip
local alt=trip.alternative
click(trip.book)
local r=assert(Z.ride)
local sent=#M.sent
busy(r)
assert(alt.rules.recovery and alt.rules.fare==7800 and alt.why:GetText():find("78s"))
assert(alt.listen:IsVisible() and alt.listen:GetRight()<alt.go:GetLeft())
local frames=#M.frames
for i=1,24 do W.Draw() end
M.advance(6)
assert(#M.frames==frames and #M.chat==1 and not Z.net.scan)
assert(#M.sent==sent+1 and M.sent[#M.sent].distribution=="CHANNEL" and M.sent[#M.sent].text:match("^Q~1~"),
    "one shared refresh, no requests or driver probes")
ad("Dawn Leaf",7801)
ad("West Road",4500,"Ironforge")
ad("Low Rate",3000,nil,"Z1:220:10")
ad("Ash Grove",4000)
W.Draw()
assert(not alt.d and alt.listen:IsVisible())

-- A qualifying ad arrives after mouse-down but before the redraw.
alt.listen:GetScript("OnMouseDown")(alt.listen)
local nextRide=ad("North Star",7300,nil,"Z1:480:16")
click(alt.listen)
assert(not Z.net.watch and alt.d==nextRide and not alt.listen:IsVisible())
assert(alt.go.label:GetText()=="Review ride" and alt.fare:GetText()=="73s")
assert(alt.why:GetText():find("Reported 4.8/5",1,true))
Z.char.fareLimit=7200
W.Draw()
assert(not alt.d and alt.why:GetText():find("72s"))
Z.char.fareLimit=nil
Z.char.route={budget=7100,stops={{dest=stop}}}
W.Draw()
assert(not alt.d and alt.why:GetText():find("71s"))
Z.char.route=nil
M.money=6800
W.Draw()
assert(not alt.d and alt.why:GetText():find("68s"))
M.money=200000
W.Draw()
click(alt.go)
assert(not Z.ride and W.quote==nextRide and W.quoteRules.fare==7800 and #M.chat==1)
trip.book:GetScript("OnMouseDown")(trip.book)
ad("North Star",7300,nil,"Z1:210:9")
click(trip.book)
assert(not Z.ride and #M.chat==1 and not trip.book:IsEnabled())
assert(alt:IsVisible() and not alt.d and alt.listen:IsVisible())
click(alt.listen)
assert(Z.net.watch and Z.net.watch.fare==7800 and W.spot==stop)
ad("Late Dawn",7801)
assert(not Z.net.opening)
local good=ad("Late Dawn",7700)
assert(Z.net.opening and not Z.ride)
W.ReviewAlert(Z.net.opening)
assert(W.quote==good and #M.chat==1)
click(trip.book)
assert(Z.ride and Z.ride.key==good.key and #M.chat==2)
Z.Cancel()
assert(not Z.summary.fallback)

-- An accepted zero fare remains zero. Saved-only and pickup options stay
-- in force through group loss. Temporary roster churn gets no new request.
M.advance(5)
local free=ad("Gold Bell",6900,"Ironforge")
Z.char.stars[free.key]=true
W.Review(free,"Shortest line",true,nil,"line")
click(trip.book)
r=assert(Z.ride)
M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("A",r.id,0,8),"WHISPER",r.addr)
M.group={r.addr}
M.event("GROUP_ROSTER_UPDATE")
M.group={}
M.event("GROUP_ROSTER_UPDATE")
M.advance(2)
assert(Z.ride==r and not Z.summary)
M.advance(5)
assert(Z.summary.saved and Z.summary.mode=="line" and alt.rules.fare==0)
assert(alt.why:GetText():find("Free rides only"))
ad("West Road",0,"Ironforge")
Z.char.stars[Z.Key("Silver Oak")]=true
ad("Silver Oak",1,"Ironforge")
W.Draw()
assert(not alt.d)
local replacement=ad("Silver Oak",0,"Ironforge")
W.Draw()
assert(alt.d==replacement and #M.chat==3)
W.window:Hide()
W.UpdateTracker()
assert(W.tracker.title:GetText():find("Free") and W.tracker.note:GetText():find("Silver Oak"))
Z.char.stars[replacement.key]=nil
W.UpdateTracker()
assert(not W.tracker.note:GetText():find("Silver Oak"))
W.Show("trip")
assert(not alt.d and alt.listen:IsVisible())
local world=Z.char.world
Z.char.world=2
click(alt.listen)
assert(not Z.net.watch and not alt.listen:IsVisible() and alt.nameText:GetText()=="Realm changed")
Z.char.world=world
W.Draw()
click(alt.listen)
assert(Z.net.watch and Z.net.watch.mode=="line" and Z.net.watch.saved and Z.net.watch.fare==0)
Z.StopWatch()

-- The alert's explicit maximum is allowed even if the first driver was
-- cheaper. A new party size or queue can still disqualify a replacement.
M.advance(5)
local choice=ad("Sea Breeze",5800,"Darnassus")
local prefs={world=Z.World(),place=choice.dest,fare=6500,fullCrew=true,ahead=1}
W.Review(choice,"Ride alert",false,prefs)
click(trip.book)
busy(assert(Z.ride))
local other=ad("Summer Rose",6200,"Darnassus")
W.Draw()
assert(alt.d==other and alt.rules~=prefs and prefs.fare==6500 and not prefs.recovery)
assert(trip.safety:GetText():find("4s more"))
click(alt.go)
ad("Summer Rose",6200,"Darnassus",nil,2)
click(trip.book)
assert(not Z.ride and not alt.d and alt.action=="watchAgain")
ad("Summer Rose",6200,"Darnassus",nil,1,2)
W.Draw()
assert(not alt.d and #M.chat==4)

-- Never wake the network after the rider leaves. The tracker must still
-- pick up first-hand ads once an earlier driver's own timeout expires.
M.advance(60)
local a=ad("Cloud Lily",8100,"Stormwind")
W.Review(a)
click(trip.book)
busy(assert(Z.ride))
sent=#M.sent
W.window:Hide()
M.advance(10)
assert(#M.sent==sent and not Z.ride)
local b=ad("Rain Lily",8000,"Stormwind")
W.Show("trip")
assert(alt.d==b)
click(alt.go)
click(trip.book)
busy(assert(Z.ride))
W.window:Hide()
sent=#M.sent
M.advance(109)
ad("Cloud Lily",7900,"Stormwind")
W.UpdateTracker()
assert(not W.tracker.note:GetText():find("Cloud Lily"))
M.advance(3)
assert(W.tracker.note:GetText():find("Cloud Lily") and #M.sent==sent and #M.chat==6)
M.advance(10)
assert(not W.tracker:IsVisible() and not Z.summary.fallback and #M.sent==sent)
print("Passed guarded recovery, bounded discovery, live budgets, free and saved rides, manual alerts and price review.")
