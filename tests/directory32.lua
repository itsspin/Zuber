-- The optional helper may suggest a contact or numbered channel, never a ride.
local M,Z
local function start(data,history,realm,off)
    if M then
        for _,f in ipairs(M.frames) do if f.name and _G[f.name]==f then _G[f.name]=nil end end
    end
    M=dofile("tests/Client.lua")
    M.serverStart=1800000000
    M.faction,M.realm="Horde",realm or "US-PvE"
    ZuberHelperData,ZuberHelperHistory=data,history
    ZuberDB,ZuberCharacter={setupDone=true,helperOff=off},nil
    Z=M.load()
    M.login()
    M.advance(20)
    assert(not next(Z.rows) and #M.sent==0 and #M.chat==0 and not Z.ride)
end
local function requests()
    local out={}
    for _,p in ipairs(M.sent) do
        if p.distribution=="WHISPER" then
            assert(Z.Decode(p.text)=="Q" and not out[p.target])
            out[p.target]=p.prefix
        end
    end
    assert(not Z.ride and #M.chat==0 and #M.invites==0)
    return out
end
local function send(name,chan,native,kind)
    local prefix=native and "ZUBER" or "WUBER"
    local f={"Undercity",1458,450,560,13500,"","open",3,2,"H"}
    f[29],f[32]="F","F7001"
    M.event("CHAT_MSG_ADDON",prefix,Z.Encode(kind or "D",unpack(f,1,32)),chan and "CHANNEL" or "WHISPER",
        name,nil,nil,chan and assert(M.channels[chan]),chan)
end

start(nil)
assert(not Z.DirectoryEnabled())
send("Open Driver","WuberRideH")
M.event("PLAYER_LOGOUT")
assert(not ZuberHelperHistory and Z.rows["open driver"])

local feed={v=1,scope="FH",made=1799999980,serverTime=1799999800,servers={[7001]="F"},
    routes={"FH|1799999900|P|19","FH|1799999900|N|3","FH|1799999970|R|401","FA|1799999999|R|7"},
    drivers={"FH|1799999900|I|Quiet Moon|","FH|1799999000|I|Quiet Moon|","FH|1799999000|I|Blocked Person|",
        "FH|1799999001|I|Nova Star|","FA|1799999200|I|Wrong Side|","GH|1799999500|I|Other Realm|",
        "FH|1790000000|Z|Expired Name|","FH|1800006000|I|Future Name|","FH|1799999300|I|Bad|Name|",
        "FH|1799999300|I|Wrong~Name Here|",false,42}}
local localList={"FH|1799999077|Z|Native Driver|Undercity","FH|1799999222|S|Old Rider|Stormwind"}
start(feed,localList,"")
assert(Z.World()=="F" and Z.realmSource=="helper server ID")
assert(M.channels.WuberWheelH2 and M.channels.ZuberH and M.channels.ZuberH3)
Z.char.blocks["blocked person"]=true
assert(Z.DirectoryStatus():find("3 hints",1,true))
SlashCmdList.ZUBER("network")
assert(Z.ui.discovery.helper:IsVisible() and Z.ui.discovery.total:GetText()=="0 total")
Z.ui.discovery.helper:Click()
assert(#M.sent==0)
SlashCmdList.ZUBER("scan uc")
M.combat=true
M.advance(7)
assert(not next(requests()))
M.combat=false
M.advance(10)
local q=requests()
assert(q["Native Driver"]=="ZUBER" and q["Quiet Moon"]=="WUBER" and not q["Old Rider"])
assert(Z.net.directoryChecks==2 and not next(Z.rows))
send("Quiet Moon",nil,false)
assert(Z.rows["quiet moon"].price==13500 and Z.rows["quiet moon"].directAt)
send("Live Local","ZuberH",true)
send("Shared Local","WuberWheelH2")
M.event("PLAYER_LOGOUT")
local saved=table.concat(ZuberHelperHistory,"\n")
assert(saved:find("|Z|Live Local|Undercity",1,true) and saved:find("|S|Shared Local|Undercity",1,true))
assert(saved:find("|N|1",1,true) and saved:find("|R|19",1,true))
assert(not saved:find("|I|",1,true) and not saved:find("13500",1,true) and not saved:find("Blocked Person",1,true))

start(feed,nil,"EU-PvP")
assert(Z.World()=="B" and Z.realmSource=="realm name" and not Z.DirectoryRoute())
Z.ui.Show("find")
M.advance(28)
assert(not next(requests()))

start(feed,nil,"",true)
assert(Z.World()=="" and not Z.DirectoryEnabled())
SlashCmdList.ZUBER("helper on")
assert(Z.DirectoryEnabled() and Z.World()=="F")
SlashCmdList.ZUBER("helper off")
assert(not Z.DirectoryEnabled() and Z.World()=="" and not Z.DirectoryRoute())
Z.ui.Show("find")
M.advance(28)
assert(not next(requests()))

start({v=1,scope="FH",made=1799900000,drivers=feed.drivers,routes=feed.routes,
    serverTime=1799000000,servers=feed.servers},nil,"")
assert(Z.World()=="" and not Z.DirectoryRoute())
Z.char.world=7
Z.ui.Show("find")
M.advance(30)
assert(not next(requests()))

start(feed)
Z.char.blocks["blocked person"]=true
send("Quiet Moon",nil,false,"X")
Z.ui.Show("find")
M.advance(30)
assert(not next(requests()),"an explicit close outranks the directory")
M.event("PLAYER_LOGOUT")
start(feed,ZuberHelperHistory)
Z.char.blocks["blocked person"]=true
Z.ui.Show("find")
M.advance(30)
assert(not next(requests()),"a reload must not revive a withdrawn hint")

start(feed,nil,"")
M.group={"First Person","Second Person"}
assert(Z.StartDrive("Undercity",10000))
SlashCmdList.ZUBER("helper off")
assert(Z.DirectoryEnabled() and Z.World()=="F" and Z.drive.active)
Z.StopDrive()
SlashCmdList.ZUBER("helper off")
assert(not Z.DirectoryEnabled())

start(feed)
Z.char.blocks["blocked person"]=true
Z.ui.Show("find")
Z.ui.window:Hide()
M.advance(76)
assert(not next(requests()))
Z.ui.Show("find")
M.advance(30)
assert(Z.net.directoryChecks==1 and requests()["Quiet Moon"]=="WUBER")
M.advance(80)
Z.Discover(true)
M.advance(25)
assert(Z.net.directoryChecks==1,"no repeated checks on a missed hint")
start(feed)
Z.ui.Show("find")
send("Already Here","ZuberH",true)
M.advance(20)
assert(not next(requests()),"existing openings take priority")
local full={v=1,scope="FH",made=1799999980,drivers={}}
for i=1,141 do
    local stamp=i<=70 and 1799999900 or i<=108 and 1799700000 or 0
    full.drivers[i]="FH|"..stamp.."|I|Driver "..string.char(65+math.floor(i/26),65+i%26).."|"
end
start(full)
local label,note=Z.DirectoryStatus()
assert(label:find("141 hints",1,true) and note:find("70 seen in 48h",1,true))
Z.ui.Show("find")
M.advance(20)
assert(Z.net.directoryChecks==2 and not next(Z.rows))
for name in pairs(requests()) do
    local a,b=name:byte(-2,-1)
    assert((a-65)*26+b-65<=70,"a recent contact must come first")
end
start({v=1,scope="FH",made=1799999980,drivers={"FH|0|I|No Sighting|","FH|1799700000|I|Older Sighting|"}})
Z.ui.Show("find")
M.advance(20)
assert(requests()["No Sighting"] and requests()["Older Sighting"] and not next(Z.rows))
M.serverStart=M.serverStart+86400
assert(Z.DirectoryStatus():find("0 hints",1,true))
print("Passed optional directory, private checks, scoped history, route hints, expiry, combat, offline and independent discovery.")
