local _,Z=...
local recent=7*86400
local snapshot,markets,signals,validUntil,changed
local pin,realm,faction,watch
local nextOpportunity=0
local paceCache

function Z.TrackSpot(dest)
    if dest and (Z.MarketWorld()=="" or Z.ScanPlace(dest)~=dest) then return end
    if dest~=pin or realm~=Z.MarketWorld() or faction~=Z.myFaction then watch=nil end
    pin,realm,faction=dest,Z.MarketWorld(),Z.myFaction
    Z.Changed()
    return true
end

function Z.TrackedSpot()
    if realm~=Z.MarketWorld() or faction~=Z.myFaction then pin,watch=nil,nil end
    return pin
end

function Z.OpportunityEnabled()
    return watch~=nil and Z.TrackedSpot()~=nil
end

function Z.SetOpportunity(on)
    if on and (not Z.TrackedSpot() or Z.Public(select(2,UnitClass("player")))~="WARLOCK") then return end
    watch=on and (watch or {}) or nil
    Z.Changed()
    return true
end

-- Local, session-only alerts. Z.Calls counts a sender at most once over
-- five minutes. Queues and past receipts never imply a rider is waiting.
function Z.OpportunityTick(now)
    if not watch then return end
    local dest=Z.TrackedSpot()
    if not dest then return end
    local n=Z.Calls()[dest] or 0
    if n<2 then watch.since,watch.sent=nil,nil return end
    local market=Z.Market(dest)
    if (market.exact or market).open>0 then watch.since,watch.sent=nil,nil return end
    if watch.sent or now<nextOpportunity then return end
    if not watch.since then watch.since=now return end
    local drive=Z.drive
    if now<watch.since+5 or Z.ride or Z.trade or InCombatLockdown() or Z.ClickerPay.Helping()
        or Z.net.ready==0 or Z.net.opening
        or drive.active and (#drive.queue>0 or drive.winding or drive.short or drive.shardPaused or Z.PlaceInfo(drive.dest)==dest)
        or Z.ui.toast and Z.ui.toast:IsShown() then return end
    watch.sent,nextOpportunity=true,now+300
    local name=Z.doors[dest] and Z.doors[dest].label or dest
    Z.ui.Toast(name,n.." calls in 5 min   /   No open drivers")
    Z.Notify(name.." had "..n.." calls in 5 min and no open drivers. Check /zuber scout before moving.")
end

function Z.ScoutChanged()
    changed=true
    paceCache=nil
end

-- A short queue with no alternatives is a more useful lead than an
-- isolated low price. Never infer waiting riders from a full party alone.
local function better(a,b)
    if a.live~=b.live then return a.live>b.live end
    if a.open~=b.open then return a.open<b.open end
    if a.paid~=b.paid then return a.paid>b.paid end
    if a.busy~=b.busy then return a.busy>b.busy end
    return a.dest<b.dest
end

local function build(current,calls,now)
    local rows,index={},{}
    local function add(dest,m)
        m=m.exact or m
        local _,_,category=Z.PlaceInfo(dest)
        if category=="Other" then return end
        local s={dest=dest,category=category,paid=0,calls=calls[dest] or 0,open=m.open,busy=m.busy,
            queue=m.queue,mean=m.mean,median=m.median,count=m.count}
        index[dest]=s
        rows[#rows+1]=s
        return s
    end
    for dest,m in pairs(current) do add(dest,m) end
    for dest in pairs(calls) do
        if not index[dest] then add(dest,Z.Market(dest)) end
    end
    local world=Z.MarketWorld()
    validUntil=math.huge
    -- This character's own verified fares are a separate historical hint.
    -- Legacy receipts without a world are only usable on the detected realm.
    for i=1,math.min(40,#Z.char.fares) do
        local e=Z.char.fares[i]
        if type(e)=="table" and type(e.at)=="number" and type(e.dest)=="string"
            and now>=e.at and now<e.at+recent and e.status=="paid"
            and type(e.amount)=="number" and type(e.price)=="number" and e.amount>0 and e.amount>=e.price
            and world~="" and world==(e.world or Z.autoWorld)
            and (not e.faction or e.faction==Z.myFaction) then
            local dest=Z.PlaceInfo(e.dest)
            local s=index[dest] or add(dest,Z.Market(dest))
            if s then
                s.paid=s.paid+1
                -- Keep the fare, never the tip or payer. A past drop near
                -- a dungeon does not establish its entrance price.
                if e.world==world and e.faction==Z.myFaction and e.price>0 and e.price<=99999999 and e.price%1==0 and
                    (not Z.doors[dest] or Z.AtDoor(dest,e.dest)) then
                    local prices=s.receipts or {}
                    prices[#prices+1]=e.price
                    s.receipts=prices
                end
                validUntil=math.min(validUntil,e.at+recent)
            end
        end
    end
    for _,s in ipairs(rows) do
        -- Cap the influence of a single self-reported long line.
        -- Calls and existing queues may refer to the same players. Compare
        -- the stronger signal instead of adding the two counts.
        s.live=math.max(math.min(8,s.queue),math.min(8,s.calls*2))/(1+s.open)
    end
    table.sort(rows,better)
    return {rows=rows,index=index}
end

function Z.Scout()
    local current,calls,now=Z.Markets(),Z.Calls(),GetServerTime()
    if changed or not snapshot or markets~=current or signals~=calls or now>=validUntil then
        markets,signals,snapshot,changed=current,calls,build(current,calls,now),nil
    end
    return snapshot
end

local function byPace(a,b)
    if a.rate~=b.rate then return (a.rate or -1)>(b.rate or -1) end
    if a.seconds~=b.seconds then return a.seconds>b.seconds end
    return a.dest<b.dest
end

-- Personal results never influence the public board or rider ordering.
-- Pool receipts and time instead of averaging rates from unequal shifts.
function Z.ScoutPace()
    local shifts,current,world=Z.Shifts(),Z.Markets(),Z.MarketWorld()
    local active=Z.drive.shift
    local seconds=active and Z.OpenSeconds(active)
    if paceCache and paceCache.shifts==shifts and paceCache.latest==shifts[1]
        and paceCache.markets==current and paceCache.seconds==seconds then return paceCache end
    local rows,index={},{}
    for _,shift in ipairs(shifts) do
        local open=Z.OpenSeconds(shift)
        if open and open>0 and world~="" and shift.world==world and shift.faction==Z.myFaction then
            local dest,_,category=Z.PlaceInfo(shift.dest)
            local s=index[dest]
            if not s then
                local m=Z.Market(dest)
                s={dest=dest,category=category,open=m.open,busy=m.busy,count=m.count,live=0,
                    shifts=0,rides=0,seconds=0,total=0}
                rows[#rows+1],index[dest]=s,s
            end
            s.shifts=s.shifts+1
            s.rides=s.rides+shift.count
            s.seconds=s.seconds+open
            s.total=s.total+shift.total
        end
    end
    for _,s in ipairs(rows) do s.rate=Z.OpenPace(s.total,s.seconds) end
    table.sort(rows,byPace)
    paceCache={rows=rows,index=index,markets=current,latest=shifts[1],shifts=shifts,seconds=seconds}
    return paceCache
end
