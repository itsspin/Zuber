local _,Z=...
local span,day,limit=7200,86400,512
local known={}
for _,dest in ipairs(Z.Places) do known[dest]=true end
local owner,book,slot,current,days,scope
local lastCalls,lastSupply,results

-- A checkmark per stop and two-hour UTC window, regardless of how often
-- anyone calls. Keep no identity, individual timestamps, or message text.
local function load()
    local now=GetServerTime()
    local at=now-now%span
    if owner==Z.char and slot==at then return end
    local saved=Z.char.callWindows
    owner,book,slot,current,days,scope,results=Z.char,{},at,{},nil,nil,nil
    if type(saved)=="table" then
        local recent,previous={},0
        for i=math.max(1,#saved-limit+1),#saved do
            local e=saved[i]
            if type(e)=="table" and known[e.dest] and type(e.scope)=="string"
                and e.scope:match("^[A-J][AH]$") and type(e.at)=="number" and e.at%span==0
                and e.at<=at and e.at>=previous and e.at>=at-14*day then
                local key=e.scope..e.dest
                if recent[key]~=e.at then
                    previous,recent[key]=e.at,e.at
                    book[#book+1]={at=e.at,dest=e.dest,scope=e.scope}
                    if e.at==at then current[key]=true end
                end
            end
        end
    end
    Z.char.callWindows=book
end

function Z.TrimOutlook()
    if Z.char.callWindows then load() end
end

-- Called only after the existing realm, faction, block and sender checks.
function Z.NoteDemand(dest,market)
    if Z.Public(select(2,UnitClass("player")))~="WARLOCK" then return end
    load()
    local key=market..dest
    if current[key] then return end
    if #book==limit then
        local first=table.remove(book,1)
        if first.at==slot then current[first.scope..first.dest]=nil end
        days,results=nil,nil
    end
    current[key]=true
    book[#book+1]={at=slot,dest=dest,scope=market}
end

local function order(a,b)
    if (a.calls>0)~=(b.calls>0) then return a.calls>0 end
    if (a.open==0)~=(b.open==0) then return a.open==0 end
    if a.calls~=b.calls then return a.calls>b.calls end
    if a.open~=b.open then return a.open<b.open end
    if a.days~=b.days then return a.days>b.days end
    return a.dest<b.dest
end

-- Distinguish current calls from patterns. Prior days can never create
-- a live call, fire an alert, change a price or influence rider matching.
function Z.Outlook()
    load()
    local market=(Z.MarketWorld() or "")..(Z.myFaction or "")
    if not days or market~=scope then
        days,scope,results={},market,nil
        for _,e in ipairs(book) do
            if e.scope==market and e.at<slot and (slot-e.at)%day==0 then
                days[e.dest]=(days[e.dest] or 0)+1
            end
        end
    end
    local calls=Z.Calls()
    local supply=(next(calls) or next(days)) and Z.Markets()
    if results and calls==lastCalls and supply==lastSupply then return results,slot end
    lastCalls,lastSupply,results=calls,supply,{}
    local function add(dest,n,prior)
        local m=supply[dest]
        results[#results+1]={dest=dest,calls=n,days=prior,open=m and (m.exact or m).open or 0}
    end
    for dest,n in pairs(calls) do add(dest,n,days[dest] or 0) end
    for dest,n in pairs(days) do if n>=3 and not calls[dest] then add(dest,0,n) end end
    table.sort(results,order)
    return results,slot
end
