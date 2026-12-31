-- Exercise the real event path. Everything stays inside the offline client.
local M,Z,W,serial
local function session(setup)
    if M then
        for _,w in ipairs(M.frames) do
            if w.name and _G[w.name]==w then _G[w.name]=nil end
        end
    end
    M=dofile("tests/Client.lua")
    ZuberDB,ZuberCharacter={setupDone=true},nil
    serial=0
    if setup then setup() end
    Z=M.load()
    W=Z.ui
    M.login()
    M.advance(15)
end
local function send(name,body,dist)
    local channel=dist=="native" and "ZuberA" or dist=="public" and "WuberRideA"
    M.event("CHAT_MSG_ADDON",dist=="native" and "ZUBER" or "WUBER",body,
        channel and "CHANNEL" or "WHISPER",name,nil,nil,M.channels[channel],channel)
end
local function ad(name,place,price,state,seats,dist,world)
    serial=serial+1
    local f={place or "Undercity",1458,412,518,price or 8500,"",state or "open",3,seats or 5,"A","3.0.3"}
    f[26],f[29],f[32]=serial,world or "F",(world or "F").."6796"
    local body=Z.Encode("D",unpack(f,1,32))
    send(name,body,dist)
    return Z.rows[Z.Key(name)],body
end
local function good()
    assert(#M.chat==0 and #M.invites==0 and not Z.ride)
    for _,msg in ipairs(M.sent) do assert(Z.Decode(msg.text)=="Q") end
end

-- The first source responds with the exact same sequence. Confirmation is
-- useful even though broad scans don't put the driver's card in checking.
session()
local quote,body=ad("First Glen",nil,nil,nil,nil,"public")
local seen,expires=quote.seen,quote.expires
W.Show("find")
M.advance(6)
assert(quote.lastProbe and not quote.checkAt and not quote.directAt)
send("First Glen",body:gsub("~8500~","~9100~"))
assert(not quote.directAt and quote.price==8500 and Z.net.directAds==0,"a different fare is not proof")
send("First Glen",body)
assert(Z.ListingHealth(quote)=="direct" and quote.seen==seen and quote.expires==expires)
local proof=quote.directAt
M.advance(2)
send("First Glen",body)
assert(quote.directAt==proof and quote.expires==expires and Z.net.directAds==1,"repeated packets cannot renew a confirmation")
local busy=ad("First Glen",nil,nil,"busy",0,"public")
assert(not busy.directAt and not busy.checkAt and busy.lastProbe==quote.lastProbe)
local replacement=ad("First Glen",nil,nil,"open",2,"public")
assert(Z.ListingHealth(replacement)=="recent","new availability must not inherit old proof")
good()

-- A quote that failed an explicit recheck cannot be brought back by a
-- delayed duplicate after the same 18s reply window used by directory scans.
session()
quote,body=ad("Slow Driver",nil,nil,nil,nil,"public")
assert(Z.CheckListing(quote,true))
M.advance(20)
send("Slow Driver",body)
assert(not quote.directAt and Z.ListingHealth(quote)=="stale" and Z.net.directAds==0)
good()

-- A focused scan keeps its original deadline, counters and visited channels.
-- Other destinations, unaffordable offers and area hints must not end it.
session()
Z.char.fareLimit=10000
W.Show("find")
W.Scan("uc")
local s=assert(Z.net.searching)
local scan=assert(Z.net.scan)
local deadline,stopAt=s.untilAt,scan.untilAt
ad("Other Zone","Stormwind")
ad("Dear Driver",nil,25000)
M.advance(2)
assert(Z.net.searching==s and s.goal==scan and scan.open==0)
ad("First Chance")
M.advance(2)
assert(not Z.net.searching and scan.openKey=="first chance")
ad("First Chance",nil,nil,"open",0,"public")
M.advance(2)
assert(Z.net.searching==s and s.goal==scan and scan.untilAt==stopAt and s.untilAt==deadline)
local attempts=s.attempts
ad("Second Chance")
M.advance(2)
assert(not Z.net.searching and scan.openKey=="second chance")
ad("Backup Driver")
ad("Second Chance","Orgrimmar")
M.advance(2)
assert(not Z.net.searching and scan.openKey=="backup driver","a second open offer avoids needless traffic")
send("Backup Driver","X~1","public")
M.advance(2)
assert(Z.net.searching==s and s.attempts>=attempts and s.untilAt==deadline)
ad("Next Driver")
M.advance(2)
assert(not Z.net.searching)
ad("Next Driver",nil,90000)
M.advance(2)
assert(Z.net.searching==s and s.goal==scan,"a changed fare can leave no eligible choice")
M.advance(65)
assert(not Z.net.searching and not Z.net.scan and Z.net.stops<=4 and Z.net.alternates<=3)
assert(s.attempts<=7 and s.asked<=7 and scan.sources+scan.checks<=8)
good()

-- Losing an opening after the user has left the search does not restart it.
session()
W.Show("find")
W.Scan("BRD")
ad("Area Only","Blackrock Mountain")
ad("Different Door","MC entrance")
M.advance(2)
assert(Z.net.searching)
ad("Exact Door","BRD entrance")
M.advance(2)
assert(not Z.net.searching)
W.window:Hide()
local before=#M.sent
send("Exact Door","X~1")
M.advance(60)
assert(not Z.net.searching and #M.sent==before)
good()

-- One row per driver. Diagnostics work with no automatic polls or chat.
session()
assert(not W.discovery)
ad("Older Driver",nil,nil,nil,nil,"public")
M.advance(122)
Z.db.freshOnly=true
Z.char.fareLimit=10000
ad("Other Realm",nil,nil,nil,nil,"public","G")
ad("Higher Fare",nil,15000)
ad("No Seats",nil,nil,nil,0)
ad("Available Driver",nil,nil,nil,nil,"native")
W.Show("settings")
W.options.details:Click()
local p=W.discovery
assert(W.view=="discovery" and p:IsVisible() and p.total:GetText()=="5 total")
for _,id in ipairs({"foreign","over","busy","ready","hidden"}) do assert(p.rows[id]:GetText()=="1",id) end
assert(p.rows.old:GetText()=="0" and p.native.last:GetText():find("0s") and p.shared.last:GetText():find("0s"))
assert(p.action.action=="ride" and #M.sent==0)
local frames=#M.frames
for i=1,10 do p.back:Click() SlashCmdList.ZUBER("network") end
M.advance(5)
assert(#M.frames==frames and #M.sent==0)
Z.db.freshOnly=false
W.Draw()
assert(p.rows.old:GetText()=="1" and p.rows.hidden:GetText()=="0")
Z.char.world=2
W.Draw()
assert(p.action.action=="auto")
p.action:Click()
assert(Z.char.world==1 and Z.World()=="F" and #M.sent==0)
W.saved=true
W.Draw()
assert(p.action.action=="all")
p.action:Click()
assert(W.view=="find" and not W.spot and not W.saved and not W.ready)
good()

-- A recent offer outside the rider's fare limit points to a review,
-- without changing the budget or booking the driver.
session()
Z.char.fareLimit=10000
ad("High Fare","Undercity",11100,nil,nil,"public")
W.OpenDiscovery()
assert(W.discovery.action.action=="limit")
W.discovery.action:Click()
assert(W.view=="compare" and Z.char.fareLimit==10000 and #M.sent==0)
good()

-- Repair only the unavailable listener. No channel joins, scans or retries.
local register,failed,repairs,joins
session(function()
    failed,repairs,joins=true,0,0
    local join=JoinTemporaryChannel
    function JoinTemporaryChannel(channel) joins=joins+1 return join(channel) end
    register=C_ChatInfo.RegisterAddonMessagePrefix
    function C_ChatInfo.RegisterAddonMessagePrefix(prefix)
        if prefix=="WUBER" and failed then return false end
        if not failed then repairs=repairs+1 end
        return register(prefix)
    end
end)
local initial=joins
W.OpenDiscovery()
p=W.discovery
assert(p.action.action=="repair" and p.shared.prefix:GetText()=="Listener off")
failed=false
M.combat=true
p.action:Click()
assert(repairs==0)
M.combat=false
p.action:Click()
assert(repairs==1 and Z.net.sharedRegistered and p.shared.prefix:GetText()=="Listening")
assert(joins==initial and #M.sent==0)
assert(p.action.action=="refresh")
p.action:Click()
assert(W.view=="find" and #M.sent==1 and Z.net.searching,"one standard refresh only")
good()
print("Discovery 2.5 passed: direct proof, changing availability, focused budgets and silent network diagnostics")
