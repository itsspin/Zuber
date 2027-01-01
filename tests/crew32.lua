-- A paid crew invitation can outlive both the normal party invitation
-- and the first page of the board. Only the actual volunteer can end it.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local Z=M.load()
M.login()
M.advance(15)
local W,P=Z.ui,Z.ClickerPay
local first,second="Birch Leaf","Cedar Moon"
M.group={"Nearby Friend"}
M.event("GROUP_ROSTER_UPDATE")
W.OpenDriverCrew(false)
local panel=W.clickers
local function click(b)
    assert(b:IsVisible() and b:IsEnabled(),"expected an enabled crew action")
    b:Click()
end
local function receive(who,body)
    M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",who)
    W.Draw()
end
local function row(who)
    for _,r in ipairs(panel.rows) do
        if r.entry and r.entry.name==who then return r end
    end
end
click(panel.rate)
click(panel.post)
local token
for _,msg in ipairs(M.sent) do
    token=token or msg.text:match("^H~1~A~Stormwind~1453~1~A~30~z20x30:(%a+)$")
end
local offer="H~1~O~A~C1~"..assert(token)
receive(first,offer)
receive(second,offer)
local draft
function ChatFrame_OpenChat(line) draft=line end
assert(Z.SaveWhisper("clicker","Clicker {name}, can we meet?"))
click(row(first).chat)
assert(draft=="/w Birch-Leaf [Zuber] Clicker Birch, can we meet?" and #M.invites==0 and #M.chat==0)
click(row(first).go)
local seat=assert(P.Records()[1])
assert(#M.invites==1 and M.invites[1]==first and not seat.accepted)
draft=nil
click(panel.pay)
click(row(first).chat)
assert(draft=="/w Birch-Leaf [Zuber] Clicker Birch, can we meet?" and #M.invites==1 and #M.chat==0)
click(panel.pay)

-- There is only one vacancy. The private terms remain actionable for
-- two minutes even after the ordinary invitation's one-minute timeout.
M.advance(65)
assert(P.Pending(seat.key))
click(row(second).go)
assert(#M.invites==1 and #P.Records()==1,"overbooked a pending split")
receive(first,"H~1~HA~"..seat.id)
M.advance(60)
assert(seat.accepted and not seat.joined)
click(row(second).go)
assert(#M.invites==1 and #P.Records()==1,"overbooked a confirmed helper waiting to join")

-- A different person, or an earlier ticket, cannot release that seat.
receive(second,"H~1~HX~"..seat.id)
receive(first,"H~1~HX~OldOffer")
assert(P.Pending(seat.key) and row(first) and not row(first).go:IsEnabled())
receive(first,"H~1~HX~"..seat.id)
assert(not P.Pending(seat.key) and not row(first),"a withdrawn offer stayed actionable")
click(row(second).go)
local other=assert(P.Records()[1])
assert(other.name==second and #M.invites==2)
receive(second,"H~1~HX~"..other.id)
assert(not row(second),"declining a split should remove the original offer")
receive(second,offer)
assert(row(second) and row(second).go:IsEnabled(),"a fresh offer must still work")
click(row(second).go)
assert(#M.invites==3 and P.Records()[1].id~=other.id)
-- Once the review period expires, a normal unsplit volunteer can take
-- the vacancy. No agreement may stay reserved indefinitely.
local volunteer="Willow Sky"
M.event("CHAT_MSG_ADDON","ZUBER","H~1~V~Stormwind~1453~A","CHANNEL",volunteer,
    nil,nil,M.channels.ZuberA,"ZuberA")
M.advance(121)
assert(not P.Pending(other.key) and not row(second),"expired terms became a fresh invitation")
click(row(volunteer).go)
assert(#M.invites==4 and M.invites[4]==volunteer)
M.advance(61)
receive(first,offer)
click(row(first).go)
click(panel.pay)
click(row(first).withdraw)
click(panel.pay)
assert(not row(first) and not P.Pending(Z.Key(first)),"the driver withdrew these terms")
assert(#M.chat==0 and not Z.ride and not Z.trade)
print("Passed crew seat reservations, declines, withdrawals and fresh offers.")
