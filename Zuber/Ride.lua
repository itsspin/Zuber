local _, Z = ...
local decline = {
    busy = "The driver is busy.", full = "The group is full.", closed = "The driver stopped taking requests.",
    price = "The fare has changed.", invite = "The driver could not send an invite.",
    group = "Leave your group before requesting.", hold = "The driver is on hold.",
    helper = "The driver needs a helper.", crew = "The driver needs a crew.",
}
local steps = { requesting = 1, queued = 2, accepted = 3, invited = 4,
    summoning = 5, portal = 6, arrived = 7, paid = 8, done = 9 }
Z.steps = steps
Z.conflictMessage="Another summon addon can cancel rides. Disable it for this character and reload."

-- Keep visible chat separate from addon packets. Some drivers treat the
-- word "summon" in a whisper as a new booking, even after a trip ends.
Z.thankLine = "[Zuber] Thank you for the summon. Safe travels!"
function Z.RequestLine(d, manual)
    local place, _, category = Z.PlaceInfo(d.dest)
    if category == "Other" then place = "your spot" end
    if d.door and Z.doors[place] then place=Z.doors[place].label end
    local fare=d.price>0 and (" for "..Z.Cost(d.price)) or ""
    if manual then return "[Zuber] Hello! Are you available for a summon to "..place..fare.."?" end
    return "[Zuber] Hello! May I have a summon to "..place..fare..", please?"
end

-- Only the Whisper button opens this draft. It never sends a second request.
function Z.CheckInLine(r)
    if not r or r.lostAt or r.pending or r.summonAt or r.acceptedSummon or r.state=="arrived" then return end
    if r.noPrompt then return "[Zuber] Hi! I didn't get the prompt. Could you try the ritual again when you're ready?" end
    if r.state=="invited" and r.joined then
        if not Z.RitualStatus(r) and (r.lineSeq or GetTime()-(r.joinedAt or r.changed)>=30) then
            return "[Zuber] Hi! I'm in the group. Could you check my place in line when you have a moment?"
        end
    elseif (r.state=="accepted" or r.state=="invited") and not r.joined and GetTime()-r.changed>=25 then
        return "[Zuber] Hi! I haven't seen a group invite yet. Could you check when you have a moment?"
    end
end

function Z.ChatTarget(d)
    local addr = Z.Public(d.addr or d.name)
    if type(addr) ~= "string" or #addr < 2 or #addr > 80 or addr:find("[^%w\128-\255 '%-]") then return end
    if not addr:find("[%a\128-\255]") then return end
    return (Z.Trim(addr):gsub(" +", "-"))
end

-- Called synchronously from a click, only after the corresponding packet
-- succeeded. A blocked whisper must never retry the booking or rating.
function Z.SendTripLine(d, line)
    local target = Z.ChatTarget(d)
    local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    if not target or not send or InCombatLockdown() then return false end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        local ok,locked=pcall(C_ChatInfo.InChatMessagingLockdown)
        if not ok or Z.Public(locked)~=false then return false end
    end
    local ok, first, second = pcall(send, line, "WHISPER", nil, target)
    first, second = Z.Public(first), Z.Public(second)
    if not ok or first == false or second == false then return false end
    -- Some clients return nothing, others include a numeric result.
    return (type(first) ~= "number" or first == 0) and (type(second) ~= "number" or second == 0)
end

-- Keep consecutive recommendations from bouncing between drivers who just
-- failed at this stop. Manual selection remains available in the full list.
local missed={}
function Z.MissedAt(key,place,now)
    local f=missed[key]
    return f and f.place==place and now<f.untilAt
end
function Z.MatchExclusions(place)
    local now=GetTime()
    local exclude
    for key,f in pairs(missed) do
        if now>=f.untilAt then missed[key]=nil
        elseif f.place==place then
            exclude=exclude or {}
            exclude[key]=true
        end
    end
    return exclude
end

-- Keep the rider's explicit alert ceiling, otherwise use the agreed fare.
-- A lower wallet, route budget or personal limit still wins during matching
-- and again on the request click. Never mutate the original quote or alert.
function Z.RecoveryRules(d,rules,price,world)
    if rules and rules.recovery then return rules end
    return {recovery=true,fromAlert=rules~=nil,place=d.dest,world=rules and rules.world or world or Z.World(),
        fare=rules and rules.fare or price,ahead=rules and rules.ahead,fullCrew=rules and rules.fullCrew,
        saved=rules and rules.saved,mode=rules and rules.mode}
end

local function finish(text, cancel, peerDone, outcome)
    local r = Z.ride
    if not r then return end
    if cancel and not Z.Whisper(r.addr, Z.Encode("C", r.id)) then
        text = text .. " Cancellation could not be delivered."
    end
    if outcome then Z.ObserveRide(r,outcome) end
    if not peerDone then Z.ClearRideTrade(r) end
    Z.StopAura()
    Z.ride = nil
    Z.summary = {d = r.d, text = text, price = r.price, trip = peerDone and r or nil, at=GetTime()}
    if outcome and outcome~="cancelled" and not peerDone and not r.landed and r.state~="arrived"
        and not r.summonAt and not r.pending and not Z.trade then
        local key=r.key
        local miss={place=r.d.dest,untilAt=GetTime()+120}
        missed[key]=miss
        local summary=Z.summary
        summary.fallback=true
        summary.saved,summary.mode=r.saved,r.mode
        summary.rules=Z.RecoveryRules(r.d,r.rules,r.price,r.world)
        C_Timer.After(120,function()
            if missed[key]==miss then missed[key]=nil end
            if summary==Z.summary and summary.fallback then
                summary.fallback=nil
                Z.Changed()
            elseif Z.summary and Z.summary.fallback and Z.summary.d.dest==miss.place then
                -- An earlier driver can re-enter the current search now.
                Z.Changed()
            end
        end)
        if Z.ui.view~="trip" or not Z.IsOpen() then
            Z.ui.Toast("Ride ended   /   "..r.d.dest,"Review other drivers at this stop.",r.d.dest,summary)
        end
    end
    Z.Notify(text)
end

-- A driver's status is not proof of payment. Only a matching game trade,
-- a free arrival or an explicit receipt confirmation advances the pass.
function Z.Complete(r, manual)
    if not r or r.receipt or (Z.ride ~= r and (not Z.summary or Z.summary.trip ~= r)) then return end
    local pass = Z.db.pass
    local oldTier = Z.Tier(pass.count)
    pass.count = pass.count + 1
    local earned = Z.Tier(pass.count)
    local entry = {name=r.d.name, dest=r.d.dest, price=r.price, at=GetServerTime(), manual=manual or nil,
        tip=r.tip}
    Z.StampRide(entry)
    table.insert(pass.history,1,entry)
    if #pass.history>20 then table.remove(pass.history) end
    r.receipt = entry
    Z.RememberStop(r)
    Z.RouteComplete(r)
    Z.ObserveRide(r,"arrived")
    Z.VerifyReceipt(r)
    missed[r.key]=nil
    Z.TrackReceipt(r)
    Z.StopAura()
    Z.ride = nil
    local message = manual and "Payment confirmed by you" or r.price == 0 and "Free ride" or "Trade complete"
    if r.tip then message=message.."   /   "..Z.Cost(r.tip).." tip" end
    Z.summary = {d=r.d, price=r.price, text=message, trip=r, receipt=entry, earned=earned>oldTier and earned or nil}
    Z.Notify(message .. ". " .. (earned>oldTier and "You earned the "..Z.tiers[earned].." Pass!" or "Rate your driver."))
    Z.ui.ReceiptReady(Z.summary)
    return true
end

-- First-hand notes stay on this character, separate from shared scores.
-- A general area ride can never count against entrance accuracy.
function Z.NoteEntrance(s,atDoor)
    local r=s and s.trip
    if s~=Z.summary or not r or not s.receipt or r.receipt~=s.receipt or not r.d.door
        or not Z.doors[r.d.dest] or s.receipt.atDoor~=nil or type(atDoor)~="boolean" then return end
    s.receipt.atDoor=atDoor
    local notes=Z.char.entrances
    if type(notes)~="table" then notes={} Z.char.entrances=notes end
    table.insert(notes,1,{addr=r.addr,world=r.d.world,dest=r.d.dest,here=atDoor})
    if #notes>96 then table.remove(notes) end
    Z.Changed()
    return true
end

function Z.EntranceHistory(d)
    local notes=Z.char.entrances
    if not d.door or type(notes)~="table" then return end
    local n,here=0,0
    for i=1,math.min(96,#notes) do
        local e=notes[i]
        if type(e)=="table" and e.world==d.world and e.dest==d.dest and Z.SamePeer(e.addr,d.addr)
            and type(e.here)=="boolean" then
            n=n+1
            if e.here then here=here+1 end
        end
    end
    if n>0 then return "Your drop-offs at the entrance    "..here.." of "..n end
end

function Z.Rate(n)
    local s = Z.summary
    if not s or not s.receipt or s.receipt.stars or type(n)~="number" or n%1~=0 or n<1 or n>5 then return end
    local ok,err = Z.Whisper(s.trip.addr,Z.Encode("T",s.trip.id,n))
    if not ok then return nil, err or "Could not send the rating. Try again." end
    s.receipt.stars = n
    Z.RememberDriver(s.trip,n)
    Z.Changed()
    return true
end

function Z.Cancel()
    finish("Request cancelled.", true, false, "cancelled")
end

function Z.DriverUnreachable(key)
    local r=Z.ride
    if r and r.key==key and not r.joined and steps[r.state]<=steps.accepted then
        finish(r.d.name.." could not be reached.",false,false,"offline")
    end
end

-- Cross-zone roster updates can briefly lose every name. Only retire an
-- observed group after the absence has persisted, never during a real prompt.
local function inCrew(r)
    if Z.GroupUnit(r.key) then return true end
    if r.d.summoner and Z.GroupUnit(Z.Key(r.d.summoner)) then return true end
    if r.crew then
        for k in pairs(r.crew) do if Z.GroupUnit(k) then return true end end
    end
end

function Z.RosterChanged(r,removed)
    if r~=Z.ride or r.landed or r.summonAt or r.pending or r.state=="arrived" then return end
    if not removed and inCrew(r) then
        r.lostAt=nil
        if not r.joined then
            Z.ObserveRide(r,"response")
            r.joined,r.joinedAt=true,GetTime()
            if steps[r.state]<steps.invited then r.state,r.changed="invited",GetTime() end
            Z.Changed()
        end
    elseif r.joined then
        if removed or (r.lostAt and GetTime()-r.lostAt>=4) then
            finish("You left the summon group before a summon arrived.",false,false,"lost")
        elseif not r.lostAt then
            r.lostAt=GetTime()
            Z.Changed()
        end
    end
end

-- A stage can name a crew member who is actually casting. This information
-- alone never changes the trade target. The group and game prompt must agree.
local function crew(r,f)
    if not f[3] then return end
    local names={}
    for i=3,math.min(#f,9) do
        local name=f[i]
        if #name>=2 and #name<=48 and not name:find("[^%a\128-\255 '%-]") then
            local key=Z.Key(name)
            if key~=Z.me and key~="" then
                names[key]=Z.Name(name)
                if i==3 then r.caster=key end
            end
        end
    end
    r.crew=names
    if not r.joined then Z.RosterChanged(r) end
end

function Z.QuoteValid(quote,fresh)
    local d = Z.rows[quote.key]
    return Z.Visible(d) and Z.Available(d) and Z.SamePeer(d.addr,quote.addr) and d.world == quote.world
        and (not d.node or not quote.node or d.node==quote.node)
        and (not fresh or Z.ListingHealth(d)~="stale")
        and d.price == quote.price and d.wire == quote.wire and d.map == quote.map
        -- A map can contain several drop-offs. Use the same radius as landing.
        and (d==quote or not (quote.x and quote.y) or
            (d.x and d.y and (quote.x-d.x)^2+(quote.y-d.y)^2<=30^2))
end

-- Old advertisements remain inspectable, but a recheck of an expired
-- or unanswered listing must actually bring back a new offer or reply.
function Z.NeedsReply(d,now)
    if not d then return true end
    now=now or GetTime()
    local health=Z.ListingHealth(d,now)
    return health=="stale" or (health=="checking" and now-d.seen>=120)
end

-- A rider's wallet and limits stay on this character. Unknown funds must
-- never be interpreted as a zero balance.
function Z.FareLimit(d)
    local cap=Z.char.fareLimit
    local remaining=d and Z.RouteLimit(d)
    if remaining and (not cap or remaining<cap) then return remaining,true end
    return cap
end

function Z.Balance()
    if type(GetMoney)~="function" then return end
    local ok,balance=pcall(GetMoney)
    if ok and type(Z.Public(balance))=="number" and balance>=0 then return balance end
end

function Z.FareCheck(price,balance,d)
    if price<=0 then return true end
    local cap,route=Z.FareLimit(d)
    if cap and price>cap then
        if route then return false,"Over your remaining route budget. Review your route or choose a lower fare.","route" end
        return false,cap==0 and "Free rides only. Change your fare limit to request a paid ride."
            or "Over your "..Z.Cost(cap).." limit. Choose a lower fare or change your limit.","limit"
    end
    if balance==nil then balance=Z.Balance() end
    if type(balance)~="number" or balance<0 or balance~=balance then
        return true,"Check that you have "..Z.Cost(price).." before requesting.","unknown"
    end
    if balance<price then
        return false,"You need "..Z.Cost(price-balance).." more to cover this fare.","short"
    end
    return true
end

function Z.Request(quote,confirmed,saved,fresh,rules,mode)
    if Z.ride or Z.drive.active then return nil, "Finish your current ride or shift first." end
    if Z.ClickerPay.Helping() then return nil,"Leave your crew in Clickers before booking a ride." end
    if Z.RideConflict() then return nil,Z.conflictMessage end
    local d = Z.rows[quote.key]
    if not Z.QuoteValid(quote,fresh) then
        return nil, "The listing changed. Go back and check the new fare and destination."
    end
    if Z.NeedsReply(d) then return nil,"Waiting for a recent offer. Check the driver or choose another listing." end
    if saved and not Z.char.stars[d.key] then return nil,"This driver is no longer saved. Review the listing again." end
    if rules and not Z.AlertQuoteMatches(d,rules) then return nil,"This offer no longer meets your preferences." end
    if not Z.PickCurrent(d,quote,mode) then
        return nil,"Timing changed. Check the latest choices."
    end
    local funds,why=Z.FareCheck(d.price,nil,d)
    if not funds then return nil,why end
    if Z.Risk("driver",d.key) and not confirmed then
        return nil,"Low driver rating. Review the warning before requesting."
    end
    if IsInGroup and Z.Public(IsInGroup()) then return nil, "Leave your group before requesting a summon." end
    local id, t = Z.Id(6), GetTime()
    local count = Z.db.pass.count
    local body
    if d.reviews then
        body = Z.Encode("R", id, d.wire, d.price, Z.Tier(count), math.min(9999,count), Z.VERSION,
            nil,nil,nil,Z.ShareScore("rider"),"Q1")
    else
        body = Z.Encode("R", id, d.wire, d.price, Z.Tier(count), math.min(9999,count), Z.VERSION)
    end
    if not Z.Whisper(d.addr, body) then return nil, "Request failed. Retry or use Whisper to contact the driver." end
    Z.StopWatch()
    Z.ride = { id = id, addr = d.addr, key = d.key, state = "requesting", price = d.price,
        at = t, changed = t, body = body, d = d, world=Z.World(), saved=saved or nil, rules=rules, mode=mode }
    Z.ObserveRide(Z.ride,"request")
    Z.summary = nil
    Z.Changed()
    return true
end

local function changeFare(r,price)
    if price==r.price then return end
    r.askPaid=nil
    r.price=price
    local t=Z.trade
    if t and not t.closed and not t.invalid and t.ride==r and t.quote~=price and (not t.key or t.matched) then
        t.invalid,t.changedFare=true,true
        Z.ui.TradeNote("Fare changed","Cancel this trade and check the new fare.",true)
    end
end

function Z.RideMessage(kind, f, addr, key)
    local r = Z.ride
    if not r or key ~= r.key or f[1] ~= r.id then return end
    if not Z.SamePeer(r.addr,addr) then return end
    local state,price,position,eta = r.state,r.price,r.position,r.eta
    if kind == "N" then
        if r.pending or r.summonAt or r.landed or (steps[state]>=steps.summoning and f[2]~="closed" and f[2]~="busy") then return end
        if f[2]=="closed" and Z.rows[key]==r.d then Z.Advert("X",{},addr,key) end
        finish(decline[f[2]] or "The driver declined your request.",false,false,"declined")
        return
    elseif kind == "A" then
        local fare = Z.Number(f[2], 0, 99999999)
        if not fare then return end
        if fare > r.d.price then
            finish("The quoted fare increased. Request cancelled.",true,false,"declined")
            return
        end
        changeFare(r,math.min(fare,r.price))
        if steps[state] > steps.accepted then
            if price==r.price then return end
            if r.price==0 and r.landed then Z.Complete(r) end
            Z.Changed()
            return
        end
        r.eta = Z.Number(f[3], 0, 3600)
        state = "accepted"
    elseif kind == "P" then
        local pos = Z.Number(f[2], 1, 40)
        if not pos or steps[r.state] > steps.accepted then return end
        r.position, r.eta = pos, Z.Number(f[3], 0, 3600)
        state = r.state == "accepted" and "accepted" or "queued"
    elseif kind == "S" then
        state = f[2]
        if state == "waiting" then state = "portal" end
        if state == "gift" or state == "crew" then
            changeFare(r,0)
            if r.landed then Z.Complete(r) end
            Z.Changed()
            return
        end
        if state == "failed" and (r.state == "summoning" or r.state == "portal") then
            if r.pending or r.summonAt then return end
            Z.ResetSummon(r)
            r.state, r.changed = "invited", GetTime()
            Z.Notify("Summon interrupted. Waiting for another attempt.")
            return
        end
        if not steps[state] or steps[state] < steps.invited then return end
        if steps[state]>=steps.arrived and r.pending then return end
        -- A driver can see the rider before the loading screen clears.
        -- Keep tracking a real summon until the local landing or trade.
        if steps[state]>=steps.arrived and r.summonAt and not r.landed then
            Z.CheckLanding(r)
            if Z.ride~=r then return end
            if not r.landed and (state~="arrived" or not (r.acceptedSummon or r.promptClosedAt)) then return end
        end
        if state=="summoning" and r.state=="portal" and r.noPrompt and not r.summonAt then
            r.state="invited"
        end
        if steps[state]<steps[r.state] then return end
        crew(r,f)
        if (state=="summoning" or state=="portal") and not r.summonAt and state~=r.lastCastNote then
            r.lastCastNote,r.watchAt,r.noPrompt=state,GetTime(),nil
        end
    else return end
    if steps[state] < steps[r.state] then return end
    -- Duplicate updates are not progress. Keep the original invite reminder
    -- and expiry clocks, even if the driver rebroadcasts the same stage.
    if state==r.state and price==r.price and position==r.position and eta==r.eta then
        if state=="arrived" then Z.CheckLanding(r) end
        return
    end
    Z.ObserveRide(r,"response")
    if state == "done" or state == "paid" then
        if r.price == 0 and r.landed then Z.Complete(r) return end
        finish("The driver marked your trip complete.", false, true)
        return
    end
    if state ~= r.state then
        if state == "accepted" then Z.Notify(r.d.name .. " accepted your request.")
        elseif state == "summoning" then Z.Summoning(r) return
        elseif state == "portal" and not r.summonAt then Z.Notify("Ritual reported. Waiting for the in-game prompt.") end
    end
    r.state, r.changed = state, GetTime()
    if steps[state] >= steps.invited then r.position, r.eta = nil, nil end
    if state == "arrived" then Z.CheckLanding(r) end
    Z.Changed()
end

function Z.RideTick()
    local r, now = Z.ride, GetTime()
    if not r then return end
    Z.ExpireRitual(r,now)
    if r.lostAt then
        Z.RosterChanged(r)
        if r~=Z.ride then return end
    end
    local grouped
    if not r.lostAt and not r.landed and not r.summonAt and not r.pending and r.state~="arrived" and IsInGroup then
        -- Roster events can arrive before names resolve. Recheck a new group
        -- before retrying, without scanning the roster during a normal wait.
        grouped=Z.Public(IsInGroup())
        if grouped~=nil and grouped~=(r.joined==true) then Z.RosterChanged(r) end
    end
    if r.watchAt and not r.pending and not r.summonAt and not r.landed and not r.noPrompt and not r.lostAt
        and (r.state=="summoning" or r.state=="portal") and now-r.watchAt>=20 then
        r.noPrompt=true
        local told=Z.Whisper(r.addr,Z.Encode("V","nosummon",r.id))
        r.told=told
        Z.ui.Toast("No summon prompt",told and "Driver alerted. You can also whisper." or "Whisper the driver to retry.")
        Z.Changed()
    end
    if r.summonAt and not r.landed then
        Z.CheckLanding(r)
        if not Z.ride then return end
    end
    local limit = r.state == "requesting" and 40 or steps[r.state] <= 3 and 150 or 600
    if now - r.changed >= limit and (not r.summonAt or r.landed) and not r.pending and not Z.trade then
        if r.state=="arrived" then
            finish("Check the payment in game before confirming this trip.",false,true)
        else
            finish("No further reply from the driver. Request expired.",true,false,"timeout")
        end
    elseif r.state == "requesting" and not grouped and not r.retried and now - r.at >= 8 then
        r.retried = true
        Z.Whisper(r.addr, r.body)
    end
end
