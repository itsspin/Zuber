-- Real trade events against the offline UI, in both directions.
local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)
local W,n=Z.ui,0
local function check(ok,why)
    assert(ok,why)
    n=n+1
end

local driver="Aster Stone"
local function tell(name,body)
    M.event("CHAT_MSG_ADDON","WUBER",body,"WHISPER",name)
end
function GetPlayerTradeMoney() return M.given end
function GetTargetTradeMoney() return M.received end
function SetTradeMoney() error("never fill gold") end
function AcceptTrade() error("never accept trade") end
local function money(given,received,event)
    M.given,M.received=given,received
    M.event(event or "TRADE_MONEY_CHANGED")
end
local function trade(name,given,received)
    M.npc=name
    money(given,received,"TRADE_SHOW")
end

TradeFrame=CreateFrame("Frame",nil,UIParent)
TradeFrame:SetSize(360,430)
TradeFrame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",15,-110)
tell(driver,"D~1~Undercity~1458~522~541~15000~~open~3~2~A")
Z.char.people.driver[Z.Key(driver)]={sum=9,count=2}
assert(Z.Request(Z.rows[Z.Key(driver)]))
tell(driver,Z.Encode("S",Z.ride.id,"arrived"))
W.Show("trip")
W.Toast("Earlier notice","Do not let its timer dismiss the fare")
trade(driver,0,0)
local t=W.toast
local f=t.fare
check(t:IsVisible() and f:IsVisible() and not Z.IsOpen(),"trade shows fare even with the window closed")
check(not t.mouse and not f.mouse and not t:GetScript("OnUpdate"),"click-through and event driven")
check(f.partner:GetText()==driver and f.dest:GetText()=="Undercity","exact driver and destination")
check(f.title:GetText()=="1g 50s" and f.offer:GetText()=="Your offer   0c" and f.note:GetText()=="1g 50s left","zero is not a free ride")
check(f.score:IsVisible() and f.score:GetText():find("From you 4.5/5 (2)",1,true),"clearly labeled personal rating")
check(t:GetTop()<TradeFrame:GetBottom(),"below the trade panel")
M.advance(5)
check(f:IsVisible(),"prior transient toast cannot clear a live trade")
local count=#M.frames
check(f.tips:IsVisible() and not Z.trade.tipRate and f.total:GetText()=="Optional tip","tips are opt-in")
local messages=#M.sent
for i,total in ipairs({"1g 65s","1g 80s","1g 95s"}) do
    f.tips.buttons[i]:Click()
    check(Z.trade.tipRate==10*i and f.total:GetText()=="Total  "..total,"optional total")
    check(Z.trade.quote==15000 and Z.ride.price==15000 and M.given==0 and #M.sent==messages,
        "tip preview leaves quote, trade and chat untouched")
end
f.tips.buttons[3]:Click()
check(not Z.trade.tipRate and f.total:GetText()=="Optional tip","clear a tip")
f.tips.buttons[2]:Click()
money(5000,0,"PLAYER_TRADE_MONEY")
check(f.title:GetText()=="1g 50s" and f.note:GetText()=="1g left","quote stays fixed while typing")
money(14999,0,"TRADE_UPDATE")
check(f.note:GetText()=="1c left","copper precision")
money(15000,0,"TRADE_ACCEPT_UPDATE")
check(f.note:GetText()=="Fare matches" and not Z.ride.receipt,"matching offer is not a receipt")
money(15105,0)
check(f.note:GetText()=="Tip  +1s 5c" and f.title:GetText()=="1g 50s","separate tip")
money(15000,1)
check(f.note:GetText()=="Check both sides" and not Z.trade.covered,"warn when money comes back")
M.secret=15000
money(15000,0)
check(f.offer:GetText():find("unknown") and f.note:GetText()=="Check gold in trade" and not Z.trade.covered,
    "restricted values are not treated as payment")
M.secret=nil
check(#M.frames==count,"money updates reuse widgets")
M.event("TRADE_REQUEST_CANCEL")
check(not t:IsVisible() and not Z.trade and not f:IsShown(),"dismiss on cancellation")
W.Toast("Ordinary notice","Ready")
check(t.title:GetText()=="Ordinary notice" and t:GetHeight()==68 and t.basic:IsVisible(),"restore normal notice")
trade("Different Person",0,0)
check(not f:IsVisible() and t.title:GetText()=="Check trade partner","an unrelated player never gets a payment prompt")
M.event("TRADE_REQUEST_CANCEL")
TradeFrame:ClearAllPoints()
TradeFrame:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",10,25)
trade(nil,0,0)
check(not f:IsVisible() and t.title:GetText()=="Checking trade partner","wait for partner identity")
M.npc=driver
M.advance(.2)
check(f.total:GetText()=="Optional tip" and not Z.trade.tipRate,"the next trade starts without a tip")
check(f:IsVisible() and t:GetLeft()>TradeFrame:GetRight(),"late unit detected and card placed beside trade")
M.npc="Other Name"
M.event("TRADE_UPDATE")
check(Z.trade.invalid and not f:IsVisible(),"changed partner clears fare")
M.event("TRADE_REQUEST_CANCEL")
trade(driver,15000,0)
tell(driver,Z.Encode("A",Z.ride.id,10000,0))
check(not f:IsVisible() and t.title:GetText()=="Fare changed","fare reduction immediately hides the old quote")
M.event("TRADE_UPDATE")
check(not f:IsVisible() and t.title:GetText()=="Fare changed","new quote cancels amount guidance")
M.event("TRADE_REQUEST_CANCEL")
trade(nil,0,0)
M.event("TRADE_CLOSED")
M.npc=driver
M.advance(.6)
check(not t:IsVisible() and Z.trade.closed,"late retry cannot reopen a closed trade")
M.event("TRADE_REQUEST_CANCEL")
TradeFrame.GetRect=function() error("hidden geometry") end
trade(driver,10000,0)
check(f.title:GetText()=="1g" and t:GetPoint()=="TOP","fallback for custom panels")
M.event("TRADE_CLOSED")
check(not f:IsVisible() and Z.db.pass.count==0,"close alone does not count payment")
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
check(Z.db.pass.count==1 and not t:IsVisible(),"matching game event completes one ride")
M.advance(6)
W.Show("drive")
W.setup.guard:Click() -- explicitly accept riders before helpers arrive
assert(Z.char.requireCrew==false)
W.setup.start:Click()
local rider="Rain Sun"
tell(rider,Z.Encode("R","abCDef",Z.drive.dest,Z.drive.price,0,0,Z.VERSION))
M.advance(4)
local row=Z.drive.queue[1]
assert(row and row.state=="invited" and Z.DriverArrived(row.key))
TradeFrame=nil
trade(rider,0,5000)
check(not f.tips:IsVisible() and t:GetHeight()==114,"no tipping controls when receiving gold")
check(f:IsVisible() and f.partner:GetText()==rider and f.offer:GetText()=="Rider offers   50s","driver sees incoming gold")
check(f.note:GetText()=="50s left" and f.title:GetText()=="1g","driver sees remaining fare")
money(0,12000)
check(f.note:GetText()=="Tip  +20s","driver sees tip separately")
M.npc="New Name"
M.event("TRADE_UPDATE")
check(not f:IsVisible() and t.title:GetText()=="Check trade partner","driver never sees stale fare for a changed partner")
M.event("TRADE_REQUEST_CANCEL")
trade(rider,0,10000)
M.event("TRADE_CLOSED")
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
check(not f:IsVisible() and t.title:GetText():find("Fare received") and row.entry and row.entry.amount==10000,"matching driver trade settles once")
print(("Passed %d live fare display checks under %s"):format(n,_VERSION))
