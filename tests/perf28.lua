local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true,reducedMotion=true}
local Z=M.load()
local D,W=Z.drive,Z.ui
local readName=UnitName
local wallets,names,bags,delays,tickers=0,0,0,0,0
function GetMoney() wallets=wallets+1 return M.money end
function UnitName(unit)
    names=names+1
    return readName(unit)
end
C_Item={GetItemCount=function() bags=bags+1 return 18 end}
M.login()
M.advance(15)
local after,ticker=C_Timer.After,C_Timer.NewTicker
C_Timer.NewTicker=function(...) tickers=tickers+1 return ticker(...) end
C_Timer.After=function(delay,...)
    if delay==.12 then delays=delays+1 end
    return after(delay,...)
end
-- Ad bursts should not schedule a list redraw for unrelated pages.
W.Show("settings")
local function ad(name)
    local f={"Undercity",1420,603,720,8500,"","open",3,6,"A",Z.VERSION}
    f[13],f[29],f[32],f[40]=0,"F","F7001","Z1"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
end
ad("Willow Rain")
assert(not Z.net.paint and delays==0 and Z.rows["willow rain"])
W.Show("find")
ad("River Moon")
ad("Hollow Reed")
assert(delays==1 and Z.net.paint)
M.advance(.2)
assert(not Z.net.paint)
W.window:Hide()
M.advance(10)
assert(not W.studio)
for i=1,512 do
    local dest=Z.Places[1+(i-1)%#Z.Places]
    assert(Z.ReceiveCall("CALL~1~A~F~"..dest,"","caller"..i))
    local name=({"Willow Rain","River Moon","Hollow Reed"})[i] or "Driver "..i
    local f={dest,"1420","610","630",tostring(5000+i),"","open","3","5","A",Z.VERSION}
    f[13],f[29],f[40]="0","F","Z1"
    assert(Z.Advert("D",f,name,Z.Key(name),660))
end
M.raid,M.group=true,{"Oak Leaf","Vale Ash"}
Z.char.autoInvite=false
assert(Z.StartDrive("Stormwind",10000))
for i=1,8 do
    local suffix=string.char(64+i)
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("R","omega"..suffix,D.dest,D.price),"WHISPER","Rider "..suffix)
end
assert(#D.queue==8)
for i=3,31 do M.group[i]="Vale "..i end
for i,row in ipairs(D.queue) do
    row.state="portal"
    M.group[31+i]=row.name
end
M.event("GROUP_ROSTER_UPDATE")
assert(GetNumGroupMembers()==40)
W.OpenStudio()
local p=W.studio
local function cycle()
    p.tabs.queue:Click()
    p.tabs.earnings:Click()
    p.tabs.demand:Click()
end
cycle()
local visible=Z.Outlook()
assert(#visible>30)
local frames,sent,chat,invites,priorTicks=#M.frames,#M.sent,#M.chat,#M.invites,tickers
names,wallets,bags=0,0,0
local t=os.clock()
for i=1,300 do cycle() assert(Z.Outlook()==visible) end
local elapsed=(os.clock()-t)*1000/300
assert(#M.frames==frames and #M.sent==sent and #M.chat==chat and #M.invites==invites)
assert(wallets==0 and bags==0 and names<=300 and priorTicks==tickers)
p.tabs.queue:Click()
names=0
t=os.clock()
for i=1,1000 do
    Z.DriverTick()
    W.StudioTick(GetTime())
end
local busy=(os.clock()-t)
assert(names<=16000 and #M.frames==frames and #M.sent==sent and bags==0 and wallets==0)
local each=names/1000
Z.StopDrive()
p.close:Click()
M.advance(45)
local seen=#M.frames
local before,read,lookups,stock=#M.sent,wallets,names,bags
local paints=0
local orig=W.StudioTick
W.StudioTick=function(...) paints=paints+1 return orig(...) end
M.advance(180)
assert(paints==0 and #M.frames==seen and #M.sent==before and wallets==read and stock==bags and names==lookups)
print(("Passed 300 Studio tours with 512 calls and listings (%.3f ms/tour), 1,000 full-raid ticks with Studio (%.3f ms/tick, %.1f name reads), 180s idle."):format(elapsed,busy,each))
