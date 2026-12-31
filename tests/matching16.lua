local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)

local checks=0
local function check(ok,why)
    assert(ok,why)
    checks=checks+1
end
local function ad(name,opts)
    local o=opts or {}
    local f={o.dest or "Undercity","1458","523","609",tostring(o.price or 10000),"",o.state or "open",
        tostring(o.team or 3),tostring(o.seats or 2),"A","","",tostring(o.queue or 0)}
    f[29],f[34],f[40]=o.world or "F",o.marked and "1" or "",o.score
    local key=Z.Key(name)
    assert(Z.Advert("D",f,name,key,660))
    return Z.rows[key]
end
local function whisper(r,k,...)
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode(k,r.id,...),"WHISPER",r.addr)
end
local function remove(name)
    Z.Advert("X",{},name,Z.Key(name))
end
local function result(d,event,time,id)
    local r={key=d.key,id=id,at=GetTime()-time}
    Z.ObserveRide(r,"request")
    Z.ObserveRide(r,"response")
    r.landed=event=="arrived"
    Z.ObserveRide(r,event)
    Z.ObserveRide(r,event)
    return r
end

-- Eligibility before ranking. The board can still list candidates that
-- require manual review. Looking up a recommendation must never contact one.
local sent=#M.sent
check(not Z.Match() and not Z.Match(""),"destination required")
ad("Always Busy",{state="busy"})
ad("Driver Away",{state="paused"})
ad("Zero Seats",{seats=0})
ad("Other World",{world="G"})
ad("Distant Driver",{world="B",marked=true})
ad("Different Place",{dest="Undercity East"})
ad("Very Old").seen=GetTime()-120
local waiting=ad("No Response")
waiting.checkAt=GetTime()-9
waiting.seen=waiting.checkAt
check(not Z.Match("UC"),"no busy, paused, full, filtered, partial, stale or unanswered ads")
local exact=Z.Match("Undercity East")
check(exact and exact.name=="Different Place","exact custom place works")
local unknown=ad("Unmarked Place",{world=""})
local candidate,note=Z.Match("UC")
check(candidate==unknown and note:find("Realm unknown"),"unknown realm stays clearly marked")
unknown.directAt=GetTime()
candidate,note=Z.Match("UC")
check(candidate==unknown and note:find("Direct reply"),"matching direct offer accepted even without realm metadata")
remove("Unmarked Place")
ad("Poor Shared",{score="Z1:299:3"})
local poor=ad("Poor Local",{score="Z1:500:163"})
Z.RememberDriver(poor,1)
local row,why=Z.Match("Undercity")
check(not row and why:find("rating"),"both risk sources veto automatic recommendations")
local pine=ad("Pine Brook")
local oak=ad("Oak Brook")
check(Z.Match("uc")==oak and Z.Match("Undercity")==oak,"canonical place and stable tiebreak")
check(not Z.Match("uc",nil,true),"empty saved filter never widens")
Z.char.stars[pine.key]=true
check(Z.Match("UC",nil,true)==pine,"saved filter honored")
check(Z.Match("UC","Oak Brook")==pine and not Z.Match("UC",{[oak.key]=true,[pine.key]=true}),"single and chain exclusion")
pine.directAt=GetTime()
row,why=Z.Match("UC")
check(row==pine and why:find("Direct"),"a recent direct reply beats an equal channel ad")
pine.price=20000
check(Z.Match("UC")==oak and pine.price==20000,"a costly direct reply cannot dominate fare")
pine.price,pine.directAt=10000,nil
oak.queue=1
check(Z.Match("UC")==pine,"shorter line")
oak.queue,oak.team=0,1
check(Z.Match("UC")==pine,"complete crew")
oak.team=3
pine.reported,pine.samples=5,10000
check(Z.Match("UC")==oak,"self-reported reputation cannot buy preference")
Z.RememberDriver(pine,5)
check(Z.Match("UC")==pine,"own review matters")
Z.char.people.driver[pine.key]=nil
check(not Z.Reliability(pine.key) and #M.sent==sent and not Z.ride and #M.chat==0,"matching is passive")

-- All outcome classes are observable, but outages, voluntary cancellation
-- and roster loss are neutral in the ranking.
for i,event in ipairs({"cancelled","lost","offline","timeout"}) do
    result(oak,event,15,"stop"..i)
end
local label,s=Z.Reliability(oak.key)
check(#label<=40 and s.cancelled==1 and s.lost==1 and s.offline==1 and s.timeout==1,"distinct outcomes, no duplicate counting")
check(s.arrived==0 and s.replies==0 and Z.Match("UC")==oak,"no credit or penalty for ambiguous outcomes")
result(pine,"arrived",8,"PineOK")
check(Z.Match("UC")==pine,"a previous real arrival helps")
result(oak,"arrived",12,"OakOK")
check(Z.Match("UC")==pine,"response time matters between similar drivers")
result(pine,"declined",5,"PineNo")
label,s=Z.Reliability(pine.key)
check(s.declined==1 and s.replies==1 and s.totalReply==8 and s.arrived==1,"reply average only on arrived rides")
local r={key=pine.key,id="Reload",at=GetTime()-100,restored=true,landed=true}
Z.ObserveRide(r,"request")
Z.ObserveRide(r,"arrived")
check(select(2,Z.Reliability(pine.key)).arrived==1,"unmatched restored ride cannot grant credit")
r.restored=nil
Z.ObserveRide(r,"request")
Z.Init()
r.restored=true
Z.ObserveRide(r,"response")
Z.ObserveRide(r,"arrived")
label,s=Z.Reliability(pine.key)
check(s.arrived==2 and s.replies==1 and s.totalReply==8,"restore retains a single request without timing the disconnect")

-- Exercise the actual booking, feedback and completion hooks.
local lark=ad("Lark Rose")
check(Z.Request(lark),"request sent")
M.advance(3)
r=Z.ride
whisper(r,"A",r.price,3)
M.advance(3)
whisper(r,"S","arrived")
Z.ObserveRide(r,"arrived")
check(not Z.Reliability(lark.key),"reported arrival is not proof")
check(Z.Complete(r,true),"rider confirmed completion")
label,s=Z.Reliability(lark.key)
check(s.arrived==1 and s.totalReply==3 and s.replies==1 and #label<=40,"only first valid response and local completion credited")
M.advance(3)
check(Z.Request(lark),"repeat request")
whisper(Z.ride,"N","busy")
label,s=Z.Reliability(lark.key)
check(not Z.ride and s.declined==1 and s.arrived==1,"real decline recorded")
check(Z.Match("UC",Z.MatchExclusions("Undercity"))~=lark,"recent failure excluded from fallback")
M.advance(3)
check(Z.Request(lark),"explicit manual retry")
Z.Cancel()
check(select(2,Z.Reliability(lark.key)).cancelled==1,"voluntary cancellation recorded")
remove(lark.name)
remove(oak.name)
remove(pine.name)
check(not Z.Match("UC"),"history cannot create a listing")

-- A rolling window bounds storage. Bad saved values never grant credit.
Z.char.rideOutcomes={true,{outcome="invalid",key=oak.key}}
check(not Z.Reliability(oak.key),"corrupt entries ignored")
for i=1,130 do result(pine,"arrived",3,tostring(i)) end
label,s=Z.Reliability(pine.key)
check(#Z.char.rideOutcomes==128 and s.arrived==128 and s.replies==128 and #label<=40,"bounded rolling history")

-- Exercise the single-pass algorithm on a full board, without allocations
-- per driver or a timing threshold that depends on the host computer.
local n=0
for _ in pairs(Z.rows) do n=n+1 end
for i=1,512-n do ad("Mock "..i,{price=6000+i,queue=i%4}) end
local expected=Z.Match("UC")
local start=os.clock()
for i=1,80 do assert(Z.Match("UC")==expected) end
print(("Passed %d Instant Match and personal history checks under %s, 512 offers in %.2f ms per match (80 runs).")
    :format(checks,_VERSION,(os.clock()-start)*1000/80))
