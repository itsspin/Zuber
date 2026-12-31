local M = dofile("tests/Client.lua")
local Z = M.load()
local checks = 0
local function check(ok, message)
    assert(ok,message)
    checks = checks + 1
end

-- A blank realm and an unavailable player GUID are both valid at login.
local guid
function UnitGUID(unit)
    if unit == "player" then return guid end
end
local function node(id)
    Z.net.server = nil
    guid = id and "Player-"..id.."-00000000"
end
M.realm = ""
M.login()
check(Z.World()=="" and Z.realmSource=="unknown" and not Z.RealmTag(), "unknown at login")
local function listing(addr, tag)
    local fields = {"Undercity",1458,410,500,10000,"","open",3,2,"A"}
    fields[32] = tag
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("D",unpack(fields,1,32)),"WHISPER",addr)
    return Z.rows[Z.Key(addr)]
end
local other = listing("Foreign Test","G6924")
local nearby = listing("Local Test","F6796")
check(Z.World()=="" and Z.Visible(other) and Z.Visible(nearby),"driver tags cannot set the local realm")
node(6923)
M.advance(2.1)
check(Z.char.world==1 and Z.World()=="F" and Z.realmSource=="server ID", "late US PvE node")
check(Z.Visible(nearby) and not Z.Visible(other),"late detection filters existing Undercity listings")
check(Z.RealmTag()=="F6923" and Z.RealmMatches("F6796") and not Z.RealmMatches("G6924"),
    "different nodes in the same playable world")

for id, world in pairs({
    [6794]="F", [6796]="F", [6797]="F", [6921]="F", [6923]="F", [6925]="F", [6929]="F", [6931]="F", [6933]="F",
    [6924]="G", [6928]="H", [6935]="I", [6841]="A", [6856]="B", [6951]="D", [6936]="", [7001]="",
}) do
    node(id)
    Z.RefreshRealm()
    check(Z.World()==world,"exact server ID "..id)
end

node(6923)
M.secret = guid
Z.RefreshRealm()
check(Z.World()=="" and not Z.RealmTag(),"restricted GUID")
M.secret = nil
Z.dirty = false
M.event("PLAYER_ENTERING_WORLD")
check(Z.World()=="F" and Z.dirty, "late resolution refreshes listings while idle")
Z.char.world = 3
M.event("PLAYER_ENTERING_WORLD")
check(Z.World()=="B" and Z.autoWorld=="F" and Z.char.world==3,"manual choice survives zone transitions")
Z.char.world = 12
Z.RefreshRealm()
check(Z.World()=="" and not Z.RealmTag(), "explicit all-realms selection")
Z.char.world = 1

M.realm = "CAMWOW EU4 Realm 7 Normal"
Z.RefreshRealm()
check(Z.World()=="A" and Z.realmSource=="realm name","named world overrides fallback")
GetRealmName = function() error("unavailable") end
M.realm = "CAMWOW US1 Realm 4 RP-PvP"
Z.RefreshRealm()
check(Z.World()=="I" and Z.realmSource=="normalized name","normalized name after API failure")
GetNormalizedRealmName = nil
UnitFullName = function() return M.player,"EU Roleplay" end
Z.RefreshRealm()
check(Z.World()=="C" and Z.realmSource=="unit realm","unit realm fallback")
M.secret = "EU Roleplay"
Z.RefreshRealm()
check(Z.World()=="F", "restricted realm skipped")
M.secret = nil
UnitFullName = function() return M.player,"Usurper" end
Z.RefreshRealm()
check(Z.World()=="F","surname is not a realm")
check(Z.DetectWorld("EU HC")=="E" and Z.DetectWorld("US Hardcore")=="J"
    and Z.DetectWorld("CAMWOWUS1Realm4PvP")=="G","region and ruleset labels")
check(Z.DetectWorld("CAMWOW US2 Realm 5")=="" and Z.DetectWorld("PvE")==""
    and Z.DetectWorld({})=="" and Z.DetectWorld("EU US Hardcore")=="","no guessing partial or malformed data")
node(nil)
guid = "Creature-6923-00000000"
Z.RefreshRealm()
check(Z.World()=="" and not Z.RealmTag(),"ignore nonplayer GUIDs")
print(("Passed %d realm detection checks under %s"):format(checks,_VERSION))
