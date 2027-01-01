-- Guard against polling hidden tools and re-creating panels on each visit.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
ZuberDB={setupDone=true}
M.login()
M.advance(15)
local reads=0
local function read() reads=reads+1 return 2000000 end
GetMoney,GetItemCount=read,read
local idle=#M.frames
M.advance(120)
assert(reads==0 and #M.frames==idle and not W.window)
for i=1,512 do
    local addr="Rider "..i
    local f={"Undercity","1458","400","450",tostring(10000+i),"","open","3","2","A"}
    f[13],f[29]=tostring(i%5),"F"
    assert(Z.Advert("D",f,addr,Z.Key(addr),660))
end
local t=os.clock()
for i=1,80 do
    local r=Z.Compare("Undercity")
    assert(r.open==512 and #r.options==3 and r.options[1].price==10001 and r.options[3].price==10003)
end
local ms=(os.clock()-t)*1000/80
assert(reads==80,"a comparison reads the wallet only once")
W.Show("find")
assert(not W.routes and not W.compare and not W.clickers)
local function tour()
    W.OpenCompare()
    W.OpenStops("UC")
    W.OpenRoutes()
    W.Show("clickers")
    W.Show("find")
end
tour()
M.advance(1)
local created=#M.frames
for i=1,15 do tour() end
assert(#M.frames==created,"reopening views created new frames")
W.window:Hide()
reads=0
M.advance(120)
assert(reads==0,"hidden views kept sampling money or shards")
print(string.format("Passed lazy panels, 15 repeated tours, no idle wallet or bag reads. Compared 512 listings in %.2f ms per pass (80 runs).",ms))
