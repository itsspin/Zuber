local _, Z = ...
Z.VERSION = "3.3.1"
Z.tiers = {[0]="Rider", "Bronze", "Silver", "Gold"}
function Z.Tier(count)
    return count >= 25 and 3 or count >= 10 and 2 or count >= 3 and 1 or 0
end

function Z.Public(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

function Z.Trim(s)
    return (s:match("^%s*(.-)%s*$"))
end

function Z.Name(addr)
    local base, suffix = addr:match("^(.+)%-([^%-]+)$")
    if suffix and (suffix:find("%d") or suffix:lower():match("^camwow")
        or suffix == Z.localRealm or base:find(" ", 1, true)) then
        addr = base
    end
    if not addr:find(" ", 1, true) then
        addr = addr:gsub("%-([^%-]+)$", " %1")
    end
    return addr
end

function Z.Key(addr)
    return Z.Name(addr):lower()
end

-- Forever may return a surname, an explicit realm, or both. Keep the
-- full address for checks such as trade, alongside the normal lookup key.
function Z.UnitIdentity(unit)
    local ok, first, last = pcall(UnitName,unit)
    first, last = Z.Public(first), Z.Public(last)
    if not ok or type(first) ~= "string" or first == "" or first == UNKNOWN
        or first == UNKNOWNOBJECT or first == "Unknown" then return nil end
    if type(last) == "string" and last ~= "" then
        if first:find(" ",1,true) or last==Z.localRealm or last:lower():match("^camwow")
            or (last:find("%d") and not last:find("-",1,true)) then
            return Z.Key(first),first.."-"..last
        end
        first=first.." "..last
    end
    return Z.Key(first),first
end

function Z.UnitKey(unit)
    return (Z.UnitIdentity(unit))
end

function Z.GroupUnit(key)
    if not key or key == Z.me then return end
    local raid = IsInRaid and Z.Public(IsInRaid())
    local n = GetNumGroupMembers and Z.Public(GetNumGroupMembers()) or 0
    for i=1,math.min(n,raid and 40 or 4) do
        local unit = (raid and "raid" or "party")..i
        if Z.UnitKey(unit) == key then return unit end
    end
end

function Z.Faction()
    local f = Z.Public(UnitFactionGroup("player"))
    return f == "Alliance" and "A" or f == "Horde" and "H" or ""
end

Z.worldNames = {"Automatic", "EU PvE", "EU PvP", "EU RP", "EU RP-PvP", "EU Hardcore",
    "US PvE", "US PvP", "US RP", "US RP-PvP", "US Hardcore", "All realms"}

-- Forever can return an empty realm name. Only use confirmed server IDs from
-- the local player's GUID. Adjacent IDs can belong to different rulesets.
local nodeWorld = {
    [6794]="F", [6796]="F", [6797]="F", [6921]="F", [6923]="F", [6925]="F", [6929]="F", [6931]="F", [6933]="F",
    [6798]="G", [6800]="G", [6801]="G", [6922]="G", [6924]="G", [6926]="G", [6930]="G", [6932]="G", [6934]="G",
    [6928]="H", [7055]="H", [6927]="I", [6935]="I",
    [6841]="A", [6855]="A", [6937]="A", [6939]="A", [6941]="A", [6945]="A", [6947]="A", [6949]="A",
    [6842]="B", [6856]="B", [6938]="B", [6940]="B", [6942]="B", [6946]="B", [6948]="B", [6950]="B",
    [6943]="D", [6951]="D",
}

-- Accept both "CAMWOW US1 Realm 1 PvE" and the compact realm suffix.
-- A surname or an incomplete realm label must not select a ruleset.
local rulesets = { PVE=1, NORMAL=1, PVP=2, RP=3, RPPVP=4, HC=5, HARDCORE=5 }
function Z.DetectWorld(realm)
    if type(Z.Public(realm)) ~= "string" or #realm > 96 then return "" end
    local name = realm:upper():gsub("[%s%-%._()]", ""):gsub("^CAMWOW", ""):gsub("^FOREVER", "")
    local region, rule = name:match("^(%a%a)%d*(.*)$")
    if region ~= "EU" and region ~= "US" then return "" end
    rule = rule:gsub("^REALM%d+", ""):gsub("^ROLEPLAY", "RP")
    local n = rulesets[rule]
    return n and string.char((region=="US" and 69 or 64) + n) or ""
end

local function readRealm(api, unit)
    if type(api) ~= "function" then return "" end
    local ok, name, realm
    if unit then
        ok, name, realm = pcall(api, unit)
        name = realm
    else
        ok, name = pcall(api)
    end
    if ok and type(Z.Public(name))=="string" and #name<=96 and not name:find("[%c|]") then return name end
    return ""
end

function Z.RefreshRealm()
    Z.localRealm = readRealm(GetNormalizedRealmName)
    local world, source = Z.DetectWorld(readRealm(GetRealmName)), "realm name"
    if world == "" then world, source = Z.DetectWorld(Z.localRealm), "normalized name" end
    if world == "" then world, source = Z.DetectWorld(readRealm(UnitFullName, "player")), "unit realm" end
    if world == "" then world, source = nodeWorld[Z.ServerID()] or "", "server ID" end
    if world == "" then world, source = Z.DirectoryWorld(Z.ServerID()) or "", "helper server ID" end
    if world == "" then source = "unknown" end
    local changed=Z.autoWorld~=world
    Z.autoWorld, Z.realmSource = world, source
    if changed then
        if Z.myFaction and Z.char.world==1 then Z.ResetDirectoryRoute() end
        Z.Changed()
        if Z.ui and Z.ui.guide then Z.ui.RefreshGuide() end
    end
end

function Z.World()
    local choice = Z.char.world
    if choice == 1 then return Z.autoWorld end
    return choice < 12 and string.char(63 + choice) or ""
end

function Z.WorldLabel()
    local world=Z.World()
    return world~="" and Z.worldNames[world:byte()-63] or (Z.char.world==12 and "All realms" or "Realm unknown")
end

function Z.Init()
    ZuberDB = type(ZuberDB) == "table" and ZuberDB or {}
    ZuberCharacter = type(ZuberCharacter) == "table" and ZuberCharacter or {}
    local db, char = ZuberDB, ZuberCharacter
    Z.db, Z.char = db, char
    -- Detect an upgrade before seeding any settings. An explicit false
    -- for map pins is a saved preference and must survive every login.
    if db.setupDone==nil then db.setupDone=next(db)~=nil or next(char)~=nil end
    if db.mapPins==nil then db.mapPins=true end
    db.showAll=nil
    if db.lowestMatch==nil then db.lowestMatch=true end
    if db.popular==nil then db.popular=true end
    db.scale = math.max(.75, math.min(1.3, tonumber(db.scale) or 1))
    db.largeText = db.largeText==true
    db.shoutouts = db.shoutouts==true
    db.angle = tonumber(db.angle) or 205
    if not db.sortVersion and db.sort == 4 then db.sort = 6 end
    db.sortVersion = 2
    if not Z.sortNames[db.sort] then db.sort = 4 end
    char.stars = type(char.stars) == "table" and char.stars or {}
    char.world = Z.worldNames[char.world] and char.world or 1
    if type(char.fareLimit)~="number" or char.fareLimit<0 or char.fareLimit>99999999
        or math.floor(char.fareLimit)~=char.fareLimit then char.fareLimit=nil end
    if char.autoInvite == nil then char.autoInvite = true end
    db.pass = type(db.pass) == "table" and db.pass or {}
    db.pass.count = math.max(0,math.floor(tonumber(db.pass.count) or 0))
    db.pass.history = type(db.pass.history) == "table" and db.pass.history or {}
    Z.InitPassport()
    Z.InitDirectory()
    Z.RefreshRealm()
    Z.me = Z.UnitKey("player") or ""
    Z.myFaction = Z.Faction()
    Z.InitRatings()
    Z.InitRoute()
    Z.InitStops()
end

function Z.Changed()
    -- An immediate paint can run before the shared one-second tick.
    -- Identify the data it saw without clearing another view's dirty flag.
    Z.viewRevision = (Z.viewRevision or 0) + 1
    Z.dirty = true
end

function Z.Notify(msg)
    print("|cff66f6d9Zuber|r  " .. msg)
    Z.Changed()
end

function Z.Cost(copper)
    if copper == 0 then return "Free" end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    return Z.Trim((g > 0 and g .. "g " or "") .. (s > 0 and s .. "s " or "") .. (c > 0 and c .. "c" or ""))
end

-- Parse money as digits so rounding cannot turn a rider's cap into an
-- unexpectedly large fare. One decimal gold input has four copper places.
function Z.ParseGold(text)
    if type(text)~="string" then return end
    local value=Z.Trim(text)
    local g,frac=value:match("^(%d*)%.(%d+)$")
    if not g then g,frac=value:match("^(%d+)$"),"" end
    if not g or #frac>4 or #g>4 then return end
    return (tonumber(g) or 0)*10000+tonumber((frac.."0000"):sub(1,4))
end

function Z.GoldInput(copper)
    if not copper then return "" end
    return (string.format("%d.%04d",math.floor(copper/10000),copper%10000):gsub("0+$",""):gsub("%.$",""))
end

function Z.Age(sec)
    if sec < 60 then return math.max(0, math.floor(sec)) .. "s" end
    return math.floor(sec / 60) .. "m"
end

function Z.Id(n)
    local s = ""
    for i = 1, n do
        local b = math.random(0, 51)
        s = s .. string.char(b < 26 and 65 + b or 71 + b)
    end
    return s
end

function Z.Number(s, low, high)
    if type(s) ~= "string" or #s > 10 or not s:match("^%d+$") then return end
    local n = tonumber(s)
    if n and n >= low and n <= high then return n end
end

local kinds = { D=true, X=true, Q=true, R=true, A=true, N=true, C=true, P=true, S=true, T=true,
    H=true,V=true,Y=true,L=true,M=true,K=true,J=true }
local function plain(s)
    return type(s) == "string" and not s:find("[%c|~]")
end
function Z.Encode(kind, ...)
    if not kinds[kind] then return end
    local parts = {kind, "1"}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        local s = v == nil and "" or tostring(v)
        if not plain(s) or #s > 60 then return end
        parts[i + 2] = s
    end
    local body = table.concat(parts, "~")
    if #body <= 255 then return body end
end

function Z.Decode(body)
    if type(body) ~= "string" or #body > 255 or body:find("[%c|]") then return end
    local kind = body:sub(1, 1)
    if not kinds[kind] or body:sub(2, 3) ~= "~1" or (#body > 3 and body:sub(4, 4) ~= "~") then return end
    local f = {}
    if #body > 3 then
        for v in (body:sub(5) .. "~"):gmatch("([^~]*)~") do
            if #f >= 40 then return end
            f[#f + 1] = v
        end
    end
    return kind, f
end
