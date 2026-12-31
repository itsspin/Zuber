-- Driver Studio links and display-only crew roster lookups.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui
local reads,queries=0,0
local unitKey,groupUnit=Z.UnitKey,Z.GroupUnit
function Z.UnitKey(unit)
    if unit:match("^raid%d+$") or unit:match("^party%d+$") then reads=reads+1 end
    return unitKey(unit)
end
function Z.GroupUnit(key)
    queries=queries+1
    return groupUnit(key)
end
local function click(b)
    assert(b:IsVisible() and b:IsEnabled(),"inactive crew control")
    b:Click()
end
local function draw(expected)
    reads,queries=0,0
    W.DrawClickers()
    assert(queries==0 and reads==expected,("expected %d unit reads, saw %d and %d queries"):format(expected,reads,queries))
end
local function name(role,i)
    return role.." "..string.char(65+math.floor((i-1)/26),97+(i-1)%26)
end
local function message(who,fields)
    Z.ClickerMessage(fields,who,Z.Key(who),fields[1]=="O" and "WHISPER" or "CHANNEL",nil,true)
end
local raid={}
for i=1,39 do raid[i]=name("Member",i) end
M.group,M.raid=raid,true
W.OpenDriverCrew(false)
local p=W.clickers
local f=p.rows[1]
draw(0)
assert(p.empty:IsVisible() and p.rate:IsVisible() and not p.post:IsEnabled())
M.class="MAGE"
W.OpenDriverCrew(false)
assert(not p.rate:IsVisible() and p.post.label:GetText()=="I can click")
M.class,M.group,M.raid="WARLOCK",{},false
W.OpenDriverCrew(false)
click(p.post)
-- Maximum board before a roster update closes recruitment. Direct
-- replies precede nearby volunteers, with each sender visible once.
for i=1,32 do
    message(name("Offer",i),{"O","A"})
    message(name("Helper",i),{"V","Stormwind","1453","A"})
end
draw(0)
assert(p.label:GetText()=="Available clickers  (64)" and f.entry.name=="Offer Aa")
click(p.next)
assert(p.pages:GetText()=="2  /  16")
click(p.volunteer)
W.OpenDriverCrew(false)
assert(p.rate:IsVisible() and p.pages:GetText()=="1  /  16" and p.post.label:GetText()=="Stop listing")

raid[1],raid[39]=name("Offer",1),name("Helper",32)
M.group,M.raid=raid,true
draw(40)
assert(p.label:GetText()=="Available clickers  (62)" and f.entry.name=="Offer Ab")
local frames,sent=#M.frames,#M.sent
reads,queries=0,0
local start=os.clock()
for i=1,100 do W.DrawClickers() end
local elapsed=(os.clock()-start)*1000
assert(reads==4000 and queries==0 and #M.frames==frames and #M.sent==sent and #M.invites==0)
W.OpenDriverCrew(true)
draw(0)
assert(p.title:GetText()=="Crew pay" and p.totals:IsVisible())
click(p.pay)
assert(p.rate:IsVisible() and f.entry.name=="Offer Ab")
for i=1,32 do
    Z.char.blocks[Z.Key(name("Offer",i))]={}
    Z.char.blocks[Z.Key(name("Helper",i))]={}
end
draw(0)
assert(p.empty:IsVisible())
Z.char.blocks={}

-- Joining between paint and click must prevent the old invite action.
M.group,M.raid={},false
draw(0)
M.group={f.entry.name}
click(f.go)
assert(queries>0 and #M.invites==0)
draw(1)
assert(f.entry.name=="Offer Ab")
M.group[1]="Offer Ab"
draw(1)
assert(f.entry.name=="Offer Aa","same-size roster change was missed")
M.group={}
click(p.post)
M.advance(62)
click(p.volunteer)
click(p.post)
click(p.recruit)
W.OpenDriverCrew(false)
assert(not p.rate:IsVisible() and p.post.label:GetText()=="Stop listing")

-- A solicited invitation may follow a party join. It shares the same
-- snapshot as public listings, but acceptance rechecks live membership.
for i=1,32 do
    message(name("Driver",i),{"A","Stormwind","1453","2","A","30"})
end
draw(0)
local captain=f.entry.name
click(f.go)
Z.ClickerInvite("TO~1~Recruiting",captain,Z.Key(captain))
raid[39]=captain
M.group,M.raid=raid,true
draw(40)
assert(f.go.label:GetText()=="Accept" and p.label:GetText()=="Warlocks recruiting  (32)")
raid[39]="Someone Else"
sent=#M.sent
click(f.go)
assert(queries>0 and #M.sent==sent and not f.decline:IsVisible())
raid[39]=captain
draw(40)
click(f.go)
W.OpenDriverCrew(false)
assert(f.go.label:GetText()=="Leave crew" and not p.post:IsVisible() and #M.invites==0)
print(("Crew roster passed. 100 draws of 64 notices in a 40-player raid took %.2f ms."):format(elapsed))
