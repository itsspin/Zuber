local _,Z=...
local floor=math.floor
local capacity,lifetime=1024,14*86400
local known={}
for _,dest in ipairs(Z.Places) do known[dest]=true end

-- Store only hourly snapshots, never a driver name, coordinates or individual
-- offer. A single hourly median gets a single vote, regardless of traffic.
local book,activeHour,latest,cached
local function valid(n,low,high)
    return type(n)=="number" and n>=low and n<=high and n%1==0
end
local function scope()
    local w,f=Z.MarketWorld(),Z.myFaction
    if w and w:match("^[A-J]$") and (f=="A" or f=="H") then return w..f end
end

local function load(now)
    if book and now>=activeHour and now<activeHour+3600 then return activeHour end
    local hour=now-now%60-tonumber(date("%M",now))*60
    if book and hour>activeHour then
        local first=1
        while book[first] and book[first].at<=hour-lifetime do first=first+1 end
        if first>1 then
            for i=1,#book do book[i]=book[i+first-1] end
        end
        activeHour,latest,cached=hour,{},nil
        return hour
    end
    local saved=Z.char.fareTrends
    book,latest,activeHour,cached={},{},hour,nil
    if type(saved)=="table" then
        local seen,last={},0
        for i=math.max(1,#saved-capacity+1),#saved do
            local e=saved[i]
            if type(e)=="table" and valid(e.at,math.max(hour-lifetime+1,last),hour) and known[e.dest]
                and type(e.scope)=="string" and e.scope:match("^[A-J][AH]$")
                and valid(e.n,3,512) and valid(e.price,0,99999999) then
                local id=e.scope..e.dest
                if not seen[id] or seen[id]+3600<=e.at then
                    seen[id],last=e.at,e.at
                    local copy={at=e.at,scope=e.scope,dest=e.dest,n=e.n,price=e.price}
                    book[#book+1]=copy
                    if e.at==hour then latest[id]=copy end
                end
            end
        end
    end
    Z.char.fareTrends=book
    return hour
end

function Z.TrimTrends()
    if Z.char.fareTrends then load(GetServerTime()) end
end

function Z.ObserveFares(markets)
    local key=scope()
    if not key then return end
    local hour=load(GetServerTime())
    for dest,market in pairs(markets) do
        local m=market.exact or market
        if known[dest] and m.count>=3 then
            local id=key..dest
            local e=latest[id]
            if not e then
                e={at=hour,scope=key,dest=dest,n=0}
                book[#book+1],latest[id]=e,e
            end
            -- Prefer the broadest sample this hour. Refreshes and replays
            -- of the same crew cannot give it extra weight.
            if m.count>e.n then e.n,e.price,cached=m.count,m.median,nil end
        end
    end
    if #book>capacity then
        local excess=#book-capacity
        for i=1,excess do
            local e=book[i]
            if e.at==hour then latest[e.scope..e.dest]=nil end
        end
        for i=1,#book do book[i]=book[i+excess] end
    end
end

local names={"Night","Morning","Afternoon","Evening"}
local times={"00-06","06-12","12-18","18-24"}
local function median(prices)
    local n=#prices
    if n==0 then return end
    table.sort(prices)
    return floor((prices[floor((n+1)/2)]+prices[floor((n+2)/2)]+1)/2)
end
local function add(group,day,price)
    group[#group+1]=price
    if day~=group.last then group.last,group.days=day,group.days+1 end
end
local function finish(group)
    group.n=#group
    if group.days>=3 and group.n>=5 then
        group.median=median(group)
        group.low=group[math.ceil(group.n/4)]
        group.high=group[math.ceil(group.n*3/4)]
    end
end

-- A local calendar makes the chart legible in the same time convention as
-- the ride log. Walk back from noon to keep date labels stable across DST.
function Z.FareTrend(dest)
    local key=scope()
    if not key or not known[dest] then return end
    local now=GetServerTime()
    local hour=load(now)
    if cached and cached.dest==dest and cached.scope==key then return cached end
    local clock=date("*t",now)
    local noon=now+(12-clock.hour)*3600-clock.min*60-clock.sec
    local report={scope=key,dest=dest,days={},bands={},all={days=0},current=floor(clock.hour/6)+1,peak=0}
    for i=1,4 do report.bands[i]={name=names[i],time=times[i],days=0} end
    local days={}
    for i=1,14 do
        local at=noon-(14-i)*86400
        local day={label=date("%b %d",at),short=date("%d",at)}
        report.days[i]=day
        days[date("%Y%m%d",at)]=day
    end
    for _,e in ipairs(book) do
        if e.scope==key and e.dest==dest then
            local at=e.at
            local day=days[date("%Y%m%d",at)]
            if day then
                day[#day+1]=e.price
                -- A quote must not move its own historical baseline.
                if at<hour then
                    local band=floor(tonumber(date("%H",at))/6)+1
                    add(report.bands[band],day,e.price)
                    add(report.all,day,e.price)
                end
            end
        end
    end
    for _,day in ipairs(report.days) do
        day.n,day.median=#day,median(day)
        if day.median then report.peak=math.max(report.peak,day.median) end
    end
    finish(report.all)
    for _,group in ipairs(report.bands) do finish(group) end
    local same=report.bands[report.current]
    report.basis=same.median and same or report.all.median and report.all or nil
    cached=report
    return report
end

-- A hint only. Compare against both the typical middle half and a minimum
-- difference. Avoid claims about an outlier when the baseline is free.
function Z.UnusualFare(dest,price)
    if not valid(price,0,99999999) or type(Z.char.fareTrends)~="table" or #Z.char.fareTrends<5 then return end
    local report=Z.FareTrend(dest)
    local b=report and report.basis
    if not b or b.median==0 then return end
    local delta=price-b.median
    if math.abs(delta)<math.max(2500,b.median*.5) then return end
    if price>b.high then return "Above usual",b end
    if price<b.low then return "Below usual",b end
end
