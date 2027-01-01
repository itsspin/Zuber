local _, Z = ...
local rows, closed, count, closedCount = {}, {}, 0, 0
Z.rows = rows
local number = Z.Number
local states = { open = true, busy = true, paused = true }

-- Index live keys only. Match still reads the current quote, eligibility
-- and clock on every click. Empty destinations disappear with the last ad.
local atStop,empty={},{}
function Z.KeysAtStop(dest)
    return atStop[dest] or empty
end

local function unindex(d)
    local keys=atStop[d.dest]
    keys[d.key]=nil
    if not next(keys) then atStop[d.dest]=nil end
end

local function remove(key)
    if rows[key] then
        unindex(rows[key])
        rows[key] = nil
        count = count - 1
        Z.InvalidateMarket()
        Z.Changed()
    end
end

local function close(key, order, now, expired)
    local old=rows[key]
    remove(key)
    if closedCount >= 512 and not closed[key] then return end
    local last=closed[key]
    if not closed[key] then closedCount = closedCount + 1 end
    local entry={order=order or (last and last.order),untilTime=now+300}
    closed[key]=entry
    -- A timeout is different from a driver signing off. Keep at most one
    -- lead per expired direct offer, never its price, seats or availability.
    if expired and old and old.directAt and now-old.directAt<900 and old.world~=""
        and old.state=="open" and old.seats~=0 then
        entry.prior={addr=old.addr,dest=old.dest,world=old.world,at=old.directAt}
    end
end

function Z.Expire(now)
    for key, entry in pairs(closed) do
        if entry.untilTime <= now then
            closed[key], closedCount = nil, closedCount - 1
        end
    end
    for key, d in pairs(rows) do
        if d.expires <= now then close(key, d.order, now, true) end
        if d.refreshAt and d.refreshAt<=now then d.refreshAt=nil Z.Changed() end
    end
end

-- Only the sender can update their advertisement. Relayed names never become listings.
function Z.Advert(kind, f, addr, key, ttl)
    local now, old = GetTime(), rows[key]
    local order = number(f[26], 1, 999999999)
    local last = closed[key]
    if last then last.prior=nil end
    if order then
        if old and old.order and (order < old.order or (order == old.order and kind ~= "X")) then return end
        if last and last.order and last.untilTime > now and order <= last.order then return end
    end
    if kind == "X" then
        if Z.DirectoryEnabled() then Z.CloseDirectory(key,old) end
        close(key, order or (old and old.order), now)
        return
    end
    if #f < 10 or not states[f[7]] or (not old and count >= 512) then return end
    if f[10] ~= Z.myFaction then
        if f[10] == "A" or f[10] == "H" then remove(key) end
        return
    end
    local price = number(f[5], 0, 99999999)
    if not price then remove(key) return end
    local map = number(f[2], 1, 99999)
    local wire = f[1]
    if #wire > 60 then return end
    if Z.Trim(wire) == "" then wire = Z.MapName(map) end
    if not wire then return end
    local dest, region, category, search = Z.PlaceInfo(Z.PlaceCode(wire) or Z.Trim(wire))
    local name = Z.Name(addr)
    local world = (f[29] or ""):match("^[A-J]$") or Z.DetectWorld(f[15])
    local d = {
        key = key, addr = addr, name = name, wire = wire, dest = dest, door = Z.AtDoor(dest,wire), region = region,
        category = category, map = map, x = number(f[3], 0, 1000), y = number(f[4], 0, 1000),
        search = search .. " " .. region:lower() .. " " .. category:lower() .. " " .. key .. " " .. f[6]:lower(),
        price = price, state = f[7], faction = f[10], team = number(f[8], 1, 3), seats = number(f[9], 0, 40),
        queue = number(f[28], 1, 2) or number(f[13], 0, 40) or 0,
        queueKnown = (number(f[28],1,2) or number(f[13],0,40))~=nil,
        world = world, order = order,
        summoner = f[17] and #f[17] >= 2 and #f[17] <= 48 and Z.Name(f[17]) or nil,
        danger = (f[18] or ""):match("^([12]):%d+$"), avg = number(f[21], 1, 3600),
        landings = number(f[22], 1, 99999),
        seen = now, expires = now + ttl, refreshAt=now+120,
    }
    d.reviews, d.reported, d.samples = Z.ReadScore(f[40])
    if f[39] then Z.ReadPace(d,f[39]) end
    d.lists=not d.reviews and (f[11] or "")~=""
    if not old then count = count + 1 end
    if not old or old.dest~=dest then
        if old then unindex(old) end
        local keys=atStop[dest]
        if not keys then keys={} atStop[dest]=keys end
        keys[key]=true
    end
    if last then closed[key], closedCount = nil, closedCount - 1 end
    rows[key] = d
    Z.InvalidateMarket()
    Z.Changed()
    return true
end

local function visible(d, now, world)
    return d.expires > now and (not Z.db.freshOnly or now-d.seen<120)
        and (world == "" or d.world == "" or d.world == world)
end

function Z.Visible(d,now,world)
    return d ~= nil and visible(d, now or GetTime(), world or Z.World())
end

function Z.Available(d)
    return d.state == "open" and d.seats ~= 0
end

Z.sortNames = { "Lowest fare", "Shortest line", "Newest", "SmartMatch", "Trusted", "Destination" }
local hints = {
    "Lowest fare first. Ready drivers appear before busy and paused drivers.",
    "Shortest line first, then lowest fare.",
    "Most recent listing first.",
    "SmartMatch weighs each of the first two riders like 10s and each additional rider like 20s. Each personal star over 3 offsets 10s. Fares and actual queues never change.",
    "Your highest rated drivers first. Ties favor more reviews, then lower fares.",
    "Destinations from A to Z, then lowest fare.",
}
function Z.SortHint(index)
    local hint = hints[index] or hints[4]
    if index == 4 or index == 5 then
        hint = hint .. "\nScores below 3 come last within each availability group."
    end
    return hint
end

-- Congestion affects comparison only. The first two places keep their
-- original weight. Give longer lines more influence at every fare level.
function Z.LineCost(queue)
    return 1000*(queue+math.max(0,queue-2))
end

-- Evaluate each driver's local history at most once per refresh, never in
-- the sort comparator. These three scratch fields stay on the existing row.
local function prepare(d, mode)
    local rank = Z.Available(d) and 0 or d.state == "paused" and 4 or 2
    local value, reviews = d.price, 0
    if mode == 2 then value = d.queue
    elseif mode == 3 then value = -d.seen
    elseif mode == 6 then value = d.dest
    elseif mode == 4 or mode == 5 then
        local avg, n, blocked = Z.Score("driver", d.key)
        if Z.Risk("driver", d.key, avg, n, blocked) then rank = rank + 1 end
        if mode == 4 then
            local credit = avg and math.max(0, avg - 3) or 0
            value = d.price + Z.LineCost(d.queue) - 1000*credit
        else
            value, reviews = -(avg or 0), n
        end
    end
    d._rank, d._value, d._reviews = rank, value, reviews
end

local function compare(a, b)
    if a._area ~= b._area then return not a._area end
    if a._rank ~= b._rank then return a._rank < b._rank end
    if a._old ~= b._old then return not a._old end
    if a._count ~= b._count then return a._count>b._count end
    if a._value ~= b._value then return a._value < b._value end
    if a._reviews ~= b._reviews then return a._reviews > b._reviews end
    if a.price ~= b.price then return a.price < b.price end
    if a.dest ~= b.dest then return a.dest < b.dest end
    return a.key < b.key
end

local function popularOrder(a,b)
    if a.fresh~=b.fresh then return a.fresh>b.fresh end
    if a.total~=b.total then return a.total>b.total end
    if a.low~=b.low then return a.low<b.low end
    return a.dest<b.dest
end

-- Count distinct open drivers at each destination after the rider's filters.
-- Keep the actual quotes and ride IDs on their individual driver rows.
function Z.List(query, saved, ready, browser, exact, board)
    local result, total, suppressed = {}, 0, 0
    local now, world, mode = GetTime(), Z.World(), Z.db.sort
    local groups,places
    if browser then groups,places={},{} end
    -- A typed prefix can resolve a translated name. Keep the browser's
    -- original, case-sensitive resolution when narrowing its snapshot.
    local target
    if board then target=board.target
    elseif not exact and query and query~="" then target=Z.PlaceAlias(query) end
    local popular=browser and Z.db.popular and not exact
    local cards=browser and not (board and board.focus)
    query = Z.Trim(query or ""):lower()
    for _, d in pairs(rows) do
        if visible(d, now, world) then
            total = total + 1
            local open = Z.Available(d)
            if not saved or Z.char.stars[d.key] then
                local include=(not ready or open) and ((exact and (d.dest==exact or Z.NearStop(d,exact))) or
                    (not exact and (query=="" or d.dest==target or d.search:find(query,1,true))))
                local groupOpen=(cards or popular) and open
                local old=browser and (include or groupOpen) and Z.NeedsReply(d,now)
                if groupOpen then
                    local group=groups[d.dest]
                    if not group then
                        group={dest=d.dest,category=d.category,total=0,fresh=0,low=d.price}
                        groups[d.dest]=group
                        places[#places+1]=group
                    end
                    group.total=group.total+1
                    if not old then
                        group.fresh=group.fresh+1
                        -- Never promote an area drop-off as the price of a
                        -- confirmed entrance. Stale prices also stay out.
                        if cards and Z.ExactStop(d,d.dest) then
                            group.exact=(group.exact or 0)+1
                            group.asking=math.min(group.asking or d.price,d.price)
                        end
                    end
                    group.low=math.min(group.low,d.price)
                end
                if include then
                    prepare(d, mode)
                    d._area=exact and not Z.ExactStop(d,exact) or false
                    d._old=old or false
                    d._count=0
                    result[#result + 1] = d
                end
            end
        else
            suppressed = suppressed + 1
        end
    end
    if browser then
        if cards then table.sort(places,popularOrder) end
        if popular then
            for _,d in ipairs(result) do
                local g=groups[d.dest]
                if g then d._count=g.fresh*513+g.total end
            end
        end
    end
    table.sort(result, compare)
    return result, total, suppressed, places
end

-- The board can ask a couple of recent advertisers about other locations.
-- A player-initiated scan takes priority and asks about exactly one stop.
-- Neither reply format is a listing. Only the advertiser's own D can be one.
local scanAfter=0
local function search(place,now)
    return {place=place,world=Z.World(),untilAt=now+(place and 45 or 28),nextAt=now+(place and 0 or 5),
        asked={},skipped={},leads={},nodes={},sources=0,replies=0,found=0,checks=0,open=0,openings={},added=0}
end

function Z.ExpandSearch(now)
    Z.net.lookup=search(nil,now)
end

function Z.ScanReport(s,compact)
    -- The active stop is already in the search box. Keep the counters in
    -- the space beside Watch and paging, even with a long destination.
    local sep=compact and " / " or "   /   "
    local prefix=compact and "" or s.place..sep
    local extra=s.directory and (sep..s.directory.." helper") or ""
    if s.offline then extra=extra..sep..s.offline.." offline" end
    if extra=="" or s.found>0 then extra=extra..sep..s.found..(s.found==1 and " lead" or " leads") end
    return prefix..(s.sources+s.checks).." asked"..extra..sep..s.added.." new"
end

function Z.StopScan()
    local s=Z.net.scan
    if not (s and s.pending and Z.IsOpen() and Z.ui.view=="find") then Z.net.lookup=nil end
    if s then
        if not s.pending then Z.net.lastScan=Z.ScanReport(s) end
        Z.net.scan=nil
        Z.Changed()
    end
end

local function activate(s,now)
    s.pending=nil
    local broad=Z.net.lookup
    -- The general lookup may already have supplied a matching, unverified
    -- lead. Reuse it without asking the same source twice. Never carry over
    -- names with no destination or accept new pages from the old scan.
    if broad and broad.world==s.world and broad.untilAt>now then
        for k,item in pairs(broad.leads) do
            if item.place==s.place and not item.checked and item.age+now-item.at<120 then
                item.carried=true
                s.leads[k],s.found=item,s.found+1
            end
        end
    end
    Z.net.lookup=nil
    if not Z.net.sweep then Z.Discover(true) end
    Z.FocusDiscovery(s,now)
    -- While the first channel is still in its initial private-reply phase,
    -- prioritize its public update. The per-channel quiet times still apply.
    local sweep=Z.net.sweep
    if sweep and sweep.otherAt and sweep.mainAt and now-sweep.at<6 then
        sweep.mainAt,sweep.otherAt=now+1,now+7
    end
end

function Z.StartScan(place,automatic)
    if Z.ride or Z.drive.active then return nil,"Finish your current ride or shift first." end
    if not place or Z.ScanPlace(place)~=place then return nil,"Enter a destination, such as Undercity or UC." end
    local now=GetTime()
    if not automatic and now<scanAfter then return nil,"Listening for listings. Scan again in "..math.ceil(scanAfter-now).."s." end
    local s=search(place,now)
    Z.net.scan=s
    if automatic then
        -- A fast switch, a second click or opening a quote can cancel
        -- this search before it sends anything. Use the existing ticker.
        s.automatic,s.pending,s.nextAt=true,true,now+.8
    else
        scanAfter=now+10
        activate(s,now)
    end
    Z.Changed()
    return true
end

-- A public ad and its private reply can differ by a realm suffix. Two
-- explicit, different suffixes must never be treated as the same address.
function Z.SamePeer(a,b)
    if type(a)~="string" or type(b)~="string" then return false end
    if a==b then return true end
    local function suffix(addr)
        local tail=addr:match("%-([^%-]+)$")
        if tail and (tail:find("%d") or tail:lower():match("^camwow") or tail==Z.localRealm or addr:find(" ",1,true)) then
            return tail:lower()
        end
    end
    local x,y=suffix(a),suffix(b)
    return (not x or not y or x==y) and Z.Key(a)==Z.Key(b)
end

local function lead(s,from,addr,age,place,now)
    if not addr or #addr>40 or not addr:match("^[%a\128-\255][%a\128-\255'%-]* [%a\128-\255][%a\128-\255'%-]*$") then return end
    local k=Z.Key(addr)
    if k==Z.me or k==from or closed[k] or s.asked[k] then return end
    local d=rows[k]
    if d then
        -- A newer report can justify rechecking a busy or old offer. Never
        -- change its price, destination, or state based on the report.
        if d.state=="paused" or (s.world~="" and d.world~="" and s.world~=d.world)
            or (Z.Available(d) and now-d.seen<120) or d.seen>=now-age then return end
    end
    local item=s.leads[k]
    if not item then
        item={addr=addr,source=from,sourceAddr=rows[from].addr,at=now,age=age}
        s.leads[k],s.found=item,s.found+1
    elseif item.source~=from then item.confirmed=true end
    if now-age>item.at-item.age then item.at,item.age=now,age end
    if place then item.located,item.place=true,place end
end

local function readLead(s,from,places,text,now)
    local addr,price,age,index=text:match("^([^:]+):o:(%d+):(%d+):1:(%d+)$")
    if not addr then
        addr,price,age=text:match("^([^:]+):o:(%d+):(%d+):1$")
        index="1"
    end
    local place=places[number(index,1,6)]
    age=number(age,0,659)
    if not place or place=="" or (s.place and place~=s.place) or not age or not number(price,0,99999999) then return end
    lead(s,from,addr,age,place,now)
end

function Z.ScanReply(f,addr,key,now,kind)
    local s=Z.net.scan or Z.net.lookup
    if s and s.pending then s=Z.net.lookup end
    local source=s and s.asked[key]
    local d=rows[key]
    if not source or now-source.at>18 or now>=s.untilAt or not Z.Visible(d) or Z.World()~=s.world
        or not Z.SamePeer(source.addr,addr) or not Z.SamePeer(source.addr,d.addr)
        or not Z.SamePeer(addr,d.addr) then return end
    if kind=="K" then
        -- These names have no destination. For a focused scan only take
        -- them from a driver we just asked who advertises the exact spot.
        if source.names or #f>8 or #f==0 or (s.place and (source.dest~=s.place or d.dest~=s.place)) then return end
        source.names=true
        for _,raw in ipairs(f) do
            local name,minutes=raw:match("^([^:]+):(%d%d?)$")
            if not minutes then lead(s,key,raw,0,nil,now)
            elseif tonumber(minutes)<10 then lead(s,key,name,tonumber(minutes)*60,nil,now) end
        end
    else
        if source.pages>=(s.place and 1 or 2) or f[2]~="s" or #f<5 or #f>10 or #f[3]>60 or f[4]~="" then return end
        source.pages=source.pages+1
        local places={}
        for name in (f[3]..";"):gmatch("([^;]*);") do
            places[#places+1]=Z.PlaceInfo(Z.PlaceCode(name) or name)
        end
        for i=5,#f do readLead(s,key,places,f[i],now) end
    end
    s.replies=s.replies+1
end

local function scanSource(s,now)
    local best,rank
    for k,d in pairs(rows) do
        local here=d.dest==s.place
        local open=Z.Available(d)
        if not s.asked[k] and not s.skipped[k] and not s.leads[k] and visible(d,now,s.world)
            and (not d.lastProbe or now-d.lastProbe>=60)
            and d.state~="paused"
            and ((here and (d.lists or not open or not d.directAt or now-d.directAt>=90)) or (open and d.lists)) then
            -- An exact match can answer both questions in one reply. Prefer
            -- a different server next, then return to the requested spot.
            local n=(here and (s.sources==1 and 5 or 32) or 0)
                +(d.node and not s.nodes[d.node] and 8 or 0)
                +(open and 4 or 0)+(d.lists and 2 or 0)+(d.world~="" and 1 or 0)
                +(now-d.seen<120 and 3 or 0)
            if not best or n>rank or (n==rank and (d.seen>best.seen or (d.seen==best.seen and k<best.key))) then
                best,rank=d,n
            end
        end
    end
    return best
end

local function bestLead(s,now)
    local key,rank
    for k,item in pairs(s.leads) do
        local d,source=rows[k],rows[item.source]
        if not item.checked and item.age+now-item.at<660 and not closed[k] and not s.asked[k]
            and Z.Visible(source) and Z.SamePeer(source.addr,item.sourceAddr)
            and (not d or (d.state~="paused" and (s.world=="" or d.world=="" or d.world==s.world)
                and d.seen<item.at-item.age and (not Z.Available(d) or now-d.seen>=120))) then
            local n=(item.confirmed and 2000 or 0)+(item.located and 1000 or 0)-item.age
            if not rank or n>rank or (n==rank and k<key) then key,rank=k,n end
        end
    end
    return key
end

-- Spend at most one of the existing direct checks on a previously
-- responsive driver when the requested spot has no openings. Neither a
-- timed-out quote nor an ad hidden by the freshness filter is revived.
local function priorOffer(s,now)
    if not s.place or s.world=="" or s.open>0 or s.checkedPrior or now<s.untilAt-37 then return end
    local key,best
    if Z.db.freshOnly then
        for k,d in pairs(rows) do
            if d.dest==s.place and d.world==s.world and Z.Available(d)
                and d.directAt and now-d.seen>=120 and d.expires>now
                and not s.asked[k] and not s.leads[k] and not s.skipped[k]
                and (not d.lastProbe or now-d.lastProbe>=60)
                and (not best or d.directAt>best.at) then
                key,best=k,{addr=d.addr,at=d.directAt}
            end
        end
    end
    for k,entry in pairs(closed) do
        local p=entry.prior
        if p and p.dest==s.place and p.world==s.world and entry.untilTime>now and now-p.at<900
            and not s.asked[k] and not s.leads[k] and not s.skipped[k]
            and (not best or p.at>best.at) then
            key,best=k,p
        end
    end
    return key,best
end

function Z.ScanTick(now,browsing)
    local s=Z.net.scan or Z.net.lookup
    if not s then return end
    if s.world=="" and Z.World()~="" then
        s.world,s.asked,s.leads=Z.World(),{},{}
    end
    if not browsing or Z.World()~=s.world or now>=s.untilAt then
        if browsing and s.place and now>=s.untilAt then Z.ui.Alert(Z.ScanReport(s,true).." / "..s.open.." open") end
        return Z.StopScan()
    end
    local checks=s.checks+(s.failedDirect or 0)
    local sources=s.sources+(s.failedSources or 0)
    if now<s.nextAt or sources+checks>=(s.place and 8 or 4) then return end
    if s.pending then activate(s,now) end
    s.nextAt=now+2
    local key=checks<(s.place and 5 or 2) and bestLead(s,now)
    local item=key and s.leads[key]
    -- Give a second source a turn, then check even a single lead directly.
    -- A lead can never name another source for the same scan.
    local d,prior
    if sources<(s.place and 5 or 2) and (not item or (s.sources<2 and not item.confirmed and not item.carried)) then
        d=scanSource(s,now)
    end
    if not item and not d and checks<5 then
        key,prior=priorOffer(s,now)
        item=prior
    end
    local directory
    -- Give live sources the first four seconds. Then let a known stop
    -- take a turn before unrelated sources can consume the entire scan.
    if Z.DirectoryEnabled() and not prior and (not item and not d or
        s.place and (not d or d.dest~=s.place) and (not item or not s.directory)) then
        local candidate=Z.DirectoryLead(s,now,rows,closed)
        if candidate and (not item and not d or s.place and candidate.place==s.place) then
            key,item,directory,d=candidate.key,candidate,candidate,nil
        end
    end
    if not item and not d then return end
    local direct=not d
    if d then key=d.key else d=rows[key] end
    local addr=d and d.addr or item.addr
    local ok,_,retry,attempted=Z.Probe(addr,key,not direct and (s.place or "") or nil,true,directory and directory.native)
    if not ok then
        if attempted then
            if direct then s.failedDirect=(s.failedDirect or 0)+1
            else s.failedSources=(s.failedSources or 0)+1 end
        end
        if retry=="offline" then
            s.offline=(s.offline or 0)+1
            if directory then Z.DirectorySent(s,key,now,true) end
        end
        if type(retry)=="number" and s.failed~=key then
            s.nextAt,s.failed=retry,key
        elseif prior or directory then s.skipped[key]=true
        elseif direct then item.checked=true
        else s.skipped[key]=true end
        return
    end
    s.failed=nil
    if direct then
        s.checks=s.checks+1
        if directory then Z.DirectorySent(s,key,now) else item.checked=true end
        if prior then
            s.checkedPrior=true
            if closed[key] then closed[key].prior=nil end
        end
    else
        s.asked[key]={at=now,addr=addr,dest=d.dest,pages=0}
        s.sources=s.sources+1
        if d.node then s.nodes[d.node]=true end
    end
    if d then
        Z.NoteContact(d)
        d.lastProbe=now
        if direct or (d.dest==s.place and (not d.directAt or now-d.directAt>=90)) then
            d.checkAt=now
            Z.InvalidateMarket()
            Z.Changed()
        end
    end
    if s.place then Z.net.focused=Z.net.focused+1 end
end

-- Five exact destinations plus one optional alert for saved drivers.
-- Each slot owns its expiry and its one-shot result. The lookup stays
-- constant time on incoming ads. No new ticker, queries or saved state.
local slots,byStop={},{}
Z.alertSlots,Z.alertLimit=slots,5
local sequence=0
function Z.AlertAt(place) return byStop[place] end
function Z.WatchFor(place)
    local w=byStop[place]
    if w and not w.offer then return w end
end

local function held(offer)
    if not offer then return end
    local w=offer.favorite and Z.savedWatch or byStop[offer.rules.place]
    if w and w.offer==offer then return w end
end

-- Legacy callers still see one active destination and the first unread
-- opening. A second reply never changes the target under a player's click.
local function syncAlerts()
    local net=Z.net
    local first,latest,ready=nil,nil,0
    for i=1,#slots+1 do
        local w=slots[i] or Z.savedWatch
        if w then
            if w.offer then
                ready=ready+1
                if not first or w.offer.order<first.order then first=w.offer end
            elseif w.place then latest=w end
        end
    end
    net.watch,net.opening=latest,first
    net.alertCount,net.readyAlerts=#slots+(Z.savedWatch and 1 or 0),ready
    net.alertRevision=(net.alertRevision or 0)+1
    Z.Changed()
    local toast=Z.ui.toast
    if toast and toast.basic.offer and not held(toast.basic.offer) then Z.ui.TradeNote() end
end

local function removeSlot(w)
    if w==Z.savedWatch then Z.savedWatch=nil return end
    byStop[w.place]=nil
    for i,v in ipairs(slots) do
        if v==w then table.remove(slots,i) return end
    end
end

function Z.StopWatch(place)
    if place then
        if not byStop[place] then return end
        removeSlot(byStop[place])
    else
        if #slots==0 and not Z.savedWatch then return end
        for i=#slots,1,-1 do byStop[slots[i].place],slots[i]=nil,nil end
        Z.savedWatch=nil
    end
    syncAlerts()
end

function Z.DismissAlert(offer)
    local w=held(offer)
    if w then removeSlot(w) syncAlerts() return true end
end

-- Conditions are local. Unknown queue length or crew size can never meet
-- an explicit request for an empty line or a full crew.
function Z.MeetsAlert(d,w)
    return (not w.saved or Z.char.stars[d.key])
        and (w.mode~="fastest" or Z.WaitRange(d)~=nil)
        and (w.mode~="line" or d.queueKnown)
        and (not w.fare or d.price<=w.fare)
        and (not w.ahead or d.queueKnown and d.queue<=w.ahead)
        and (not w.fullCrew or d.team==3)
end

local function expired(w,world,now)
    if w.awaitRealm and Z.char.world==1 and world~="" then w.world,w.awaitRealm=world,nil end
    if w.world~=world then return true end
    local offer=w.offer
    if not offer then return now>=w.untilAt end
    return now>=offer.untilAt or not Z.QuoteValid(offer.d,true)
        or not Z.MeetsAlert(Z.rows[offer.d.key],offer.rules)
end

function Z.TickAlerts(now)
    if #slots==0 and not Z.savedWatch then return end
    if Z.drive.active or Z.ride then return Z.StopWatch() end
    local world,changed=Z.World()
    for i=#slots,1,-1 do
        local w=slots[i]
        if expired(w,world,now) then removeSlot(w) changed=true end
    end
    if Z.savedWatch and (not next(Z.char.stars) or expired(Z.savedWatch,world,now)) then
        Z.savedWatch,changed=nil,true
    end
    if changed then syncAlerts() end
end

function Z.SetSavedWatch(on)
    if not on then
        if Z.savedWatch then Z.savedWatch=nil syncAlerts() end
        return true
    end
    if Z.ride or Z.drive.active then return nil,"Finish your ride or shift first." end
    if not next(Z.char.stars) then return nil,"Star a driver on Ride to watch for their openings." end
    if Z.savedWatch then return nil,"Review the current saved driver alert first." end
    Z.savedWatch={world=Z.World(),saved=true,custom=true,untilAt=GetTime()+600,
        awaitRealm=Z.char.world==1 and Z.World()==""}
    syncAlerts()
    return true
end

function Z.Watch(place,options,mode,saved,replace)
    if not place or Z.ScanPlace(place)~=place then return nil,"Choose a destination such as Undercity." end
    if Z.ride or Z.drive.active then return nil,"Finish your ride or shift first." end
    local now=GetTime()
    Z.TickAlerts(now)
    local existing=byStop[place]
    if existing and existing.offer and not existing.offer.simple then return nil,"Review this opening in Ride alerts first." end
    if replace and (existing or replace~=Z.WatchFor(replace.place)) then return nil,"Your alerts changed. Review them first." end
    if not existing and not replace and #slots>=Z.alertLimit then return nil,"All five slots are in use. Manage them in Ride alerts." end
    -- A repeated slash command renews a custom alert without dropping its filters.
    if not options and existing and existing.custom then
        options,mode,saved=existing,existing.mode,existing.saved
    end
    local watch={place=place,world=Z.World(),untilAt=now+600,awaitRealm=Z.char.world==1 and Z.World()==""}
    if options then
        local fare,ahead=options.fare,options.ahead
        if fare~=nil and (type(fare)~="number" or fare%1~=0 or fare<0 or fare>99999999) then
            return nil,"Enter a maximum fare in gold, or leave it blank."
        end
        if ahead~=nil and ahead~=0 and ahead~=1 and ahead~=3 then return nil,"Choose a queue length." end
        watch.fare,watch.ahead,watch.fullCrew,watch.custom=fare,ahead,options.fullCrew==true,true
        watch.mode,watch.saved=mode,saved==true
    end
    if existing or replace then removeSlot(existing or replace) end
    slots[#slots+1],byStop[place]=watch,watch
    syncAlerts()
    return true
end

local function qualifies(d,w)
    if d.key==Z.me or not Z.MeetsAlert(d,w) then return false end
    local excluded=Z.MatchExclusions(d.dest)
    return not (excluded and excluded[d.key]) and not Z.Risk("driver",d.key,nil,nil,nil,d)
        and Z.FareCheck(d.price,nil,d)
end

function Z.AlertQuoteMatches(d,rules)
    return d and Z.World()==rules.world and Z.ExactStop(d,rules.place) and qualifies(d,rules)
end

function Z.AlertOffer(alert)
    if not held(alert) or Z.ride or Z.drive.active or GetTime()>=alert.untilAt or Z.World()~=alert.rules.world then return end
    local d=Z.rows[alert.d.key]
    if d and Z.QuoteValid(alert.d,true) and Z.AlertQuoteMatches(d,alert.rules) and not Z.NeedsReply(d) then return d end
end

local function fires(w,d,prior,now,world)
    if not w or w.offer or w.untilAt<=now or w.world~=world then return false end
    if w.custom then return qualifies(d,w) and not (prior and qualifies(prior,w)) end
    local cap=Z.FareLimit(d)
    return (not cap or d.price<=cap) and not (prior and (not cap or prior.price<=cap))
end

function Z.OfferUpdate(d,old)
    local scan=Z.net.scan
    local stop,saved=byStop[d.dest],Z.savedWatch and Z.char.stars[d.key] and Z.savedWatch
    if (not scan and not stop and not saved) or Z.ride or Z.drive.active or not Z.Visible(d) or not Z.Available(d) then return end
    if not Z.ExactStop(d,d.dest) then return end
    local wasOpen=old and Z.ExactStop(old,d.dest) and Z.Visible(old) and Z.Available(old)
    local world=Z.World()
    if not wasOpen and scan and scan.place==d.dest and scan.world==world and not scan.openings[d.key] then
        scan.openings[d.key],scan.added=true,scan.added+1
    end
    if not stop and not saved or Z.char.world==1 and world=="" then return end
    local now=GetTime()
    local prior=wasOpen and now-old.seen<120 and Z.SamePeer(d.addr,old.addr) and old
    local exact=fires(stop,d,prior,now,world)
    local favorite=saved and Z.ScanPlace(d.dest)==d.dest and fires(saved,d,prior,now,world)
    if not exact and not favorite then return end
    -- If both subscriptions match one packet, retain one review with the
    -- exact stop, original constraints and a live saved-driver check.
    local w=exact and stop or saved
    if exact and favorite then Z.savedWatch=nil end
    if scan and scan.place==d.dest then scan.notified=true end
    local rules={place=d.dest,world=world,fare=w.fare,ahead=w.ahead,fullCrew=w.fullCrew,
        mode=w.mode,saved=w.saved or favorite or false}
    sequence=sequence+1
    local offer={d=d,rules=rules,untilAt=now+45,order=sequence,favorite=not exact,simple=not w.custom and not favorite}
    w.offer=offer
    syncAlerts()
    if Z.net.opening==offer then
        Z.ui.Toast(d.dest.." is open",Z.Cost(d.price).."   /   "..d.name,d.dest,nil,offer)
    end
    Z.Notify(d.dest.." is open for "..Z.Cost(d.price)..". Type /zuber alerts to review.")
end
