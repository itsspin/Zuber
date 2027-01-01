-- Inject localized map data through the client API, never player chat.
local M=dofile("tests/Client.lua")
local labels={
    [1458]="Fossoyeuse",[1453]="Hurlevent",[1423]="Maleterres de l’Est",
    [1454]="Оргриммар",[1455]="Ironforge",[1456]="Mêsme nom",[1457]="Mésme nom",
    [1429]="BRD entrance",[1421]="Secret name",[1411]="Invalid|color",
    [1420]="Localized Tírísfal",[1426]="Étagère",[1452]="Étape",
}
local calls=0
function C_Map.GetMapInfo(id)
    calls=calls+1
    if id==1443 then error("map not loaded") end
    if id==1416 then return {mapID=1458,name="Wrong ID"} end
    if labels[id] then return {mapID=id,name=labels[id]} end
end
M.secret="Secret name"
ZuberDB={setupDone=true}
local Z=M.load()
M.login()
M.advance(12)
assert(Z.PlaceAlias("FOSSOYEUSE")=="Undercity")
assert(Z.ScanPlace("foss")=="Undercity")
assert(Z.ScanPlace("MALÉTERRES DE L'EST")=="Eastern Plaguelands")
assert(Z.ScanPlace("ОРГРИММАР")=="Orgrimmar")
assert(Z.PlaceInfo("localized tirisfal")=="Tirisfal Glades")
assert(not Z.ScanPlace("eta") and Z.ScanPlace("etage")=="Dun Morogh")
assert(not Z.ScanPlace("mesme nom") and not Z.ScanPlace("Secret name"))
assert(not Z.ScanPlace("Wrong ID") and not Z.ScanPlace("Invalid|color"))
assert(Z.PlaceAlias("map:1458")=="Undercity" and Z.ScanPlace("map 1453")=="Stormwind")
assert(not Z.ScanPlace("map:9000") and not Z.ScanPlace("#99"))
assert(Z.ScanPlace("#01")=="Undercity")
assert(Z.ScanPlace("#0A")=="Everlook" and Z.ScanPlace("#0a")=="Zul'Farrak")
assert(Z.ScanPlace("ZÜL’FARRAK")=="Zul'Farrak" and Z.ScanPlace("dme")=="Dire Maul East")
assert(Z.ScanPlace("brd entrance")=="Blackrock Depths" and Z.ScanPlace("brm")=="Blackrock Mountain")
assert(not Z.ScanPlace("dm") and not Z.ScanPlace("blackrock") and not Z.ScanPlace("strat u"))
assert(Z.ScanPlace("strat ud")=="Stratholme Service Gate")
assert(Z.ScanPlace("strat live")=="Stratholme Main Gate")
assert(not Z.AtDoor("Blackrock Depths","BRD") and not Z.AtDoor("Blackrock Depths","map:1428"))
assert(Z.AtDoor("Blackrock Depths","BRD entrance"))

local reads=calls
assert(reads>0 and reads<80)
for i=1,10 do
    assert(Z.ScanPlace("FoSsOyEuSe")=="Undercity" and not Z.ScanPlace("unknown driver"))
    for _,place in ipairs(Z.Places) do assert(Z.ScanPlace(place)==place) end
end
assert(reads==calls)
local function ad(name,wire)
    local f={wire,1458,510,533,5000,"","open",3,2,"A","2.3.0"}
    f[29],f[32]="F","F7001"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,32)),"WHISPER",name)
end
ad("River Star","Undercity")
ad("Aster Rose","Fossoyeuse")
assert(#Z.List("fossoyeuse")==2 and #Z.List("map:1458")==2 and #Z.List("uc")==2)
assert(#Z.List("aster")==1 and #Z.List("map:1453")==0)
assert(Z.Match("fossoyeuse").dest=="Undercity")
local W=Z.ui
W.Show("find")
W.search:SetText("fo",true)
Z.Changed()
W.Draw()
W.search:SetText("foss",true)
assert(W.rows[2].d and W.rows[2].d.dest=="Undercity","partial localized search after a board refresh")
W.search:SetText("map:1458",true)
assert(W.rows[2].d and W.rows[2].d.dest=="Undercity")
ad("Frost Snow","Everlook")
ad("Moon Sun","Zul'Farrak")
W.search:SetText("#0A",true)
assert(W.rows[1].d.dest=="Everlook" and not W.rows[2].d)
W.search:SetText("#0a",true)
assert(W.rows[1].d.dest=="Zul'Farrak" and not W.rows[2].d)
SlashCmdList.ZUBER("fossoyeuse")
assert(W.view=="find" and W.scanPlace=="Undercity" and not Z.ride)
SlashCmdList.ZUBER("scan FOSSOYEUSE")
assert(Z.net.scan.place=="Undercity" and not Z.ride and #M.chat==0 and #M.invites==0)
print("Localized destinations passed: map names, ambiguity, aliases, exact stops and search")
