-- The real group controls must stay attached to the member seen on press.
local M=dofile("tests/Client.lua")
local stop="Blackrock Depths"
local draft
function ChatFrame_OpenChat(line) draft=line end
M.class="WARLOCK"
function UnitClass(unit)
    local c=unit=="player" and M.class or "PRIEST"
    return c,c
end
ZuberDB={setupDone=true}
local Z=M.load()
local P,W,R=Z.party,Z.ui,Z.Rally
M.login()
M.advance(15)
local function packet(i,state,age,place)
    local msg="1~"..(GetServerTime()-(age or 0)).."~"..state.."~"..(place or stop)
    M.event("CHAT_MSG_ADDON","ZUBER_P",msg,M.raid and "RAID" or "PARTY",M.group[i])
end
local function down(b)
    assert(b:IsVisible() and b:IsEnabled())
    local fn=b:GetScript("OnMouseDown")
    if fn then fn(b,"LeftButton") end
end
local function click(b)
    down(b)
    b:Click()
end
local function open(arg) SlashCmdList.ZUBER(arg or "rally brd") end
open()
assert(W.view=="party" and not W.party.rally:IsVisible() and not W.rally)
M.raid=true
for i=1,39 do M.group[i]="Member "..string.char(65+math.floor(i/26),65+i%26) end
M.event("GROUP_JOINED")
open("rally unknown door")
assert(W.view=="party" and not W.party.rally:IsEnabled())
open("party brd")
click(W.party.rally)
local p=W.rally
assert(W.view=="rally" and W.tabs.party.active and p.place:GetText()==stop and p.blank:IsVisible())
assert(#M.sent==0)
down(p.pin)
M.event("GROUP_LEFT")
M.event("GROUP_JOINED")
W.Draw()
p.pin:Click()
assert(not Z.Beacon.Get() and #M.sent==0)
click(p.pin)
assert(Z.Beacon.Get().place==stop and p.pin.label:GetText()=="Clear pin")
p.pin:Click()
assert(Z.Beacon.Get(),"double-click cleared the pin")
M.advance(.5)
click(p.third)
assert(p.role:GetText()=="WARLOCK" and not p.primary:IsEnabled())
packet(1,"C")
packet(2,"C")
for i=3,38 do packet(i,"N",i) end
packet(39,"T",0,"Upper Blackrock Spire")
W.Draw()
assert(p.pages==8 and p.rows[1].name:GetText()==M.group[38] and p.primary:IsEnabled())
click(p.next)
assert(p.index==2)
for i=1,12 do p:GetScript("OnMouseWheel")(p,-1) end
assert(p.index==8 and p.rows[1].name:GetText()==M.group[3])
click(p.tabs[1])
local count=#M.sent
down(p.rows[1].go)
packet(38,"D")
W.Draw()
p.rows[1].go:Click()
assert(#M.sent==count and not R.Board(stop).assigned,"row swapped mid click")
down(p.primary)
packet(37,"D")
p.primary:Click()
assert(#M.sent==count and not R.Board(stop).assigned,"stale next rider")
click(p.rows[3].go)
assert(R.Board(stop).assigned.name==M.group[34] and p.title:GetText()==M.group[34])
assert(p.tab=="claimed" and p.primary.label:GetText()=="Whisper rider")
M.advance(1)
click(p.primary)
assert(draft:find("/w Member%-") and draft:find("BRD entrance") and #M.chat==0)
click(p.draft)
assert(draft:find("^/raid ") and draft:find("33 waiting, 1 paired") and #M.chat==0)
draft=nil
M.combat=true
click(p.draft)
click(p.second)
assert(not draft and R.Board(stop).assigned)
M.combat=false
M.advance(1)
click(p.second)
assert(not R.Board(stop).assigned and p.tab=="waiting")
M.advance(2)
click(p.tabs[4])
click(p.rows[1].go)
assert(W.rallyPlace=="Upper Blackrock Spire" and P.Mine().place==stop)
click(p.primary)
assert(W.rallyPlace==stop)
click(p.second)
assert(not Z.IsOpen() and W.tracker:IsVisible())
W.tracker:Click()
assert(W.view=="rally" and W.rallyPlace==stop)
p.back:Click()
assert(W.view=="party" and W.party.place==stop)
W.party.clear:Click()
assert(not P.Mine())
M.advance(2)
open()
local n=#M.sent
click(p.primary)
p.primary:Click()
assert(P.Mine().state=="N" and #M.sent==n+1,"double-click checked in at the destination")
M.advance(1)
down(p.second)
M.event("GROUP_LEFT")
M.group={}
W.Draw()
assert(not p.second:IsVisible() and p.primary.action=="back")
assert(p.count:GetText()=="Solo" and p.empty:GetText()=="Rally ended")
click(p.primary)
assert(W.view=="party" and W.party.solo:IsVisible() and not P.Mine())
assert(not Z.ride and not Z.drive.active and #M.chat==0 and #M.invites==0)
-- Repeated 40-player draws, navigation and idle time keep a fixed widget pool.
M.raid=true
for i=1,39 do M.group[i]="Guest "..string.char(65+math.floor(i/26),65+i%26) end
M.event("GROUP_JOINED")
open()
for i=1,39 do packet(i,"N",i) end
W.Draw()
M.advance(.5)
local frames,packets,started=#M.frames,#M.sent,os.clock()
for i=1,150 do
    W.Draw()
    assert(p.pages==8 and p.rows[5].name:GetText()==M.group[35])
end
local time=(os.clock()-started)*1000/150
for i=1,20 do
    p.back:Click()
    W.party.rally:Click()
    p.tabs[3]:Click()
    p.tabs[1]:Click()
end
W.window:Hide()
M.advance(181)
assert(#M.frames==frames and #M.sent==packets and not W.tracker:IsVisible())
print(("Rally UI passed: 40 members, stale targets, navigation, drafts, %.2f ms per simulated redraw, 181s silent idle."):format(time))
