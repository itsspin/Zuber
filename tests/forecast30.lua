-- Two neighboring UTC windows, a crowded stop and a shift at midnight.
local M=dofile("tests/Client.lua")
local day,span=86400,7200
local slot=GetServerTime()-GetServerTime()%day+22*3600
M.serverStart=slot
ZuberDB={setupDone=true,reducedMotion=true}
local book={}
local function record(age,dest,later,scope)
    book[#book+1]={at=slot-age*day+(later and span or 0),dest=dest,scope=scope or "FA"}
end
for i=14,1,-1 do
    if i<=3 then record(i,"Darnassus") end
    if i==7 or i==14 or i<=2 then
        record(i,"Undercity",true)
        record(i,"Undercity",true)
    end
    if i<=4 then record(i,"Orgrimmar",true) end
    if i>=11 then record(i,"Ironforge",true) end
    if i<=2 then record(i,"Stormwind",true) end
    record(i,"Thunder Bluff",true,"BA")
    record(i,"Darnassus",true,"FH")
end
ZuberCharacter={callWindows=book}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local function call(dest,key)
    assert(Z.ReceiveCall("CALL~1~A~F~"..dest,"",key))
end
local function ad(dest,name,price)
    local f={dest,"1420","610","630",tostring(price or 5000),"","open","3","5","A",Z.VERSION}
    f[13],f[29],f[40]="0","F","Z1"
    assert(Z.Advert("D",f,name,Z.Key(name),660))
end
for i=1,5 do call("Orgrimmar","o"..i) end
for i=1,3 do call("Undercity","u"..i) end
ad("Orgrimmar","River Vale")
ad("Orgrimmar","Hollow Reed")
ad("Orgrimmar","Lunar Sun")
ad("Undercity","Night Hero")
local now,at=Z.Outlook()
assert(at==slot and #now==3 and now[1].dest=="Undercity" and now[1].calls==3 and now[1].open==1)
assert(now[2].calls==5 and now[2].open==3 and now[3].days==3)
local later,up=Z.Outlook(true)
assert(up==slot+span and #later==3 and later[1].dest=="Undercity" and later[1].weekly)
assert(later[1].days==4 and later[1].recent==3 and later[1].history[7] and later[1].history[14])
assert(later[2].dest=="Orgrimmar" and not later[2].weekly and later[3].dest=="Ironforge")
for _,r in ipairs(later) do assert(r.calls==0 and r.days==4) end
call("Stormwind","s1")
assert(Z.Outlook()[1].dest=="Stormwind" and Z.Outlook(true)==later)
now=Z.Outlook()
-- A change to a fare cannot alter coverage. Neither window should
-- rebuild its rows until a relevant call or open driver count changes.
for i=1,100 do
    ad("Undercity","Night Hero",5000+i)
    assert(Z.Outlook()==now and Z.Outlook(true)==later)
end
ad("Stormwind","Light Dawn")
assert(Z.Outlook()~=now and Z.Outlook(true)==later)
W.OpenStudio("demand")
local p=W.studio
local f=p.demand
assert(f.now.active and f.slot:GetText()=="22:00 - 00:00 UTC")
local function press(b) b:GetScript("OnMouseDown")(b,"LeftButton") end
local first=f.cards[1]
press(first.pin)
f.next:Click()
first.pin:Click()
assert(not Z.TrackedSpot() and f.next.active and f.slot:GetText()=="00:00 - 02:00 UTC")
assert(first.label:GetText()=="WEEKLY" and first.info:GetText():find("days"))
first.pin:Click()
assert(Z.TrackedSpot()=="Undercity" and first.pin.active and not Z.OpportunityEnabled())
assert(Z.SetOpportunity(true))
f.cards[2].pin:Click()
assert(Z.TrackedSpot()=="Undercity" and Z.OpportunityEnabled())
assert(first.pin.label:GetText()=="Alerts")
f.cards[2].pin:Click()
assert(Z.TrackedSpot()=="Undercity" and Z.OpportunityEnabled())
first.pin:Click()
assert(W.view=="market" and W.market.alert:IsVisible())
assert(Z.SetOpportunity(false))
W.OpenStudio("demand")
first.pin:Click()
assert(not Z.TrackedSpot() and not first.pin.active)
first.chart:Click()
assert(W.market.trendDest=="Undercity" and not W.StudioShown())
W.market.trend.back:Click()
assert(W.StudioShown() and f.next.active)
local sent,widgets=#M.sent,#M.frames
for i=1,100 do f.now:Click() f.next:Click() end
assert(#M.frames==widgets and #M.sent==sent and #M.chat==0 and #M.invites==0)
assert(not Z.drive.active and not Z.TrackedSpot() and not Z.ride)
-- Stale input before the next Studio repaint must never pin a new row.
f.now:Click()
press(first.pin)
call("Darnassus","d1")
first.pin:Click()
assert(not Z.TrackedSpot() and first.pin.dest=="Darnassus")
press(first.pin)
Z.char.world=3
first.pin:Click()
assert(not Z.TrackedSpot() and f.empty:IsVisible())
f.next:Click()
assert(first.pin.dest=="Thunder Bluff" and first.history.days==14)
Z.char.world=1
M.advance(302)
assert(first.pin.dest=="Undercity" and not next(Z.Calls()))
press(first.pin)
M.serverStart=slot+span
first.pin:Click()
assert(not Z.TrackedSpot() and f.empty:IsVisible())
f.now:Click()
assert(first.pin.dest=="Undercity" and first.history.days==4)
assert(first.label:GetText()=="WEEKLY" and not Z.TrackedSpot() and not Z.drive.active)
print("Passed UTC forecasts, competition, 100 fare-only updates, tracking, alert protection, chart return and rollover.")
