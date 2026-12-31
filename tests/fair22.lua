-- Pricing and identity on both live paths. Optional extension fields
-- must have no impact on eligibility, quotes, order or local market data.
local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui
local function ad(addr,fare,order,a,b,prefix,score,queue)
    local f={"Undercity",1458,510,552,fare,"","open",3,2,"A","2.2.0"}
    f[21],f[22],f[30]=23,120,5
    f[13],f[25],f[26],f[29],f[32],f[34],f[40]=queue or 0,a,order,"F","F7001",b,score or "Z1"
    M.event("CHAT_MSG_ADDON",prefix or "WUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",addr)
    return Z.rows[Z.Key(addr)]
end
local one=ad("Cedar Wind",5000,1,1,0)
local two=ad("Cloud Sun",100000,1,0,1,"ZUBER")
local three=ad("Star Light",7500,1,0,0)
assert(Z.db.lowestMatch and Z.Match("uc")==one)
assert(#Z.List("")==3 and Z.Market("uc").count==3 and Z.Market("uc").median==7500)
local key=Z.Match("uc").key
for mode=1,#Z.sortNames do
    Z.db.sort=mode
    local before=Z.List("")
    for i,d in ipairs(before) do ad(d.addr,d.price,mode+1,1,1) end
    local after=Z.List("")
    for i,d in ipairs(before) do assert(d.key==after[i].key) end
    assert(Z.Match("uc").key==key)
end
two=ad("Cloud Sun",25,12,0,1,"ZUBER","Z1:486:25",16)
assert(Z.Match("uc")==two and Z.Market("uc").low==25)
assert(ad("Cloud Sun",90000,11,0,0)==two,"an older offer must not reverse a new price")
W.Show("settings")
W.options.choice:Click()
assert(not Z.db.lowestMatch and Z.Match("uc").key==key,"balanced mode remains optional")
W.options.choice:Click()
local free=ad("Star Light",0,12,1,1,"WUBER","Z1",22)
assert(Z.Match("uc")==free and Z.Market("uc").low==0)
assert(Z.RequestLine(free)=="[Zuber] Hello! May I have a summon to Undercity, please?")
assert(not Z.QuoteValid(three),"previous paid quote invalidated")
assert(Z.ArrivalScore(two)=="Shared 4.9/5 (25)")
Z.char.people.driver[two.key]={sum=1,count=1}
ad("Cloud Sun",25,13,1,0,"ZUBER","Z1:495:26")
assert(Z.ArrivalScore(two)=="Shared 5.0/5 (26)","latest aggregate, distinct from personal history")
assert(free.landings==120 and not free.reported and Z.ArrivalScore(free)=="No shared rating")
Z.char.people.driver[free.key]={sum=9,count=2}
local label,stars=Z.ArrivalScore(free)
assert(label=="From you 4.5/5 (2)" and stars==4.5 and not free.reported)
assert(not Z.QuoteValid(one) or Z.rows[key].price==5000)
print("Passed neutral sorting, free fares, immediate price cuts and current driver rating.")
