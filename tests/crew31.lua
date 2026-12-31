-- A first shift, recruitment on both transports and recovery after crew loss.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local away={}
function CheckInteractDistance(unit,range)
    assert(not M.combat,"range check during combat")
    if range==4 and away[unit]=="unknown" then return nil end
    return not away[unit]
end
local Z=M.load()
M.login()
M.advance(15)
local W,D=Z.ui,Z.drive
local function click(b)
    assert(b:IsEnabled() and b:IsVisible(),"unavailable "..b.label:GetText())
    b:Click()
end
local function roster(...)
    M.group={...}
    M.event("GROUP_ROSTER_UPDATE")
    W.Draw()
end
local function request(name,id)
    Z.DriverMessage("R",{id,D.dest,tostring(D.price)},name,Z.Key(name),"WHISPER")
end
local function packets(kind,op)
    local count,last=0
    for _,m in ipairs(M.sent) do
        local k,f=Z.Decode(m.text)
        if k==kind and (not op or f[1]==op) then count,last=count+1,f end
    end
    return count,last
end
local function notice(name,kind)
    local fields=kind=="O" and {"O","A"} or {"V","Stormwind","1453","A"}
    Z.ClickerMessage(fields,name,Z.Key(name),kind=="O" and "WHISPER" or "CHANNEL",nil,true)
    W.Draw()
end

W.Show("drive")
local s,v=W.setup,W.service
assert(s.find.style=="Primary" and s.find.label:GetText()=="Find 2 helpers")
assert(s.start.label:GetText()=="Start paused" and not D.active)
s.dest:SetText("Tarren Mill")
s.fare:SetText("1.65")
click(s.find)
local p=W.clickers
assert(W.view=="clickers" and p.rate:IsVisible() and p.back.label:GetText()=="Drive")
assert(packets("H")==0 and packets("D")==0,"browsing is private")
W.OpenClickerShift("V")
assert(not p.rate:IsVisible() and p.post.label:GetText()=="I can click")
W.Show("drive")
away.party2="unknown"
roster("Blue Sky","Distant Star")
assert(s.find.label:GetText()=="Find 1 helper" and Z.CrewSize()==2)
click(s.find)
click(p.post)
local n,call=packets("H","A")
assert(n==2 and call[4]=="1" and Z.Recruiting(),"count only nearby helpers")
click(p.back)
assert(W.view=="drive" and s.dest:GetText()=="Tarren Mill" and s.fare:GetText()=="1.65")
click(s.start)
local _,listing=packets("D")
assert(D.active and D.short and D.armed and D.price==16500 and D.dest=="Tarren Mill")
assert(listing[7]=="paused" and listing[8]=="2" and Z.Recruiting())
request("Early Rider","abcDef")
M.advance(2)
assert(#D.queue==0 and #M.invites==0,"no rider intake during recruitment")
click(v.find)
notice("Fresh Leaf","O")
click(p.rows[1].go)
notice("Extra Leaf","V")
click(p.rows[2].go)
assert(#M.invites==1 and M.invites[1]=="Fresh Leaf","only one spot available")
roster("Blue Sky","Distant Star","Fresh Leaf")
M.advance(2)
assert(not D.short and not Z.Recruiting() and packets("H","E")==2)
assert(not p.post:IsEnabled() and p.back.label:GetText()=="Drive")
click(p.back)
assert(W.view=="drive" and not v.find:IsVisible())
M.advance(62)
_,listing=packets("D")
assert(listing[7]=="open" and listing[8]=="3")

-- A roster change in combat must not treat a distant replacement as ready.
request("Quiet Rider","riderA")
local row=assert(D.queue[1])
M.combat=true
roster("Blue Sky","Distant Star","Replacement Leaf")
assert(D.short and D.crew==2)
M.combat=false
roster("Blue Sky","Distant Star")
M.advance(3)
assert(#M.invites==1 and row.state=="pending" and not Z.DriverAction(row,"accept"))
assert(v.recruit:IsVisible() and not v.rows[1].step:IsEnabled())
click(v.recruit)
click(p.post)
assert(Z.Recruiting() and D.active and not Z.StartClickers("V"))
notice(row.name,"O")
notice(row.name,"V")
for _,f in ipairs(p.rows) do assert(not f.entry or f.entry.key~=row.key,"rider offered as a helper") end
roster("Blue Sky","Distant Star",row.name)
M.advance(1)
assert(D.short and D.crew==2,"a passenger cannot unlock invites")
click(p.back)
W.OpenStudio()
local q=W.studio.queue
assert(q.action=="recruit")
click(q.step)
assert(W.view=="clickers" and p.back.label:GetText()=="Drive")
roster("Blue Sky","Fresh Leaf",row.name)
away.party2=nil
M.advance(3)
assert(not D.short and not Z.Recruiting() and D.queue[1]==row and row.state=="invited")
click(p.back)
Z.StopDrive()
roster()
M.advance(62)

-- A stale press on Start paused cannot put a now-ready crew online.
W.Show("drive")
s.start:GetScript("OnMouseDown")(s.start)
roster("Green Leaf","Pine Sky")
click(s.start)
assert(not D.active and s.start.label:GetText()=="Go live")
roster()
click(s.guard)
assert(Z.char.requireCrew==false and s.start.label:GetText()=="Go live early")
click(s.start)
assert(D.active and not D.short and not D.armed and not Z.StartClickers("A"))
roster("Green Leaf","Pine Sky")
assert(D.armed)
roster("Green Leaf")
assert(D.short,"early listing never disables subsequent crew loss protection")
assert(Z.StartClickers("A"))
Z.StopDrive()
assert(not Z.Recruiting(),"ending a paused shift closes its helper call")
M.advance(6)
W.Show("drive")
s.dest:SetText("DMN")
click(s.door)
assert(s.start.label:GetText()=="Start paused" and s.find.style=="Primary")
click(s.start)
assert(D.short and D.armed and D.dest=="DM North entrance")
print("Passed recruitment, draft preservation, helper loss, guarded intake and explicit early listing.")
