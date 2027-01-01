-- Focused discovery must reach known stops without turning offline hints into rides.
local M,Z
local chapel="Light's Hope Chapel"
local aliases={"Lights Hope Chapel","#0S","lhc"}
local function name(prefix,i)
    return prefix.." "..string.char(64+i).."sh"
end
local function start(exact,unknown)
    if M then
        for _,f in ipairs(M.frames) do if f.name and _G[f.name]==f then _G[f.name]=nil end end
    end
    M=dofile("tests/Client.lua")
    M.serverStart=1800000000
    M.faction,M.realm="Horde","US-PvE"
    ZuberHelperData={v=1,scope="FH",made=1799999980,drivers={}}
    ZuberHelperHistory={"GH|1799999980|S|Wrong Realm|lhc","FA|1799999980|S|Wrong Side|lhc",
        "FH|1799000000|S|Stale Driver|lhc"}
    for i=1,exact do
        ZuberHelperHistory[#ZuberHelperHistory+1]="FH|1799999980|S|"..name("Chapel",i).."|"..(aliases[i] or chapel)
    end
    for i=1,unknown do
        ZuberHelperData.drivers[i]="FH|1799999980|I|"..name("Hint",i).."|"
    end
    ZuberDB,ZuberCharacter={setupDone=true},nil
    Z=M.load()
    M.login()
    M.advance(20)
    assert(Z.World()=="F" and Z.DirectoryEnabled() and not next(Z.rows) and #M.sent==0)
end
local function ad(driver,spot)
    local f={spot,spot=="#0S" and 1423 or 1458,450,560,13500,"","open",3,2,"H"}
    if spot=="Undercity" then f[11]="4.2.0" end -- Can return referrals.
    f[29],f[32]="F","F7001"
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("D",unpack(f,1,32)),"WHISPER",driver)
end
local function scan()
    SlashCmdList.ZUBER("scan lhc")
    local s=assert(Z.net.scan)
    assert(s.place==chapel)
    return s
end
local function requests()
    local seen,n={},0
    for _,p in ipairs(M.sent) do
        if p.distribution=="WHISPER" then
            assert(Z.Decode(p.text)=="Q" and not seen[p.target],"unexpected repeat or booking for "..p.target)
            seen[p.target],n=true,n+1
        end
    end
    assert(#M.chat==0 and #M.invites==0 and not Z.ride)
    return seen,n
end
local function empty()
    assert(#Z.List("lhc")==0 and not Z.ui.rows[1].book:IsVisible())
end
local function diagnostic(arg)
    local sent,chat,active,lookup,open=#M.sent,#M.chat,Z.net.scan,Z.net.lookup,Z.IsOpen()
    local notify,report=Z.Notify
    Z.Notify=function(message) report=message end
    SlashCmdList.ZUBER("helper "..arg)
    Z.Notify=notify
    assert(#M.sent==sent and #M.chat==chat and Z.net.scan==active and Z.net.lookup==lookup and Z.IsOpen()==open)
    return assert(report)
end
local function visible(text)
    for _,f in ipairs(M.frames) do
        if f.kind=="FontString" and f:IsVisible() and f:GetText():find(text,1,true) then return f:GetText() end
    end
    error("missing visible text: "..text)
end

-- Querying history must never start a scan, expose names or count anonymous
-- hints, stale observations, other realms, blocked drivers or the other side.
start(3,7)
local note=diagnostic("lhc")
assert(note==diagnostic("lights hope chapel") and note==diagnostic("#0S"))
assert(note:find("US PvE Horde",1,true) and note:find("Helper history",1,true) and note:find("3 drivers",1,true))
assert(note:find("40s ago",1,true) and note:find("/zub scan "..chapel,1,true) and not note:find("Chapel Ash",1,true))
Z.char.blocks["chapel ash"]=true
assert(diagnostic("LHC"):find("2 drivers",1,true))
assert(diagnostic("uc"):find("0 drivers",1,true) and diagnostic("unknown stop"):find("/zub helper",1,true))
M.advance(5)
assert(#M.sent==0 and not Z.IsOpen())
Z.ui.Show("find")
Z.ui.search:SetText("lights hope chapel")
visible("Press Enter or choose Scan spot")
assert(not Z.net.scan)
Z.ui.search:GetScript("OnEnterPressed")(Z.ui.search)
local hint=visible("Helper history")
assert(hint:find("2 drivers",1,true) and hint:find("45s ago",1,true) and hint:find("live replies",1,true))
M.advance(10)
assert(diagnostic("lhc"):find("2 on cooldown",1,true))
assert(select(2,requests())==2)
empty()

-- A driver learned after login becomes a local hint without a reload.
-- Wait out both the live ad and the separate 300-second stale-packet guard.
start(0,0)
ad("Power Surge","#0S")
assert(#Z.List("lhc")==1)
M.advance(970)
assert(not next(Z.rows) and diagnostic("lhc"):find("16m ago",1,true))
scan()
M.advance(10)
assert(requests()["Power Surge"] and Z.net.directoryChecks==1)
empty()

-- Unrelated advertisers compete for the same eight messages. All three
-- scoped hints still get a direct check, even with no live responses.
start(3,0)
for i=1,5 do ad(name("Source",i),"Undercity") end
local s=scan()
M.advance(6)
assert(s.sources>0 and (Z.net.directoryChecks or 0)>0,"unrelated sources crowded out the stop")
M.advance(38)
local seen,n=requests()
for i=1,3 do assert(seen[name("Chapel",i)] and not Z.rows[Z.Key(name("Chapel",i))]) end
assert(Z.net.directoryChecks==3 and s.sources>0 and n==s.sources+s.checks and n<=8)
local report=Z.ScanReport(s)
assert(report:find(n.." asked",1,true) and report:find("3 helper",1,true),report)
local compact=Z.ScanReport(s,true)
assert(not compact:find(chapel,1,true) and compact:find(n.." asked",1,true) and compact:find("3 helper",1,true))
assert(diagnostic("lhc"):find("3 on cooldown",1,true))
empty()

-- An early reply resolves a compact wire code and suppresses more checks.
start(3,0)
scan()
for i=1,20 do
    M.advance(1)
    if (Z.net.directoryChecks or 0)>0 then break end
end
empty()
local first,count=requests()
assert(count==1)
local driver=next(first)
ad(driver,"#0S")
M.advance(45)
local row=assert(Z.rows[Z.Key(driver)])
assert(row.dest==chapel and row.directAt and #Z.List("lhc")==1)
assert(select(2,requests())==1 and Z.net.directoryChecks==1)

start(3,0)
ad("Open Mage","#0S")
scan()
M.advance(45)
assert(select(2,requests())==0 and (Z.net.directoryChecks or 0)==0)

start(7,0)
scan()
M.advance(45)
assert(select(2,requests())==5)
start(0,9)
scan()
M.advance(45)
assert(select(2,requests())==2)
start(7,7)
Z.ui.Show("find")
M.advance(30)
assert(select(2,requests())==2)

-- Offline targets must cost a slot and stay on cooldown across scans.
start(12,0)
local send=C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage=function(prefix,text,dist,target)
    local result=send(prefix,text,dist,target)
    if dist=="WHISPER" then return 12 end
    return result
end
scan()
M.advance(45)
local _,attempts=requests()
assert(attempts>0 and attempts<=5)
empty()
scan()
M.advance(45)
local _,both=requests()
assert(both>attempts and both<=attempts+5)
empty()
C_ChatInfo.SendAddonMessage=send
print("Focused helper discovery, compact stops, scan totals and offline cooldown passed.")
