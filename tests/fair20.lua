local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui
local function ad(name,price,queue)
    local f={"Undercity","1458","300","700",tostring(price),"","open","3","2","A","","",tostring(queue)}
    f[29]="F"
    Z.Advert("D",f,name,Z.Key(name),660)
    return Z.rows[Z.Key(name)]
end
local function countCalls()
    local n=0
    for _,p in ipairs(M.sent) do
        if p.text:find("CALL~1~",1,true) then n=n+1 end
    end
    return n
end
SlashCmdList.ZUBER("uc")
local pick=W.match
pick.call:Click()
M.advance(.6)
local budget=ad("Amber Dawn",5000,0)
pick.call:Click()
assert(not pick.confirm and not pick.call:IsVisible() and not Z.ride and countCalls()==0)
Z.Advert("X",{},"Amber Dawn",budget.key)
W.Draw()
pick.call:Click()
W.search:SetText("brm",true)
assert(not pick.confirm and countCalls()==0)
pick.call:Click()
pick.go:GetScript("OnMouseDown")(pick.go)
M.advance(12)
pick.go:Click()
assert(not Z.net.watch,"an expired Cancel button cannot turn into Watch")
assert(not pick.confirm and countCalls()==0)
pick.call:Click()
W.window:Hide()
assert(not pick.confirm and not Z.net.watch and #M.chat==0 and countCalls()==0)
local regular=ad("Twilight Moon",10000,0)
budget=ad("Amber Dawn",5000,0)
assert(Z.Match("uc")==budget and Z.List()[1]==budget)
budget=ad("Amber Dawn",5000,4)
assert(Z.db.lowestMatch and Z.Match("uc")==budget,"lowest fare wins one-tap booking by default")
Z.db.lowestMatch=false
assert(Z.Match("uc")==regular and Z.List()[1]==regular,"actual long line favors immediate service")
Z.db.lowestMatch=true
Z.db.sort=1
assert(Z.List()[1]==budget and budget.queue==4 and budget.price==5000)
Z.db.sort=4
budget=ad("Amber Dawn",10000,0)
local me=Z.me
local seen={}
for i=1,100 do
    Z.me="rider "..i
    local d=Z.Match("uc")
    assert(Z.Match("Undercity")==d,"consistent recommendation across refreshes")
    seen[d.key]=true
end
Z.me=me
assert(seen[regular.key] and seen[budget.key],"both equally eligible drivers win across riders")
ad("Quiet Night",45000,0)
W.Show("drive")
W.setup.dest:SetText("uc",true)
local p=W.setup.guide
W.setup.fare:SetText("0.55")
assert(p.delta:GetText()=="-45s")
p.use:Click()
assert(p.delta:GetText()=="At median" and W.setup.fare:GetText()=="1.00")
W.setup.fare:SetText("1.55")
assert(p.delta:GetText()=="+55s")
W.setup.fare:SetText("1.123")
assert(p.delta:GetText()=="")
W.Show("pass")
local b=W.pass.meter
W.Fill(b,1,W.c.mint)
M.advance(.04)
assert(b.value>0 and b.value<1 and b:GetScript("OnUpdate"))
local at=b.value
W.Fill(b,.2,W.c.lilac)
assert(b.start==at)
M.advance(.21)
assert(not b:GetScript("OnUpdate") and b.value==.2)
W.Fill(b,1,W.c.mint)
b:Hide()
assert(not b:GetScript("OnUpdate") and b.value==1)
b:Show()
Z.db.reducedMotion=true
W.Show("pass")
W.Fill(b,.25,W.c.mint)
assert(not b:GetScript("OnUpdate") and b.value==.25)
Z.db.reducedMotion=nil
W.Review(regular)
M.advance(4)
W.trip.book:Click()
assert(Z.ride and W.trip.steps.stage==1)
local function receive(k,...)
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode(k,Z.ride.id,...),"WHISPER",Z.ride.addr)
    W.Draw()
end
receive("A",10000,4)
assert(W.trip.steps.stage==2)
receive("S","summoning")
assert(W.trip.steps.stage==3)
receive("S","arrived")
assert(not Z.ride.landed and W.trip.steps.stage==3,"arrival claim alone cannot light up Trade")
Z.ride.landed=true
W.Draw()
assert(W.trip.steps.stage==4)
M.advance(.25)
for _,step in ipairs(W.trip.steps) do assert(not step.meter:GetScript("OnUpdate")) end
Z.ride=nil
Z.char.world=12
Z.autoWorld=""
W.Show("drive")
M.advance(10)
assert(Z.MarketWorld()=="F" and Z.World()=="","restore guide realm without narrowing browsing")
W.setup.dest:SetText("Undercity")
W.setup.fare:SetText("1.00")
M.advance(3)
W.setup.guard:Click() -- explicitly accept riders before helpers arrive
assert(Z.char.requireCrew==false)
W.setup.start:Click()
local kind,fields=Z.Decode(M.sent[#M.sent].text)
assert(Z.drive.active and kind=="D" and fields[29]=="F")
Z.DriverMessage("R",{"abCDef","Undercity","10000"},"Rider Sky","rider sky","WHISPER")
assert(#Z.drive.queue==1)
local row=Z.drive.queue[1]
row.state="invited"
assert(Z.DriverArrived(row.key))
M.advance(12)
kind,fields=Z.Decode(M.sent[#M.sent].text)
assert(kind=="D" and fields[13]=="0" and #Z.drive.queue==1,"arrived riders do not inflate the waiting line")
Z.StopDrive()
M.advance(5)
Z.char.world=1
local refused=ad("Lone Moon",15000,0)
for _,name in ipairs({"Amber Dawn","Twilight Moon","Quiet Night"}) do
    Z.Advert("X",{},name,Z.Key(name))
end
W.Review(refused)
W.trip.book:Click()
assert(Z.ride)
receive("N","busy")
SlashCmdList.ZUBER("uc")
assert(W.match.call:IsVisible())
W.match.call:Click()
assert(W.match.confirm and countCalls()==0,"the declined driver stays excluded while calling")
W.match.go:Click()
local f={"Stormwind","1453","500","632","10000","","open","3","1","A","","","5"}
f[29]="F"
Z.Advert("D",f,"First Place","first place",660)
ad("Lone Moon",15000,2)
W.Show("drive")
W.setup.dest:SetText("Stormwind")
assert(W.ScoutHint():find("Undercity"),"skip the current spot when looking for a second lead")
print("Passed fair comparison, tie distribution, call races, local price changes, progress and motion controls.")
