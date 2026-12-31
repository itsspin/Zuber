local _,Z=...
local span,day,limit=7200,86400,512
local known={}
for _,dest in ipairs(Z.Places) do known[dest]=true end
local owner,book,slot,current,windows,scope
local none={}

-- A checkmark per stop and two-hour UTC window, regardless of how often
-- anyone calls. Keep no identity, individual timestamps, or message text.
local function load()
    local now=GetServerTime()
    local at=now-now%span
    if owner==Z.char and slot==at then return end
    local saved=Z.char.callWindows
    owner,book,slot,current,windows,scope=Z.char,{},at,{},nil,nil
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
        windows=nil
    end
    current[key]=true
    book[#book+1]={at=slot,dest=dest,scope=market}
end

-- Count only observations from the same UTC window. Day 1 means the
-- previous day at the selected time, even across a midnight boundary.
local function patterns(at)
    local byStop={}
    for _,e in ipairs(book) do
        local age=at-e.at
        if e.scope==scope and age>0 and age<=14*day and age%day==0 then
            local n=age/day
            local h=byStop[e.dest]
            if not h then
                h={days=0,recent=0}
                byStop[e.dest]=h
            end
            h[n]=true
            h.days=h.days+1
            if n<=7 then h.recent=h.recent+1 end
        end
    end
    return {history=byStop}
end

local function historyOrder(a,b)
    if a.days~=b.days then return a.days>b.days end
    if a.weekly~=b.weekly then return a.weekly end
    if a.recent~=b.recent then return a.recent>b.recent end
    if a.open~=b.open then return a.open<b.open end
    return a.dest<b.dest
end

local function order(a,b)
    if (a.calls>0)~=(b.calls>0) then return a.calls>0 end
    if (a.open==0)~=(b.open==0) then return a.open==0 end
    -- Compare recent callers per other open driver. Gaps take priority,
    -- and a crowded stop cannot win by raw calls alone.
    if a.calls*b.open~=b.calls*a.open then return a.calls*b.open>b.calls*a.open end
    if a.calls~=b.calls then return a.calls>b.calls end
    return historyOrder(a,b)
end

local function otherDrivers(supply,dest)
    local m=supply[dest]
    return m and (m.exact or m).open or 0
end

local function unchanged(w,supply)
    if w.supply==supply then return true end
    -- A fare edit or activity at an unrelated stop needn't trigger a
    -- fresh sort, new rows, or a repaint of the activity strips.
    for _,r in ipairs(w.rows) do
        if r.open~=otherDrivers(supply,r.dest) then return false end
    end
    w.supply=supply
    return true
end

-- Distinguish current calls from patterns. Prior days can never create
-- a live call, fire an alert, change a price or influence rider matching.
function Z.Outlook(upcoming)
    load()
    local market=(Z.MarketWorld() or "")..(Z.myFaction or "")
    if not windows or market~=scope then windows,scope={},market end
    local at=upcoming and slot+span or slot
    local w=windows[at]
    if not w then w=patterns(at) windows[at]=w end
    local calls=upcoming and none or Z.Calls()
    local supply=(next(calls) or next(w.history)) and Z.Markets() or none
    if w.rows and calls==w.calls and unchanged(w,supply) then return w.rows,at end
    local rows={}
    local function add(dest,n)
        local h=w.history[dest] or none
        rows[#rows+1]={dest=dest,calls=n,open=otherDrivers(supply,dest),history=h,
            days=h.days or 0,recent=h.recent or 0,weekly=h[7] and h[14] or false}
    end
    for dest,n in pairs(calls) do add(dest,n) end
    for dest,h in pairs(w.history) do if h.days>=3 and not calls[dest] then add(dest,0) end end
    table.sort(rows,upcoming and historyOrder or order)
    w.rows,w.calls,w.supply=rows,calls,supply
    return rows,at
end
