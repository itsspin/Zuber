local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)
local W,D=Z.ui,Z.drive
local away,offline,afk
function CheckInteractDistance(unit,range)
    assert(not M.combat)
    return unit~=away
end
function UnitIsConnected(unit) return unit~=offline end
function UnitIsAFK(unit) return unit==afk end
local function request(id,name)
    M.event("CHAT_MSG_ADDON","WUBER","R~1~"..id.."~"..D.dest.."~10000","WHISPER",name)
end
local function roster(...)
    M.group={...}
    M.event("GROUP_ROSTER_UPDATE")
end
W.Show("drive")
W.setup.dest:SetText("BRD")
W.setup.door:Click()
W.setup.dest:SetText("DMN")
assert(not W.setup.confirmed,"editing the destination resets the claim")
W.setup.door:Click()
W.setup.start:Click()
assert(D.active and D.short and D.dest=="DM North entrance")
request("abcDef","First Leaf")
assert(#D.queue==0 and #M.invites==0)
roster("Moon Leaf","Pine Sky")
assert(not D.short and D.armed and D.crew==3)
M.advance(12)
request("ghiJkl","River Ash")
local row=assert(D.queue[1])
roster("Moon Leaf","River Ash")
M.advance(3)
assert(D.short and #D.queue==1 and not Z.DriverAction(row,"accept") and #M.invites==0)
roster("Moon Leaf","River Ash","Pine Sky")
assert(not D.short)
away="party3"
M.advance(1)
assert(D.short and D.crew==2)
M.combat=true
M.advance(2)
assert(D.short and D.crew==2)
M.combat,away,offline=false,nil,"party3"
M.advance(2)
assert(D.short)
offline,afk=nil,"party1"
M.advance(1)
assert(D.short)
afk=nil
M.advance(3)
assert(not D.short and #D.queue==1)
row.state="arrived"
assert(Z.DriverPaid(row.key,10000))
roster("Moon Leaf","River Ash")
assert(D.short,"paid passenger is still a passenger")
Z.StopDrive()
roster("Moon Leaf")
roster("Moon Leaf","River Ash")
M.advance(10)
assert(Z.StartDrive("BRD",10000,true))
assert(not D.short and D.crew==3,"former rider can join the new crew")
print("Passed crew interlock, passenger exclusion, combat, absence and rejoining after shifts.")
