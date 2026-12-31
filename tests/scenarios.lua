-- From the repository root: lua5.1 tests/scenarios.lua
-- Traffic stays inside Client.lua. Packets are hand-built so a matching error
-- in Z.Encode and Z.Decode cannot make both ends of an exchange look correct.
local M = dofile("tests/Client.lua")
math.randomseed(2718)
local Z = M.load("Zuber")
M.login()
M.advance(15)

local prefix, channel = "WUBER", "WuberRideA"
local checks = 0
local function check(v, message)
    assert(v, message)
    checks = checks + 1
end
local function receive(sender, text, dist, via, tag)
    dist = dist or "CHANNEL"
    if dist == "CHANNEL" then via = via or channel end
    M.event("CHAT_MSG_ADDON", tag or prefix, text, dist, sender, nil, nil, M.channels[via], via)
end
local function sent(kind, recipient)
    local last, count = nil, 0
    for _, m in ipairs(M.sent) do
        if m.prefix == prefix and m.text:sub(1,3) == kind.."~1" and
           (not recipient or (m.target == recipient and m.distribution == "WHISPER")) then
            last,count = m,count+1
        end
    end
    return last,count
end
local function wire(kind, seq, fields)
    local f = {}
    for i=1,34 do f[i] = "" end
    if kind == "D" then
        f[1],f[2],f[3],f[4] = "Ironforge","1455","346","619"
        f[5],f[6],f[7],f[8],f[9],f[10] = "13500","Cloud Nine","open","3","2","A"
        f[13],f[15],f[29] = "1",M.realm,"F"
    end
    f[26] = tostring(seq)
    for k,v in pairs(fields or {}) do f[k] = v end
    return kind.."~1~"..table.concat(f,"~")
end

-- Codec, identity, currency, user choices.
check(M.prefixes[prefix] and M.channels[channel], "primary channel joined")
check(Z.net.ready==3 and M.channels.WuberLiftA and M.channels.ZuberA, "two shared memberships and one native")
check(Z.Discover(true) and not Z.Discover(true),"rate-limited discovery")
local query=sent("Q")
check(query and query.distribution=="CHANNEL" and query.target==M.channels[channel],
    "discovery goes to a joined channel by ID")
check(Z.me == "nova star" and Z.myFaction == "A" and Z.World() == "F", "login identity")
check(Z.Key("Ari-Snow-CAMWOWUS1Realm1PvE") == Z.Key("Ari Snow"), "surname and realm")
check(Z.Name("Jean-Luc Picard-CAMWOWUS1Realm1PvE") == "Jean-Luc Picard", "hyphenated name")
check(Z.Cost(0) == "Free" and Z.Cost(10102) == "1g 1s 2c", "currency")
check(Z.Encode("Q", "", nil, 5) == "Q~1~~~5", "empty fields on send")
local kind, f = Z.Decode("Q~1~~~5~")
check(kind == "Q" and #f == 4 and f[1]=="" and f[3]=="5" and f[4]=="", "empty fields on receive")
check(not Z.Encode("D", "X~Y") and not Z.Encode("R", "bad|T") and not Z.Encode("X", "\n"), "escaped fields")
for _, bad in ipairs({"", "R", "X~0", "D~10", "D~1x", "D~2~", "D~1~|cffffffff",
    "D~1~\n", "ZQ~1~", "D~1"..string.rep("~", 41), "Q~1~"..string.rep("a", 252)}) do
    check(not Z.Decode(bad), "invalid packet accepted")
end
for _, n in ipairs({"1e4", "0xff", "-1", "nan", "", "2.5", " 5000", "100000000"}) do
    check(not Z.Number(n,0,99999999), "invalid integer "..n)
end

-- Faction and realm determine visibility. Paid markers are ignored.
-- Delayed announcements cannot undo a numbered close.
local addr, key = "Ari Snow-CAMWOWUS1Realm1PvE", "ari snow"
local body = wire("D",1)
receive(addr,body,"GUILD")
receive(addr,body,"CHANNEL",channel,"UNRELATED")
receive(addr,body,"CHANNEL","General")
receive("Bad|Sender",body)
M.secret=body
receive(addr,body)
M.secret=nil
receive(M.player,body)
check(next(Z.rows) == nil, "foreign prefix, distribution or own echo admitted")
receive(addr,body)
local d = Z.rows[key]
check(d and d.addr == addr and d.name == "Ari Snow", "driver identity")
check(d.dest=="Ironforge" and d.map==1455 and d.x==346 and d.y==619 and d.price==13500, "advertised quote")
check(Z.Visible(d) and Z.Available(d) and d.seats==2 and d.queue==1, "bookable row")
check(#Z.List("Iron Forge")==1 and #Z.List("cloud")==1 and #Z.List("%[.(")==0, "literal search")
check(#Z.List("",true)==0, "favorites off")
Z.char.stars[key]=true
check(#Z.List("",true)==1, "favorites on")
Z.char.stars[key]=nil
receive("Other Faction",wire("D",1,{[10]="H"}))
check(not Z.rows["other faction"], "opposite faction")
receive("Far Away",wire("D",1,{[29]="B"}))
check(#Z.List("")==1, "other world filtered")
receive("Other Fare",wire("D",1,{[5]="10000",[25]="1"}))
check(#Z.List("")==2, "premium marker has no visibility penalty")
Z.db.showAll=true
local list=Z.List("")
check(#list==2 and list[1].key=="other fare", "a retired visibility setting cannot exclude cheaper drivers")
Z.db.showAll=false
receive("Other Fare",wire("X",2))
receive(addr,wire("D",3,{[7]="busy"}))
receive(addr,wire("D",2))
check(Z.rows[key].state=="busy" and #Z.List("",false,true)==0, "stale open ignored")
receive(addr,wire("X",3))
receive(addr,wire("D",3))
check(not Z.rows[key], "close wins tie")
receive(addr,wire("D",4))
receive(addr,wire("X",2))
check(Z.rows[key] and Z.rows[key].order==4, "reopened before delayed close")
for i, change in ipairs({{[5]="1e4"},{[5]="-1"},{[5]="100000000"},{[7]="offline"},{[10]="?"}}) do
    local sender = "Bad "..string.char(64+i)
    receive(sender,wire("D",1,change))
    check(not Z.rows[Z.Key(sender)],"malformed beacon "..i)
end
receive("No Data","D~1~~")
check(not Z.rows["no data"], "incomplete beacon")
receive("Quick Stop",wire("D",1),"WHISPER")
check(Z.Visible(Z.rows["quick stop"]),"direct announcement")
receive("Quick Stop","X~1","WHISPER")
check(not Z.rows["quick stop"],"legacy unnumbered closure")
M.event("CHAT_MSG_ADDON",prefix,body,"CHANNEL","Other Station",nil,nil,M.channels[channel])
check(Z.Visible(Z.rows["other station"]),"numeric channel fallback")
M.advance(155)
check(Z.Visible(Z.rows[key]), "modern announcements survive sparse heartbeats")
M.advance(510)
check(not next(Z.rows), "unrefreshed rows expire")
local function sampleName(i)
    return "Example "..string.char(65+math.floor(i/26),65+i%26)
end
for i=1,530 do receive(sampleName(i),body) end
check(#Z.List("")==512,"listing storage bounded")
local unnumbered="D~1~Ironforge~1455~346~619~13500~~open~3~2~A"
for i=1,5000 do receive(sampleName(i%500+1),unnumbered) end
check(#Z.List("")==512,"repeated updates do not accumulate duplicate listings")
for i=1,530 do receive(sampleName(i),"X~1") end
check(not next(Z.rows),"bulk closures reclaim listing slots")

-- A rider confirms a specific quote. Identity plus the six-letter trip ID
-- bind all updates, including those which arrive out of order.
receive(addr,wire("D",20))
local old = Z.rows[key]
receive(addr,wire("D",21,{[5]="14000"}))
check(not Z.Request(old) and not Z.ride, "stale quote rejected")
M.group = {"A Friend"}
check(not Z.Request(Z.rows[key]), "already grouped")
M.group = {}
M.sendResult=3
check(not Z.Request(Z.rows[key]) and not Z.ride, "throttled message cannot open a ride")
M.sendResult=nil
local function request()
    M.advance(6)
    check(Z.Request(Z.rows[key]), "request failed")
    local r = Z.ride
    local msg = sent("R",addr)
    check(msg and msg.text:match("^R~1~%a%a%a%a%a%a~Ironforge~14000") and
          msg.text == r.body and r.state=="requesting", "wire request")
    return r.id
end
local id = request()
local accept = "A~1~"..id.."~13500~20"
receive("Someone Else",accept,"WHISPER")
receive(addr,accept,"CHANNEL")
receive(addr,"A~1~Wrongx~13500~20","WHISPER")
check(Z.ride.state=="requesting", "unrelated replies ignored")
receive(addr,"P~1~"..id.."~2~35","WHISPER")
check(Z.ride.position==2 and Z.ride.state=="queued","queue position")
receive(addr,accept,"WHISPER")
check(Z.ride.state=="accepted" and Z.ride.price==13500,"lower fare accepted")
local function stage(s) receive(addr,"S~1~"..id.."~"..s,"WHISPER") end
stage("summoning")
stage("invited")
check(Z.ride.state=="summoning", "late stage cannot rewind")
stage("failed")
check(Z.ride.state=="invited", "failed ritual can be retried")
stage("waiting")
check(Z.ride.state=="portal", "portal alias")
stage("arrived")
stage("done")
check(not Z.ride and Z.summary.price==13500, "completed trip")
id=request()
receive(addr,"A~1~"..id.."~14001~5","WHISPER")
check(not Z.ride and sent("C",addr).text=="C~1~"..id,"never accept a higher fare")
id=request()
Z.Cancel()
check(not Z.ride and sent("C",addr).text=="C~1~"..id,"cancel")
id=request()
receive(addr,"N~1~"..id.."~full","WHISPER")
check(not Z.ride,"driver declined")
id=request()
local first, n = sent("R",addr)
M.advance(10)
local retry, m = sent("R",addr)
check(m==n+1 and first.text==retry.text, "single retry reuses ride ID")
M.advance(34)
check(not Z.ride and select(2,sent("R",addr))==m, "no response times out")

-- Driver controls. Group invites are recorded by the mock, never performed.
Z.char.autoInvite=false
M.class="MAGE"
check(not Z.StartDrive("Stormwind",15000),"class gate")
M.class="WARLOCK"
check(not Z.StartDrive("Stormwind",-1),"reject negative fare")
M.group, M.leader = {"Some One"}, false
check(not Z.StartDrive("Stormwind",15000),"requires permission to invite")
M.group, M.leader = {}, true
check(Z.StartDrive("Stormwind",15000),"open service")
local beacon = sent("D")
check(beacon and beacon.text:match("^D~1~Stormwind~1453~520~640~15000~"),"driver quote")
local buyer, row = "Rowan Sky"
local function ask(who, token)
    receive(who,"R~1~"..token.."~Stormwind~15000","WHISPER")
end
local q=Z.drive.queue
ask(buyer,"123456")
receive(buyer,"R~1~AbCdEf~Stormwind~15000")
check(#q==0,"invalid ID or public request ignored")
ask(buyer,"AbCdEf")
ask(buyer,"AbCdEf")
row=q[1]
check(#q==1 and row.state=="pending" and #M.invites==0,"duplicate asks stay pending")
receive("Someone Else","C~1~AbCdEf","WHISPER")
check(q[1]==row and not Z.DriverAction(row,"invite"), "no spoofed cancel or premature invite")
for _,action in ipairs({"accept","invite","summoning","portal","arrived","done"}) do
    M.advance(3)
    check(Z.DriverAction(row,action),"driver step "..action)
end
check(#M.invites==1 and M.invites[1]==buyer and #q==0, "one invite, queue drained")
check(sent("S",buyer).text=="S~1~AbCdEf~done", "terminal rider notification")
ask(buyer,"AbCdEf")
check(#q==0 and not Z.DriverAction(row,"invite"),"replayed request or stale control")
M.advance(3)
ask(buyer,"GhIjKl")
check(#q==1,"new request")
receive(buyer,"C~1~GhIjKl","WHISPER")
check(#q==0,"buyer cancellation")
M.advance(3)
ask(buyer,"MnOpQr")
check(#q==1,"request pending before timeout")
M.advance(45)
check(#q==0 and sent("N",buyer),"unanswered request expires")
M.x = M.x + .05
M.advance(6)
check(not Z.drive.active and sent("X"),"moving away closes listing")
M.advance(6)
check(Z.StartDrive("Stormwind",15000),"resume")
for i=1,10 do ask("Passenger "..string.char(64+i),"AbCdEf") end
check(#q==8 and #M.invites==1,"bounded queue and no automatic invites")
Z.StopDrive()
M.advance(20)
check(#q==0 and sent("N","Passenger A").text=="N~1~AbCdEf~closed","closing drains queued riders")

print(("Passed %d addon checks under %s"):format(checks,_VERSION))
