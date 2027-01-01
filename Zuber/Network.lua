local _, Z = ...
-- The service names below are used for wire compatibility and conflict checks.
local PREFIX, STEM, LEGACY = "WUBER", "Wuber", "WuberNet"
local NATIVE, CREW = "ZUBER", "WUBERT"
local paths = {"Ride", "Lift", "Road", "Trip", "Fare", "Route", "Wheel", "Lane", "Mile", "Path", "Hop", "Way"}
local net = {routes = {}, ready = 0, received = 0, sent = 0, failures = 0, publicAds = 0, directAds = 0,
    checks = 0, unreachable = 0, shared = 0, focused = 0}
Z.net = net
net.alertCount,net.readyAlerts=0,0
local byName, nextJoin, checkAt, nextAsk = {}, 0, 0, 0
local indexed, preferred, visit = {}, nil, nil
local lanes,MAX_LANES={},8
local recentPeers,windowAt,peerCount={},0,0
net.nativeReady,net.nativeAds,net.nativeQueries,net.sharedReady=0,0,0,0
local MAX_ROUTE, SEARCH_GAP = 400, 75
local REGULAR_CHECKS, STOP_CHECKS = 3, 4
local lastSearch = -SEARCH_GAP
local marked, channelCount = {}, 0
net.refused,net.alternates,net.stops=0,0,0
local credit, updated, hold = 4, 0, 0
local contacts, misses, probes = {}, {}, {}
local CONTACT_TTL, MISS_TTL, RETRY = 30, 120, 45
local otherManagers={"Wuber","Wyft"}

-- Leave a credit for time-sensitive replies, cancellations and receipts.
function Z.CanSendExtra()
    local t=GetTime()
    return t>=hold and credit+t-updated>=2
end

function Z.RideConflict()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if type(loaded) ~= "function" then return false end
    for _, name in ipairs(otherManagers) do
        local ok, value = pcall(loaded,name)
        if ok and Z.Public(value) then return true end
    end
    return false
end

-- Forever can span several server nodes. Only send our own numeric server
-- and the selected ruleset. Never learn the player's world from other clients.
function Z.ServerID()
    if not net.server and type(UnitGUID)=="function" then
        local ok, guid=pcall(UnitGUID,"player")
        if ok and type(Z.Public(guid))=="string" then
            local id=tonumber(guid:match("^Player%-(%d+)%-%x+$"))
            if id and id>0 and id<10000000 then net.server=id end
        end
    end
    return net.server
end

function Z.RealmTag()
    local world,id=Z.World(),Z.ServerID()
    if world~="" and id then return world..id end
end

local function realmCode(tag)
    if type(tag)=="string" and #tag<=8 then
        local w,n=tag:match("^([A-J])([1-9]%d*)$")
        if w then return w,tonumber(n) end
    end
end

function Z.RealmMatches(tag)
    local code,id=realmCode(tag)
    local world=Z.World()
    return not code or world=="" or code==world or id==Z.ServerID()
end

-- A burst of driver replies incurs at most one pending redraw. This keeps
-- clicks and updates responsive without running another UI ticker.
local liveViews={find=true,trip=true,choices=true,nearby=true}
local function listingView()
    if not Z.IsOpen() or not liveViews[Z.ui.view] then return false end
    -- Only pending quotes and replacement offers need a quick repaint.
    -- An active ride advances on its own events and the normal clock.
    return Z.ui.view~="trip" or not Z.ride and (not Z.summary or Z.summary.fallback)
end
local function listingChanged()
    if net.paint or not (listingView() or Z.ui.ExpressShown()) then return end
    net.paint=true
    C_Timer.After(.12,function()
        net.paint=nil
        if not Z.dirty then return end
        if Z.ui.ExpressShown() then Z.ui.ExpressTick(GetTime())
        elseif listingView() then Z.ui.Draw() end
    end)
end
local function transmit(dist, target, text, prefix)
    if not text or not target or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then
        return nil, "Messaging is unavailable."
    end
    local t = GetTime()
    credit, updated = math.min(4, credit + t - updated), t
    if credit < 1 or t < hold then return nil, "Chat is busy. Try again shortly." end
    credit = credit - 1
    local ok, first, second = pcall(C_ChatInfo.SendAddonMessage, prefix or PREFIX, text, dist, target)
    local result = Z.Public(second)
    if result == nil then result = Z.Public(first) end
    if not ok or result == false or (type(result) == "number" and result ~= 0) then
        net.failures = net.failures + 1
        if result == 3 or result == 8 or result == 11 then hold = t + 3 end
        if dist == "CHANNEL" and result == 7 then
            for _, r in ipairs(net.routes) do
                if r.id == target then r.id, r.retry = nil, t + 300 end
            end
            checkAt = 0
        end
        if dist=="WHISPER" and result==12 then
            return nil,"That player is offline.","offline"
        end
        return nil, "The game did not send that message. Try again shortly.","failed"
    end
    net.sent = net.sent + 1
    return true
end

local function channelID(name)
    if not GetChannelName then return end
    local ok, id = pcall(GetChannelName, name)
    if ok and type(Z.Public(id)) == "number" and id > 0 then return id end
end

-- Duplicate registration can return false even when another loaded addon
-- registered the prefix first. Prefer the game's membership check where
-- available. Missing or private results are not evidence of a failed join.
local function register(prefix)
    local api=C_ChatInfo
    local result
    if api and api.RegisterAddonMessagePrefix then
        local ok,value=pcall(api.RegisterAddonMessagePrefix,prefix)
        value=Z.Public(value)
        if not ok then result=false
        elseif type(value)=="boolean" then result=value end
    else result=false end
    if api and api.IsAddonMessagePrefixRegistered then
        local ok,value=pcall(api.IsAddonMessagePrefixRegistered,prefix)
        value=Z.Public(value)
        if ok and type(value)=="boolean" then result=value end
    end
    return result
end

local function viewingOffers()
    if Z.ride or Z.drive.active then return false end
    if Z.ui.ExpressShown() then return true end
    return Z.IsOpen() and (Z.ui.view=="find" or Z.ui.view=="drive" or Z.ui.view=="market" and not Z.ui.market.trendDest
        or Z.ui.view=="stops" or Z.ui.view=="demand")
end

local function pauseReason()
    if Z.ride or Z.drive.active then return "during a ride or shift" end
    if Z.RideConflict() then return "while another ride addon is active" end
    if InCombatLockdown() then return "during combat" end
    if IsInInstance and Z.Public(IsInInstance()) then return "inside an instance" end
    if not JoinTemporaryChannel or not LeaveChannelByName or not GetChannelList then
        return "without temporary channel support"
    end
end

-- Read-only status for the browser and slash diagnostics. In particular, an
-- empty board isn't evidence of a disconnected player or a failed channel.
function Z.DiscoveryHealth()
    if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then
        return "Offline","The game's addon messaging service is unavailable.","warn"
    end
    if net.nativeRegistered==false or net.sharedRegistered==false then
        if net.nativeRegistered==false and net.sharedRegistered==false then
            return "Offline","Listing messages failed to register. Try /reload.","warn"
        end
        return "Limited",(net.nativeRegistered==false and "Zuber" or "Shared")..
            " listing messages did not register. Try /reload.","warn"
    end
    if Z.myFaction=="" then return "Waiting","Waiting for the game to identify your faction.","wait" end
    if net.ready==0 then
        if net.full then return "Blocked","Free a custom chat channel so Zuber can connect.","warn" end
        if InCombatLockdown() then return "Waiting","Zuber will join the summon channels after combat.","wait" end
        return "Joining","Connecting to your faction's summon channels.","wait"
    end
    if Z.char.world==1 and Z.autoWorld=="" then
        return "Realm?","Auto is still checking your realm. Select it in Settings if needed.","warn"
    end
    if Z.char.world~=1 and Z.char.world~=12 and Z.autoWorld~="" and Z.autoWorld~=Z.World() then
        return "Realm?","Your manual filter differs from "..Z.worldNames[Z.autoWorld:byte()-63]..". Check Settings.","warn"
    end
    if GetTime()<hold then return "Busy","The game is limiting messages. Try again in a few seconds.","wait" end
    if net.nativeReady==0 or (net.factionReady or 0)==0 then
        local missing=net.nativeReady>0 and "Shared faction" or (net.factionReady or 0)>0 and "Zuber" or "Zuber and faction"
        return "Limited",missing.." channels are missing. "..(net.full and "Free a custom chat channel."
            or "Check /zuber status for details."),net.full and "warn" or "wait"
    end
    if net.searching and viewingOffers() then
        local reason=pauseReason()
        if reason then return "Paused","Extra channel checks pause "..reason..". Existing listings remain usable.","wait" end
        if net.searching.goal then return "Looking","Checking more channels for "..net.searching.goal.place..".","wait" end
        if not net.lastLocal then
            return "Looking","Checking for local drivers. Keep the browser open to search additional channels.","wait"
        end
    end
    if net.quiet then
        return "Quiet","No recent local driver offers. Refresh to check again or use /zuber status for details.","warn"
    end
    local realm=Z.WorldLabel()
    if Z.char.world==1 then realm=realm.." via "..Z.realmSource end
    return "Live",Z.NetworkLabel().."   /   "..realm,"ok"
end

function Z.NetworkLabel()
    local native=net.nativeRegistered==false and "Zuber unavailable" or net.nativeReady>0 and "Zuber online" or "Zuber connecting"
    local shared=net.sharedRegistered==false and "Shared unavailable" or net.sharedReady
        ..(net.sharedReady==1 and " shared channel" or " shared channels")
    return native.."   /   "..shared
end

function Z.NativeReport()
    local names={}
    for _,r in ipairs(lanes) do if r.id then names[#names+1]=r.name end end
    return string.format("Zuber network   /   %s   /   %d checks, %d driver updates.",
        #names>0 and table.concat(names,", ") or "connecting",net.nativeQueries,net.nativeAds)
end

function Z.NativeLabel()
    if net.nativeRegistered==false then return "Unavailable" end
    for _,r in ipairs(lanes) do
        if r.id then
            return r.name..(net.nativeReady>1 and "  +  "..(net.nativeReady-1) or "")
        end
    end
    return net.sharedReady>0 and net.sharedRegistered~=false and "Shared only" or "Connecting"
end

function Z.RouteReport()
    local routes,inactive={},0
    for _,r in ipairs(net.routes) do
        if marked[r.name:lower()] then inactive=inactive+1 end
        if r.id and r.index then routes[#routes+1]=tostring(r.index) end
    end
    return string.format("Shared routes %s. %d inactive, %d refusals. Extra checks covered %d regular and %d rotating channels.",
        #routes>0 and table.concat(routes,", ") or "pending",inactive,net.refused,net.alternates,net.stops)
end

-- The client can renumber channels between reconciliation ticks, e.g. on
-- entering a city. Never send to the previous occupant of a channel slot.
local function current(r)
    if not r or not r.id or r.pending or r.visiting or marked[r.name:lower()] then return end
    local id = channelID(r.name)
    if id ~= r.id then r.id, checkAt = id, 0 end
    if id then return r end
end

local function nativeRoute(except)
    for _,r in ipairs(lanes) do
        if r~=except and current(r) then return r end
    end
end

local function primary(discoveryTime)
    local first,best
    local now=discoveryTime or GetTime()
    for _, r in ipairs(net.routes) do
        if not r.native and r.id and current(r) then
            if r.liveAt and now-r.liveAt<150 and (not best or r.liveAt>best.liveAt) then best=r end
            first = first or r
        end
    end
    return best or current(preferred) or first or nativeRoute()
end

function Z.Broadcast(body, channel)
    local r
    if channel then r = current(byName[channel:lower()]) else r = primary() end
    if not r then
        checkAt = 0
        return nil, "Waiting for an open summon channel."
    end
    local ok,err = transmit("CHANNEL", r.id, body,r.native and NATIVE or PREFIX)
    if ok then return true, nil, r.name end
    return nil,err
end

-- Publish one sequence number across both networks. Reserve the last token
-- for a player action when sending additional copies of a listing.
function Z.PublishListing(body,published)
    local shared,first=primary(),nativeRoute()
    local second=first and nativeRoute(first)
    local sent,err,partial
    local function send(r)
        if not r then return end
        if sent and credit+GetTime()-updated<2 then partial=true return end
        local ok,why,name=Z.Broadcast(body,r.name)
        if ok then sent,published[name]=true,true
        else err=why end
    end
    send(first)
    if shared and not shared.native then send(shared) end
    send(second)
    if sent then return true,nil,partial end
    return nil,err or "Waiting for an open summon channel."
end

function Z.Whisper(addr, body, native)
    if native==nil and addr and body then
        local kind=body:sub(1,1)
        local trip=Z.ride or (Z.summary and Z.summary.trip)
        local d
        if kind=="Q" or (kind=="R" and not Z.ride) then d=Z.rows[Z.Key(addr)]
        elseif trip and trip.addr==addr then d=trip.d end
        native=d and d.addr==addr and d.native
    end
    if native and body and body:sub(1,4)=="T~1~" then body=body.."~driver" end
    local ok,err,outcome=transmit("WHISPER", addr, body,native and NATIVE or PREFIX)
    if ok and body:sub(1,4)=="R~1~" then Z.NoteContact(Z.rows[Z.Key(addr)]) end
    return ok,err,outcome
end

function Z.Feedback(addr, body)
    return transmit("WHISPER", addr, body, NATIVE)
end

-- A confirmed rider call uses one existing faction route. No broadcast
-- on the legacy channel and no retry if the game rejects the message.
function Z.SendCall(body)
    local route=nativeRoute() or primary()
    if route and not route.legacy then return transmit("CHANNEL",route.id,body,NATIVE) end
    for _,r in ipairs(net.routes) do
        if not r.legacy and current(r) then
            return transmit("CHANNEL",r.id,body,NATIVE)
        end
    end
    return nil,"Waiting for your faction channel."
end

function Z.CrewWhisper(addr,body)
    return transmit("WHISPER",addr,body,CREW)
end

function Z.NoteContact(d)
    if not d or not d.key then return end
    local row=Z.rows[d.key]
    if row and row.addr==d.addr then
        contacts[d.key]={addr=row.addr,name=row.name,at=GetTime()}
    end
end

-- Match the localized game error literally on both sides of its name slot.
-- Ignore general status lines, similar names, and old replies. Never filter
-- the game's chat, or mistake a quiet addon for a disconnected character.
function Z.SystemNotice(message)
    if not next(contacts) or type(Z.Public(message))~="string" then return end
    local format=ERR_CHAT_PLAYER_NOT_FOUND_S or "No player named '%s' is currently playing."
    local a,b=format:find("%s",1,true)
    if not a then a,b=format:find("%1$s",1,true) end
    if not a then return end
    local suffix=#format-b
    if #message<a+suffix or message:sub(1,a-1)~=format:sub(1,a-1)
        or message:sub(#message-suffix+1)~=format:sub(b+1) then return end
    local who=message:sub(a,#message-suffix):lower()
    local key,now=Z.Key(who),GetTime()
    local contact,row=contacts[key],Z.rows[key]
    if not contact or now-contact.at>CONTACT_TTL or not row or not Z.SamePeer(contact.addr,row.addr) then return end
    if who~=contact.addr:lower() and who~=contact.name:lower() and who~=contact.name:lower():gsub(" ","-")
        and who~=contact.addr:lower():gsub(" ","-") then return end
    if Z.GroupUnit(key) then return end
    contacts[key]=nil
    misses[key]={addr=contact.addr,untilAt=now+MISS_TTL}
    net.unreachable=net.unreachable+1
    Z.Advert("X",{},row.addr,key)
    if Z.DriverUnreachable then Z.DriverUnreachable(key) end
    if Z.IsOpen() and Z.ui.view=="trip" and Z.ui.quote and Z.ui.quote.key==key then
        Z.ui.Alert("The game couldn't reach this driver. Try another listing.")
    end
    listingChanged()
    return true
end

function Z.ListingHealth(d,now)
    local row=d and Z.rows[d.key]
    if not row or row.addr~=d.addr then return "stale" end
    now=now or GetTime()
    if row.checkAt and now-row.checkAt<8 then return "checking" end
    if row.checkAt and row.seen<=row.checkAt and (not row.directAt or row.directAt<row.checkAt) then return "stale" end
    if row.directAt and now-row.directAt<90 then return "direct" end
    if now-row.seen>=120 then return "stale" end
    if not row.sameServer and (row.world=="" or Z.World()=="") then return "unknown" end
    return "recent"
end

-- Share one small budget between the selected driver and destination scans.
-- A lookup never consumes the last token needed for an interactive booking.
local function question(place)
    return Z.Encode("Q","","","",place,place and "s" or "","","Zuber-"..Z.VERSION,"",Z.RealmTag())
end

function Z.Probe(addr,key,place,lookup,native)
    local now=GetTime()
    while probes[1] and now-probes[1].at>=60 do table.remove(probes,1) end
    local searches,manual=0,0
    for _,p in ipairs(probes) do
        if p.key==key and (now-p.at<RETRY or (place and p.list)) then
            return nil,"This driver was checked recently.","skip"
        end
        if p.lookup then searches=searches+1 else manual=manual+1 end
    end
    if misses[key] then return nil,"This driver was unreachable.","skip" end
    -- Keep room for checks on offers the player actually selects.
    if #probes>=12 or (lookup and searches>=10) or (not lookup and manual>=8) then
        return nil,"Try checking again shortly.",probes[1].at+60
    end
    if credit+now-updated<2 or now<hold then return nil,"Chat is busy. Try again shortly.",now+2 end
    local ok,err,outcome=Z.Whisper(addr,question(place),native)
    if not ok then
        -- Count actual API attempts against the rolling discovery budget.
        -- Only a temporary failure can retry the same name on the next tick.
        if lookup and outcome then
            probes[#probes+1]={at=now,key=outcome=="offline" and key or nil,lookup=true}
        end
        if outcome=="offline" then
            net.unreachable=net.unreachable+1
            return nil,err,"offline",true
        end
        return nil,err,now+4,outcome~=nil
    end
    probes[#probes+1]={at=now,key=key,lookup=lookup,list=place~=nil}
    net.checks=net.checks+1
    return true
end

function Z.CheckListing(d,force)
    if not d or Z.ride or Z.drive.active then return end
    local row,now=Z.rows[d.key],GetTime()
    if not Z.QuoteValid(d) then return end
    local health=Z.ListingHealth(row)
    if not force and (health=="direct" or (health=="recent" and now-row.seen<60)) then return end
    if row.lastProbe and now-row.lastProbe<RETRY then return nil,"This driver was checked recently." end
    local ok,err=Z.Probe(row.addr,row.key)
    if not ok then return nil,err end
    Z.NoteContact(row)
    row.lastProbe,row.checkAt=now,now
    Z.InvalidateMarket()
    Z.Changed()
    return true
end

-- Build names only from the fixed public vocabulary. Later rounds append
-- their round number. Never use text from an ad as a channel to join.
local function routeAt(i)
    if not i or i<1 or i>MAX_ROUTE or i%1~=0 then return end
    if indexed[i] then return indexed[i] end
    local round=math.floor((i-1)/#paths)+1
    local name=STEM..paths[(i-1)%#paths+1]..Z.myFaction..(round>1 and round or "")
    local r={name=name,retry=0,index=i}
    indexed[i],byName[name:lower()]=r,r
    net.routes[#net.routes+1]=r
    return r
end

local function knownRoute(n)
    if byName[n] then return byName[n] end
    if Z.myFaction=="" or not n:find("^wuber") then return end
    local word,f,round=n:match("^wuber(%a-)([ah])([1-9]%d?)$")
    if not word or f:upper()~=Z.myFaction or tonumber(round)<2 then return end
    for i,w in ipairs(paths) do
        if word==w:lower() then return routeAt(i+(tonumber(round)-1)*#paths) end
    end
end

local function remember(r,now)
    if not r.index then return end
    r.liveAt=now
    if visit and visit.route==r then
        visit.keep=true
        r.visiting=nil
        r.id=channelID(r.name)
        checkAt=0
    end
    local time=GetServerTime()
    local saved=Z.char.liveRoute
    if preferred and preferred~=r and preferred.liveAt and now-preferred.liveAt<90 then return end
    preferred=r
    if type(saved)~="table" or saved.index~=r.index or saved.world~=Z.World() or saved.faction~=Z.myFaction
        or type(saved.at)~="number" or time-saved.at>120 then
        Z.char.liveRoute={index=r.index,at=time,faction=Z.myFaction,world=Z.World()}
    end
end

-- Only joined routes from this fixed list can carry native traffic. When
-- a dozen distinct peers are active in one minute, overlap with one more
-- channel so drivers there can also reach riders who overflowed the first.
local function observePeer(key,now)
    if net.expanded then return end
    if now-windowAt>=60 then recentPeers,windowAt,peerCount={},now,0 end
    if recentPeers[key] then return end
    recentPeers[key],peerCount=true,peerCount+1
    if peerCount>=12 then
        net.expanded,checkAt=true,0
        recentPeers=nil
    end
end

local helperLane
function Z.ResetDirectoryRoute()
    preferred,helperLane=nil,nil
    if Z.myFaction=="" or #lanes==0 then return end
    local hint=Z.char.liveRoute
    local index,stamp=Z.DirectoryRoute()
    if type(hint)=="table" and hint.world==Z.World() and hint.faction==Z.myFaction
        and type(hint.index)=="number" and type(hint.at)=="number"
        and hint.at<=GetServerTime() and GetServerTime()-hint.at<86400
        and (not stamp or hint.at>=stamp) then
        preferred=routeAt(hint.index)
    end
    if not preferred and index then preferred=routeAt(index) end
    local n=Z.DirectoryRoute(true)
    if n and n>1 then helperLane=lanes[n] end
    checkAt=0
end

local function configure()
    Z.myFaction = Z.Faction()
    if Z.myFaction == "" then return end
    for i=1,#paths do routeAt(i) end
    local old={name=LEGACY,retry=0,legacy=true}
    net.routes[#net.routes+1],byName[LEGACY:lower()]=old,old
    for i=1,MAX_LANES do
        local name="Zuber"..Z.myFaction..(i==1 and "" or i)
        local r={name=name,retry=0,native=true,lane=i}
        lanes[i],byName[name:lower()],net.routes[#net.routes+1]=r,r,r
    end
    Z.ResetDirectoryRoute()
end

function Z.Connect()
    net.sharedRegistered=register(PREFIX)
    net.nativeRegistered=register(NATIVE)
    net.crewRegistered=register(CREW)
    configure()
    nextJoin, checkAt = GetTime() + 1, GetTime() + 1
end

-- Explicit repair only. Re-register missing listeners without reconfiguring
-- the network, joining a channel or resetting any message limits.
function Z.RepairListeners()
    if InCombatLockdown() then return nil,"Retry after combat." end
    if net.nativeRegistered==false then net.nativeRegistered=register(NATIVE) end
    if net.sharedRegistered==false then net.sharedRegistered=register(PREFIX) end
    if net.crewRegistered==false then net.crewRegistered=register(CREW) end
    if net.nativeRegistered==false or net.sharedRegistered==false or net.crewRegistered==false then
        return nil,"A listener is still unavailable. Try /reload."
    end
    return true
end

local function normalized(s)
    return (s:lower():gsub("^%d+%.%s*", ""))
end

-- A slot can be present in GetChannelName before joining, and can even
-- survive a refused join across reloads. The third value marks inactive slots.
local function slots(ok,...)
    for key in pairs(marked) do marked[key]=nil end
    channelCount=0
    if not ok then return end
    for i=1,select("#",...),3 do
        channelCount=channelCount+1
        local name=Z.Public(select(i+1,...))
        if type(name)=="string" then
            local lower=normalized(name)
            if Z.Public(select(i+2,...))==true then marked[lower]=true end
            knownRoute(lower)
        end
    end
end

local function noticeRoute(s)
    s=Z.Public(s)
    if type(s)~="string" or s=="" then return end
    local n=normalized(s)
    if visit and visit.name:lower()==n then return visit.route or visit end
    return knownRoute(n)
end

function Z.ChannelNotice(event, _, _, display, _, _, _, index, name)
    local r=noticeRoute(name) or noticeRoute(display)
    if not r or not Z.Public(event) then return end
    if event == "YOU_JOINED" or event == "YOU_CHANGED" then
        if tonumber(Z.Public(index)) == 0 then return end
        r.pending, r.retry, r.confirmed = nil, 0, true
        marked[r.name:lower()]=nil
        if visit and (r==visit.route or r==visit) then visit.id=channelID(visit.name) end
    elseif event == "WRONG_PASSWORD" or event == "BANNED" or event == "CHANNEL_FULL"
        or event == "NOT_ALLOWED_IN_CHANNEL" or event == "YOU_LEFT" or event=="KICKED" then
        if event~="YOU_LEFT" then net.refused=net.refused+1 end
        r.id, r.pending, r.retry = nil, nil, math.max(r.retry or 0,GetTime() + (event=="YOU_LEFT" and 30 or 600))
        r.liveAt,r.confirmed=nil,nil
        if visit and (r==visit.route or r==visit) then visit.failed=true end
    else return end
    checkAt = 0
end

function Z.ChannelUpdate()
    checkAt=0
end

-- Reuse existing memberships. Never claim ownership, change a password, alter
-- a chat window or leave a channel that another client may be using.
local function reconcile(now)
    if #net.routes == 0 then configure() end
    if #net.routes == 0 then checkAt=now+1 return end
    if GetChannelList then slots(pcall(GetChannelList)) end
    if net.full and channelCount<16 then net.full=false nextJoin=now Z.Changed() end
    local ready, pending, candidate = 0, 0, nil
    local nativeCount,nativeCandidate=0,nil
    for _, r in ipairs(net.routes) do
        local id = channelID(r.name)
        local prior=r.id
        if r.pending and now >= r.pending then
            r.pending = nil
            if not id then r.retry = now + 300 end
        end
        if r.pending then pending = pending + 1 end
        r.id = nil
        if not r.pending and not r.visiting and now >= r.retry and not marked[r.name:lower()] then
            if id then
                r.id, ready = id, ready + 1
                if r.native then nativeCount=nativeCount+1 end
                if Z.drive.active and not prior and not r.legacy then Z.drive.dirty=true end
                if r.native and not prior and net.searching and net.searching.nativeFirst then
                    net.searching.nextNative=now+1
                end
            elseif r.native then
                if not nativeCandidate or (r==helperLane and lanes[1].id) then nativeCandidate=r end
            elseif not candidate or r==preferred then candidate = r end
        end
    end
    if net.ready ~= ready then net.ready = ready Z.Changed() end
    -- An existing legacy membership does not replace a faction route.
    local old = byName[LEGACY:lower()]
    local factionReady = ready - nativeCount - (old and old.id and 1 or 0)
    if net.nativeReady~=nativeCount then
        net.nativeReady=nativeCount
        Z.Changed()
    end
    net.sharedReady=ready-nativeCount
    if net.factionReady~=factionReady then net.factionReady=factionReady Z.Changed() end
    local expand=(net.expanded or (helperLane and nativeCandidate==helperLane and factionReady>=2))
        and nativeCount==1 and channelCount<14
    local restore=preferred and candidate==preferred and factionReady<3
    checkAt = now + ((factionReady < 2 or pending > 0 or nativeCount==0 or expand or restore) and 1 or 25)
    if now < nextJoin or pending > 0 or InCombatLockdown() then return end
    -- Give the first shared join and the first native join independent
    -- turns. A run of failures in one network must not starve the other.
    if nativeCandidate and nativeCount==0 and (factionReady>0 or not candidate or net.lastJoin=="shared") then
        candidate=nativeCandidate
    elseif expand and nativeCandidate then
        candidate=nativeCandidate
    elseif factionReady >= 2 and not restore then
        if not old or old.id or old.retry > now or marked[old.name:lower()] or net.sharedReady >= 3
            or not net.tryLegacy or not Z.IsOpen() then return end
        candidate = old
    end
    if not candidate then candidate=nativeCandidate and (nativeCount==0 or expand) and nativeCandidate end
    if not candidate then return end
    -- A run of rejected joins must not starve the visible browser's search.
    if not candidate.native and net.searching and viewingOffers() and now>=net.searching.next and not visit and factionReady==0 then return end
    if channelCount>=16 then
        if not net.full then net.full = true Z.Changed() end
        nextJoin = now + 30
        return
    end
    if net.full then net.full = false Z.Changed() end
    local join = JoinTemporaryChannel or JoinChannelByName
    if not join then return end
    net.lastJoin=candidate.native and "native" or "shared"
    nextJoin = now + 4
    checkAt=now+1
    candidate.pending,candidate.confirmed = now + 4,nil
    local ok, answer = pcall(join, candidate.name)
    if not ok or Z.Public(answer) == false then
        candidate.pending, candidate.retry = nil, now + 300
    end
end

local function routeFor(id, name)
    if type(name) == "string" and name ~= "" then
        local n=normalized(name)
        local r=byName[n]
        if not r and channelID(n) then r=knownRoute(n) end
        if r and r.retry<=GetTime() and not marked[n] then
            local number=tonumber(id)
            local slot=channelID(r.name)
            if not slot or (number and number>0 and slot~=number) then return end
            return r
        end
        return
    end
    id = tonumber(id)
    if id and id > 0 then
        if visit and visit.route and not visit.failed and not marked[visit.name:lower()]
            and channelID(visit.name)==id then return visit.route end
        -- When names are restricted the ID still needs to refer to one of
        -- our current memberships, even before the next channel notice.
        for _, r in ipairs(net.routes) do
            if current(r) and r.id == id then return r end
        end
    end
end

function Z.Receive(prefix, body, dist, addr, _, _, id, name)
    prefix = Z.Public(prefix)
    if prefix ~= PREFIX and prefix ~= NATIVE and prefix ~= CREW then return end
    if not Z.Public(body) or not Z.Public(dist) then return end
    if prefix == CREW and dist ~= "WHISPER" then return end
    local route
    if dist == "CHANNEL" then
        route = routeFor(Z.Public(id), Z.Public(name))
        if not route then return end
    elseif dist ~= "WHISPER" then return end
    if type(Z.Public(addr)) ~= "string" or #addr < 2 or #addr > 80 or
        addr:find("[^%w\128-\255 '%-]") or not addr:find("[%a\128-\255]") then return end
    local key = Z.Key(addr)
    if key == Z.me or key == "" then return end
    local native=prefix==NATIVE
    if native and route and type(body)=="string" and body:sub(1,5)=="CALL~" then
        local index=Z.Public(id)
        if not route.legacy and current(route) and (not index or tonumber(index)==route.id) then
            Z.ReceiveCall(body,addr,key)
        end
        return
    end
    -- Earlier releases used the native prefix for calls on a shared
    -- channel. Other channel packets must match the channel's protocol.
    if route and native~=(route.native==true) then return end
    if prefix==CREW then
        if type(body)=="string" and #body<=255 and not body:find("[%c|]") and Z.ClickerInvite
            and (body=="TL~1" or body=="TL~1~" or body:match("^TO~1~[^~]*$")) then
            Z.ClickerInvite(body,addr,key)
        end
        return
    end
    local kind, fields = Z.Decode(body)
    if not kind then return end
    if kind=="J" then
        if native and not route then Z.AcceptRitual(fields,addr,key) end
        return
    end
    if native and route and kind~="D" and kind~="Q" and kind~="X" and kind~="H" then return end
    if native and not route and kind=="T" then
        if #fields==2 then return Z.RiderFeedback(fields,addr,key) end
        if #fields~=3 or fields[3]~="driver" then return end
        fields[3]=nil
    end
    net.received, net.last = net.received + 1, GetTime()
    if kind=="D" or kind=="X" or kind=="Q" then
        if native then net.nativeSignal=net.last else net.sharedSignal=net.last end
    end
    if kind=="M" or kind=="K" then
        if not route then Z.ScanReply(fields,addr,key,net.last,kind) end
    elseif kind=="H" then
        if Z.ClickerMessage then Z.ClickerMessage(fields,addr,key,dist,route and route.name,native) end
    elseif kind=="V" then
        if not route and fields[1]=="nosummon" and fields[2] and Z.MissedSummon then Z.MissedSummon(fields[2],addr,key) end
    elseif kind=="L" and not route and #fields==1 then
        Z.DriverLanding(fields[1],addr,key)
    elseif kind=="Y" or kind=="L" then
        return
    elseif kind == "D" or kind == "X" then
        local previous=Z.rows[key]
        if native and kind=="X" and not route and (not previous or not previous.native) then return end
        local code,node=realmCode(fields[32])
        if kind=="D" then
            if native then net.nativeAds=net.nativeAds+1 end
            local miss=misses[key]
            if route and miss and net.last<miss.untilAt and Z.SamePeer(miss.addr,addr) then return end
            if code and (fields[29] or "")=="" then fields[29]=code end
            -- Some older drivers multicast an unnumbered listing. Coalesce
            -- only byte-identical public copies within the ORIGINAL burst.
            -- A private check, changed terms or a later refresh still wins.
            if route and previous and previous.broadcast==body and previous.addr==addr
                and net.last-previous.seen<3 then
                if native then previous.native=true end
                net.copies=(net.copies or 0)+1
                return
            end
            -- Both copies use one sequence. Learn the private reply route
            -- even if the shared copy arrived first. Never refresh its age.
            if native and previous and previous.order and previous.order==Z.Number(fields[26],1,999999999)
                and Z.SamePeer(previous.addr,addr) and previous.wire==fields[1] and fields[10]==Z.myFaction
                and previous.price==Z.Number(fields[5],0,99999999) and previous.world==(fields[29] or "") then
                previous.native=true
                if route and Z.Visible(previous) then observePeer(key,net.last) end
            end
            -- Same-named characters in different worlds must not replace a
            -- matching advertisement with an out-of-world one.
            if previous and previous.addr~=addr and Z.Visible(previous) then
                local w=Z.World()
                local other=fields[29] and fields[29]:match("^[A-J]$")
                if fields[10]~=Z.myFaction or (other and w~="" and w~=other) then return end
            end
        elseif previous and not Z.SamePeer(previous.addr,addr) then
            return
        end
        if Z.Advert(kind, fields, addr, key, (route and route.legacy) and 150 or 660) then
            local row=Z.rows[key]
            row.native=native or (previous and previous.native and Z.SamePeer(previous.addr,addr) and row.reviews) or nil
            if native and route and Z.Visible(row) then observePeer(key,net.last) end
            row.node=node
            if route and not row.order then row.broadcast=body end
            row.sameServer=node and node==Z.ServerID() or false
            if previous and Z.SamePeer(previous.addr,addr) then
                row.lastProbe=previous.lastProbe
                if previous.wire==row.wire and previous.price==row.price and previous.map==row.map
                    and previous.world==row.world and previous.state==row.state and previous.seats==row.seats then
                    row.checkAt,row.directAt=previous.checkAt,previous.directAt
                end
            end
            if route then
                net.publicAds=net.publicAds+1
            else
                net.directAds=net.directAds+1
                row.checkAt,row.directAt=nil,net.last
                contacts[key],misses[key]=nil,nil
            end
            if Z.Visible(row) and Z.Available(row) then
                net.lastLocal,net.quiet=net.last,nil
                if net.searching and net.searching.goal and Z.ExactStop(row,net.searching.goal.place) then net.searching.recheck=true end
                if route and not route.legacy then remember(route,net.last) end
                if Z.DirectoryEnabled() then Z.RecordDirectory(row,route) end
            end
            Z.OfferUpdate(row,previous)
        elseif not route and kind=="D" and previous and Z.SamePeer(previous.addr,addr)
            and previous.lastProbe and net.last-previous.lastProbe<=18
            and (previous.checkAt or not previous.directAt or previous.directAt<previous.lastProbe)
            and previous.order and previous.order==Z.Number(fields[26],1,999999999)
            and previous.wire==fields[1] and previous.price==Z.Number(fields[5],0,99999999)
            and previous.map==Z.Number(fields[2],1,99999)
            and previous.node==node
            and previous.team==Z.Number(fields[8],1,3)
            and previous.queue==(Z.Number(fields[28],1,2) or Z.Number(fields[13],0,40) or 0)
            and previous.queueKnown==((Z.Number(fields[28],1,2) or Z.Number(fields[13],0,40))~=nil)
            and previous.world==((fields[29] or ""):match("^[A-J]$") or Z.DetectWorld(fields[15]))
            and fields[10]==Z.myFaction and previous.state==fields[7]
            and previous.seats==Z.Number(fields[9],0,40) and (not code or code==previous.world) then
            -- A direct answer can repeat the last public sequence. A general
            -- scan also asks established drivers, without marking them as
            -- checking. Count their exact reply once, without renewing the ad.
            previous.directAt,previous.checkAt=net.last,nil
            net.directAds=net.directAds+1
            if net.searching then net.searching.recheck=true end
            Z.InvalidateMarket()
            contacts[key]=nil
            Z.Changed()
        end
        if previous~=Z.rows[key] or Z.dirty then listingChanged() end
    elseif kind == "Q" or (not route and (kind == "R" or kind == "C" or kind == "T")) then
        if route and kind == "Q" and not (fields[8] or ""):match("^%w%w%w%w2?$") then
            route.heard = net.last
        end
        if native and route and kind=="Q" and (fields[7] or ""):match("^Zuber%-")
            and Z.RealmMatches(fields[9]) then observePeer(key,net.last) end
        Z.DriverMessage(kind, fields, addr, key, dist, route and route.name,native)
    elseif not route then
        local ride=Z.ride
        Z.RideMessage(kind, fields, addr, key)
        if ride and ride.addr==addr and ride.id==fields[1] and ride.state~="requesting" then
            contacts[key]=nil
        end
    end
end

local function opening(d,goal,now)
    if not d or not Z.Available(d) or not Z.Visible(d) then return false end
    if goal then
        if not Z.ExactStop(d,goal.place) or Z.char.blocks[d.key] then return false end
        local limit=Z.FareLimit(d)
        if limit and d.price>limit then return false end
    end
    local health=Z.ListingHealth(d,now)
    return health~="stale" and (health=="direct" or now-d.seen<120)
end

local function hasOpening(goal)
    local now=GetTime()
    for _,d in pairs(Z.rows) do
        if opening(d,goal,now) then return d end
    end
end

function Z.HasDirectoryOpening(scan)
    return hasOpening(scan.place and scan or nil)
end

local function browsing()
    return not Z.ride and not Z.drive.active and (Z.IsOpen() and Z.ui.view=="find" or Z.ui.ExpressShown())
end

local function registration(value)
    return value==nil and "unknown" or value and "ready" or "failed"
end

-- Report memberships separately from registered listeners. Reading status
-- must not retry a join, send a probe or restart the discovery budget.
function Z.DiscoveryReport()
    local reason=pauseReason()
    local checks=reason and ("Extra checks pause "..reason..".")
        or net.full and "Free a custom channel for extra checks."
        or not viewingOffers() and "Open Ride for extra checks."
        or net.searching and "Extra checks running." or "Extra checks idle."
    return string.format("Channels  /  Zuber %d, shared %d (%d faction). Prefixes  /  Zuber %s, shared %s, crew %s. %s",
        net.nativeReady,net.sharedReady,net.factionReady or 0,
        registration(net.nativeRegistered),registration(net.sharedRegistered),registration(net.crewRegistered),checks)
end

local function quickQuestion()
    return Z.Encode("Q","","","","","","","Zuber-"..Z.VERSION,Z.Id(4):lower(),Z.RealmTag())
end

-- Keep the regular memberships intact. An empty search gets one temporary
-- slot at a time. Probe three other faction routes, then four of the day's
-- public meeting points. The latter answer only by private driver ads.
local order={5,8,10,3,4,6,7,9,11,12,1,2}
local cursor=0
local function alternate(s,now)
    -- Reuse a third membership (including a numbered one) before joining.
    for _,r in ipairs(net.routes) do
        if r.index and not s.tried[r.name] and current(r) then return r end
    end
    if (net.factionReady or 0)>=3 then return end
    for i=1,#order do
        cursor=cursor%#order+1
        local r=routeAt(order[cursor])
        if not s.tried[r.name] and not r.pending and r.retry<=now and not marked[r.name:lower()]
            and not channelID(r.name) then return r end
    end
end

local function stopName(search)
    local base=math.floor((GetServerTime()-32400)/86400)%25*1600
    -- Spend the first two visits in the busiest pool. Only a still-quiet
    -- search uses the other two visits to sample each wider range once.
    local low,high=1,100
    if search.stops==2 then low,high=101,400
    elseif search.stops>=3 then low,high=401,1600 end
    for i=1,10 do
        local name=STEM.."Stop"..Z.myFaction..(base+math.random(low,high))
        if not search.tried[name] and not channelID(name) then return name end
    end
end

local function releaseVisit()
    local v=visit
    if not v then return end
    if v.route then v.route.visiting=nil end
    visit=nil
    if not v.keep and v.ours and not v.failed and v.id and not Z.RideConflict() then
        local id=channelID(v.name)
        if id==v.id then pcall(LeaveChannelByName,v.name) end
    end
    checkAt=0
end

local remainder
local function finishSearch(quiet)
    -- Preserve only unused checks from the current time window. A rider
    -- may pick a destination after the first unrelated reply ends browsing.
    remainder=not quiet and net.searching or nil
    if remainder then remainder.goal=nil end
    net.searching=nil
    net.quiet=quiet or nil
    Z.Changed()
end

function Z.RefreshDelay()
    if net.searching then return math.max(0,math.ceil(net.searching.untilAt-GetTime())) end
    local untilAt=net.quiet and math.max(nextAsk,lastSearch+SEARCH_GAP) or nextAsk
    return math.max(0,math.ceil(untilAt-GetTime()))
end

local function beginSearch(now)
    remainder=nil
    lastSearch=now
    net.quiet,net.lastLocal=nil,nil
    net.searching={next=now+10,untilAt=now+72,world=Z.World(),attempts=0,asked=0,stops=0,tried={}}
    Z.Changed()
    return net.searching
end

-- Retarget the current search without replenishing its time, visits or
-- channel credits. One unrelated opening must not end a destination scan.
function Z.FocusDiscovery(scan,now)
    if not browsing() or Z.RideConflict() or scan~=net.scan then return end
    local match=hasOpening(scan)
    scan.openKey=match and match.key
    if match then return end
    local s=net.searching
    if not s then
        if now-lastSearch<SEARCH_GAP then
            if not remainder or now>=remainder.untilAt or scan.world~=remainder.world then return end
            s,net.searching,remainder=remainder,remainder,nil
        else
            s=beginSearch(now)
        end
        if net.sweep and net.sweep.first then s.tried[net.sweep.first.name]=true end
        for _,r in ipairs(net.routes) do
            if r.sharedAt and now-r.sharedAt<45 then s.tried[r.name]=true end
        end
    end
    s.goal=scan
    s.next=math.min(s.next,now+4)
    s.recheck=true
end

-- A real opening pauses wider discovery. If that driver fills up, moves,
-- goes stale or signs off while the rider is still scanning the same stop,
-- use only what remains of that search. Check one row until it changes.
local function resumeFocused(scan,now)
    if not remainder or not scan.openKey or scan.pending or now>=scan.untilAt or now>=remainder.untilAt
        or scan.world~=Z.World() or scan.world~=remainder.world or remainder.stops>=STOP_CHECKS
        or not browsing() or opening(Z.rows[scan.openKey],scan,now) then return end
    Z.FocusDiscovery(scan,now)
end

local function searchMore(now)
    local s=net.searching
    if s and s.world=="" and Z.char.world==1 then s.world=Z.World() end
    local safe=not InCombatLockdown() and not (IsInInstance and Z.Public(IsInInstance()))
    if s and s.goal and (net.scan~=s.goal or now>=s.goal.untilAt) then
        -- During the short selection debounce keep the existing budget.
        if net.scan and net.scan.pending and now<net.scan.untilAt then return end
        finishSearch(false)
        s=nil
    end
    if s and (Z.ride or Z.drive.active or now>=s.untilAt or Z.World()~=s.world or Z.RideConflict()) then
        finishSearch(now>=s.untilAt and not s.goal and not hasOpening())
        s=nil
    end
    -- Pause when a tab is hidden. Reopening during the cooldown continues
    -- the same bounded search without resetting its time or message budget.
    if s and not viewingOffers() then
        if visit and safe then releaseVisit() end
        return
    end
    if s and (s.recheck or (not s.goal and (net.lastLocal or now>=s.next))) then
        s.recheck=nil
        local match=hasOpening(s.goal)
        if match then
            if s.goal then s.goal.openKey=match.key end
            finishSearch(false)
            s=nil
        end
    end
    if not safe then return end
    if visit and (not s or visit.failed or now>=visit.untilAt) then releaseVisit() end
    if not s or now<s.next or Z.myFaction=="" then return end
    if visit then
        if visit.asked then return end
        local r=visit.route or visit
        local id=channelID(visit.name)
        if not id or visit.ours and not r.confirmed and now<visit.joined+4 then return end
        if GetChannelList then slots(pcall(GetChannelList)) end
        if marked[visit.name:lower()] then return end
        if credit+now-updated<2 or now<hold or now-updated<1 then return end
        visit.id,visit.asked=id,true
        if transmit("CHANNEL",id,quickQuestion()) then
            visit.untilAt=now+6
            if visit.route then net.alternates=net.alternates+1 else net.stops=net.stops+1 end
            s.asked=s.asked+1
            Z.Changed()
        else visit.untilAt=now+1 end
        return
    end
    if s.stops>=STOP_CHECKS then return finishSearch(not s.goal) end
    if now<nextJoin then return end
    if not JoinTemporaryChannel or not LeaveChannelByName or not GetChannelList then return finishSearch(not s.goal) end
    slots(pcall(GetChannelList))
    local r=s.attempts<REGULAR_CHECKS and alternate(s,now) or nil
    local name=r and r.name or stopName(s)
    if not name then return finishSearch(not s.goal) end
    s.tried[name],s.attempts=true,s.attempts+1
    if not r then s.stops=s.stops+1 end
    if r and current(r) then
        visit={name=name,route=r,joined=now,untilAt=now+6}
        return
    end
    if channelCount>=16 then net.full=true return finishSearch(not s.goal) end
    nextJoin=now+6
    visit={name=name,route=r,joined=now,untilAt=now+6}
    if r then r.visiting,r.confirmed=true,nil end
    local ok,result=pcall(JoinTemporaryChannel,name)
    if not ok or Z.Public(result)==false then visit.failed=true
    else visit.ours,visit.id=true,channelID(name) end
end

-- A token asks a small sample of drivers for fast private replies. An empty
-- token asks for public listings. Keep a quiet period on each named channel,
-- including after the game renumbers it or the player reopens the window.
local function ask(r,now,quick)
    if not current(r) then return nil,"Waiting for an open summon channel." end
    local due=math.max((r.heard or -20)+20,(r.sharedAt or -45)+45)
    if now<due then return nil,"Listening for replies. Refresh in "..math.ceil(due-now).."s.",due end
    if credit+now-updated<2 or now<hold then return nil,"Chat is busy. Try again shortly.",now+3 end
    local body=quick and quickQuestion() or question()
    local ok,err=Z.Broadcast(body,r.name)
    if ok and r.native then
        net.nativeQueries=net.nativeQueries+1
        r.sharedAt=now
        local search=net.searching
        if search and not search.nativeFirst then
            search.nativeFirst,search.nextNative=r,now+5
        end
    elseif ok and not quick then
        r.sharedAt=now
        net.shared=net.shared+1
    end
    return ok,err
end

function Z.Discover(manual)
    local now=GetTime()
    if manual then checkAt=0 end
    if Z.drive.active or Z.ride then return end
    if manual and net.searching then return nil,"Already looking for drivers. New offers appear automatically." end
    if manual and net.quiet and Z.RefreshDelay()>0 then
        return nil,"Listening for replies. Refresh in "..Z.RefreshDelay().."s."
    end
    local cooldown=manual and nextAsk or math.max(nextAsk,(net.asked or -75)+75)
    if now<cooldown then return nil,"Listening for replies. Refresh in "..math.ceil(cooldown-now).."s." end
    local opening=hasOpening()
    if viewingOffers() and not opening and not net.searching and now-lastSearch>=SEARCH_GAP and not Z.RideConflict() then
        beginSearch(now)
    end
    local first=primary(now)
    if not first then
        net.want=true
        return nil,"Connecting to the summon channels."
    end
    net.want=nil
    local ok,err,due=ask(first,now,not manual)
    -- A nearby rider's public request serves us too. Still visit the other
    -- channel, and come back to this one after its quiet period if needed.
    net.asked,nextAsk=now,now+45
    -- If the primary is quiet, make use of the other channel promptly.
    -- These are the same public requests as before, just better spaced.
    local gap=not ok and 1 or not opening and 3 or 6
    net.sweep={first=first,at=now,otherAt=now+gap,nativeAt=not first.native and now+1 or nil,
        mainAt=not first.native and (not manual or not ok) and math.max(now+(ok and 17 or 22),due or 0) or nil}
    if net.searching then net.searching.tried[first.name]=true end
    if browsing() and not net.scan then Z.ExpandSearch(now) end
    Z.Changed()
    return ok,err
end

local function sweep(now,s)
    if now-s.at>50 or Z.ride or Z.drive.active then
        net.sweep=nil
        Z.Changed()
        return
    end
    if not viewingOffers() then return end
    if s.nativeAt and now>=s.nativeAt then
        local lane=nativeRoute()
        if lane then
            local ok,_,due=ask(lane,now,true)
            s.nativeAt=not ok and due and due<=s.at+15 and due or nil
        elseif now>=s.at+15 then s.nativeAt=nil end
    end
    if s.otherAt and now>=s.otherAt then
        if not hasOpening(net.searching and net.searching.goal) then net.tryLegacy,checkAt=true,0 end
        local other
        for _,r in ipairs(net.routes) do
            if r~=s.first and r.index and current(r) then
                if not other or (r.liveAt or 0)>(other.liveAt or 0) then other=r end
            end
        end
        local retry
        if other then
            if net.searching then net.searching.tried[other.name]=true end
            local _,_,due=ask(other,now)
            retry=due
        elseif now<s.at+16 then retry=now+2 end
        s.otherAt=retry and retry<=s.at+35 and retry or nil
        if not s.otherAt then s.last=now end
    elseif s.mainAt and now>=s.mainAt and (not s.last or now-s.last>=6) then
        local _,_,retry=ask(s.first,now)
        s.mainAt=retry and retry<=s.at+45 and retry or nil
        s.last=now
    end
    if not s.otherAt and not s.mainAt and not s.nativeAt then
        local old=byName[LEGACY:lower()]
        if not hasOpening(net.searching and net.searching.goal) and old~=s.first and current(old) then
            if s.last and now-s.last<8 then return end
            ask(old,now)
        end
        net.sweep=nil
        Z.Changed()
    end
end

local nextRealmCheck=0
local entered,lastClock,recheck,attempt
-- Reconnects can invalidate a channel ID or a listener without delivering
-- a leave notice. Re-read membership on world entry. Never reset throttles,
-- take over a channel or resend a booking to recover a connection.
function Z.WorldEntry()
    local clock=GetServerTime()-GetTime()
    if entered then
        checkAt,nextRealmCheck=0,0
        net.server=nil
        local gap=math.floor(clock-lastClock)
        if gap>5 then
            -- Some clients suspend their local clock during a long load.
            -- Age only the existing offers, never the active ride or trade.
            for _,d in pairs(Z.rows) do
                d.seen,d.expires=d.seen-gap,d.expires-gap
                if d.refreshAt then d.refreshAt=d.refreshAt-gap end
                if d.directAt then d.directAt=d.directAt-gap end
                if d.checkAt then d.checkAt=d.checkAt-gap end
            end
            Z.Expire(GetTime())
            Z.InvalidateMarket()
            Z.Changed()
        end
        if not recheck then recheck,attempt=GetTime()+1,0 end
    end
    entered,lastClock=true,clock
end

local function inspectListener(tag,field)
    local fn=C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered
    if type(fn)~="function" then return end
    local ok,value=pcall(fn,tag)
    if ok and type(Z.Public(value))=="boolean" then net[field]=value end
end

local function restoreListeners(now)
    inspectListener(PREFIX,"sharedRegistered")
    inspectListener(NATIVE,"nativeRegistered")
    inspectListener(CREW,"crewRegistered")
    attempt=attempt+1
    local needed=net.sharedRegistered==false or net.nativeRegistered==false or net.crewRegistered==false
    recheck=nil
    if needed and not Z.RepairListeners() and attempt<3 then recheck=now+(attempt==1 and 8 or 30) end
    if needed then Z.Changed() end
end
function Z.NetTick(now)
    if recheck and now>=recheck and not InCombatLockdown() then restoreListeners(now) end
    if (Z.char.world==1 or Z.char.world==12) and Z.autoWorld=="" and now>=nextRealmCheck and viewingOffers() then
        -- On a slow login even the second world-entry check may have run
        -- before the client supplied a realm or player GUID.
        Z.RefreshRealm()
        nextRealmCheck=now+8
    end
    if now >= checkAt then reconcile(now) end
    for key,c in pairs(contacts) do
        if now-c.at>CONTACT_TTL then contacts[key]=nil end
    end
    for key,m in pairs(misses) do
        if now>=m.untilAt then misses[key]=nil end
    end
    if net.want and net.ready>0 and now>=nextAsk and viewingOffers() then Z.Discover() end
    if net.sweep then sweep(now,net.sweep) end
    if net.scan and not net.searching and net.scan.openKey then resumeFocused(net.scan,now) end
    if net.searching or visit then searchMore(now) end
    local search=net.searching
    if search and search.nextNative and now>=search.nextNative and not search.nativeSecond
        and viewingOffers() and not InCombatLockdown() and not (IsInInstance and Z.Public(IsInInstance())) then
        search.nextNative=nil
        local lane=nativeRoute(search.nativeFirst)
        if lane then
            search.nativeSecond=true
            ask(lane,now,true)
        end
    end
    if net.scan or net.lookup then Z.ScanTick(now,browsing()) end
    if net.alertCount>0 then Z.TickAlerts(now) end
end
