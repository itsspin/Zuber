-- Driver integration through the real TOC and the mock game event bus.
local M = dofile("tests/Client.lua")
math.randomseed(698)
local Z = M.load("Zuber")
M.login()
M.advance(15)
local count, queue = 0, Z.drive.queue
local function check(v, why)
    assert(v, why)
    count = count + 1
end
local function whisper(name, body)
    M.event("CHAT_MSG_ADDON","WUBER",body,"WHISPER",name)
end
local function ask(name,id)
    whisper(name,"R~1~"..id.."~Stormwind~15000~2~55")
end
local function sent(name, body)
    for _,p in ipairs(M.sent) do
        if p.distribution == "WHISPER" and p.target == name and p.text == body then return true end
    end
end
local function cast(target, guid)
    M.event("UNIT_SPELLCAST_SENT","player",target,guid,698)
    M.event("UNIT_SPELLCAST_START","player",guid,698)
end
local function channel(guid)
    M.event("UNIT_SPELLCAST_SUCCEEDED","player",guid,698)
    M.event("UNIT_SPELLCAST_CHANNEL_START","player",guid,698)
end
local function ratings()
    return (Z.char.driverRatings or {}).count or 0
end

Z.char.autoInvite = true
local addr = "Aria Moon-CAMWOWUS1Realm1PvE"
ask(addr,"qwerTy")
M.advance(2)
check(#queue == 0 and #M.invites == 0,"inactive drivers never invite")
check(Z.StartDrive("Stormwind",15000),"open shift")
whisper(addr,"R~1~qwerTy~Stormwind~15500")
whisper(addr,"R~1~qwerTy~Stormwind~15000~2~55~~~5000")
whisper(addr,"R~1~qwerTy~Ironforge~15000")
M.event("CHAT_MSG_ADDON","WUBER","R~1~qwerTy~Stormwind~15000","CHANNEL",addr,nil,nil,3,"WuberRideA")
check(#queue == 0 and #M.invites == 0,"reject stale destination, changed price, counteroffer and public request")
M.combat = true
ask(addr,"qwerTy")
M.advance(3)
local row = queue[1]
check(row and row.state == "pending" and #M.invites == 0,"combat defers invitation")
check(row.tier == 2 and row.rides == 55,"rider pass received")
M.combat = false
M.advance(2)
check(row.state == "invited" and #M.invites == 1 and M.invites[1] == "Aria Moon","invite uses Forever character name")
check(sent(addr,"A~1~qwerTy~15000~5") and sent(addr,"S~1~qwerTy~invited"),"confirmation and invite sent to original address")
ask(addr,"qwerTy")
whisper("Other Rider","C~1~qwerTy")
whisper(addr,"T~1~qwerTy~5")
M.advance(4)
check(#queue == 1 and #M.invites == 1 and ratings() == 0,"duplicate request, wrong cancellation and early rating ignored")
M.group = {"Aria Moon"}
M.event("GROUP_ROSTER_UPDATE")
check(row.joined and row.state == "invited","rider joined")

-- The target reported at the start of the ritual stays bound through the
-- channel even if the player changes selection before it ends.
M.target = "Aria Moon"
cast("Other Rider","Cast-1")
M.event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-1",698)
M.event("UNIT_SPELLCAST_START","party1","Cast-2",698)
M.event("UNIT_SPELLCAST_START","player","Cast-3",123)
M.advance(2)
check(row.state == "invited","unrelated target, caster and spell ignored")
M.target = "Other Rider"
cast("Aria Moon","Cast-4")
check(row.state == "summoning" and sent(addr,"S~1~qwerTy~summoning"),"targeted ritual announces casting")
M.event("UNIT_SPELLCAST_INTERRUPTED","player","Cast-3",698)
check(row.state == "summoning","stale interrupt cannot reset ritual")
channel("Cast-4")
M.advance(3)
check(row.state == "summoning","cast succeeds before channel ends")
M.event("UNIT_SPELLCAST_CHANNEL_STOP","player","Cast-4",698)
M.event("UNIT_SPELLCAST_INTERRUPTED","player","Cast-4",698)
M.advance(2)
check(row.state == "invited" and sent(addr,"S~1~qwerTy~failed"),"interrupted ritual remains retryable")
check(not sent(addr,"S~1~qwerTy~portal"),"interrupted cast never reports a portal")
cast("Aria Moon","Cast-5")
channel("Cast-5")
M.advance(3)
M.event("UNIT_SPELLCAST_CHANNEL_STOP","player","Cast-5",698)
M.advance(2)
check(row.state == "portal" and sent(addr,"S~1~qwerTy~portal"),"successful ritual")
check(not Z.DriverArrived("wrong rider") and not Z.DriverPaid("wrong rider"),"other trade partners ignored")
check(Z.DriverArrived("aria moon") and row.state == "arrived" and sent(addr,"S~1~qwerTy~arrived"),"driver arrival")
whisper("Aria Moon-CAMWOWEU1Realm1PvP","T~1~qwerTy~1")
whisper(addr,"T~1~oTherX~1")
whisper(addr,"T~1~qwerTy~0")
whisper(addr,"T~1~qwerTy~6")
check(not row.stars and ratings() == 0,"ratings require matching sender, trip and valid score")
whisper(addr,"T~1~qwerTy~5")
check(ratings() == 0,"hold rating until actual completion")
check(Z.DriverPaid("aria moon") and #queue == 0 and sent(addr,"S~1~qwerTy~paid"),"trade completes exact ride")
whisper(addr,"T~1~qwerTy~1")
check(not Z.DriverPaid("aria moon") and ratings() == 1 and Z.char.driverRatings.sum == 5,"trade and rating counted once")
ask(addr,"qwerTy")
M.advance(4)
check(#queue == 0 and #M.invites == 1,"stale request after completion")

-- A blocked game action stays manual. A silent invitation times out once
-- and returns to the same manual action without a second automatic call.
local original, denied = C_PartyInfo.InviteUnit, 0
C_PartyInfo.InviteUnit = function() denied = denied + 1 error("mock invite blocked") end
ask("Blocked Invite","abcdef")
M.advance(8)
check(queue[1].state == "accepted" and denied == 1,"blocked call is not repeated")
C_PartyInfo.InviteUnit = original
check(Z.DriverAction(queue[1],"invite") and #M.invites == 2,"manual invite after blocked call")
M.advance(62)
check(queue[1].state == "accepted" and #M.invites == 2,"unconfirmed invite returns to manual control")
check(Z.DriverAction(queue[1],"invite") and #M.invites == 3,"manual retry")
whisper("Blocked Invite","C~1~abcdef")
whisper("Blocked Invite","T~1~abcdef~5")
check(#queue == 0 and ratings() == 1,"cancelled trips cannot be rated")
M.advance(3)
Z.char.autoInvite = false
ask("Manual Only","aBCdef")
M.advance(4)
check(queue[1].state == "pending" and #M.invites == 3,"automatic invitation disabled")
check(Z.DriverAction(queue[1],"decline") and sent("Manual Only","N~1~aBCdef~busy"),"manual decline")
ask("Manual Only","aBCdef")
check(#queue == 0,"cannot requeue a declined request")

-- An outstanding invite reserves the only remaining seat.
M.advance(5)
Z.char.autoInvite = true
M.group = {"Helper One","Helper Two","Group Member"}
ask("Seat One","OneOne")
ask("Seat Two","TwoTwo")
M.advance(6)
check(#M.invites == 4 and queue[1].state == "invited" and queue[2].state == "pending","last seat reserved")
M.group[4] = "Seat One"
M.event("GROUP_ROSTER_UPDATE")
M.advance(4)
check(queue[1].joined and #M.invites == 4,"full group never invites extra rider")
cast("Seat One","Cast-6")
M.event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-6",698)
M.advance(2)
check(queue[1].state == "portal","ritual with no channel")
check(Z.DriverArrived("seat one") and Z.DriverPaid("seat one"),"second paid ride")
M.advance(4)
Z.StopDrive()
whisper("Seat One","T~1~OneOne~4")
whisper("Seat One","T~1~OneOne~5")
whisper("Seat Two","T~1~TwoTwo~4")
check(ratings() == 2 and Z.char.driverRatings.sum == 9,"one late rating for completed rider after shift")
print(("Passed %d driver checks under %s"):format(count,_VERSION))
