-- Meeting points use group identity and an explicit leader action. Pins
-- never double as check-ins, bookings, map pins or public announcements.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
ZuberCharacter={pinnedStops={"Ironforge"}}
local alice,bob,guest="Ember Vale","River Moss","Blue Leaf"
local leader,offline="player"
local ids={[alice]="Player-7001-00000001",[bob]="Player-7001-00000002",[guest]="Player-7001-00000003"}
local guid=UnitGUID
function UnitGUID(unit)
    local first,last=UnitName(unit)
    return first and ids[first.." "..(last or "")] or guid(unit)
end
function UnitIsConnected(unit) return unit~=offline end
function UnitIsGroupLeader(unit) return unit==leader end
function UnitIsGroupAssistant(unit) return unit=="party2" end
local Z=M.load()
local W,P,B=Z.ui,Z.party,Z.Beacon
local stop,other="Blackrock Depths","Upper Blackrock Spire"
local function receive(body,who,dist)
    M.event("CHAT_MSG_ADDON","ZUBER_P",body,dist or "PARTY",who or alice)
end
local function pin(place,offset)
    return "4~"..(GetServerTime()+(offset or 0)).."~"..(place or "")
end
local function query(who)
    receive("2~"..GetServerTime().."~Q",who)
end
local function join(group,role)
    M.group,leader=group,role
    M.event("GROUP_JOINED")
    M.event("GROUP_ROSTER_UPDATE")
end
local function sent(n,body,dist)
    assert(#M.sent==n,"expected "..n.." packets, saw "..#M.sent)
    local last=M.sent[n]
    if body then
        assert(last.text==body and last.distribution==(dist or "PARTY"))
        assert(last.prefix=="ZUBER_P" and not last.target)
    end
    assert(#M.chat==0 and #M.invites==0 and not Z.ride and not Z.net.scan)
    assert(#Z.char.pinnedStops==1 and Z.char.pinnedStops[1]=="Ironforge")
end
M.login()
M.advance(15)
assert(B.ttl==600 and not B.CanPin(P.Board()) and not B.Set(stop))
join({alice,bob},"player")
for _,kind in ipairs({"pvp","arena"}) do
    M.instance=kind
    assert(not B.Set(stop) and not B.Get())
end
M.instance=nil
M.combat=true
assert(not B.Set(stop))
M.combat=false
Z.ride={}
assert(not B.Set(stop))
Z.ride=nil
Z.drive.active=true
assert(not B.Set(stop))
Z.drive.active=false
for _,bad in ipairs({"","BRD","Unknown","|cff00ff00"..stop,"BRD~",42,{}}) do assert(not B.Set(bad)) end
assert(not B.Set(nil))
sent(0)

-- An unavailable transport must leave the previous pin untouched. A
-- failed update cannot start a cooldown or schedule an automatic retry.
M.sendResult=3
assert(not B.Set(stop) and not B.Get())
sent(1,pin(stop))
M.advance(4)
sent(1)
M.sendResult=nil
local original=pin(stop)
assert(B.CanPin(P.Board()) and B.Set(stop) and B.Get().body==original)
assert(not P.Mine() and not B.Set(other))
M.advance(3)
M.sendResult=false
assert(not B.Set(nil) and B.Get().body==original)
sent(3,pin(nil))
M.sendResult=nil
local send=C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage=function() error("transport unavailable") end
assert(not B.Set(other) and B.Get().body==original)
C_ChatInfo.SendAddonMessage=send

-- A leader who has not checked in may still answer one late group sync.
-- Preserve the exact original timestamp and destination. Coalesce bursts.
M.advance(63)
Z.char.blocks[Z.Key(alice)]=true
query()
M.advance(2)
Z.char.blocks[Z.Key(alice)]=nil
query()
M.combat=true
M.advance(2)
M.combat=false
sent(3)
for i=1,40 do query(i%2==0 and alice or bob) end
M.advance(.1)
sent(3)
M.advance(3)
sent(4,original)
assert(not P.Mine() and B.HasReply())
query()
M.advance(31)
sent(4)
query()
leader="party1"
M.event("PARTY_LEADER_CHANGED")
M.advance(2)
assert(not B.Get() and not B.HasReply() and not Z.SuggestedStop())
assert(not B.CanPin(P.Board()) and not B.Set(stop))
sent(4)

-- Incoming pins are exact names from the current, unambiguous leader.
for _,bad in ipairs({"4~x~"..stop,"4~01234567890~"..stop,pin("BRD"),pin("Unknown"),
        pin(stop).."~"..other,pin(stop).."\n",pin(stop,-600),pin(stop,4),pin(string.rep("X",160))}) do
    receive(bad)
end
for _,dist in ipairs({"RAID","WHISPER","GUILD","CHANNEL","INSTANCE_CHAT"}) do receive(pin(stop),alice,dist) end
for _,who in ipairs({M.player,guest,bob,alice.."-CAMWOW9000"}) do receive(pin(stop),who) end
offline="party1"
receive(pin(stop))
offline=nil
M.secret=alice
receive(pin(stop))
M.secret=nil
Z.char.blocks[Z.Key(alice)]=true
receive(pin(stop))
Z.char.blocks[Z.Key(alice)]=nil
assert(not B.Get() and not Z.SuggestedStop())
join({alice,alice},"party1")
receive(pin(stop))
assert(not B.Get())
join({alice,bob},"party1")
W.OpenRally(other)
local active=pin(stop)
receive(active)
W.Draw()
assert(B.Get().key==Z.Key(alice) and not B.HasReply() and not P.Mine())
local choice,why=Z.SuggestedStop()
assert(choice==stop and why=="Leader's pin")
assert(W.rallyPlace==other and W.rally.pin.action=="follow","a pin cannot move the current view")
Z.char.suggestionsOff=true
assert(not Z.SuggestedStop() and B.Get().place==stop)
Z.char.suggestionsOff=nil
W.rally.pin:Click()
assert(W.rallyPlace==stop and not P.Mine())
W.window:Hide()
query(bob)
M.advance(2)
sent(4)

-- A replacement wins over delayed packets. A clear at the same timestamp
-- wins in both arrival orders. Clearing or viewing cannot change a request.
assert(P.Share(stop,"N"))
local mine=P.Mine()
local updated=pin(other)
receive(updated)
receive(active)
receive(pin(stop))
assert(B.Get().place==other and P.Mine()==mine and Z.SuggestedStop()==other)
receive(pin(nil))
receive(updated)
receive(active)
assert(not B.Get() and not Z.SuggestedStop() and P.Mine()==mine)
M.advance(1)
receive(pin(nil))
receive(pin(stop))
assert(not B.Get())
sent(5)

-- The same name on a replacement GUID cannot inherit a pin. A change
-- in slots alone leaves a legitimate leader's pin visible.
M.advance(2)
receive(pin(stop))
assert(B.Get().place==stop)
M.group[1],M.group[2],leader=bob,alice,"party2"
M.event("GROUP_ROSTER_UPDATE")
assert(B.Get().place==stop)
ids[alice]="Player-7001-00000004"
M.event("GROUP_ROSTER_UPDATE")
assert(not B.Get() and not Z.SuggestedStop())
receive(pin(other))
assert(B.Get().place==other)
M.group={}
M.event("GROUP_LEFT")
assert(not B.Get() and not P.Mine() and not Z.SuggestedStop())

-- A delayed sync is canceled on group turnover. In a raid only RAID
-- packets count, and no packet can renew a previously shared timestamp.
join({alice,bob},"player")
assert(B.Set(stop))
query()
M.event("GROUP_LEFT")
M.raid=true
join({alice,guest},"raid2")
M.advance(4)
sent(6)
assert(not B.Get())
local aging=pin(other,-598)
receive(aging)
assert(not B.Get())
receive(aging,alice,"RAID")
assert(B.Get().place==other and Z.SuggestedStop()==other)
M.advance(1)
receive(aging,alice,"RAID")
M.advance(1)
assert(not Z.SuggestedStop() and not B.Get())
receive(aging,alice,"RAID")
assert(not B.Get())
leader="player"
M.event("PARTY_LEADER_CHANGED")
assert(B.Set(other))
sent(7,pin(other),"RAID")
M.advance(B.ttl)
assert(not B.Get() and not B.HasReply() and not Z.SuggestedStop())
sent(7)

M.raid=false
join({M.player,guest},"player")
assert(not B.CanPin(P.Board()) and not B.Set(stop),"ambiguous player identity must not publish a pin")
sent(7)
print("Passed leader pin authority, sync, roster turnover, expiry, replay, optional picks and send failures.")
