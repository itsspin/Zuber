local M = dofile("tests/Client.lua")
local Z = M.load("Zuber")
local W = Z.ui
M.faction, M.realm = "Horde","CAMWOW EU4 Realm 2 PvP"
M.login()
local checks = 0
local function check(v, what)
    assert(v, what)
    checks = checks + 1
end

M.combat=true
M.advance(12)
check(not next(M.channels),"no new channel joins during combat")
M.combat=false
M.advance(10)
local a, b = "WuberRideH", "WuberLiftH"
check(M.channels[a] and M.channels[b] and not M.channels.WuberRideA,"Horde joins")
check(#M.sent==0 and not W.window,"passive until opened")
check(Z.World()=="B" and Z.DetectWorld("US RP-PvP")=="I" and Z.DetectWorld("EU Hardcore")=="E","realm detection")
local function message(name, msg, id, channel)
    M.event("CHAT_MSG_ADDON","WUBER",msg,"CHANNEL",name,nil,nil,id,channel)
end
local d = "D~1~Gadgetzan~1446~515~690~17500~~open~3~2~H"
message("Rider Bee","Q~1~~~~~~~1.0.0~abcd",M.channels[a],a)
W.Show("find")
local kind,fields = Z.Decode(M.sent[1].text)
check(kind=="Q" and fields[7]=="Zuber-"..Z.VERSION and #fields[8]==4 and fields[9]=="B7001","realm-specific initial request")
message("Distant Driver",d..string.rep("~",19).."F",3,"3. "..a)
check(Z.rows["distant driver"] and not Z.Visible(Z.rows["distant driver"]),"numbered channel and different realm")
M.advance(9)
check(#M.sent==3 and M.sent[2].target==M.channels.ZuberH and M.sent[3].target==M.channels[b],
    "filtered rows do not suppress native or secondary discovery")
check(M.channels.WuberNet,"quiet network fallback")
message("Coast Guard",d,tostring(M.channels[b]))
check(Z.Visible(Z.rows["coast guard"]),"string channel id")
M.secret=b
message("Secret Route",d,M.channels[b],b)
M.secret=nil
check(Z.Visible(Z.rows["secret route"]),"restricted channel name")
message("Legacy Driver",d,M.channels.WuberNet,"WuberNet")
check(Z.rows["legacy driver"].expires==M.now+150,"legacy ttl")

M.event("CHAT_MSG_CHANNEL_NOTICE","NOT_ALLOWED_IN_CHANNEL","","","3. "..a)
M.advance(1)
check(not Z.net.routes[1].id and Z.net.routes[2].id,"rejected stale channel")
local ok,_,on=Z.Broadcast("Q~1")
check(ok and on==b,"avoid rejected channel even when GetChannelName returns an ID")
M.sendResult=7
check(not Z.Broadcast("Q~1") and not Z.net.routes[2].id,"invalid channel recovery")
M.sendResult=nil
M.event("CHAT_MSG_CHANNEL_NOTICE","YOU_JOINED","","","3. "..a,"","","",3)
M.advance(3)
check(Z.net.routes[1].id,"rejoined")
M.advance(155)
check(not Z.rows["legacy driver"] and Z.Visible(Z.rows["coast guard"]),"independent listing expiry")

ChatFrame_OpenChat=function(s) M.draft=s end
W.rows[1].book:Click()
local before=#M.sent
W.trip.chat:Click()
check(M.draft=="/w Coast-Guard [Zuber] Hello! Are you available for a summon to Gadgetzan for 1g 75s?" and #M.sent==before,"manual whisper draft only")
check(not W.trip.book:IsEnabled(),"stale offers remain available for manual contact")
M.event("CHAT_MSG_ADDON","WUBER",d,"WHISPER","Coast Guard")
M.advance(.2)
W.trip.book:Click()
local id = Z.ride.id
Z.Toggle()
check(W.tracker:IsVisible(),"closed-window ride tracker")
local function reply(text)
    M.event("CHAT_MSG_ADDON","WUBER",text,"WHISPER","Coast Guard")
end
reply("S~1~"..id.."~gift")
reply("A~1~"..id.."~17500~25")
check(Z.ride and Z.ride.price==0,"delayed accept cannot undo gift")
reply("S~1~"..id.."~portal")
reply("N~1~"..id.."~price")
M.advance(1)
check(Z.ride.state=="portal" and W.tracker.note:GetText():find("Ritual complete"),"ignore delayed price decline")
W.tracker:Click("RightButton")
M.advance(3)
check(not W.tracker:IsVisible() and Z.ride,"dismiss tracker without cancelling")
reply("S~1~"..id.."~done")
M.advance(5)
M.map,M.zone=1454,"Orgrimmar"
W.Show("drive")
check(W.setup.dest:GetText()=="Orgrimmar","new default after switching zone")
M.map,M.zone=1440,"Ashenvale"
W.setup.start:Click()
check(not Z.drive.active and W.setup.dest:GetText()=="Ashenvale","review changed zone")
W.setup.start:Click()
check(Z.drive.active and Z.drive.map==1440,"current location")
Z.Toggle()
check(W.tracker:IsVisible(),"shift tracker")
W.tracker:Click()
check(W.view=="drive" and not W.tracker:IsVisible(),"reopen active shift")
Z.StopDrive()
print(("Passed %d network and tracker checks under %s"):format(checks,_VERSION))
