-- Text size keeps an independent zoom and scales the whole hit area. It
-- should work without constructing the browser on login or during a trade.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,scale=1.1,reducedMotion=true}
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui
local function close(a,b) return math.abs(a-b)<.0001 end
assert(not W.window and not Z.db.largeText)
SlashCmdList.ZUBER("text")
assert(not W.window and Z.db.largeText and close(W.ComfortScale(),1.32))
W.OpenExpress("UC")
assert(close(W.express:GetScale(),1.32))
W.OpenStudio()
assert(close(W.studio:GetScale(),1.32))
W.Show("settings")
local o=W.options
assert(close(W.window:GetScale(),1.32) and o.scale:GetText()=="132%" and o.large.active)
assert(close(W.toast:GetScale(),1.2) and close(W.tracker:GetScale(),1.2))
local function fits(f)
    assert(f:GetScale()*f:GetWidth()<=UIParent:GetWidth() and f:GetScale()*f:GetHeight()<=UIParent:GetHeight())
end
UIParent:SetSize(740,520)
M.event("DISPLAY_SIZE_CHANGED")
for _,p in ipairs({W.window,W.express,W.studio,W.tracker,W.toast}) do fits(p) end
UIParent:SetSize(1920,1080)
M.event("DISPLAY_SIZE_CHANGED")
o.large:Click()
assert(not o.large.active and close(W.window:GetScale(),1.1) and close(W.tracker:GetScale(),1))
o.large:GetScript("OnEnter")(o.large)
assert(GameTooltip:IsOwned(o.large))
W.tabs.settings:Click()
assert(W.view=="find" and not GameTooltip:IsShown())
W.tabs.settings:Click()
local sent,frames=#M.sent,#M.frames
for i=1,100 do
    o.large:Click()
    assert(not o.large:GetScript("OnUpdate"))
end
assert(close(Z.db.scale,1.1) and not Z.db.largeText and #M.frames==frames and sent==#M.sent)
o.large:Click()
o.back:Click()
assert(W.view=="find")
local f={"Undercity",1458,511,606,8900,"","open",3,4,"A",Z.VERSION}
f[29],f[40]="F","Z1"
local name="Blue Stone"
local function tell(...)
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode(...),"WHISPER",name)
end
tell("D",unpack(f,1,40))
W.Draw()
W.rows[1].book:Click()
assert(W.trip.steps[0].meter.value==1 and not W.trip:GetScript("OnUpdate"))
W.trip.book:Click()
local r=assert(Z.ride)
tell("S",r.id,"arrived")
M.npc=name
function GetPlayerTradeMoney() return 0 end
function GetTargetTradeMoney() return 0 end
UIParent:SetSize(820,590)
TradeFrame=CreateFrame("Frame",nil,UIParent)
TradeFrame:SetSize(355,490)
TradeFrame:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",14,18)
M.event("TRADE_SHOW")
local t=W.toast
assert(t.fare:IsVisible() and not t.fare:GetScript("OnUpdate"))
fits(t)
assert(t:GetScale()<1.2 and t:GetLeft()*t:GetScale()>TradeFrame:GetRight())
UIParent:SetSize(1512,900)
M.event("DISPLAY_SIZE_CHANGED")
assert(t:GetScale()==1.2)
M.event("TRADE_REQUEST_CANCEL")
assert(not t:IsVisible() and not t.fare.activeTrade)
print("Passed large text, restored zoom, 100 switches, tooltip cleanup, reduced motion and trade window fitting.")
