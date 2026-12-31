-- Exercise the real group route, expiry clocks, revalidation and send API.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,reducedMotion=true}
local stop,other="Blackrock Depths","Upper Blackrock Spire"
local ca,cb,rider,remote="Moss Leaf","Owl Fern","Ash Bee","Bright Sun"
local offline,afk,ghost,replaced
local function name(unit)
    local a,b=UnitName(unit)
    return b and b~="" and a.." "..b or a
end
function UnitClass(unit)
    local token=(unit=="player" and M.class) or name(unit)==remote and "WARLOCK" or "DRUID"
    return token,token
end
function UnitGUID(unit) return name(unit)..(unit==replaced and "-2" or "-1") end
function UnitIsConnected(unit) return unit~=offline end
function UnitIsAFK(unit) return unit==afk end
function UnitIsDeadOrGhost(unit) return unit==ghost end
local function forbidden() error("Unexpected action on a player") end
TargetUnit,CastSpellByName,AcceptSummon,InitiateTrade=forbidden,forbidden,forbidden,forbidden
local Z=M.load()
local P,R=Z.party,Z.Rally
local function setup(group,raid)
    M.group,M.raid=group,raid
    M.event("GROUP_JOINED")
    M.event("GROUP_ROSTER_UPDATE")
end
local function check()
    local b=R.Board(stop)
    local seen={}
    for _,list in ipairs({b.here,b.claimed,b.waiting,b.others}) do
        for _,m in ipairs(list) do
            assert(not seen[m.unit] and m.key==Z.UnitKey(m.unit))
            seen[m.unit]=true
        end
    end
    assert(b.total+#b.others==#b.party.members and b.next==b.waiting[1])
    assert(b.total==#b.here+#b.waiting+#b.claimed)
    for i,m in ipairs(b.waiting) do assert(m.status=="N" and m.position==i and not m.claim) end
    for _,m in ipairs(b.claimed) do assert(m.claim.status=="W" and not m.position and m.left>0) end
    return b
end
local function packet(body,who,dist)
    M.event("CHAT_MSG_ADDON","ZUBER_P",body,dist or (M.raid and "RAID" or "PARTY"),who)
end
local function report(who,state,place,stamp)
    packet("1~"..(stamp or GetServerTime()).."~"..state.."~"..(place or stop),who)
end
local function stamp()
    return GetServerTime()
end
local function wire(s,a,b,key,action)
    return table.concat({"3",s,action or "A",a,b,key},"~")
end
local function last()
    local m=M.sent[#M.sent]
    assert(m.prefix=="ZUBER_P" and m.distribution==(M.raid and "RAID" or "PARTY") and not m.target)
    return m.text
end
M.login()
M.advance(15)
assert(not check().canClaim and not P.Mine() and not R.Claim(stop,Z.Key(rider),stamp()))
setup({ca,cb,rider,remote})
assert(P.Share(stop,"W"))
local caster=P.Mine().stamp
local session,initial=P.session,#M.sent
M.prefixes.ZUBER_P=nil
M.combat=true
M.event("PLAYER_ENTERING_WORLD",false,false)
assert(not M.prefixes.ZUBER_P and #M.sent==initial)
M.combat=false
M.event("PLAYER_REGEN_ENABLED")
assert(M.prefixes.ZUBER_P and #M.sent==initial and P.session==session and P.Mine().stamp==caster)
M.prefixes.ZUBER_P=nil
M.event("PLAYER_ENTERING_WORLD",false,false)
assert(M.prefixes.ZUBER_P and #M.sent==initial and P.session==session)
report(ca,"C")
report(cb,"C",other)
report(rider,"N")
report(remote,"W")
local key,first=Z.Key(rider),stamp()
assert(check().mine.stamp==caster and not check().ready)
assert(not R.Claim(stop,key,first))
M.advance(1)
report(cb,"C")
assert(check().canClaim)
local before=#M.sent
for _,unit in ipairs({"party1","party2","party3","player"}) do
    offline=unit
    assert(not R.Claim(stop,key,first))
    offline,afk=nil,unit
    assert(not R.Claim(stop,key,first))
    afk,ghost=nil,unit
    assert(not R.Claim(stop,key,first))
    ghost=nil
end
M.combat=true
assert(not R.Claim(stop,key,first))
M.combat=false
Z.drive.active=true
assert(not R.Claim(stop,key,first))
Z.drive.active=false
Z.ride={}
assert(not R.Claim(stop,key,first))
Z.ride=nil
assert(not R.Claim(other,key,first) and not R.Claim(stop,key,first-1) and not R.Claim(stop,Z.Key(cb),first))
assert(before==#M.sent)
M.sendResult=3
assert(not R.Claim(stop,key,first) and not check().assigned)
M.sendResult=nil
assert(R.Claim(stop,key,first))
local original=wire(stamp(),caster,first,key)
assert(last()==original and check().assigned.left==45 and check().canRelease)
assert(not R.Claim(stop,key,first) and not R.Release(stop,key,first+1))
assert(not R.Board(other).assigned and check().assigned.key==key)
local rev=P.revision
afk="party1"
M.event("PLAYER_FLAGS_CHANGED",afk)
assert(P.revision>rev and check().assigned and not check().ready)
afk=nil
M.combat=true
assert(not check().canRelease and not R.Release(stop,key,first))
M.combat=false
M.sendResult=3
assert(not R.Release(stop,key,first) and check().assigned)
M.sendResult=nil
assert(R.Release(stop,key,first) and last()==wire(stamp(),caster,first,key,"X"))
assert(not R.Claim(stop,key,first),"two local claims in one second")
M.advance(1)
assert(R.Claim(stop,key,first))
local sent=#M.sent
M.advance(10)
-- Check-in refresh keeps the original request's position, but changes
-- its identity so a click based on the old check-in is refused.
report(rider,"N")
local fresh=stamp()
assert(not check().assigned and check().next.since==first and #M.sent==sent)
assert(not R.Claim(stop,key,first) and R.Claim(stop,key,fresh))
assert(P.Share(stop,"W") and not check().assigned)
assert(P.Mine().stamp==fresh and not check().canClaim)
assert(R.Claim(stop,key,fresh)==nil)
M.advance(1)
assert(R.Claim(stop,key,fresh))
replaced="party3"
M.event("GROUP_ROSTER_UPDATE")
assert(not check().assigned and not check().next and not R.Release(stop,key,fresh))
replaced=nil
M.event("GROUP_ROSTER_UPDATE")
report(rider,"N")
Z.char.blocks[key]=true
assert(not check().next)
report(rider,"N")
Z.char.blocks[key]=nil
assert(not check().next)
M.instance="arena"
assert(not check().party.mode and not P.Mine() and P.session>session)
M.instance=nil

-- Inbound holds cannot create roles or arrive through another channel.
setup({ca,cb,rider,remote})
local s=stamp()
report(ca,"C")
report(cb,"C")
report(rider,"N")
report(remote,"W")
local claim=wire(s,s,s,key)
before=#M.sent
for _,who in ipairs({ca,rider,"Unlisted Player",remote.."-CAMWOW999",M.player}) do packet(claim,who) end
for _,d in ipairs({"CHANNEL","WHISPER","RAID","INSTANCE_CHAT","GUILD"}) do packet(claim,remote,d) end
for _,msg in ipairs({claim.."~",claim.."|",claim.."\n",wire(s,s,s,key,"Q"),wire(s-45,s,s,key),
    wire(s+4,s,s,key),wire(s,s-1,s,key),wire(s,s,s-1,key),wire(s,s,s,Z.Key(remote)),
    wire(s,s,s,"nobody here"),wire(s,s,s,Z.Key(ca)),wire(s,s,s,string.rep("a",170)),0,{}}) do packet(msg,remote) end
M.secret=claim
packet(claim,remote)
M.secret=nil
Z.char.blocks[Z.Key(remote)]=true
packet(claim,remote)
Z.char.blocks[Z.Key(remote)]=nil
assert(#check().claimed==0 and #M.sent==before)
packet(claim,"Bright-Sun")
assert(check().claimed[1].claim.name==remote)
M.advance(4)
for _=1,30 do packet(claim,remote) end
packet(wire(s,s,s-1,key,"X"),remote)
packet(wire(s,s,s,key,"X"),ca)
assert(check().claimed[1].left==41)
M.advance(41)
packet(claim,remote)
assert(check().next.key==key and #M.sent==before)
local newer=wire(stamp(),s,s,key)
packet(wire(stamp(),s,s,key,"X"),remote)
packet(newer,remote)
assert(check().next.key==key,"reordered release failed")
M.advance(1)
packet(wire(stamp(),s,s,key),remote)
assert(#check().claimed==1)
report(remote,"X","")
assert(check().next.key==key)
M.advance(1)
report(remote,"W")
report(cb,"D")
local early=wire(stamp(),stamp(),s,key)
packet(early,remote)
assert(#check().claimed==0)
M.advance(4)
report(cb,"C")
packet(early,remote)
assert(#check().claimed==0,"old incomplete pairing became active too late")

-- Large raid, order independent of raid slots. Renewing an earlier
-- check-in must not push it behind a more recent arrival.
local raid={ca,cb,remote}
for i=4,39 do raid[i]="Raid "..string.char(65+math.floor(i/26),65+i%26) end
setup(raid,true)
assert(P.Share(stop,"W"))
report(ca,"C")
report(cb,"C")
report(remote,"W")
for i=4,39 do report(raid[i],"N",stop,stamp()-(i==39 and 178 or i)) end
local b=check()
assert(b.total==40 and #b.waiting==36 and b.next.name==raid[39] and b.waiting[36].name==raid[4])
local oldKey,oldStamp=b.next.key,b.next.stamp
assert(R.Claim(stop,oldKey,oldStamp) and check().assigned.left==2)
assert(last()==wire(stamp(),P.Mine().stamp,oldStamp,oldKey))
M.advance(2)
assert(not check().assigned and check().next.name==raid[38])
local previous=check().next.stamp
report(raid[38],"N")
assert(check().next.name==raid[38] and check().next.since==previous)
report(raid[39],"N")
assert(check().waiting[36].name==raid[39])
local start,frames=os.clock(),#M.frames
before=#M.sent
for _=1,100 do
    assert(R.Board(stop).canClaim)
    assert(R.Board(other).total==0)
end
local timing=(os.clock()-start)*5
assert(#M.frames==frames and #M.sent==before)
M.event("GROUP_LEFT")
assert(not P.Mine() and not check().next)
M.advance(185)
assert(#M.sent==before and #M.invites==0 and #M.chat==0 and not Z.ride and #Z.drive.queue==0)
print(string.format("Rally 2.7 passed: exact check-ins, replay, reordering, failed sends, 40-player board %.2f ms.",timing))
