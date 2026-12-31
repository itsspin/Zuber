-- Exercise the directory on a full channel. Deterministic work counts
-- are assertions, timings are only local diagnostics.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui
local function ad(i,dest)
    local name="Guide "..i
    local f={dest,"1458","511","604",tostring(8000+i),"","open","3","2","A",Z.VERSION}
    f[13],f[29],f[32],f[40]=tostring(i%5),"F","F7001","Z1"
    assert(Z.Advert("D",f,name,Z.Key(name),660))
end
for i=1,512 do ad(i,Z.Places[1+(i-1)%#Z.Places]) end
local checks=0
local visible=Z.Visible
Z.Visible=function(...) checks=checks+1 return visible(...) end
W.OpenStops()
W.Clock() -- Consume the initial discovery status change.
local p=W.stops
assert(checks>=512)
local frames,packets=#M.frames,#M.sent
checks=0
for _=1,60 do W.Clock() end
assert(checks==0,"unchanged directory rescanned drivers")
local t=os.clock()
for i=1,100 do
    p.search:SetText(i%2==0 and "e" or "i",true)
    W.StopsPage(1)
    W.StopsPage(-1)
end
assert(checks==0 and #M.frames==frames and #M.sent==packets)
local ms=(os.clock()-t)*1000
for i=1,50 do ad(i,"Undercity") end
p.search:SetText("UC",true)
assert(checks==512 and p.cards[1].place=="Undercity","dirty snapshot was not refreshed exactly once")
checks=0
local b=p.cards[1]
b:GetScript("OnEnter")(b)
assert(checks>0 and checks<60,"preview re-read unrelated drivers")
local preview=p.preview
M.advance(.4)
assert(not preview:GetScript("OnUpdate") and not p:GetScript("OnUpdate"))
b:GetScript("OnLeave")(b)
local n,images=0,{}
for _,name in ipairs(Z.Places) do
    local theme=Z.ThemeFor(name)
    W.Landscape(b.image,theme[1])
    local x,u,y,v=b.image:GetTexCoord()
    assert(x>=0 and u<=1 and y>=0 and v<=1 and u>x and v>y and b.image:GetTexture()==W.art.."Landscapes")
    local key=x.."/"..y
    if not images[key] then n=n+1 images[key]=theme[1] end
    assert(images[key]==theme[1])
end
assert(n==12)
W.Landscape(b.image,"Town")
local x,u,y,v=b.image:GetTexCoord()
assert(x==0 and u==1 and y==0 and v==1)
assert(not Z.ride and #M.chat==0)
print(("Passed 512 offers, 60 idle refreshes and 100 edits with 200 page turns, zero rescans (%.2f ms). Checked all 12 landscapes."):format(ms))
