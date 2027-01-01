-- Returning to a search is a UI operation. It must not submit a booking,
-- restart a scan, reset a draft, or restore an obsolete quote.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,reducedMotion=true}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local function click(b,kind)
    assert(b:IsVisible() and b:IsEnabled(),"unavailable "..tostring(b.label and b.label:GetText()))
    b:Click(kind)
end
local function ad(who,price)
    local f={"Undercity",1458,510,521,price,"","open",3,6,"A",Z.VERSION}
    f[13],f[29],f[32],f[40]=0,"F","F7001","Z1:488:36"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",who)
    Z.char.stars[Z.Key(who)]=true
end
-- The trip panel is built even on an empty board. Reopen by slash command
-- and exercise the Clickers overlay regression before any listings arrive.
local slash=SlashCmdList.ZUBER
slash("")
local root=W.window
assert(root:IsVisible() and W.view=="find" and W.passButton:IsVisible() and W.refresh:IsVisible())
assert(W.scope:GetText()~="" and W.scan.label:GetText()=="Explore")
for _,row in ipairs(W.rows) do assert(not row:IsVisible()) end
slash("")
assert(not root:IsShown())
slash("")
assert(W.window==root and W.search:IsVisible())
click(W.tabs.clickers)
assert(W.clickers:IsVisible() and not W.search:IsVisible() and not W.filters.popular:IsVisible())
click(W.clickers.back)
assert(W.search:IsVisible() and not W.clickers:IsVisible())
for i,name in ipairs({"Frost","Rose","Star","Fern","Hollow","Green","Grey","Blue","Ash","Gate","White","Leaf"}) do
    ad(name.." Vale",8000+i*100)
end
W.Show("find")
assert(W.places[1]:IsVisible() and W.places[1]:GetBottom()>=W.filters.popular:GetTop())
assert(W.filters.popular:GetBottom()>=W.rows[1]:GetTop())
click(W.tabs.clickers)
assert(W.clickers:IsVisible() and not W.rows[1]:IsVisible() and not W.places[1]:IsVisible())
click(W.tabs.ride)
assert(W.rows[1]:IsVisible() and W.rows[1].dest:GetText()=="Undercity" and not W.clickers:IsVisible())
W.search:SetText("UC",true)
click(W.filters.ready)
click(W.filters.saved)
click(W.filters.sort)
W.Page(2)
local order=Z.db.sort
local row=W.rows[1]
local initial=row.d
assert(initial and row.book.label:GetText()=="Review ride")
local function restored()
    assert(W.view=="find" and W.search:GetText()=="UC" and W.saved and W.ready and Z.db.sort==order)
    assert(row.d==initial and not Z.net.scan and not Z.ride and #M.chat==0)
end
local function review()
    click(row.book)
    assert(W.view=="trip" and W.quote==initial and W.trip.steps.stage==0 and W.trip.steps[0].meter.goal==1)
    assert(W.trip.book.label:GetText()=="Send request" and not Z.ride)
end
review()
click(W.tabs.settings)
click(W.options.access)
click(W.access.back)
click(W.options.back)
assert(W.view=="trip" and W.quote==initial)
click(W.trip.back)
restored()
click(W.shortcut)
assert(W.view=="nearby")
click(W.nearby.back)
restored()
click(W.limit)
assert(W.view=="choices")
click(W.choices.limits)
click(W.compare.rows[1].review)
click(W.trip.back)
assert(W.view=="compare")
click(W.compare.back)
assert(W.view=="choices")
click(W.choices.back)
restored()
click(W.routesButton)
W.alerts.amount:SetText("1.25",true)
click(W.alerts.review)
assert(W.view=="trip" and W.quoteRules.fare==12500)
click(W.trip.back)
assert(W.view=="alerts" and W.alerts.amount:GetText()=="1.25")
click(W.alerts.back)
restored()

W.OpenStops("UC")
local s=W.stops
click(s.live)
click(s.order)
local sort=s.order.label:GetText()
local function browse()
    click(s.cards[1],"RightButton")
    assert(W.view=="choices")
    click(W.choices.cards[1].go)
    assert(W.view=="trip")
    click(W.trip.back)
    assert(W.view=="choices")
    click(W.choices.back)
    assert(W.view=="stops" and s.live.active and s.order.label:GetText()==sort and s.search:GetText()=="UC")
end
browse()
local frames=#M.frames
for i=1,40 do browse() end
assert(#M.frames==frames and not Z.net.scan and #M.chat==0 and not Z.ride)
click(s.cards[1])
assert(W.view=="find" and W.fromExplore=="Undercity")
click(W.rows[1].book)
click(W.trip.back)
assert(W.places[1].detail:GetText()=="Back to Explore" and not Z.net.scan)
click(W.places[1])
assert(W.view=="stops" and s.live.active)
W.OpenExpress("brd")
local offer=W.express.offer
assert(offer.action=="alert")
click(offer.go)
click(W.alerts.back)
assert(W.ExpressShown() and offer:IsVisible() and not Z.net.scan)
-- Returning to the watch list must preserve the other alert rows.
W.HideExpress()
assert(Z.Watch("Ironforge",{fare=9000}))
local f={"Ironforge",1455,510,520,8500,"","open",3,4,"A",Z.VERSION}
f[29],f[40]="F","Z1"
M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER","Rose Sky")
assert(Z.net.opening)
W.OpenWatchList()
click(W.alerts.list.rows[1].action)
assert(W.view=="trip" and W.quote.dest=="Ironforge")
click(W.trip.back)
assert(W.view=="alerts" and W.alerts.list:IsVisible() and not Z.net.opening)
print("Passed 41 Explore round trips, paged filters, settings, comparisons, alert drafts and nearby returns.")
