local _,Z=...
-- Only a deliberate check-in creates a status. An explicit group sync can
-- repeat our own unexpired packet, never renew it or relay another player.
local P={ttl=180}
Z.party=P
local prefix="ZUBER_P"
local reports,roster,units,stops={},{},{},{}
local board={members=roster}
local channel,connected,dirty=nil,false,true
local saved,expiry
local nextPost,nextSync,nextReply=0,0,0
local reply
local cooldown=30
local support={}
local states={D=true,C=true,T=true,N=true,W=true,X=true}
for _,place in ipairs(Z.Places) do stops[place]=true end

local function safe(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b=pcall(fn,...)
    if ok then return Z.Public(a),Z.Public(b) end
end

local function route()
    local _,kind=safe(IsInInstance)
    if kind=="pvp" or kind=="arena" or not safe(IsInGroup) then return end
    local n=safe(GetNumGroupMembers)
    if type(n)~="number" or n<2 or n>40 or n~=math.floor(n) then return end
    if safe(IsInRaid) then return "RAID",n end
    if n<=5 then return "PARTY",n end
end

local function invalidate()
    if Z.ui.view=="party" and Z.IsOpen() then Z.Changed() end
end

local function reset()
    if reply then reply:Cancel() reply=nil end
    nextSync,nextReply=0,0
    for key in pairs(reports) do reports[key]=nil end
    board.mine,board.suggested=nil,nil
    dirty=true
    invalidate()
end

-- Forever may return the surname in UnitName's second slot. Roster names
-- are the only source of identities. Reject ambiguous same-name senders.
local function append(unit,key)
    local first,last=safe(UnitName,unit)
    if type(first)~="string" or first:find("[%z\1-\31\127|~]") then return end
    local name=Z.Name(first)
    if type(last)=="string" and last~="" and not last:find("[%z\1-\31\127|~]") and key==Z.Key(first.." "..last) then
        name=first.." "..last
    end
    local r={key=key,name=name,unit=unit,guid=safe(UnitGUID,unit)}
    roster[#roster+1]=r
    if units[key]~=nil then units[key]=false else units[key]=r end
end

local function refresh(mode,n)
    if channel~=mode then reset() channel=mode end
    if not dirty and #roster==(n or 1) then return end
    dirty=false
    for k in pairs(units) do units[k]=nil end
    for i=#roster,1,-1 do roster[i]=nil end
    local me=Z.UnitKey("player")
    if me then append("player",me) end
    if mode then
        local raid=mode=="RAID"
        for i=1,raid and n or n-1 do
            local unit=(raid and "raid" or "party")..i
            local key=Z.UnitKey(unit)
            if key and key~=me then append(unit,key) end
        end
    end
    local now=next(reports) and safe(GetServerTime) or 0
    for key,rec in pairs(reports) do
        local member=units[key]
        if not mode or not member or rec.stamp+P.ttl<=now or rec.guid and member.guid~=rec.guid then reports[key]=nil end
    end
end

local function class(unit)
    local _,id=safe(UnitClass,unit)
    return id
end

local function allowed(mode)
    if not mode then return "Join a party or raid to share." end
    if Z.ride or Z.drive.active then return "Finish your ride or shift before sharing." end
end

local function transmit(mode,msg)
    if not connected or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return false end
    local ok,first,second=pcall(C_ChatInfo.SendAddonMessage,prefix,msg,mode)
    local result=Z.Public(second)
    if result==nil then result=Z.Public(first) end
    return ok and result~=false and (type(result)~="number" or result==0)
end

-- Nothing polls on open, roster change or login. An explicit request names
-- no stop and asks only the current group to repeat its active check-ins.
function P.Sync()
    local mode,n=route()
    local err=allowed(mode)
    if err then return nil,err end
    if InCombatLockdown() then return nil,"Sync your group after combat." end
    refresh(mode,n)
    local r=units[Z.UnitKey("player")]
    if not r or r.unit~="player" then return nil,"Wait for your group roster to update." end
    local now,stamp=GetTime(),safe(GetServerTime)
    if not stamp then return nil,"Waiting for the game clock." end
    if now<nextSync then return nil,"Your last sync is still recent." end
    nextSync=now+cooldown
    if not transmit(mode,"2~"..stamp.."~Q") then
        nextSync=now+3
        return nil,"Sync unavailable. Try again or use the chat draft."
    end
    invalidate()
    return true
end

-- A whole burst of requests costs at most one response per willing member.
-- Stagger by roster name so raids do not all respond in the same frame.
local function queueReply(mode,requester,now)
    if reply or GetTime()<nextReply or allowed(mode) or InCombatLockdown() then return end
    local me=Z.UnitKey("player")
    local rec=reports[me]
    if not rec or rec.state=="X" or rec.stamp+P.ttl<=now or not units[me] or Z.char.blocks[requester.key] then return end
    local slot=0
    for _,r in ipairs(roster) do if r.key<me then slot=slot+1 end end
    reply=C_Timer.NewTimer(.2+slot*.09,function()
        reply=nil
        local current,n=route()
        if current~=mode or allowed(current) or InCombatLockdown() then return end
        refresh(current,n)
        local peer=units[requester.key]
        local clock=safe(GetServerTime)
        if not peer or peer.guid~=requester.guid or Z.UnitKey(peer.unit)~=peer.key or Z.char.blocks[peer.key]
            or peer.guid and safe(UnitGUID,peer.unit)~=peer.guid or safe(UnitIsConnected,peer.unit)==false
            or not clock or clock-now>6 or rec.stamp+P.ttl<=clock
            or reports[me]~=rec or Z.UnitKey("player")~=me then return end
        nextReply=GetTime()+cooldown
        transmit(mode,"1~"..rec.stamp.."~"..rec.state.."~"..rec.place)
    end)
end

-- The player may briefly keep a way back to a group before leaving it
-- themselves. This never enters SavedVariables or changes the group.
function P.ForgetLeader()
    if expiry then expiry:Cancel() end
    saved,expiry=nil,nil
    board.saved,board.away=nil,nil
    invalidate()
end

local function receive(body,dist,addr)
    if not connected or type(Z.Public(body))~="string" or #body>80 or
        type(Z.Public(addr))~="string" or #addr<2 or #addr>80 or addr:find("[^%w\128-\255 '%-]") then return end
    local mode,n=route()
    if not mode or Z.Public(dist)~=mode then return end
    local query=body:match("^2~(%d+)~Q$")
    local raw,state,place=body:match("^1~(%d+)~([A-Z])~([^~]*)$")
    if query then
        if reply or not next(reports) or GetTime()<nextReply then return end
        raw=query
    elseif not states[state] or (state=="X" and place~="" or state~="X" and not stops[place]) then return end
    if #raw>10 then return end
    local stamp,now=tonumber(raw),safe(GetServerTime)
    if not now or stamp>now+3 or stamp+(query and 8 or P.ttl)<=now then return end
    refresh(mode,n)
    local key=Z.Key(addr)
    local r=units[key]
    if not r or r.unit=="player" or Z.UnitKey(r.unit)~=key then return end
    -- Never attribute a realm-suffixed namesake to a group member.
    if Z.Name(addr)~=addr and addr:lower()~=key:gsub(" ","-") then
        local base,suffix=addr:match("^(.+)%-([^%-]+)$")
        if not base or Z.Key(base)~=key or suffix~=Z.localRealm then return end
    end
    if query then return queueReply(mode,r,now) end
    local last=reports[key]
    if last and (stamp<last.stamp or stamp==last.stamp and (last.state=="X" or state~="X")) then return end
    if state=="W" and class(r.unit)~="WARLOCK" then return end
    reports[key]={stamp=stamp,state=state,place=place,guid=r.guid}
    invalidate()
end

-- Reuse the current roster and summary while the panel is open. A member
-- who has not opted in is unknown, never inferred to be a helper.
function P.Board(place)
    local mode,n=route()
    refresh(mode,n)
    local now=safe(GetServerTime) or 0
    board.mode,board.place,board.reason=mode,place,allowed(mode)
    board.syncDelay=math.max(0,math.ceil(nextSync-GetTime()))
    board.casters,board.helpers,board.need,board.shared=0,0,0,0
    board.support=0
    for k in pairs(support) do support[k]=nil end
    board.suggested,board.mine,board.warlock,board.leader=nil,nil,false,nil
    if saved and GetTime()>=saved.untilAt then P.ForgetLeader() end
    board.saved=saved
    board.away=saved and units[saved.key]==nil
    for _,r in ipairs(roster) do
        local mine=r.unit=="player"
        local rec=reports[r.key]
        if rec and rec.stamp+P.ttl<=now then rec=nil reports[r.key]=nil end
        r.class=class(r.unit)
        r.offline=safe(UnitIsConnected,r.unit)==false
        r.unavailable=r.offline or safe(UnitIsDeadOrGhost,r.unit) or safe(UnitIsAFK,r.unit)
        r.status,r.place,r.age,r.report=nil,nil,nil,nil
        if mine then board.warlock=r.class=="WARLOCK" end
        if not saved and not board.leader and not mine and not board.reason and units[r.key]==r and not r.offline
            and safe(UnitIsGroupLeader,r.unit) and not Z.char.blocks[r.key] then board.leader=r end
        if rec and rec.state~="X" and units[r.key]==r then
            r.place,r.age,r.report=rec.place,math.max(0,now-rec.stamp),rec.state
            if mine then board.mine=rec
            elseif not r.unavailable then
                local count=(support[r.place] or 0)+1
                support[r.place]=count
                if count>board.support or count==board.support and r.place<board.suggested then
                    board.suggested,board.support=r.place,count
                end
            end
            if not r.unavailable and place==r.place then
                r.status=rec.state
                board.shared=board.shared+1
                if r.status=="W" and r.class=="WARLOCK" then board.casters=board.casters+1
                elseif r.status=="C" then board.helpers=board.helpers+1
                elseif r.status=="N" then board.need=board.need+1 end
            end
        end
    end
    return board
end

function P.SaveLeader(key)
    local r=P.Board().leader
    if not r or r.key~=key or Z.UnitKey(r.unit)~=key then return nil,"Check the group leader again." end
    local target=Z.ChatTarget(r)
    if not target or Z.Key(target)~=key then return nil,"Ask the leader directly." end
    saved={name=r.name,key=r.key,target=target,untilAt=GetTime()+600}
    expiry=C_Timer.NewTimer(600,function() expiry=nil P.ForgetLeader() end)
    invalidate()
    return true
end

function P.RejoinDraft()
    if not P.Board().away or Z.char.blocks[saved.key] then return nil,"Check your group leader again." end
    return "/w "..saved.target.." [Zuber] Hi! I'm ready to rejoin. Could you invite me back?"
end

function P.Share(place,state)
    local mode,n=route()
    local err=allowed(mode)
    if err and (not mode or state~="X") then return nil,err end
    if state=="X" then place="" end
    if not states[state] or state~="X" and not stops[place] then return nil,"Choose a known destination first." end
    if InCombatLockdown() then return nil,"Update your status after combat." end
    if not connected or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then
        return nil,"Addon messages unavailable. Use the chat draft."
    end
    local me=Z.UnitKey("player")
    refresh(mode,n)
    local r=units[me]
    if not r or r.unit~="player" then return nil,"Wait for your group roster to update." end
    if state=="W" and class("player")~="WARLOCK" then return nil,"Only warlocks can offer to summon." end
    local old=reports[me]
    local stamp=safe(GetServerTime)
    if not stamp then return nil,"Waiting for the game clock." end
    if state=="X" then
        if not old or old.state=="X" then return nil,"No active status." end
    elseif GetTime()<nextPost or old and old.stamp>=stamp then
        return nil,"Please wait a moment between updates."
    elseif old and old.place==place and old.state==state and stamp-old.stamp<10 then
        return nil,"Your status is already fresh." end
    nextPost=GetTime()+1
    local msg="1~"..stamp.."~"..state.."~"..place
    if not transmit(mode,msg) then
        return nil,"Status not sent. Try again or use the chat draft."
    end
    reports[me]={stamp=stamp,state=state,place=place,guid=r.guid}
    invalidate()
    return true
end

local lines={T="I'm on my way.",D="I'm at the entrance.",W="I can summon.",C="I can click.",N="Can I get a summon?"}
function P.Draft(place)
    if not stops[place] then return nil,"Choose a known destination first." end
    local b=P.Board(place)
    if b.reason then return nil,b.reason end
    local intro=b.mine and b.mine.place==place and lines[b.mine.state] or "Who's at the entrance?"
    local ask=b.casters==0 and " Can a warlock help?" or b.helpers==0 and " Can two people help click?"
        or b.helpers==1 and " Can one more person click?" or " Ready to start?"
    local label=Z.doors[place] and Z.doors[place].label or place
    return (b.mode=="RAID" and "/raid " or "/p ").."[Zuber] "..label.." - "..intro..ask
end

function Z.BindParty(handlers)
    local login,addon=handlers.PLAYER_LOGIN,handlers.CHAT_MSG_ADDON
    handlers.PLAYER_LOGIN=function(...)
        login(...)
        local api=C_ChatInfo
        if api and api.SendAddonMessage and api.RegisterAddonMessagePrefix then
            local ok,result=pcall(api.RegisterAddonMessagePrefix,prefix)
            connected=ok and Z.Public(result)~=false
        end
    end
    handlers.CHAT_MSG_ADDON=function(tag,...)
        if Z.Public(tag)==prefix then return receive(...) end
        addon(tag,...)
    end
    for _,event in ipairs({"GROUP_LEFT","GROUP_JOINED","GROUP_ROSTER_UPDATE","PLAYER_ENTERING_WORLD"}) do
        local old,clear=handlers[event],event=="GROUP_LEFT" or event=="GROUP_JOINED"
        handlers[event]=function(...)
            if old then old(...) end
            dirty=true
            if clear then reset()
            elseif next(reports) then refresh(route()) end
            invalidate()
        end
    end
end
