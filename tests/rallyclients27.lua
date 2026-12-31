-- Run seven copies of the full addon. Each gets its own WoW globals, clock,
-- roster order and SavedVariables. Only real outgoing RAID packets cross over.
local stop,other="Blackrock Depths","Upper Blackrock Spire"
local clients,byName={},{}
local function client(name,class)
    local env=setmetatable({ZuberDB={setupDone=true}},{__index=_G})
    env._G=env
    function env.loadfile(path)
        return setfenv(assert(loadfile(path)),env)
    end
    local m=env.loadfile("tests/Client.lua")()
    m.player,m.class,m.cursor=name,class,0
    m.guid=string.format("Player-6794-%08X",#clients+1)
    clients[#clients+1],byName[name]=m,m
    local function member(unit)
        local first,last=env.UnitName(unit)
        return first and byName[last and last~="" and first.." "..last or first]
    end
    function env.UnitGUID(unit)
        local u=member(unit)
        return u and u.guid
    end
    function env.UnitClass(unit)
        local u=member(unit)
        if u then return u.class,u.class end
    end
    function env.UnitIsGroupLeader(unit)
        local u=member(unit)
        return u and u.leader==true
    end
    local function acted() m.acted=true end
    env.TargetUnit,env.CastSpellByName,env.AcceptSummon=acted,acted,acted
    m.load()
    m.login()
    m.advance(15)
    return m
end
local amber,orion=client("Amber Dawn","WARLOCK"),client("Orion Ember","WARLOCK")
local lead,helper=client("Hazel Mist","MAGE"),client("Fern Ash","PRIEST")
local river,ash=client("River Bell","DRUID"),client("Ash Vale","HUNTER")
local late=client("June Moss","ROGUE")
lead.leader=true
local function roster()
    for _,m in ipairs(clients) do
        local was=m.raid
        m.group,m.raid={},m.present
        if m.raid then
            for _,peer in ipairs(clients) do
                if peer~=m and peer.present then table.insert(m.group,peer.player) end
            end
        end
        if was~=m.raid then m.event(m.raid and "GROUP_JOINED" or "GROUP_LEFT") end
        m.event("GROUP_ROSTER_UPDATE")
    end
end
local function advance(seconds)
    for _,m in ipairs(clients) do m.advance(seconds) end
end
local function flush()
    local batch={}
    for _,m in ipairs(clients) do
        local z=m.addon
        assert(#m.invites==0 and #m.chat==0 and not m.acted and not z.ride and not z.drive.active)
        assert(#z.drive.queue==0 and z.db.pass.count==0)
        for i=m.cursor+1,#m.sent do
            local msg=m.sent[i]
            assert(m.present and msg.prefix=="ZUBER_P" and msg.distribution=="RAID" and not msg.target)
            batch[#batch+1]={from=m.player,body=msg.text}
        end
        m.cursor=#m.sent
    end
    return batch
end
local function deliver(batch,skip)
    for _,packet in ipairs(batch) do
        for _,m in ipairs(clients) do
            if m.present and m~=skip then
                m.event("CHAT_MSG_ADDON","ZUBER_P",packet.body,"RAID",packet.from)
            end
        end
    end
end
local function board(m) return m.addon.Rally.Board(stop) end
local function open(m,input)
    local w=m.addon.ui
    w.OpenRally(input)
    assert(w.view=="rally" and w.rallyPlace==stop and w.rally:IsVisible())
    return w.rally
end
local function click(button,action)
    assert(button:IsVisible() and button:IsEnabled() and button.action==action,action)
    button:GetScript("OnMouseDown")(button,"LeftButton")
    button:Click()
end
local function claim(m)
    local rider=assert(board(m).next)
    return m.addon.Rally.Claim(stop,rider.key,rider.stamp)
end
local function checkCounts(waiting,claimed,here)
    for _,m in ipairs(clients) do
        if m.present then
            local b=board(m)
            assert(#b.waiting==waiting and #b.claimed==claimed and #b.here==here,m.player)
            assert(#b.others+waiting+claimed+here==#m.group+1)
        end
    end
end

for _,m in ipairs(clients) do m.present=m~=late end
roster()
local leader=open(lead,"brd")
local rider=open(river,"brd")
assert(#flush()==0)
click(leader.pin,"pin")
assert(amber.addon.party.Share(stop,"W"))
assert(orion.addon.party.Share(stop,"W"))
click(leader.second,"C")
assert(helper.addon.party.Share(other,"C"))
click(rider.primary,"N")
assert(rider.tab=="waiting" and rider.rows[1].name:GetText()=="You")
local opening=flush()
local legacy=0
for _,p in ipairs(opening) do if p.body:match("^1~") then legacy=legacy+1 end end
assert(legacy==5,"existing clients still need normal party check-ins")
deliver(opening)
assert(not board(amber).ready and not claim(amber),"same mountain, different door")
assert(not late.addon.Beacon.Get())
advance(2)
assert(ash.addon.party.Share(stop,"N"))
deliver(flush())
assert(helper.addon.party.Share(stop,"C"))
local delayed=flush()
deliver(delayed,river)
assert(not board(river).ready and board(amber).ready)
assert(board(river).mine.position==1 and board(ash).mine.position==2)

-- Both Warlocks act before seeing one another's reservation. Each sees
-- their own click first, while helpers and riders receive the normal order.
local caster=open(amber)
assert(caster.title:GetText()==river.player)
assert(claim(orion))
click(caster.primary,"claim")
assert(caster.tab=="claimed" and caster.rows[1].name:GetText()==river.player)
local race=flush()
assert(#race==2)
deliver(race)
-- One rider sees the second clicker a second late. They should see no
-- assignment until the matching crew is known, then converge without sync.
assert(not board(river).mine.claim)
advance(1)
deliver(delayed)
local winner=assert(board(river).mine.claim,"delayed clicker dropped the matching reservation")
assert(winner.name==amber.player)
deliver({race[2],race[1]})
checkCounts(1,1,4)
assert(board(amber).assigned.name==river.player and not board(orion).assigned)
click(caster.second,"release")
assert(caster.tab=="waiting")
deliver(flush())
deliver(race)
checkCounts(2,0,4)

advance(2)
assert(claim(amber))
deliver(flush())
assert(claim(orion))
local second=flush()
deliver(second)
checkCounts(0,2,4)
local original=board(ash).mine.left
local pinned=lead.addon.Beacon.Get().stamp

-- A new client missed both races. Deliver the casters' replies ahead of
-- the clickers and riders. Sync cannot refresh a claim or destination.
late.present=true
roster()
assert(not late.addon.Beacon.Get() and #board(late).claimed==0 and #flush()==0)
local newcomer=open(late,"brd")
click(newcomer.sync,"sync")
deliver(flush())
advance(4)
-- The board can be drawn between two replies. Partial data isn't final.
for _,packet in ipairs(flush()) do
    deliver({packet})
    late.addon.ui.Draw()
end
checkCounts(0,2,4)
assert(late.addon.Beacon.Get().place==stop and late.addon.Beacon.Get().stamp==pinned)
assert(not board(late).party.mine)
for _,r in ipairs(board(late).claimed) do
    assert(r.left==original-4)
    assert(r.claim.name==(r.name==river.player and amber.player or orion.player))
end

-- Arrival and withdrawal are separate, deliberate rider actions. Old
-- packets cannot re-open closed requests, even after a fresh check-in.
assert(rider.title:GetText()==amber.player)
click(rider.primary,"D")
assert(rider.tab=="here" and rider.rows[1].name:GetText()=="You")
assert(ash.addon.party.Share(stop,"X"))
deliver(flush())
deliver(second)
checkCounts(0,0,5)
advance(2)
assert(ash.addon.party.Share(stop,"N"))
deliver(flush())
deliver(second)
checkCounts(1,0,5)
assert(claim(orion))
local interrupted=flush()
deliver(interrupted)
checkCounts(0,1,5)
orion.present=false
roster()
deliver(interrupted)
checkCounts(1,0,4)
assert(not board(orion).party.mode)
assert(claim(amber))
deliver(flush())
checkCounts(0,1,4)
advance(46)
checkCounts(1,0,4)
assert(#flush()==0,"expiry must not send a new request")
assert(lead.addon.Beacon.Set(other))
local changed=flush()
deliver(changed)
assert(late.addon.SuggestedStop()==other and board(ash).mine.status=="N")
advance(4)
assert(lead.addon.Beacon.Set(nil))
deliver(flush())
deliver(changed)
assert(not late.addon.Beacon.Get() and late.addon.SuggestedStop()==stop)
advance(180)
checkCounts(0,0,0)
assert(not late.addon.SuggestedStop())
assert(#flush()==0)
print("Rally 2.7 passed: seven clients, UI check-ins, simultaneous claims, lag, sync, arrival, withdrawal, raid exit and expiry")
