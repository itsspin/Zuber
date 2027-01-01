local _,Z=...
local P={}
Z.ClickerPay=P

-- A public post contains only the offered percentage per helper, a duration
-- and a short token. All replies and accounting use direct addon messages.
local function ticket(id)
    return type(id)=="string" and #id==8 and id:match("^[a-zA-Z]+$")
end

function P.Terms(code)
    if type(code)~="string" or #code>16 then return end
    local rate,minutes,id=code:match("^z(%d%d)x(%d%d):(%a+)$")
    rate,minutes=tonumber(rate),tonumber(minutes)
    if not ticket(id) or rate<10 or rate>30 or rate%5~=0
        or minutes<15 or minutes>60 or minutes%15~=0 then return end
    return {code=code,rate=rate,minutes=minutes,id=id}
end

function P.Label(terms)
    return terms.rate.."% each   /   "..terms.minutes.." min"
end

function P.Amount(r)
    return math.floor(r.base*r.rate/100)
end

-- Driver and helper keep their own copy. Agreements are session-only.
-- Never send a rider identity, tip, balance or trade action to a helper.
local seats,archive,waiting={}, {}, {}
local mine,sendAfter=nil,0
local replayWindow=180
local function bind(peer,id,terms,driver)
    return {key=peer.key,addr=peer.addr,name=peer.name,id=id,rate=terms.rate,
        minutes=terms.minutes,driver=driver,base=0,count=0,seq=0,expiry=GetTime()+120}
end

local function matches(r,id,addr)
    return r and r.id==id and Z.SamePeer(r.addr,addr)
end

function P.Records()
    local list={}
    if mine then list[1]=mine end
    for _,r in pairs(seats) do list[#list+1]=r end
    if #list>1 then table.sort(list,function(a,b) return a.key<b.key end) end
    for _,r in ipairs(archive) do list[#list+1]=r end
    return list
end

function P.Pending(key)
    return seats[key]~=nil
end

-- A helper can review terms for two minutes, then take up to two more
-- to join. Only check these two seats when the captain clicks Invite.
function P.WaitingToJoin()
    local n=0
    for key,r in pairs(seats) do
        if not r.joined and not Z.GroupUnit(key) then n=n+1 end
    end
    return n
end

function P.Helping()
    return mine~=nil
end

function P.Clock(r)
    local duration=r.minutes*60
    local elapsed=r.started and math.max(0,math.min(duration,GetServerTime()-r.started)) or 0
    return elapsed,duration-elapsed
end

function P.Time(seconds)
    return ("%d:%02d"):format(math.floor(seconds/60),seconds%60)
end

-- Statements report changes, not heartbeats. A quiet driver can simply
-- have had no paid fares. Don't infer a disconnect from the clock.
function P.Phase(r,now)
    if r.missing or r.offline then return "group" end
    if r.seq==0 then return now-r.acceptedAt>=8 and "retry" or "confirm" end
    if not r.joined then return "join" end
    if now-r.received>=120 then return "quiet" end
    return r.started and "live" or "ready"
end

local compact={
    group={"Check your group","Reconnect with your Warlock"},
    retry={"Confirming split","Retry or whisper your Warlock"},
    confirm={"Confirming split","Waiting for your Warlock"},
    join={"Join the party","Accept the game invitation"},
    ready={"Crew ready","Waiting for your Warlock"},
}
function P.Tracker()
    if not mine then return end
    local phase=P.Phase(mine,GetTime())
    local label=compact[phase]
    if label then return label[1],label[2] end
    local _,left=P.Clock(mine)
    local heading=mine.started and "Clicker   /   "..P.Time(left).." left" or "Crew ready"
    if phase=="quiet" then return heading,"No recent update   /   Check pay" end
    local amount=P.Amount(mine)
    return heading,(amount>0 and Z.Cost(amount) or "0c").." est.   /   Click portals"
end

local function archived(id,addr,driver,now)
    for _,r in ipairs(archive) do
        if r.driver==driver and now-r.ended<replayWindow and matches(r,id,addr) then return r end
    end
end

-- A settlement is a private reminder, not a trade or a claim about a peer.
function P.Mark(r)
    if not r.ended or not r.accepted or r.hold or P.Amount(r)==0 then return end
    r.settled=not r.settled
    Z.Changed()
    return true
end

function P.SyncDelay(r,now)
    if not r or r.driver or r.final or Z.char.blocks[r.key] then return end
    if r==mine and (now>=r.expiry or r.seq==0 and now-r.acceptedAt>=40) then return end
    if r~=mine and (not r.ended or now-r.ended>=replayWindow) then return end
    return math.max(0,math.ceil((r.requestAfter or r.acceptedAt+8)-now))
end

-- A user may retry a missing acknowledgement or request a cumulative
-- statement. Only send to the Warlock who made this exact agreement.
function P.Sync(r)
    local now=GetTime()
    if P.SyncDelay(r,now)~=0 then return nil,"Check this agreement again shortly." end
    if r~=mine and not archived(r.id,r.addr,false,now) then return nil,"This shift has expired." end
    if not Z.CanSendExtra() then return nil,"The network is busy. Try again in a few seconds." end
    local retry=r==mine and r.seq==0
    local ok,why=Z.Whisper(r.addr,Z.Encode("H",retry and "HA" or "HR",r.id),true)
    if not ok then return nil,why end
    r.requestAfter=now+15
    Z.Changed()
    return true,retry and "Acceptance resent. Wait for your Warlock to confirm."
        or "Requested a private update. If there is no reply, whisper the Warlock."
end

function P.Offer(peer)
    if mine or seats[peer.key] then return nil,"A crew agreement is already pending." end
    local n=0
    for _ in pairs(seats) do n=n+1 end
    if n>=2 then return nil,"Your two crew offers are already in use." end
    local r=bind(peer,Z.Id(8),peer.terms,true)
    local ok,why=Z.Whisper(r.addr,Z.Encode("H","HC",r.id,peer.terms.code),true)
    if not ok then return nil,why end
    seats[r.key]=r
    return true
end

function P.ValidOffer(f,posted)
    return #f==3 and ticket(f[2]) and posted and posted.code==f[3]
end

function P.Answer(card,accept)
    if accept and (mine or next(seats)) then return nil,"Finish your current crew agreement first." end
    local ok,why=Z.Whisper(card.addr,Z.Encode("H",accept and "HA" or "HX",card.id),true)
    if not ok then return nil,why end
    if accept then
        mine=bind(card,card.id,card.terms,false)
        mine.accepted,mine.acceptedAt,mine.acceptedClock=true,GetTime(),GetServerTime()
        mine.expiry=GetTime()+1800
        card.pay=mine
    end
    return true
end

-- Keep only one outstanding cumulative statement per recipient. An update
-- replaces a lost one. Throttle and age out even when messaging is blocked.
local function queue(r,now)
    r.seq=r.seq+1
    r.pendingUntil=now+30
    waiting[r.id]=r
end

local function transmit(r,now)
    local state=r.ended and "end" or r.started and "live" or "ready"
    local body=Z.Encode("H","HP",r.id,r.seq,state,r.base,r.count,r.started or 0)
    if Z.Whisper(r.addr,body,true) then waiting[r.id]=nil end
    sendAfter=now+2
end

local function finish(r,now)
    if not r or r.ended then return end
    r.ended=now
    if r==mine then mine=nil else seats[r.key]=nil end
    if r.accepted then
        table.insert(archive,1,r)
        if #archive>8 then table.remove(archive) end
        if r.driver then queue(r,now) end
    end
    Z.Changed()
end

function P.Withdraw(key,expected)
    local r=seats[key]
    if r and not r.accepted and (not expected or r==expected) then
        finish(r,GetTime())
        Z.Whisper(r.addr,Z.Encode("H","HX",r.id),true)
        return true
    end
end

function P.Leave()
    if not mine then return true end
    local ok=Z.Whisper(mine.addr,Z.Encode("H","HX",mine.id),true)
    finish(mine,GetTime())
    return ok
end

local function connected(unit)
    if not UnitIsConnected then return true end
    local ok,online=pcall(UnitIsConnected,unit)
    return ok and Z.Public(online)==true
end

local function roster(r,now,clock)
    if r.ended then return end
    if Z.char.blocks[r.key] or now>=r.expiry or (r.started and clock>=r.started+r.minutes*60) then
        finish(r,now)
        return
    end
    if not r.accepted then return end
    -- A withdrawn invitation can cross the helper's acceptance in transit.
    -- Don't hold an unconfirmed seat for an entire shift.
    if not r.driver and r.seq==0 and now-r.acceptedAt>=40 then
        P.Leave()
        return
    end
    local unit=Z.GroupUnit(r.key)
    if not unit then
        if r.joined then
            r.missing=r.missing or now
            if now-r.missing>=3 then finish(r,now) end
        elseif now-r.acceptedAt>=120 then finish(r,now) end
        return
    end
    r.joined,r.missing=true,nil
    r.offline=not connected(unit)
    if r.offline then return end
    if r.driver and not r.started and Z.drive.active and Z.drive.shift then
        r.started,r.shift=clock,Z.drive.shift
        r.expiry=now+r.minutes*60
        queue(r,now)
        Z.Changed()
    end
    return true
end

function Z.CheckClickerRoster()
    if not mine and not next(seats) then return end
    local now,clock=GetTime(),GetServerTime()
    if mine then roster(mine,now,clock) end
    for _,r in pairs(seats) do roster(r,now,clock) end
end

-- Capture eligibility once when a matching trade closes. The success
-- event can arrive later, after a helper joins, leaves or changes terms.
-- An empty snapshot is deliberate. Closing alone never credits a fare.
function Z.HoldClickers(t)
    local row=t.row
    if t.crew or not row or not row.shift or t.key~=row.key or t.quote~=row.price then return end
    t.crew={}
    if row.shift~=Z.drive.shift or not Z.drive.active or not next(seats) then return end
    local now,clock=GetTime(),GetServerTime()
    for _,r in pairs(seats) do
        if r.key~=row.key and roster(r,now,clock) and r.shift==row.shift then
            t.crew[#t.crew+1]=r
            r.hold=t
        end
    end
end

function Z.EndClickerTrade(t,success)
    local crew=t.crew
    if not crew then return end
    t.crew=nil
    for _,r in ipairs(crew) do
        if r.hold==t then r.hold=nil end
    end
    -- The regular fare handler still has to settle this exact row.
    if success then t.row.tradeCrew=crew end
end

-- A contract rounds its cumulative share down to copper. Add the
-- difference to the shift, so repeated small fares add up correctly
-- even when rates differ or the eight-record crew archive rolls over.
local function credit(r,price,now)
    local before=P.Amount(r)
    r.base,r.count=r.base+price,r.count+1
    local s=r.shift
    if s.accrued~=nil then s.accrued=s.accrued+(P.Amount(r)-before) end
    queue(r,now)
    Z.Changed()
end

function Z.ClickerReceipt(row)
    if row.helperCounted then return end
    local e=row.entry
    if not e or e.status~="paid" or e.price<=0 or not e.amount or e.amount<e.price or not row.shift then return end
    row.helperCounted=true
    local crew=row.tradeCrew
    if crew then
        row.tradeCrew=nil
        local now=GetTime()
        for _,r in ipairs(crew) do
            if row.shift==r.shift then credit(r,e.price,now) end
        end
        return
    end
    -- Some clients report success while the window is still open.
    if not next(seats) or not Z.drive.active or row.shift~=Z.drive.shift then return end
    local now,clock=GetTime(),GetServerTime()
    for _,r in pairs(seats) do
        if r.key~=row.key and roster(r,now,clock) and r.shift==row.shift then
            credit(r,e.price,now)
        end
    end
end

function Z.CloseClickerShift()
    local now=GetTime()
    for key,r in pairs(seats) do
        if r.accepted then
            finish(r,now)
            if not r.hold and not Z.char.blocks[r.key] and Z.CanSendExtra() then transmit(r,now) end
        else P.Withdraw(key) end
    end
end

function P.Tick(now)
    Z.CheckClickerRoster()
    if now<sendAfter or not next(waiting) then return end
    for id,r in pairs(waiting) do
        -- Journey owns the trade timeout. Never publish a final statement
        -- while a delayed success can still credit this agreement.
        if now>=r.pendingUntil or Z.char.blocks[r.key] then waiting[id]=nil
        elseif not r.hold and Z.CanSendExtra() then transmit(r,now) return end
    end
end

local function update(f,addr,now)
    if #f~=7 then return end
    local r=mine
    if not matches(r,f[2],addr) then
        -- A final snapshot may follow the helper's own leave or a roster event.
        if f[4]~="end" then return end
        r=archived(f[2],addr,false,now)
        if not r then return end
    end
    if r.final then return end
    local seq,stage=Z.Number(f[3],1,99999),f[4]
    local count,started=Z.Number(f[6],0,10000),Z.Number(f[7],0,4294967295)
    local base=#f[5]<=12 and f[5]:match("^%d+$") and tonumber(f[5])
    local clock=GetServerTime()
    if not seq or seq<=r.seq or not count or not started or not base
        or (stage~="ready" and stage~="live" and stage~="end")
        -- Each new paid fare contributes between one copper and the cap.
        or count<r.count or base-r.base<count-r.count or base-r.base>(count-r.count)*99999999
        or (r.started and started~=r.started)
        or (started==0 and (stage=="live" or count>0))
        or (started>0 and (stage=="ready" or started>clock+5 or started<r.acceptedClock-5
            or clock-started>r.minutes*60+replayWindow+5))
        or (count>0 and not r.joined and not Z.GroupUnit(r.key)) then return end
    if base~=r.base then r.settled=nil end
    r.seq,r.base,r.count,r.received=seq,base,count,now
    if started>0 then
        r.started=started
        r.expiry=now+math.max(0,started+r.minutes*60-clock)
    end
    if stage=="end" then
        r.final=true
        finish(r,now)
    end
    Z.Changed()
end

-- The dispatcher already checks the native prefix, sender and whisper scope.
function P.Receive(f,addr,key)
    local now=GetTime()
    if f[1]=="HP" then return update(f,addr,now) end
    if #f~=2 then return end
    if f[1]=="HX" and matches(mine,f[2],addr) then
        finish(mine,now)
        return true
    end
    local r=seats[key]
    if f[1]=="HR" and not matches(r,f[2],addr) then r=archived(f[2],addr,true,now) end
    if not matches(r,f[2],addr) then return end
    if f[1]=="HX" then
        finish(r,now)
        return true
    elseif f[1]=="HA" and not r.accepted and now<r.expiry then
        r.accepted,r.acceptedAt,r.expiry=true,now,now+1800
        r.replyAfter=now+6
        queue(r,now)
        roster(r,now,GetServerTime())
        Z.Changed()
    elseif (f[1]=="HR" or f[1]=="HA") and r.accepted and not r.hold
        and now>=(r.replyAfter or 0) and not waiting[r.id] then
        -- Re-send once per interval, without changing the contract, its
        -- clock or the original membership. Reuse the low-priority queue.
        r.replyAfter=now+15
        queue(r,now)
    end
end
