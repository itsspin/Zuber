-- A rider with no listings also checks temporary, faction-specific daily
-- meeting points. Keep this separate from the standing channel tests.
local M,Z
local function fresh(faction)
    if M then
        for _,w in ipairs(M.frames) do if w.name and _G[w.name]==w then _G[w.name]=nil end end
    end
    ZuberDB,ZuberCharacter=nil,nil
    M=dofile("tests/Client.lua")
    M.faction=faction or "Horde"
    M.channels.Unrelated=7
    M.channels.WuberStopH13=9
    Z=M.load()
    M.login()
    M.advance(15)
    Z.ui.Show("find")
end
local function stop(f)
    for name,id in pairs(M.channels) do
        if id~=9 and name:match("^WuberStop"..f.."%d+$") then return name,id end
    end
end
local function answer(addr,world,special)
    local f={"Undercity",1458,418,538,10000,"","open",3,2,"H","3.0.3"}
    f[29],f[32],f[34]=world,world.."6796",special
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("D",unpack(f,1,34)),"WHISPER",addr)
end
fresh()
local alert
for i=1,65 do
    M.advance(1)
    if Z.net.stops==1 then
        local p=M.sent[#M.sent]
        local name,id=stop("H")
        local base=math.floor((M.serverStart+M.now-32400)/86400)%25*1600
        local n=tonumber(name:match("(%d+)$"))-base
        assert(n>=1 and n<=100)
        local kind,f=Z.Decode(p.text)
        assert(p.target==id and p.distribution=="CHANNEL" and kind=="Q")
        assert(f[7]=="Zuber-"..Z.VERSION and f[8]:match("^%w%w%w%w$") and f[9]=="F7001")
        alert=name
        break
    end
end
assert(alert and not Z.char.liveRoute)
answer("South Rain","B")
answer("West Gale","G",1)
M.advance(1)
assert(Z.net.searching and select(2,Z.List())==0,"filtered offers cannot stop recovery")
answer("First Light","F")
M.advance(2)
assert(Z.ui.rows[1].d==Z.rows["first light"] and Z.net.directAds==3)
assert(not Z.net.searching and not M.channels[alert] and not Z.char.liveRoute,"private reply must not pin a channel")
assert(M.channels.Unrelated==7 and M.channels.WuberStopH13==9)
local before=Z.net.stops
M.advance(80)
assert(Z.net.stops==before and #M.chat==0 and not Z.ride)

fresh("Alliance")
M.advance(12)
assert(M.channels.WuberFareA)
Z.ui.window:Hide()
local count=#M.sent
M.advance(8)
assert(#M.sent==count and not M.channels.WuberFareA and M.channels.Unrelated==7)
Z.ui.Show("find")
M.advance(6)
assert(Z.net.alternates>=2,"continue the same search on reopen")
M.combat=true
local previous=Z.net.alternates+Z.net.stops
M.advance(13)
assert(Z.net.alternates+Z.net.stops==previous)
M.combat=false
M.advance(60)
assert(not Z.net.searching and Z.net.quiet and not stop("A") and M.channels.WuberStopH13==9)
assert(Z.net.stops<=4 and Z.net.alternates<=3 and Z.RefreshDelay()==0)
assert(Z.Discover(true) and Z.net.searching and not Z.Discover(true),"one new search after cooldown")

fresh()
-- A marked slot can stick even after the server refuses to admit us.
M.event("CHAT_MSG_CHANNEL_NOTICE","NOT_ALLOWED_IN_CHANNEL","","","3. WuberRideH")
M.event("CHAT_MSG_CHANNEL_NOTICE","NOT_ALLOWED_IN_CHANNEL","","","4. WuberLiftH")
local join=JoinTemporaryChannel
JoinTemporaryChannel=function(name)
    if name:match("^WuberStop") then return join(name) end
    return false
end
M.advance(70)
assert(Z.net.stops>0 and not stop("H"),"no standing route must not starve the rotating search")
assert(M.channels.Unrelated==7 and M.channels.WuberStopH13==9)
-- A direct lookup is private even when a second rider asks in a channel.
fresh()
Z.ui.Show("drive")
Z.ui.setup.start:Click()
assert(Z.drive.active)
M.advance(11)
local n=#M.sent
local q=Z.Encode("Q","","","","","","","Zuber-"..Z.VERSION,"abcd","F7001")
M.event("CHAT_MSG_ADDON","WUBER",q,"WHISPER","Private Leaf")
M.event("CHAT_MSG_ADDON","WUBER",q,"CHANNEL","Later Leaf",nil,nil,M.channels.WuberRideH,"WuberRideH")
M.advance(5)
assert(#M.sent==n+1 and M.sent[n+1].distribution=="WHISPER" and M.sent[n+1].target=="Private Leaf")
print("Passed daily channel queries, filtered replies, stop cleanup, combat, resume and refusal fallback.")
