local _,Z=...
-- Party check-ins are the source of truth. A hold only pairs two exact
-- check-ins for a short time. It never selects a target or starts a spell.
local R={ttl=45}
Z.Rally=R
local P=Z.party
local board={waiting={},claimed={},here={},others={}}
local members,helpers,holds={},{},{}
local nextClaim,lastStamp=0,0
local pending=false

local function clear(t)
    for k in pairs(t) do t[k]=nil end
end

function R.Reset()
    clear(holds)
    nextClaim,lastStamp,pending=0,0,false
end

function R.ChangedRoster(units)
    for key,h in pairs(holds) do
        local a,b=units[key],units[h.rider]
        if not a or not b or a.guid~=h.casterGuid or b.guid~=h.riderGuid then holds[key]=nil end
    end
end

-- Only one record per caster, including releases and lost races. Retain
-- the original ID so late copies of a claim cannot bring it back to life.
local function packet(h,action)
    return table.concat({"3",h.stamp,action,h.casterStamp,h.riderStamp,h.rider},"~")
end

local function hold(caster,rider,stamp,a,b)
    return {stamp=stamp,rider=rider.key,casterStamp=a,riderStamp=b,
        casterGuid=caster.guid,riderGuid=rider.guid,
        expires=math.min(stamp+R.ttl,a+P.ttl,b+P.ttl)}
end

local function earlier(a,b)
    return a.since<b.since or a.since==b.since and a.key<b.key
end

-- A sync reply from the caster can beat the rider and both clickers.
-- Until the matching reports arrive it is only a pending packet. Recheck
-- all four volunteers and bind using roster identities, never chat names.
local function resolve(group,now)
    pending=false
    clear(members)
    clear(helpers)
    for _,m in ipairs(group.members) do
        m.claim,m.left,m.position=nil,nil,nil
        members[m.key]=m
        if m.report=="C" and not m.unavailable then helpers[m.place]=(helpers[m.place] or 0)+1 end
    end
    for key,h in pairs(holds) do
        local a,b=members[key],members[h.rider]
        if h.expires<=now or not a or not b then
            holds[key]=nil
        elseif not h.closed then
            local pair=a.report=="W" and b.report=="N" and a.place==b.place
                and a.stamp==h.casterStamp and b.stamp==h.riderStamp
            if not h.live and h.pending and h.pending<now
                or a.guid~=h.casterGuid or b.guid~=h.riderGuid or a.class~="WARLOCK"
                or a.unavailable or b.unavailable or Z.char.blocks[key] or Z.char.blocks[h.rider] then
                h.closed=true
            elseif not pair or not h.live and (helpers[a.place] or 0)<2 then
                if h.live or not h.pending then h.closed=true else pending=true end
            else
                -- Same-second simultaneous claims converge on all clients
                -- regardless of message order. Losing holds stay closed.
                h.live=true
                local previous=b.claim
                local other=previous and holds[previous.key]
                if other and (other.stamp<h.stamp or other.stamp==h.stamp and previous.key<key) then
                    h.closed=true
                else
                    if other then other.closed=true end
                    b.claim,b.left=a,h.expires-now
                end
            end
        end
    end
end

-- A check-in and a claim travel from different senders. Allow a brief
-- reordering window even when the panel is closed. No polling or retries.
function R.CheckIn()
    if pending then resolve(P.Board(),Z.Public(GetServerTime()) or 0) end
end

local function reason(b,now)
    if b.party.reason then return b.party.reason end
    if not b.place then return "Choose a destination." end
    if InCombatLockdown() then return "Claim after combat." end
    if not b.mine or b.mine.status~="W" then return "Offer to summon at this stop first." end
    if b.assigned then return "Finish or release your rider first." end
    if not b.ready then return "Two clickers must check in here." end
    if not b.next then return "No riders waiting." end
    if GetTime()<nextClaim or now<=lastStamp then return "Wait a second before claiming again." end
end

-- Reuse the group's member records and the four short lists. Only called
-- by visible UI, explicit user actions, or a voluntary sync reply.
function R.Board(place)
    local b=board
    local group=P.Board(place)
    b.place,b.party=place,group
    b.mine,b.assigned=nil,nil
    local now=Z.Public(GetServerTime()) or 0
    resolve(group,now)
    clear(b.waiting)
    clear(b.claimed)
    clear(b.here)
    clear(b.others)
    for _,m in ipairs(group.members) do
        if m.unit=="player" then b.mine=m end
        local list=b.others
        if m.status=="N" then
            if m.claim then
                list=b.claimed
                if m.claim.unit=="player" then b.assigned=m end
            else
                list=b.waiting
            end
        elseif m.status=="W" or m.status=="D" or m.status=="C" then
            list=b.here
        else
            m.claim,m.left=nil,nil
        end
        list[#list+1]=m
    end
    table.sort(b.waiting,earlier)
    table.sort(b.claimed,earlier)
    for i,m in ipairs(b.waiting) do m.position=i end
    b.total=#b.here+#b.waiting+#b.claimed
    b.ready=group.casters>0 and group.helpers>=2
    b.next=b.waiting[1]
    b.reason=reason(b,now)
    b.canClaim=b.reason==nil
    b.canRelease=b.assigned~=nil and not InCombatLockdown()
    return b
end

function R.Claim(place,key,stamp)
    local b=R.Board(place)
    if b.reason then return nil,b.reason end
    local rider=members[key]
    if not rider or not rider.position or rider.stamp~=stamp then return nil,"Check the waiting list again." end
    local now=Z.Public(GetServerTime())
    if not now or now<=lastStamp then return nil,"Waiting for the game clock." end
    local h=hold(b.mine,rider,now,b.mine.stamp,rider.stamp)
    if h.expires<=now or not P.Send(b.party.mode,packet(h,"A")) then
        return nil,"Could not claim this rider. Check the group again."
    end
    h.live=true
    nextClaim,lastStamp=GetTime()+1,now
    holds[b.mine.key]=h
    P.Invalidate()
    return true
end

function R.Release(place,key,stamp)
    local b=R.Board(place)
    local rider=b.assigned
    if InCombatLockdown() then return nil,"Release after combat." end
    if not rider or rider.key~=key or rider.stamp~=stamp then return nil,"Check your rider again." end
    local h=holds[b.mine.key]
    if not P.Send(b.party.mode,packet(h,"X")) then return nil,"Release failed. Check the group again." end
    h.closed=true
    P.Invalidate()
    return true
end

function R.Receive(body,sender,now,units,reports,syncing)
    local s,action,a,b,key=body:match("^3~(%d+)~([AX])~(%d+)~(%d+)~([^~]+)$")
    if not s or #s>10 or #a>10 or #b>10 or #key>80 or sender.key==key or Z.char.blocks[key] then return end
    local stamp,cs,rs=tonumber(s),tonumber(a),tonumber(b)
    if stamp>now+3 or stamp+R.ttl<=now or cs>stamp+3 or rs>stamp+3
        or cs+P.ttl<=now or rs+P.ttl<=now then return end
    local rider=units[key]
    if not rider or Z.UnitKey(rider.unit)~=key then return end
    local old=holds[sender.key]
    if old and old.stamp>=stamp then
        if old.stamp==stamp and action=="X" and not old.closed and old.rider==key
            and old.casterStamp==cs and old.riderStamp==rs then
            old.closed=true
            P.Invalidate()
        end
        return
    end
    local casterRec,riderRec=reports[sender.key],reports[key]
    local deadline=math.max(syncing or 0,stamp+3)
    local hasCaster=casterRec and casterRec.state=="W" and casterRec.stamp==cs
    local hasRider=riderRec and riderRec.state=="N" and riderRec.stamp==rs
    if not hasCaster and (now>deadline or casterRec and casterRec.stamp>=cs)
        or not hasRider and (now>deadline or rider.unit=="player" or riderRec and riderRec.stamp>=rs)
        or hasCaster and hasRider and casterRec.place~=riderRec.place then return end
    local h=hold(sender,rider,stamp,cs,rs)
    h.closed=action=="X"
    if now<=deadline then h.pending=deadline end
    holds[sender.key]=h
    -- Resolve immediately so a losing hold cannot spring back when the
    -- winner releases before the next UI paint.
    if not h.closed then resolve(P.Board(),now) end
    P.Invalidate()
end

function R.Reply(mode,now,place)
    local b=R.Board(place)
    local h=b.assigned and holds[b.mine.key]
    if h and h.expires>now and mode==b.party.mode then P.Send(mode,packet(h,"A")) end
end
