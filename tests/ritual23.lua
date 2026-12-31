-- The line is advisory, private, and independent of fare / ride progression.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local name="Winter Dawn-Realm1"
local function tell(body,who,prefix,dist)
    M.event("CHAT_MSG_ADDON",prefix or "ZUBER",body,dist or "WHISPER",who or name,nil,nil,1,"WuberRideA")
end
local f={"Undercity",1458,511,610,8000,"","open",3,4,"A","2.3.0"}
f[29],f[32],f[40]="F","F7001","Z1"
tell(Z.Encode("D",unpack(f,1,40)))
local d=assert(Z.rows[Z.Key(name)])
assert(Z.Request(d))
local r=Z.ride
local kind,request=Z.Decode(r.body)
assert(kind=="R" and request[11]=="Q1" and request[10]=="Z1")
local good=Z.Encode("J",r.id,1,2,2,"ready",22,32)
tell(good)
assert(not r.line,"status before invite")
tell(Z.Encode("S",r.id,"invited"))
M.group={"Winter Dawn"}
M.event("GROUP_ROSTER_UPDATE")
W.Show("trip")
assert(r.joined and not W.trip.line:IsVisible())
local changed=r.changed
tell(good,"Other Driver")
tell(good,"Winter Dawn-Realm2")
tell(good,nil,"WUBER")
tell(good,nil,nil,"CHANNEL")
tell(Z.Encode("J",r.id,1,0,2,"crew",nil,nil))
tell(Z.Encode("J",r.id,1,40,2,"ready",nil,nil))
tell(Z.Encode("J",r.id,1,1,9,"ready",nil,nil))
tell(Z.Encode("J","Another",1,0,2,"ready",nil,nil))
tell(Z.Encode("J",r.id,1,2,2,"ready",11,3))
tell(good.."~extra")
assert(not r.line and not r.lineSeq,"bad recipient or data accepted")
tell(good)
W.Draw()
assert(r.line and r.line.ahead==2 and W.trip.line:IsVisible())
assert(W.trip.line.note:GetText():find("22s to 32s") and not W.trip.detail:IsVisible())
W.window:Hide()
tell(Z.Encode("J",r.id,2,0,1,"crew",nil,nil))
M.advance(1.2)
assert(W.tracker.note:GetText():find("1/2 helpers",1,true))
tell(good)
assert(r.line.reason=="crew" and r.changed==changed and r.price==8000)
M.advance(24.1)
assert(not r.line and not W.tracker.note:GetText():find("helpers"))
tell(good)
assert(not r.line,"out-of-order packet resurrected a stale line")
tell(Z.Encode("J",r.id,3,0,2,"stock",nil,nil))
W.Show("trip")
assert(W.trip.info:GetText():find("shard"))
tell(Z.Encode("S",r.id,"summoning"))
W.Draw()
assert(not W.trip.line:IsVisible() and W.trip.detail:IsVisible() and r.state=="summoning")
tell(Z.Encode("J",r.id,4,0,2,"ready",nil,nil))
assert(r.lineSeq==3 and not Z.RitualStatus(r))
-- Simulate mixed clients and an out-of-order cast. The queue is bounded and
-- only joined, opted-in riders receive private snapshots.
local D=Z.drive
D.active,D.crew,D.shift=true,3,{}
local function rider(id,state,joined,compatible)
    local row={id=id,addr=id.." Leaf",state=state,joined=joined,ritualUpdates=compatible,shift=D.shift}
    table.insert(D.queue,row)
    return row
end
rider("Portal","portal",true,true)
rider("Missing","invited",false,true)
rider("Earlier","invited",true,false)
local a=rider("First","invited",true,true)
rider("Casting","summoning",true,true)
local b=rider("Second","invited",true,true)
local sent={}
Z.Feedback=function(addr,body)
    local k,msg=Z.Decode(body)
    assert(k=="J" and (addr==a.addr or addr==b.addr))
    sent[#sent+1]=msg
    return true
end
local now=GetTime()
Z.RitualTick(now)
assert(#sent==2 and a.lineAhead==2 and b.lineAhead==3)
Z.RitualTick(now+1)
Z.RitualTick(now+7)
assert(#sent==2,"unchanged line spam")
Z.RitualTick(now+14)
assert(#sent==4)
D.crew=2
Z.RitualTick(now+15)
assert(#sent==4)
Z.RitualTick(now+16)
assert(#sent==6 and sent[6][5]=="crew" and sent[6][6]=="")
Z.CanSendExtra=function() return false end
Z.RitualTick(now+100)
assert(#sent==6,"status sends must yield to ride traffic")
-- Only an uninterrupted run of three recent intervals can support a range.
Z.CanSendExtra=function() return true end
local t=now+120
GetTime=function() return t end
D.crew=3
local function complete()
    Z.RecordRitual({joinedForLine=now,shift=D.shift})
    a.lineRefresh,b.lineRefresh=0,0
    Z.RitualTick(t)
    return sent[#sent]
end
assert(complete()[6]=="")
t=t+10
assert(complete()[6]=="")
t=t+12
assert(complete()[6]=="")
t=t+11
local eta=complete()
assert(tonumber(eta[6])==10*tonumber(eta[3]) and tonumber(eta[7])==12*tonumber(eta[3]))
t=t+80
assert(complete()[6]=="","a long gap must invalidate a previous pace")
print("Passed private queue, cast ordering, expiry, identity, spam and traffic priority checks.")
