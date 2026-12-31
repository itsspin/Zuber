-- A full board while choosing between launchers must not multiply wallet
-- reads, create recurring timers or contact anyone as the rider types.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,reducedMotion=true}
local Z=M.load()
local W=Z.ui
local slash=SlashCmdList
M.login()
M.advance(15)
local stops={"Undercity","Tirisfal Glades","Ruins of Lordaeron","Scarlet Monastery"}
for i=1,512 do
    local name="Driver "..i
    local f={stops[(i-1)%4+1],"1420","610","630",tostring(i+5000),"","open","3","5","A",Z.VERSION}
    f[13],f[29],f[39],f[40]=tostring(i%3),"F","P1:3:7:10","Z1"
    assert(Z.Advert("D",f,name,Z.Key(name),660))
end
local reads=0
GetMoney=function() reads=reads+1 return 50000 end
local function measure(fn,n)
    local before,frames,t=reads,#M.frames,os.clock()
    for i=1,80 do fn(i) end
    assert(reads==before+n*80,"unexpected balance reads")
    assert(frames==#M.frames,"created more widgets")
    return (os.clock()-t)*1000/80
end
slash.ZUBER("express")
local p=W.express
assert(not W.window and p:IsVisible())
local num=#M.sent
local search=measure(function(i) p.home.input:SetText(i%2==0 and "" or "und") end,0)
assert(not Z.net.scan and #M.sent==num)
local home=measure(function(i) W.ExpressTick(GetTime()+i*3) end,1)
slash.ZUBER("express UC")
local detail=measure(function(i) W.ExpressTick(GetTime()+i*3) end,1)
assert(p.offer.d.price==5001)
p.extra:Click()
assert(W.nearby.rows[3].d)
local nearby=measure(W.DrawNearby,1)
local function tour()
    slash.ZUBER("access")
    slash.ZUBER("express UC")
    W.express.extra:Click()
    W.nearby.back:Click()
    W.express.alerts:Click()
    slash.ZUBER("trends UC")
    assert(W.market.trendDest=="Undercity")
    W.window:Hide()
end
tour()
local frames=#M.frames
for i=1,20 do tour() end
assert(frames==#M.frames and not W.ExpressShown() and not Z.IsOpen() and not Z.ride and #M.chat==0)
M.advance(15)
local sends,read=#M.sent,reads
M.advance(180)
assert(sends==#M.sent and read==reads and #M.frames==frames and #M.chat==0)
print(string.format("Passed 512 listings, 80 redraws each. Express %.2f ms, typing %.2f ms, detail %.2f ms, nearby %.2f ms. 20 tours, 180s idle.",home,search,detail,nearby))
