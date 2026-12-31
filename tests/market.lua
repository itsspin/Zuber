local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)

local checks=0
local function check(ok,why)
    assert(ok,why)
    checks=checks+1
end
local function ad(name,price,opts)
    local o=opts or {}
    local f={o.dest or "Undercity","1458","500","600",tostring(price),"",o.state or "open",
        "3",tostring(o.seats or 2),o.faction or "A","","",tostring(o.queue or 0)}
    f[17],f[26],f[29],f[34]=o.summoner,o.order,o.world or "F",o.marked and "1" or ""
    local key=Z.Key(name)
    Z.Advert("D",f,name,key,o.ttl or 660)
    return Z.rows[key],f
end
local function close(name)
    Z.Advert("X",{},name,Z.Key(name))
end
local sent=#M.sent
local m=Z.Market(" uc ")
check(m.dest=="Undercity" and m.count==0 and m.open==0 and m.busy==0 and m.queue==0,"empty snapshot")
check(not m.mean and not m.median and not m.suggested and not m.low and not m.high,"no invented prices")
check(Z.Market(nil).count==0 and not next(Z.Markets()),"empty queries cannot populate the map")
ad("Other World",5000,{world="G"})
ad("No Realm",5000,{world=""})
ad("Wrong Team",5000,{faction="H"})
ad("On Break",5000,{state="paused"})
ad("Offline Driver",5000,{state="offline"})
ad("Negative Fare",-1)
ad("Too High",100000000)
ad(M.player,5000)
ad("My Helper",5000,{summoner=M.player})
ad("Another Stop",5000,{dest="Undercity East"})
check(Z.Market("uc").count==0 and Z.Market("Undercity East").count==1,"separate stops and local eligible drivers only")

ad("Rain Cloud",5000,{dest="#01",queue=1,marked=true})
m=Z.Market("UC")
check(m.count==1 and m.mean==5000 and not m.suggested and m.queue==1,"one driver is not guidance")
ad("Two Boots",15000,{state="busy",queue=5})
m=Z.Market("Undercity")
check(m.mean==10000 and m.median==10000 and not m.suggested,"two drivers are still a thin sample")
ad("Third Door",99999999,{dest="uc",seats=0,queue=2})
m=Z.Market("#01")
check(m.count==3 and m.low==5000 and m.high==99999999 and m.mean==33340000,"full range and arithmetic mean")
check(m.suggested==15000 and m.median==15000 and m.open==1 and m.busy==2 and m.queue==8,
    "outliers do not dictate the suggestion, full and busy drivers count")
ad("Four Leaf",15099)
m=Z.Market("uc")
check(m.median==15050 and m.suggested==15000,"even sample uses exact midpoint without double rounding")
ad("Four Leaf",15100)
m=Z.Market("uc")
check(m.count==4 and m.median==15050 and m.suggested==15100,"round half up to whole silver, supersede existing ad")
ad("Fake Quote",99999999,{summoner="Rain-Cloud"})
ad("Extra Crew",99999999,{summoner="Rain Cloud"})
check(Z.Market("uc").count==4 and Z.Market("uc").low==5000,"a proxy cannot replace the summoner's own quote")
close("Rain Cloud")
check(Z.Market("uc").count==4 and Z.Market("uc").low==15000,"one quote per named summoner")
close("Extra Crew")
close("Fake Quote")
check(Z.Market("uc").count==3,"close invalidates cached results")
ad("Quiet One",9500,{dest="Orgrimmar",summoner="??"})
ad("Quiet Two",10000,{dest="Orgrimmar",summoner="??"})
check(Z.Market("org").count==2,"a placeholder is not a named summoner")
ad("Third Door",5000,{faction="H"})
check(Z.Market("uc").count==2,"replaced faction removes an old offer")
for i=1,3 do ad("Peak "..i,99999999,{dest="Stormwind"}) end
check(Z.Market("sw").suggested==99999900,"rounded guidance fits the gold field")

local all=Z.Markets()
Z.db.sort,Z.db.freshOnly=5,true
Z.char.stars["two boots"]=true
Z.Changed()
check(Z.Markets()==all and Z.Market("uc")==all.Undercity,"saved drivers, sorting and UI work do not resample")
Z.char.world=12
check(Z.MarketWorld()=="F" and Z.Market("uc").count==2,"all realms still isolates the detected economy")
Z.autoWorld=""
check(not next(Z.Markets()),"unresolved scope pools no data")
Z.char.world=8
check(Z.MarketWorld()=="G" and Z.Market("uc").count==1,"manual world remains usable")
Z.myFaction="H"
check(not next(Z.Markets()),"a faction transition cannot reuse the previous sample")
Z.myFaction,Z.autoWorld,Z.char.world="A","F",1
check(#M.sent==sent and #M.chat==0 and not Z.ride and not Z.drive.active,"passive lookup only")

local row,f=ad("Blue Ice",11000,{dest="Ironforge",order="471"})
ad("Fast Melt",21000,{dest="Ironforge",ttl=3})
check(Z.Market("if").count==2,"fresh ads available")
local before=Z.Markets()
check(Z.CheckListing(row,true),"probe succeeds")
check(before~=Z.Markets(),"the cache notices the new probe deadline")
M.advance(3)
check(Z.Market("if").count==1,"short TTL respected before expiry sweep")
M.advance(5)
check(Z.Market("if").count==0,"missed reply evicts sample at the health deadline")
M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("D",unpack(f,1,34)),"WHISPER",row.addr)
check(Z.Market("if").count==1,"a repeated direct confirmation can restore a fresh quote")
M.advance(112)
check(not next(Z.Markets()) and next(Z.rows),"strict two-minute cutoff without losing browser history")

-- Exercise a full board. Repeated reads between mutations have constant
-- cost regardless of the number of drivers, filters or destinations.
local used=0
for _ in pairs(Z.rows) do used=used+1 end
local n=512-used
for i=1,n do ad("Scale "..i,5000+i,{dest=i%2==0 and "sw" or "uc"}) end
local snapshot=Z.Markets()
check(snapshot.Undercity.count+snapshot.Stormwind.count==n,"full board sampled once per driver")
sent=#M.sent
for i=1,1000 do assert(Z.Markets()==snapshot) end
check(#M.sent==sent and #M.chat==0,"cached reads have no outbound traffic")
print(("Passed %d fair fare checks under %s including 512 listings and 1,000 cached reads."):format(checks,_VERSION))
