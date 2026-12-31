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
function Z.Match(place,exclude,saved)
    local name=type(place)=="string" and Z.Trim(place)
    if not name or name=="" then return nil,"Choose a destination" end
    local dest=Z.PlaceInfo(name)
    if type(exclude)=="string" then exclude=Z.Key(exclude) end
    local blocked=type(exclude)=="table" and exclude
    local now,all=GetTime(),stats()
    local best,lowest,status,risky,seed
    for key,d in pairs(Z.rows) do
        if key~=Z.me and key~=exclude and not (blocked and blocked[key]) and Z.ExactStop(d,dest)
            and (not saved or Z.char.stars[key]) and Z.Available(d) and Z.Visible(d) then
            local health=Z.ListingHealth(d,now)
            if health~="stale" and (health=="direct" or now-d.seen<120) then
                local avg,n,flag=Z.Score("driver",key)
                if Z.Risk("driver",key,avg,n,flag,d) then
                    risky=true
                else
                    local value=cost(d,health,avg,all and all[key],now)
                    local byFare=best and Z.db.lowestMatch and d.price~=best.price
                    if not byFare and value==lowest then seed=seed or numberFor(Z.me or "") end
                    if not best or (byFare and d.price<best.price) or (not byFare and
                        (value<lowest or (value==lowest and prefer(d,best,seed)))) then
                        best,lowest,status=d,value,health
                    end
                end
            end
        end
    end
    if best then return best,reason(best,status) end
    return nil,risky and "Review ratings first" or "No fresh openings"
end
