local _, Z = ...
local W, C = Z.ui, Z.ui.c
local unpack = unpack or table.unpack

-- Each region has a postcard, a readable ink, an aura and a spark color.
local themes = {
    Fire   = {"StampFire",  {1,.70,.46},  {1,.36,.13},  {1,.87,.46}},
    Blight = {"StampBlight",{.72,1,.48},  {.53,1,.21},  {.34,1,.91}},
    Grove  = {"StampGrove", {.47,1,.82},  {.15,1,.68},  {.92,1,.57}},
    Frost  = {"StampFrost", {.66,.88,1},  {.38,.72,1},  {.86,.96,1}},
    Town   = {"StampTown",  {1,.76,.83},  {1,.45,.67},  {1,.84,.65}},
    Dune   = {"StampDune",  {1,.84,.45},  {1,.68,.16},  {1,.46,.32}},
    Sea    = {"StampSea",   {.39,.93,1},  {.15,.84,1},  {.52,1,.78}},
    Ruins  = {"StampRuins", {.83,.72,1},  {.67,.39,1},  {1,.64,.94}},
    Bastion= {"StampBastion",{1,.67,.46}, {1,.31,.14}, {1,.83,.43}},
    Crown  = {"StampCrown", {.67,.88,1},  {.23,.62,1},  {1,.84,.49}},
    Mesa   = {"StampMesa",  {1,.82,.55},  {1,.49,.32},  {1,.76,.92}},
    Moon   = {"StampMoon",  {.81,.74,1},  {.58,.38,1},  {.37,1,.92}},
}
local guide = {}
local function region(id,...)
    for i=1,select("#",...) do guide[select(i,...)]=themes[id] end
end
region("Blight","Undercity","Tirisfal Glades","Silverpine Forest","Eastern Plaguelands",
    "Western Plaguelands","Ruins of Lordaeron","Scholomance","Naxxramas","Stratholme","Felwood")
region("Blight","Stratholme Main Gate","Stratholme Service Gate")
region("Grove","Dire Maul","Nighthaven","Wailing Caverns","Camp Mojache","Splintertree Post",
    "Dire Maul East","Dire Maul North","Dire Maul West")
region("Dune","Silithus","Thousand Needles","Cenarion Hold","Durotar","The Barrens","Badlands","Freewind Post")
region("Fire","Blasted Lands","Blackwing Lair","Ragefire Chasm","Onyxia's Lair","Thorium Point")
region("Frost","Alterac Mountains","The Hall of Thanes","Mount Hyjal","Gnomeregan")
region("Sea","Auberdine","Ratchet","Powderfuse Port","The Drowned City","Zephras Isle","Blackfathom Deeps")
region("Bastion","Orgrimmar")
region("Crown","Stormwind")
region("Mesa","Thunder Bluff")
region("Moon","Darnassus")
for _,name in ipairs(Z.Places) do
    if not guide[name] then
        local _,_,category=Z.PlaceInfo(name)
        guide[name]=themes[W.SceneKey({dest=name,category=category})]
    end
end

function Z.ThemeFor(dest)
    return guide[dest] or guide[Z.PlaceInfo(dest)]
end

function W.ArrivalAccent(trip,d,arrived)
    local landed=not not arrived
    if trip.photoStop==d.dest and trip.photoCategory==d.category and trip.photoLanded==landed then return end
    trip.photoStop,trip.photoCategory,trip.photoLanded=d.dest,d.category,landed
    local theme=Z.ThemeFor(d.dest)
    trip.dest:SetTextColor(unpack(landed and theme and theme[2] or C.white))
    local art=theme and theme[1] or W.Scene(d)
    if landed then
        -- The illustrated scene becomes the passport stamp upon landing.
        trip.photo.landscape=nil
        trip.photo:SetTexCoord(0,1,0,1)
        trip.photo:SetTexture(W.art..art)
    else W.Landscape(trip.photo,art) end
end

local titles = {
    {1,"Wayfarer"}, {3,"Gate Hopper"}, {8,"Trailblazer"}, {20,"Portal Keeper"},
    {40,"Star Cartographer"}, {80,"Worldwalker"}, {#Z.Places,"Master of the Atlas"},
}
local stamps, count, revision = {},0,0
local function title()
    for i=#titles,1,-1 do
        if count>=titles[i][1] then return titles[i][2],titles[i+1] end
    end
    return nil,titles[1]
end

-- Only local, completed rides to stops in the guide can grow the collection.
-- Keep first-visit dates even after the 20 most recent receipts roll over.
local function save(name,at)
    if not guide[name] or type(at)~="number" or at<1 or at>4102444800 or at~=math.floor(at) then return end
    if stamps[name] then
        if at<stamps[name] then stamps[name]=at revision=revision+1 end
        return
    end
    stamps[name]=at
    count,revision=count+1,revision+1
    return true
end

function Z.InitPassport()
    local pass=Z.db.pass
    local old=type(pass.stamps)=="table" and pass.stamps or {}
    stamps,count,revision={},0,revision+1
    pass.stamps=stamps
    for _,name in ipairs(Z.Places) do save(name,old[name]) end
    for i=1,math.min(20,#pass.history) do
        local receipt=pass.history[i]
        if type(receipt)=="table" and type(receipt.name)=="string" and type(receipt.price)=="number" then
            save(Z.PlaceInfo(receipt.dest),receipt.at)
        end
    end
end

function Z.StampRide(receipt)
    local previous=title()
    if save(Z.PlaceInfo(receipt.dest),receipt.at) then
        local current=title()
        receipt.stamp=count
        if previous~=current then receipt.title=current end
        return true
    end
end

function Z.StampNote(receipt)
    if receipt and receipt.stamp then
        return receipt.title and ("New title   /   "..receipt.title) or ("Passport stamp #"..receipt.stamp)
    end
end

local featured={["Blackrock Mountain"]=1,Undercity=2,["Dire Maul"]=3,Ironforge=4,
    Stormwind=5,Gadgetzan=6,["Booty Bay"]=7,["Scarlet Monastery"]=8}
local ordered,sortedAt={},nil
local function recentFirst(a,b)
    local ta,tb=stamps[a] or 0,stamps[b] or 0
    if ta~=tb then return ta>tb end
    local fa,fb=featured[a] or 9,featured[b] or 9
    if fa~=fb then return fa<fb end
    return a<b
end

local album
local pageSize=8
local pages=math.ceil(#Z.Places/pageSize)
local function preview(card)
    if card.dest then Z.PreviewAura(card.dest) end
end

local function build()
    local p=W.Group(W.pass,0,0,800,616)
    album=p
    W.pass.album=p
    W.Text(p,"Passport",27,79,224,40,28,C.white,true)
    p.back=W.Button(p,303,83,147,34,"Back to Pass","Prev",W.ShowPass)
    p.sub=W.Text(p,"",28,123,480,30,14,C.soft)
    p.head=W.Text(p,"",27,174,242,35,18,C.white,true)
    p.nextTitle=W.Text(p,"",272,175,348,34,13,C.soft)
    p.prev=W.Button(p,629,176,32,32,"","Prev",function() W.PassPage(-1) end,"Icon")
    p.next=W.Button(p,743,176,32,32,"","Next",function() W.PassPage(1) end,"Icon")
    p.pages=W.Text(p,"",661,176,82,32,13,C.soft,true,"CENTER")
    p.cards={}
    for i=1,pageSize do
        local col,row=(i-1)%4,math.floor((i-1)/4)
        local card=W.Button(p,24+190*col,216+174*row,182,168,"",nil,preview,"Clear")
        card.scene=W.Pic(card,"StampTown",6,3,170,107)
        card.name=W.Text(card,"",2,110,178,33,13,C.white,true,"CENTER")
        card.name:SetWordWrap(true)
        card.date=W.Text(card,"",2,141,178,21,12,C.soft,false,"CENTER")
        W.Tip(card)
        p.cards[i]=card
    end
    p.page=1
end

function W.PassportTitle()
    return title()
end

function W.ShowPassport()
    if not W.window then W.Build() end
    if not album then build() end
    album.page=1
    W.pass.showAlbum=true
    W.Show("pass")
    W.FadeIn(album)
end

function W.PassportPage(delta)
    if not album then return end
    album.page=math.min(pages,math.max(1,album.page+delta))
    W.Draw()
end

function W.DrawPassport()
    if sortedAt~=revision then
        for i,name in ipairs(Z.Places) do ordered[i]=name end
        table.sort(ordered,recentFirst)
        sortedAt,album.page=revision,1
    end
    if album.revision~=revision or album.painted~=album.page then
        local current,goal=title()
        album.sub:SetText(count.." / "..#ordered.." stamps   /   Earn one for each new stop you visit.")
        album.head:SetText(current or "Destination stamps")
        album.nextTitle:SetText(goal and ("Next title   /   "..goal[2].." at "..goal[1]) or "All stamps collected")
        album.pages:SetText(album.page.."  /  "..pages)
        W.Enable(album.prev,album.page>1)
        W.Enable(album.next,album.page<pages)
        for i,card in ipairs(album.cards) do
            local name=ordered[(album.page-1)*pageSize+i]
            card.dest=name
            card:SetShown(name~=nil)
            if name then
                local theme,at=guide[name],stamps[name]
                card.scene:SetTexture(W.art..theme[1])
                card.scene:SetAlpha(at and 1 or .67)
                card.name:SetText(name)
                card.date:SetText(at and date("%b %d, %Y",at) or "Not visited")
                card.date:SetTextColor(unpack(at and theme[2] or C.muted))
                card.tip=name.."\n"..(at and "Stamp collected. " or "").."Click to preview the summon aura."
            end
        end
        album.revision,album.painted=revision,album.page
    end
    return "Click to preview an aura. Titles are cosmetic and only appear in Zuber."
end
