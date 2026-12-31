-- Prefix registration, channel membership and extra scans are independent.
local M,Z
local function session(setup)
    if M then
        for _,w in ipairs(M.frames) do
            if w.name and _G[w.name]==w then _G[w.name]=nil end
        end
    end
    ZuberDB,ZuberCharacter,C_AddOns={setupDone=true},nil,nil
    M=dofile("tests/Client.lua")
    if setup then setup() end
    Z=M.load()
    M.login()
    M.advance(15)
end
local function report(part)
    local before=#M.sent
    local s=Z.DiscoveryReport()
    assert(#s<220 and s:find(part,1,true),s)
    assert(#M.sent==before)
end

-- A slot alone doesn't tell us that listings on the other network work.
session(function()
    M.channels={ZuberA=3,WuberNet=4}
    M.refuseJoin=true
end)
local state,hint=Z.DiscoveryHealth()
assert(state=="Limited" and hint:find("faction"))
report("Zuber 1, shared 1 (0 faction)")
session(function()
    M.channels={WuberRideA=3,WuberLiftA=4}
    M.refuseJoin=true
end)
state,hint=Z.DiscoveryHealth()
assert(state=="Limited" and hint:find("Zuber") and Z.NativeLabel()=="Shared only")
report("Zuber 0, shared 2 (2 faction)")

-- A duplicate is harmless when the client confirms the registered prefix.
session(function()
    local register=C_ChatInfo.RegisterAddonMessagePrefix
    function C_ChatInfo.RegisterAddonMessagePrefix(tag)
        register(tag)
        if tag=="WUBER" then return false end
        return true
    end
end)
assert(Z.DiscoveryHealth()=="Live")
assert(Z.net.nativeRegistered==true and Z.net.sharedRegistered==true)
report("Zuber ready, shared ready, crew ready")
local messages={}
Z.Notify=function(s) messages[s]=true end
SlashCmdList.ZUBER("status")
assert(messages[Z.DiscoveryReport()] and #M.sent==0 and #M.chat==0)

-- An explicit failure, missing API and unknown result are different cases.
session(function()
    local register=C_ChatInfo.RegisterAddonMessagePrefix
    function C_ChatInfo.RegisterAddonMessagePrefix(tag)
        if tag=="WUBER" then return false end
        return register(tag)
    end
end)
assert(Z.DiscoveryHealth()=="Limited" and Z.NetworkLabel():find("Shared unavailable"))
assert(Z.net.sharedRegistered==false)
report("Zuber ready, shared failed")
session(function()
    C_ChatInfo.IsAddonMessagePrefixRegistered=nil
    function C_ChatInfo.RegisterAddonMessagePrefix(tag)
        if tag=="ZUBER" then error("client denied prefix") end
        if tag=="WUBER" then return true end
    end
end)
assert(Z.DiscoveryHealth()=="Limited" and Z.NativeLabel()=="Unavailable")
assert(Z.net.nativeRegistered==false and Z.net.crewRegistered==nil)
report("Zuber failed, shared ready, crew unknown")
session(function()
    C_ChatInfo.RegisterAddonMessagePrefix=nil
    C_ChatInfo.IsAddonMessagePrefixRegistered=nil
end)
assert(Z.DiscoveryHealth()=="Offline")
report("Zuber failed, shared failed")

-- Status checks explain the pause without initiating or restarting any search.
session()
report("Open Ride")
M.instance="party"
Z.ui.Show("find")
report("inside an instance")
M.advance(10)
assert(Z.DiscoveryHealth()=="Paused" and Z.net.stops==0 and Z.net.alternates==0)
M.instance=nil
M.combat=true
report("during combat")
M.advance(12)
assert(Z.net.stops==0 and Z.net.alternates==0)
M.combat=false
C_AddOns={IsAddOnLoaded=function(addon) return addon=="Wyft" end}
report("another ride addon")
M.advance(75)
assert(not Z.net.searching and Z.net.stops==0 and Z.net.alternates==0)
Z.ui.Show("find")
Z.ui.Scan("uc")
M.advance(40)
assert(not Z.net.searching and Z.net.stops==0 and Z.net.alternates==0)

-- A quiet board spends exactly the same visits and queries as 2.3. Two
-- short-range visits precede a medium and a wider visit for both factions.
for _,side in ipairs({"Alliance","Horde"}) do
    local faction=side:sub(1,1)
    local extra,joins={},0
    session(function()
        M.faction=side
        M.channels.Unrelated=7
        local join=JoinTemporaryChannel
        function JoinTemporaryChannel(name)
            joins=joins+1
            if name:match("^WuberStop") then
                local id=assert(tonumber(name:match("^WuberStop"..faction.."(%d+)$")))
                local base=math.floor((GetServerTime()-32400)/86400)%25*1600
                extra[#extra+1]=id-base
            end
            return join(name)
        end
    end)
    Z.ui.Show("find")
    report("Extra checks running")
    M.advance(75)
    assert(#extra==4 and extra[1]~=extra[2])
    assert(extra[1]>=1 and extra[1]<=100 and extra[2]>=1 and extra[2]<=100)
    assert(extra[3]>100 and extra[3]<=400 and extra[4]>400 and extra[4]<=1600)
    assert(Z.net.alternates==3 and Z.net.stops==4 and joins==11)
    assert(not Z.net.searching and Z.net.quiet and #M.sent==12)
    for _,msg in ipairs(M.sent) do assert(msg.distribution=="CHANNEL" and Z.Decode(msg.text)=="Q") end
    for name in pairs(M.channels) do assert(not name:match("^WuberStop")) end
    for i=1,20 do report("Extra checks idle") end
    M.advance(60)
    assert(joins==11 and #M.sent==12 and not Z.ride and #M.chat==0 and M.channels.Unrelated==7)
end
print("Network 2.4 passed: registration, partial access, pause reasons, rotating pools and fixed traffic limits")
