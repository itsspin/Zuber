-- Local trade math stays separate from the game offer and receipt.
local M=dofile("tests/Client.lua")
M.class="MAGE"
ZuberDB={setupDone=true,largeText=true}
function GetPlayerTradeMoney() return M.given end
function GetTargetTradeMoney() return M.received end
function SetTradeMoney() error("never fill trade") end
function AcceptTrade() error("never accept trade") end
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local name="Willow Dawn"
local function tell(...)
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode(...),"WHISPER",name)
end
local function review(price)
    local f={"Undercity",1458,511,606,price,"","open",3,4,"A",Z.VERSION}
    f[29],f[32],f[40]="F","F7001","Z1:487:43"
    tell("D",unpack(f,1,40))
    W.Show("find")
    W.rows[1].book:Click()
    local b=W.trip
    assert(not Z.ride and b.steps.stage==0 and b.photo.landscape=="StampBlight")
    b.book:Click()
    local r=assert(Z.ride)
    assert(b.steps.stage==1 and b.track:IsVisible())
    tell("S",r.id,"invited")
    W.Draw()
    assert(b.steps.stage==2)
    tell("S",r.id,"arrived")
    W.Draw()
    assert(b.steps.stage==3 and not r.landed)
    return r
end
local r=review(8500)
local b=W.trip
r.landed=true
W.Draw()
assert(not b.photo.landscape and b.steps.stage==4 and b.book.label:GetText()=="Open trade")
M.npc,M.given,M.received=name,0,0
M.event("TRADE_SHOW")
local t,f=W.toast,W.toast.fare
assert(t:GetScale()==1.2 and f.progress.goal==0 and f.image.landscape=="StampBlight")
assert(f.partner:GetText()==name and f.title:GetText()=="85s" and f.hint:GetText():find("optional"))
local sent,frames=#M.sent,#M.frames
local function offer(money)
    M.given=money
    M.event("PLAYER_TRADE_MONEY")
end
f.tips.buttons[2]:Click()
assert(f.total:GetText()=="Total  1g 2s" and f.hint:GetText():find("17s") and M.given==0)
offer(4250)
assert(f.progress.goal==.5 and f.note:GetText()=="42s 50c left")
offer(8500)
assert(f.progress.goal==1 and f.note:GetText()=="Fare matches" and f.hint:GetText():find("Optional"))
offer(10201)
assert(f.hint:GetText():find("1c over"))
offer(10200)
assert(f.hint:GetText():find("Total matches") and not r.receipt)
M.received=1
offer(10200)
assert(f.progress.goal==0 and f.hint:GetText():find("both sides"))
M.received=0
for i=1,250 do
    offer(10000+i)
    assert(r.price==8500 and Z.trade.quote==8500)
end
offer(10200)
assert(#M.frames==frames and #M.sent==sent and not r.receipt)
M.advance(.4)
assert(not f:GetScript("OnUpdate") and not f.progress:GetScript("OnUpdate"))
M.event("TRADE_CLOSED")
M.event("TRADE_CLOSED")
assert(not f:IsVisible() and not r.receipt)
W.Show("trip")
assert(not b.book:IsEnabled() and not b.manual:IsVisible() and b.info:GetText():find("Waiting"))
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
M.event("UI_INFO_MESSAGE",0,"Trade complete.")
W.Draw()
assert(r.receipt.tip==1700 and Z.db.pass.count==1 and b.steps.stage==5)
assert(b.subtitle:GetText():find("1g 2s paid") and b.subtitle:GetText():find("17s tip"))
b.stars[5]:Click()
W.Draw()
assert(b.steps.stage==6 and b.steps[5].label:GetText()=="Rated" and r.receipt.stars==5)
b.skip:Click()
M.advance(7)
local free=review(0)
assert(not b.book:IsVisible() and not b.manual:IsVisible() and b.steps[4].label:GetText()=="Arrival")
assert(b.info:GetText():find("free"))
free.landed=true
Z.Complete(free)
W.Draw()
assert(b.steps.stage==5 and b.subtitle:GetText()=="Free ride" and not f:IsVisible())
print("Passed complete 3.1 ride, 250 gold edits, optional tips, delayed receipt, rating and free arrival.")
