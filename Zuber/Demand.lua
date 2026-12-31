local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack

-- Schematic regions, never map or rider coordinates. Dungeon wings and
-- cities inherit their parent zone from the local destination guide.
local regions={
    {"North","North Kalimdor",96,80,"Teldrassil|Darkshore|Ashenvale|Azshara|Felwood|Moonglade|Winterspring|Mount Hyjal"},
    {"Central","Central Kalimdor",116,184,"Durotar|The Barrens|Mulgore|Desolace|Stonetalon Mountains|Dustwallow Marsh"},
    {"South","South Kalimdor",90,286,"Tanaris|Silithus|Un'Goro Crater|Feralas|Thousand Needles"},
    {"North","North Eastern Kingdoms",319,64,"Tirisfal Glades|The Riverglades|Silverpine Forest|Eastern Plaguelands|Western Plaguelands|Hillsbrad Foothills|The Hinterlands|Arathi Highlands|Alterac Mountains"},
    {"Central","Central Eastern Kingdoms",345,140,"Dun Morogh|Wetlands|Loch Modan|Badlands"},
    {"Blackrock","Blackrock",294,218,"Blackrock Mountain|Searing Gorge|Burning Steppes"},
    {"South","South Eastern Kingdoms",342,295,"Elwynn Forest|Duskwood|Deadwind Pass|Westfall|Stranglethorn Vale|Swamp of Sorrows|Blasted Lands|Redridge Mountains"},
    {"Forever","Forever",212,132,"Forever"},
}
local groups={}
for i,area in ipairs(regions) do
    for zone in area[5]:gmatch("[^|]+") do groups[zone]=i end
end

function Z.DemandRegion(dest)
    local name,zone=Z.PlaceInfo(dest)
    return groups[name] or groups[zone] or groups[select(2,Z.PlaceInfo(zone))]
end

local function group()
    return {rows={},calls=0,open=0,gaps=0,queue=0}
end

local function append(g,s)
    g.rows[#g.rows+1]=s
    g.calls,g.open,g.queue=g.calls+s.calls,g.open+s.open,g.queue+s.queue
    if s.gap then g.gaps=g.gaps+1 end
end

local function better(a,b)
    -- Calls and the reported line can include the same riders. Do not
    -- sum them, infer interest from price or promote a quiet empty group.
    if a.gap~=b.gap then return a.gap end
    if a.interest~=b.interest then return a.interest>b.interest end
    if a.calls~=b.calls then return a.calls>b.calls end
    if a.paid~=b.paid then return a.paid>b.paid end
    if a.open~=b.open then return a.open<b.open end
    return a.dest<b.dest
end

local prior,snapshot
function Z.Demand()
    local source=Z.Scout()
    if source==prior then return snapshot end
    local board={index={},groups={[0]=group()}}
    for i=1,#regions do board.groups[i]=group() end
    for _,spot in ipairs(source.rows) do
        local dest=spot.dest
        local market=Z.Market(dest)
        local m=market.exact or market
        local n=spot.receipts and #spot.receipts or 0
        if spot.calls>0 or m.count>0 or n>0 then
            local area=Z.DemandRegion(dest)
            local s={dest=dest,region=area,category=spot.category,calls=spot.calls,queue=m.queue,
                open=m.open,busy=m.busy,count=m.count,median=m.median,low=m.low,high=m.high,paid=n}
            if n>0 then
                local prices={}
                for i,v in ipairs(spot.receipts) do prices[i]=v end
                table.sort(prices)
                s.past=math.floor((prices[math.floor((n+1)/2)]+prices[math.floor((n+2)/2)])/2+.5)
            end
            s.gap=s.calls>0 and s.open==0
            s.interest=math.max(s.calls,math.min(8,s.queue)/2)/(1+s.open)
            board.index[dest]=s
            append(board.groups[0],s)
            if area then append(board.groups[area],s) end
        end
    end
    for _,g in pairs(board.groups) do table.sort(g.rows,better) end
    prior,snapshot=source,board
    return board
end

local p,region,page,selected
local perPage=3
local function calls(n)
    return n..(n==1 and " call" or " calls")
end
local function openDrivers(n)
    return n..(n==1 and " open driver" or " open drivers")
end

local function selectRegion(id)
    region,page,selected=region==id and 0 or id,1,nil
    W.ClearAlert()
    W.Draw()
    W.FadeIn(p.side)
end

function W.DemandPage(delta)
    local target=math.max(1,math.min(p.pages,page+delta))
    if page==target then return end
    page,selected=target,nil
    W.ClearAlert()
    W.Draw()
    W.FadeIn(p.side)
end

local function choose(b)
    local down=b.down
    b.down=nil
    local board=Z.Demand()
    local s=board.index[b.dest]
    if not s or (down and (down.name~=b.dest or down.world~=Z.MarketWorld()))
        or (region~=0 and region~=s.region) then
        W.Draw()
        return W.Alert("The map changed. Choose a stop again.")
    end
    selected=b.dest
    W.ClearAlert()
    W.Draw()
end

local function track(b)
    local down=b.down
    b.down=nil
    local pin=Z.TrackedSpot()
    local name=b.dest
    if not name or not Z.Demand().index[name] or (down and
        (down.name~=name or down.world~=Z.MarketWorld() or down.pin~=pin)) then
        W.Draw()
        return W.Alert("That stop changed. Check the map before tracking.")
    end
    if pin==name then Z.TrackSpot(nil)
    elseif not Z.TrackSpot(name) then return W.Alert("Check your realm before tracking.") end
    W.Draw()
    W.Alert(pin==name and "Tracking cleared." or "Tracking "..name..". "..(Z.Public(select(2,UnitClass("player")))=="WARLOCK"
        and "Turn on driver alerts in Scout spots." or "Your current listing is unchanged."))
end

local function remember(b)
    b.down={name=b.dest,world=Z.MarketWorld(),pin=Z.TrackedSpot()}
end

local function marker(area,i)
    local b=W.At(CreateFrame("Button",nil,p.map),p.map,area[3]-49,area[4]-20,98,63)
    b:SetScript("OnClick",function() selectRegion(i) end)
    b.ring=pic(b,"Dot",26,-2,46,46,C.mint)
    pic(b,"Dot",28,0,42,42,{.055,.105,.18})
    pic(b,"Icon",28,0,42,42)
    b.count=text(b,"",27,0,44,42,16,C.white,true,"CENTER")
    pic(b,"Field",2,41,94,21)
    b.name=text(b,area[1],0,40,98,22,12,C.white,true,"CENTER")
    b:SetScript("OnEnter",function() b.ring:Show() end)
    b:SetScript("OnLeave",function() b.ring:SetShown(region==i) end)
    W.Tip(b)
    return b
end

local function row(i)
    local b=button(p.side,11,45+(i-1)*56,294,51,"",nil,choose,"Spot")
    b:HookScript("OnMouseDown",remember)
    b.scene=pic(b,"Town",10,9,48,33)
    b.title=text(b,"",68,4,213,23,14,C.white,true)
    b.signals=text(b,"",68,25,217,21,12,C.soft)
    W.Tip(b)
    return b
end

function W.BuildDemand(root)
    p=W.Group(root,0,0,800,616)
    W.demand=p
    p:Hide()
    text(p,"Demand map",27,79,249,40,28,C.white,true)
    p.all=button(p,280,83,131,34,"All regions",nil,function() selectRegion(0) end)
    p.back=button(p,420,83,142,34,"Scout spots","Prev",function() W.Show("market") end)
    p.scope=text(p,"",28,123,527,30,14,C.soft)
    p.map=W.Group(p,24,162,424,397)
    pic(p.map,"DemandAtlas",0,0,424,397,nil,"BACKGROUND")
    text(p.map,"KALIMDOR",11,8,174,22,12,C.soft,true,"CENTER")
    text(p.map,"EASTERN KINGDOMS",226,8,189,22,12,C.soft,true,"CENTER")
    p.markers={}
    for i,area in ipairs(regions) do p.markers[i]=marker(area,i) end
    pic(p.map,"Dot",17,372,8,8,C.gold)
    text(p.map,"Coverage gap",32,362,132,28,12,C.soft)
    pic(p.map,"Dot",166,372,8,8,C.mint)
    text(p.map,"Drivers open",181,362,110,28,12,C.soft)
    pic(p.map,"Dot",298,372,8,8,C.muted)
    text(p.map,"No calls",313,362,98,28,12,C.soft)
    local f=W.Group(p,460,162,316,397)
    p.side=f
    pic(f,"Sheet",0,0,316,397,nil,"BACKGROUND")
    p.area=text(f,"",15,7,182,32,15,C.white,true)
    p.prev=button(f,197,8,30,30,"","Prev",function() W.DemandPage(-1) end,"Icon")
    p.page=text(f,"",226,8,46,30,12,C.soft,true,"CENTER")
    p.next=button(f,273,8,30,30,"","Next",function() W.DemandPage(1) end,"Icon")
    p.items={}
    for i=1,perPage do p.items[i]=row(i) end
    p.detail=W.Group(f,0,212,316,185)
    local d=p.detail
    p.stop=text(d,"",17,3,284,26,15,C.mint,true)
    p.quote=text(d,"",17,30,285,24,12,C.soft)
    p.range=text(d,"",17,54,284,23,12,C.soft)
    p.history=text(d,"",17,78,284,23,12,C.soft)
    p.note=text(d,"",17,101,284,25,12,C.muted)
    p.track=button(d,15,135,125,36,"Track stop","Pin",track,"Primary",13)
    p.track:HookScript("OnMouseDown",remember)
    W.Tip(p.track,"Pin this stop in Scout and Drive for this session. Travel there before going live.")
    p.trend=W.TrendButton(d,145,136,85,"Trend","demand")
    p.drive=button(d,235,135,68,36,"Drive",nil,function() W.Show("drive") end)
    p.empty=W.Group(f,14,55,288,310)
    local empty=p.empty
    pic(empty,"StampSea",85,31,118,83)
    empty.title=text(empty,"",0,129,288,32,16,C.white,true,"CENTER")
    empty.hint=text(empty,"",10,161,268,59,13,C.soft,false,"CENTER")
    empty.hint:SetWordWrap(true)
    empty.check=button(empty,47,237,194,39,"Check listings","Refresh",W.Refresh)
    region,page=0,1
end

local function drawRegion(i,g)
    local b=p.markers[i]
    local tint=g.gaps>0 and C.gold or g.calls>0 and C.mint or C.muted
    b.count:SetText(g.calls)
    b.count:SetTextColor(unpack(tint))
    b.ring:SetVertexColor(unpack(tint))
    b.ring:SetShown(i==region or b:IsMouseOver())
    b.name:SetTextColor(unpack(i==region and C.white or tint))
    b.tip=regions[i][2].."\n"..calls(g.calls).." in 5 min   /   "..openDrivers(g.open)
        .."\n"..g.gaps..(g.gaps==1 and " stop" or " stops").." with calls and no open driver."
end

local function drawRow(b,s,pick)
    b:SetShown(s~=nil)
    if not s then b.dest=nil return end
    b.dest=s.dest
    b.scene:SetTexture(W.art..W.Scene(s))
    b.title:SetText(Z.doors[s.dest] and Z.doors[s.dest].label or s.dest)
    b.signals:SetText(calls(s.calls).."   /   "..s.open.." open"..(s.queue>0 and "   /   "..s.queue.." in line" or ""))
    b.signals:SetTextColor(unpack(s.gap and C.gold or s.calls>0 and C.mint or C.soft))
    b.style=pick and "SpotActive" or "Spot"
    W.Paint(b)
    b.tip=s.dest.."\n"..s.busy..(s.busy==1 and " busy driver." or " busy drivers.")
        .." Queues are self-reported and may include callers."
end

local function detail(s)
    local pin=Z.TrackedSpot()==s.dest
    p.stop:SetText(s.dest)
    p.quote:SetText(s.median and ("Asking median    "..Z.Cost(s.median).."   ("..s.count..")") or "No recent asking prices")
    p.range:SetText(s.low and (s.low==s.high and (s.count==1 and "Only one quote" or "All quotes agree")
        or "Range    "..Z.Cost(s.low).." to "..Z.Cost(s.high)) or "Check again when drivers post.")
    p.history:SetText(s.past and ("Your median    "..Z.Cost(s.past).."   ("..s.paid.." in 7d)") or "No personal fares in 7 days")
    p.note:SetText(s.gap and "Calls here, no other driver open." or s.calls>0 and "Riders may have found a driver."
        or s.queue>0 and "A line is reported. No recent calls." or "No direct calls in the last 5 minutes.")
    p.note:SetTextColor(unpack(s.gap and C.gold or C.muted))
    p.track.dest,p.trend.dest=s.dest,s.dest
    p.track.label:SetText(pin and "Untrack" or "Track stop")
    W.Paint(p.track,pin)
end

function W.OpenDemand()
    region,page,selected=0,1,nil
    W.Show("demand")
end

function W.DrawDemand()
    local board=Z.Demand()
    local world=Z.MarketWorld()
    local g=board.groups[region]
    local rows=g.rows
    p.pages=math.max(1,math.ceil(#rows/perPage))
    page=math.min(page,p.pages)
    if selected then
        local match=selected
        selected=nil
        for i,s in ipairs(rows) do
            if s.dest==match then selected=match page=math.ceil(i/perPage) break end
        end
    end
    local first=(page-1)*perPage+1
    local s=selected and board.index[selected] or rows[first]
    local place=region==0 and "All regions" or regions[region][2]
    W.Paint(p.all,region==0)
    p.scope:SetText(world~="" and (Z.worldNames[world:byte()-63].."    /    "..calls(g.calls).." in 5 min    /    "..openDrivers(g.open))
        or "Choose your realm in Settings to see local demand.")
    for i=1,#regions do drawRegion(i,board.groups[i]) end
    p.area:SetWidth(p.pages>1 and 182 or 286)
    p.area:SetText(region==0 and (g.calls>0 and "Best leads" or "Recent stops")
        or p.pages>1 and place:gsub("Eastern Kingdoms","EK") or place)
    p.page:SetShown(p.pages>1)
    p.page:SetText(page.."/"..p.pages)
    p.prev:SetShown(p.pages>1)
    p.next:SetShown(p.pages>1)
    W.Enable(p.prev,page>1)
    W.Enable(p.next,page<p.pages)
    for i,b in ipairs(p.items) do
        local entry=rows[first+i-1]
        drawRow(b,entry,entry==s)
    end
    p.detail:SetShown(s~=nil)
    p.empty:SetShown(s==nil)
    if s then detail(s)
    else
        p.empty.title:SetText(world=="" and "Realm unknown" or "No recent reports")
        p.empty.hint:SetText(world=="" and "Choose your realm in Settings."
            or "Calls and listings will appear here as riders and drivers check in.")
        W.Enable(p.empty.check,world~="" and not Z.ride and not Z.drive.active)
    end
    return "Distinct callers in 5 min. Other drivers' quotes in 2 min. Select a region to explore."
end
