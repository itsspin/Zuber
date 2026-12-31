local _,Z=...
local W,C=Z.ui,Z.ui.c
local unpack=unpack or table.unpack
local text,pic,button=W.Text,W.Pic,W.Button
local panel,place,saved,back,rules
local icons={"Jewel","Tempo","Coin"}
local colors={C.mint,C.lilac,C.gold}
local modeIndex={value=1,line=2,fastest=2,cheapest=3}
local function clock(t)
    if t<60 then return t.."s" end
    local s=t%60
    return math.floor(t/60).."m"..(s>0 and (" "..s.."s") or "")
end
function Z.WaitText(d)
    local lo,hi=Z.WaitRange(d)
    if lo then return lo==hi and ("About "..clock(lo)) or clock(lo).." - "..clock(hi) end
end

local function review(card)
    local expected=card.press or card.d
    local mode=card.intent or card.mode
    card.press,card.intent=nil,nil
    if Z.ride then return W.Show("trip") end
    if Z.drive.active then return W.Show("drive") end
    if not expected or not card:IsVisible() then return end
    local live=Z.RideChoices(place,saved,rules)
    if live[mode]~=expected or mode~=card.mode or mode=="line" and live.fastest
        or not Z.QuoteValid(expected,true) then
        W.Draw()
        return W.Alert("Choices changed. Review the new fare and driver before continuing.")
    end
    W.Review(expected,Z.pickNames[mode],saved,rules,mode)
end

local function tile(i)
    local c=W.Group(panel,24+(i-1)*255,172,242,314)
    local tint=colors[i]
    c.index=i
    c.glass=pic(c,icons[i].."Glass",0,0,242,314,nil,"BACKGROUND")
    c.icon=pic(c,icons[i],13,13,52,52)
    c.role=text(c,"",72,15,162,27,16,tint,true)
    c.why=text(c,"",72,41,162,20,12,C.soft)
    c.name=text(c,"",18,78,206,28,17,C.white,true)
    c.rating=text(c,"",18,107,206,23,12,C.soft)
    c.price=text(c,"",18,139,207,38,23,C.white,true)
    c.time=text(c,"",18,177,209,23,13,tint,true)
    c.queue=text(c,"",18,206,211,23,12,C.soft)
    c.proof=text(c,"",18,230,213,20,12,C.muted)
    c.go=button(c,16,259,210,40,"Review",nil,function() review(c) end,i==1 and "Primary" or "Button",14)
    W.Tip(c.go)
    c.go:HookScript("OnMouseDown",function() c.press,c.intent=c.d,c.mode end)
    c.go:HookScript("OnHide",function() c.press,c.intent=nil,nil end)
    return c
end
function W.BuildChoices(root)
    panel=W.Group(root,0,0,800,566)
    W.choices=panel
    panel:Hide()
    panel.back=button(panel,25,78,99,36,"Back","Prev",function()
        if back=="express" then return W.OpenExpress(place,true) end
        W.Show(back)
    end)
    W.Tip(panel.back,"Return to the previous search with your filters intact.")
    text(panel,"Choose a ride",143,72,406,46,28,C.white,true)
    panel.hint=text(panel,"",29,122,535,29,15,C.soft)
    panel.cards={}
    for i=1,3 do panel.cards[i]=tile(i) end
    panel.limits=button(panel,24,506,194,42,"Fares & limits","Sort",function()
        if back=="compare" then return W.Show("compare") end
        W.OpenCompare(nil,"choices",place,saved,rules)
    end)
    panel.summary=text(panel,"",227,506,383,42,13,C.soft,false,"CENTER")
    panel.watch=button(panel,619,506,157,42,"Ride alert","Clock",function() W.OpenAlerts(place,"choices",saved,rules) end)
    W.Tip(panel.limits,"See the lowest fares and eligibility details or set a private price limit.")
    -- A quiet board often has a single eligible driver. Show that driver
    -- once, and let the rider choose a preference for a possible retry.
    local solo=W.Group(panel,279,172,497,314)
    panel.solo=solo
    pic(solo,"Sheet",0,0,497,314,nil,"BACKGROUND")
    solo.image=pic(solo,"StampRuins",21,19,109,74)
    solo.heading=text(solo,"",144,24,335,30,17,C.white,true)
    solo.stop=text(solo,"",144,56,335,27,14,C.soft)
    text(solo,"If this driver becomes unavailable",22,112,454,28,15,C.white,true)
    solo.note=text(solo,"",22,144,454,46,13,C.soft)
    solo.note:SetWordWrap(true)
    solo.buttons={}
    for i=1,3 do
        local b=button(solo,20+154*(i-1),202,147,40,"",nil,function()
            local c=solo.buttons[i]
            if c.hold and c.hold~=c.mode then c.hold=nil return end
            c.hold=nil
            solo.prefer=c.mode
            W.Draw()
            W.FadeIn(panel.cards[1])
        end)
        b:HookScript("OnMouseDown",function() b.hold=b.mode end)
        b:HookScript("OnHide",function() b.hold=nil end)
        solo.buttons[i]=b
    end
    solo.source=text(solo,"",21,254,455,43,13,C.muted)
    solo.source:SetWordWrap(true)
    panel.empty=W.Group(panel,24,172,752,314)
    pic(panel.empty,"Sheet",0,0,752,314,nil,"BACKGROUND")
    panel.empty.image=pic(panel.empty,"StampRuins",312,27,128,84)
    panel.empty.heading=text(panel.empty,"",32,121,688,35,20,C.white,true,"CENTER")
    panel.empty.note=text(panel.empty,"",32,163,688,28,14,C.soft,false,"CENTER")
    panel.empty.scan=button(panel.empty,140,214,226,46,"Check this stop","Search",function()
        W.SelectSpot(place,saved,false)
    end,"Primary",14)
    panel.empty.near=button(panel.empty,384,214,226,46,"Nearby stops","Pin",function()
        W.OpenNearby(place,saved,"choices")
    end)
end
function W.OpenChoices(dest,from,onlySaved,filters)
    if Z.ride then return W.Show("trip") end
    if Z.drive.active then return W.Show("drive") end
    place=dest or W.spot or W.scanPlace
    if not place then return W.OpenStops() end
    back,saved,rules=from or "find",onlySaved,filters
    if onlySaved==nil then saved=W.saved end
    if panel then panel.solo.prefer=nil end
    W.Show("choices")
end

function W.BackToChoices()
    -- Leave the previous search intact. A superseded quote is discarded
    -- by the comparison's identity check when it would otherwise loop.
    W.Show("choices")
end

local function paint(c,d,mode)
    local previous=c.d
    c.d,c.mode=d,mode
    local timed=mode=="fastest"
    local idx=modeIndex[mode]
    if c.index~=idx then
        c.index=idx
        c.icon:SetTexture(W.art..icons[idx])
        c.glass:SetTexture(W.art..icons[idx].."Glass")
        c.role:SetTextColor(unpack(colors[idx]))
        c.time:SetTextColor(unpack(colors[idx]))
    end
    c.role:SetText(not d and "Wait time" or Z.pickNames[mode])
    c.why:SetText(not d and "No timing shared" or timed and "Recent rituals" or mode=="line" and "Known queues" or mode=="value" and "Fare + service" or "Lowest fare")
    local known=d and d.queueKnown
    c.name:SetText(d and d.name or "No estimate")
    c.rating:SetText(d and Z.ScoreSource(d) or "No queue data yet")
    c.price:SetText(d and Z.Cost(d.price) or "")
    local eta=Z.WaitText(d)
    c.time:SetText(eta or (d and "No time estimate" or "Waiting for reports"))
    c.queue:SetText(d and ((known and d.queue.." ahead" or "Queue unknown").."   /   "
        ..(d.team and d.team.." in crew" or "Crew unknown")) or "")
    local verified=d and Z.VerifiedTrips(d) or 0
    local direct=d and Z.ListingHealth(d)=="direct"
    c.proof:SetText(verified>0 and (verified..(verified==1 and " verified trip" or " verified trips").." with you")
        or d and (direct and "Direct reply" or "Recent ad") or "")
    c.go.label:SetText(d and "Review ride" or "No timing yet")
    c.go.tip=(mode=="value" and "Balances price, crew, line, reply freshness and your own history."
        or timed and "Shortest estimated time among timed drivers. Estimates use the midpoint of their recent ritual range."
        or mode=="line" and "Fewest riders ahead among known queues. No reliable wait times were available."
        or "Lowest eligible price. Ties use crew, replies and your history.")
        ..(eta and ("\nDriver reports "..d.intervals.." recent intervals. Includes your ritual. Invites and travel can add time.") or "")
    W.Enable(c.go,d~=nil)
    if previous and d and d.key~=previous.key then W.FadeIn(c) end
end

function W.DrawChoices()
    local r=Z.RideChoices(place,saved,rules)
    panel.report=r
    local empty=r.open==0
    local name=Z.doors[place] and Z.doors[place].label or place
    panel.hint:SetText(name.."   /   "..r.open..(saved and " eligible saved" or " eligible")..(r.open==1 and " driver" or " drivers"))
    panel.empty:SetShown(empty)
    panel.watch:SetShown(Z.ScanPlace(place)==place)
    local same=not empty and r.value==r.cheapest and (not (r.fastest or r.line) or (r.fastest or r.line)==r.value)
    local solo=panel.solo
    solo:SetShown(same)
    for i,c in ipairs(panel.cards) do c:SetShown(not empty and (i==1 or not same)) end
    if empty then
        panel.empty.near:SetShown(not rules)
        panel.empty.scan:ClearAllPoints()
        panel.empty.scan:SetPoint("TOPLEFT",panel.empty,"TOPLEFT",rules and 263 or 140,-214)
        local theme=Z.ThemeFor(place)
        W.Landscape(panel.empty.image,theme and theme[1] or "StampRuins")
        panel.empty.heading:SetText(r.reason)
        panel.empty.note:SetText("Check current listings, review your fare limit or set a private alert.")
        panel.summary:SetText("You control each booking.")
        return "Only fresh offers at this exact stop qualify."
    end
    panel.summary:SetText(r.measured>0 and (r.open==1 and "Recent ritual times available" or "Recent timing from "..r.measured.." of "..r.open.." drivers")
        or "Wait estimates need recent ritual times.")
    if same then
        local theme=Z.ThemeFor(place)
        local choice=solo.prefer
        if not choice or not r[choice] or choice=="line" and r.fastest then
            choice=Z.db.lowestMatch and "cheapest" or "value"
            solo.prefer=choice
        end
        paint(panel.cards[1],r.value,choice)
        W.Landscape(solo.image,theme and theme[1] or "StampRuins")
        solo.stop:SetText(name)
        solo.heading:SetText(r.open==1 and "One eligible driver" or "One driver leads every pick")
        solo.note:SetText("Choose how to find another offer if this ride falls through. You review the replacement before booking.")
        solo.source:SetText(r.fastest and "Time estimates use recent reported rituals. Group invites and travel can add time."
            or r.line and "This driver reports a queue but has no recent ritual timings."
            or "The driver has not shared a queue length or recent ritual times.")
        for i,b in ipairs(solo.buttons) do
            b.mode=i==1 and "value" or i==3 and "cheapest" or r.fastest and "fastest" or "line"
            b.label:SetText(Z.pickNames[b.mode])
            W.Paint(b,choice==b.mode)
            W.Enable(b,r[b.mode]~=nil)
        end
        return "Use Fares & limits to inspect other listings and see which drivers were skipped."
    end
    paint(panel.cards[1],r.value,"value")
    paint(panel.cards[2],r.fastest or r.line,r.fastest and "fastest" or "line")
    paint(panel.cards[3],r.cheapest,"cheapest")
    if r.value==r.cheapest or r.fastest and (r.value==r.fastest or r.cheapest==r.fastest)
        or not r.fastest and (r.value==r.line or r.cheapest==r.line) then
        return "One driver can lead several categories. Your choice also guides any replacement."
    end
    return "Review before booking. Times use driver reports and exclude invites and travel."
end
