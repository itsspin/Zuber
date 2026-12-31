-- Stress newly added views with a full board and no live network.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
assert(not W.stops and not W.alerts)
for i=1,512 do
    local name="Driver "..i
    local f={"Undercity","1458","510","614",tostring(10000+i),"","open","3","6","A"}
    f[13],f[29]=tostring(i%4),"F"
    assert(Z.Advert("D",f,name,Z.Key(name),660))
end
assert(#Z.Places>=120)
W.OpenStops()
local p=W.stops
assert(p.cards[1].status:GetText():find("512 open"))
local frames=#M.frames
local t=os.clock()
for i=1,80 do W.DrawStops() end
local ms=(os.clock()-t)*1000/80
assert(#M.frames==frames)
W.OpenAlerts("Undercity")
local a=W.alerts
a.amount:SetText("1.05")
a.ahead[2]:Click()
a.crew:Click()
assert(a.best.price==10004)
frames=#M.frames
local reads=0
local function read() reads=reads+1 return 100000 end
GetMoney,GetItemCount=read,read
t=os.clock()
for i=1,80 do W.DrawAlerts() end
local filters=(os.clock()-t)*1000/80
assert(reads==80 and #M.frames==frames)
a.save:Click()
W.window:Hide()
M.advance(15)
local settled=#M.sent
reads=0
M.advance(120)
assert(#M.sent==settled and reads==0 and #M.chat==0 and not Z.ride and Z.net.watch)
assert(#M.frames==frames and not W.tracker:IsVisible())
print(string.format("Passed 512-driver views over 80 runs. Directory %.2f ms, custom alert %.2f ms. Idle watch caused no sends, reads or new frames.",ms,filters))
