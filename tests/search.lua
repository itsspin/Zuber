-- Private discovery and opening alerts. Simulate game events end to end.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W,n=Z.ui,0
local function check(ok,why)
    assert(ok,why)
    n=n+1
end
M.faction="Horde"
M.login()
M.advance(15)

local channel="WuberRideH"
local function receive(name,body,public)
    local route=public and channel or nil
    M.event("CHAT_MSG_ADDON","WUBER",body,route and "CHANNEL" or "WHISPER",name,nil,nil,M.channels[route],route)
end
local function ad(name,place,state,whisper,world,special,seats)
    local f={place,place=="Orgrimmar" and 1454 or 1458,410,545,12500,"",state or "open",3,seats or 20,"H","2.9.33"}
    f[25],f[32]=special and 1 or nil,world or "F6923"
    receive(name,Z.Encode("D",unpack(f,1,32)),not whisper)
end
local function whispers()
    local result={}
    for _,p in ipairs(M.sent) do
        if p.distribution=="WHISPER" then result[#result+1]=p end
    end
    return result
end
local function lastCheck(addr,place)
    local all=whispers()
    local p=all[#all]
    local query=place and (place.."~s") or "~"
    return p and p.target==addr and p.text=="Q~1~~~~"..query.."~~Zuber-"..Z.VERSION.."~~F7001"
end

-- A general lookup asks about every destination. Ignore unsolicited names,
-- channel echoes and conflicting explicit realms, even for an identical key.
local first="Sky Rose-CAMWOW6923"
local page="M~1~1~s~Orgrimmar;Undercity~~"
ad(first,"Orgrimmar")
W.Show("find")
local broad=Z.net.lookup
receive(first,"K~1~Early Lead")
M.advance(5)
check(broad and broad.sources==1 and lastCheck(first,""),"general list request with no destination")
receive("Sky Rose-CAMWOW7000",page.."Wrong Realm:o:5000:1:1")
receive("Sky Rose-CAMWOW7000","K~1~Wrong Realm")
receive(first,"K~1~Public Name",true)
receive(first,page.."Public Name:o:5000:1:1",true)
receive("Unasked Name","K~1~Fake Lead")
receive(first,"M~1~1~s~Undercity~bad~Wrong Header:o:5000:1:1")
receive(first,"K~1~A A~B B~C C~D D~E E~F F~G G~H H~I I")
check(broad.replies==0 and not next(broad.leads),"only requested private pages from the right peer")
receive("Sky Rose",page.."River Oak:o:5000:3:1:2~Other Oak:o:5000:1:0~Bad Index:o:5000:1:1:7")
receive(first,page.."Rose Leaf:o:5100:4:1~Full Cart:b:8000:1:1~Old Oak:o:5000:660:1")
receive(first,page.."Third Page:o:5000:1:1")
receive(first,"K~1~Sun Song:9~Stale Name:10~Single~Nova Star~Sky Rose~Bad N4me")
receive(first,"K~1~Second Page")
check(broad.replies==3 and broad.found==3 and broad.leads["sun song"].age==540
    and broad.leads["rose leaf"] and broad.leads["river oak"],"two location pages and one names page, age in minutes for names")
check(#Z.List()==1 and not Z.rows["river oak"],"reports never create listings")
M.advance(2)
check(lastCheck("River Oak") and broad.checks==1,"verify a single fresh lead without requesting further names")
ad("River Oak","Undercity","open",true)
receive("River Oak","K~1~Chain Name")
receive("River Oak",page.."Chain Name:o:5000:0:1")
check(#Z.List("uc")==1 and Z.rows["river oak"].price==12500 and not broad.leads["chain name"],
    "driver sets the actual fare and cannot extend the search chain")
M.advance(22)
check(not Z.net.lookup and #whispers()==3 and lastCheck("Rose Leaf"),"bounded automatic verification and expiry")
W.window:Hide()
M.advance(670)

-- A focused search can take names from the actual destination only.
-- Simulate a transient send failure before the first successful question.
local localDriver,other="Ash Tree","Dawn Feather"
ad(localDriver,"Undercity","busy")
ad(other,"Orgrimmar")
W.Show("find")
M.sendResult=3
W.Scan("UC")
local scan=Z.net.scan
M.sendResult=nil
receive(localDriver,"K~1~Failed Ask")
check(scan and scan.sources==0 and scan.found==0,"failed sends do not authorize replies")
M.advance(4)
check(scan.sources==1 and lastCheck(localDriver,"Undercity"),"retry after a temporary chat throttle")
-- The initial ad lacked a suffix. Once a refresh supplies one, the
-- responding peer must agree with that address too.
ad(localDriver.."-CAMWOW6923","Undercity","busy")
receive(localDriver.."-CAMWOW7000","K~1~Wrong Realm")
check(scan.found==0 and scan.replies==0,"conflicting explicit suffix after unsuffixed request")
receive(localDriver.."-CAMWOW6923","K~1~Gold Leaf~Silver Petal:2~Old Leaf:10")
receive(localDriver,page.."Wrong City:o:5000:0:1~Cold Lead:o:5000:0:0:2~Gold Leaf:o:5000:0:1:2")
receive(localDriver,page.."Extra Page:o:5000:0:1:2")
check(scan.found==2 and scan.leads["gold leaf"].located and not scan.leads["gold leaf"].confirmed,
    "one location page per focused peer, suffix optional, duplicate reports from one peer are not independent")
M.advance(2)
check(scan.sources==2 and lastCheck(other,"Undercity"),"other destinations can answer a targeted question")
receive(other,"K~1~Outside City")
check(not scan.leads["outside city"],"unlocated names from outside the destination ignored")
M.advance(2)
check(lastCheck("Gold Leaf") and not Z.rows["gold leaf"],"check a single lead privately")
M.advance(2)
check(lastCheck("Silver Petal") and not Z.rows["silver petal"],"an eligible names-only report also requires private verification")
M.advance(16)
receive(other,page.."Late Reply:o:5000:1:1:2")
check(scan.found==2 and not scan.leads["late reply"],"reply window closes before scan expires")

-- An alert survives closing the browser. Repeated, filtered or full
-- advertisements must not fire it, and watching must never send chat.
ad("Existing Driver","Undercity")
M.advance(1)
W.watch:Click()
check(Z.net.watch and W.watch.label:GetText()=="Stop alert","watch button starts an opening alert")
W.window:Hide()
local sent=#M.sent
M.advance(5)
ad("Existing Driver","Undercity")
ad("Far Away","Undercity","open",false,"G6924")
ad("Resting Driver","Undercity","paused",false,nil,true)
ad("Full Cart","Undercity","open",false,nil,false,0)
ad("Different City","Orgrimmar")
ad(localDriver,"Undercity","busy")
check(Z.net.watch and not W.toast:IsVisible() and not Z.net.scan,"watch survives while scan stops")
ad(localDriver,"Undercity")
check(not Z.net.watch and not Z.IsOpen() and W.toast:IsVisible() and W.toast.title:GetText():find("Undercity")
    and W.toast.note:GetText():find("1g 25s") and W.toast.note:GetText():find(localDriver),"busy driver opening alerts with live fare")
M.advance(5)
ad("Next Driver","Undercity")
check(not W.toast:IsVisible() and not W.toast.basic.view:IsVisible() and #M.sent==sent,"only one alert, no background polling")
SlashCmdList.ZUBER("watch uc")
M.advance(599)
check(Z.net.watch and Z.net.watch.place=="Undercity","slash watch remains active just before its deadline")
M.advance(1)
ad("Late Driver","Undercity")
check(not Z.net.watch and not W.toast:IsVisible() and #M.sent==sent,"ten minute timeout is silent")
SlashCmdList.ZUBER("watch uc")
SlashCmdList.ZUBER("watch off")
check(not Z.net.watch and not Z.ride and #M.chat==0 and #M.invites==0,"explicit cancellation and no visible messages or bookings")

-- Exhaust the rolling search allowance without using the rider's slots.
local start=GetTime()
for i=1,10 do
    local addr="Fair "..string.char(64+i).."ale"
    assert(Z.Probe(addr,Z.Key(addr),"Undercity",true))
    M.advance(1)
end
local ok,_,retry=Z.Probe("Last Leaf","last leaf",nil,true)
check(not ok and retry==start+60 and #M.sent==sent+10,"search cap supplies the earliest retry time")
check(Z.CheckListing(Z.rows["late driver"],true) and lastCheck("Late Driver"),"rider can still verify a selected offer")
local duplicate,_,reason=Z.Probe("Fair Aale","fair aale","Undercity",true)
check(not duplicate and reason=="skip" and #M.sent==sent+11,"no repeated probes to a recently asked peer")
M.advance(retry-GetTime())
check(Z.Probe("Last Leaf","last leaf",nil,true) and lastCheck("Last Leaf"),"search allowance returns as the first query expires")
W.saved,W.ready=true,true
SlashCmdList.ZUBER("watch uc")
ad("Bright Willow","Undercity")
check(W.toast.basic.view:IsVisible(),"opening alert has a View action")
W.toast.basic.view:Click()
check(Z.IsOpen() and W.spot=="Undercity" and W.rows[1].d and not W.saved and not W.ready
    and not W.toast:IsVisible() and not Z.ride and #M.invites==0 and #M.chat==0,"one click opens matching offers without booking")
W.Toast("Another event","No booking")
check(not W.toast.basic.view:IsVisible(),"other messages do not keep the opening action")
print(("Passed %d private search and opening alert checks under %s"):format(n,_VERSION))
