local M=dofile("tests/Client.lua")
local Z=M.load()
ZuberCharacter={pinnedStops={"Custom Name",false,"Ironforge","Ironforge"},recentStops=12}
M.login()
M.advance(15)
local W=Z.ui
assert(#Z.char.pinnedStops==1 and Z.char.pinnedStops[1]=="Ironforge" and #Z.char.recentStops==0)
W.Show("find")
assert(not W.stops and W.places[1].dest=="Ironforge" and W.places[1].detail:GetText()=="Check for drivers")
assert(not W.rows[1].d and not next(Z.rows))
W.scan:Click()
local p=W.stops
assert(W.view=="stops" and p.cards[1].place=="Ironforge" and p.cards[1].pin:IsVisible())
local sent=#M.sent
p.tabs[3]:Click()
p.next:Click()
assert(p.page:GetText():find("2 /"))
p.prev:Click()
p.search:SetText("BRD",true)
assert(p.cards[1].place=="Blackrock Depths" and p.cards[1].status:GetText()=="Check for drivers")
local function ad(name,place,price)
    local fields={place,1428,510,521,price,"","open",3,6,"A","2.4.0"}
    fields[29],fields[32],fields[40]="F","F7001","Z1"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(fields,1,40)),"WHISPER",name)
end
ad("Silver Wind","Blackrock Depths",5000)
W.Draw()
assert(p.cards[1].status:GetText()=="Area rides only")
ad("Red Moon","BRD entrance",10000)
W.Draw()
assert(p.cards[1].status:GetText()=="1 open   /   from 1g")
p.cards[1].pin:Click()
assert(Z.char.pinnedStops[1]=="Blackrock Depths")
local pin=p.cards[1].pin
pin:GetScript("OnMouseDown")(pin)
p.search:SetText("UC",true)
pin:Click()
assert(#Z.char.pinnedStops==2,"reordered star pinned the wrong stop")
local card=p.cards[1]
card:GetScript("OnMouseDown")(card)
p.search:SetText("Stormwind",true)
card:Click()
assert(W.view=="stops" and not Z.net.scan and not Z.ride)
p.search:SetText("unmapped custom spot")
assert(p.empty:IsVisible() and not p.cards[1]:IsVisible())
p.back:Click()
assert(W.view=="find" and W.places[1].dest=="Blackrock Depths" and #M.sent==sent)
assert(W.places[1].detail:GetText():find("from 1g"),"an area-only fare undercut the exact stop")
SlashCmdList.ZUBER("stops UC")
p.search:GetScript("OnEnterPressed")(p.search)
assert(W.view=="find" and W.spot=="Undercity" and Z.net.scan and not Z.ride)
Z.StopScan()
assert(not Z.PinStop("Custom Name"))
for _,name in ipairs(Z.Places) do
    if #Z.char.pinnedStops==12 then break end
    if name~="Blackrock Depths" and name~="Ironforge" then assert(Z.PinStop(name)) end
end
assert(not Z.PinStop("Zul'Farrak") and #Z.char.pinnedStops==12)
Z.RememberStop({d={dest="Booty Bay"}})
assert(#Z.char.recentStops==0)
for i=1,12 do Z.RememberStop({receipt={},d={dest=Z.Places[i]}}) end
Z.RememberStop({receipt={},d={dest=Z.Places[11]}})
assert(#Z.char.recentStops==8 and Z.char.recentStops[1]==Z.Places[11])
W.OpenStops()
local frames=#M.frames
for i=1,25 do
    p.tabs[6]:Click()
    W.StopsPage(1)
    W.StopsPage(-1)
    p.search:SetText("UC")
    p.search:SetText("")
end
assert(#M.frames==frames and #M.chat==0 and #M.invites==0)
W.OpenStops("mou")
local top=assert(p.cards[1].place)
assert(top==Z.ScanPlace("mou"))
p.next:Click()
assert(p.cards[1].place~=top)
p.search:GetScript("OnEnterPressed")(p.search)
assert(W.spot==top and not Z.ride,"Enter must select the exact result on every page")
Z.StopScan()
ad("Golden Flame","Undercity",12000)
local row=Z.rows["golden flame"]
row.seen,row.directAt=GetTime()-125,GetTime()
W.OpenStops("UC")
assert(p.cards[1].status:GetText():find("1 open"),"a recent direct reply counts until expiry")
row.directAt=nil
W.Draw()
assert(p.cards[1].status:GetText()=="Recheck listings")
print("Passed offline stops, pins, exact entrance fares, search, keyboard, paging and row reuse.")
