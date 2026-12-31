-- Run through actual event dispatch, the chat API and the lazily created party view.
local M=dofile("tests/Client.lua")
M.class="PRIEST"
local offline,afk,instance,draft
function UnitClass(unit)
    local token=(unit=="party1" or unit=="raid2") and "WARLOCK" or M.class
    return token,token
end
function UnitIsConnected(unit) return unit~=offline end
function UnitIsAFK(unit) return unit==afk end
function IsInInstance() return instance~=nil,instance end
function ChatFrame_OpenChat(line) draft=line end
ZuberDB={setupDone=true}
local Z=M.load()
local W,P=Z.ui,Z.party
local prefix,stop="ZUBER_P","Blackrock Depths"
local function packet(body,who,dist)
    M.event("CHAT_MSG_ADDON",prefix,body,dist or "PARTY",who)
end
local function report(state,who,place,offset,dist)
    packet("1~"..(GetServerTime()+(offset or 0)).."~"..state.."~"..(place or stop),who,dist)
end
local function sent()
    local count=0
    for _,m in ipairs(M.sent) do
        if m.prefix==prefix then
            assert((m.distribution=="PARTY" or m.distribution=="RAID") and not m.target)
            count=count+1
        end
    end
    return count
end
M.login()
M.advance(12)
assert(M.prefixes[prefix] and not W.party)
SlashCmdList.ZUBER("party brd")
local p=W.party
assert(W.view=="party" and p.place==stop and p.empty:IsVisible() and not p.draft:IsEnabled())
assert(not P.Share(stop,"C") and not P.Draft(stop))
report("W","Ember Vale")
assert(sent()==0 and not P.Board(stop).mode)

M.group={"Ember Vale","Aster Bell","Dawn Leaf","Blue Fox"}
M.event("GROUP_JOINED")
M.event("GROUP_ROSTER_UPDATE")
M.advance(1)
assert(p.rows[5]:IsVisible() and not p.empty:IsVisible())
assert(not p.options.W:IsVisible() and not P.Share(stop,"W"))
p.input:SetText("Secret Group Name",true)
assert(not p.draft:IsEnabled() and not P.Share("Secret Group Name","T"))
p.input:SetText("BRD",true)
p.draft:Click()
assert(draft:find("/p [Zuber] BRD entrance",1,true)==1 and draft:find("warlock"))
assert(#M.chat==0 and sent()==0)
draft=nil
M.combat=true
p.draft:Click()
assert(not draft and not P.Share(stop,"T"))
M.combat=false

-- Invalid messages cannot inject an unrecognized destination or claim another player's role.
local lock="Ember Vale"
for _,bad in ipairs({"","1","~","1~no~C~"..stop,"2~"..GetServerTime().."~C~"..stop,
    "1~"..GetServerTime().."~T~"..stop.."~Ember",string.rep("A",81),0,{}}) do packet(bad,lock) end
for _,dist in ipairs({"RAID","WHISPER","GUILD","INSTANCE_CHAT","CHANNEL"}) do report("C",lock,nil,0,dist) end
report("W","Aster Bell")
report("C","Ember Vale-CAMWOWOther")
report("C","Ember")
report("C",M.player)
report("C","Outsider")
report("M",lock)
report("C",lock,"|c00000101"..stop)
report("C",lock,nil,4)
report("C",lock,nil,-180)
M.secret=lock
report("C",lock)
M.secret=nil
assert(P.Board(stop).shared==0 and sent()==0)
report("W","Ember-Vale")
report("C","Aster Bell")
report("C","Dawn Leaf","Upper Blackrock Spire")
report("N","Blue Fox")
local b=P.Board(stop)
assert(b.casters==1 and b.helpers==1 and b.need==1 and b.shared==3 and not b.mine)
assert(P.Board("Upper Blackrock Spire").helpers==1)
W.Draw()
p.rows[4]:Click()
assert(p.place=="Upper Blackrock Spire" and p.switch:IsVisible())
p.switch:Click()
assert(p.place==stop and sent()==0)
offline,afk="party1","party2"
b=P.Board(stop)
assert(b.casters==0 and b.helpers==0)
offline,afk=nil,nil

p.options.C:Click()
b=P.Board(stop)
assert(b.helpers==2 and b.mine.state=="C" and p.progress.goal==1)
local msg=M.sent[#M.sent]
assert(msg.text=="1~"..GetServerTime().."~C~"..stop and msg.distribution=="PARTY")
assert(not P.Share(stop,"N") and sent()==1)
p.draft:Click()
assert(draft:find("I can click",1,true) and sent()==1 and #M.chat==0)
p.clear:Click()
assert(not P.Board(stop).mine and sent()==2)
report("X","Aster Bell","")
report("C","Aster Bell")
report("C","Aster Bell",nil,-1)
assert(P.Board(stop).helpers==0)
M.advance(2)
M.sendResult=3
assert(not P.Share(stop,"N") and not P.Board(stop).mine)
M.sendResult=nil
M.advance(2)
assert(P.Share(stop,"D") and not P.Share(stop,"D"))
local count=sent()
M.advance(2)
assert(not P.Share(stop,"D"))
M.advance(P.ttl)
assert(not P.Board(stop).mine and P.Board(stop).shared==0 and sent()==count)
Z.ride={}
assert(not P.Share(stop,"T") and not P.Draft(stop))
Z.ride=nil
Z.drive.active=true
assert(not P.Share(stop,"T") and not P.Draft(stop))
Z.drive.active=false

-- Remove departed or ambiguous names without assigning their status to the replacement.
report("C","Aster Bell")
assert(P.Board(stop).helpers==1)
M.group[2]="Ruby East"
M.event("GROUP_ROSTER_UPDATE")
report("C","Aster Bell")
assert(P.Board(stop).helpers==0)
M.group[3]="Ruby East"
M.event("GROUP_ROSTER_UPDATE")
report("C","Ruby East")
assert(P.Board(stop).helpers==0)
instance="pvp"
assert(not P.Share(stop,"T") and not P.Draft(stop))
instance=nil

M.raid=true
M.class="WARLOCK"
M.group={lock}
for i=2,39 do M.group[i]="Raider "..string.char(65+math.floor(i/26),65+i%26) end
M.event("GROUP_JOINED")
M.event("GROUP_ROSTER_UPDATE")
W.Draw()
local frames=#M.frames
assert(p.pages==8 and p.options.W:IsVisible() and p.next:IsVisible())
p.next:Click()
assert(p.index==2 and p.rows[1].name:GetText()==M.group[5])
for i=1,12 do p:GetScript("OnMouseWheel")(p,-1) end
assert(p.index==8 and p.rows[5].name:GetText()==M.group[39])
report("W",lock)
assert(P.Board(stop).casters==0)
report("C",lock,nil,0,"RAID")
p.options.W:Click()
assert(M.sent[#M.sent].distribution=="RAID" and P.Board(stop).casters==1 and P.Board(stop).helpers==1)
p.draft:Click()
assert(draft:find("/raid [Zuber] ",1,true)==1 and draft:find("one more"))
assert(#M.chat==0 and #M.invites==0 and not Z.ride and #M.frames==frames)
M.event("GROUP_LEFT")
assert(P.Board(stop).casters==0 and not P.Board(stop).mine)
M.raid=false
M.group={}
M.event("GROUP_ROSTER_UPDATE")
W.Draw()
assert(p.index==1 and p.empty:IsVisible())
-- Saving a leader is a deliberate short-lived action. Leaving the party,
-- opening a whisper, and actually sending the message are all separate.
function UnitIsGroupLeader(unit) return unit=="party1" end
M.group={lock}
M.event("GROUP_JOINED")
W.Draw()
assert(p.leader:IsVisible() and not P.RejoinDraft())
local total=sent()
p.leader:Click()
assert(#M.group==1 and P.Board().saved.name==lock and not P.RejoinDraft())
M.group={}
M.event("GROUP_LEFT")
W.Draw()
assert(p.leader.away)
draft=nil
M.combat=true
p.leader:Click()
assert(not draft)
M.combat=false
p.leader:Click()
assert(draft:find("/w Ember-Vale ",1,true)==1 and #M.chat==0 and sent()==total)
M.group={lock}
M.event("GROUP_JOINED")
assert(not P.RejoinDraft())
P.ForgetLeader()
assert(not P.Board().saved and P.SaveLeader("ember vale"))
M.group={}
M.event("GROUP_LEFT")
W.window:Hide()
M.advance(601)
assert(not P.RejoinDraft() and not P.Board().saved)
assert(#M.chat==0 and sent()==total and #M.invites==0)
print("Party 2.3 passed: group-only check-ins, identity, expiry, drafts and 40-player paging")
