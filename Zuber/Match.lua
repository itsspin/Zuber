local _,Z=...
local floor,max,min=math.floor,math.max,math.min
local limit=128
local outcomes={arrived=true,declined=true,offline=true,timeout=true,lost=true,cancelled=true}
local indexed,byDriver

-- Only successful outbound requests create a record. Track the same ID
-- through retries and reloads. No message from another player can add data
-- to this book except through the current ride's validated transitions.
function Z.ObserveRide(r,event)
    if not r or type(r.key)~="string" or type(r.id)~="string" then return end
    local log=Z.char.rideOutcomes
    if type(log)~="table" then log={} Z.char.rideOutcomes=log end
    local last=log[1]
    local same=type(last)=="table" and last.id==r.id and last.key==r.key
    if event=="request" then
        if same or r.restored then return end
        -- An abandoned session must not count as an unsuccessful trip.
        if type(last)=="table" and not last.outcome then table.remove(log,1) end
        table.insert(log,1,{id=r.id,key=r.key})
        if #log>limit then table.remove(log) end
        indexed=nil
        return
    end
    if not same or last.outcome then return end
    -- Avoid measuring time spent disconnected as the driver's response.
    if event=="response" and not last.reply and not r.restored and r.at then
        local elapsed=GetTime()-r.at
        if elapsed>=0 and elapsed<=600 then last.reply=floor(elapsed*10+.5)/10 end
    end
    if not outcomes[event] then return end
    if event=="arrived" and not (r.landed or r.receipt) then return end
    last.outcome=event
    indexed=nil
    Z.Changed()
end

-- Rebuild at most once per result, never once per candidate or paint.
-- A response on a ride that was cancelled or lost gives no ranking credit.
local function stats()
    local log=Z.char.rideOutcomes
    if type(log)~="table" then return end
    if indexed==log then return byDriver end
    indexed,byDriver=log,{}
    for i=1,min(limit,#log) do
        local e=log[i]
        if type(e)=="table" and type(e.key)=="string" and outcomes[e.outcome] then
            local s=byDriver[e.key]
            if not s then
                s={arrived=0,declined=0,timeout=0,offline=0,lost=0,cancelled=0,replies=0,totalReply=0}
                byDriver[e.key]=s
            end
            s[e.outcome]=s[e.outcome]+1
            if e.outcome=="arrived" and type(e.reply)=="number" and e.reply>=0 and e.reply<=600 then
                s.replies=s.replies+1
                s.totalReply=s.totalReply+e.reply
            end
        end
    end
    return byDriver
end

function Z.Reliability(key)
    local all=stats()
    local s=all and all[key]
    if not s then return end
    local label
    if s.arrived>0 then
        label=s.arrived..(s.arrived==1 and " arrival" or " arrivals")
        if s.replies>0 then
            local avg=s.totalReply/s.replies
            label=label.."  /  "..(avg<1 and "<1" or floor(avg+.5)).."s avg reply"
        end
    elseif s.declined>0 then label=s.declined..(s.declined==1 and " request declined" or " requests declined")
    elseif s.timeout>0 then label=s.timeout..(s.timeout==1 and " request expired" or " requests expired")
    elseif s.offline>0 then label="Previously unreachable"
    elseif s.lost>0 then label="Previous group ended early"
    else label="You cancelled "..s.cancelled..(s.cancelled==1 and " request" or " requests") end
    return label,s
end

-- A smaller cost wins. Keep the fare as the baseline, with a growing
-- line weight, a preference for staffed crews and recent direct
-- replies, and bounded credit for first-hand experience. Never rewrite a
-- price, queue or rating. A self-reported high score earns no preference.
local function cost(d,health,rating,s,now)
    local value=d.price+Z.LineCost(d.queue)+1500*(3-(d.team or 1))
    if health=="direct" then value=value-1500
    elseif health=="unknown" then value=value+1250
    elseif health=="checking" then value=value+500 end
    value=value+min(120,max(0,now-d.seen))*4
    if rating then value=value-500*(rating-3) end
    if s and s.arrived>0 then
        value=value-1500*s.arrived/(2+s.arrived+s.declined)
        if s.replies>0 then value=value-max(0,500-25*s.totalReply/s.replies) end
    end
    return value
end

-- Spread exact ties across riders instead of always sending the whole
-- realm to the alphabetically first name. Stable while the rider browses.
local function numberFor(key)
    local n=1
    for i=1,#key do n=(31*n+key:byte(i))%65521 end
    return math.max(n,1)
end
local function prefer(d,best,seed)
    if d.price~=best.price then return d.price<best.price end
    d.tie=d.tie or numberFor(d.key)
    best.tie=best.tie or numberFor(best.key)
    local a,b=d.tie*seed%65521,best.tie*seed%65521
    return a>b or (a==b and d.key<best.key)
end

local function reason(d,health)
    local label=health=="direct" and "Direct reply" or health=="unknown" and "Realm unknown"
        or health=="checking" and "Checking" or "Recent ad"
    if d.queue>0 then return label.."  /  "..d.queue.." ahead" end
    if d.team then return label.."  /  "..d.team.." in crew" end
    return label
end

-- One pass over live, first-hand ads. No sorting, transmission or booking.
-- Exclusions cover both a single failed request and a chain of fallbacks.
local function compare(report,d,value,now)
    report.open=report.open+1
    if report.picks then
        local seed=report.seed
        if not report.value or value<report.cost or value==report.cost and prefer(d,report.value,seed) then
            report.value,report.cost=d,value
        end
        if d.queueKnown then
            local current=report.line
            if not current or d.queue<current.queue or d.queue==current.queue and prefer(d,current,seed) then report.line=d end
        end
        local lo,hi=Z.WaitRange(d,now)
        if lo then
            report.measured=report.measured+1
            local duration=lo+hi
            if not report.fastest or duration<report.duration or duration==report.duration and prefer(d,report.fastest,seed) then
                report.fastest,report.duration=d,duration
            end
        end
        return
    end
    local options=report.options
    for i=1,3 do
        local prev=options[i]
        if not prev or d.price<prev.price or d.price==prev.price and
            (d.queue<prev.queue or d.queue==prev.queue and d.key<prev.key) then
            for j=3,i+1,-1 do options[j]=options[j-1] end
            options[i]=d
            break
        end
    end
end

local function eligible(d,health,now,cap,balance)
    if health=="stale" or health~="direct" and now-d.seen>=120 then return "old" end
    if cap and d.price>cap then return "over" end
    if balance and d.price>balance then return "short" end
    local avg,n,flag=Z.Score("driver",d.key)
    if Z.Risk("driver",d.key,avg,n,flag,d) then return "risk" end
    return nil,avg
end

-- The pocket browser and nearby alternatives summarize each stop in one
-- pass. Never count unconfirmed doors or a rider's own failed request.
function Z.GuideOffers(places,saved,limit)
    local now,balance,seed,world=GetTime(),Z.Balance(),numberFor(Z.me or ""),Z.World()
    local out={}
    for key,d in pairs(Z.rows) do
        if places[d.dest] and key~=Z.me and Z.Visible(d,now,world) and Z.Available(d)
            and Z.ExactStop(d,d.dest) and (not saved or Z.char.stars[key])
            and not Z.MissedAt(key,d.dest,now) and (not limit or d.price<=limit)
            and not eligible(d,Z.ListingHealth(d,now),now,Z.FareLimit(d),balance) then
            local s=out[d.dest]
            if not s then s={n=0,d=d} out[d.dest]=s end
            s.n=s.n+1
            if prefer(d,s.d,seed) then s.d=d end
        end
    end
    return out
end

-- Entrance comparisons report nearby advertisements separately. They
-- are never eligible for the entrance, even if a fare is lower.
local function nearbyCount(place,now,world)
    if not place then return 0 end
    local n=0
    for key in pairs(Z.KeysAtStop(place)) do
        if key~=Z.me and Z.Visible(Z.rows[key],now,world) then n=n+1 end
    end
    return n
end

function Z.Match(place,exclude,saved,forceCheapest,report,watch)
    local name=type(place)=="string" and Z.Trim(place)
    if not name or name=="" then return nil,"Choose a destination" end
    local dest=Z.PlaceInfo(name)
    if type(exclude)=="string" then exclude=Z.Key(exclude) end
    local blocked=type(exclude)=="table" and exclude
    local now,all,world=GetTime(),stats(),Z.World()
    local balance,byPrice=Z.Balance(),forceCheapest or Z.db.lowestMatch
    local cap,checkedLimit
    local best,lowest,status,risky,seed,over,short
    local door=report and Z.doors[dest]
    if door then
        local n=nearbyCount(door.area,now,world)+nearbyCount(door.zone,now,world)
        if n>0 then report.area=(report.area or 0)+n end
    end
    for key in pairs(Z.KeysAtStop(dest)) do
        local d=Z.rows[key]
        -- Once we have an eligible fare, higher prices cannot win in
        -- price-first mode. The comparison view still counts every offer.
        if d and key~=Z.me and (report
            or (not byPrice or not best or d.price<=best.price)
                and Z.ExactStop(d,dest) and Z.Available(d)) and Z.Visible(d,now,world) then
            local skip
            if not Z.ExactStop(d,dest) then skip="area"
            elseif key==exclude or blocked and blocked[key] then skip="retry"
            elseif saved and not Z.char.stars[key] then skip="unsaved"
            elseif not Z.Available(d) then skip="busy"
            elseif watch and not Z.MeetsAlert(d,watch) then skip="conditions"
            else
                local health=Z.ListingHealth(d,now)
                -- Route budgets are the same for every exact stop here.
                if not checkedLimit then cap=Z.FareLimit(d) checkedLimit=true end
                local avg
                skip,avg=eligible(d,health,now,cap,balance)
                if skip=="over" then over=true elseif skip=="short" then short=true elseif skip=="risk" then risky=true end
                if not skip then
                    local value=cost(d,health,avg,all and all[key],now)
                    if report then compare(report,d,value,now) end
                    local byFare=best and byPrice and d.price~=best.price
                    if not byFare and value==lowest then seed=seed or numberFor(Z.me or "") end
                    if not best or (byFare and d.price<best.price) or (not byFare and
                        (value<lowest or (value==lowest and prefer(d,best,seed)))) then
                        best,lowest,status=d,value,health
                    end
                end
            end
            if report and skip then report[skip]=(report[skip] or 0)+1 end
        end
    end
    if best then return best,reason(best,status) end
    return nil,risky and "Review ratings first" or short and "Need more gold" or over and "Above fare limit" or "No fresh openings"
end

function Z.Compare(place,saved,rules)
    local report={options={},open=0}
    if rules and rules.world~=Z.World() then report.reason="Realm changed" return report end
    report.best,report.reason=Z.Match(place,Z.MatchExclusions(place),saved,false,report,rules)
    return report
end

function Z.RideChoices(place,saved,rules,exclude)
    local result={picks=true,seed=numberFor(Z.me or ""),open=0,measured=0}
    if rules and rules.world~=Z.World() then result.reason="Realm changed" return result end
    result.cheapest,result.reason=Z.Match(place,exclude or Z.MatchExclusions(place),saved,true,result,rules)
    return result
end

Z.pickNames={value="Best value",fastest="Fastest",line="Shortest line",cheapest="Cheapest"}
function Z.PickCurrent(d,quote,mode)
    if not mode then return true end
    if not d or d.queue~=quote.queue or d.team~=quote.team or d.queueKnown~=quote.queueKnown then return false end
    if mode=="fastest" then
        return d.paceLow==quote.paceLow and d.paceHigh==quote.paceHigh and Z.WaitRange(d)~=nil
    end
    return mode~="line" or d.queueKnown
end

-- This is the ceiling right now. A private alert retains the chosen fare,
-- but also checks the live wallet and route budget on each new opening.
function Z.RecoveryLimit(rules,d)
    local limit=min(rules.fare,Z.FareLimit(d) or rules.fare,Z.Balance() or rules.fare)
    return limit==0 and "Free rides only" or "Up to "..Z.Cost(limit)
end

function Z.Replacement(place,exclude,saved,rules,mode)
    if rules and rules.world~=Z.World() then return nil,"Realm changed" end
    if rules and rules.recovery and rules.place~=place then return nil,"Destination changed" end
    if not mode or mode=="cheapest" then return Z.Match(place,exclude,saved,mode=="cheapest",nil,rules) end
    local report=Z.RideChoices(place,saved,rules,exclude)
    local d=report[mode]
    if d then return d,Z.pickNames[mode].."   /   "..reason(d,Z.ListingHealth(d)) end
    return nil,mode=="fastest" and "No recent timing" or mode=="line" and "No known queues" or report.reason
end
