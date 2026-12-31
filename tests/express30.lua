-- Exercise the immediate network callback and the shared clock together.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,reducedMotion=true}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local function ad(i,price)
    local f={"Undercity",1458,412,518,price,"","open",3,5,"A",Z.VERSION}
    f[29],f[32],f[40]="F","F7001","Z1:487:43"
    local name="Moon "..string.char(64+i)
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
    return assert(Z.rows[Z.Key(name)])
end
ad(1,8000)
W.OpenExpress()
M.advance(10)
local p=W.express
local home=p.home
local offers,picks=0,0
local guide,choices=Z.GuideOffers,Z.RideChoices
Z.GuideOffers=function(...) offers=offers+1 return guide(...) end
Z.RideChoices=function(...) picks=picks+1 return choices(...) end
for i=1,5 do
    ad(i,2000-i)
    M.advance(1)
    assert(home.cards[1].cost:GetText()==Z.Cost(2000-i))
end
assert(offers==5,"a fast update was repeated by the regular clock")
for i=6,12 do ad(i,500+i) end
M.advance(.14)
assert(offers==6 and Z.dirty,"the fast paint must leave other views' updates intact")
assert(home.cards[1].cost:GetText()==Z.Cost(506))
M.money=0
M.event("PLAYER_MONEY")
M.advance(.86)
assert(offers==7 and not home.offers.Undercity,"a new balance was skipped")
M.money=200000
M.event("PLAYER_MONEY")
M.advance(1)
assert(offers==8 and home.cards[1].place=="Undercity")
home.cards[1]:Click()
assert(p.offer.photo.landscape==Z.ThemeFor("Undercity")[1])
M.advance(6)
picks=0
for i=1,5 do
    local cheapest=ad(i,500-i)
    M.advance(1)
    assert(p.offer.d==cheapest)
end
assert(picks==5,"the offer pane repeated a completed fast update")
M.advance(2)
assert(picks>5,"time-based refresh stopped")
W.HideExpress()

-- Compare all visible choices against the original full ranking, including
-- exact aliases, prefixes, pinned stops, ties, empty results and backspace.
for i=13,512 do
    local name="Driver "..i
    local f={Z.Places[(i-1)%#Z.Places+1],"1420","610","630",tostring(i+1000),"","open","3","5","A",Z.VERSION}
    f[29]="F"
    assert(Z.Advert("D",f,name,Z.Key(name),660))
end
local pins={"Ironforge","Orgrimmar","Stormwind"}
Z.char.pinnedStops=pins
W.OpenExpress()
local slots={}
for _,row in ipairs(home.results) do slots[row]=true end
local frames,packets,passes=#M.frames,#M.sent,offers
local function verify(input)
    home.input:SetText(input,true)
    local query=Z.Trim(input):lower()
    local exact=Z.ScanPlace(input)
    local expected={}
    for name,stop in pairs(Z.stopGuide) do
        local offer=home.offers[name]
        local pin
        for n,label in ipairs(pins) do if name==label then pin=n end end
        if (query~="" or pin or offer) and (exact==name or stop.search:find(query,1,true)) then
            local priority=exact==name and -2 or query~="" and name:lower():sub(1,#query)==query and -1 or pin or 14
            expected[#expected+1]={name=name,priority=priority,open=offer and offer.n or 0}
        end
    end
    table.sort(expected,function(a,b)
        if a.priority~=b.priority then return a.priority<b.priority end
        if a.open~=b.open then return a.open>b.open end
        return a.name<b.name
    end)
    for n,b in ipairs(home.cards) do
        assert(slots[home.results[n]] and b:IsVisible()==(expected[n]~=nil))
        assert(b.place==(expected[n] and expected[n].name),input.." result "..n)
        if b.place then assert(b.photo.landscape==Z.ThemeFor(b.place)[1]) end
    end
    assert(home.empty:IsVisible()==(#expected==0))
end
for _,q in ipairs({"","e","br","brd","dme","UC","iron","  FoSsOyEuSe  ","no such stop","u",""}) do verify(q) end
for _,name in ipairs(Z.Places) do verify(name) end
assert(offers==passes and #M.frames==frames and #M.sent==packets and not Z.net.scan)
W.HideExpress()
for _,row in ipairs(home.results) do assert(not row.offer) end
assert(not Z.ride and #M.chat==0)
print("Passed Express immediate updates, balance and clock refresh, plus three reusable results across 512 offers.")
