-- Real tracker, game trade and rating widgets with simulated WoW events.
local M=dofile("tests/Client.lua")
M.class="MAGE"
ZuberDB={setupDone=true}
local Z=M.load()
local W=Z.ui
local target,attempts,draft=nil,0
function InitiateTrade(unit) target=Z.UnitKey(unit) attempts=attempts+1 end
function ChatFrame_OpenChat(s) draft=s end
function GetPlayerTradeMoney() return 9000 end
function GetTargetTradeMoney() return 0 end
local function press(b) b:GetScript("OnMouseDown")(b,"LeftButton") end
local function track() SlashCmdList.ZUBER("track") end
M.login()
M.advance(15)
track()
local b=W.tracker
assert(not b.card and not b:IsVisible() and W.view=="find")
local name="Hazel Shade"
local function tell(body) M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",name) end
local f={"Undercity",1458,511,610,9500,"","open",3,4,"A",Z.VERSION}
f[29],f[32],f[40]="F","F7001","Z1:487:43"
tell(Z.Encode("D",unpack(f,1,40)))
assert(Z.Request(Z.rows[Z.Key(name)]))
local r=Z.ride
W.Show("trip")
assert(W.trip.track:IsVisible() and not b.card)
W.trip.track:Click()
local c=assert(b.card)
assert(not Z.IsOpen() and b.full and c:IsVisible())
assert(c.driver:GetText()==name and c.fare:GetText()=="95s" and c.rating:GetText():find("Shared 4.9/5",1,true))
assert(c.go.label:GetText()=="Ride details")
tell(Z.Encode("S",r.id,"invited"))
M.group={name}
M.event("GROUP_ROSTER_UPDATE")
M.advance(1)
tell(Z.Encode("J",r.id,1,2,2,"ready",50,85))
M.advance(1)
assert(c.next:GetText()=="About 50s to 1m 25s")
local sent,frames=#M.sent,#M.frames
local top=b:GetTop()
for i=1,60 do
    b.toggle:Click()
    assert(not b.full and b:GetTop()==top and b:GetHeight()==76)
    M.shift=true
    b:Click()
    M.shift=false
    assert(b.full and b:GetTop()==top and b:GetHeight()==265)
end
assert(#M.sent==sent and #M.frames==frames and #M.chat==0)
-- A persisted header close to the bottom must not push trade controls off screen.
Z.char.trackerX,Z.char.trackerY=.95,.02
M.event("DISPLAY_SIZE_CHANGED")
assert(c.go:GetBottom()>=4 and b:GetRight()<=UIParent:GetWidth())
b.toggle:Click()
assert(b:GetHeight()==76 and b:GetBottom()>=3)
b.toggle:Click()
b:GetScript("OnDragStart")(b)
b:ClearAllPoints()
b:SetPoint("TOP",UIParent,"TOP",0,-160)
b:GetScript("OnDragStop")(b)
M.advance(1)
assert(math.abs(b:GetTop()-(UIParent:GetHeight()-160))<.01)
-- A whisper from an expired status should never carry a stale draft.
M.advance(24)
assert(c.chat.label:GetText()=="Check in" and c.next:GetText()=="Queue update overdue")
press(c.chat)
tell(Z.Encode("J",r.id,2,1,1,"crew",nil,nil))
c.chat:Click()
assert(not draft and c.next:GetText()=="Waiting for helpers")
M.advance(25)
c.chat:Click()
assert(draft and draft:find("in the group") and #M.chat==0)
Z.db.whispersOff=true
W.UpdateTracker()
c.chat:Click()
assert(not draft:find("Zuber") and c.chat.label:GetText()=="Whisper")
Z.db.whispersOff=false
M.combat=true
W.UpdateTracker()
assert(not c.chat:IsEnabled())
M.combat=false
b:Click("RightButton")
assert(not b:IsShown())
track()
assert(b:IsVisible() and c:IsVisible())
c.go:Click()
assert(Z.IsOpen() and W.view=="trip" and not c:IsVisible())
-- The visible Cancel control must not trade on an arrival before the next tick.
r.state,r.landed="arrived",true
press(W.trip.book)
W.trip.book:Click()
assert(attempts==0 and W.trip.book.label:GetText()=="Open trade" and Z.ride==r)
r.state,r.landed="invited",nil
W.Draw()
W.trip.track:Click()
r.summonAt=GetTime()
W.UpdateTracker()
assert(not c:IsVisible() and not b.toggle:IsVisible() and b:GetHeight()==76)
r.summonAt=nil
r.state="arrived"
W.UpdateTracker()
assert(c:IsVisible() and c.go.label:GetText()=="Ride details")
press(c.go)
r.landed=true
W.UpdateTracker()
c.go:Click()
assert(attempts==0 and c.go.label:GetText()=="Open trade")
r.price=9000
c.go:Click()
assert(attempts==0 and c.fare:GetText()=="90s")
M.group[2]="Other Mage"
r.summoner,r.summonerName="other mage","Other Mage"
c.go:Click()
assert(attempts==0 and c.next:GetText()=="Trade with Other Mage")
r.summoner,r.summonerName=nil,nil
W.UpdateTracker()
c.go:Click()
c.go:Click()
assert(attempts==1 and target==r.key)
M.npc=name
M.event("TRADE_SHOW")
assert(not b:IsVisible() and W.toast.fare:IsVisible())
M.event("TRADE_MONEY_CHANGED")
M.event("TRADE_CLOSED")
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
M.advance(1)
assert(not Z.ride and Z.summary.receipt.price==9000 and Z.db.pass.count==1)
assert(W.view=="trip" and W.trip.rating:IsVisible() and not W.trip.track:IsVisible())
assert(not c.ride and not c:IsVisible())
print("Passed expanded tracker, placement, prompts, quote and recipient changes, double clicks, trade and rating handoff.")
