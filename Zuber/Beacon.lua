local _,Z=...
-- The leader can suggest one exact meeting point. Looking at a pin never
-- checks a member in, overrides an active request or changes the world map.
local P=Z.party
local B={ttl=600}
Z.Beacon=B
local mark,untilPost=nil,0
local known={}
for _,place in ipairs(Z.Places) do known[place]=true end

local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,v=pcall(fn,...)
    if ok then return Z.Public(v) end
end

local function leader(unit,key,guid)
    return unit and key and not Z.char.blocks[key] and read(UnitIsGroupLeader,unit)
        and read(UnitIsConnected,unit)~=false and Z.UnitKey(unit)==key
        and (not guid or guid==read(UnitGUID,unit))
end

local function changed()
    if Z.RefreshGroupStops then Z.RefreshGroupStops() end
    P.Invalidate()
end

function B.Reset()
    mark,untilPost=nil,0
end

function B.ChangedRoster()
    if not mark then return end
    local unit=mark.body and "player" or Z.GroupUnit(mark.key)
    if not leader(unit,mark.key,mark.guid) then
        mark=nil
        changed()
    end
end

function B.CanPin(board)
    if not board or not board.mode or board.reason then return false end
    local me=board.members[1]
    if not me or me.unit~="player" or not leader("player",me.key,me.guid) then return false end
    for i=2,#board.members do
        if board.members[i].key==me.key then return false end
    end
    return true
end

-- A clear is kept as a short-lived tombstone so a delayed sync cannot
-- resurrect the leader's previous choice. No timers or saved variables.
function B.Get(board)
    if not mark then return end
    local b=board or P.Board()
    if not mark or not b.mode then return end
    local now=read(GetServerTime)
    if not now then return end
    if mark.stamp+B.ttl<=now then mark=nil return end
    if not mark.place then return end
    local found
    for _,m in ipairs(b.members) do
        if m.key==mark.key then
            if found then return end
            found=m
        end
    end
    if not found or not leader(found.unit,mark.key,mark.guid) then return end
    return mark
end

function B.Receive(body,mode,sender,now)
    local raw,place=body:match("^4~(%d+)~([^~]*)$")
    if not raw or #raw>10 or (place~="" and not known[place]) then return end
    local stamp=tonumber(raw)
    if stamp>now+3 or stamp+B.ttl<=now or not leader(sender.unit,sender.key,sender.guid) then return end
    if mark and mark.key==sender.key and (stamp<mark.stamp or
        stamp==mark.stamp and (not mark.place or place~="")) then return end
    mark={place=place~="" and place or nil,key=sender.key,name=sender.name,guid=sender.guid,stamp=stamp}
    changed()
end

function B.Set(place)
    if place~=nil and not known[place] then return nil,"Choose a specific stop to pin." end
    local b=P.Board()
    if b.reason then return nil,b.reason end
    if InCombatLockdown() then return nil,"Change the group pin after combat." end
    local me=b.members[1]
    if not me or me.unit~="player" or me.key~=Z.UnitKey("player") or not B.CanPin(b) then
        return nil,"Only the group leader can pin a stop."
    end
    local now=read(GetServerTime)
    if not now then return nil,"Waiting for the game clock." end
    local current=B.Get(b)
    if not place and not current then return nil,"There is no group pin to clear." end
    if place and (GetTime()<untilPost or mark and mark.body and now<=mark.stamp) then
        return nil,"Wait a few seconds before pinning another stop."
    end
    local msg="4~"..now.."~"..(place or "")
    if not P.Send(b.mode,msg) then return nil,"Pin update failed. Try again or use a chat draft." end
    mark={place=place,key=me.key,name=me.name,guid=me.guid,stamp=now,body=msg}
    untilPost=GetTime()+3
    changed()
    return true
end

-- Only the original leader can answer an explicit, rate-limited Sync.
-- Reuse the original timestamp, even when no status has been posted.
function B.HasReply()
    return mark and mark.body and mark.place and mark.key==Z.UnitKey("player") and mark.stamp+B.ttl>(read(GetServerTime) or math.huge)
end

function B.Reply(mode,clock)
    if not B.HasReply() or InCombatLockdown() then return end
    local b=P.Board()
    local current=B.Get(b)
    if mode==b.mode and current and current.body and B.CanPin(b) and clock<current.stamp+B.ttl then
        return P.Send(mode,current.body)
    end
end
