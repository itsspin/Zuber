-- Membership checks through the mock client's channel API, timers and events.
local M,Z
local ride,lift,numbered="WuberRideH","WuberLiftH","WuberRideH2"
local function session(channels,hint)
    if M then
        for _,f in ipairs(M.frames) do
            if f.name and _G[f.name]==f then _G[f.name]=nil end
        end
    end
    M=dofile("tests/Client.lua")
    M.faction,M.channels="Horde",channels or {}
    if hint then M.serverStart=hint.at+60 end
    ZuberDB,ZuberCharacter=nil,{liveRoute=hint}
    Z=M.load("Zuber")
end
local function asked(id)
    for _,packet in ipairs(M.sent) do
        if packet.distribution=="CHANNEL" and packet.target==id and Z.Decode(packet.text)=="Q" then
            return packet.at
        end
    end
end
local function notice(event,name)
    local id=M.channels[name]
    M.event("CHAT_MSG_CHANNEL_NOTICE",event,"","",id..". "..name,"","","",id,name)
end

-- A channel number by itself does not establish a usable membership.
session({[ride]=3,[lift]=4,Unrelated=7})
local original,leave=GetChannelList,LeaveChannelByName
GetChannelList=function()
    local slots={original()}
    for i=1,#slots,3 do
        if slots[i+1]==ride or slots[i+1]==lift then slots[i+2]=true end
    end
    return unpack(slots)
end
LeaveChannelByName=function(name)
    assert(name~="Unrelated" and name~=ride and name~=lift,"pre-existing channel removed")
    return leave(name)
end
M.login()
Z.ui.Show("find")
M.advance(30)
assert(not asked(3) and not asked(4) and not asked(7),"inactive or unrelated slot queried")
assert(M.channels.Unrelated==7 and M.channels[ride]==3 and M.channels[lift]==4)
assert(asked(M.channels.WuberRoadH) or asked(M.channels.WuberTripH),"use a working faction route")

-- The game exposes an ID immediately. Wait for confirmation or a four-second
-- grace period. A refusal instead rules out that ID even while still numbered.
for _,event in ipairs({"YOU_JOINED","silence","NOT_ALLOWED_IN_CHANNEL"}) do
    session()
    local join=JoinTemporaryChannel
    local started
    JoinTemporaryChannel=function(name)
        if name~=ride then return join(name) end
        started,M.channels[name]=M.now,3
        return true
    end
    M.login()
    Z.ui.Show("find")
    M.advance(3)
    assert(started and not asked(3),"probing before join confirmation")
    if event~="silence" then notice(event,ride) end
    if event=="YOU_JOINED" then
        M.advance(1)
        assert(asked(3) and asked(3)<started+4,"confirmed route should be usable immediately")
    elseif event=="silence" then
        M.advance(4)
        assert(asked(3) and asked(3)>=started+4,"a silent join needs the full grace period")
    else
        M.advance(25)
        assert(M.channels[ride]==3 and not asked(3) and asked(M.channels[lift]),"skip the explicitly refused slot")
    end
end

session({[ride]=3,[lift]=4,[numbered]=6})
M.login()
M.advance(3)
local f={"Undercity",1458,421,510,14500,"","open",3,2,"H","3.0.3"}
f[29],f[32]="F","F6796"
M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("D",unpack(f,1,32)),"CHANNEL","Autumn Sky",nil,nil,6,numbered)
assert(Z.Visible(Z.rows["autumn sky"]),"accept numbered channels in the second round")
local hint=assert(Z.char.liveRoute)
assert(hint.index==13 and hint.faction=="H" and hint.world=="F","remember the productive channel index")

session({[ride]=3,[lift]=4,Unrelated=7},hint)
M.login()
M.advance(15)
local id=assert(M.channels[numbered],"restore the recent route alongside two regular memberships")
Z.ui.Show("find")
M.advance(1)
assert(asked(id) and M.channels[ride]==3 and M.channels[lift]==4 and M.channels.Unrelated==7,
    "first search should reach the remembered route without disturbing existing channels")
print("Passed inactive slots, delayed joins, explicit refusals and numbered-route recovery across reloads.")
