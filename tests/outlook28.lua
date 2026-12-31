local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local hour=GetServerTime()-GetServerTime()%7200
local old={}
local function remember(days,place,market,offset)
    old[#old+1]={at=hour-86400*days+(offset or 0),dest=place,scope=market or "FA",name="not saved"}
end
remember(18,"Stormwind")
for i=14,1,-1 do
    remember(i,"Undercity","FA",-7200)
    if i%5==0 or i==14 then remember(i,"Darnassus") end
    remember(i,"Darnassus","FH")
    remember(i,"Darnassus","BA")
    remember(i,"Unknown name")
    if i<=2 then
        remember(i,"Stormwind")
        remember(i,"Stormwind")
    end
end
remember(-1,"Stormwind")
old[#old+1]=false
ZuberCharacter={callWindows=old}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local rows,slot=Z.Outlook()
assert(slot==hour and #rows==1 and rows[1].dest=="Darnassus" and rows[1].days==3)
assert(rows[1].calls==0 and not next(Z.Calls()) and not Z.TrackedSpot())
local size=#Z.char.callWindows
assert(size==46)
for _,e in ipairs(Z.char.callWindows) do
    for k in pairs(e) do assert(k=="at" or k=="dest" or k=="scope") end
end
local function receive(dest,key)
    return Z.ReceiveCall("CALL~1~A~F~"..dest,key,key)
end
Z.char.blocks["red sky"]={}
assert(not receive("Stormwind","red sky"))
assert(not receive("Stormwind",Z.me))
assert(not receive("Stormwind ","oak wind"))
assert(receive("Undercity","oak wind"))
assert(not receive("Orgrimmar","oak wind"))
assert(receive("Undercity","rose reed"))
assert(receive("Blackrock Depths","cloud sun"))
assert(#Z.char.callWindows==size+2)
local function ad(name,place)
    local f={place,"1420","610","630","5000","","open","3","5","A",Z.VERSION}
    f[13],f[29],f[40]="0","F","Z1"
    assert(Z.Advert("D",f,name,Z.Key(name),660))
end
ad("Violet Reed","Undercity")
ad("Blossom Dawn","Blackrock Depths")
rows=Z.Outlook()
assert(rows==Z.Outlook() and #rows==3)
assert(rows[1].dest=="Blackrock Depths" and rows[1].open==0 and rows[1].calls==1)
assert(rows[2].open==1 and rows[2].days==0 and rows[2].calls==2)
assert(rows[3].calls==0 and rows[3].days==3)
W.OpenStudio("demand")
local f=W.studio.demand
local chart=f.cards[1].chart
chart:GetScript("OnMouseDown")(chart)
Z.DropCall("cloud sun")
M.advance(4)
chart:Click()
assert(f:IsVisible() and chart.dest=="Undercity")
chart:Click()
assert(W.market.trendDest=="Undercity" and not f:IsVisible())
W.market.trend.back:Click()
assert(f:IsVisible() and not Z.IsOpen())
M.advance(301)
assert(#Z.Outlook()==1 and not next(Z.Calls()))
Z.char.world=3
assert(Z.MarketWorld()=="B" and Z.Outlook()[1].days==14)
Z.char.world=1
Z.myFaction="H"
assert(Z.Outlook()[1].days==14)
Z.myFaction="A"
assert(Z.Outlook()[1].days==3)
local n=#Z.char.callWindows
M.class="MAGE"
assert(receive("Ironforge","green sky"))
assert(#Z.char.callWindows==n)
M.class="WARLOCK"
W.HideStudio()
M.serverStart=M.serverStart+86400
assert(#Z.Outlook()==1 and Z.Outlook()[1].dest=="Ironforge" and Z.Outlook()[1].calls==1)
M.advance(300)
assert(#Z.Outlook()==0)
-- Fill two weeks with known stops to exercise the bounded history.
for i=1,16 do
    M.serverStart=M.serverStart+7200
    for _,name in ipairs(Z.Places) do Z.NoteDemand(name,"FA") end
end
assert(#Z.char.callWindows==512 and not Z.ride and not Z.drive.active and #M.invites==0)
M.serverStart=M.serverStart+15*86400
Z.TrimOutlook()
assert(#Z.char.callWindows==0 and #Z.Outlook()==0)
print("Passed Outlook, history validation, same-hour windows, exact doors, scope, stale clicks and retention.")
