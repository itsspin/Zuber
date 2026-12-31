-- Exercise the actual network and driver event handlers with no game traffic.
local M,Z
local function login(faction,channels)
    if M then
        for _,w in ipairs(M.frames) do if w.name and _G[w.name]==w then _G[w.name]=nil end end
    end
    M=dofile("tests/Client.lua")
    ZuberDB,ZuberCharacter=nil,nil
    M.faction=faction or "Horde"
    M.channels=channels or {}
    Z=M.load()
    M.login()
end
local function packet(ch,who,body,prefix)
    local id=assert(M.channels[ch])
    M.event("CHAT_MSG_ADDON",prefix or "ZUBER",body,"CHANNEL",who,nil,nil,id,ch)
end
local function count(prefix,kind,target)
    local n=0
    for _,p in ipairs(M.sent) do
        if p.prefix==prefix and p.text:sub(1,2)==kind.."~" and (not target or target==p.target) then n=n+1 end
    end
    return n
end
local function notice(name)
    local id=assert(M.channels[name])
    M.event("CHAT_MSG_CHANNEL_NOTICE","CHANNEL_FULL","","",id..". "..name,"","","",id,name)
end
local native,shared="ZuberH","WuberRideH"
local q="Q~1~~~~~~~Zuber-2.1.0~abcd~F7001"
login()
M.advance(15)
assert(Z.net.nativeReady==1 and M.channels[native] and not M.channels.ZuberA)
Z.ui.Show("settings")
assert(Z.ui.options.network:GetText()==native and Z.ui.options.shared:GetText()=="2 shared channels")
Z.ui.options.details:Click()
Z.ui.window:Hide()
assert(#M.sent==0 and not M.channels.ZuberH2)
local d="D~1~Undercity~1458~521~400~9000~~open~3~1~H"
packet(native,"Wrong Prefix",d,"WUBER")
packet(shared,"Wrong Channel",d)
M.event("CHAT_MSG_ADDON","ZUBER",d,"CHANNEL","Unjoined Lane",nil,nil,nil,"ZuberH8")
assert(not next(Z.rows),"prefix and membership must both agree")
for i=1,50 do packet(native,"One Rider",q) end
for i=1,10 do packet(native,"Leaf "..string.char(64+i),q) end
M.advance(2)
assert(not M.channels.ZuberH2 and not Z.net.expanded,"one rider gets only one vote")
M.combat=true
packet(native,"Last Leaf",q)
M.advance(4)
assert(Z.net.expanded and not M.channels.ZuberH2,"wait out combat before expanding")
M.combat=false
M.advance(6)
assert(M.channels.ZuberH2 and Z.net.nativeReady==2 and not M.channels.ZuberH3)
assert(#M.sent==0,"no passive polls")
Z.ui.Show("drive")
Z.ui.setup.start:Click()
assert(Z.drive.active)
assert(count("ZUBER","D")==2 and count("WUBER","D")==1)
assert(M.sent[1].text==M.sent[2].text and M.sent[2].text==M.sent[3].text,"one sequence for every copy")
assert(Z.Whisper("First Rider","A~1~Accept~5000~5",true),"interactive budget preserved")
M.advance(14)
packet(shared,"Shared Rider",q,"WUBER")
packet(native,"Native Rider",q)
M.advance(4)
assert(count("ZUBER","D","Native Rider")==1 and count("WUBER","D","Shared Rider")==1,"one network cannot starve the other")
Z.StopDrive()
M.advance(5)
assert(count("ZUBER","X")==2 and count("WUBER","X")==1 and not M.channels.ZuberH3)

-- Losing the native channel on shift should republish before the next heartbeat.
login()
M.advance(15)
Z.ui.Show("drive")
Z.ui.setup.start:Click()
notice(native)
M.advance(13)
assert(Z.drive.active and M.channels.ZuberH2 and Z.net.nativeReady==1)
assert(count("ZUBER","D",M.channels.ZuberH2)==1 and count("ZUBER","D",M.channels[native])==1)
assert(count("WUBER","D")>=1)
M.advance(15)
packet(native,"Stale Listing",d)
assert(not Z.rows["stale listing"],"refused channels can remain numbered")
packet("ZuberH2","Live Listing",d)
assert(Z.rows["live listing"].native)
Z.StopDrive()

-- Recover the open browser if its primary native slot fails during discovery.
login()
M.advance(15)
Z.ui.Show("find")
M.advance(3)
assert(count("ZUBER","Q",M.channels[native])==1)
notice(native)
M.advance(18)
assert(M.channels.ZuberH2 and count("ZUBER","Q",M.channels.ZuberH2)==1)
M.advance(65)
assert(count("ZUBER","Q")==2 and not M.channels.ZuberH3,"bounded recovery without idle polling")

-- Even with a free chat slot, optional expansion must respect existing users.
local channels={[native]=3,[shared]=4,WuberLiftH=5}
for i=6,16 do channels["General"..i]=i end
login("Horde",channels)
M.advance(15)
for i=1,12 do packet(native,"Rider "..string.char(64+i),q) end
M.advance(8)
assert(not M.channels.ZuberH2 and M.channels.General16==16 and Z.net.nativeReady==1)
print("Passed busy-network expansion, message budgets, prefix isolation, failover during shifts and recovery while browsing.")
