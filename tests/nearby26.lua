local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local function offer(name,dest,x,cost,state,world,score,map)
    local f={dest,map or 1420,x,620,cost or 8300,"",state or "open",3,5,"A",Z.VERSION}
    f[13],f[29],f[32],f[40]=0,world or "F",(world or "F").."7001",score or "Z1"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
    return Z.rows[Z.Key(name)]
end
local stop="Undercity"
offer("Full Driver",stop,500,5000,"busy")
local a=offer("Forest Sky","Tirisfal Glades",550)
local b=offer("Pale Leaf","Scarlet Monastery",630,7400)
offer("Dark Night","Scarlet Monastery",600,4500,nil,"G")
offer("Quiet Echo","Ruins of Lordaeron",504,3500,nil,nil,"Z1:240:99")
offer("Busy Mist","Ruins of Lordaeron",510,500,"busy")
offer("Blue Bird","Elwynn Forest",510,0)
offer("New Night","Stormwind",510,1)
offer("Long Way","Westfall",509,500)
offer("Fancy Word","Undercity Custom",500,10)
local l=Z.Nearby(stop)
assert(#l==2 and l[1].d==b and l[2].d==a and not l[1].yards)
assert(#Z.Nearby("Undercity Custom")==0)
function CreateVector2D(x,y) return {GetXY=function() return x*4000,y*4000 end} end
C_Map.GetWorldPosFromMapPos=function(id,v)return 0,v end
l=Z.Nearby(stop)
assert(#l==2 and l[1].d==a and l[1].yards==200 and l[2].yards==520)
Z.char.stars[b.key]=true
assert(#Z.Nearby(stop,true)==1 and Z.Nearby(stop,true)[1].d==b)
C_Map.GetWorldPosFromMapPos=function() error("API unavailable") end
assert(not Z.Nearby(stop)[1].yards)
C_Map.GetWorldPosFromMapPos=function(id,v) return id,v end
a.map=1458
assert(not Z.Nearby(stop)[2].yards)
a.map=1420
M.money=7800
assert(#Z.Nearby(stop)==1)
M.money=200000
Z.char.fareLimit=0
assert(#Z.Nearby(stop)==0)
Z.char.fareLimit=nil
local brd="Blackrock Depths"
offer("Out West","Blackrock Mountain",112,8800)
offer("Not A Door","UBRS",115,5100)
local door=offer("North Sky","UBRS entrance",126,9100)
assert(#Z.Nearby(brd)==2 and Z.Nearby(brd)[2].d==door)
Z.char.route={budget=8900,stops={{dest=brd}}}
assert(#Z.Nearby(brd)==1)
Z.char.route=nil
SlashCmdList.ZUBER("picks uc")
local c=W.choices
assert(c.empty:IsVisible() and c.empty.near:IsVisible())
c.empty.near:Click()
local p=W.nearby
assert(W.view=="nearby" and p.rows[1].d==a)
p.back:Click()
assert(W.view=="choices")
SlashCmdList.ZUBER("nearby UC")
local go=p.rows[1].go
go:GetScript("OnMouseDown")(go)
a=offer("Forest Sky","Tirisfal Glades",550,9500)
W.Draw()
go:Click()
assert(W.view=="nearby" and not Z.ride)
go:Click()
assert(W.view=="trip" and W.quote==a and W.nearTarget==stop)
assert(W.trip.info:GetText():find(stop) and W.trip.info:GetText():find(a.dest))
W.trip.back:Click()
assert(W.view=="nearby")
go:Click()
Z.char.route={budget=9000,stops={{dest=stop}}}
W.trip.book:Click()
assert(not Z.ride and not W.trip.book:IsEnabled() and #M.chat==0)
Z.char.route=nil
W.Draw()
W.trip.book:Click()
assert(Z.ride and Z.ride.d.dest=="Tirisfal Glades" and #M.chat==1)
assert(not M.chat[1].text:find("Undercity"))
print("Passed nearby zone, instance and distance guards, exact doors, budgets, changed offers and real drop-off booking.")
