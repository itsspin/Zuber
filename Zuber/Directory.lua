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
            local b=buckets[oldest:sub(1,2)]
            local key=oldest:sub(3)
            if b and b[key] and b[key].session then b[key]=nil end
            history[oldest]=nil
        else historyCount=historyCount+1 end
    elseif history[id].stamp>stamp then return end
    history[id]={stamp=stamp,line=tag.."|"..stamp.."|"..kind.."|"..name..(place and "|"..place or "")}
end

-- Keep the live search index in sync with the saved history. Entries learned
-- since login are evicted with that bounded history. A hint is never an ad.
local function indexDriver(tag,k,name,stamp,kind,place,session)
    local b=buckets[tag]
    if not b then b={} buckets[tag]=b end
    local item=b[k]
    if item then
        if not session and ((item.public==(kind=="I") and item.stamp>=stamp) or
            (not item.public and kind=="I")) then return end
    else
        item={key=k,session=session,tie=math.random(999999)}
        b[k]=item
    end
    item.addr,item.closed=name,nil
    item.stamp,item.public,item.native=stamp,kind=="I",kind=="Z"
    item.place=place~="" and place or nil
    -- Spread checks among equally recent sightings without sorting on receipt.
    item.order=math.floor(stamp/1800)*1000000+item.tie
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
    if place~="" then place=Z.PlaceAlias(place) or place end
    if own then remember(tag..k,tag,stamp,kind,name,place) end
    if kind=="X" then
        if own then closedAt[tag..k]=stamp end
        return
    end
    if closedAt[tag..k] and closedAt[tag..k]>=stamp then return end
    indexDriver(tag,k,name,stamp,kind,place)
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
    local kind=d.native and "Z" or "S"
    remember(tag..d.key,tag,stamp,kind,d.name,place)
    indexDriver(tag,d.key,d.name,stamp,kind,place,true)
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
    local item=b and b[key]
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

-- Count only sightings for this stop. Names without a destination do not
-- establish where a driver was seen. A local status query never probes.
function Z.DirectoryHistory(place,scan)
    local tag=Z.DirectoryEnabled() and scope()
    if not tag or not place then return end
    local stamp=GetServerTime()
    -- A burst of unrelated ads can repaint the same empty board many times.
    if scan and scan.historyAt==stamp and scan.historyScope==tag then return scan.historyHint end
    local now,count,last,cooling=GetTime(),0,0,0
    local list=buckets[tag]
    if list then
        for key,v in pairs(list) do
            if v.place==place and valid(v,stamp) then
                count=count+1
                last=math.max(last,v.stamp)
                if (checked[tag..key] or 0)>now then cooling=cooling+1 end
            end
        end
    end
    local hint="Helper history   /   "..count..(count==1 and " driver" or " drivers")
    if last>0 then
        local age=stamp-last
        local elapsed=age>=DAY and math.floor(age/DAY).."d" or age>=3600 and math.floor(age/3600).."h" or Z.Age(age)
        hint=hint.."   /   Last seen "..elapsed.." ago"
    end
    if scan then scan.historyAt,scan.historyScope,scan.historyHint=stamp,tag,hint end
    return hint,cooling
end

-- Exact sightings can use the focused scan's existing five direct checks.
-- Unlocated names and broad searches still stop at two helper checks.
function Z.DirectoryLead(s,now,rows,closed)
    if not Z.DirectoryEnabled() or not s.world or s.world=="" or s.world~=Z.World()
        or s.checks+(s.failedDirect or 0)>=(s.place and 5 or 2)
        or now<s.untilAt-(s.place and 41 or 23) then return end
    local tag=scope()
    local b=buckets[tag]
    if not b or Z.RideConflict() or InCombatLockdown() or IsInInstance and Z.Public(IsInInstance())
        or Z.ride or Z.drive.active or Z.HasDirectoryOpening(s) then return end
    local fallback,exact,stamp=nil,nil,GetServerTime()
    local allowOther=(s.directory or 0)+(s.directoryOffline or 0)<2
    for k,v in pairs(b) do
        local match=s.place and v.place==s.place
        if (match or allowOther and (not s.place or not v.place)) and not rows[k] and not closed[k]
            and not s.skipped[k] and not s.leads[k] and not s.asked[k]
            and (not checked[tag..k] or now>=checked[tag..k]) and valid(v,stamp)
            and (v.native and Z.net.nativeRegistered~=false or not v.native and Z.net.sharedRegistered~=false) then
            if match then
                if not exact or v.order>exact.order then exact=v end
            elseif not fallback or v.order>fallback.order then fallback=v end
        end
    end
    return exact or fallback
end

function Z.DirectorySent(s,key,now,offline)
    checked[scope()..key]=now+1800
    if offline then
        s.directoryOffline=(s.directoryOffline or 0)+1
        return
    end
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
        for _,v in pairs(list) do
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
    local action=(arg or ""):lower()
    if data and (action=="on" or action=="off") then
        if Z.ride or Z.drive.active then
            return Z.Notify("Finish your ride or shift before changing helper settings.")
        end
        if action=="off" then Z.SaveDirectory() end
        Z.db.helperOff=action=="off" or nil
        if action=="on" and not history then Z.InitDirectory() end
        Z.RefreshRealm()
        if Z.ResetDirectoryRoute then Z.ResetDirectoryRoute() end
        Z.Changed()
    elseif Z.DirectoryEnabled() and action~="" then
        local place=Z.ScanPlace(arg)
        if not place then return Z.Notify("Choose a destination, such as /zub helper lhc.") end
        local hint,cooling=Z.DirectoryHistory(place)
        if hint then
            local side=Z.myFaction=="H" and "Horde" or "Alliance"
            local cooldown=cooling>0 and ("   /   "..cooling.." on cooldown") or ""
            return Z.Notify(place.."   /   "..Z.WorldLabel().." "..side.."   /   "..hint..cooldown
                ..". Use /zub scan "..place.." to check live offers.")
        end
    end
    local _,note=Z.DirectoryStatus()
    Z.Notify(note)
end
