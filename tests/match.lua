-- Run under Lua 5.1. Listing contents and ratings only exist in this client.
local M = dofile("tests/Client.lua")
local Z = M.load()
M.login()
M.advance(15)
local checks = 0
local function check(ok, why)
    assert(ok, why)
    checks = checks + 1
end

check(Z.sortNames[Z.db.sort] == "SmartMatch", "SmartMatch on a fresh install")
ZuberDB = {sort=4}
Z.Init()
check(Z.sortNames[Z.db.sort] == "Destination", "retain prior alphabetical preference")
Z.db.sort = 4
Z.Init()
check(Z.sortNames[Z.db.sort] == "SmartMatch", "migrate just once")
for i=1,#Z.sortNames do check(#Z.SortHint(i)>0, "sort help "..i) end

local function advert(name, fare, line, state, special)
    local f = {"Ironforge","1455","346","619",tostring(fare),"",state or "open",
        "3","2","A","","",tostring(line)}
    if special then f[25] = "1" end
    local k = Z.Key(name)
    assert(Z.Advert("D",f,name,k,660))
    return Z.rows[k]
end
local ratings = {
    ["ada"]={4,2}, ["bea"]={5,1}, ["cary"]={5,3}, ["dey"]={2,3}, ["eli"]={5,7},
}
local score, calls = Z.Score, 0
Z.Score = function(role,key)
    assert(role=="driver")
    calls = calls + 1
    local r = ratings[key]
    if r then return r[1],r[2],false end
    return nil,0,false
end
local ada = advert("Ada",10000,0)
local bea = advert("Bea",10500,0)
local cary = advert("Cary",11500,1)
local dey = advert("Dey",5000,0)
local eli = advert("Eli",5000,0,"busy")
local fox = advert("Fox",8000,2)
local gray = advert("Gray",8000,2,"open",true)
local function order(expected)
    local list = Z.List()
    local actual = {}
    for i,d in ipairs(list) do actual[i]=d.name end
    check(table.concat(actual,",")==expected, "order was "..table.concat(actual,","))
end

order("Bea,Ada,Fox,Gray,Cary,Dey,Eli")
check(calls==7, "read history once per visible driver")
check(bea.price==10500 and cary.queue==1, "sort preserves quote and queue")
Z.db.showAll = true
order("Bea,Ada,Fox,Gray,Cary,Dey,Eli")
Z.db.showAll = nil
gray=advert("Gray",8000,2,"open")
order("Bea,Ada,Fox,Gray,Cary,Dey,Eli")
Z.db.sort = 5
order("Cary,Bea,Ada,Fox,Gray,Dey,Eli")
ratings.dey = {3,4}
order("Cary,Bea,Ada,Dey,Fox,Gray,Eli")
ratings.dey = nil
order("Cary,Bea,Ada,Dey,Fox,Gray,Eli")
calls = 0
Z.char.stars.cary = true
check(#Z.List("Ironforge",true,true)==1 and calls==1, "filter before scoring")
calls = 0
Z.db.sort=1
order("Dey,Fox,Gray,Ada,Bea,Cary,Eli")
Z.db.sort=2
order("Dey,Ada,Bea,Cary,Fox,Gray,Eli")
Z.db.sort=3
cary.seen=M.now+1
order("Cary,Dey,Fox,Gray,Ada,Bea,Eli")
check(calls==0, "plain sorts skip history lookups")

-- Benchmark the real local score lookup and comparator on a full board.
-- Timing is informational and intentionally not a machine-specific pass gate.
Z.Score = score
Z.db.sort = 4
for i=1,505 do
    advert("Bench "..string.char(65+math.floor(i/26),65+i%26),5000+i*401%12000,i%6)
end
local baseline = Z.List()
check(#baseline==512,"full board")
local rounds, start = 80, os.clock()
for i=1,rounds do
    local list = Z.List()
    assert(list[1]==baseline[1] and list[512]==baseline[512])
end
print(("Passed %d matching checks under Lua 5.1, 512 listings sorted in %.2f ms per refresh (%d runs).")
    :format(checks,(os.clock()-start)*1000/rounds,rounds))
start=os.clock()
for i=1,rounds do
    local list,_,_,places=Z.List("",false,false,true)
    assert(#list==512 and #places>=1 and places[1].total>0)
end
print(("Passed popular sorting with 512 listings in %.2f ms per refresh (%d runs).")
    :format((os.clock()-start)*1000/rounds,rounds))
