local _,Z=...
local pending

local function number(value,lo,hi)
    if type(value)=="number" and value>=lo and value<=hi and value%1==0 then return value end
end

local function text(value,max)
    if type(value)=="string" and #value>0 and #value<=max and not value:find("[%c|~]") then return value end
end

local function person(value)
    if text(value,80) and Z.ChatTarget({addr=value}) then return value end
end

local function guid(unit)
    if not unit or not UnitGUID then return end
    local ok,value=pcall(UnitGUID,unit)
    if ok then return text(Z.Public(value),80) end
end

-- Only small, explicitly selected fields survive a UI reload. In particular,
-- never save a request body, an outstanding trade, or a confirmation click.
function Z.SaveRide()
    pending=nil
    if not Z.char then return end
    Z.char.resume=nil
    local s=Z.summary
    local r=Z.ride or (s and s.trip)
    if not r or Z.drive.active or not r.d or not r.id then return end
    local now,t=GetServerTime(),GetTime()
    local d=r.d
    local save={version=1,owner=Z.me,player=guid("player"),faction=Z.myFaction,world=Z.World(),
        reported=d.reported,samples=d.samples,
        saved=now,id=r.id,addr=r.addr,wire=d.wire,price=r.price,quote=d.price,map=d.map,
        x=d.x,y=d.y,reviews=d.reviews,native=d.native==true,review=r.review,realm=d.world,state=r.state,
        started=now-math.floor(t-r.at),changed=now-math.floor(t-r.changed)}
    if r.receipt then
        -- Reuse the original receipt, never issue one by restoring a trip.
        local entry=r.receipt
        if not s or s.receipt~=entry or entry.stars or Z.db.pass.history[1]~=entry then return end
        save.mode,save.paidAt,save.count="rating",entry.at,Z.db.pass.count
    elseif not Z.ride or (Z.trade and Z.trade.ride==r) then
        -- A disconnected trade's outcome is unknown. Only offer the existing
        -- manual review screen. Do not ask for another payment.
        if r.state~="arrived" or r.price<=0 then return end
        save.mode="review"
    else
        save.mode="ride"
        save.shouted=r.shouted or nil
        save.savedOnly=r.saved
        save.pick=r.mode
        save.node=d.node
        if r.rules then
            save.alert=true
            save.cap,save.ahead,save.crew=r.rules.fare,r.rules.ahead,r.rules.fullCrew==true
        end
        save.driver=guid(Z.GroupUnit(r.key))
        save.alt=person(d.summoner)
        save.caster=r.crew and person(r.crew[r.caster])
        save.summoner=person(r.summonerName)
        save.summonerAddr=person(r.summonerAddr)
        save.summonerGUID=text(r.summonerGUID,80)
        save.landed=r.landed
        if r.acceptedSummon and r.summonAt and not r.landed and r.castOrigin then
            -- Waiting at the prompt does not count as time spent in transit.
            save.acceptedAt=now-math.floor(t-(r.acceptedAt or r.summonAt))
            save.fromMap=r.castOrigin.map
            save.fromX=r.castOrigin.x and math.floor(r.castOrigin.x)
            save.fromY=r.castOrigin.y and math.floor(r.castOrigin.y)
        end
    end
    Z.char.resume=save
end

-- Do not register the recovered quote as a live listing. Rebuild its labels
-- from the local destination guide and keep the originally agreed fare.
local function decode(s,now)
    if type(s)~="table" or s.version~=1 or not text(s.owner,80) or s.owner~=Z.me or s.faction~=Z.myFaction
        or Z.myFaction=="" or (s.player and s.player~=guid("player"))
        or s.world~=Z.World() or not number(s.saved,now-120,now)
        or not person(s.addr) or Z.Key(s.addr)==Z.me or not text(s.wire,60)
        or not text(s.id,6) or #s.id~=6 or not s.id:match("^%a+$")
        or not number(s.quote,0,99999999) or not number(s.price,0,s.quote)
        or not number(s.started,now-1800,s.saved) or not number(s.changed,s.started,s.saved)
        or type(s.realm)~="string" or (s.realm~="" and not s.realm:match("^[A-J]$"))
        or not Z.steps[s.state] or Z.steps[s.state]>Z.steps.arrived then return end
    local dest,region,category=Z.PlaceInfo(Z.PlaceCode(s.wire) or Z.Trim(s.wire))
    if dest=="" then return end
    local d={name=Z.Name(s.addr),addr=s.addr,key=Z.Key(s.addr),price=s.quote,wire=s.wire,
        dest=dest,door=Z.AtDoor(dest,s.wire),region=region,category=category,world=s.realm,reviews=s.reviews==true,
        map=number(s.map,1,99999),x=number(s.x,0,1000),y=number(s.y,0,1000),
        summoner=person(s.alt),queue=0,native=s.native==true}
    if type(s.reported)=="number" and s.reported>=1 and s.reported<=5 and number(s.samples,1,999999) then
        d.reported,d.samples=s.reported,s.samples
    end
    local t=GetTime()
    local rules
    d.node=number(s.node,1,9999999)
    if s.alert==true then
        if s.cap~=nil and not number(s.cap,0,99999999) or s.ahead~=nil and s.ahead~=0 and s.ahead~=1 and s.ahead~=3
            or type(s.crew)~="boolean" then return end
        rules={world=s.world,place=d.dest,fare=s.cap,ahead=s.ahead,fullCrew=s.crew,
            saved=s.savedOnly==true,mode=type(s.pick)=="string" and Z.pickNames[s.pick] and s.pick or nil}
    end
    return {d=d,key=d.key,addr=d.addr,price=s.price,id=s.id,restored=true,retried=true,
        rules=rules,mode=type(s.pick)=="string" and Z.pickNames[s.pick] and s.pick or nil,
        review=d.reviews and number(s.review,1,5) or nil,
        state=s.state,saved=s.savedOnly==true,at=t-(now-s.started),changed=t-(now-s.changed)}
end

local function resume(s,attempt)
    if pending~=s then return end
    pending=nil
    if type(s)~="table" or Z.ride or Z.summary or Z.drive.active or Z.trade or Z.RideConflict() then return end
    -- Both roster and identity APIs can be incomplete on the first frame.
    local function waitForLogin()
        if attempt<5 then
            pending=s
            C_Timer.After(1,function() resume(s,attempt+1) end)
        else
            Z.Notify("Could not confirm your previous summon group. Check with the driver before booking again.")
        end
    end
    if (s.player and not guid("player")) or (s.world~="" and Z.char.world==1 and Z.World()=="") then
        return waitForLogin()
    end
    local now=GetServerTime()
    local r=decode(s,now)
    if not r then return end
    -- A recorded landing may outlast the group. Give the roster its normal
    -- retry window first. Without a matching party only allow manual review,
    -- never a recovered trade button or a second payment prompt.
    local unit=s.mode=="ride" and Z.GroupUnit(r.key)
    local driver=unit and guid(unit)
    if s.driver and driver and s.driver~=driver then return end
    local caster=s.mode=="ride" and s.summoner and person(s.summoner) and Z.GroupUnit(Z.Key(s.summoner))
    local finished=s.mode=="ride" and s.landed==true and r.state=="arrived" and attempt>=5
        and (not unit or s.summoner and not caster)
    if s.mode=="rating" then
        local entry=Z.db.pass.history[1]
        if type(entry)~="table" or entry.stars or entry.at~=s.paidAt or not number(entry.at,now-900,s.saved)
            or entry.dest~=r.d.dest or entry.name~=r.d.name or entry.price~=r.price or s.count~=Z.db.pass.count then return end
        r.receipt=entry
        Z.summary={d=r.d,price=r.price,trip=r,receipt=entry,text="Receipt restored"}
    elseif s.mode=="review" or finished then
        if r.state~="arrived" or r.price<=0 or now-s.changed>=600 then return end
        Z.summary={d=r.d,price=r.price,trip=r,at=GetTime(),reviewOnly=true,
            text="Payment unconfirmed. Check your gold and contact the driver before paying again."}
    elseif s.mode=="ride" then
        if not unit or (s.driver and not driver) then return waitForLogin() end
        if not Z.SamePeer(r.addr,select(2,Z.UnitIdentity(unit))) then return end
        local limit=r.state=="requesting" and 40 or Z.steps[r.state]<=3 and 150 or 600
        if now-s.changed>=limit-5 then return end
        if Z.steps[r.state]<Z.steps.invited then r.state="invited" end
        r.joined,r.joinedAt,r.shouted=true,r.changed,s.shouted==true
        if person(s.caster) then
            r.caster=Z.Key(s.caster)
            r.crew={[r.caster]=s.caster}
        end
        if s.landed==true and r.state=="arrived" then
            r.landed=true
        elseif number(s.acceptedAt,math.max(s.started,now-90),s.saved) and number(s.fromMap,1,99999) then
            r.acceptedSummon,r.summonAt=true,GetTime()-(now-s.acceptedAt)
            r.acceptedAt=r.summonAt
            r.castOrigin={map=s.fromMap}
            if number(s.fromX,0,1000) and number(s.fromY,0,1000) then
                r.castOrigin.x,r.castOrigin.y=s.fromX,s.fromY
            end
        elseif r.state=="portal" or r.state=="summoning" then
            r.state,r.noPrompt="invited",true
        end
        if r.landed or r.acceptedSummon then
            r.summoner=r.key
            if s.summoner then
                if not person(s.summoner) then return end
                if not caster then return waitForLogin() end
                r.summoner,r.summonerName=Z.Key(s.summoner),s.summoner
            end
            local source=caster or unit
            local who=person(s.summonerAddr) or r.summonerName or r.addr
            local identity=guid(source)
            if Z.Key(who)~=r.summoner or not Z.SamePeer(who,select(2,Z.UnitIdentity(source))) then return end
            if s.summonerGUID and not identity then return waitForLogin() end
            if s.summonerGUID and identity~=s.summonerGUID then return end
            r.summonerAddr,r.summonerGUID=who,identity
        end
        Z.StopWatch()
        Z.StopScan()
        Z.ride=r
        Z.RestorePrompt(r)
    else return end
    Z.ui.BuildTracker()
    Z.ui.UpdateTracker()
    Z.Notify("Reconnected to your trip to "..r.d.dest..". Type /zuber ride to review it.")
    return true
end

function Z.RestoreRide()
    if not Z.char or not Z.char.resume then return end
    pending,Z.char.resume=Z.char.resume,nil
    return resume(pending,0)
end
