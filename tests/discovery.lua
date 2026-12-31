local M = dofile("tests/Client.lua")
local Z = M.load("Zuber")
local a, b, old = "WuberRideA", "WuberLiftA", "WuberNet"
local checks = 0
local function check(v, message)
    assert(v, message)
    checks = checks + 1
end
local function ad(name, id, channel)
    M.event("CHAT_MSG_ADDON", "WUBER", "D~1~Gadgetzan~1446~515~690~17500~~open~3~2~A",
        "CHANNEL", name, nil, nil, id, channel)
end

M.channels[old]=3
M.login()
M.advance(15)
check(M.channels[old]==3 and M.channels[a] and M.channels[b], "existing legacy membership preserves faction discovery")
check(Z.net.ready==4 and M.channels.ZuberA and #M.sent==0, "reuse memberships without background queries")
check(M.prefixes.ZUBER and M.prefixes.WUBER, "registered independent feedback and listing prefixes")

local oldNumber=M.channels[a]
M.channels[a],M.channels.General=9,oldNumber
ad("Not Listed", oldNumber)
check(not Z.rows["not listed"], "reassigned ID cannot seed the list from an unrelated channel")
ad("Moved Driver", "9")
check(Z.rows["moved driver"], "renumbered channel receives numeric-only ads immediately")
check(Z.Broadcast("Q~1", a) and M.sent[1].target==9, "renumbering respects explicit channel")
M.channels[a]=nil
check(not Z.Broadcast("Q~1", a) and #M.sent==1, "explicit sends never redirect")
check(Z.Broadcast("Q~1") and M.sent[2].target==M.channels[b], "lost primary falls through to a live channel")
M.channels[a]=9
M.event("CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", "", "", "9. "..a, "", "", "", 9, a)
M.advance(153)

ad("Live Driver", M.channels[b], "6. "..b)
M.event("CHAT_MSG_ADDON", "WUBER", "Q~1~~~~~~~1.0.0~~A100", "CHANNEL", "Another Rider",nil,nil,M.channels[b],b)
Z.ui.Show("find")
check(#M.sent==2,"public Q with an empty token and trailing realm still suppresses duplicate requests")
M.advance(21)
check(#M.sent==4 and M.sent[3].target==M.channels.ZuberA and M.sent[4].target==M.channels[a],
    "check native and the other shared channel while the busiest one rests")
M.advance(22)
check(#M.sent==5 and M.sent[5].target==M.channels[b] and M.sent[5].text=="Q~1~~~~~~~Zuber-"..Z.VERSION.."~~F7001",
    "one shared realm-aware refresh after the quiet period")
M.advance(30)
check(#M.sent==5, "idle browsing does not add traffic")

local count = 0
Z.RiderFeedback = function(fields, addr, key)
    check(fields[1]=="Ticket" and fields[2]=="4" and addr=="Live Driver" and key=="live driver","direct feedback fields")
    count=count+1
end
local rating="T~1~Ticket~4"
M.event("CHAT_MSG_ADDON","ZUBER",rating,"CHANNEL","Live Driver",nil,nil,M.channels[b],b)
M.event("CHAT_MSG_ADDON","ZUBER",rating,"WHISPER",M.player)
M.event("CHAT_MSG_ADDON","ZUBER","X~1","WHISPER","Live Driver")
M.event("CHAT_MSG_ADDON","ZUBER",rating,"WHISPER","Live Driver")
check(count==1 and Z.rows["live driver"],"feedback prefix accepts only whispered ratings from others")
check(Z.Feedback("Returned Rider",rating) and M.sent[6].prefix=="ZUBER" and M.sent[6].distribution=="WHISPER"
    and M.sent[6].target=="Returned Rider" and M.sent[6].text==rating,"feedback is private and isolated")
for i=1,3 do check(Z.Whisper("Live Driver","Q~1"),"remaining message budget") end
check(not Z.Feedback("Returned Rider",rating) and #M.sent==9,"both prefixes share one budget")
print(("Passed %d discovery and routing checks under %s"):format(checks,_VERSION))
