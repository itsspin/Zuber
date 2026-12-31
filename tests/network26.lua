-- Simulate missing listeners, renumbered channels, sleep, and packet echoes.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local Z=M.load()
M.login()
M.advance(15)
local N=Z.net
assert(N.nativeReady==1 and N.factionReady>=1)
local original=C_ChatInfo.RegisterAddonMessagePrefix
local repair,calls,blocked={},0,false
function C_ChatInfo.RegisterAddonMessagePrefix(tag)
    calls=calls+1
    repair[tag]=(repair[tag] or 0)+1
    if blocked then return false end
    return original(tag)
end
local function enter()
    M.event("PLAYER_ENTERING_WORLD",false,false)
end
local function offer(price,private,order,q,tag)
    local f={"Undercity",1458,521,536,price,"","open",3,6,"A",Z.VERSION}
    f[13],f[26],f[29],f[32],f[40]=q or 0,order,"F",tag or "F7001","Z1"
    local channel=not private and "ZuberA" or nil
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),private and "WHISPER" or "CHANNEL",
        "Frost Wind",nil,nil,M.channels[channel],channel)
    return Z.rows["frost wind"]
end
local d=assert(offer(5500))
M.advance(1)
assert(offer(5500)==d and N.copies==1 and N.publicAds==1)
local e=offer(6200)
assert(e~=d and e.price==6200)
assert(offer(6200,true)~=e and N.directAds==1)
d=offer(8000)
M.advance(3.2)
assert(offer(8000)~=d,"next real refresh was suppressed")
local sent=#M.sent
local oldID=M.channels.ZuberA
M.channels.ZuberA=11
M.prefixes.ZUBER=nil
M.combat=true
enter()
enter()
M.advance(4)
assert(not M.prefixes.ZUBER and calls==0)
M.combat=false
M.advance(3)
assert(M.prefixes.ZUBER and calls==1 and repair.ZUBER==1 and N.nativeReady==1)
local usable
for _,r in ipairs(N.routes) do if r.name=="ZuberA" then usable=r.id end end
assert(usable==11 and oldID~=11 and #M.sent==sent)
enter()
M.advance(3)
assert(calls==1)
blocked=true
M.prefixes.WUBER=nil
enter()
M.advance(80)
assert(N.sharedRegistered==false and repair.WUBER==3 and calls==4)
M.advance(80)
assert(calls==4 and #M.sent==sent,"reconnect did not settle")
blocked=false
enter()
M.advance(2)
assert(N.sharedRegistered and calls==5)
local row=offer(8500,true)
assert(Z.Match("UC")==row)
M.serverStart=M.serverStart+145
enter()
assert(Z.ListingHealth(row)=="stale" and not Z.Match("UC"))
M.serverStart=M.serverStart+680
enter()
assert(not Z.rows[row.key] and not Z.QuoteValid(row) and #M.sent==sent)
row=offer(9200,false,401,1)
assert(Z.CheckListing(row,true))
assert(row.checkAt and not row.directAt)
offer(9200,true,401,2)
assert(not row.directAt,"changed queue cannot confirm a repeated sequence")
offer(9200,true,401,1,"F7004")
assert(not row.directAt,"different node cannot confirm the old quote")
offer(9200,true,401,1)
assert(row.directAt and not row.checkAt)
assert(Z.Request(row))
sent=#M.sent
local ride=Z.ride
enter()
M.advance(1.2)
assert(Z.ride==ride and #M.sent==sent)
print("Passed channel rebinding, bounded repair, clock suspension, duplicate ads, quote identity and silent ride recovery.")
