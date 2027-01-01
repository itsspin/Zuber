local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local Z=M.load()
local W,D=Z.ui,Z.drive
local function slash(s) SlashCmdList.ZUBER(s) end
local function press(b) b:GetScript("OnMouseDown")(b,"LeftButton") end
local function rider(c)
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("R","Omega"..c,D.dest,D.price,1,5,Z.VERSION,nil,nil,nil,"Z1","Q1"),"WHISPER","Ash "..c)
end
local traded,attempts=nil,0
function TargetUnit() error("unexpected targeting") end
function CastSpellByID() error("unexpected casting") end
function InitiateTrade(unit) traded=Z.UnitKey(unit) attempts=attempts+1 end
function GetPlayerTradeMoney() return 0 end
function GetTargetTradeMoney() return 15000 end
C_Item={GetItemCount=function() return 17 end}
M.login()
M.advance(15)
assert(not W.studio)
local before=#M.sent
slash("studio")
local p=assert(W.studio)
local q=p.queue
assert(p:IsVisible() and not W.window and q:IsVisible() and not D.active and not W.tracker)
p.tabs.earnings:Click()
assert(p.earnings.net:GetText()=="Start a shift in Drive" and not p.earnings.next:IsEnabled())
p.tabs.demand:Click()
assert(p.demand.empty:IsVisible())
p.tabs.queue:Click()
assert(#M.sent==before and #M.chat==0 and #M.invites==0)
slash("")
assert(not W.StudioShown())
slash("express")
slash("studio")
assert(W.StudioShown() and not W.ExpressShown())
slash("setup")
assert(W.guide:IsVisible() and not W.StudioShown())
slash("studio")
assert(not W.guide:IsVisible())
slash("express")
assert(not W.StudioShown() and W.ExpressShown())
slash("setup")
assert(not W.ExpressShown() and W.guide:IsVisible())
slash("studio")
q.extra:Click()
assert(W.view=="clickers" and W.clickers.recruit:IsVisible() and not W.StudioShown())
slash("drive")
W.shift.studio:Click()
assert(not Z.IsOpen())
q.step:Click()
assert(W.view=="drive" and not D.active)
M.class="MAGE"
slash("studio")
assert(not W.StudioShown() and not W.shift.studio:IsVisible())
M.class="WARLOCK"
M.group,M.raid={"Oak Leaf","Vale Ash"},true
Z.char.autoInvite=false
assert(Z.StartDrive("Stormwind",12500))
rider("A")
rider("B")
local a,b=unpack(D.queue)
slash("studio")
assert(q.row==a and q.action=="accept" and p.tabs.queue.label:GetText():find("2"))
local draft
ChatFrame_OpenChat=function(line) draft=line end
assert(Z.SaveWhisper("rider","Hi {name}! {stop} is {fare}."))
q.chat:Click()
assert(draft=="/w Ash-A [Zuber] Hi Ash! Stormwind is 1g 25s." and #M.chat==0)
slash("drive")
draft=nil
assert(W.service.rows[1].row==a)
W.service.rows[1].chat:Click()
assert(draft=="/w Ash-A [Zuber] Hi Ash! Stormwind is 1g 25s." and #M.chat==0)
slash("studio")
draft=nil
press(q.chat)
-- Change after press, then refresh before release. Neither rider is accepted.
press(q.step)
a.state="portal"
W.StudioTick(GetTime())
assert(q.row==b)
q.chat:Click()
assert(not draft and #M.chat==0)
q.step:Click()
assert(b.state=="pending" and p.note:GetText():find("changed"))
-- A state update can arrive before the mouse even goes down on an old button.
b.state="accepted"
press(q.step)
q.step:Click()
assert(#M.invites==0 and q.action=="invite")
b.state="pending"
b.reported,b.samples=2.1,5
W.StudioTick(GetTime())
assert(q.action=="review")
q.step:Click()
assert(Z.IsOpen() and W.service.rows[2].step.label:GetText()=="Accept anyway" and b.state=="pending")
local remove=W.service.rows[2].remove
b.state="arrived"
press(remove)
remove:Click()
assert(not traded and b.live and b.state=="arrived")
b.state,b.reported,b.samples="pending",4.9,24
M.advance(3)
slash("studio")
assert(q.action=="accept")
q.step:Click()
assert(b.state=="accepted" and q.action=="invite")
q.step:Click()
assert(#M.invites==0)
M.advance(.5)
q.step:Click()
assert(#M.invites==1 and M.invites[1]==b.name and b.state=="invited")
M.group[3]=b.name
-- A late group name without another group event should recover in seconds.
M.advance(3)
assert(q.row==b and q.action=="review")
q.wind:Click()
assert(D.winding)
q.wind:Click()
assert(not D.winding)
b.state,b.since="arrived",GetTime()
W.StudioTick(GetTime())
assert(q.action=="trade")
q.step:Click()
q.step:Click()
assert(traded==b.key and b.live and attempts==1)
M.npc=b.name
M.event("TRADE_SHOW")
assert(not W.StudioShown() and Z.trade.row==b)
M.event("TRADE_MONEY_CHANGED")
M.event("TRADE_CLOSED")
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
assert(not b.live and D.shift.total==15000)
M.advance(3)
slash("ledger")
assert(p.earnings:IsVisible() and p.earnings.tips:GetText()=="25s" and p.earnings.net:GetText()=="1g 50s")
p.earnings.split:Click()
assert(W.view=="hq" and W.hq.ledger:IsVisible())
W.hq.ledger:Click()
p.earnings.crew:Click()
assert(W.view=="clickers" and W.clickers.totals:IsVisible())
slash("studio")
p.close:Click()
M.advance(4)
assert(W.tracker:IsVisible() and D.active)
IsShiftKeyDown=function() return true end
W.tracker:Click()
assert(W.StudioShown() and not W.tracker:IsVisible())
IsShiftKeyDown=function() return false end
-- Changing the queue invalidates the previous confirmation to stop.
slash("drive")
W.service.stop:Click()
assert(D.active)
for i=3,8 do rider(string.char(64+i)) end
W.service.stop:Click()
assert(D.active and #D.queue==7)
for i,row in ipairs(D.queue) do
    if i>1 then row.since=GetTime()-32 end
end
slash("studio")
assert(q.row==D.queue[2] and q.action=="accept")
q.step:Click()
q.step:Click()
assert(D.queue[2].state=="accepted" and D.queue[3].state=="pending")
M.advance(.5)
for i,row in ipairs(D.queue) do row.state=i==7 and "pending" or "portal" end
slash("studio")
assert(q.row==D.queue[7])
q.all:Click()
assert(W.service.rows[2].row==D.queue[7])
slash("studio")
q.wind:Click()
Z.StopDrive()
M.advance(2)
assert(p.earnings:IsVisible() and not D.active)
table.insert(Z.Shifts(),{dest="Darnassus",at=GetServerTime()-3000,total=30000,tips=2500,count=2,returns=0,seconds=100})
slash("ledger")
p.earnings.next:Click()
assert(p.earnings.net:GetText()=="3g" and p.earnings.accrued:GetText()=="Unknown")
p.earnings.split:Click()
assert(W.hq.place:GetText()=="Darnassus")
W.hq.ledger:Click()
assert(p.earnings.dest:GetText()=="Darnassus")
p.earnings.prev:Click()
assert(p.earnings.accrued:GetText()=="0c")
Z.char.studioX,Z.char.expressX=150,-210
slash("reset")
assert(not Z.char.studioX and not Z.char.expressX and not W.StudioShown())
print("Passed Studio navigation, click revalidation, trade, queue pages, wind-down, crew and historical ledger.")
