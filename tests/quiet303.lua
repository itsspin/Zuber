-- Quiet US PvE faction channels. All messages below stay in the test client.
local function open()
    ZuberDB,ZuberCharacter=nil,nil
    local M=dofile("tests/Client.lua")
    M.faction,M.realm="Horde","CAMWOW US1 Realm 1 PvE"
    local Z=M.load("Zuber")
    M.login()
    M.advance(15)
    assert(Z.World()=="F" and M.channels.WuberRideH and M.channels.WuberLiftH)
    assert(not M.channels.WuberFareH and #M.sent==0)
    Z.ui.Show("find")
    return M,Z,Z.ui
end

local M,Z,W=open()
local fare="WuberFareH"
local function asked()
    for _,m in ipairs(M.sent) do
        if m.distribution=="CHANNEL" and m.target==M.channels[fare] and Z.Decode(m.text)=="Q" then
            return true
        end
    end
end
for i=1,17 do
    M.advance(1)
    if asked() then break end
end
assert(asked() and not next(Z.rows),"an empty board should ask on Fare within 17 seconds")

local function listing(name,id,channel,order,price)
    local f={"Undercity",1458,480,535,price,"","open",3,2,"H","3.0.3","",0}
    f[26],f[29],f[32],f[35]=order,"F","F6796","P1002bIFern Cloud@#01"
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("D",unpack(f,1,35)),"CHANNEL",name,nil,nil,id,channel)
    M.advance(.2)
end
local id=M.channels[fare]
listing("Iris Sky",id,fare,5000010,12500)
local row=assert(Z.rows["iris sky"])
assert(row.dest=="Undercity" and row.price==12500 and Z.Visible(row) and Z.Available(row))
assert(not Z.rows["fern cloud"] and W.rows[1].d==row and W.rows[1]:IsVisible(),"only first-hand offers appear")
M.advance(60)
assert(M.channels[fare]==id,"the productive route stays joined")
W.window:Hide()
M.advance(2)
W.Show("find")
assert(W.rows[1].d==row and W.rows[1]:IsVisible(),"reopening preserves recent results")
M.channels[fare],M.channels.Unrelated=32,id
listing("Stale Route",id,nil,5000080,10000)
listing("Stale Route",id,fare,5000080,10000)
assert(not Z.rows["stale route"],"a recycled channel number cannot publish a listing")
listing("Iris Sky",32,nil,5000081,13500)
assert(W.rows[1].d.price==13500 and W.rows[1].d==Z.rows["iris sky"],"renumbered route still works")
for _,m in ipairs(M.sent) do assert(not m.text:match("^R~"),"discovery must not book") end
assert(not Z.ride and #M.chat==0 and #M.invites==0)

-- Simulate a fresh session without sharing named mock widgets.
for _,f in ipairs(M.frames) do
    if f.name and _G[f.name]==f then _G[f.name]=nil end
end
M,Z,W=open()
M.advance(2)
W.window:Hide()
local sent,joins,join=#M.sent,0,JoinTemporaryChannel
JoinTemporaryChannel=function(...)
    joins=joins+1
    return join(...)
end
M.advance(90)
assert(not next(Z.rows) and #M.sent==sent and #M.chat==0 and joins==0,
    "closing the empty board must suspend extra discovery")
print("Passed quiet-channel recovery, ordinary field-35 listing, renumbering and closed-board silence.")
