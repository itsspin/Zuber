local _, Z = ...
local D, floor = Z.drive, math.floor
local limit, loaded, started = 8
local openAt,openTime

local function integer(n, cap)
    return type(n)=="number" and n>=0 and n<=cap and n%1==0
end

-- Only aggregates go in saved variables. Rider identities stay in the ride log.
function Z.Shifts()
    local c=Z.char
    if loaded==c and type(c.shifts)=="table" then return c.shifts end
    local old=type(c.shifts)=="table" and c.shifts or {}
    local list={}
    for i=1,math.min(#old,limit) do
        local s=old[i]
        if type(s)=="table" and type(s.dest)=="string" and #s.dest>0 and #s.dest<=60
            and not s.dest:find("[%c|~]") and integer(s.at,GetServerTime())
            and integer(s.seconds,31536000) and integer(s.count,1000000)
            and integer(s.returns,s.count) and integer(s.total,9000000000000)
            and integer(s.tips,s.total) then
            -- Older shifts only measured wall time. Preserve those receipts
            -- without guessing their market or how long intake was open.
            if not integer(s.openSeconds,s.seconds) then s.openSeconds=nil end
            -- Crew shares are percentages of base fares, never of tips.
            -- A shift from before 2.8 has no recorded share, even if a
            -- new agreement now exists with one of the same helpers.
            if not integer(s.accrued,s.total-s.tips) then s.accrued=nil end
            if type(s.world)~="string" or not s.world:match("^[A-J]$") then s.world=nil end
            if s.faction~="A" and s.faction~="H" then s.faction=nil end
            list[#list+1]=s
        end
    end
    loaded,c.shifts=c,list
    return list
end

function Z.ShiftStart()
    local list=Z.Shifts()
    started,openAt,openTime=GetTime(),nil,0
    D.shift={dest=D.dest,at=GetServerTime(),seconds=0,total=0,tips=0,count=0,returns=0,
        openSeconds=0,accrued=0,world=Z.MarketWorld(),faction=Z.myFaction}
    table.insert(list,1,D.shift)
    if #list>limit then table.remove(list) end
end

-- Time state transitions, not ticks. Preserve partial seconds across pauses.
-- Wind-down receipts still belong to the interval that admitted the rider.
function Z.ShiftAvailability(open)
    if not D.shift then return end
    if open and not openAt then
        openAt=GetTime()
    elseif not open and openAt then
        openTime=openTime+math.max(0,GetTime()-openAt)
        openAt=nil
    end
end

local function elapsed()
    return math.max(0,floor(GetTime()-started))
end

function Z.ShiftStop()
    Z.CloseClickerShift()
    if not D.shift then return end
    Z.ShiftAvailability(false)
    D.shift.seconds=elapsed()
    D.shift.openSeconds=math.min(D.shift.seconds,floor(openTime))
    started,D.shift=nil,nil
end

-- Recent return trips are informational only and never affect the queue.
function Z.IsRepeatRider(row)
    local current=row.entry
    if current and type(current.serial)~="number" then return false end
    local world=current and current.world or Z.MarketWorld()
    if not world or world=="" then return false end
    local fares=Z.char.fares
    for i=1,math.min(#fares,40) do
        local e=fares[i]
        if type(e)=="table" and e.key==row.key and e.status=="paid"
            and type(e.amount)=="number" and type(e.price)=="number" and e.amount>=e.price
            and e.world==world and e.faction==Z.myFaction and type(e.serial)=="number"
            and (not current or e.serial<current.serial)
            and Z.SamePeer(e.addr,row.addr) then
            return true
        end
    end
    return false
end

-- A trade can finish after closing a listing. Credit the original shift only.
function Z.ShiftReceipt(row)
    local s,e=row.shift,row.entry
    if not s or row.shiftCounted or not e or e.status~="paid" or not e.amount or e.amount<e.price then return end
    row.shiftCounted=true
    s.total=s.total+e.amount
    s.tips=s.tips+e.amount-e.price
    s.count=s.count+1
    if Z.IsRepeatRider(row) then s.returns=s.returns+1 end
    if s==D.shift then D.earned,D.paid=s.total,s.count end
end

function Z.OpenSeconds(s)
    if s==D.shift then return floor(openTime+(openAt and math.max(0,GetTime()-openAt) or 0)) end
    return s.openSeconds
end

function Z.OpenPace(total,seconds)
    -- A single fast payment at the start would give a misleading rate.
    return seconds and seconds>=60 and floor(3600*total/seconds+.5) or nil
end

function Z.ShiftPace(s)
    local seconds=s==D.shift and elapsed() or s.seconds
    local open=Z.OpenSeconds(s)
    return seconds,Z.OpenPace(s.total,open),open
end

-- A local estimate based on settled receipts and the crew terms at the
-- time of each trade. Settling up with a helper is a separate manual step.
-- Reusing the caller's table avoids allocations during a live countdown.
function Z.ShiftLedger(s,out)
    if not s then return end
    out=out or {}
    local open=Z.OpenSeconds(s)
    local base=s.total-s.tips
    local accrued=integer(s.accrued,base) and s.accrued or nil
    local net=accrued and s.total-accrued or nil
    out.gross,out.base,out.tips=s.total,base,s.tips
    out.accrued,out.net=accrued,net
    out.perHour=net and Z.OpenPace(net,open) or nil
    out.count,out.open=s.count,open
    return out
end

-- A nil rate divides equally between the driver and all clickers.
-- Rates are per clicker. Leave indivisible copper with the driver.
function Z.ShiftSplit(s,helpers,rate)
    if not integer(helpers,4) or helpers<1 then return end
    if rate and (not integer(rate,25) or rate*helpers>100) then return end
    local each=rate and floor(s.total*rate/100) or floor(s.total/(helpers+1))
    return each,s.total-each*helpers
end
