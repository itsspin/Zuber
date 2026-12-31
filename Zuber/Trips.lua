local _, Z = ...
local W, D = Z.ui, Z.drive
local C, text, pic, button = W.c, W.Text, W.Pic, W.Button
local unpack = unpack or table.unpack
local trip, shift, setup, service
local driverPage, confirmStop = 1, 0
local stopShift,stopRows
local states = {
    requesting = {"Request sent", "Waiting for the driver to reply."},
    queued = {"In the queue", "Keep a group slot free while you wait."},
    accepted = {"Ride accepted", "Look for the driver's party invite."},
    invited = {"Invite sent", "Check the party invite in game before accepting."},
    summoning = {"Summoning", "Your driver is preparing the ritual."},
    portal = {"Ritual complete", "Waiting for the game's summon prompt. Check the summoner before accepting."},
    arrived = {"At your destination", "Check the trade partner and amount before paying."},
}

local function back()
    local picks=W.fromChoices and not Z.summary and not Z.ride
    local nearby=W.nearTarget and not Z.summary and not Z.ride
    local express=not Z.summary and not Z.ride and W.expressTarget
    W.nearTarget,W.expressTarget=nil,nil
    W.fromChoices,W.quoteRules,W.quoteMode=nil,nil,nil
    W.quote,W.suggestion,W.quoteSaved,Z.summary=nil,nil,nil,nil
    if picks then return W.BackToChoices() end
    if nearby then return W.Show("nearby") end
    if express then return W.OpenExpress(express,true) end
    W.Show("find")
end

local function courtesy(state, line, warning)
    if not Z.db.whispersOff and not Z.SendTripLine(state.d, line) then
        state.draft = line
        W.Alert(warning)
    end
end

local function booking()
    local press=trip.book.press
    trip.book.press=nil
    local subject=Z.ride or Z.summary or W.quote
    local ride=Z.ride
    -- A server update can precede both the redraw and the mouse press.
    -- Never let a visible Cancel button turn into Open trade mid-click.
    if not subject or trip.subject~=subject
        or ride and (trip.state~=ride.state or trip.fare~=ride.price or trip.landed~=ride.landed
            or ride.state=="arrived" and trip.payee~=Z.Trader(ride))
        or press and (press.subject~=subject or press.label~=trip.book.label:GetText()
            or press.state~=trip.state or press.fare~=trip.fare or press.payee~=trip.payee
            or press.landed~=trip.landed) then
        W.Draw()
        return W.Alert("Your ride changed. Check its status before continuing.")
    end
    if Z.ride then
        if GetTime() - Z.ride.at < (Z.ride.reviewedQuote and 1 or .35) then return end
        if Z.ride.state=="arrived" then
            if ride.tradeClick and GetTime()-ride.tradeClick<1 then return end
            local ok,err=Z.OpenTrade(trip.payee)
            if ok then ride.tradeClick=GetTime() else W.Alert(err) end
            return
        end
        Z.Cancel()
    elseif Z.summary then
        return back()
    else
        if W.quoteRules and not Z.AlertQuoteMatches(Z.rows[W.quote.key],W.quoteRules) then
            W.Draw()
            return W.Alert("This ride no longer matches your alert. Check other offers.")
        end
        if Z.Risk("driver",W.quote.key) then
            if W.confirmQuote~=W.quote or GetTime()-W.confirmAt>6 then
                W.confirmQuote,W.confirmAt=W.quote,GetTime()
                W.Alert("Low driver rating. Click again only if you want to proceed.")
                return W.Draw()
            elseif GetTime()-W.confirmAt<.4 then return end
        end
        if W.nearTarget then
            local ok,reason=Z.FareCheck(W.quote.price,nil,{dest=W.nearTarget,door=Z.doors[W.nearTarget]~=nil})
            if not ok then W.Draw() return W.Alert(reason) end
        end
        local confirm=W.confirmQuote==W.quote
        local ok,err = Z.Request(W.quote,confirm,W.quoteSaved,W.suggestion,W.quoteRules,W.quoteMode)
        W.confirmQuote=nil
        if ok then
            if GameTooltip:IsOwned(trip.book) then GameTooltip:Hide() end
            if confirm then
                Z.ride.reviewedQuote=true
                W.Alert("Request sent. Waiting for the driver.")
            end
            courtesy(Z.ride, Z.RequestLine(Z.ride.d), "Request sent. Chat blocked. Use Whisper to send it yourself.")
        else
            W.Alert(err)
        end
    end
    W.Draw()
end

local function confirmReceipt()
    local r = Z.ride or (Z.summary and Z.summary.trip)
    if not r or r.receipt or r.state~="arrived" or r.price<=0 then return end
    if Z.trade then return W.Alert("Wait for the trade result before recording a fare.") end
    if not r.askPaid or GetTime()-r.askPaid>5 then
        r.askPaid=GetTime()
        W.Alert("Confirm only if you have already paid "..Z.Cost(r.price).." in game.")
    elseif GetTime()-r.askPaid>=.4 then Z.Complete(r,true) end
    W.Draw()
end

local ratings={"Poor","Fair","Good","Great","Excellent"}
local function paintStars(count)
    for i,b in ipairs(trip.stars) do
        b.icon:SetTexture(W.art .. (i<=count and "StarFill" or "Star"))
        W.Paint(b,false,i<=count and C.gold or C.muted)
    end
end

local function rateDriver(n)
    local s=Z.summary
    if not s or trip.last~=s or not s.receipt or s.receipt.stars then return end
    trip.choice,trip.hover=n,nil
    local ok,err=Z.Rate(n)
    if ok then
        W.ClearAlert()
        courtesy(s, Z.thankLine, "Rating sent. Chat blocked. Use Whisper thanks to send it yourself.")
    else
        W.Alert(err or "Rating didn't send. Click a star to try again.")
    end
    W.Draw()
end

local function makeRating()
    local group=W.Group(trip,52,290,696,184)
    trip.rating=group
    trip.ask=text(group,"",0,4,696,30,18,C.white,true,"CENTER")
    trip.stars={}
    for i=1,5 do
        local n=i
        local b=button(group,202+(i-1)*60,43,52,52,"","Star",function() rateDriver(n) end,"Clear")
        b.icon:ClearAllPoints()
        W.At(b.icon,b,7,7,38,38)
        b:HookScript("OnEnter",function()
            if Z.summary and Z.summary.receipt and not Z.summary.receipt.stars then
                trip.hover=n
                paintStars(n)
                group.caption:SetText(ratings[n].."    /    Click to send "..n.." of 5")
            end
        end)
        b:HookScript("OnLeave",function()
            trip.hover=nil
            paintStars(trip.choice or 0)
            group.caption:SetText(trip.caption or "")
        end)
        trip.stars[i]=b
    end
    group.caption=text(group,"",0,104,696,24,14,C.soft,false,"CENTER")
    trip.entrance=W.Group(group,85,96,526,42)
    text(trip.entrance,"Did you land at the door?",4,0,224,42,14,C.soft,true)
    local function note(here)
        if Z.NoteEntrance(trip.last,here) then W.Draw() end
    end
    trip.here=button(trip.entrance,232,4,142,34,"At the door",nil,function() note(true) end)
    trip.walk=button(trip.entrance,384,4,142,34,"Had to walk",nil,function() note(false) end)
    W.Tip(trip.here,"Optional. Save this drop-off on your character only. Your star rating stays separate.")
    W.Tip(trip.walk,trip.here.tip)
    group.progress=text(group,"",0,141,696,27,14,C.mint,true,"CENTER")
    trip.thanks=button(trip,582,482,164,40,"Whisper thanks","Message",function()
        local s=Z.summary
        if s and s.draft then W.Chat(s.d,s.draft) end
    end)
    trip.pass=button(trip,53,482,154,40,"View pass","StarFill",function() W.Show("pass") end)
    trip.skip=button(trip,582,482,164,40,"Skip",nil,back)
end

local function drawRating(s)
    if trip.last~=s then trip.choice,trip.last,trip.hover=0,s,nil end
    local stars=s.receipt.stars
    if stars then trip.choice,trip.hover=stars,nil end
    paintStars(trip.hover or trip.choice)
    trip.heading:SetText(s.earned and Z.tiers[s.earned].." unlocked" or "Ride complete")
    trip.subtitle:SetText(s.text)
    trip.ask:SetText(stars and "Thanks for rating your driver!" or "How was your summon?")
    trip.caption=stars and ("Rating sent    /    "..stars.." of 5")
        or trip.choice>0 and "Rating not sent. Click a star to try again."
        or "Click a star to send your rating immediately"
    if not trip.hover or trip.choice>0 then trip.rating.caption:SetText(trip.caption) end
    local ask=stars and s.d.door and s.receipt.atDoor==nil
    trip.entrance:SetShown(not not ask)
    trip.rating.caption:SetShown(not ask)
    if stars and s.d.door and s.receipt.atDoor~=nil then
        trip.caption="Rating sent    /    "..(s.receipt.atDoor and "At the door" or "Had to walk").." saved privately"
        trip.rating.caption:SetText(trip.caption)
    end
    local n=Z.db.pass.count
    local level=Z.Tier(n)
    local goal=({3,10,25})[level+1]
    local progress=goal and (goal-n).." to "..Z.tiers[level+1] or "Gold Pass"
    trip.rating.progress:SetText(n..(n==1 and " trip" or " trips").."    /    "..progress)
    local badge=Z.StampNote(s.receipt)
    if badge then trip.rating.progress:SetText(badge.."    /    "..progress) end
    trip.skip.label:SetText(stars and "Find a ride" or "Skip")
    trip.skip:SetPoint("TOPLEFT",trip,"TOPLEFT",s.draft and 406 or 582,-482)
    trip.skip.style=stars and "Primary" or "Button"
    W.Paint(trip.skip)
end

local rideSteps={requesting=1,queued=1,accepted=2,invited=2,summoning=3,portal=3,arrived=3}
local function progress(r)
    local steps=trip.steps
    steps:SetShown(r~=nil)
    if not r then steps.stage=nil return end
    local stage=r.landed and 4 or r.summonAt and 3 or rideSteps[r.state] or 1
    if stage==steps.stage then return end
    steps.stage=stage
    for i=1,4 do
        local active=i==stage
        steps[i].label:SetTextColor(unpack(active and C.white or i<stage and C.mint or C.muted))
        W.Fill(steps[i].meter,i<=stage and 1 or 0,active and C.lilac or C.mint)
    end
end

local function buildTrip(root)
    trip = W.Group(root,0,0,800,616)
    W.trip = trip
    trip.heading = text(trip,"",27,79,440,40,28,C.white,true)
    trip.subtitle = text(trip,"",28,123,442,30,14,C.soft)
    trip.steps=W.Group(trip,28,146,460,32)
    trip.track=button(trip,468,93,94,35,"Track","Clock",function()
        if Z.ride and Z.ride.d==trip.d then W.TrackRide() end
    end)
    W.Tip(trip.track,"Follow this ride in a small draggable card. Type /zub track to open it again.")
    for i,label in ipairs({"Request","Invite","Ritual","Trade"}) do
        local x=(i-1)*114
        trip.steps[i]={label=text(trip.steps,label,x,0,106,21,12,C.muted,true),
            meter=W.Meter(trip.steps,x,24,106,4)}
    end
    pic(trip,"Sheet",24,183,752,375,nil,"BACKGROUND")
    trip.photo = pic(trip,"Town",52,211,100,70)
    trip.dest = text(trip,"",172,213,406,31,20,C.white,true)
    trip.driver = text(trip,"",172,249,406,25,15,C.soft)
    trip.score=W.ScoreBar(trip,646,253,17,20)
    trip.score:Hide()
    trip.price = text(trip,"",583,218,160,52,19,C.gold,true,"RIGHT")
    trip.detail = text(trip,"",54,301,692,24,14,C.soft)
    trip.location = text(trip,"",54,333,692,24,14,C.muted)
    local line=W.Group(trip,52,296,696,70)
    trip.line=line
    pic(line,"SpotActive",0,0,696,70,nil,"BACKGROUND")
    pic(line,"Signal",19,22,26,26,C.mint)
    line.head=text(line,"",61,9,382,26,16,C.white,true)
    line.note=text(line,"",61,36,401,24,12,C.soft)
    line.crew=text(line,"",468,9,205,26,15,C.mint,true,"RIGHT")
    line.age=text(line,"",468,36,205,24,12,C.muted,false,"RIGHT")
    line:Hide()
    trip.info = text(trip,"",54,372,692,52,15,C.mint,true)
    trip.info:SetWordWrap(true)
    trip.safety = text(trip,"Verify the destination in game. You control invites, summons and payment.",
        54,429,692,26,13,C.muted)
    trip.alternative=W.BuildPick(trip,53,367,693)
    trip.back = button(trip,53,482,115,40,"Back","Prev",function()
        if Z.ride then W.Show("find") else back() end
    end)
    W.Tip(trip.back,"Browse listings without cancelling an active ride.")
    trip.cancel = button(trip,351,482,87,40,"Cancel",nil,function()
        if Z.ride and not Z.trade then Z.Cancel() W.Draw() end
    end)
    W.Paint(trip.cancel,false,C.red)
    trip.compare=button(trip,351,482,87,40,"Compare",nil,function() W.OpenCompare(trip.d) end)
    W.Tip(trip.compare,"See why drivers qualify, compare offers and set your private fare limit.")
    trip.check = button(trip,181,482,162,40,"Check driver","Refresh",function()
        local ok,err=Z.CheckListing(trip.d,true)
        W.Alert(ok and "Asked this driver for a fresh listing." or err or "This listing is no longer available.")
        W.Draw()
    end)
    trip.manual = button(trip,181,482,164,40,"I already paid",nil,confirmReceipt)
    W.Tip(trip.manual,"Use only after paying, if the game did not report the trade.")
    trip.chat = button(trip,449,482,121,40,"Whisper","Message",function()
        local r=Z.ride
        if r and r.d~=trip.d then return end
        W.Chat(trip.d, r and not Z.db.whispersOff and (r.state=="requesting" and r.draft or Z.CheckInLine(r)))
    end)
    W.Tip(trip.chat)
    trip.book = button(trip,582,482,164,40,"Send request",nil,booking,"Primary",13)
    trip.book:HookScript("OnMouseDown",function(b)
        b.press={subject=trip.subject,state=trip.state,fare=trip.fare,payee=trip.payee,
            landed=trip.landed,label=b.label:GetText()}
    end)
    trip.book:HookScript("OnHide",function(b) b.press=nil end)
    W.Tip(trip.book)
    makeRating()
end

local function drawLine(line)
    local bar=trip.line
    trip.detail:Hide()
    trip.location:Hide()
    bar:Show()
    if bar.ahead~=line.ahead or bar.reason~=line.reason then
        bar.ahead,bar.reason=line.ahead,line.reason
        W.FadeIn(bar)
    end
    local atFront=line.ahead==0
    bar.head:SetText(atFront and "First in line" or line.ahead..(line.ahead==1 and " rider ahead" or " riders ahead"))
    local reason=line.reason
    local label=reason=="stock" and "Waiting for a soul shard" or reason=="crew" and "Gathering the crew"
        or reason=="combat" and "Driver in combat" or "Crew in position"
    if line.low then
        local range=line.low==line.high and Z.Age(line.low) or Z.Age(line.low).." to "..Z.Age(line.high)
        label="Estimated wait  "..range.."    /    Recent rituals"
    end
    bar.note:SetText(label)
    bar.crew:SetText(line.helpers.." / 2 helpers")
    bar.crew:SetTextColor(unpack(line.helpers==2 and C.mint or C.gold))
    local age=GetTime()-line.at
    bar.age:SetText(age<2 and "Driver update just now" or "Driver update "..Z.Age(age).." ago")
    if reason=="crew" then return "Your driver needs two nearby helpers before the ritual can begin." end
    if reason=="stock" then return "Your driver needs another shard. Your place in line is saved." end
    if reason=="combat" then return "Waiting for your driver to leave combat." end
    return atFront and "Stay ready for the in-game summon prompt." or "Stay in the group. Your driver will start the ritual when it's your turn."
end

function W.DrawTrip()
    local r, s = Z.ride, Z.summary
    local d = (r or s or {}).d or W.quote
    if not d then return end
    trip.d = d
    trip.track:SetShown(W.CanTrack(r) or false)
    progress(r)
    local phase = r and states[r.state]
    local fare = (r or s or d).price
    trip.subject,trip.state,trip.fare,trip.landed,trip.payee=r or s or d,r and r.state,fare,r and r.landed,nil
    trip.heading:SetText(phase and phase[1] or s and "Trip ended" or "Review your ride")
    trip.subtitle:SetText(phase and ("Elapsed   " .. Z.Age(GetTime()-r.at)) or s and "Trip summary" or "Confirm the details before requesting.")
    trip.subtitle:SetPoint("TOPLEFT",trip,"TOPLEFT",28,r and -115 or -123)
    trip.dest:SetText(d.door and Z.doors[d.dest].label or d.dest)
    trip.price:SetText(Z.Cost(fare))
    local receipt=s and s.receipt
    local label,rating
    if receipt or (r and r.landed) then
        label,rating=Z.ArrivalScore(d)
        trip.driver:SetTextColor(unpack(C.soft))
    end
    trip.driver:SetText(label and (d.name.."    /    "..label) or d.name)
    -- Put the stars under the fare so longer surnames have space for the source.
    trip.score:SetShown(rating~=nil)
    trip.driver:SetWidth(rating and 462 or 406)
    trip.price:SetHeight(rating and 26 or 52)
    if rating then W.PaintScore(trip.score,rating) end
    W.ArrivalAccent(trip,d,receipt or (r and r.landed))
    trip.rating:SetShown(receipt~=nil)
    trip.pass:SetShown(receipt~=nil)
    trip.skip:SetShown(receipt~=nil)
    trip.thanks:SetShown(receipt and s.draft~=nil or false)
    trip.chat:SetShown(not receipt)
    local draft=not Z.db.whispersOff and Z.CheckInLine(r)
    trip.chat.label:SetText(draft and "Check in" or "Whisper")
    trip.chat.tip=draft and ("Edit before sending.\n"..draft) or "Open a whisper to this driver."
    trip.book:SetShown(not receipt)
    trip.detail:SetShown(not receipt)
    trip.location:SetShown(not receipt)
    if not Z.RitualStatus(r) or r.noPrompt then trip.line:Hide() end
    trip.info:SetShown(not receipt)
    trip.safety:SetShown(not receipt)
    trip.back:Hide()
    trip.cancel:Hide()
    trip.compare:Hide()
    trip.check:Hide()
    trip.manual:Hide()
    if receipt or r then trip.alternative:Hide() end
    if receipt then
        drawRating(s)
        if receipt.stars and d.door and receipt.atDoor==nil then
            return "Optional drop-off note. Only you can see it. Your rating is already sent."
        end
        if not receipt.stars and not Z.db.whispersOff then
            return "Rating your driver also whispers  " .. Z.thankLine
        end
        return "Your latest 20 trips are saved on your Zuber Pass."
    end
    local crew = d.team and (d.team .. " in crew") or "Crew unknown"
    local seats = d.seats and ("    /    " .. d.seats .. " open seats") or ""
    local avg = d.avg and ("    /    " .. Z.Age(d.avg) .. " average") or ""
    trip.detail:SetText(crew .. seats .. avg .. (d.danger and "    /    PvP reported" or ""))
    local coords = d.x and d.y and string.format("    /    %.1f, %.1f", d.x / 10, d.y / 10) or ""
    local world = d.world ~= "" and "    /    "..Z.worldNames[d.world:byte()-63] or ""
    trip.location:SetText((Z.MapName(d.map) or (d.region ~= "" and d.region or d.dest)) .. coords .. world)
    local latest = Z.rows[d.key]
    local conflict=not r and not s and Z.RideConflict()
    local score,risk
    if not r and not s then score,risk=Z.ReviewInfo("driver",latest or d) end
    if score then
        trip.driver:SetText(d.name.."    /    "..score)
    end
    trip.driver:SetTextColor(unpack(risk and C.red or C.soft))
    trip.safety:SetText(risk and "Low driver rating. Check the score before you request this ride."
        or "Verify the destination in game. You control invites, summons and payment.")
    trip.safety:SetTextColor(unpack(risk and C.red or C.muted))
    local available = not r and not s and Z.QuoteValid(d,W.suggestion)
    local changed=not r and not s and available and W.quoteRules and not Z.AlertQuoteMatches(latest,W.quoteRules)
    local affordable,warning,issue=true
    if not r and not s and available then affordable,warning,issue=Z.FareCheck(fare,nil,latest) end
    local nearby=not r and not s and W.nearTarget
    if nearby and affordable and available then
        local cap=Z.RouteLimit({dest=nearby,door=Z.doors[nearby]~=nil})
        if cap and fare>cap then affordable,warning,issue=false,"Over the remaining budget for "..nearby..".","route" end
    end
    local wait=not r and not s and available and Z.NeedsReply(latest)
    local pickChanged=not r and not s and available and not Z.PickCurrent(latest,d,W.quoteMode)
    local offer=s and s.fallback and s
    if not r and not s and (not available or pickChanged) and not conflict and not Z.drive.active and Z.Available(d) then
        local exclude=Z.MatchExclusions(d.dest) or {}
        exclude[d.key]=true
        offer={quote=d,fallback=exclude,saved=W.quoteSaved,mode=W.quoteMode,rules=W.quoteRules,
            text=pickChanged and "Queue or timing changed. Check the latest offers." or "Check current availability and fares before requesting."}
    end
    if offer then
        trip.heading:SetText(s and "Ride unavailable" or "Offer changed")
        trip.subtitle:SetText(s and "No new request has been sent." or "This quote is no longer current.")
        trip.detail:SetText(offer.text)
        trip.detail:SetTextColor(unpack(C.gold))
        trip.location:SetText("Other options for "..d.dest)
        trip.info:Hide()
        trip.chat:Hide()
        W.DrawPick(trip.alternative,d.dest,offer.saved,offer)
        local pick=trip.alternative.d
        local delta=pick and pick.price-fare
        trip.safety:SetText(delta and ((delta==0 and "Same fare" or Z.Cost(math.abs(delta))..(delta<0 and " less" or " more"))
            .."   /   Review the driver before requesting.") or "Review availability and fare before requesting another ride.")
        if pickChanged then available=false end
    else
        trip.alternative:Hide()
        trip.detail:SetTextColor(unpack(C.soft))
    end
    if not r and not s and available then
        trip.compare:Show()
        if W.suggestion then trip.heading:SetText("Review your match") end
        if W.quoteMode then trip.heading:SetText("Review   /   "..Z.pickNames[W.quoteMode]) end
        local health=Z.ListingHealth(latest)
        local seen=Z.Age(GetTime()-latest.seen)
        trip.check:Show()
        W.Enable(trip.check,health~="checking" and not Z.drive.active)
        trip.check.label:SetText(health=="checking" and "Checking..." or "Check driver")
        trip.subtitle:SetText(health=="checking" and "Checking for a fresh reply from this driver..."
            or health=="direct" and "Driver replied "..Z.Age(GetTime()-latest.directAt).." ago"
            or health=="stale" and "Last ad "..seen.." ago. Availability unconfirmed."
            or health=="unknown" and (Z.World()=="" and "Realm unknown. Check your realm in Settings." or "Driver's realm unconfirmed. Check before booking.")
            or "Last ad "..seen.." ago. Confirm the details below.")
        trip.subtitle:SetTextColor(unpack((health=="stale" or health=="unknown") and C.gold or C.soft))
    else trip.subtitle:SetTextColor(unpack(C.soft)) end
    local info
    if s then
        info = s.text
        if s.reviewOnly then
            trip.heading:SetText("Check your payment")
            trip.subtitle:SetText("Confirm only if you already paid this fare.")
            trip.safety:SetText("Use your trade history or ask your driver before trading again.")
        end
    elseif r and r.state=="arrived" then
        local key,name=Z.Trader(r)
        trip.payee=key
        if r.landed then
            info="Trade "..Z.Cost(r.price).." with "..name..". Enter the agreed fare in game."
        else
            trip.heading:SetText("Check your arrival")
            info="The driver reported arrival. Verify your location and "..name.." before trading."
        end
    elseif r and r.lostAt then
        trip.heading:SetText("Checking group")
        info="The driver left your roster. Waiting for the group to update."
    elseif r and r.acceptedSummon then
        trip.heading:SetText("Summon accepted")
        info="Waiting for arrival at "..d.dest.."."
    elseif r and r.summonAt then
        trip.heading:SetText("Summon ready")
        info="Check the in-game prompt from "..(r.summonerName or d.name).." before accepting."
    elseif r and r.noPrompt then
        trip.heading:SetText("No summon yet")
        info=(r.told and "Driver alerted. " or "").."Whisper the driver to check the ritual or ask for another summon."
    elseif r and r.state=="invited" and r.joined then
        trip.heading:SetText("In the group")
        local line=Z.RitualStatus(r)
        if line then
            info=drawLine(line)
            trip.safety:SetText("Queue order can change. Only accept a summon after checking the destination.")
        elseif r.lineSeq then
            info="Queue update overdue. Whisper your driver to check your place in line."
        else
            info=GetTime()-(r.joinedAt or r.changed)>=30 and "Still waiting for the ritual. Whisper the driver to check your place in line."
                or "Waiting for "..d.name.." to start the ritual."
        end
    elseif draft then
        info="Still waiting for an invite? Check in opens a whisper you can edit."
    elseif phase then
        info = (r.position and "No. "..r.position.." in line.  " or "") .. phase[2]
        if r.eta and r.eta > 0 then info = info .. "  Estimated wait " .. Z.Age(r.eta) .. "." end
    elseif conflict then
        info=Z.conflictMessage
    elseif changed then
        info="This ride no longer matches your alert. Go back to compare current offers."
    elseif not available and Z.Visible(latest) and Z.Available(latest) then
        info = "The listing changed. Go back to review the new destination and fare."
    elseif not available then
        info = "This driver is unavailable. Go back to check other options."
    elseif Z.drive.active then
        info = "End your shift to book a ride."
    else
        local market=W.QuoteMarket(latest)
        local queue=latest.queue or 0
        if W.quoteRules then
            trip.detail:SetText((latest.team and latest.team.." in crew" or "Crew unknown")
                .."    /    "..(latest.queueKnown and queue.." ahead" or "Queue unknown").."    /    Meets your alert")
        end
        info = (queue>0 and not W.quoteRules and not (W.quoteMode and Z.WaitRange(latest)) and queue.." ahead.  " or "") .. "Request a summon to " .. d.dest .. " for " .. Z.Cost(fare) .. "?"
        if market then trip.location:SetText(trip.location:GetText().."    /    "..market) end
        local history=Z.Reliability(d.key)
        if history and not risk then trip.safety:SetText("With you    /    "..history) end
        local verified=Z.VerifiedTrips(d)
        local proof=verified..(verified==1 and " verified trip" or " verified trips").." with you"
        if verified>0 and not risk then
            trip.safety:SetText(proof.."   /   Confirm the destination in game.")
        end
        local eta=Z.WaitText(latest)
        if eta and W.quoteMode then
            trip.detail:SetText(latest.queue.." ahead   /   "..latest.team.." in crew   /   Estimated ritual   "..eta)
        end
        if d.door then
            info="Driver confirmed "..Z.doors[d.dest].label..". Request a summon for "..Z.Cost(fare).."?"
            if not risk then
                local entrance=Z.EntranceHistory(d)
                trip.safety:SetText(verified>0 and (proof.."   /   "..(entrance or "Confirm the entrance in game."))
                    or entrance or "This entrance was specified by the driver. Confirm the spot in game.")
            end
        elseif W.requestedDoor then
            info="Area only. This driver has not confirmed "..W.requestedDoor.label..". You may need to walk."
            if not risk then trip.safety:SetText("Whisper to check the drop-off before you book.") end
        end
    end
    if nearby and available and not changed and not conflict and not wait and affordable then
        trip.heading:SetText("Nearby drop-off")
        info="Land at "..d.dest.." for "..Z.Cost(fare)..". Continue to "..nearby.." on your own."
    end
    if wait and not conflict then
        info="Waiting for a fresh offer. Check the driver or choose another listing."
    elseif warning and not conflict then
        if not affordable then info=warning elseif not risk then trip.safety:SetText(warning) end
    end
    trip.info:SetText(info)
    local area=nearby or (not r and not s and W.requestedDoor and not d.door)
    trip.info:SetTextColor(unpack((not affordable or area or wait or conflict or (r and (r.noPrompt or r.lostAt))) and C.gold or C.mint))
    local tripRef=r or (s and s.trip)
    local arrived = tripRef and tripRef.state=="arrived"
    trip.back:SetShown(not s)
    trip.cancel:SetShown(r and arrived or false)
    W.Enable(trip.chat,r or s or available)
    if arrived and tripRef.price>0 then
        trip.manual:Show()
        local confirm=tripRef.askPaid and GetTime()-tripRef.askPaid<5
        trip.manual.label:SetText(confirm and "Confirm paid" or "I already paid")
    end
    trip.book.style = ((r and not arrived) or (s and s.fallback)) and "Button" or "Primary"
    trip.book.label:SetText(r and (arrived and "Open trade" or "Cancel request") or s and "Find a ride" or area and "Request area ride" or "Send request")
    if risk then
        trip.book.style="Button"
        trip.book.label:SetText(W.confirmQuote==d and GetTime()-W.confirmAt<=6 and "Confirm request" or "Request anyway")
    end
    if wait then trip.book.style="Button" trip.book.label:SetText("Awaiting reply") end
    if not affordable and not wait then trip.book.label:SetText(issue=="short" and "Short on gold" or "Over limit") end
    if changed then
        trip.info:SetTextColor(unpack(C.gold))
        trip.book.label:SetText("Offer changed")
    end
    W.Enable(trip.book, r or s or (available and affordable and not changed and not wait and not Z.drive.active and not conflict))
    if risk or (r and not arrived) then W.Paint(trip.book,false,C.red) else W.Paint(trip.book) end
    trip.book.tip=nil
    if not r and not s and trip.book:IsEnabled() and not Z.db.whispersOff then
        trip.book.tip=Z.RequestLine(d)
        return "Booking also whispers your driver. Hover over the button to preview."
    end
    if r and r.restored then return "Ride restored. No new booking was sent." end
    if s and s.reviewOnly then return "This trip is waiting for your payment review." end
    if s and s.fallback then return "Instant Match skips drivers who just missed your request." end
    return r and "Back keeps your ride active. Select My ride to return." or "Only contact drivers you trust."
end

local nextStep = {
    pending={"Accept","accept"}, accepted={"Invite","invite"}, invited={"Mark casting","summoning"},
    summoning={"Portal up","portal"}, portal={"Arrived","arrived"}, arrived={"Finish","done"},
}

local function act(row, action)
    if not row or not action then return end
    if row.state ~= "pending" and GetTime()-row.since < .35 then return end
    local ok,err = Z.DriverAction(row,action)
    if not ok then W.Alert(err) end
    W.Draw()
end

-- WoW can reorder the queue between mouse-down and mouse-up. Capture the
-- displayed action as well as the identity so Cancel cannot become Trade.
local function guardQueue(f,b)
    local click=b:GetScript("OnClick")
    b:HookScript("OnMouseDown",function()
        b.pressed,b.stateAtPress,b.caption=f.row,f.shownState,b.label:GetText()
    end)
    b:SetScript("OnClick",function()
        local pressed=b.pressed
        b.pressed=nil
        local risk=f.row and f.row.state=="pending" and Z.Risk("rider",f.row.key,nil,nil,nil,f.row)
        if not f.row or not f.row.live or f.row.state~=f.shownState
            or (risk and b==f.step and not f.warned) or (pressed and (pressed~=f.row
            or f.row.state~=b.stateAtPress or b.label:GetText()~=b.caption)) then
            W.Draw()
            return W.Alert("The queue changed. Check the rider and try again.")
        end
        click()
    end)
end

local function buildQueueRow(n)
    local f = W.Group(service,24,248+(n-1)*62,752,57)
    f.surface=pic(f,"Surface",0,0,752,57,nil,"BACKGROUND")
    f.mark=pic(f,"Dot",8,25,8,8,C.mint)
    f.nameText = text(f,"",22,5,265,24,15,C.white,true)
    f.age = text(f,"",22,29,265,21,13,C.muted)
    f.state = text(f,"",290,8,135,42,14,C.mint,true)
    f.chat = button(f,427,12,34,34,"","Message",function() W.Chat(f.row) end,"Icon")
    W.Tip(f.chat,"Whisper this rider")
    f.remove = button(f,474,12,112,34,"Decline",nil,function()
        if f.row and f.row.state=="arrived" then
            local ok,err=Z.OpenTrade(f.row.key)
            if not ok then W.Alert(err) end
        else act(f.row,"decline") end
    end)
    W.Paint(f.remove,false,C.red)
    f.step = button(f,600,12,135,34,"Accept",nil,function() act(f.row,f.action) end,"Primary")
    W.Tip(f.step)
    guardQueue(f,f.step)
    guardQueue(f,f.remove)
    guardQueue(f,f.chat)
    return f
end

local function findJob(self)
    local row,_,index=Z.Dispatch()
    local down=self.down
    self.down=nil
    if not row or row~=service.card.row or down and down~=row then
        W.Draw()
        return W.Alert("The next rider changed. Check the highlighted job.")
    end
    driverPage=math.ceil(index/5)
    W.Draw()
    W.FadeIn(service.rows[(index-1)%5+1])
end

local function buildDispatch()
    local f=W.Group(service,24,79,400,78)
    service.card,service.jobs=f,{}
    pic(f,"SpotActive",0,0,400,78,nil,"BACKGROUND")
    f.action=text(f,"",17,5,228,21,13,C.mint,true)
    f.crew=text(f,"",249,5,134,21,12,C.soft,true,"RIGHT")
    f.name=text(f,"",17,24,264,29,19,C.white,true)
    f.context=text(f,"",17,51,366,21,12,C.soft)
    f.jump=button(f,284,25,102,28,"Show #6","Next",findJob)
    W.Tip(f.jump,"Show the rider's page. Your target stays unchanged.")
    f.jump:HookScript("OnMouseDown",function(self) self.down=f.row end)
    f.jump:HookScript("OnHide",function(self) self.down=nil end)
    f.number=text(f,"",288,26,95,26,14,C.soft,true,"RIGHT")
    service.scout=button(service,528,123,34,34,"","Signal",W.OpenScout,"Icon")
    W.Tip(service.scout,"Scout spots without changing your active listing.")
    service.hq=button(service,432,123,90,34,"Earnings",nil,W.OpenHQ)
    W.Tip(service.hq,"This shift's receipts, time open and tips.")
end

local function drawDispatch(n)
    local f=service.card
    local occupied=n>0
    f:SetShown(occupied)
    service.hq:SetShown(occupied)
    service.scout:SetShown(occupied)
    shift.hq:SetShown(not occupied)
    shift.scout:SetShown(not occupied)
    shift.title:SetShown(not occupied)
    shift.subtitle:SetShown(not occupied)
    if not occupied then f.row=nil return end
    local row,action,index,job=Z.Dispatch(service.jobs)
    f.row=row
    local offPage=index and math.ceil(index/5)~=driverPage
    f.action:SetText(action:upper())
    f.action:SetTextColor(unpack(job and C[job.tone] or C.mint))
    f.name:SetText(row and row.name or "Trade in progress")
    local helpers=math.max(0,(D.crew or 1)-1)
    f.crew:SetText(helpers.." / 2 helpers")
    f.crew:SetTextColor(unpack(helpers==2 and C.mint or C.gold))
    f.context:SetText(shift.subtitle:GetText())
    f.jump:SetShown(not not offPage)
    f.number:SetShown(index~=nil and not offPage)
    if offPage then f.jump.label:SetText("Show #"..index)
    elseif index then f.number:SetText("#"..index.." of "..n) end
    return row,job
end

local function myZone()
    local map = C_Map and C_Map.GetBestMapForUnit and Z.Public(C_Map.GetBestMapForUnit("player"))
    return Z.MapName(map) or Z.Public(GetRealZoneText()) or ""
end

local function currentSpot()
    setup.zone = myZone()
    setup.dest:SetText(setup.zone)
    setup.dest:ClearFocus()
end

local function begin()
    setup.dest:ClearFocus()
    setup.fare:ClearFocus()
    if setup.zone ~= myZone() then
        currentSpot()
        return W.Alert("Your zone changed. Check the updated destination before going live.")
    end
    local value = Z.Trim(setup.fare:GetText())
    if not value:match("^%d+$") and not value:match("^%d+%.%d%d?$") then
        return W.Alert("Enter a gold amount with up to two decimal places, like 1.50.")
    end
    local copper = math.floor(tonumber(value)*10000+.5)
    local ok,err = Z.StartDrive(setup.dest:GetText(),copper,setup.confirmed)
    if not ok then return W.Alert(err) end
    setup.confirmed=nil
    Z.char.fare, driverPage, confirmStop = value, 1, 0
    W.Draw()
end

local function stopConfirmed()
    if confirmStop<=GetTime() or stopShift~=D.shift or not stopRows or #D.queue~=#stopRows then return false end
    for i,row in ipairs(D.queue) do if stopRows[i]~=row then return false end end
    return true
end

local function stop()
    if #D.queue > 0 and not stopConfirmed() then
        stopShift,stopRows=D.shift,{unpack(D.queue)}
        confirmStop = GetTime()+5
        W.Alert("Click again to end the shift and decline all remaining riders.")
    else
        confirmStop,stopShift,stopRows=0,nil,nil
        Z.StopDrive()
    end
    W.Draw()
end

local function toggleInvite()
    Z.char.autoInvite = not Z.char.autoInvite
    W.Draw()
end

local function buildStock(parent,x,y,width)
    local f=W.Group(parent,x,y,width,39)
    pic(f,"Field",0,0,width,39,nil,"BACKGROUND")
    f.bags=text(f,"",16,0,230,39,14,C.lilac,true)
    f.reserve=text(f,"",width/2-58,0,116,39,13,C.soft,true,"CENTER")
    f.spare=text(f,"",width-246,0,230,39,13,C.mint,true,"RIGHT")
    local function adjust(delta)
        local _,reserve=Z.ShardStatus()
        Z.SetShardReserve(reserve+delta)
        W.Draw()
    end
    f.less=button(f,width/2-92,3,33,33,"","Minus",function() adjust(-1) end,"Icon")
    f.more=button(f,width/2+59,3,33,33,"","Plus",function() adjust(1) end,"Icon")
    W.Tip(f.less,"Release one personal shard for new requests. Intake resumes automatically when you have enough.")
    W.Tip(f.more,"Keep one more shard for yourself. Each rider already in line keeps their shard until the portal opens.")
    return f
end

local function drawStock(f)
    local n,reserve,held,spare=Z.ShardStatus()
    f.bags:SetText("Soul Shards    /    "..(n or "Unknown"))
    f.reserve:SetText("Reserve  "..reserve)
    f.spare:SetText((held>0 and held.." held    /    " or "")..(spare and spare.." available" or "Check bags"))
    f.spare:SetTextColor(unpack(spare and spare>0 and C.mint or C.gold))
    W.Enable(f.less,reserve>0)
    W.Enable(f.more,reserve<99)
    return spare==0 or (not n and reserve>0)
end

local function buildShift(root)
    shift = W.Group(root,0,0,800,616)
    W.shift = shift
    shift.title = text(shift,"",27,79,454,40,28,C.white,true)
    shift.subtitle = text(shift,"",28,123,397,30,14,C.soft)
    shift.hq=button(shift,432,123,130,34,"Earnings",nil,W.OpenHQ)
    W.Tip(shift.hq,"See earnings, tips, repeat riders and optional clicker splits.")
    shift.log = button(shift,432,83,130,34,"Ride log",nil,function() W.OpenLog() end)
    shift.studio=button(shift,679,123,97,34,"Studio","Wheel",function() W.OpenStudio() end)
    W.Paint(shift.studio,false,C.mint)
    W.Tip(shift.studio,"Compact driver view with your next rider, earnings and recent calls. Type /zub studio.")
    shift.scout = button(shift,288,83,137,34,"Scout spots","Signal",W.OpenScout)
    W.Tip(shift.scout,"Compare recent queues, open drivers and fares before you move. Tracking a spot never changes your listing.")
    W.Tip(shift.log,"Rate riders, review fares and manage your private blocklist.")
    setup = W.Group(shift,24,183,752,375)
    W.setup = setup
    pic(setup,"Sheet",0,0,752,375,nil,"BACKGROUND")
    text(setup,"Summon spot",30,24,285,27,15,C.white,true)
    text(setup,"Fare in gold",509,24,106,27,14,C.white,true)
    setup.dest = W.Input(setup,30,61,321,"Destination",32)
    button(setup,363,63,123,38,"Use zone","Pin",currentSpot)
    setup.fare = W.Input(setup,509,61,213,"1.50",7)
    setup.fare:SetText(type(Z.char.fare)=="string" and Z.char.fare or "1.00")
    currentSpot()
    W.BuildGuide(setup)
    setup.crew=text(setup,"",30,209,257,25,14,C.white,true)
    setup.hint=text(setup,"",30,232,257,24,13,C.muted)
    setup.guard=button(setup,295,215,190,39,"Require crew",nil,function()
        Z.char.requireCrew=not Z.char.requireCrew
        W.Draw()
    end)
    W.Tip(setup.guard,"Require two helpers from the start. Auto-pause otherwise arms once both helpers are present. Riders never count as helpers.")
    setup.door=button(setup,295,215,190,39,"At entrance",nil,function()
        if not Z.doors[Z.PlaceInfo(Z.Trim(setup.dest:GetText()))] then return end
        setup.confirmed=not setup.confirmed
        W.Draw()
    end)
    W.Tip(setup.door,"Confirm only when standing at this exact entrance. An entrance listing stays paused until two helpers are present.")
    setup.dest:HookScript("OnTextChanged",function()
        setup.confirmed=nil
        if W.view=="drive" and setup.note and not D.active then W.DrawCrew() end
    end)
    setup.auto=button(setup,509,215,213,39,"Auto-invite on","Users",toggleInvite)
    W.Tip(setup.auto,"Automatically accept and invite matching riders when there is room. Low ratings still need your review.")
    setup.stock=buildStock(setup,28,264,696)
    setup.note = text(setup,"",30,314,495,41,13,C.muted)
    setup.start = button(setup,550,314,172,41,"Go live",nil,begin,"Primary",14)
    service = W.Group(shift,0,0,800,616)
    W.service = service
    buildDispatch()
    service.stock=buildStock(service,24,162,752)
    service.label = text(service,"",26,207,159,34,16,C.white,true)
    service.auto=button(service,189,207,151,34,"Auto-invite on","Users",toggleInvite)
    service.wind=button(service,348,207,128,34,"Finish queue",nil,function()
        confirmStop=0
        Z.SetWindDown(not D.winding)
        W.Draw()
    end)
    W.Tip(service.wind,"Stop new requests and end the shift after the last rider finishes. Reopen at any time before then.")
    service.stop = button(service,631,207,145,34,"End shift",nil,stop)
    W.Paint(service.stop,false,C.red)
    service.prev = button(service,486,207,34,34,"","Prev",function() W.QueuePage(-1) end,"Icon")
    service.next = button(service,585,207,34,34,"","Next",function() W.QueuePage(1) end,"Icon")
    service.page = text(service,"",522,207,61,34,13,C.soft,true,"CENTER")
    service.empty = text(service,"Waiting for your first rider",24,281,752,65,18,C.soft,true,"CENTER")
    service.lead = text(service,"",24,347,752,33,14,C.mint,true,"CENTER")
    service.rows = {}
    for i=1,5 do service.rows[i] = buildQueueRow(i) end
end

function W.ShowRider(row)
    for i,r in ipairs(D.queue) do
        if r==row then
            driverPage=math.ceil(i/5)
            W.Show("drive")
            W.FadeIn(service.rows[(i-1)%5+1])
            return
        end
    end
    W.Show("drive")
end

function W.QueuePage(delta)
    driverPage = math.max(1,driverPage+delta)
    W.Draw()
end

function W.DrawCrew()
    local door=Z.doors[Z.PlaceInfo(Z.Trim(setup.dest:GetText()))]
    setup.door:SetShown(door~=nil)
    setup.guard:SetShown(not door)
    local ready=Z.CrewSize()
    setup.crew:SetText("Ritual crew    /    "..ready.." of 3")
    setup.crew:SetTextColor(unpack(ready==3 and C.mint or C.soft))
    setup.hint:SetText(door and door.label or "Two nearby helpers needed")
    if door then
        setup.door.label:SetText(setup.confirmed and "At the door" or "Confirm entrance")
        W.Paint(setup.door,setup.confirmed)
    else
        setup.guard.label:SetText(Z.char.requireCrew and "Require full crew" or "Auto-pause")
        W.Paint(setup.guard,Z.char.requireCrew)
    end
end

function W.DrawShift()
    shift.studio:SetShown(D.active or Z.Public(select(2,UnitClass("player")))=="WARLOCK")
    local unrated=0
    for _,e in ipairs(Z.char.fares) do if not e.stars then unrated=unrated+1 end end
    shift.log.label:SetText(unrated>0 and ("Ride log  ("..unrated..")") or "Ride log")
    W.Paint(shift.log,unrated>0)
    setup:SetShown(not D.active)
    service:SetShown(D.active)
    local toggle=D.active and service.auto or setup.auto
    toggle.label:SetText(Z.char.autoInvite and "Auto-invite on" or "Auto-invite off")
    W.Paint(toggle,Z.char.autoInvite)
    if not D.active then
        drawDispatch(0)
        if not setup.dest:HasFocus() and setup.zone ~= myZone() then currentSpot() end
        W.DrawGuide()
        W.DrawCrew()
        local low=drawStock(setup.stock)
        setup.start.label:SetText(low and "Start paused" or "Go live")
        shift.title:SetText("Offer a ride")
        shift.subtitle:SetText(W.TrackingLine() or "Set your destination and fare.")
        local eligible = Z.Public(select(2,UnitClass("player")))=="WARLOCK"
        local fare=Z.ParseGold(setup.fare:GetText())
        local note = not eligible and "Only Warlocks can offer summons." or Z.ride and "Finish your ride first."
            or Z.net.ready==0 and "Connecting to a summon channel..."
            or low and "Requests wait until you have a shard above your reserve."
            or fare and fare<5000 and "Zuber supports this fare. Some other apps hide rides under 50s."
            or setup.confirmed and "Entrance confirmed. Two helpers required to take riders."
            or "Set your own fare. Enter 0 for a free ride."
        setup.note:SetText(note)
        if Z.RideConflict() then note="Disable other summon managers and reload before driving." setup.note:SetText(note) end
        W.Enable(setup.start,eligible and not Z.ride and Z.net.ready>0 and not Z.RideConflict())
        return W.ScoutHint() or "Going live announces your location and fare to other players."
    end
    drawStock(service.stock)
    shift.title:SetText(D.winding and "Finishing up" or D.short and "Crew paused"
        or D.shardPaused and "Shard limit" or D.canInvite==false and "Invites paused" or "You're live")
    shift.subtitle:SetText(D.dest.."    /    "..Z.Cost(D.price).."    /    "..(D.seats or 0)..(D.seats==1 and " open seat" or " open seats"))
    local n = #D.queue
    driverPage = math.min(driverPage,math.max(1, math.ceil(n/5)))
    local focus,job=drawDispatch(n)
    service.label:SetText("Rider queue  ("..n..")")
    service.wind:SetShown(n>0)
    service.wind.label:SetText(D.winding and "Reopen" or "Finish queue")
    W.Paint(service.wind,D.winding)
    service.empty:SetShown(n==0)
    service.lead:SetShown(n==0)
    if n==0 then
        local need=3-(D.crew or 1)
        service.empty:SetText(D.shardPaused and "Waiting for a spare Soul Shard"
            or D.canInvite==false and "Waiting for invite permissions"
            or need==2 and "Two helpers needed" or need==1 and "One more helper needed" or "Waiting for your next rider")
        service.lead:SetText(D.short and "New requests resume when your crew is ready."
            or D.shardPaused and "Gather more shards or lower your reserve to resume."
            or D.canInvite==false and "Ask your group leader for invite permissions."
            or need>0 and "Your listing is live. Have two helpers nearby before casting." or W.ScoutHint(true))
    end
    if not stopConfirmed() then confirmStop,stopShift,stopRows=0,nil,nil end
    service.stop.label:SetText(confirmStop>0 and "Confirm stop" or "End shift")
    service.page:SetShown(n>5)
    service.page:SetText(driverPage.."  /  2")
    service.prev:SetShown(n>5)
    service.next:SetShown(n>5)
    W.Enable(service.prev,driverPage>1)
    W.Enable(service.next,driverPage<2)
    for i,f in ipairs(service.rows) do
        local index=(driverPage-1)*5+i
        local row = D.queue[index]
        f.row = row
        f:SetShown(row ~= nil)
        if row then
            local detail=service.jobs[index]
            local selected=row==focus
            if f.selected~=selected then
                f.selected=selected
                f.surface:SetTexture(W.art..(selected and "SpotActive" or "Surface"))
                f.mark:SetShown(selected)
            end
            f.nameText:SetText(row.name..(Z.IsRepeatRider(row) and "   /   Returning" or ""))
            local holder = row.tier and row.tier>0 and "   /   "..Z.tiers[row.tier] or ""
            local score,risk=Z.ReviewInfo("rider",row)
            local verified=Z.VerifiedFares(row)
            f.chat.tip="Whisper this rider\n"..(verified>0 and (verified..(verified==1 and " paid trade" or " paid trades").." verified with you") or "No verified paid trades yet")
                ..(score and ("\n"..score) or "")
            if verified>0 then f.nameText:SetText(row.name.."   /   "..verified.." verified") end
            local hold=risk and row.state=="pending"
            f.shownState,f.warned=row.state,hold
            local blocked=Z.ShardHeld(row)
            f.age:SetText(Z.Cost(row.price).."   /   "..(score or (Z.Age(GetTime()-row.at).." ago"..holder)))
            f.age:SetTextColor(unpack(risk and C.red or C.muted))
            f.state:SetText(hold and "Low rating" or detail.label)
            f.state:SetTextColor(unpack(hold and C.red or C[detail.tone] or C.mint))
            f.step.label:SetText(hold and "Accept anyway" or nextStep[row.state][1])
            f.action = nextStep[row.state][2]
            local invite=f.action=="accept" or f.action=="invite"
            local arrived=row.state=="arrived"
            -- Reserve the bright button for a real invite or trade. The
            -- other controls are manual fallbacks for missed game events.
            f.step.style=invite and not hold and "Primary" or "Button"
            W.Paint(f.step,false,hold and C.gold or selected and not arrived and C.mint or nil)
            f.step.tip=f.action=="summoning" and "Record a cast only if game detection missed it. Select the rider and cast Ritual of Summoning yourself."
                or f.action=="done" and "Finish without a confirmed trade. Review any unsettled fare in Ride log."
                or f.action=="portal" and "Mark the portal open only if the ritual succeeded." or detail.hint
            local unavailable=invite and (D.short or blocked or Z.char.blocks[row.key] or
                (not row.unit and (D.canInvite==false or D.seats==0 or f.action=="invite" and InCombatLockdown())))
            W.Enable(f.step,not unavailable and not (arrived and Z.trade and Z.trade.key==row.key))
            f.remove.label:SetText(arrived and "Trade" or row.state == "pending" and "Decline" or "Cancel")
            f.remove.style=arrived and "Primary" or "Button"
            W.Paint(f.remove,false,arrived and C.mint or C.red)
            W.Enable(f.remove,not arrived or (not Z.trade and not InCombatLockdown()))
        end
    end
    if job then
        local note=D.winding and "Finishing queue" or D.short and "Crew paused"
            or D.shardPaused and "Shard limit" or D.canInvite==false and "Invites paused"
        return note and (note.."    /    "..job.hint) or job.hint
    end
    if D.winding then return "No new requests. Your shift ends after the last rider finishes." end
    if D.short then return "Crew "..D.crew.."/3    /    New requests paused. Existing rides stay in your queue." end
    if D.shardPaused then return "New requests paused until a spare shard is available." end
    return D.paid>0 and ("This shift    /    "..D.paid.." rides    /    "..(D.earned==0 and "0g" or Z.Cost(D.earned)).." earned    /    Rate riders in Ride log.")
        or "Cast the ritual in game. Matching trades finish the ride."
end

function W.BuildTrips(root)
    buildTrip(root)
    buildShift(root)
end

-- Show progress between clicks while the main window is closed.
function W.BuildTracker()
    if W.tracker then return end
    W.BuildCompanion()
    local toast=CreateFrame("Frame",nil,UIParent)
    W.toast=toast
    toast:SetSize(444,68)
    toast:SetPoint("TOP",UIParent,"TOP",0,-28)
    toast:SetFrameStrata("DIALOG")
    toast:EnableMouse(false)
    local basic=W.Group(toast,0,0,444,68)
    toast.basic=basic
    pic(basic,"Tray",0,0,444,68,nil,"BACKGROUND")
    pic(basic,"Mark",15,11,46,46)
    basic.title=text(basic,"",74,7,346,28,16,C.white,true)
    basic.note=text(basic,"",74,35,349,24,13,C.mint)
    basic.view=button(basic,330,16,90,36,"View","Pin",function()
        local place,retry,offer=basic.place,basic.retry,basic.offer
        local press=basic.press
        basic.press=nil
        if press and (press.place~=place or press.offer~=offer or press.retry~=retry) then return end
        if not place then return end
        W.TradeNote()
        if offer then return W.ReviewAlert(offer) end
        if retry and retry==Z.summary then return W.Show("trip") end
        W.ShowOpening(place)
    end,"Primary",13)
    basic.view:HookScript("OnMouseDown",function()
        basic.press={place=basic.place,offer=basic.offer,retry=basic.retry}
    end)
    basic.view:Hide()
    toast.title,toast.note=basic.title,basic.note
    toast:Hide()
end

-- Keep the fare next to the game's trade window without anchoring to or
-- modifying it. Custom layouts can hide the original frame or its geometry.
local function tradePosition(frame,height)
    if not frame or not Z.Public(frame:IsShown()) then return end
    local x,y,w,h=frame:GetRect()
    local scale=Z.Public(frame:GetEffectiveScale())
    if not (Z.Public(x) and Z.Public(y) and Z.Public(w) and Z.Public(h) and scale)
        or w<=0 or h<=0 then return end
    local ratio=scale/UIParent:GetEffectiveScale()
    x,y,w,h=x*ratio,y*ratio,w*ratio,h*ratio
    local sw,sh=UIParent:GetSize()
    local left=math.max(8,math.min(sw-452,x+(w-444)/2))
    local bottom=math.max(8,math.min(sh-height-8,y))
    if y>=height+18 then return left,y-height-10 end
    if x+w+462<=sw then return x+w+10,bottom end
    if x>=462 then return x-454,bottom end
    if y+h+height+18<=sh then return left,y+h+10 end
end

local function placeFare(t)
    local ok,x,y=pcall(tradePosition,TradeFrame,t:GetHeight())
    t:ClearAllPoints()
    if ok and x and y then t:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y)
    else t:SetPoint("TOP",UIParent,"TOP",0,-28) end
end

-- A tip is a local calculator for this trade only. It never changes the
-- quote, sets money, sends a trade request or counts as proof of payment.
local function chooseTip(f,rate)
    local t=Z.trade
    if not t or t~=f.activeTrade or not t.ride or t.invalid or t.closed or not t.matched
        or t.quote~=t.ride.price or t.quote<=0 or not f.tips:IsVisible() then return end
    if t.tipRate==rate then rate=nil end
    t.tipRate=rate
    local extra=rate and math.floor((t.quote*rate+50)/100) or 0
    f.total:SetText(rate and ("Total  "..Z.Cost(t.quote+extra)) or "Optional tip")
    for _,b in ipairs(f.tips.buttons) do W.Paint(b,b.rate==rate) end
end

local function buildFare(t)
    local f=W.Group(t,0,0,444,114)
    t.fare=f
    f:Hide()
    f:EnableMouse(false)
    f.bg=pic(f,"Spot",0,0,444,114,nil,"BACKGROUND")
    pic(f,"Mark",14,12,44,44)
    f.partner=text(f,"",68,9,177,25,15,C.white,true)
    f.dest=text(f,"",68,34,177,19,12,C.soft)
    text(f,"Agreed fare",248,7,175,20,12,C.soft,false,"RIGHT")
    f.title=text(f,"",239,25,185,32,21,C.gold,true,"RIGHT")
    pic(f,"Tray",11,64,422,39,nil,"BACKGROUND")
    f.offer=text(f,"",26,67,208,32,13,C.soft)
    f.note=text(f,"",235,67,182,32,13,C.mint,true,"RIGHT")
    f.tips=W.Group(f,13,109,418,45)
    f.tips.buttons={}
    f.total=text(f.tips,"Optional tip",10,6,194,31,13,C.mint,true)
    for i=1,3 do
        local rate=i*10
        local b=button(f.tips,202+(i-1)*73,5,68,32,rate.."%",nil,function() chooseTip(f,rate) end)
        b.rate=rate
        W.Tip(b)
        f.tips.buttons[i]=b
    end
    f.score=text(f,"",21,153,402,23,12,C.muted,false,"CENTER")
    return f
end

-- The quote stays fixed. The offer changes with the game's money events.
-- No gold entry, confirmation or receipt is performed by this display.
function W.TradeFare(trade,who)
    if not W.toast then W.BuildTracker() end
    local t=W.toast
    local f=t.fare or buildFare(t)
    local r,amount=trade.ride,trade.amount
    if not f:IsShown() then
        t.serial=(t.serial or 0)+1
        t.basic:Hide()
        t.title,t.note=f.title,f.note
        local tip=r~=nil and trade.quote>0
        local height=tip and 186 or 114
        f.activeTrade=trade
        t:SetSize(444,height)
        f:SetHeight(height)
        f.bg:SetHeight(height)
        f.tips:SetShown(tip)
        f.score:SetShown(tip)
        if tip then
            trade.tipRate=nil
            f.total:SetText("Optional tip")
            f.score:SetText(Z.ArrivalScore(r.d).."    /    Enter gold in game")
            for _,b in ipairs(f.tips.buttons) do
                local extra=math.floor((trade.quote*b.rate+50)/100)
                W.Enable(b,extra>0)
                W.Paint(b,false)
                b.tip="Add "..Z.Cost(extra).." for a total of "..Z.Cost(trade.quote+extra)..". Click again to clear. No gold is entered."
            end
        end
        f.partner:SetText(who)
        f.dest:SetText((r and r.d or trade.row).dest or "")
        f.title:SetText(Z.Cost(trade.quote))
        W.tracker:Hide()
        placeFare(t)
        f:Show()
        t:Show()
        -- The game's panel may finish positioning one frame after TRADE_SHOW.
        C_Timer.After(0,function()
            if Z.trade==trade and not trade.closed and f:IsShown() then placeFare(t) end
        end)
    end
    local money=amount and (amount==0 and "0c" or Z.Cost(amount)) or "unknown"
    f.offer:SetText((r and "Your offer   " or "Rider offers   ")..money)
    local note,color
    if not amount or not trade.returned then
        note,color="Check gold in trade",C.gold
    elseif trade.returned~=0 then
        note,color="Check both sides",C.red
    elseif trade.exact then
        note,color="Fare matches",C.mint
    elseif trade.covered and amount>=10*trade.quote and amount-trade.quote>=10000 then
        note,color="Check gold vs silver",C.red
    elseif trade.covered then
        note,color="Tip  +"..Z.Cost(amount-trade.quote),C.gold
    elseif trade.quote==0 then
        note,color="No fare due",C.mint
    else
        note,color=Z.Cost(trade.quote-amount).." left",C.gold
    end
    f.note:SetText(note)
    f.note:SetTextColor(unpack(color))
end

function W.TradeNote(title,note,warning)
    if not W.toast then W.BuildTracker() end
    local t=W.toast
    if t.basic.place then
        t.basic.place,t.basic.retry,t.basic.offer=nil,nil,nil
        t.basic.view:Hide()
        t.basic.title:SetWidth(346)
        t.basic.note:SetWidth(349)
    end
    t.serial=(t.serial or 0)+1
    if t.fare and t.fare:IsShown() then
        t.fare.activeTrade=nil
        t.fare:Hide()
        t.basic:Show()
        t.title,t.note=t.basic.title,t.basic.note
        t:ClearAllPoints()
        t:SetSize(444,68)
        t:SetPoint("TOP",UIParent,"TOP",0,-28)
    end
    if not title then t:Hide() W.UpdateTracker() return end
    t.title:SetText(title)
    t.note:SetText(note)
    t.note:SetTextColor(unpack(warning and C.gold or C.mint))
    W.tracker:Hide()
    t:Show()
end

function W.Toast(title,note,place,retry,offer)
    if Z.trade and not Z.trade.closed then return end
    W.TradeNote(title,note)
    if place then
        local basic=W.toast.basic
        basic.place,basic.retry,basic.offer=place,retry,offer
        basic.title:SetWidth(250)
        basic.note:SetWidth(250)
        basic.view:Show()
    end
    local serial=W.toast.serial
    C_Timer.After(4,function()
        if W.toast.serial==serial then W.TradeNote() end
    end)
end

function W.ReceiptReady(s)
    if W.toast then W.TradeNote() end
    if not W.window then return end
    -- Wait for Blizzard's trade panel to close before asking for a rating.
    C_Timer.After(.4,function()
        if s~=Z.summary or Z.ride or Z.drive.active or s.receipt.stars then return end
        if not InCombatLockdown() and not Z.trade and
            (not TradeFrame or not TradeFrame:IsShown()) and (not Z.IsOpen() or W.view=="trip") then
            W.Show("trip")
        else W.UpdateTracker() end
    end)
end
