-- Older clients may still advertise group check-ins, pins or claims.
-- Ignore those messages without breaking the roster used for a real crew.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
ZuberCharacter={pinnedStops={"Ironforge"}}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
assert(not M.prefixes.ZUBER_P and not Z.party and not Z.Beacon and not Z.Rally)
W.Show("find")
assert(not W.tabs.party and not W.tabs.rally and not W.OpenParty and not W.OpenRally)
for _,cmd in ipairs({"party","rally brd"}) do
    SlashCmdList.ZUBER(cmd)
    assert(not W.party and not W.rally and W.view~="party" and W.view~="rally")
end
local leader,helper="Blue River","Green Vale"
local function quiet()
    assert(not Z.net.scan and not Z.ride and not Z.drive.active and not Z.rallyPrompt)
    assert(#M.invites==0 and #M.chat==0 and not Z.SuggestedStop())
    assert(#Z.char.pinnedStops==1 and Z.char.pinnedStops[1]=="Ironforge")
    for _,packet in ipairs(M.sent) do
        assert(packet.prefix~="ZUBER_P" and packet.distribution~="PARTY" and packet.distribution~="RAID")
    end
end
function CheckInteractDistance() return true end
for _,dist in ipairs({"PARTY","RAID"}) do
    M.group,M.raid={leader,helper},dist=="RAID"
    local unit=M.raid and "raid2" or "party1"
    function UnitIsGroupLeader(who) return who==unit end
    M.event("GROUP_JOINED")
    M.event("GROUP_ROSTER_UPDATE")
    assert(Z.GroupUnit(Z.Key(leader))==unit and Z.CrewSize()==3)
    W.tabs.clickers:Click()
    local t=GetServerTime()
    local frames=#M.frames
    for _,body in ipairs({"1~"..t.."~W~Undercity","2~"..t.."~Q",
        "3~"..t.."~A~"..t.."~"..t.."~"..Z.me,"4~"..t.."~Undercity"}) do
        M.event("CHAT_MSG_ADDON","ZUBER_P",body,dist,leader)
    end
    M.advance(4)
    assert(W.view=="clickers" and W.clickers:IsVisible() and #M.frames==frames)
    quiet()
    W.tabs.drive:Click()
    assert(W.view=="drive" and W.shift:IsVisible() and not W.clickers:IsVisible())
    W.tabs.ride:Click()
    assert(W.view=="find" and W.search:IsVisible() and not W.shift:IsVisible())
    M.group,M.raid={},false
    M.event("GROUP_LEFT")
    M.event("GROUP_ROSTER_UPDATE")
    assert(not Z.GroupUnit(Z.Key(leader)) and Z.CrewSize()==1)
    quiet()
end
print("Passed group and raid roster changes, retired controls and ignored legacy packets.")
