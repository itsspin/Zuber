local M=dofile("tests/Client.lua")
local Z=M.load()
local D=Z.drive
local originalName,reads=UnitName,0
local nearby,offline
function UnitName(unit)
    reads=reads+1
    if unit=="player" or unit=="raid1" then return "Nova","Star" end
    return originalName(unit)
end
function UnitIsConnected(unit) return unit~=offline end
function CheckInteractDistance(unit,range)
    assert(not M.combat)
    return range==4 or (range==2 and unit==nearby)
end
local stock=10
C_Item={GetItemCount=function(id) assert(id==6265) return stock end}
local function whisper(name,body)
    M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",name)
end
local function request(suffix)
    whisper("Rider "..suffix,Z.Encode("R","omega"..suffix,D.dest,D.price,1,2,Z.VERSION,nil,nil,nil,"Z1","Q1"))
end
local function spell(event,id)
    M.event("UNIT_SPELLCAST_"..event,"player",id,698)
end
local function begin(row,id)
    M.event("UNIT_SPELLCAST_SENT","player",row.name,id,698)
    spell("START",id)
end
M.login()
M.advance(15)
M.raid,M.group=true,{"Oak Leaf"}
assert(Z.CrewSize()==2,"raid leader must not count as a helper when names are split")
M.group[2]="Sky Blue"
Z.char.autoInvite=true
assert(Z.StartDrive("Stormwind",10000))
whisper("Wrong Price",Z.Encode("R","abcDef",D.dest,"1e4"))
whisper("Bad Ticket",Z.Encode("R","abc123",D.dest,D.price))
assert(#D.queue==0)
for i=1,9 do request(string.char(64+i)) end
assert(#D.queue==8)
local a,b,c,d,e,f,g,h=unpack(D.queue)
Z.char.blocks[a.key]=true
M.advance(1)
assert(#M.invites==1 and M.invites[1]==b.name and a.state=="pending")
Z.char.autoInvite=false
Z.char.blocks[a.key]=nil
for i=3,31 do M.group[i]="Helper "..string.char(65+i%26)..string.char(65+math.floor(i/26)) end
for i,row in ipairs(D.queue) do
    M.group[31+i]=row.name
    row.state="portal"
end
reads=0
M.event("GROUP_ROSTER_UPDATE")
assert(GetNumGroupMembers()==40 and D.seats==0 and a.unit=="raid33" and h.unit=="raid40")
assert(reads<80,"roster refresh scanned the whole raid twice")
local jobs={}
local frames,packets=#M.frames,#M.sent
reads=0
for i=1,100 do
    Z.DriverTick()
    Z.Dispatch(jobs)
end
local stableReads=reads
assert(stableReads<=1600,"idle portal ticks should only check bound riders, crew and target")
assert(#jobs==8 and #M.frames==frames and #M.sent==packets and #M.invites==1)
-- A token changes owners before the next roster event. Never announce
-- the old rider as landed or count a disconnected player as present.
M.group[32],M.group[33]=M.group[33],M.group[32]
local countMembers=GetNumGroupMembers
GetNumGroupMembers=function() return nil end
nearby="raid33"
Z.DriverTick()
assert(a.state=="portal" and b.state=="portal" and not a.unit and not b.unit)
GetNumGroupMembers=countMembers
nearby,offline="raid33","raid33"
reads=0
Z.DriverTick()
assert(a.unit=="raid34" and b.unit=="raid33" and b.unavailable and reads<60)
assert(a.state=="portal" and b.state=="portal")
offline=nil
Z.DriverTick()
assert(b.state=="arrived" and a.state=="portal")
Z.Dispatch(jobs)
assert(jobs[2].action=="trade")
nearby=nil
assert(Z.DriverPaid(b.key,b.price))
assert(not Z.DriverAction(b,"done"))
Z.Dispatch(jobs)
assert(#jobs==7 and not jobs[8])
for _,row in ipairs(D.queue) do row.state,row.since="invited",GetTime()-130 end
reads=0
Z.DriverTick()
assert(#D.queue==7 and reads<=15,"long joined waits should use the bound units")
for _,row in ipairs(D.queue) do row.ritualUpdates=false end
M.advance(8)
-- Duplicate start, success and interrupt events must never take a later
-- rider's cast or reattach to a changed target.
M.target=h.name
begin(a,"a")
spell("SUCCEEDED","a")
M.advance(2)
assert(a.state=="portal")
begin(c,"c")
spell("START","a")
assert(c.state=="summoning" and h.state=="invited")
spell("INTERRUPTED","c")
spell("SUCCEEDED","a")
spell("SUCCEEDED","unknown")
M.advance(2)
assert(c.retry and h.state=="invited")
M.event("UNIT_SPELLCAST_SENT","player",d.name,"d",698)
spell("FAILED","d")
spell("CHANNEL_START","d")
assert(d.state=="invited" and h.state=="invited")
begin(e,"e")
assert(Z.DriverAction(e,"portal"))
spell("INTERRUPTED","e")
Z.Dispatch(jobs)
assert(e.state=="portal" and jobs[4].title=="Portal open")
begin(f,"f")
M.advance(46)
assert(f.checkCast and f.state=="summoning" and select(2,Z.Dispatch())=="Check ritual")
spell("SUCCEEDED","f")
M.advance(2)
assert(f.state=="summoning")
assert(Z.DriverAction(f,"portal"))
-- Three failed chat sends spanning a retry produce one current message.
local whisperFn=Z.Whisper
Z.Whisper=function() return false end
begin(g,"g1")
spell("INTERRUPTED","g1")
begin(g,"g2")
local sent=0
Z.Whisper=function(addr,body)
    assert(addr==g.addr and body==Z.Encode("S",g.id,"summoning"))
    sent=sent+1
    return true
end
Z.DriverTick()
assert(sent==1)
Z.DriverTick()
Z.DriverTick()
assert(sent==1,"superseded statuses must never replay")
Z.Whisper=whisperFn
spell("INTERRUPTED","g2")
-- A missing channel stop on a previous cast must not swallow the
-- following rider's confirmed channel with no cast-start event.
begin(c,"c2")
M.event("UNIT_SPELLCAST_SENT","player",d.name,"d2",698)
spell("CHANNEL_START","d2")
assert(c.checkCast and c.state=="summoning" and d.state=="summoning")
spell("INTERRUPTED","c2")
spell("INTERRUPTED","d2")
assert(c.checkCast and d.retry)
-- When the invite window expires, unrelated rows keep their place.
h.since=GetTime()-601
Z.DriverTick()
assert(not h.live and #D.queue==6 and D.queue[6]==g)
-- Changing the raid to a party or leaving entirely must drop stale unit
-- references even if no GROUP_ROSTER_UPDATE arrives.
M.raid,M.group=false,{}
M.event("GROUP_LEFT")
for _,row in ipairs(D.queue) do assert(not row.unit and not row.joined) end
assert(D.short and D.crew==1)
Z.StopDrive()
Z.Dispatch(jobs)
assert(#jobs==0)
print("Passed full raid with eight riders, stale events, missing cast stop and expiry. UnitName reads per tick including dispatch: "..stableReads/100)
