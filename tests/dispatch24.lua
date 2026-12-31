local M=dofile("tests/Client.lua")
local Z=M.load()
local D,W=Z.drive,Z.ui
local stock,offline=20
function UnitIsConnected(unit) return unit~=offline end
function TargetUnit() error("dispatch must never retarget") end
function CastSpellByID() error("dispatch must never cast") end
C_Item={GetItemCount=function(id) assert(id==6265) return stock end}
M.login()
M.advance(15)
assert(not Z.Dispatch())
M.group,M.raid={"Oak Leaf","Vale Ash"},true
Z.char.autoInvite=false
assert(Z.StartDrive("Stormwind",10000))
W.Show("drive")
local service=W.service
assert(not Z.Dispatch() and not service.card:IsVisible())
local function tell(name,body)
    M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",name)
end
local riders={}
for i=1,8 do
    local suffix=string.char(64+i)
    tell("Rider "..suffix,Z.Encode("R","omega"..suffix,D.dest,D.price,1,5,Z.VERSION,nil,nil,nil,"Z1","Q1"))
    riders[i]=assert(D.queue[i])
end
local function job(index,title)
    local row,action,slot=Z.Dispatch()
    assert(index==slot and riders[index]==row and action==title,
        "expected "..title.." at "..tostring(index)..", got "..action.." at "..tostring(slot))
end
local function roster()
    M.event("GROUP_ROSTER_UPDATE")
end
job(1,"Review request")
local first,second,third,accepted,pending,six,seven,eight=unpack(riders)
first.state,second.state,third.state="portal","invited","arrived"
accepted.state,six.state,seven.state,eight.state="accepted","invited","invited","invited"
M.group={"Oak Leaf","Vale Ash",first.name,third.name,six.name,seven.name,eight.name}
roster()
M.advance(1)
job(3,"Trade fare")
third.since=GetTime()-24
job(6,"Target next")
W.Draw()
assert(service.card.row==six and service.card.jump:IsVisible())
local jump=service.card.jump
jump:GetScript("OnMouseDown")(jump)
-- An urgent review wins briefly. Don't jump to a different job on release.
pending.since=GetTime()-33
job(5,"Review now")
jump:Click()
assert(service.rows[1].row==first)
pending.since=GetTime()
W.Draw()
local frames,sent,invited=#M.frames,#M.sent,#M.invites
jump:GetScript("OnMouseDown")(jump)
jump:Click()
assert(service.rows[1].row==six and service.rows[1].selected and not jump:IsVisible())
M.target=six.name
job(6,"Cast ritual")
for i=1,150 do job(6,"Cast ritual") end
assert(#M.frames==frames and #M.sent==sent and #M.invites==invited and M.target==six.name)
for i=1,8 do assert(D.queue[i]==riders[i]) end
-- One offline rider cannot block the next joined rider or take their shard.
offline=six.unit
stock=1
M.advance(1)
job(7,"Target next")
assert(Z.ShardHeld(six) and not Z.ShardHeld(seven) and seven.ahead==0)
offline=nil
M.advance(1)
job(6,"Cast ritual")
M.combat=true
job(3,"After combat")
M.combat,M.dead=false,true
job(3,"On hold")
M.dead=false
stock=20
M.advance(1)
local function cast(row,id)
    M.event("UNIT_SPELLCAST_SENT","player",row.name,id,698)
    M.event("UNIT_SPELLCAST_START","player",id,698)
end
cast(seven,"castA")
job(7,"Casting")
pending.since=GetTime()-35
job(7,"Casting")
M.event("UNIT_SPELLCAST_INTERRUPTED","player","castA",698)
job(5,"Review now")
pending.since=GetTime()
job(7,"Retry ritual")
Z.RitualTick(GetTime())
assert(seven.ahead==0 and six.ahead==1)
local count,reserve,held,spare=Z.ShardStatus()
Z.MissedSummon(first.id,first.addr,first.key)
job(1,"Retry ritual")
assert(select(3,Z.ShardStatus())==held+1 and select(4,Z.ShardStatus())==spare-1)
Z.RitualTick(GetTime())
assert(seven.ahead==1 and six.ahead==2)
cast(first,"castB")
job(1,"Casting")
M.event("UNIT_SPELLCAST_SUCCEEDED","player","castB",698)
M.advance(2)
assert(first.state=="portal" and not first.warned and select(3,Z.ShardStatus())==held)
job(7,"Retry ritual")
Z.trade={key=third.key,row=third}
job(3,"Trading")
Z.trade.closed=true
job(3,"Checking trade")
Z.trade={key="outsider"}
job(nil,"Finish trade")
Z.trade=nil
assert(Z.DriverPaid(third.key,10000))
-- A smaller shift exercises all resource gates, including the unarmed
-- initial crew. Recording a manual invitation does not imply a joined rider.
Z.StopDrive()
M.advance(24)
M.raid,M.group=false,{}
roster()
assert(Z.StartDrive("Stormwind",10000))
tell("New Leaf",Z.Encode("R","nextAa",D.dest,D.price))
local row=assert(D.queue[1])
riders[1]=row
assert(Z.DriverAction(row,"accept"))
job(1,"Send invite")
M.group={"Oak Leaf"}
M.leader=false
roster()
job(1,"Need invite rights")
M.leader=true
M.group={"Oak Leaf","Vale Ash","Glade Sky","Aqua Rose"}
roster()
job(1,"Make room")
M.group={"Oak Leaf","Vale Ash"}
roster()
assert(Z.DriverAction(row,"invite"))
job(1,"Waiting to join")
table.insert(M.group,row.name)
roster()
assert(Z.SetWindDown(true))
job(1,"Target next")
M.group={row.name,"Oak Leaf"}
roster()
job(1,"Need 1 helper")
M.group={row.name}
roster()
job(1,"Need 2 helpers")
M.group={row.name,"Oak Leaf","Vale Ash"}
roster()
stock=0
M.advance(1)
job(1,"Need a shard")
stock=1
M.advance(1)
job(1,"Target next")
assert(Z.DriverArrived(row.key))
job(1,"Trade fare")
assert(Z.DriverPaid(row.key,10000) and not D.active and not Z.Dispatch())
W.Draw()
assert(W.shift.title:IsVisible() and W.shift.scout:IsVisible() and W.shift.hq:IsVisible())
print("Passed dispatch urgency, page jumps, cast retries, resource holds, trade and queue order.")
