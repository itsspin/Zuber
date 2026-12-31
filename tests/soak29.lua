-- A full session in a single client. Drive the UI, public packets and game
-- events, including duplicate and out-of-order confirmations between rides.
local M=dofile("tests/Client.lua")
M.class,M.money="MAGE",10000000
ZuberDB={setupDone=true}
local name,dest,map,price
local last={}
local left,answer
C_SummonInfo={
    ConfirmSummon=function() error("unexpected automatic acceptance") end,
    GetSummonConfirmSummoner=function() return name end,
    GetSummonConfirmTimeLeft=function() return left end,
}
function hooksecurefunc(owner,method,callback)
    if owner==C_SummonInfo and method=="ConfirmSummon" then answer=callback end
end
function GetPlayerTradeMoney() return M.given end
function GetTargetTradeMoney() return 0 end
function SetTradeMoney() error("unexpected automatic offer") end
function AcceptTrade() error("unexpected automatic trade") end
local output=print
print=function() end
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui

local function send(kind,...)
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode(kind,...),"WHISPER",name)
end
local function click(b)
    assert(b:IsVisible() and b:IsEnabled(),"button unavailable")
    b:Click()
end
local function book()
    M.advance(6)
    local f={dest,map,500,520,price,"","open",3,2,"A",Z.VERSION}
    f[29],f[40]=Z.World(),"Z1"
    send("D",unpack(f,1,40))
    W.Show("find")
    for _,row in ipairs(W.rows) do
        if row.d and row.d.addr==name then click(row.book) break end
    end
    assert(W.view=="trip" and W.quote.addr==name)
    local count=#M.chat
    click(W.trip.book)
    local r=assert(Z.ride)
    local message=M.chat[#M.chat]
    assert(r.price==price and #M.chat==count+1 and message.target==name:gsub(" ","-")
        and message.text==Z.RequestLine(r.d),"wrong booking or contact whisper")
    return r
end
local function idle()
    assert(not W.tracker.card.ride,"stale trip in tracker")
    assert(not Z.ride and not Z.trade and not Z.IsOpen() and not W.toast:IsVisible()
        and not W.tracker:IsVisible() and not Z.aura:IsVisible() and not Z.aura:GetScript("OnUpdate"))
end
local function rest()
    local packets=#M.sent
    M.advance(905)
    idle()
    assert(#M.sent==packets,"unexpected traffic during idle")
end

local rides,widgets=120
local cancelled,retries=0,0
for i=1,rides do
    if i%2==1 then name,dest,map,price="Azure Light","Ironforge",1455,15000
    else name,dest,map,price="Cloud Sky","Stormwind",1453,9000 end
    -- Fill the bounded review buffer, then pause long enough to expire it.
    if i==31 then rest() end
    if i%11==1 then
        last[name]=book().id
        M.advance(1)
        click(W.trip.book)
        assert(not Z.ride and Z.char.rideOutcomes[1].outcome=="cancelled")
        click(W.trip.book)
        W.window:Hide()
        cancelled=cancelled+1
    end
    local r=book()
    -- Late messages from a prior request to this same driver must not count.
    if last[name] then
        assert(r.id~=last[name])
        send("S",last[name],"paid")
        send("T",last[name],1)
    end
    assert(Z.ride==r and r.state=="requesting" and not r.review and Z.db.pass.count==i-1)
    if i%12==0 then
        local count=#M.chat
        M.advance(9)
        assert(r.retried and #M.chat==count)
        retries=retries+1
    else M.advance(1) end

    send("A",r.id,r.price,5)
    M.group={name,"Oak Leaf","Summer Rain"}
    M.event("GROUP_ROSTER_UPDATE")
    assert(r.joined and r.state=="invited")
    if i%2==1 then
        W.TrackRide()
        assert(W.tracker.card:IsVisible() and W.tracker.card.ride==r)
    end
    M.advance(3)
    send("S",r.id,"summoning")
    M.advance(3)
    send("S",r.id,"portal")
    left=90
    M.event("CONFIRM_SUMMON")
    assert(r.summonAt and Z.aura:IsVisible() and not Z.IsOpen())
    M.advance(1)
    answer()
    answer()
    left=0
    M.event("CANCEL_SUMMON")
    assert(r.acceptedSummon and not Z.aura:IsVisible())
    M.advance(2)
    M.map,M.x,M.y,M.zone=map,.50,.52,map==1455 and "Ironforge" or "Stormwind City"
    M.event("PLAYER_ENTERING_WORLD")
    M.event("ZONE_CHANGED")
    assert(r.landed and r.state=="arrived")
    M.advance(2)

    M.npc,M.given=name,0
    M.event("TRADE_SHOW")
    assert(Z.trade.matched and W.toast.fare:IsVisible())
    if i%8==1 then
        M.event("TRADE_REQUEST_CANCEL")
        M.event("UI_INFO_MESSAGE",0,"Trade complete.")
        assert(not Z.trade and not r.receipt)
        M.advance(3)
        M.event("TRADE_SHOW")
    end
    local tip=i%3==0 and price/10 or 0
    M.given=r.price+tip
    M.event("TRADE_MONEY_CHANGED")
    assert(Z.trade.covered)
    -- Alternate the order of driver feedback and local trade completion.
    if i%2==0 then send("T",r.id,5) end
    M.event("TRADE_CLOSED")
    M.event("TRADE_CLOSED")
    assert(not r.receipt)
    M.advance(.5)
    if i%4==0 then send("S",r.id,"paid") end
    assert(not r.receipt and Z.db.pass.count==i-1,"early trade credit")
    M.event("UI_INFO_MESSAGE",0,"Trade complete.")
    M.event("UI_INFO_MESSAGE",0,"Trade complete.")
    send("T",r.id,5)
    send("T",r.id,1)
    M.advance(.7)
    assert(not Z.ride and not Z.trade and Z.summary.receipt==r.receipt)
    assert(r.receipt.verified=="trade" and r.receipt.price==price and (r.receipt.tip or 0)==tip)
    assert(Z.db.pass.count==i and Z.char.riderRatings.count==i and Z.char.riderRatings.sum==i*5)

    assert(W.trip.rating:IsVisible())
    click(W.trip.stars[5])
    local packets=#M.sent
    W.trip.stars[1]:Click()
    assert(r.receipt.stars==5 and #M.sent==packets and M.chat[#M.chat].text==Z.thankLine
        and M.chat[#M.chat].target==name:gsub(" ","-"))
    click(W.trip.skip)
    W.window:Hide()
    M.group,M.npc,M.money={},nil,M.money-M.given
    M.event("GROUP_LEFT")
    M.advance(i<=30 and 12 or 22)
    idle()
    assert(#Z.db.pass.history==math.min(i,20) and Z.db.pass.history[1]==r.receipt)
    assert(#Z.char.rideOutcomes==math.min(i+cancelled,128) and Z.char.rideOutcomes[1].id==r.id)
    assert(#Z.char.pendingRatings==0 and #Z.char.creditedReviews<=24 and #Z.char.recentStops==math.min(i,2))
    if i==30 then assert(#Z.char.creditedReviews==24,"review buffer did not fill") end
    if i==31 then assert(#Z.char.creditedReviews==1,"expired reviews retained after idle") end
    last[name]=r.id
    if i==2 then widgets=#M.frames end
    if widgets then assert(widgets==#M.frames,"new widgets after first round trip") end
end

local counts={}
for _,packet in ipairs(M.sent) do
    local k=packet.text:match("^([RYLTC])~1~")
    if k then counts[k]=(counts[k] or 0)+1 end
end
assert(counts.R==rides+cancelled+retries and counts.C==cancelled)
assert(counts.Y==rides and counts.L==rides and counts.T==rides)
assert(#M.chat==rides*2+cancelled)
rest()
assert(#M.frames==widgets)
print=output
print("Session passed",rides,"paid summons,",math.floor(M.now/60),"simulated minutes")
