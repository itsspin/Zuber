local _, Z = ...

-- Index the local guide once. Names received over chat never grow these tables.
local names, index, maps, codes = {}, {}, {}, {}
Z.Places = names

-- The game uses UTF-8. Lua 5.1 lower() alone leaves accented capitals
-- unchanged, so fold common marks in search keys only, never in wire names.
local fold={}
for plain,letters in pairs({
    a="ÀÁÂÃÄÅàáâãäå",ae="Ææ",c="Çç",e="ÈÉÊËèéêë",i="ÌÍÎÏìíîï",n="Ññ",
    o="ÒÓÔÕÖØòóôõöø",oe="Œœ",s="Šš",ss="ßẞ",u="ÙÚÛÜùúûü",y="ÝŸýÿ",z="Žž",
    [""]="’‘´̧̀́̂̃̈",
}) do
    for ch in letters:gmatch("[\194-\244][\128-\191]*") do fold[ch]=plain end
end
local cyrillic=("абвгдеёжзийклмнопрстуфхцчшщъыьэюя"):gmatch("[\194-\244][\128-\191]*")
for upper in ("АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"):gmatch("[\194-\244][\128-\191]*") do
    fold[upper]=cyrillic()
end

local function key(s)
    if s:find("[\128-\255]") then
        s=s:gsub("[\194-\244][\128-\191]*",fold):gsub("[A-Z]",string.lower)
    else s=s:lower() end
    return (s:gsub("[ \t\r\n':%-]", ""))
end

-- The numeric code identifies a stop in compact listings. It is independent
-- of both the UI map ID and the order of destinations in the picker.
local function add(name, category, region, code, aliases, related)
    if type(region) == "number" then region = maps[region] end
    names[#names + 1] = name
    if code then codes[code] = name end
    local record = { name, region, category }
    index[key(name)] = record
    local search = { name, key(name), region, key(region), related or "" }
    for alias in (aliases or ""):gmatch("[^,]+") do
        index[key(alias)] = record
        search[#search + 1] = alias
    end
    record[4] = table.concat(search, " "):lower()
end

local function map(id, name, region, code, aliases, category)
    maps[id] = name
    add(name, category or "Zone", region, code, aliases)
end

local east, west = "Eastern Kingdoms", "Kalimdor"
map(1416, "Alterac Mountains", east, nil, "alterac")
map(1417, "Arathi Highlands", east, 75, "arathi")
map(1418, "Badlands", east, 72)
map(1419, "Blasted Lands", east, 74)
map(1420, "Tirisfal Glades", east, 77, "tirisfal")
map(1421, "Silverpine Forest", east, 78, "silverpine")
map(1422, "Western Plaguelands", east, 69, "wpl")
map(1423, "Eastern Plaguelands", east, 68, "epl")
map(1424, "Hillsbrad Foothills", east, 67, "hillsbrad")
map(1425, "The Hinterlands", east, 76, "hinterlands")
map(1426, "Dun Morogh", east)
map(1427, "Searing Gorge", east, 71, "sg")
map(1428, "Burning Steppes", east, 70)
map(1429, "Elwynn Forest", east, nil, "elwynn")
map(1430, "Deadwind Pass", east, nil, "deadwind")
map(1431, "Duskwood", east)
map(1432, "Loch Modan", east)
map(1433, "Redridge Mountains", east, nil, "redridge")
map(1434, "Stranglethorn Vale", east, 66, "stv,stranglethorn")
map(1435, "Swamp of Sorrows", east, 73, "sos")
map(1436, "Westfall", east)
map(1437, "Wetlands", east, nil, "the wetlands")
map(2548, "The Riverglades", east, nil, "riverglades")

map(1411, "Durotar", west)
map(1412, "Mulgore", west)
map(1413, "The Barrens", west, 53, "barrens")
map(1438, "Teldrassil", west)
map(1439, "Darkshore", west)
map(1440, "Ashenvale", west, 62)
map(1441, "Thousand Needles", west, 60, "1k needles,1k,thousand")
map(1442, "Stonetalon Mountains", west, 61, "stonetalon")
map(1443, "Desolace", west, 58)
map(1444, "Feralas", west, 57)
map(1445, "Dustwallow Marsh", west, 59, "dustwallow")
map(1446, "Tanaris", west, 54)
map(1447, "Azshara", west, 65)
map(1448, "Felwood", west, 64)
map(1449, "Un'Goro Crater", west, 63, "ungoro,un'goro")
map(1450, "Moonglade", west)
map(1451, "Silithus", west, 56)
map(1452, "Winterspring", west, 55, "ws")
map(2482, "Mount Hyjal", west, 79, "hyjal,mt hyjal")
map(2521, "Zephras Isle", "Forever", nil, "zephras")
map(2652, "Shen'dralas", "Forever", nil, "shen dralas")

map(1453, "Stormwind", 1429, 4, "sw,stormwind city", "City")
map(1454, "Orgrimmar", 1411, 2, "org,og,orgri,orgrimar", "City")
map(1455, "Ironforge", 1426, 5, "if,iron forge", "City")
map(1456, "Thunder Bluff", 1412, 3, "tb", "City")
map(1457, "Darnassus", 1438, 6, "darn,darnass", "City")
map(1458, "Undercity", 1420, 1, "uc,the undercity,ucity,undercit,undercty,undrcity", "City")

add("Auberdine", "City", 1439, 23)
add("Booty Bay", "City", 1434, 24, "bb,booty")
add("Brackenwall Village", "City", 1445, 14, "brackenwall")
add("Camp Mojache", "City", 1444, 12, "mojache")
add("Cenarion Hold", "City", 1451, 11, "ch")
add("Crossroads", "City", 1413, 8, "xr,xroads,the crossroads")
add("Everlook", "City", 1452, 10)
add("Feathermoon Stronghold", "City", 1444, 13, "feathermoon")
add("Freewind Post", "City", 1441, 19, "freewind")
add("Gadgetzan", "City", 1446, 9, "gadget,gz,gadgetzen")
add("Grom'gol", "City", 1434, 25, "grom'gol base camp,gg")
add("Hammerfall", "City", 1417, 31)
add("Kargath", "City", 1418, 29)
add("Light's Hope Chapel", "City", 1423, 28, "lhc,lights hope,light hope,light hope chapel,lh,chapel")
add("Marshal's Refuge", "City", 1449, 20, "marshals")
add("Menethil Harbor", "City", 1437, 34, "menethil,menethil harbour")
add("Nighthaven", "City", 1450, 21)
add("Powderfuse Port", "City", 2548, nil, "powderfuse")
add("Ratchet", "City", 1413, 7, "rachet")
add("Revantusk Village", "City", 1425, 32, "revantusk")
add("Shadowprey Village", "City", 1443, 18, "shadowprey")
add("Southshore", "City", 1424, 27, "ss")
add("Splintertree Post", "City", 1440, 16, "splintertree")
add("Stonard", "City", 1435, 30)
add("Sun Rock Retreat", "City", 1442, 17, "sun rock")
add("Tarren Mill", "City", 1424, 26, "tm")
add("Theramore", "City", 1445, 15, "theramore isle")
add("Thorium Point", "City", 1427, 33, "tp")
add("Valanaar", "City", 2521)
add("Valormok", "City", 1447, 22)

-- Related search terms never resolve as exact names. For instance, DM can
-- mean two different dungeons, and BRM covers several separate entrances.
add("Blackrock Mountain", "Zone", east, 35, "brm", "brd ubrs lbrs bwl mc searing gorge burning steppes")
add("Blackfathom Deeps", "Dungeon", 1440, 49, "bfd")
add("Blackrock Depths", "Dungeon", "Blackrock Mountain", nil, "brd", "brm")
add("Dire Maul", "Dungeon", 1444, 37, nil, "dm dme dmw dmn tribute")
add("Dire Maul East", "Dungeon", 1444, nil, "dme,dm east")
add("Dire Maul West", "Dungeon", 1444, nil, "dmw,dm west")
add("Dire Maul North", "Dungeon", 1444, nil, "dmn,dmt,dm north,dm tribute,dire maul tribute")
add("Gnomeregan", "Dungeon", 1426, 48, "gnomer,gnomeregon")
add("Lower Blackrock Spire", "Dungeon", "Blackrock Mountain", nil, "lbrs", "brm")
add("Maraudon", "Dungeon", 1443, 38, "mara")
add("Ragefire Chasm", "Dungeon", 1454, nil, "rfc,ragefire")
add("Razorfen Downs", "Dungeon", 1413, 41, "rfd")
add("Razorfen Kraul", "Dungeon", 1413, 40, "rfk")
add("Scarlet Monastery", "Dungeon", 1420, 39, "sm", "sm gy sm lib sm arm sm cath")
add("Scholomance", "Dungeon", 1422, 44, "scholo")
add("Shadowfang Keep", "Dungeon", 1421, 47, "sfk,shadowfang")
add("Stormwind Stockade", "Dungeon", 1453, nil, "stocks,stockades,the stockade,stormwind stockades")
add("Stratholme", "Dungeon", 1423, 43, "strat", "strat live strat ud")
add("Stratholme Main Gate", "Dungeon", 1423, nil, "strat live,strat main,strat main gate,stratholme live")
add("Stratholme Service Gate", "Dungeon", 1423, nil, "strat ud,strat undead,stratholme ud,stratholme undead,strat service,stratholme service entrance")
add("Sunken Temple", "Dungeon", 1435, 46, "st,temple of atal'hakkar")
add("The Deadmines", "Dungeon", 1436, nil, "vc,deadmines,dead mines", "dm van cleef")
add("Uldaman", "Dungeon", 1418, 45, "ulda")
add("Upper Blackrock Spire", "Dungeon", "Blackrock Mountain", nil, "ubrs", "brm")
add("Wailing Caverns", "Dungeon", 1413, 42, "wc")
add("Zul'Farrak", "Dungeon", 1446, 36, "zf,zul farrak")

add("Alcaz Prison", "Dungeon", 1445, nil, "alcaz")
add("Blackmaw Hold", "Dungeon", 1447, nil, "blackmaw,bmh")
add("City of Dalaran", "Dungeon", 1416, nil, "dalaran,dala")
add("Excavation Site: Wetlands", "Dungeon", 1437, nil, "excavation site")
add("Krol'dok Stronghold", "Dungeon", 2548, nil, "krol'dok,kds")
add("Ruins of Lordaeron", "Dungeon", 1420, nil, "rol")
add("The Drowned City", "Dungeon", 1434, nil, "drowned city,tdc")
add("The Hall of Thanes", "Dungeon", 1455, nil, "hall of thanes")
add("The Shaper's Terrace", "Dungeon", 1449, nil, "shaper's terrace")

add("Ahn'Qiraj", "Raid", 1451, 52, "aq", "aq20 aq40")
add("Blackwing Lair", "Raid", "Blackrock Mountain", nil, "bwl", "brm")
add("Molten Core", "Raid", "Blackrock Mountain", nil, "mc", "brm")
add("Naxxramas", "Raid", 1423, nil, "naxx,nax")
add("Onyxia's Lair", "Raid", 1445, 51, "ony,onyxia")
add("Ruins of Ahn'Qiraj", "Raid", 1451, nil, "aq20")
add("Temple of Ahn'Qiraj", "Raid", 1451, nil, "aq40")
add("Zul'Gurub", "Raid", 1434, 50, "zg,zul gurub")
-- An entrance is an explicit driver claim. The short name travels as an
-- ordinary destination so older clients can quote and book it unchanged.
Z.doors={}
local function entrance(dest,label,area,zone)
    local record=index[key(dest)]
    index[key(label)]=record
    record[4]=record[4].." "..label:lower()
    Z.doors[dest]={label=label,area=area,zone=zone}
end
entrance("Blackrock Depths","BRD entrance","Blackrock Mountain")
entrance("Upper Blackrock Spire","UBRS entrance","Blackrock Mountain")
entrance("Lower Blackrock Spire","LBRS entrance","Blackrock Mountain")
entrance("Molten Core","MC entrance","Blackrock Mountain")
entrance("Blackwing Lair","BWL entrance","Blackrock Mountain")
entrance("Dire Maul East","DM East entrance","Dire Maul","Feralas")
entrance("Dire Maul North","DM North entrance","Dire Maul","Feralas")
entrance("Dire Maul West","DM West entrance","Dire Maul","Feralas")
entrance("Stratholme Main Gate","Strat Live entrance","Stratholme","Eastern Plaguelands")
entrance("Stratholme Service Gate","Strat UD entrance","Stratholme","Eastern Plaguelands")

function Z.AtDoor(dest,wire)
    local door=Z.doors[dest]
    return door and door.label==wire or nil
end

function Z.ExactStop(d,place)
    return d.dest==place and (not Z.doors[place] or d.door)
end

function Z.NearStop(d,place)
    local door=Z.doors[place]
    return door and (d.dest==door.area or d.dest==door.zone)
end

table.sort(names)
local normalized={}
for i,name in ipairs(names) do normalized[i]=key(name) end

-- Read names for known map IDs once, on demand. A duplicate, an ambiguous
-- abbreviation or a translation matching an existing stop cannot replace it.
local localized
local function localNames()
    if localized then return end
    localized={}
    if not C_Map or not C_Map.GetMapInfo then return end
    for id,place in pairs(maps) do
        local ok,info=pcall(C_Map.GetMapInfo,id)
        if ok and type(Z.Public(info))=="table" and Z.Public(info.mapID)==id then
            local label=Z.Public(info.name)
            if type(label)=="string" and #label<=96 and not label:find("[|~%z\1-\31\127]") then
                local k=key(label)
                if #k>=3 and k~="unknown" and not index[k] then
                    if localized[k]==nil then localized[k]=index[key(place)] else localized[k]=false end
                end
            end
        end
    end
end

local function resolve(name,k)
    if index[k] then return index[k] end
    -- Compact stop codes are case-sensitive. Explicit map IDs and codes
    -- identify only the guide stop, never a specific door in its vicinity.
    local id=k:match("^map(%d+)$")
    if id or name:sub(1,1)=="#" then
        local place=id and maps[tonumber(id)] or Z.PlaceCode(name)
        return place and index[key(place)]
    end
    if #k<3 then return end
    localNames()
    return localized[k]
end

function Z.PlaceAlias(name)
    if type(name)~="string" or name=="" then return end
    local record=resolve(name,key(name))
    if record then return record[1] end
end

function Z.PlaceInfo(name)
    if type(name) ~= "string" then name = "" end
    local entry = resolve(name,key(name))
    if entry then return entry[1], entry[2], entry[3], entry[4] end
    return name, "", "Other", name:lower()
end

function Z.MapName(mapID)
    return maps[tonumber(mapID)]
end

-- Only destinations from the local guide may leave the search box. Never
-- transmit free text, player searches, or an ambiguous partial match.
function Z.ScanPlace(input)
    if type(input)~="string" then return end
    local query=key(input)
    local exact=resolve(input,query)
    if exact then return exact[1] end
    if #query<3 then return end
    local match
    for i,name in ipairs(names) do
        if normalized[i]:find(query,1,true)==1 then
            if match then return end
            match=name
        end
    end
    for label,entry in pairs(localized or {}) do
        if label:find(query,1,true)==1 then
            if not entry or match and match~=entry[1] then return end
            match=entry[1]
        end
    end
    return match
end

local digits = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
function Z.PlaceCode(code)
    if type(code) == "number" then return codes[code] end
    if type(code) ~= "string" or #code ~= 3 or code:sub(1, 1) ~= "#" then return nil end
    local hi = digits:find(code:sub(2, 2), 1, true)
    local lo = digits:find(code:sub(3, 3), 1, true)
    if hi and lo then return codes[(hi - 1) * 62 + lo - 1] end
end
