-- Timing is diagnostic. Read counts, snapshot reuse and resource bounds
-- are the regression checks, independent of the machine running this test.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,reducedMotion=true}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local reads,bags=0,0
function GetMoney() reads=reads+1 return M.money end
function GetItemCount() bags=bags+1 return 100 end
for i=1,512 do
    local name="Driver "..i
    local f={"Undercity","1458","510","614",tostring(10000+i),"","open","3","6","A",Z.VERSION}
    f[13],f[29],f[39],f[40]=tostring(i%4),"F","P1:4:10:12","Z1"
    assert(Z.Advert("D",f,name,Z.Key(name),660))
    local who="Caller "..i
    assert(Z.ReceiveCall("CALL~1~A~F~"..Z.Places[(i-1)%#Z.Places+1],who,Z.Key(who)))
end
assert(not W.choices and not W.demand and reads==0 and bags==0)
local function measure(draw,wallet)
    local frames,money,items=#M.frames,reads,bags
    local start=os.clock()
    for i=1,80 do
        draw()
        assert(reads==money+i*wallet and bags==items,"unexpected wallet or bag reads during redraw")
    end
    assert(#M.frames==frames,"redraw allocated widgets")
    return (os.clock()-start)*1000/80
end
W.OpenChoices("Undercity")
local p=assert(W.choices)
assert(not W.demand and p.report.open==512 and p.report.measured==512)
assert(p.cards[2].mode=="fastest" and p.cards[3].d.price==10001)
local picks=measure(W.DrawChoices,1)

W.OpenDemand()
local map=assert(W.demand)
local board=Z.Demand()
local all=board.groups[0]
assert(all.open==512 and all.calls==512 and #all.rows==#Z.Places)
local cached=measure(W.DrawDemand,0)
assert(Z.Demand()==board,"unchanged map discarded its snapshot")
local refresh=measure(function() Z.ScoutChanged() W.DrawDemand() end,0)
assert(Z.Demand()~=board and Z.Demand().groups[0].calls==512)

local function still(frame)
    assert(frame:IsVisible() and frame:GetAlpha()==1 and not frame:GetScript("OnUpdate"),
        "reduced motion must present the final view immediately")
end
local function tour(i)
    W.OpenChoices("Undercity")
    still(p)
    p.limits:Click()
    W.compare.back:Click()
    still(p)
    W.OpenDemand()
    still(map)
    map.markers[i%8+1]:Click()
    still(map.side)
    map.all:Click()
    map.next:Click()
    assert(map.page:GetText():match("^2/"))
    map.items[2]:Click()
    map.back:Click()
    W.market.demand:Click()
    still(map)
end
tour(0)
local frames,sent=#M.frames,#M.sent
for i=1,16 do tour(i) end
assert(#M.frames==frames and #M.sent==sent and not Z.ride and not Z.drive.active)

-- Cross both the two-minute listing freshness and five-minute call expiry.
W.window:Hide()
reads,bags=0,0
local function asleep() error("hidden view attempted to draw or recompute") end
W.DrawChoices,W.DrawDemand,Z.RideChoices,Z.Demand=asleep,asleep,asleep,asleep
M.advance(310)
assert(#M.frames==frames and #M.sent==sent and #M.chat==0 and #M.invites==0)
assert(reads==0 and bags==0 and not next(Z.Calls()))
print(string.format("Passed 512 drivers and 512 calls over 80 redraws. Choices %.2f ms, map %.2f ms cached / %.2f ms rebuilt. 16 tours and 310s idle stayed quiet.",picks,cached,refresh))
