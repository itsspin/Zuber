local _, Z = ...
local D=Z.drive
local min,max,floor=math.min,math.max,math.floor
local cursor=0
local samples,last,shift={},nil,nil
local EXPIRE=24

-- Measure only consecutive successful rituals with a rider already waiting.
-- An idle stretch, a retry or a different shift invalidates the estimate.
function Z.RecordRitual(row)
    local now=GetTime()
    local span=last and now-last
    if shift~=row.shift or row.countedCast or not span or span<4 or span>75
        or (row.joinedForLine or now)>last then
        samples={}
    else
        if #samples>=5 then table.remove(samples,1) end
        samples[#samples+1]=floor(span+.5)
    end
    row.countedCast=true
    last,shift=now,row.shift
end

local function pace(current,now)
    if #samples<3 or shift~=current or now-last>75 then return end
    local low,high=min(unpack(samples)),max(unpack(samples))
    if high>low*2 or now-last>high*1.5 then return end
    return low,high
end

local function estimate(row,now,ahead)
    if ahead==0 then return end
    local low,high=pace(row.shift,now)
    if not low then return end
    return low*ahead,high*ahead
end

-- An optional aggregate in an existing advertisement. No rider identities,
-- new traffic or update timers. Older clients can ignore the extra field.
function Z.RitualPace()
    if not D.active or not D.shift or InCombatLockdown() then return end
    local low,high=pace(D.shift,GetTime())
    if low then return "P1:"..#samples..":"..low..":"..high end
end

function Z.ReadPace(d,raw)
    if not d.reviews or not raw or #raw>11 then return end
    local n,lo,hi=raw:match("^P1:([345]):(%d%d?):(%d%d?)$")
    if not n then return end
    lo,hi=tonumber(lo),tonumber(hi)
    if lo<4 or hi<lo or hi>75 or hi>lo*2 then return end
    d.intervals,d.paceLow,d.paceHigh=tonumber(n),lo,hi
end

-- An estimate includes the new rider's ritual. A driver without a recent,
-- measured pace still appears by price and by reported queue length.
function Z.WaitRange(d,now)
    if not d or not d.intervals or d.team~=3 or not d.queueKnown or not Z.Available(d)
        or (now or GetTime())-d.seen>=45 then return end
    return (d.queue+1)*d.paceLow,(d.queue+1)*d.paceHigh
end

local function waiting(row)
    return row.joined and not row.unavailable and row.state=="invited"
end

-- Bounded by the driver's queue limit. Keep order when someone is called
-- out of turn. Already-open portals and unanswered invites don't block a cast.
function Z.RitualTick(now)
    local queue=D.queue
    local ahead,retries,n=0,0,#queue
    if n==0 or not D.active then return end
    for i=1,n do
        local row=queue[i]
        if row.state=="summoning" then ahead=ahead+1
        elseif row.joined and not row.unavailable and
            (row.state=="portal" and row.warned or row.state=="invited" and row.retry) then
            retries=retries+1
        end
        if not row.joined or row.unavailable then row.joinedForLine=nil end
    end
    -- Interrupted casts and missed prompts take the next slot. A rider
    -- already at the portal never gets a spurious new invitation update.
    local retryAt=ahead
    ahead=ahead+retries
    for i=1,n do
        local row=queue[i]
        if row.state=="portal" and row.warned and row.joined and not row.unavailable then
            retryAt=retryAt+1
        elseif waiting(row) then
            row.joinedForLine=row.joinedForLine or now
            if row.retry then
                row.ahead=retryAt
                retryAt=retryAt+1
            else
                row.ahead=ahead
                ahead=ahead+1
            end
        end
    end
    if not Z.CanSendExtra() then return end
    local helpers=min(2,max(0,(D.crew or 1)-1))
    local sent=0
    for i=1,n do
        cursor=cursor%n+1
        local row=queue[cursor]
        if row.ritualUpdates and waiting(row) and now>=(row.lineNext or 0) then
            local reason=Z.ShardHeld(row) and "stock" or helpers<2 and "crew"
                or InCombatLockdown() and "combat" or "ready"
            if row.lineAhead~=row.ahead or row.lineReason~=reason or row.lineCrew~=helpers
                or now>=(row.lineRefresh or 0) then
                local lo,hi
                if reason=="ready" then lo,hi=estimate(row,now,row.ahead) end
                local seq=(row.lineSeq or 0)+1
                local body=Z.Encode("J",row.id,seq,row.ahead,helpers,reason,lo,hi)
                row.lineNext=now+2
                if not Z.Feedback(row.addr,body) then return end
                row.lineSeq,row.lineRefresh=seq,now+14
                row.lineAhead,row.lineReason,row.lineCrew=row.ahead,reason,helpers
                sent=sent+1
                if sent>=2 or not Z.CanSendExtra() then return end
            end
        end
    end
end

local reasons={stock=true,crew=true,combat=true,ready=true}
function Z.AcceptRitual(f,addr,key)
    local r=Z.ride
    if not r or not r.d.reviews or r.state~="invited" or r.lostAt or r.summonAt or r.landed
        or #f~=7 or r.id~=f[1] or key~=r.key or not Z.SamePeer(r.addr,addr) then return end
    local seq,ahead,helpers=Z.Number(f[2],1,999999),Z.Number(f[3],0,39),Z.Number(f[4],0,2)
    if not seq or seq<=(r.lineSeq or 0) or not ahead or not helpers or not reasons[f[5]]
        or (helpers<2 and f[5]=="ready") or (helpers==2 and f[5]=="crew") then return end
    local lo,hi
    if f[6]~="" or f[7]~="" then
        lo,hi=Z.Number(f[6],1,3600),Z.Number(f[7],1,3600)
        if f[5]~="ready" or ahead==0 or not lo or not hi or hi<lo then return end
    end
    -- A status update cannot accept a ride, change the fare or extend expiry.
    r.lineSeq=seq
    r.line={ahead=ahead,helpers=helpers,reason=f[5],low=lo,high=hi,at=GetTime()}
    Z.Changed()
end

function Z.RitualStatus(r)
    local line=r and r.line
    if line and r.state=="invited" and r.joined and not r.lostAt and not r.summonAt
        and not r.landed and GetTime()-line.at<EXPIRE then return line end
end

function Z.ExpireRitual(r,now)
    if r.line and (r.state~="invited" or r.lostAt or now-r.line.at>=EXPIRE) then
        r.line=nil
        Z.Changed()
    end
end
