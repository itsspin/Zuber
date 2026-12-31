local _, Z = ...
local floor, min = math.floor, math.min
local cache, expires, scope, faction, player
local changed,nextSample,nextTrim=false,0,0
Z.listRevision=0

-- Browsing all realms must never pool separate economies. A manually chosen
-- realm is authoritative when automatic detection is unavailable.
function Z.MarketWorld()
    return Z.char.world == 12 and Z.autoWorld or Z.World()
end

-- Coalesce a burst of advertisements into a single rebuild on the next read.
function Z.InvalidateMarket()
    Z.listRevision=Z.listRevision+1
    cache = nil
    changed=true
end

local function empty(dest)
    return {dest=dest, count=0, open=0, busy=0, queue=0}
end

local function accumulate(m,row)
    if m.count==0 then m.prices,m.sum={},0 end
    m.count = m.count + 1
    m.prices[m.count] = row.price
    m.sum = m.sum + row.price
    m.queue = m.queue + row.queue
    if Z.Available(row) then m.open = m.open + 1 else m.busy = m.busy + 1 end
end

local function add(markets,row)
    local m=markets[row.dest]
    if not m then
        m=empty(row.dest)
        if Z.doors[row.dest] then m.exact=empty(row.dest) end
        markets[row.dest]=m
    end
    accumulate(m,row)
    if m.exact and Z.ExactStop(row,row.dest) then accumulate(m.exact,row) end
end

local function finish(m)
    local prices, n = m.prices, m.count
    if n > 1 then table.sort(prices) end
    local middle = (prices[floor((n+1)/2)] + prices[floor((n+2)/2)]) / 2
    m.low, m.high = prices[1], prices[n]
    m.mean, m.median = floor(m.sum/n + .5), floor(middle + .5)
    -- The fare field takes whole silver. Round once, from the exact median.
    if n >= 3 then m.suggested = min(99999900, floor(middle/100 + .5)*100) end
    m.prices, m.sum = nil, nil
end

-- An empty or placeholder crew name is not a shared identity.
local function driverKey(d)
    if d.summoner then
        local id = Z.Key(Z.Trim(d.summoner))
        if id == player or Z.rows[id] or id:match("^[%a\128-\255][%a\128-\255'%-]* [%a\128-\255][%a\128-\255'%-]*$") then
            return id
        end
    end
    return d.key
end

-- Multiple crew members can advertise one summoner. Prefer that summoner's
-- own quote over any proxy, then the most recent ad with a stable tie-break.
local function sample(now)
    local drivers = {}
    for key, d in pairs(Z.rows) do
        if key ~= player and d.world == scope and d.faction == faction
            and d.state ~= "paused" and now < d.expires
            and now < d.seen+120 and Z.ListingHealth(d,now) ~= "stale" then
            expires = min(expires, d.expires, d.seen+120)
            if d.checkAt and now < d.checkAt+8 then expires = min(expires,d.checkAt+8) end
            local id = driverKey(d)
            local old = drivers[id]
            if id ~= player and (not old or key == id or (old.key ~= id and
                (d.seen > old.seen or (d.seen == old.seen and key < old.key)))) then
                drivers[id] = d
            end
        end
    end
    for _, d in pairs(drivers) do add(cache, d) end
    for _,m in pairs(cache) do
        finish(m)
        if m.exact and m.exact.count>0 then finish(m.exact) end
    end
end

-- Read-only snapshots of asking prices, independent of rider filters, stars,
-- and sorting. Neither a lookup nor a rebuild contacts any other player.
function Z.Markets()
    local now, world = GetTime(), Z.MarketWorld()
    if cache and now < expires and world == scope and Z.myFaction == faction and Z.me == player then
        return cache
    end
    cache, expires, scope, faction, player = {}, math.huge, world, Z.myFaction, Z.me
    if world and world ~= "" and (faction == "A" or faction == "H") then sample(now) end
    return cache
end

function Z.Market(place)
    local name = type(place) == "string" and Z.Trim(place) or ""
    local dest = Z.PlaceInfo(Z.PlaceCode(name) or name)
    return Z.Markets()[dest] or empty(dest)
end

-- Coalesce ad bursts. No market scans on idle clients, no extra channel
-- requests, and no additional ticker for either history or tracked calls.
function Z.MarketTick(now)
    if now>=nextTrim then
        Z.TrimTrends()
        Z.TrimOutlook()
        nextTrim=now+3600
    end
    if changed and now>=nextSample then
        changed,nextSample=false,now+30
        Z.ObserveFares(Z.Markets())
    end
    Z.OpportunityTick(now)
end
