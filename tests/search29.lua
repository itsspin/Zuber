-- Exercise repeated ad refreshes while a rider searches and reviews quotes.
-- Count work and compare with a full board instead of asserting a frame rate.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,reducedMotion=true}
function C_Map.GetMapInfo(id)
    if id==1458 then return {mapID=id,name="Fossoyeuse"} end
end
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui
local function ad(i,where,price,life,world,state)
    local name="Driver "..i
    local f={where,"1458","510","614",tostring(price or 10000+i),"",state or "open","3","6","A",Z.VERSION}
    f[13],f[29],f[39],f[40]=tostring(i%4),world or "F","P1:4:10:12","Z1"
    assert(Z.Advert("D",f,name,Z.Key(name),life or 660))
    return Z.rows[Z.Key(name)]
end
local function withdraw(d)
    Z.Advert("X",{},d.addr,d.key)
end
for i=1,512 do ad(i,i<=5 and "Undercity" or "Stormwind") end

local exact,near,score,sort=Z.ExactStop,Z.NearStop,Z.Score,table.sort
local nExact,nNear,nScore,maxSort=0,0,0,0
function Z.ExactStop(...) nExact=nExact+1 return exact(...) end
function Z.NearStop(...) nNear=nNear+1 return near(...) end
local start=os.clock()
for i=1,200 do
    ad(i+10,"Stormwind",5000+i)
    local r=Z.RideChoices("Undercity")
    assert(r.open==5 and r.measured==5 and r.cheapest.price==10001)
end
local elapsed=(os.clock()-start)*1000
assert(nNear==0 and nExact==1000,"matching visited unrelated destinations")
Z.ExactStop,Z.NearStop=exact,near
W.Show("find")
W.search:SetText("UC",true)
local frames,packets=#M.frames,#M.sent
function Z.Score(...) nScore=nScore+1 return score(...) end
function table.sort(list,fn)
    maxSort=math.max(maxSort,#list)
    return sort(list,fn)
end
start=os.clock()
for i=1,200 do
    ad(i+10,"Stormwind",7000+i)
    W.Draw()
    assert(W.rows[5].d and W.rows[5].d.dest=="Undercity")
end
local refresh=(os.clock()-start)*1000
assert(#M.frames==frames and #M.sent==packets)
assert(maxSort==5 and nScore<=4000,"filtered refresh rescored or sorted unrelated rides")
Z.Score,table.sort=score,sort

-- The broad browser order is the reference. Search should narrow it, even
-- after a fresh listing arrives in the middle of a partial or localized name.
local function verify(query)
    W.search:SetText(query,true)
    local target=W.scanPlace
    local full=Z.List("",W.saved,W.ready,true)
    local expected={}
    local lower=Z.Trim(query):lower()
    for _,d in ipairs(full) do
        if d.dest==target or d.search:find(lower,1,true) then expected[#expected+1]=d end
    end
    local function check()
        for i,b in ipairs(W.rows) do assert(b.d==expected[i],query.." row "..i) end
    end
    check()
    Z.Changed()
    W.Draw()
    check()
end
local cold=ad(1,"Undercity",1)
cold.checkAt=GetTime()
M.now=M.now+9
ad(6,"Undercity",42,660,"B")
ad(7,"Undercity",8000,660,"F","busy")
ad(8,"Everlook",256)
ad(9,"Zul'Farrak",7000)
for i=1,15 do Z.char.stars["driver "..i]=i%2==0 end
for i=1,6 do
    Z.db.sort=i
    Z.db.popular=i%2==0
    W.saved=i==3
    W.ready=i==4
    for _,q in ipairs({"uc","fo","foss","FOSSOYEUSE","U","driver 1","#0A","#0a","map:1458","  UC  ",""}) do
        verify(q)
    end
end
W.saved,W.ready=false,false
-- A move, a closed listing and a TTL crossing must all drop the old stop.
local d=ad(10,"Booty Bay",5)
assert(Z.Match("Booty Bay")==d)
d=ad(10,"Gadgetzan",500)
assert(not Z.Match("Booty Bay") and not next(Z.KeysAtStop("Booty Bay")))
assert(Z.Match("Gadgetzan")==d)
withdraw(d)
assert(not Z.Match("Gadgetzan") and not next(Z.KeysAtStop("Gadgetzan")))
d=ad(10,"Booty Bay",50,1)
M.now=M.now+1
assert(not Z.Match("Booty Bay"))
Z.Expire(GetTime())
assert(not next(Z.KeysAtStop("Booty Bay")))

-- Both nearby drop-offs and unconfirmed doors show in the comparison
-- totals, never in the booking choices. An unrelated door stays separate.
ad(11,"Dire Maul",10)
ad(12,"Feralas",20)
ad(13,"Dire Maul East",0)
local door=ad(14,"DM East entrance",12500)
ad(15,"DM West entrance",0)
ad(16,"Feralas",40,660,"B")
local r=Z.RideChoices("Dire Maul East")
assert(r.open==1 and r.cheapest==door and r.area==3)
W.SelectSpot("Dire Maul East",false,false)
assert(W.match.d==door and W.rows[1].d==door and W.rows[4].d and not W.rows[5].d)
W.search:SetText("dire maul e",true)
assert(W.places[2]:IsVisible() and W.rows[1].d==door,"restore cards after leaving an exact door focus")
withdraw(door)
assert(Z.Compare("Dire Maul East").area==3 and not Z.Match("dme"))

-- Fresh quote checks must run even through an unchanged destination index.
ad(21,"Darnassus",5000)
local cheap=ad(22,"Darnassus",1500)
assert(Z.Match("Darnassus")==cheap)
Z.char.fareLimit=1000
assert(not Z.Match("Darnassus"))
Z.char.fareLimit=nil
cheap.checkAt=GetTime()
M.now=M.now+8
assert(Z.Match("Darnassus").price==5000)
cheap.directAt=GetTime()
assert(Z.Match("Darnassus")==cheap)
M.money=1499
assert(not Z.Match("Darnassus") and #M.chat==0 and #M.invites==0)
print(("Passed search, 512 listings, 200 changed ads. Picks %.2f ms, filtered board %.2f ms, largest sort %d, unrelated area checks %d."):format(elapsed,refresh,maxSort,nNear))
