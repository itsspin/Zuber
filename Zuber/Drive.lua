local _, Z = ...
local unpack = unpack or table.unpack
local D = { active = false, queue = {} }
Z.drive = D
local queue, recent, replies = D.queue, {}, {}
local LIMIT = 8
D.limit=LIMIT
local lifetime = { pending=40, accepted=120, invited=120, summoning=300, portal=120, arrived=600 }
local follows = { accept="pending", invite="accepted", summoning="invited", portal="summoning",
    arrived="portal", done="arrived" }
local order, nextStart, nextReply, nextUpdate, nextNotice = 0, 0, 0, 0, 0
local close
local inquiries={{},{}} -- separate, bounded reply slots for shared and native requests
local published = {}
local sent, ritual
local recentCasts, castIndex = {}, 0
local inviteTimes, nextAuto = {}, 0

-- Late events from a previous rider can arrive during the next cast.
-- Keep just the last few GUIDs, including casts outside the queue.
local function seenCast(guid)
    if guid then
        for i=1,#recentCasts do if recentCasts[i]==guid then return true end end
    end
end

local function rememberCast(guid)
    if not guid then return end
    castIndex=castIndex%12+1
    recentCasts[castIndex]=guid
end

local function coords(p)
    if p.GetXY then return p:GetXY() end
    return p.x, p.y
end

local function position()
    if not C_Map or not C_Map.GetBestMapForUnit then return end
    local map = Z.Public(C_Map.GetBestMapForUnit("player"))
    if not map or not C_Map.GetPlayerMapPosition then return map end
    local p = Z.Public(C_Map.GetPlayerMapPosition(map, "player"))
    if not p then return map end
    local ok, x, y = pcall(coords, p)
    if ok and Z.Public(x) and Z.Public(y) and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        return map, math.floor(x * 1000 + .5), math.floor(y * 1000 + .5)
    end
    return map
end

-- A passenger taking a seat does not replace a helper. Check units only
-- while driving and stop at two helpers. Missing range data is unknown.
local guests={}
local knownFirst,knownSecond
local function status(fn,unit,range)
    if not fn then return end
    local ok,v
    if range then ok,v=pcall(fn,unit,range) else ok,v=pcall(fn,unit) end
    if ok then return Z.Public(v) end
end

-- The recruitment board can collect membership in the same pass. Outside
-- that view a full crew is enough, even in a 40-player raid.
local function nearby(roster)
    local raid=IsInRaid and Z.Public(IsInRaid())
    local members=GetNumGroupMembers and Z.Public(GetNumGroupMembers()) or 0
    local player=raid and Z.UnitKey("player") or Z.me
    local ready,first,second=1
    local inCombat=InCombatLockdown()
    for i=1,math.min(raid and 40 or 4,raid and members or members-1) do
        local unit=(raid and "raid" or "party")..i
        local key=Z.UnitKey(unit)
        if roster and key and key~=player then roster[key]=true end
        if ready<3 and key and key~=player and key~=first and not guests[key]
            and (not inCombat or key==knownFirst or key==knownSecond)
            and status(UnitIsConnected,unit)~=false
            and not status(UnitIsDeadOrGhost,unit) and not status(UnitIsAFK,unit)
            and (inCombat or not CheckInteractDistance or status(CheckInteractDistance,unit,4)) then
            if ready==1 then first=key else second=key end
            ready=ready+1
            if ready==3 and not roster then break end
        end
    end
    return ready,first,second
end

function Z.CrewSize(roster)
    return (nearby(roster))
end

function Z.IsPassenger(key)
    return guests[key]==true
end

local function checkCrew()
    -- Range checks are protected in combat. Retain only known helpers,
    -- never a replacement who happened to inherit the same party token.
    local team
    team,knownFirst,knownSecond=nearby()
    if team==3 then D.armed=true end
    local halt=D.armed and team<3 or false
    if halt~=D.short or team~=D.crew then
        if D.active then
            D.dirty=true
            Z.Changed()
            if halt~=D.short then
                Z.ui.Toast(halt and "Listing paused" or "Crew ready",
                    halt and "Waiting for two nearby helpers" or "Both helpers are nearby")
            end
        end
        D.short,D.crew=halt,team
    end
    return team
end

-- One shard per request until a portal is up. A setup change only affects
-- new business. Riders already in line keep priority over the reserve.
-- A missed portal needs a replacement shard. Riders present for a retry
-- go first, then the joined line, outstanding invites and new requests.
local function shardRank(row)
    local state=row.state
    if state=="summoning" and (not row.warned or ritual and ritual.row==row) then return 1 end
    if state=="invited" or (state=="portal" or state=="summoning") and row.warned then
        if not row.joined or row.unavailable then return 4 end
        return (row.retry or row.warned) and 2 or 3
    end
    if state=="accepted" then return 5 end
    if state=="pending" then return 6 end
end
local sampleTime, sampleCount, lastKnown
local function shardCount(force)
    local now = GetTime()
    if not force and sampleTime == now then return sampleCount end
    sampleTime, sampleCount = now, nil
    local get = C_Item and C_Item.GetItemCount or GetItemCount
    if type(get) ~= "function" then return nil end
    local ok, n = pcall(get,6265)
    if ok and type(Z.Public(n)) == "number" and n >= 0 and n < 1000000 and n%1 == 0 then
        sampleCount = n
    end
    return sampleCount
end

function Z.ShardStatus(force)
    local count, reserve, promised = shardCount(force), Z.char.shardReserve, 0
    if type(reserve) ~= "number" or reserve%1 ~= 0 or reserve < 0 or reserve > 99 then reserve = 0 end
    for _, row in ipairs(queue) do
        if shardRank(row) then promised = promised + 1 end
    end
    return count, reserve, promised, count and math.max(0,count-reserve-promised)
end

function Z.DrivePaused()
    return D.short or D.winding or D.shardPaused or D.canInvite == false
end

local function listingState()
    return Z.DrivePaused() and "paused" or (D.seats==0 or #queue>=LIMIT) and "busy" or "open"
end

local function updateCapacity(force)
    local count, reserve, _, spare = Z.ShardStatus(force)
    -- Legacy clients without a bag API can still drive. Never assume more
    -- shards appeared if the API stops working partway through a shift.
    if count then lastKnown=count end
    local paused = spare == 0 or (not count and (reserve > 0 or lastKnown ~= nil))
    if D.active then
        if D.shardPaused ~= paused then D.dirty = true end
        if D.shardPaused ~= paused or D.shards ~= count then Z.Changed() end
    end
    D.shardPaused, D.shards = paused, count
    if D.active then Z.ShiftAvailability(listingState()=="open") end
end

function Z.SetShardReserve(value)
    if type(value) ~= "number" or value%1 ~= 0 or value < 0 or value > 99 then return end
    Z.char.shardReserve = value
    if D.active then updateCapacity(true) end
    Z.Changed()
    return true
end

-- If a shard is spent outside Zuber, serve the furthest along first,
-- then FIFO within each stage. No rider is removed on a stock change.
function Z.ShardHeld(row)
    local rank = row and shardRank(row)
    if not rank or rank == 1 then return false end
    local left = shardCount() or lastKnown
    if not left or left >= #queue then return false end
    local earlier = true
    for _, other in ipairs(queue) do
        local step = shardRank(other)
        if other == row then earlier = false
        elseif step and (step < rank or (step == rank and earlier)) then left = left - 1 end
    end
    return left <= 0
end

function Z.GroupSlots()
    local members = GetNumGroupMembers and Z.Public(GetNumGroupMembers())
    if not members then return 0, false end
    local n = math.max(1, members)
    local raid = IsInRaid and Z.Public(IsInRaid())
    local canInvite = n == 1 or (UnitIsGroupLeader and Z.Public(UnitIsGroupLeader("player")))
        or (raid and UnitIsGroupAssistant and Z.Public(UnitIsGroupAssistant("player")))
    local seats = (raid and 40 or 5) - n
    -- Outstanding invitations use a slot until the roster catches up.
    for _, row in ipairs(queue) do
        if row.state == "invited" and not row.joined then seats = seats - 1 end
    end
    return math.max(0, seats), not not canInvite
end

local function group()
    local seats,canInvite=Z.GroupSlots()
    local team=checkCrew()
    if team~=D.team or seats~=D.seats or canInvite~=D.canInvite then
        D.team,D.seats,D.canInvite=team,seats,canInvite
        if D.active then D.dirty=true Z.Changed() end
    end
    return team,seats,canInvite
end

local function packet(kind)
    -- The wire counter advances in seconds from November 1, 2026 UTC.
    local now = GetServerTime and Z.Public(GetServerTime())
    order = math.max(order + 1, now and now - 1793491200 or 0)
    local t = { [26] = order }
    if kind == "X" then return Z.Encode(kind, unpack(t, 1, 26)) end
    local team, seats = group()
    updateCapacity()
    local state = listingState()
    t[1], t[2], t[3], t[4], t[5] = D.dest, D.map, D.x, D.y, D.price
    t[7], t[8], t[9], t[10], t[11] = state, team, seats, Z.Faction(), Z.VERSION
    local waiting=0
    for _,r in ipairs(queue) do
        if r.state~="arrived" then waiting=waiting+1 end
    end
    t[13], t[16], t[29] = waiting, "0", Z.MarketWorld()
    t[32]=Z.RealmTag()
    if state=="open" and team==3 then t[39]=Z.RitualPace() end
    t[40] = Z.ShareScore("driver")
    return Z.Encode(kind, unpack(t, 1, 40))
end

local function changed()
    if D.active then updateCapacity() end
    D.dirty = true
    Z.Changed()
end

function Z.SetWindDown(on)
    if not D.active or #queue == 0 then return end
    D.winding = not not on
    changed()
    return true
end

local function publish(t, channel)
    local body = packet("D")
    if not body then return nil, "Check your destination and fare." end
    local ok,err,on,partial
    if channel then
        ok,err,on=Z.Broadcast(body,channel)
        if ok and on then published[on]=true end
    else
        ok,err,partial=Z.PublishListing(body,published)
    end
    nextUpdate = t + 10
    if ok and not channel then
        D.heartbeat, D.dirty = t + math.random(90, 105), partial or false
    end
    return ok, err
end

-- A bounded outbox for automatic replies only. Interactive actions report failure
-- immediately so that a delayed click can never create a second invitation.
local function defer(addr, body, row, native)
    if body and #replies < 16 then
        replies[#replies + 1] = { addr=addr, body=body, row=row, state=row and row.state, untilAt=GetTime()+20,
            native=native or (row and row.native) or false }
    end
end

-- A second attempt can reach the same state before the previous message
-- gets through. Free the slot as soon as a newer status supersedes it.
local function clearStatus(row)
    for i=#replies,1,-1 do
        if replies[i].row==row then table.remove(replies,i) end
    end
    if ritual and ritual.row==row then ritual=nil end
end

local function rider(key)
    for i, row in ipairs(queue) do
        if row.key == key then return row, i end
    end
end

function Z.MissedSummon(id,addr,key)
    local row=rider(key)
    if not row or not Z.SamePeer(row.addr,addr) or row.id~=id or row.warned
        or (row.state~="portal" and row.state~="summoning") then return end
    row.warned=true
    Z.Notify(row.name.." did not see a summon prompt. Check your helpers and try the ritual again.")
    Z.ui.Toast("Summon missed",row.name.."   /   Check the ritual")
    changed()
end

local function rating(f,addr,key)
    local stars=Z.Number(f[2],1,5)
    if not stars or #f~=2 then return end
    local row=rider(key)
    if row and row.state=="arrived" and row.id==f[1] and Z.SamePeer(row.addr,addr) then
        row.stars=row.stars or stars
        return
    end
    Z.LateReview("driver",f[1],addr,stars)
end

local function remove(i)
    local row = table.remove(queue, i)
    clearStatus(row)
    row.live, row.removed = false, GetTime()
    if not (row.unit and Z.UnitKey(row.unit)==row.key) and not Z.GroupUnit(row.key) then guests[row.key]=nil end
    Z.RecordFare(row)
    Z.CreditDriver(row)
    recent[#recent + 1] = row
    if #recent > 24 then table.remove(recent, 1) end
    if D.active and row.state=="invited" and not row.joined then group() end
    changed()
    if D.active and D.winding and #queue == 0 then
        Z.StopDrive()
        Z.Notify("Queue finished. Your shift has ended.")
    end
end

-- Game transitions have already happened even if addon chat is busy. Keep
-- only retries which still match the rider's current stage.
local function stage(row, state)
    clearStatus(row)
    row.state, row.since = state == "failed" and "invited" or state, GetTime()
    row.retry=state=="failed" or nil
    row.checkCast=nil
    if state=="arrived" then row.warned=nil end
    if state == "portal" then Z.RecordRitual(row) end
    if state == "failed" then row.lineRefresh=0 end
    if state == "invited" and not row.joined then group() end
    local body = Z.Encode("S",row.id,state)
    if not Z.Whisper(row.addr,body,row.native) then defer(row.addr,body,row) end
    changed()
end

local canArrive = {invited=true,summoning=true,portal=true,arrived=true}
function Z.DriverArrived(key)
    local row = rider(key)
    if not row or not canArrive[row.state] then return end
    if row.state ~= "arrived" then stage(row, "arrived") end
    if row.price==0 then Z.FinishFree(row) end
    return true
end

-- Never send a premature "paid" or "done" that could beat the rider's
-- local landing event. A free trip creates a zero receipt and no debt.
function Z.FinishFree(row)
    if row.price~=0 or row.state~="arrived" then return end
    local live,i=rider(row.key)
    if live~=row then return end
    row.completed,row.amount=true,0
    remove(i)
    return true
end

function Z.DriverLanding(id,addr,key)
    local row=rider(key)
    if not row or row.id~=id or not Z.SamePeer(addr,row.addr) or row.price~=0 then return end
    if row.state=="portal" or row.state=="summoning" then Z.DriverArrived(key) end
end

function Z.DriverPaid(key, amount)
    local row, i = rider(key)
    if not row or row.state~="arrived" or (amount and amount<row.price) then return end
    local body = Z.Encode("S",row.id,"paid")
    if not Z.Whisper(row.addr,body,row.native) then defer(row.addr,body,nil,row.native) end
    row.completed, row.amount = true, amount or row.price
    remove(i)
    Z.ui.Toast("Fare received   /   "..Z.Cost(row.amount),row.name.."   /   Rate rider in Ride log")
    return true
end

local function reject(addr, id, reason,native)
    if GetTime() < nextReply then return end
    nextReply = GetTime() + 2
    Z.Whisper(addr, Z.Encode("N", id, reason),native)
end

function Z.StartDrive(dest, copper, atDoor)
    if D.active then return nil, "You are already driving." end
    if Z.HelpingCrew() then return nil,"Leave your crew or stop volunteering in Clickers before driving." end
    if Z.RideConflict() then return nil,Z.conflictMessage end
    if Z.ride then return nil, "Finish your current ride first." end
    if Z.Public(select(2, UnitClass("player"))) ~= "WARLOCK" then return nil, "Only Warlocks can drive." end
    if IsInInstance and Z.Public(IsInInstance()) then return nil, "Leave the instance to start driving." end
    if Z.Faction() == "" then return nil, "Waiting for your faction." end
    local _, seats, canInvite = group()
    if not canInvite then return nil, "You need permission to invite riders." end
    if seats == 0 then return nil, "Make space for a rider first." end
    dest = type(dest) == "string" and Z.Trim(dest) or ""
    if dest == "" or #dest > 60 or dest:find("[%c|~]") then return nil, "Enter a valid destination." end
    if type(copper) ~= "number" or copper % 1 ~= 0 or copper < 0 or copper > 99999999 then
        return nil, "Enter a fare from 0g to 9,999g 99s 99c."
    end
    local t = GetTime()
    if t < nextStart then return nil, "Please wait a few seconds before restarting." end
    local name=Z.PlaceInfo(dest)
    local door=Z.doors[name]
    if atDoor and not door then return nil,"Choose a specific entrance first." end
    if door then dest=atDoor and door.label or name end
    D.armed,D.short,D.crew=atDoor or Z.char.requireCrew or false,false,nil
    D.winding,D.shardPaused,sampleTime,lastKnown=false,false,nil,nil
    D.dest, D.price = dest, copper
    D.map, D.x, D.y = position()
    D.zone = GetRealZoneText and Z.Public(GetRealZoneText())
    local ok, err = publish(t)
    if not ok then
        D.dest, D.price = nil, nil
        return nil, err or "Your listing could not be sent. Try again shortly."
    end
    D.active, close, nextStart = true, nil, t + 5
    if not D.short and Z.Recruiting() then Z.StopClickers() end
    Z.StopWatch()
    D.earned, D.paid = 0, 0
    Z.ShiftStart()
    Z.ShiftAvailability(listingState()=="open")
    Z.Changed()
    return true
end

function Z.StopDrive()
    if not D.active then return end
    if Z.Recruiting() then Z.StopClickers() end
    if sent then rememberCast(sent.guid) end
    sent, ritual = nil, nil
    D.active, D.dest, D.price = false, nil, nil
    inquiries={{},{}}
    local body = packet("X")
    local failed = {}
    for name in pairs(published) do
        if not Z.Broadcast(body, name) then failed[#failed+1] = name end
    end
    published = {}
    if #failed > 0 then close = { body=body, names=failed, at=GetTime()+4, untilAt=GetTime()+20 } end
    for i = #queue, 1, -1 do
        defer(queue[i].addr, Z.Encode("N", queue[i].id, "closed"),nil,queue[i].native)
        remove(i)
    end
    Z.ShiftStop()
    D.armed,D.short,D.crew=nil,nil,nil
    knownFirst,knownSecond=nil,nil
    D.winding,D.shardPaused,D.shards=nil,nil,nil
    Z.Changed()
end

function Z.DriverMessage(kind, f, addr, key, distribution, channelName,native)
    if kind == "T" and distribution == "WHISPER" then return rating(f,addr,key) end
    if not D.active or key == Z.me then return end
    local t = GetTime()
    if kind == "Q" then
        if not Z.RealmMatches(f[9]) then return end
        if distribution ~= "CHANNEL" and distribution ~= "WHISPER" then return end
        local slot=inquiries[native and 2 or 1]
        local query,lastPrivate=slot.query,slot.lastPrivate
        -- Two riders can ask for private replies on the same channel within
        -- one cooldown. One public listing serves both without naming them.
        -- A whispered check never creates a channel announcement.
        if t < (slot.nextAt or 0) or query then
            if distribution=="CHANNEL" and lastPrivate and channelName==lastPrivate.channel
                and key~=lastPrivate.key then
                slot.query={at=math.max(nextUpdate,query and query.at or t+1+math.random()),channel=channelName}
                slot.lastPrivate=nil
            end
            return
        end
        local due = t + 1 + math.random()
        local direct = distribution == "WHISPER" or (f[8] or ""):match("^%w%w%w%w2?$")
        if not direct then due = math.max(due, nextUpdate) end
        -- When two quick checks from one rider overlap, send one direct
        -- response in the native format. An unrelated rider keeps their turn.
        local other=inquiries[native and 1 or 2]
        if direct and other.query and other.query.addr==addr and channelName and other.query.channel then
            if not native then return end
            other.query,other.lastPrivate,other.nextAt=nil,nil,nil
        end
        slot.nextAt = t + 20
        slot.query = { at=due, addr=direct and addr, channel=channelName,native=native }
        slot.lastPrivate=direct and distribution=="CHANNEL" and channelName and {key=key,channel=channelName} or nil
        return
    end
    if distribution ~= "WHISPER" or (kind ~= "C" and kind ~= "R") then return end
    local id = f[1]
    if type(id) ~= "string" or #id ~= 6 or not id:match("^[A-Za-z]+$") then return end
    for i, row in ipairs(queue) do
        if row.key == key then
            if not Z.SamePeer(row.addr,addr) then return end
            if row.id == id then
                if kind == "C" then remove(i)
                elseif row.state ~= "pending" and t >= nextReply then
                    nextReply = t + 2
                    Z.Whisper(row.addr, Z.Encode("A", id, row.price, 5),row.native)
                end
            elseif kind == "R" then reject(addr, id, "busy",native) end
            return
        end
    end
    if kind == "C" or f[9] == "g" then return end
    if Z.char.blocks[key] then return reject(addr,id,"busy",native) end
    for _, row in ipairs(recent) do
        if key == row.key and (row.id == id or t - row.removed < 2) then return end
    end
    if D.winding or f[2] ~= D.dest then return reject(addr, id, "closed",native) end
    if Z.Number(f[3], 0, 99999999) ~= D.price or
        (f[8] and f[8] ~= "" and Z.Number(f[8],0,99999999) ~= D.price) then
        return reject(addr, id, "price",native)
    end
    local _, seats, canInvite = group()
    updateCapacity(true)
    if D.short or D.shardPaused or not canInvite then return reject(addr, id, "busy",native) end
    if seats == 0 or #queue >= LIMIT then return reject(addr, id, "full",native) end
    local row = { id=id, key=key, addr=addr, name=Z.Name(addr), state="pending",
        price=D.price, dest=D.dest, shift=D.shift, at=t, since=t, live=true, auto=Z.char.autoInvite == true,
        tier=Z.Number(f[4],0,3) or 0, rides=Z.Number(f[5],0,9999) or 0,native=native==true }
    row.reviews,row.reported,row.samples=Z.ReadScore(f[10])
    row.ritualUpdates = row.reviews and f[11]=="Q1" or false
    local score,risk=Z.ReviewInfo("rider",row)
    row.reviewHold=not not risk
    if risk then row.auto=false end
    guests[key]=true
    queue[#queue + 1] = row
    changed()
    if t >= nextNotice then
        if risk then
            Z.Notify("Low rider rating for "..row.name..". "..score..". Review before inviting.")
            Z.ui.Toast("Check rider   /   "..row.name,score.."   /   Auto-invite held")
        else
            Z.Notify("New summon request from " .. row.name .. ".")
        end
        nextNotice = t + 2
    end
end

function Z.DriverAction(row, action)
    local index
    for i, r in ipairs(queue) do if row == r then index = i break end end
    if not D.active or not index then return nil, "This request is no longer in your queue." end
    if action ~= "decline" and follows[action] ~= row.state then return nil, "That step is unavailable." end
    local state, body = action
    if action == "decline" then
        body = Z.Encode("N", row.id, "busy")
    elseif action == "accept" or action == "invite" then
        if Z.char.blocks[row.key] then return nil,"This rider is blocked. Manage blocks in Ride log." end
        local _, seats, canInvite = group()
        if D.short then return nil,"Waiting for two nearby helpers." end
        updateCapacity(true)
        if Z.ShardHeld(row) then return nil,"Gather another Soul Shard for this rider." end
        local member = Z.GroupUnit(row.key)
        if not member and (not canInvite or seats == 0) then return nil, "Check your group size and invite permissions." end
        if action == "accept" then
            state, body = "accepted", Z.Encode("A", row.id, row.price, 5)
        else
            if not member then
                if InCombatLockdown() then return nil, "Invite this rider after combat." end
                local fn = C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit
                local ok, result = pcall(fn, row.name)
                if not ok or Z.Public(result) == false then return nil, "Could not invite this rider." end
            end
            row.joined, row.unit = member ~= nil, member
            stage(row,"invited")
            return true
        end
    elseif action=="done" and Z.trade and Z.trade.key==row.key then
        return nil,"Wait for the trade result before finishing."
    else
        body = Z.Encode("S", row.id, action)
    end
    local ok, err = Z.Whisper(row.addr, body,row.native)
    if not ok then return nil, err or "Could not send the update. Try again." end
    if action == "decline" or action == "done" then
        row.completed = action == "done"
        remove(index)
    else
        row.auto = false
        clearStatus(row)
        row.state, row.since = state, GetTime()
        if state=="summoning" or state=="arrived" then row.retry,row.warned=nil,nil end
        row.checkCast=nil
        if state=="arrived" and row.price==0 then Z.FinishFree(row)
        elseif state=="arrived" or state=="portal" then changed() else Z.Changed() end
    end
    return true
end

local function autoInvite(t)
    if not Z.char.autoInvite or t < nextAuto or InCombatLockdown() then return end
    if (UnitIsDeadOrGhost and Z.Public(UnitIsDeadOrGhost("player")))
            or (UnitOnTaxi and Z.Public(UnitOnTaxi("player"))) then return end
    while inviteTimes[1] and t-inviteTimes[1].at >= 60 do table.remove(inviteTimes,1) end
    if #inviteTimes >= 8 then return end
    for _, row in ipairs(queue) do
        if row.auto and row.state == "pending" then
            if Z.Risk("rider",row.key,nil,nil,nil,row) then row.auto=false end
            for _, old in ipairs(inviteTimes) do
                if old.key == row.key and t-old.at < 30 then row.auto = false break end
            end
            if row.auto then
                nextAuto = t + 3
                local ok = Z.DriverAction(row,"accept")
                if not ok then return end
                inviteTimes[#inviteTimes+1] = {key=row.key,at=t}
                if not Z.DriverAction(row,"invite") then
                    -- Leave it accepted. No automatic attempts after a denied call.
                    Z.Notify("Use Invite in your queue for " .. row.name .. ".")
                end
                return
            end
        end
    end
end

-- One roster walk both rebinds riders and removes former guests who left.
-- Keep guests out of the helper count even between shifts.
local grouped,nextInviteCheck={},0
local function syncGroup()
    if #queue==0 and not next(guests) then return end
    local raid=IsInRaid and Z.Public(IsInRaid())
    local n=GetNumGroupMembers and Z.Public(GetNumGroupMembers())
    if not n then
        -- A transiently unavailable roster cannot prove anyone left, but
        -- the old tokens are no longer safe for proximity checks.
        for _,row in ipairs(queue) do row.unit=nil end
        return
    end
    nextInviteCheck=GetTime()+3
    for i=1,math.min(raid and 40 or 4,raid and n or n-1) do
        local unit=(raid and "raid" or "party")..i
        local key=Z.UnitKey(unit)
        if key then grouped[key]=unit end
    end
    for key in pairs(guests) do
        if not grouped[key] and not rider(key) then guests[key]=nil end
    end
    for _, row in ipairs(queue) do
        row.unit=grouped[row.key]
        if row.state ~= "pending" then
            local joined = row.unit~=nil
            if joined ~= row.joined then
                row.joined = joined
                row.unavailable=nil
                if joined and (row.state=="accepted" or row.state=="invited") then
                    if row.state == "accepted" then stage(row,"invited") end
                    row.since = GetTime()
                end
                changed()
            end
        end
    end
    for k in pairs(grouped) do grouped[k]=nil end
end

function Z.PruneGuests()
    -- During a shift, DriverEvent handles the same roster event below.
    if not D.active then syncGroup() end
end

-- A token can change before GROUP_ROSTER_UPDATE. Validate the eight rider
-- slots once, and rebuild all of them together if the raid was shuffled.
local function verifyUnits(t)
    for _,row in ipairs(queue) do
        if (row.unit and Z.UnitKey(row.unit)~=row.key)
            or (not row.unit and (row.joined or row.state=="portal"
                -- Names can finish loading after the only roster event.
                or (row.state=="invited" and (t>=nextInviteCheck or t-row.since>=60)))) then
            syncGroup()
            return
        end
    end
end

-- Read-only dispatch. A priority changes the suggestion, never the queue.
-- Equal priorities retain arrival order. Reuse these descriptors for the
-- tracker, the top card and the individual rows on both pages.
local function task(rank,title,label,hint,tone)
    return {rank=rank,title=title,label=label,hint=hint,tone=tone}
end
local jobs={
    trade=task(0,"Trading","Trading","Verify the trade partner and gold in the game window."),
    payment=task(0,"Checking trade","Checking","Wait for the game to confirm the trade."),
    casting=task(1,"Casting","Casting","Keep the channel open while your two helpers click the portal."),
    verify=task(2,"Check ritual","Check ritual","Confirm the portal opened before marking Portal up.","gold"),
    urgent=task(3,"Review now","Expiring","Less than 10 seconds left. Check the rider before accepting.","gold"),
    expiring=task(3,"Invite now","Expiring","This accepted ride expires in less than 10 seconds.","gold"),
    retry=task(4,"Retry ritual","Retry ritual","Check with the rider, then retry Ritual of Summoning in game.","gold"),
    collect=task(5,"Trade fare","Await trade","Open trade with the rider. A matching payment finishes the trip.","gold"),
    target=task(6,"Target next","Ready","Select this rider and cast Ritual of Summoning in game."),
    cast=task(6,"Cast ritual","Targeted","Your target matches. Cast Ritual of Summoning in game."),
    invite=task(7,"Send invite","Accepted","Use Invite to bring this rider into your group."),
    review=task(8,"Review rating","Low rating","Check the rating before accepting. Auto-invite is on hold.","red"),
    accept=task(8,"Review request","Pending","Review this request, then accept or decline."),
    recover=task(9,"Check payment","Await trade","Confirm payment with the rider. Use Finish to review an unresolved fare.","gold"),
    shard=task(10,"Need a shard","Needs shard","Gather another Soul Shard. This rider stays in your queue.","gold"),
    helper=task(10,"Need 1 helper","Needs crew","Bring one more helper nearby before casting.","gold"),
    helpers=task(10,"Need 2 helpers","Needs crew","Bring two helpers nearby before casting.","gold"),
    full=task(11,"Make room","Group full","Make room for a rider before sending another invite.","gold"),
    leader=task(11,"Need invite rights","No invite rights","Ask the leader for permission to invite riders.","gold"),
    combat=task(12,"After combat","In combat","Resume when combat ends. Your queue stays in order.","gold"),
    paused=task(12,"On hold","On hold","Resume when you are alive and off the flight path.","gold"),
    away=task(13,"Check rider","Away","Wait for the rider to come back before casting.","gold"),
    close=task(13,"Move closer","Out of range","Stand beside the rider to trade the fare.","gold"),
    select=task(13,"Target to trade","Await trade","Select the rider nearby to open trade.","gold"),
    auto=task(14,"Auto-invite","Auto-invite","Waiting for the next automatic invitation slot.","lilac"),
    joined=task(15,"Waiting to join","Invited","Waiting for the rider to accept your invitation.","lilac"),
    land=task(16,"Portal open","Portal up","Wait for the rider to land before trading.","lilac"),
    blocked=task(17,"Review block","Blocked","Review your private block in Ride log before proceeding.","red"),
}
jobs.accept.action,jobs.urgent.action="accept","accept"
jobs.helper.recruit,jobs.helpers.recruit=true,true
jobs.invite.action,jobs.expiring.action="invite","invite"
jobs.collect.action="trade"

local function riderTask(row,now,target,hold,crew)
    local state=row.state
    local age=now-(row.since or row.at or now)
    if Z.trade and Z.trade.key==row.key then return Z.trade.closed and jobs.payment or jobs.trade end
    if ritual and ritual.row==row then return jobs.casting end
    if state=="summoning" and not row.warned then return (row.checkCast or age>=45) and jobs.verify or jobs.casting end
    if state=="portal" and not row.warned then return jobs.land end
    if state=="invited" and not row.joined then return jobs.joined end
    if row.unavailable then return jobs.away end
    if hold then return hold end
    if state=="arrived" then
        local unit=row.unit or (target==row.key and "target")
        if not unit then return jobs.select end
        if status(CheckInteractDistance,unit,2)==false then return jobs.close end
        return (age<20 or target==row.key) and jobs.collect or jobs.recover
    end
    if state=="pending" or state=="accepted" then
        if Z.char.blocks[row.key] then return jobs.blocked end
        if D.short then return crew or jobs.helpers end
        if Z.ShardHeld(row) then return jobs.shard end
        if not row.unit then
            if D.canInvite==false then return jobs.leader end
            if D.seats==0 then return jobs.full end
        end
        if state=="accepted" then return age>=110 and jobs.expiring or jobs.invite end
        if age>=30 then return jobs.urgent end
        if row.reviewHold then return jobs.review end
        return row.auto and Z.char.autoInvite and jobs.auto or jobs.accept
    end
    if not row.joined then return jobs.away end
    if crew then return crew end
    if Z.ShardHeld(row) then return jobs.shard end
    if row.warned or row.retry then return jobs.retry end
    return target==row.key and jobs.cast or jobs.target
end

function Z.Dispatch(details)
    if details then for i=#details,#queue+1,-1 do details[i]=nil end end
    if not D.active then return nil,"Off shift" end
    local crew=(D.crew or 1)<2 and jobs.helpers or D.crew<3 and jobs.helper
    if #queue==0 then return nil,crew and crew.title or "Waiting for riders" end
    local now=GetTime()
    local hold=InCombatLockdown() and jobs.combat
        or (status(UnitIsDeadOrGhost,"player") or status(UnitOnTaxi,"player")) and jobs.paused
    local target=not hold and Z.UnitKey("target")
    local selected,job,index
    for i,row in ipairs(queue) do
        local nextJob=riderTask(row,now,target,hold,crew)
        if details then details[i]=nextJob end
        if not job or nextJob.rank<job.rank then selected,job,index=row,nextJob,i end
    end
    if Z.trade and job.rank>0 then return nil,"Finish trade" end
    return selected,job.title,index,job
end

local function resolveCast(c, success)
    if ritual ~= c then return end
    ritual = nil
    if c.row.live and c.row.state == "summoning" then
        stage(c.row,success and "portal" or "failed")
    end
end

local function startCast(guid,event)
    local now=GetTime()
    local row
    if sent then
        if now-sent.at<10 then row=sent.row end
        guid=guid or sent.guid
        sent=nil
    elseif event~="UNIT_SPELLCAST_SUCCEEDED" then
        -- A standalone completion may refer to an older target.
        row=rider(Z.UnitKey("target"))
    end
    rememberCast(guid)
    if not row or not row.live or (row.state ~= "invited" and row.state ~= "summoning" and row.state~="portal") then return end
    local unit=Z.GroupUnit(row.key)
    if not unit then return end
    row.joined,row.unit=true,unit
    row.warned,row.retry,row.checkCast=nil,nil,nil
    if row.state ~= "summoning" then stage(row,"summoning") end
    return {guid=guid,row=row,at=now,shards=shardCount(true)}
end

-- Observe only the player's ritual for a specific rider in the group.
-- The selected target may change between the cast and the channel ending.
function Z.DriverEvent(event, unit, a, b, c)
    if not D.active then return end
    if event == "GROUP_ROSTER_UPDATE" or event=="GROUP_LEFT" or event=="GROUP_JOINED" or event=="PLAYER_ENTERING_WORLD" then
        syncGroup()
        group()
        updateCapacity()
        return
    end
    if #queue==0 then return end
    if Z.Public(unit) ~= "player" then return end
    if event == "UNIT_SPELLCAST_SENT" then
        if Z.Public(c) ~= 698 then return end
        local who = Z.Public(a)
        local key
        if type(who) == "string" and who ~= "" then key = Z.Key(who)
        elseif not issecretvalue or not issecretvalue(a) then key = Z.UnitKey("target") end
        local guid=Z.Public(b)
        if seenCast(guid) or (guid and sent and sent.guid==guid) then return end
        if sent and sent.guid~=guid then rememberCast(sent.guid) end
        sent = {row=key and rider(key), guid=guid, at=GetTime()}
        return
    end
    if Z.Public(b) ~= 698 then return end
    local guid = Z.Public(a)
    if not ritual or ritual.guid~=guid then
        if seenCast(guid) then return end
        if sent and sent.guid and guid and sent.guid~=guid then
            if GetTime()-sent.at<10 then rememberCast(guid) return end
            rememberCast(sent.guid)
            sent=nil
        end
    end
    if sent and sent.guid==guid and (event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_INTERRUPTED") then
        rememberCast(guid)
        sent=nil
        return
    end
    if ritual and guid and ritual.guid ~= guid then
        if event=="UNIT_SPELLCAST_START" then resolveCast(ritual,false)
        elseif sent and sent.guid==guid and (event=="UNIT_SPELLCAST_CHANNEL_START" or event=="UNIT_SPELLCAST_SUCCEEDED") then
            -- A new confirmed cast may start before we see the previous
            -- channel stop. Ask for a check instead of guessing its result.
            ritual.row.checkCast=true
            ritual=nil
            Z.Changed()
        end
    end
    if ritual and guid and ritual.guid and ritual.guid ~= guid then return end
    if not ritual and (event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START"
            or event == "UNIT_SPELLCAST_SUCCEEDED") then
        ritual = startCast(guid,event)
    end
    local current = ritual
    if not current then return end
    if event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
        resolveCast(current,false)
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
        current.channel = GetTime()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and not current.success then
        current.success = true
        -- Some builds report the initial cast success just before CHANNEL_START.
        C_Timer.After(1.5,function()
            if not current.channel then resolveCast(current,true) end
        end)
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" and current.channel and not current.stopping then
        current.stopping=true
        local duration = GetTime()-current.channel
        -- Allow the interrupt event and item count to settle first.
        C_Timer.After(.75,function()
            if ritual ~= current then return end
            local remaining = shardCount(true)
            local consumed = remaining and current.shards and remaining < current.shards
            if consumed or (current.success and duration >= 1) then
                resolveCast(current,true)
            elseif current.row.live and current.row.state == "summoning" then
                ritual = nil
                current.row.checkCast=true
                Z.Changed()
                Z.Notify("Check the ritual for " .. current.row.name .. " and mark Portal up if it succeeded.")
            else
                ritual = nil
            end
        end)
    end
end

function Z.DriverTick()
    if not D.active and not close and #replies == 0 then return end
    local t = GetTime()
    if close and t >= close.at then
        if t < close.untilAt and Z.Broadcast(close.body, close.names[1]) then table.remove(close.names,1) end
        if t >= close.untilAt or #close.names == 0 then close = nil
        else close.at = t + 4 end
    end
    while replies[1] do
        local r = replies[1]
        if t < r.untilAt and (not r.row or (r.row.live and r.row.state==r.state)) then
            if Z.Whisper(r.addr,r.body,r.native) then table.remove(replies,1) end
            break
        end
        table.remove(replies,1)
    end
    if not D.active then return end
    local map, x, y = position()
    local zone = GetRealZoneText and Z.Public(GetRealZoneText())
    if (D.map and map and D.map ~= map) or (D.zone and zone and zone ~= "" and D.zone ~= "" and D.zone ~= zone)
        or (D.x and x and (D.x-x)^2 + (D.y-y)^2 > 225) or (IsInInstance and Z.Public(IsInInstance())) then
        Z.StopDrive()
        Z.Notify("Listing closed because you left the summon spot.")
        return
    end
    if x and not D.x then
        D.map, D.x, D.y = map, x, y
        changed()
    end
    if ritual and t-ritual.at>=45 then
        -- Missing stop/interrupt events should never strand the whole line
        -- or automatically claim that a portal opened.
        ritual.row.checkCast=true
        ritual=nil
        Z.Changed()
    end
    verifyUnits(t)
    local _, seats, canInvite = group()
    for i = #queue, 1, -1 do
        local row = queue[i]
        if row.unit and row.joined then
            local away=status(UnitIsConnected,row.unit)==false or status(UnitIsDeadOrGhost,row.unit)
                or status(UnitIsAFK,row.unit) or nil
            if away~=row.unavailable then row.unavailable=away Z.Changed() end
        end
        if row.state=="portal" and not row.unavailable and CheckInteractDistance and not InCombatLockdown() then
            local unit=row.unit
            if unit then
                local ok,near=pcall(CheckInteractDistance,unit,2)
                if ok and Z.Public(near) then Z.DriverArrived(row.key) end
            end
        end
        if row.live and row.state == "invited" and not row.joined and t - row.since >= 60 then
            -- A silent invitation failure should still allow a manual retry.
            if row.unit then row.joined = true
            else row.state = "accepted" end
            row.since = t
            group()
            changed()
        -- A joined rider can legitimately wait through several casts. Keep
        -- their slot for the same bounded window as the rider's trip timer.
        elseif row.live and t - row.since >= lifetime[row.state]
            and not (row.state=="invited" and row.joined and t-row.since<600 and row.unit)
            and not (Z.trade and Z.trade.key == row.key) then
            if row.state ~= "arrived" then defer(row.addr, Z.Encode("N", row.id, "busy"),nil,row.native) end
            remove(i)
        end
    end
    if not D.active then return end
    updateCapacity()
    if not D.short and #queue > 0 and seats > 0 and canInvite then autoInvite(t) end
    if t >= nextUpdate and (D.dirty or t >= D.heartbeat) then publish(t) end
    for _,slot in ipairs(inquiries) do
        local q=slot.query
        if q and t>=q.at and (q.addr or t>=nextUpdate) then
            if q.addr then Z.Whisper(q.addr, packet("D"),q.native)
            else publish(t, q.channel) end
            slot.query=nil
        end
    end
end
