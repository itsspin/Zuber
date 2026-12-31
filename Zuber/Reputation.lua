local _, Z = ...
local floor = math.floor

local function tableOrNew(value)
    return type(value)=="table" and value or {}
end

-- A receipt is scoped to the role, trip and sender. A private answer can
-- omit the realm suffix carried by the driver's public listing.
local REVIEW_TTL, REVIEW_LIMIT = 900, 24
local function validRef(role,id,addr)
    return (role=="driver" or role=="rider") and type(id)=="string" and #id==6 and id:match("^%a+$")
        and type(addr)=="string" and #addr>=2 and #addr<=80 and not addr:find("[%c|~]")
end

local function recent(at,now)
    return type(at)=="number" and at<=now and now-at<=REVIEW_TTL
end

local function findRef(list,role,id,addr)
    local found
    for i,e in ipairs(list) do
        if e.role==role and e.id==id and Z.SamePeer(e.addr,addr) then
            -- An omitted realm must not pick between two explicit realms.
            if found then return false end
            found=i
        end
    end
    return found
end

local function trim(list,now)
    for i=#list,1,-1 do
        if not recent(list[i].at,now) then table.remove(list,i) end
    end
end

local function loadRefs(saved,now,credited)
    local old,refs=tableOrNew(saved),{}
    for i=1,math.min(REVIEW_LIMIT,#old) do
        local e=old[i]
        if type(e)=="table" and recent(e.at,now) and validRef(e.role,e.id,e.addr)
            and findRef(refs,e.role,e.id,e.addr)==nil
            and (not credited or findRef(credited,e.role,e.id,e.addr)==nil) then
            refs[#refs+1]={role=e.role,id=e.id,addr=e.addr,at=e.at}
        end
    end
    return refs
end

function Z.InitRatings()
    local c = Z.char
    local now=GetServerTime()
    c.creditedReviews=loadRefs(c.creditedReviews,now)
    c.pendingRatings=loadRefs(c.pendingRatings,now,c.creditedReviews)
    c.people = tableOrNew(c.people)
    c.people.driver = tableOrNew(c.people.driver)
    c.people.rider = tableOrNew(c.people.rider)
    c.fares = tableOrNew(c.fares)
    c.blocks = tableOrNew(c.blocks)
    c.earnings = tableOrNew(c.earnings)
    c.earnings.total = tonumber(c.earnings.total) or 0
    c.earnings.tips = tonumber(c.earnings.tips) or 0
    c.earnings.count = tonumber(c.earnings.count) or 0
    c.fareID = tonumber(c.fareID) or 0
end

local function valid(n)
    return type(n)=="number" and n>=1 and n<=5 and n==floor(n)
end

local function average(s)
    if type(s)=="table" and type(s.sum)=="number" and type(s.count)=="number"
      and s.count>0 and s.count%1==0 and s.sum%1==0 and s.sum>=s.count and s.sum<=s.count*5 then
        return s.sum/s.count, s.count
    end
    return nil, 0
end

function Z.Score(role,key)
    local avg,n = average(Z.char.people[role][key])
    return avg,n,role=="rider" and Z.char.blocks[key]~=nil
end

function Z.Received(role)
    return average(Z.char[role.."Ratings"])
end

local function add(book,key,n)
    local v = book[key]
    if not average(v) then v={sum=0,count=0} book[key]=v end
    v.sum,v.count = v.sum+n,v.count+1
    Z.Changed()
end

function Z.RememberDriver(r,n)
    if not valid(n) or r.ratedDriver then return end
    r.ratedDriver=true
    add(Z.char.people.driver,r.key,n)
end

-- Only the sender's own aggregate travels with an offer or a request.
-- Never publish another player's name, an individual review or a block.
function Z.ShareScore(role)
    local avg,n = Z.Received(role)
    if not avg or n>999999 then return "Z1" end
    return "Z1:"..math.min(avg<3 and 299 or 500,floor(avg*100+.5))..":"..n
end

function Z.ScoreText(avg)
    if avg>=2.95 and avg<3 then return string.format("%.2f",math.min(avg,2.99)) end
    return string.format("%.1f",floor(avg*10+.5)/10)
end

function Z.ScoreSource(d)
    local mine,n=Z.Score("driver",d.key)
    if mine then return "You rated "..Z.ScoreText(mine).."/5  ("..n..")" end
    if d.reported then return "Reported "..Z.ScoreText(d.reported).."/5  ("..d.samples..")" end
    return "No rating shared"
end

-- Private evidence only. A driver status, hand-entered payment or a high
-- shared rating can never create a verified trip. Scope by character, realm
-- and server when known, and stay within the existing bounded log.
function Z.VerifyReceipt(r)
    if not r.receipt or r.receipt.manual or not r.landed or r.price>0 and not r.traded then return end
    local last=type(Z.char.rideOutcomes)=="table" and Z.char.rideOutcomes[1]
    if type(last)~="table" or last.id~=r.id or last.key~=r.key or last.outcome~="arrived" then return end
    local d=r.d
    local world=d.world
    if not world or world=="" or not r.addr then return end
    last.proof=r.price==0 and "free" or "trade"
    last.world,last.node,last.addr=world,d.node,r.addr
    r.receipt.verified=last.proof
end

function Z.VerifiedTrips(d)
    local log=Z.char.rideOutcomes
    if type(log)~="table" or not d or not d.addr then return 0 end
    local world=d.world
    if not world or world=="" then return 0 end
    local n=0
    for i=1,math.min(#log,128) do
        local e=log[i]
        if type(e)=="table" and e.key==d.key and e.outcome=="arrived" and e.world==world
            and (e.proof=="trade" or e.proof=="free") and e.node==d.node
            and type(e.addr)=="string" and Z.SamePeer(e.addr,d.addr) then n=n+1 end
    end
    return n
end

function Z.VerifiedFares(row)
    local n,world=0,Z.MarketWorld()
    if not world or world=="" then return 0 end
    for i=1,math.min(40,#Z.char.fares) do
        local e=Z.char.fares[i]
        if type(e)=="table" and e.verified==true and e.key==row.key and e.world==world and e.faction==Z.myFaction
            and type(e.addr)=="string" and Z.SamePeer(e.addr,row.addr) then n=n+1 end
    end
    return n
end

function Z.ReadScore(s)
    if s=="Z1" then return true,nil,0 end
    if type(s)~="string" or #s>13 then return end
    local value,n = s:match("^Z1:(%d%d%d):(%d+)$")
    value,n = tonumber(value),tonumber(n)
    if value and value>=100 and value<=500 and n>=1 and n<=999999 then
        return true,value/100,n
    end
end

-- Self-reported scores are advisory. They cannot clear personal warnings.
function Z.Risk(role,key,avg,count,blocked,peer)
    if count==nil then avg,count,blocked=Z.Score(role,key) end
    local d = peer or (role=="driver" and Z.rows[key])
    return blocked or (avg~=nil and avg<3) or (d and d.reported~=nil and d.reported<3) or false
end

-- Prefer the newest matching driver's ad. Keep a local review separate
-- from any aggregate that the driver chooses to publish.
function Z.ArrivalScore(d)
    local current=Z.rows[d.key]
    if current and current~=d and current.world==d.world and Z.SamePeer(current.addr,d.addr)
        and (not current.node or not d.node or current.node==d.node)
        and current.expires>GetTime() and current.reviews then d=current end
    if d.reported and d.samples then
        return "Shared "..Z.ScoreText(d.reported).."/5 ("..d.samples..")",d.reported
    end
    -- Your own completed trips can provide context when a driver does
    -- not publish a score. Never infer a rating from a count or duration.
    local own,n=Z.Score("driver",d.key)
    if own then return "From you "..Z.ScoreText(own).."/5 ("..n..")",own end
    return "No shared rating"
end

function Z.ReviewInfo(role,d)
    local avg,n,blocked=Z.Score(role,d.key)
    local danger=Z.Risk(role,d.key,avg,n,blocked,d)
    local reported=d.reported and (not avg or (avg>=3 and d.reported<3))
    local score=reported and d.reported or avg
    if not score then return nil,danger end
    local total = reported and d.samples or n
    local label = reported and "Reported" or "Your rating"
    return label.." "..Z.ScoreText(score).." / 5  ("..total..")",danger,score,reported
end

-- A completed trip can receive one review across both networks and reloads.
-- Keep only its short-lived reference, never an individual received score.
local function push(list,ref)
    table.insert(list,1,ref)
    if #list>REVIEW_LIMIT then table.remove(list) end
end

local function receive(ref,n)
    push(Z.char.creditedReviews,ref)
    local role,addr=ref.role,ref.addr
    add(Z.char,role.."Ratings",n)
    if role=="driver" and Z.drive.active then Z.drive.dirty=true end
    local what=role=="driver" and "summon" or "ride"
    Z.Notify(Z.Name(addr).." rated your "..what.." "..n.." out of 5.")
end

local function completed(role,r,stars)
    if r.reviewTracked or not validRef(role,r.id,r.addr) then return end
    r.reviewTracked=true
    local now=GetServerTime()
    local receipt=r.receipt or r.entry
    local at=receipt and receipt.at or now
    if not recent(at,now) then return end
    local c=Z.char
    trim(c.pendingRatings,now)
    trim(c.creditedReviews,now)
    if findRef(c.creditedReviews,role,r.id,r.addr)~=nil then return end
    local i=findRef(c.pendingRatings,role,r.id,r.addr)
    if i~=nil then
        if i and valid(stars) then receive(table.remove(c.pendingRatings,i),stars) end
        return
    end
    local ref={role=role,id=r.id,addr=r.addr,at=at}
    if valid(stars) then receive(ref,stars) else push(c.pendingRatings,ref) end
end

function Z.TrackReceipt(r)
    if r.receipt and r.d.reviews then completed("rider",r,r.review) end
end

function Z.CreditDriver(row)
    if row.completed then completed("driver",row,row.stars) end
end

function Z.LateReview(role,id,addr,stars)
    if not valid(stars) or not validRef(role,id,addr) then return end
    local pending,credited,now=Z.char.pendingRatings,Z.char.creditedReviews,GetServerTime()
    trim(pending,now)
    local i=findRef(pending,role,id,addr)
    if not i then return end
    -- An unsuffixed repeat for an already credited realm must not satisfy
    -- a different realm's pending trip with the same player name and ID.
    trim(credited,now)
    if findRef(credited,role,id,addr)~=nil then return end
    receive(table.remove(pending,i),stars)
    return true
end

function Z.RiderFeedback(f,addr,key)
    local stars=Z.Number(f[2],1,5)
    if not stars or #f~=2 then return end
    -- A review can beat the local trade result or the loading screen of
    -- a free summon. Buffer one score. Only a receipt can credit it.
    local r=Z.ride or (Z.summary and not Z.summary.receipt and Z.summary.trip)
    if r and r.d.reviews and r.key==key and Z.SamePeer(r.addr,addr) and r.id==f[1]
        and (r.state=="arrived" or (r.price==0 and r.acceptedSummon and r.summonAt)
            or (Z.trade and Z.trade.ride==r and Z.trade.matched and not Z.trade.invalid)) then
        r.review=r.review or stars
        return
    end
    Z.LateReview("rider",f[1],addr,stars)
end

-- This is a per-character cashbook. Unconfirmed arrivals are deliberately
-- neutral. Only the driver can decide a rider left without paying.
function Z.RecordFare(row)
    if row.entry or (not row.completed and row.state~="arrived") then return end
    local c=Z.char
    c.fareID=c.fareID+1
    local e={serial=c.fareID, key=row.key, name=row.name, dest=row.dest, price=row.price,
          at=GetServerTime(), addr=row.addr, id=row.id, reviews=row.reviews,
          world=Z.MarketWorld(),faction=Z.myFaction}
    row.entry=e
    table.insert(c.fares,1,e)
    if #c.fares>40 then table.remove(c.fares) end
    Z.ScoutChanged()
    if row.price==0 and row.completed and not row.amount then row.amount=0 end
    if row.amount then Z.SettleFare(row,row.amount) end
    Z.Changed()
end

function Z.SettleFare(row,amount)
    local e=row.entry
    if not e or e.amount or amount<e.price then return end
    e.amount,e.status=amount,"paid"
    if row.traded and e.price>0 then e.verified=true end
    Z.ScoutChanged()
    row.completed=true
    Z.CreditDriver(row)
    local b=Z.char.blocks[e.key]
    if b and b.serial==e.serial then Z.char.blocks[e.key]=nil end
    local stats=Z.char.earnings
    stats.count=stats.count+1
    stats.total=stats.total+amount
    stats.tips=stats.tips+amount-e.price
    Z.ShiftReceipt(row)
    Z.ClickerReceipt(row)
    Z.Changed()
end

local function known(e)
    if not e then return end
    for _,entry in ipairs(Z.char.fares) do if entry==e then return true end end
end

function Z.SendRiderRating(e)
    if not known(e) or e.sent or not e.reviews or not valid(e.stars) then return end
    local age=GetServerTime()-e.at
    if age<0 or age>REVIEW_TTL then return end
    e.sent=Z.Feedback(e.addr,Z.Encode("T",e.id,e.stars)) or nil
    return e.sent
end

function Z.RateRider(e,n)
    if not known(e) or e.stars or not valid(n) then return end
    e.stars=n
    add(Z.char.people.rider,e.key,n)
    Z.SendRiderRating(e)
    return true
end

function Z.ResolveFare(e,action)
    if not e or not e.key then return end
    local blocks=Z.char.blocks
    local b=blocks[e.key]
    if action=="undo" then
        if b and b.serial==e.serial then
            blocks[e.key]=nil
        elseif not known(e) or e.status~="manual" then return end
        e.status=nil
        for _,old in ipairs(Z.char.fares) do if old.serial==e.serial then old.status=nil break end end
    elseif action=="manual" or action=="block" then
        if not known(e) or e.amount or e.status=="manual" then return end
        if Z.trade and Z.trade.key==e.key then return nil,"Wait for the trade result." end
        if action=="manual" then
            e.status="manual"
            if b and b.serial==e.serial then blocks[e.key]=nil end
        elseif not b and e.price>0 then
            e.status="unpaid"
            Z.DropCall(e.key)
            blocks[e.key]={serial=e.serial, key=e.key, name=e.name, price=e.price, dest=e.dest, at=e.at,status="unpaid"}
        else return end
    else return end
    Z.Changed()
    return true
end
