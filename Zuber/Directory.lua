local _,Z=...
-- The optional data addon owns both globals. Nothing is recorded by a
-- standalone Zuber installation. Hints are deliberately separate from rows.
local DAY=86400
local data,history,historyCount
local buckets,routes,checked,closedAt={},{},{},{}
local function fresh(stamp,now,ttl)
    return type(stamp)=="number" and stamp%1==0 and stamp<=now+300 and stamp>=now-ttl
end

-- The snapshot dates membership. A driver's timestamp only describes
-- their last reported opening. Zero is an unknown time, never "open now".
local function usable(stamp,shared,now)
    if shared then
        return fresh(data.made,now,DAY) and type(stamp)=="number" and stamp>=0
            and stamp%1==0 and stamp<=now+300
    end
    return fresh(stamp,now,2*DAY)
end

local function scope()
    local w=Z.World()
    if w~="" and (Z.myFaction=="A" or Z.myFaction=="H") then return w..Z.myFaction end
end

local function validName(s)
    return type(s)=="string" and #s<=40 and s:match("^[%a\128-\255][%a\128-\255'%-]* [%a\128-\255][%a\128-\255'%-]*$")
        and Z.Name(s)==s
end

-- Store a bounded set of recent first-hand observations in the helper's
-- own account file. Do not include the rider, trade info, ratings or fares.
local function remember(id,tag,stamp,kind,name,place)
    if not history[id] then
        if historyCount>=256 then
            local oldest,untilTime
            for k,v in pairs(history) do
                if not untilTime or v.stamp<untilTime then oldest,untilTime=k,v.stamp end
            end
            history[oldest]=nil
        else historyCount=historyCount+1 end
    elseif history[id].stamp>stamp then return end
    history[id]={stamp=stamp,line=tag.."|"..stamp.."|"..kind.."|"..name..(place and "|"..place or "")}
end

local function read(line,now,own)
    if type(line)~="string" or #line>140 then return end
    local tag,stamp,kind,tail=line:match("^([A-J][AH])|(%d+)|([ISZRNPX])|(.+)$")
    stamp=tonumber(stamp)
    if not tag or not usable(stamp,kind=="I",now) then return end
    if kind=="I" or kind=="P" then
        if own or tag~=data.scope or not fresh(data.made,now,DAY) then return end
    end
    if kind=="N" or kind=="R" or kind=="P" then
        local idx=Z.Number(tail,1,kind=="N" and 8 or 400)
        if not idx or not fresh(stamp,now,DAY) then return end
        local id=tag..(kind=="N" and "N" or "R")
        if not routes[id] or routes[id].stamp<stamp then
            routes[id]={stamp=stamp,index=idx,public=kind=="P"}
        end
        if own then remember(id,tag,stamp,kind,tail) end
        return
    end
    local name,place=tail:match("^([^|]+)|([^|]*)$")
    if not validName(name) or #place>60 or place:find("[%c~]") then return end
    local k=Z.Key(name)
    if own then remember(tag..k,tag,stamp,kind,name,place) end
    if kind=="X" then
        if own then closedAt[tag..k]=stamp end
        return
    end
    if closedAt[tag..k] and closedAt[tag..k]>=stamp then return end
    local b=buckets[tag]
    if not b then b={byName={}} buckets[tag]=b end
    local item=b.byName[k]
    if item then
        if (item.public==(kind=="I") and item.stamp>=stamp) or (not item.public and kind=="I") then return end
    else
        item={addr=name,key=k}
        b[#b+1]=item
        b.byName[k]=item
    end
    item.stamp,item.public,item.native=stamp,kind=="I",kind=="Z"
    item.place=place~="" and place or nil
end

local function loadRows(rows,limit,now,own)
    if type(rows)~="table" then return end
    for i=1,math.min(#rows,limit) do read(rows[i],now,own) end
end

function Z.InitDirectory()
    data=nil
    if type(ZuberHelperData)~="table" or ZuberHelperData.v~=1 then return end
    data=ZuberHelperData
    if Z.db.helperOff then return end
    local now=GetServerTime()
    history,historyCount,buckets,routes={},0,{},{}
    loadRows(ZuberHelperHistory,256,now,true)
    loadRows(data.routes,40,now)
    -- 2,000 directory entries plus the separately bounded local history.
    loadRows(data.drivers,3024,now)
    for _,b in pairs(buckets) do
        -- Vary the first contact within each half-hour so everyone opening
        -- the board does not ask the same character at once.
        for _,v in ipairs(b) do v.order=math.floor(v.stamp/1800)*1000000+math.random(999999) end
        table.sort(b,function(a,b) return a.order>b.order end)
    end
end

function Z.DirectoryEnabled()
    return data~=nil and not Z.db.helperOff
end

function Z.DirectoryWorld(id)
    if not id or not Z.DirectoryEnabled() or type(data.servers)~="table"
        or not fresh(data.serverTime,GetServerTime(),7*DAY) then return end
    local w=data.servers[id]
    return type(w)=="string" and w:match("^[A-J]$") or nil
end

function Z.DirectoryRoute(native)
    if not Z.DirectoryEnabled() then return end
    local tag=scope()
    local r=tag and routes[tag..(native and "N" or "R")]
    if r and fresh(r.stamp,GetServerTime(),DAY) and (not r.public or fresh(data.made,GetServerTime(),DAY)) then
        return r.index,r.stamp
    end
end

function Z.RecordDirectory(d,route)
    if not Z.DirectoryEnabled() or not history or not d or d.world=="" or d.world~=Z.World()
        or d.faction~=Z.myFaction or Z.char.blocks[d.key] or not validName(d.name) then return end
    local tag,stamp=d.world..d.faction,GetServerTime()
    local place=Z.PlaceAlias(d.dest) or ""
    remember(tag..d.key,tag,stamp,d.native and "Z" or "S",d.name,place)
    if route and (route.index or route.lane) then
        local kind=route.native and "N" or "R"
        remember(tag..kind,tag,stamp,kind,route.index or route.lane)
    end
end

-- A driver signing off takes precedence over an older desktop snapshot,
-- including after a reload. Ignore withdrawals for unknown characters.
function Z.CloseDirectory(key,old)
    if not history or not Z.DirectoryEnabled() then return end
    local tag=scope()
    if not tag or old and old.world~="" and old.world~=Z.World() then return end
    local b=buckets[tag]
    local item=b and b.byName[key]
    local name=item and item.addr or old and old.name
    if not name or not (item or history[tag..key]) or not validName(name) then return end
    local stamp=GetServerTime()
    if item then item.closed=true end
    remember(tag..key,tag,stamp,"X",name,"")
end

function Z.SaveDirectory()
    if not history or not Z.DirectoryEnabled() then return end
    local out,now={},GetServerTime()
    for _,v in pairs(history) do
        if fresh(v.stamp,now,2*DAY) then out[#out+1]=v.line end
    end
    table.sort(out)
    ZuberHelperHistory=out
end

local function valid(item,stamp)
    return not item.closed and item.key~=Z.me and not Z.char.blocks[item.key]
        and usable(item.stamp,item.public,stamp)
end

-- Only borrow unused checks from a visible search. Never use an imported
-- name as a referral source, post a message to chat or initiate a booking.
function Z.DirectoryLead(s,now,rows,closed)
    if not Z.DirectoryEnabled() or not s.world or s.world=="" or s.world~=Z.World()
        or (s.directory or 0)>=2 or s.checks>=(s.place and 5 or 2)
        or now<s.untilAt-(s.place and 41 or 23) then return end
    local b=buckets[scope()]
    if not b or Z.RideConflict() or InCombatLockdown() or IsInInstance and Z.Public(IsInInstance())
        or Z.ride or Z.drive.active or Z.HasDirectoryOpening(s) then return end
    local fallback,stamp=nil,GetServerTime()
    for _,v in ipairs(b) do
        local k=v.key
        if not rows[k] and not closed[k] and not s.skipped[k] and not s.leads[k] and not s.asked[k]
            and (not checked[k] or now>=checked[k]) and valid(v,stamp)
            and (v.native and Z.net.nativeRegistered~=false or not v.native and Z.net.sharedRegistered~=false) then
            if not s.place or v.place==s.place then return v end
            if not v.place and not fallback then fallback=v end
        end
    end
    return fallback
end

function Z.DirectorySent(s,key,now)
    checked[key]=now+1800
    s.directory=(s.directory or 0)+1
    Z.net.directoryChecks=(Z.net.directoryChecks or 0)+1
end

function Z.DirectoryStatus()
    if not data then return "Helper not installed","Optional helper not loaded. Standard discovery is available." end
    if Z.db.helperOff then return "Helper off","Directory checks and local recording are off. Type /zub helper on to resume." end
    local tag=scope()
    if not tag then return "Helper needs realm","Select a specific realm to use driver hints." end
    local list,stamp,count,recent=buckets[tag],GetServerTime(),0,0
    if list then
        for _,v in ipairs(list) do
            if valid(v,stamp) then
                count=count+1
                if fresh(v.stamp,stamp,2*DAY) then recent=recent+1 end
            end
        end
    end
    local hints=count..(count==1 and " hint" or " hints")
    local note="Helper   /   "..Z.WorldLabel().."   /   "..hints.."   /   "..recent.." seen in 48h   /   "..(Z.net.directoryChecks or 0).." checked"
    if Z.DirectoryRoute() or Z.DirectoryRoute(true) then note=note.."   /   route saved" end
    if data.scope and data.scope~="" and data.scope~=tag then note=note..". Shared list is for another realm or side."
    elseif data.scope==tag and not fresh(data.made,stamp,DAY) then note=note..". Sync the desktop helper for a current list." end
    return "Helper   /   "..hints,note
end

function Z.DirectoryCommand(arg)
    if data and (arg=="on" or arg=="off") then
        if Z.ride or Z.drive.active then
            return Z.Notify("Finish your ride or shift before changing helper settings.")
        end
        if arg=="off" then Z.SaveDirectory() end
        Z.db.helperOff=arg=="off" or nil
        if arg=="on" and not history then Z.InitDirectory() end
        Z.RefreshRealm()
        if Z.ResetDirectoryRoute then Z.ResetDirectoryRoute() end
        Z.Changed()
    end
    local _,note=Z.DirectoryStatus()
    Z.Notify(note)
end
