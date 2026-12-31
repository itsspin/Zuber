-- Use actual Party packets and the closed-window tracker. Nothing here
-- targets, invites, whispers, books a ride, or renews a check-in.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,reducedMotion=true}
M.class="MAGE"
function UnitClass(unit)
    local class=unit=="party1" and "WARLOCK" or M.class
    return class,class
end
function UnitIsAFK(unit) return M.away==unit end
local Z=M.load()
local W,P,R=Z.ui,Z.party,Z.Rally
local place="Blackrock Depths"
local caster,first,second,rider="Ember Vale","Misty Rose","Ash Light","River Moss"
local function packet(name,body)
    M.event("CHAT_MSG_ADDON","ZUBER_P",body,"PARTY",name)
end
local function report(name,state)
    local at=GetServerTime()
    packet(name,"1~"..at.."~"..state.."~"..place)
    return at
end
local function claim(lockStamp,riderStamp,name)
    packet(caster,table.concat({"3",GetServerTime(),"A",lockStamp,riderStamp,Z.Key(name)},"~"))
end
M.login()
M.advance(15)
M.group={caster,first,second,rider}
M.event("GROUP_JOINED")
W.OpenParty("BRD")
W.window:Hide()
local t=W.tracker
local lockStamp=report(caster,"W")
report(first,"C")
report(rider,"N")
M.advance(2)
assert(not t:IsVisible() and not t.rallyTimer,"the group cannot opt us in")
for _,state in ipairs({"T","D"}) do
    assert(P.Share(place,state))
    M.advance(1)
    assert(not t:IsVisible() and not t.rallyTimer)
end

assert(P.Share(place,"N"))
M.advance(1)
assert(t:IsVisible() and t.phase==2 and t.title:GetText():find("BRD entrance"))
assert(t.note:GetText():find("one more clicker"))
report(second,"C")
M.advance(1)
assert(t.phase==3 and t.note:GetText():find("No. 2 in line",1,true))
M.away="party2"
M.event("PLAYER_FLAGS_CHANGED",M.away)
M.advance(1)
assert(t.phase==2 and t.note:GetText():find("one more clicker"))
M.away=nil
M.event("PLAYER_FLAGS_CHANGED","party2")
M.advance(1)
assert(t.phase==3)
report(rider,"D")
M.advance(1)
assert(t.note:GetText():find("No. 1 in line",1,true))
local frames,sent,reads,board=#M.frames,#M.sent,0,R.Board
R.Board=function(...) reads=reads+1 return board(...) end
for i=1,100 do W.UpdateTracker() end
M.advance(10)
assert(reads==0,"unrelated board traffic must not rescan the group")

claim(lockStamp,P.Mine().stamp,M.player)
M.advance(1)
assert(t.phase==4 and t.note:GetText():find(caster) and t.meters[4].value==1)
M.advance(R.ttl)
assert(t.phase==3 and not t.note:GetText():find(caster),"expires without another packet")
assert(#M.sent==sent and #M.frames==frames and reads<=3)
R.Board=board
t:Click("RightButton")
assert(P.Mine() and not t:IsVisible() and not t.rallyTimer)
report(rider,"N")
M.advance(1)
assert(not t:IsVisible(),"a fresh report must not undo a dismissal")
W.OpenParty(place)
W.window:Hide()
assert(t:IsVisible() and t.rallyTimer)
t:Click()
assert(W.view=="rally" and W.rally.place:GetText()==place and W.rally:IsVisible())
assert(not t:IsVisible() and not t.rallyTimer)
W.window:Hide()

-- A replaced check-in cannot be opened by a stale press. Toast, alert
-- and unfinished trip all retain precedence over the free group line.
t:GetScript("OnMouseDown")(t)
assert(P.Share("Excavation Site: Wetlands","C"))
t:Click()
assert(not Z.IsOpen() and t.title:GetText()=="Excavation Site: Wetlands")
W.Toast("One moment","Checking")
assert(not t:IsVisible() and not t.rallyTimer)
M.advance(5)
assert(t:IsVisible() and t.rally)
Z.summary={receipt={},d={dest="Undercity"},price=10000}
W.UpdateTracker()
assert(t.note:GetText()=="Rate your driver" and not t.rallyTimer)
Z.summary.receipt.stars=5
W.UpdateTracker()
assert(t.rally)
Z.summary=nil
assert(Z.Watch("Undercity"))
local fields={"Undercity",1458,512,610,9000,"","open",3,5,"A",Z.VERSION}
fields[13],fields[29],fields[32],fields[40]=0,"F","F7001","Z1"
M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(fields,1,40)),"WHISPER","Silver Star")
M.advance(5)
assert(t.offer and not t.rallyTimer and t.note:GetText():find("Silver Star"))
Z.DismissAlert(t.offer)
M.advance(1)
assert(t.rally and not t.offer)

-- Helper and caster views follow the same check-ins as the full board.
local riderStamp=report(rider,"N")
assert(P.Share(place,"C"))
M.advance(1)
assert(t.note:GetText():find("Ready to click"))
claim(lockStamp,riderStamp,rider)
M.advance(1)
assert(t.phase==4 and t.note:GetText():find("portal"))
report(first,"D")
report(second,"D")
M.advance(1)
assert(t.phase==2 and t.note:GetText():find("one more clicker"),"a pairing alone cannot make a crew ready")
report(first,"C")
report(second,"C")
report(rider,"D")
M.advance(1)
assert(t.phase==3 and t.note:GetText():find("No one waiting"))
M.class="WARLOCK"
assert(P.Share(place,"W"))
riderStamp=report(rider,"N")
M.advance(1)
assert(t.note:GetText():find("Next") and t.note:GetText():find(rider))
assert(R.Claim(place,Z.Key(rider),riderStamp))
M.advance(1)
assert(t.phase==4 and t.note:GetText():find(rider))
assert(R.Release(place,Z.Key(rider),riderStamp))
M.advance(1)
assert(t.phase==3)
assert(P.Share(place,"X"))
M.advance(1)
assert(not t:IsVisible() and not t.rallyTimer)

assert(P.Share(place,"N"))
sent=#M.sent
M.advance(P.ttl-18)
assert(t:IsVisible() and t.note:GetText():find("Refresh"))
M.advance(19)
assert(not t:IsVisible() and not t.rallyTimer and #M.sent==sent)
assert(P.Share(place,"N"))
M.advance(1)
assert(t:IsVisible())
M.group={}
M.event("GROUP_LEFT")
M.advance(1)
assert(not t:IsVisible() and not t.rallyTimer and not Z.ride)
assert(#M.chat==0 and #M.invites==0)
print("Passed Rally tracker roles, claims, deadlines, priority, dismissal and quiet updates.")
