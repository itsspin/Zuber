-- Preserve the booking constraints if the group breaks up, even across a
-- reload. Neither a failed request nor an alert should book a second ride.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local place="Undercity"
local function ad(name,price,queue,crew,pace)
    local f={place,1458,510,620,price,"","open",crew or 3,4,"A",Z.VERSION}
    f[13],f[29],f[32],f[39],f[40]=queue,"F","F7001",pace,"Z1"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
    return Z.rows[Z.Key(name)]
end
local function busy()
    local r=assert(Z.ride)
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("N",r.id,"busy"),"WHISPER",r.addr)
    M.advance(.5)
    assert(not Z.ride and Z.summary.fallback)
end
local function click(b)
    assert(b:IsVisible() and b:IsEnabled())
    b:Click()
end
local first,second="Night Ash","Fire Cloud"
local pace="P1:4:9:11"
local a=ad(first,6100,1,nil,pace)
Z.char.stars[a.key]=true
W.OpenChoices(place,"find",true)
local p=W.choices
assert(p.solo:IsVisible() and not p.cards[2]:IsVisible() and p.cards[1].mode=="cheapest")
click(p.solo.buttons[2])
assert(p.cards[1].mode=="fastest" and not Z.ride)
click(p.cards[1].go)
click(W.trip.book)
assert(Z.ride.saved and Z.ride.mode=="fastest")
click(W.tabs.ride)
assert(W.view=="find")
busy()
assert(W.tabs.ride.label:GetText()=="My ride")
click(W.tabs.ride)
local alt=W.trip.alternative
assert(alt:IsVisible() and alt.action=="browse" and not alt.d)
click(alt.go)
assert(W.spot==place and W.saved and #M.chat==1)
M.advance(59)
Z.char.stars[Z.Key(second)]=true
local b=ad(second,5200,1,nil,pace)
local rules={place=place,world=Z.World(),fare=6500,fullCrew=true,ahead=1}
W.OpenChoices(place,"find",true,rules)
click(p.solo.buttons[2])
click(p.cards[1].go)
click(W.trip.book)
assert(Z.ride and Z.ride.d==b and Z.ride.rules==rules)
busy()
assert(alt.action=="watchAgain" and not alt.d)
a=ad(first,6000,1,nil,pace)
W.Draw()
assert(not alt.d,"first driver returned too soon")
M.advance(62)
a=ad(first,6000,1,nil,pace)
b=ad(second,3000,0,nil,pace)
W.Draw()
assert(alt.d==a and not Z.MatchExclusions(place)[a.key] and Z.MatchExclusions(place)[b.key])
ad(first,6501,0,nil,pace)
W.Draw()
assert(not alt.d and alt.action=="watchAgain")
click(alt.go)
assert(Z.net.watch and W.saved and W.spot==place and #M.chat==2)
local function verify(w)
    assert(w.fare==6500 and w.fullCrew and w.ahead==1 and w.saved and w.mode=="fastest")
end
verify(Z.net.watch)
SlashCmdList.ZUBER("alert UC")
local alert=W.alerts
assert(alert.rules:GetText():find("Saved") and alert.rules:GetText():find("Fastest"))
click(alert.save)
verify(Z.net.watch)
ad("Unknown Dawn",1000,0,nil,pace)
ad(first,6100,2,nil,pace)
ad(first,6100,1,2,pace)
ad(first,6100,1)
W.Draw()
assert(not alert.best and not Z.net.opening and Z.net.watch)
a=ad(first,6100,1,nil,pace)
assert(Z.net.opening and not Z.net.watch and #M.chat==2)
W.ReviewAlert(Z.net.opening)
assert(W.quote==a and W.quoteMode=="fastest" and W.quoteSaved)
click(W.trip.book)
assert(Z.ride and #M.chat==3)
M.group={first}
M.event("GROUP_ROSTER_UPDATE")
M.advance(1)
Z.SaveRide()
assert(Z.char.resume and Z.char.resume.pick=="fastest")
Z.ride=nil
assert(Z.RestoreRide())
assert(Z.ride.saved and Z.ride.mode=="fastest" and Z.ride.d.node==7001)
verify(Z.ride.rules)
M.group={}
M.event("GROUP_ROSTER_UPDATE")
M.advance(10)
assert(not Z.ride and Z.summary.fallback and Z.summary.saved and Z.summary.mode=="fastest")
assert(#M.chat==3 and not alt.d and alt.action=="watchAgain")
print("Passed saved-only picks, separate retry timers, missed rides, edited alerts and reconnect with the original fare, crew and queue.")
