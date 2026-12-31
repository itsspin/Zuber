-- Group status recovery uses the real client events. No chat or server joins.
local M=dofile("tests/Client.lua")
local prefix,stop="ZUBER_P","Blackrock Depths"
local requester="Ember Vale"
local offline,instance
M.class="DRUID"
function UnitClass(unit)
    local token=unit=="party1" and "WARLOCK" or M.class
    return token,token
end
function UnitIsConnected(unit) return unit~=offline end
function IsInInstance() return instance~=nil,instance end
ZuberDB={setupDone=true}
local Z=M.load()
local P,W=Z.party,Z.ui
local function packets()
    local count,last=0
    for _,m in ipairs(M.sent) do
        if m.prefix==prefix then
            assert(not m.target and (m.distribution=="PARTY" or m.distribution=="RAID"))
            count,last=count+1,m
        end
    end
    assert(#M.chat==0 and #M.invites==0)
    return count,last
end
local function receive(body,who,dist)
    M.event("CHAT_MSG_ADDON",prefix,body,dist or "PARTY",who or requester)
end
local function query(who,dist,offset)
    receive("2~"..(GetServerTime()+(offset or 0)).."~Q",who,dist)
end
local function report(who,state,place)
    receive("1~"..GetServerTime().."~"..state.."~"..(place or stop),who)
end
M.login()
M.advance(15)
W.OpenParty()
local p=W.party
assert(p.solo:IsVisible() and not p.actions:IsVisible() and not p.sync:IsVisible())
assert(not P.Sync() and packets()==0)
p.samples[2]:Click()
assert(p.place=="Dire Maul East" and p.samples[2].active)
p.browse:Click()
assert(W.view=="find" and W.spot=="Dire Maul East" and not Z.ride and packets()==0)

M.group={requester,"Ash Light","Misty Leaf","Sage Moon"}
M.event("GROUP_JOINED")
W.OpenParty("dme")
assert(not p.solo:IsVisible() and p.actions:IsVisible() and p.sync:IsEnabled())
for i=1,3 do W.window:Hide() W.OpenParty() M.advance(1) end
assert(packets()==0,"opening the tab must stay silent")
p.sync:Click()
local count,last=packets()
assert(count==1 and last.text=="2~"..GetServerTime().."~Q" and last.distribution=="PARTY")
assert(not p.sync:IsEnabled() and not P.Sync())
assert(not P.Board().mine and p.waiting:GetText():find("Checking"))
query()
M.advance(5)
assert(packets()==1,"no personal check-in, no reply")

-- A member at the first stop cannot override a majority elsewhere.
report(requester,"W","Upper Blackrock Spire")
report("Ash Light","C")
report("Misty Leaf","N")
report("Sage Moon","T")
W.Draw()
assert(p.place=="Dire Maul East" and p.switch:IsVisible() and p.switch.place==stop)
assert(P.Board().support==3 and p.switch.detail:GetText()=="BRD entrance")
p.switch:Click()
assert(p.place==stop and p.waiting:GetText():find("warlock"))
W.window:Hide()
W.OpenParty()
assert(p.place==stop and packets()==1 and not P.Board().mine)
M.advance(1)
report(requester,"W")
W.Draw()
assert(p.waiting:GetText():find("click"))
p.options.C:Click()
count,last=packets()
local original=last.text
assert(count==2 and last.distribution=="PARTY" and p.waiting:GetText():find("portal"))
assert(P.Board(stop).helpers==2)
W.window:Hide()

-- Malformed, replayed, blocked or out-of-scope sync requests do nothing.
for _,dist in ipairs({"RAID","CHANNEL","INSTANCE_CHAT","WHISPER","GUILD"}) do query(nil,dist) end
for _,who in ipairs({"Unknown Person",requester.."-CAMWOW9000",M.player}) do query(who) end
for _,msg in ipairs({"2~hello~Q","2~0000000000000~Q","2~"..GetServerTime().."~Q~BRD",
    "1~"..GetServerTime().."~Q~","2~"..GetServerTime().."~Q\n"}) do receive(msg) end
query(nil,nil,-8)
query(nil,nil,4)
M.secret=requester
query()
M.secret=nil
Z.char.blocks["ember vale"]=true
query()
Z.char.blocks["ember vale"]=nil
M.advance(5)
assert(packets()==count)

-- One existing check-in survives reopening and can be recovered by new arrivals.
for i=1,50 do query(M.group[i%4+1]) end
M.advance(.1)
assert(packets()==count,"responses should be staggered")
M.advance(4)
local n,copy=packets()
assert(n==count+1 and copy.text==original and copy.distribution=="PARTY")
for i=1,10 do query() end
M.advance(24)
assert(packets()==n,"recent sync requests should coalesce")
M.advance(7)

-- Delayed responses cannot outlive combat, the requester or the player's consent.
query()
M.combat=true
M.advance(1)
assert(not P.Sync() and packets()==n)
M.combat=false
query()
offline="party1"
M.advance(1)
offline=nil
assert(packets()==n)
query()
Z.ride={state="requesting",changed=GetTime(),at=GetTime(),price=0,d={name="River Bell",dest=stop}}
M.advance(1)
assert(packets()==n)
Z.ride=nil
query()
M.group[1]="River Bell"
M.event("GROUP_ROSTER_UPDATE")
M.advance(1)
M.group[1]=requester
M.event("GROUP_ROSTER_UPDATE")
assert(packets()==n)
query()
assert(P.Share(stop,"X"))
M.advance(1)
assert(packets()==n+1)
query()
M.advance(2)
assert(packets()==n+1,"withdrawn check-in was repeated")

assert(P.Share(stop,"D"))
n=packets()
M.advance(179.9)
query()
M.advance(1)
assert(packets()==n and not P.Board(stop).mine)
assert(P.Share(stop,"N"))
n=packets()
query()
M.event("GROUP_LEFT")
M.event("GROUP_JOINED")
M.advance(1)
assert(packets()==n and not P.Board(stop).mine)
instance="pvp"
assert(not P.Sync())
instance=nil

-- 40-member raid, late slot in the stagger. Sync does not infer a volunteer.
M.class="WARLOCK"
M.raid=true
M.group={}
for i=1,39 do M.group[i]="Ash "..string.char(65+math.floor(i/26),65+i%26) end
M.event("GROUP_JOINED")
W.OpenParty("BRD")
assert(p.pages==8)
assert(P.Sync())
n,last=packets()
assert(last.distribution=="RAID" and not P.Board(stop).mine)
p.options.W:Click()
n,last=packets()
assert(last.distribution=="RAID" and P.Board(stop).casters==1)
M.advance(1)
for _,name in ipairs(M.group) do query(name,"RAID") end
M.advance(3)
assert(packets()==n)
M.advance(1)
count,copy=packets()
assert(count==n+1 and copy.text==last.text and copy.distribution=="RAID")
W.window:Hide()
M.advance(180)
assert(packets()==count and P.Board(stop).shared==0)
M.sendResult=3
assert(not P.Sync())
n=packets()
M.advance(15)
assert(packets()==n,"failed sends must never auto-retry")
print("Party 2.4 passed: silent solo guide, voluntary sync, preserved expiry, burst and roster protection")
