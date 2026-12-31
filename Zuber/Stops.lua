local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local guide,known={},{}
local categories={"For you","Cities","Dungeons","Raids","Zones","All","Pinned"}
local category={City=2,Dungeon=3,Raid=4,Zone=5}
local panel,mode,page,results,total,opening
local pageSize=8
local maxPins=12
local ordering,openOnly=1,false
local orders={"Suggested","Lowest fare","Most open","A to Z"}
local inventoryAt,revision,realm,fresh,viewer,reusing

-- The directory contains only canonical local stops. Advertising a custom
-- name cannot create a saved stop, a local search alias or a remote query.
for _,place in ipairs(Z.Places) do
    local _,region,kind,keys=Z.PlaceInfo(place)
    local stop={dest=place,region=region,category=kind,lower=place:lower(),keys=keys}
    known[place]=stop
    guide[#guide+1]=stop
end

local function clean(list,limit)
    local out,seen={},{}
    if type(list)=="table" then
        for i=1,limit do
            local v=list[i]
            if known[v] and not seen[v] then
                seen[v]=true
                out[#out+1]=v
            end
        end
    end
    return out
end

function Z.InitStops()
    local c=Z.char
    c.pinnedStops=clean(c.pinnedStops,maxPins)
    c.recentStops=clean(c.recentStops,8)
    c.suggestionsOff=c.suggestionsOff==true or nil
    Z.RefreshStopHistory()
end

local function find(list,place)
    for i,name in ipairs(list) do if name==place then return i end end
end

function Z.PinStop(place)
    if not known[place] then return nil,"Choose a destination in the guide." end
    local pins=Z.char.pinnedStops
    local i=find(pins,place)
    if i then table.remove(pins,i)
    elseif #pins>=maxPins then return nil,"You can pin 12 stops. Remove a pin first."
    else table.insert(pins,1,place) end
    Z.Changed()
    return true
end

-- Keep this character's recent stops separate from the account-wide pass.
function Z.RememberStop(r)
    if not r.receipt or not known[r.d.dest] then return end
    local recent=Z.char.recentStops
    local i=find(recent,r.d.dest)
    if i then table.remove(recent,i) end
    table.insert(recent,1,r.d.dest)
    if #recent>8 then recent[9]=nil end
    Z.RefreshStopHistory()
end

-- Pins affect the shortcuts alone. The order of drivers and their actual
-- prices are independent of any personal shortcut or pass level.
function W.HomeStops(places)
    local pins=Z.char.pinnedStops
    if W.ready or W.saved or W.search:GetText()~="" then return places end
    local suggested,reason
    if #pins<3 and not Z.ride and not Z.drive.active and not Z.db.freshOnly then
        suggested,reason=Z.SuggestedStop(true)
    end
    if not pins[1] and not suggested then return places end
    local out={}
    for i=1,math.min(3,#pins+(suggested and 1 or 0)) do
        local name=pins[i] or suggested
        local stop={dest=name,pinned=pins[i]~=nil,category=known[name].category,
            suggestion=name==suggested and reason or nil}
        for _,offer in ipairs(places) do
            if offer.dest==name then
                stop.low,stop.fresh,stop.total=offer.low,offer.fresh,offer.total
                stop.exact,stop.asking=offer.exact,offer.asking
                break
            end
        end
        out[i]=stop
    end
    if #out<3 then
        for _,offer in ipairs(places) do
            if offer.dest~=suggested and not find(pins,offer.dest) then out[#out+1]=offer end
            if #out==3 then break end
        end
    end
    return out
end

local function order(a,b)
    if a.exact~=b.exact then return a.exact end
    if ordering==2 and a.price~=b.price then return (a.price or math.huge)<(b.price or math.huge) end
    if ordering==3 and a.open~=b.open then return a.open>b.open end
    if ordering==4 then return a.dest<b.dest end
    if a.rank~=b.rank then return a.rank<b.rank end
    if a.open~=b.open then return a.open>b.open end
    return a.dest<b.dest
end
local horde={"Orgrimmar","Undercity","Thunder Bluff"}
local alliance={"Stormwind","Ironforge","Darnassus"}
local travel={"Blackrock Depths","Dire Maul","Stratholme","Gadgetzan","Booty Bay"}

-- A category change or keystroke reuses the same offer snapshot. Expire it
-- at the first possible change in availability even on a silent channel.
function W.StopsCurrent(now)
    return inventoryAt and now<inventoryAt and revision==Z.listRevision and realm==Z.World()
        and fresh==Z.db.freshOnly and viewer==Z.me
end
local function inventory(now)
    inventoryAt,revision,realm,fresh,viewer=math.huge,Z.listRevision,Z.World(),Z.db.freshOnly,Z.me
    for _,s in ipairs(guide) do
        s.open,s.price,s.busy,s.old,s.area=0,nil,nil,nil,nil
    end
    for _,d in pairs(Z.rows) do
        local s=known[d.dest]
        if s and d.key~=viewer and Z.Visible(d,now,realm) then
            inventoryAt=math.min(inventoryAt,d.expires)
            if d.intervals and d.seen+45>now then inventoryAt=math.min(inventoryAt,d.seen+45) end
            if d.seen+120>now then inventoryAt=math.min(inventoryAt,d.seen+120) end
            if d.directAt and d.directAt+90>now then inventoryAt=math.min(inventoryAt,d.directAt+90) end
            if d.checkAt and d.checkAt+8>now then inventoryAt=math.min(inventoryAt,d.checkAt+8) end
            if not Z.ExactStop(d,d.dest) then s.area=true
            elseif not Z.Available(d) then s.busy=true
            elseif Z.NeedsReply(d,now) then s.old=true
            else
                s.open=s.open+1
                s.price=math.min(d.price,s.price or d.price)
            end
        end
    end
end

local function redraw()
    reusing=not Z.dirty
    W.Draw()
    reusing=nil
end

local function refresh()
    local input=Z.Trim(panel.search:GetText())
    local q=input:lower()
    local target=Z.ScanPlace(input)
    local pins,recent=Z.char.pinnedStops,Z.char.recentStops
    local picks=mode==1 and q=="" and Z.StopSuggestions()
    local cities=Z.myFaction=="H" and horde or alliance
    local now=GetTime()
    if not reusing or Z.dirty or not W.StopsCurrent(now) then inventory(now) end
    local list=results or {}
    local n=0
    for _,s in ipairs(guide) do
        s.pin,s.last=find(pins,s.dest),find(recent,s.dest)
        local include=mode==6 or mode==category[s.category] or mode==7 and s.pin
        s.rank=0
        s.exact=s.dest==target
        s.pick=picks and picks[s.dest]
        if mode==1 then
            local home=find(cities,s.dest)
            local common=find(travel,s.dest)
            s.rank=s.pin or s.pick and s.pick.rank<=6 and 12+s.pick.rank
                or not Z.char.suggestionsOff and s.last and 20+s.last
                or s.open>0 and 40 or home and 50+home or common and 60+common
            include=s.rank~=nil
        end
        if q~="" then
            local exact=s.dest==target
            include=include and (exact or s.keys:find(q,1,true) or s.lower:find(q,1,true))
            if include then s.rank=exact and -2 or s.lower:sub(1,#q)==q and -1 or 0 end
        end
        if include and (not openOnly or s.open>0) then n=n+1 list[n]=s end
    end
    for i=#list,n+1,-1 do list[i]=nil end
    table.sort(list,order)
    results,total=list,math.max(1,math.ceil(n/pageSize))
    page=math.min(page,total)
end

local function choose(b,pin,mouse)
    local place=b.place
    local control=pin and b.pin or b
    local pressed=control.pressed
    control.pressed=nil
    if not place or not b:IsVisible() then return end
    if pressed and pressed~=place then return W.Alert("The stops moved. Select your destination again.") end
    if pin then
        local ok,why=Z.PinStop(place)
        if not ok then return W.Alert(why) end
        redraw()
        return W.Alert(find(Z.char.pinnedStops,place) and ("Pinned "..place.." to Ride.") or ("Unpinned "..place.."."))
    end
    if Z.ride then return W.Show("trip") end
    if mouse=="RightButton" then
        if Z.drive.active then return W.Alert("Finish your current shift before comparing rides.") end
        return W.OpenChoices(place,"stops",false)
    end
    W.SelectSpot(place,false,false,true)
end

-- Only the hovered stop gets a comparison. The same local matching rules
-- power Ride picks, including fare limits, ratings and exact entrances.
local function preview()
    local f=CreateFrame("Frame",nil,panel)
    f:Hide()
    f:SetFrameStrata("TOOLTIP")
    f:SetClampedToScreen(true)
    f:EnableMouse(false)
    f:SetSize(330,258)
    pic(f,"RallyPanel",0,0,330,258,nil,"BACKGROUND")
    f.title=text(f,"",17,9,296,31,18,C.white,true)
    f.image=pic(f,"StampTown",16,48,135,96)
    f.kind=text(f,"",165,48,152,22,13,C.soft,true)
    f.region=text(f,"",165,71,155,22,12,C.muted)
    f.number=text(f,"",165,98,150,21,13,C.mint,true)
    f.scope=text(f,"",165,120,151,20,12,C.soft)
    f.lines={}
    for i=1,2 do
        local top=151+(i-1)*33
        local line=W.Group(f,13,top,304,31)
        pic(line,"Tray",0,0,304,31,nil,"BACKGROUND")
        line.label=text(line,"",11,0,112,31,12,i==1 and C.mint or C.lilac,true)
        line.detail=text(line,"",119,0,94,31,12,C.soft)
        line.fare=text(line,"",207,0,85,31,12,C.gold,true,"RIGHT")
        f.lines[i]=line
    end
    f.reason=text(f,"",15,153,300,26,14,C.gold,true,"CENTER")
    f.note=text(f,"",15,179,300,32,12,C.soft,false,"CENTER")
    f.action=text(f,"",12,219,306,27,12,C.soft,true,"CENTER")
    panel.preview=f
    return f
end

local function quote(line,title,d)
    line:SetShown(d~=nil)
    if not d then return end
    line.label:SetText(title)
    line.detail:SetText(not d.queueKnown and "Line unknown" or d.queue==0 and "No queue" or d.queue.." ahead")
    W.StopLabel(line.fare,Z.Cost(d.price),12)
end

local function showPreview(b)
    local s=known[b.place]
    if not s or not b:IsVisible() then return end
    local f=panel.preview or preview()
    local name=s.dest
    local theme=Z.ThemeFor(name)
    local report=Z.RideChoices(name,false)
    local low=report.cheapest
    local other=report.line
    f.owner=b
    W.StopLabel(f.title,name,18)
    f.title:SetTextColor(unpack(theme[2]))
    W.Landscape(f.image,theme[1])
    f.kind:SetText(Z.doors[name] and "Entrance" or s.category)
    f.region:SetText(s.region and s.region~="" and s.region~=name and s.region or "Exact stop")
    f.number:SetText(report.open..(report.open==1 and " eligible ride" or " eligible rides"))
    f.scope:SetText(Z.WorldLabel())
    quote(f.lines[1],"Lowest fare",low)
    local compare=other and other~=low or false
    quote(f.lines[2],"Shortest line",compare and other or nil)
    f.reason:SetShown(not low)
    f.note:SetShown(not compare)
    if not low then
        f.reason:SetText(report.reason or "No fresh openings")
        f.note:SetText(s.area and "Nearby rides need a separate check." or "Check listings or set a ride alert.")
    elseif not compare then
        local estimate=Z.WaitText(low)
        f.note:SetText(estimate and ("Estimated wait   /   "..estimate)
            or other and report.open>1 and "The lowest fare also has the shortest line."
            or low.team and (low.team.." in crew   /   "..low.name) or low.name)
    end
    f.action:SetText(Z.drive.active and "Click to check listings" or "Click to scan    /    Right-click for ride picks")
    if not f:IsShown() or f.place~=name or f.leftSide~=b.leftSide then
        f.place=name
        f.leftSide=b.leftSide
        local win=W.window
        local scale=win:GetEffectiveScale()/UIParent:GetEffectiveScale()
        f:ClearAllPoints()
        if win:GetRight() and (win:GetRight()+342)*scale<=UIParent:GetWidth() then
            f:SetPoint("TOPLEFT",win,"TOPRIGHT",10,-148)
        elseif win:GetLeft() and win:GetLeft()>=342 then
            f:SetPoint("TOPRIGHT",win,"TOPLEFT",-10,-148)
        else
            -- On narrow screens cover only the opposite column.
            f:SetPoint("TOPLEFT",win,"TOPLEFT",b.leftSide and 426 or 43,-224)
        end
        f:Show()
        W.FadeIn(f)
    end
end

local function hidePreview(b)
    local f=panel.preview
    if f and f.owner==b then f.owner=nil f:Hide() end
end

function W.CloseStopPreview()
    if panel and panel.preview and panel.preview.owner then
        local b=panel.preview.owner
        b.bg:SetTexture(W.art.."Spot")
        hidePreview(b)
    end
end

local function card(index)
    local b=W.At(CreateFrame("Button",nil,panel),panel,24+(index-1)%2*382,218+math.floor((index-1)/2)*86,370,78)
    b.bg=pic(b,"Spot",0,0,370,78,nil,"BACKGROUND")
    b.image=pic(b,"StampGrove",6,5,96,68)
    b.placeName=text(b,"",114,7,212,24,15,C.white,true)
    b.info=text(b,"",114,30,244,19,12,C.muted)
    b.status=text(b,"",114,51,244,19,12,C.mint,true)
    b.pin=button(b,326,7,35,30,"","Star",function() choose(b,true) end,"Clear")
    b.pin:HookScript("OnMouseDown",function() b.pin.pressed=b.place end)
    b:SetScript("OnMouseDown",function() b.pressed=b.place end)
    b.leftSide=index%2==1
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnHide",function()
        b.pressed,b.pin.pressed=nil,nil
        b.bg:SetTexture(W.art.."Spot")
        hidePreview(b)
    end)
    b:SetScript("OnClick",function(_,mouse) choose(b,false,mouse) end)
    b:SetScript("OnEnter",function() b.bg:SetTexture(W.art.."SpotActive") showPreview(b) end)
    b:SetScript("OnLeave",function() b.bg:SetTexture(W.art.."Spot") hidePreview(b) end)
    W.Tip(b.pin)
    return b
end

function W.StopsPage(delta)
    local n=math.max(1,math.min(page+delta,total))
    if n~=page then page=n redraw() W.FadeIn(panel) end
end

function W.BuildStops(root)
    panel=W.Group(root,0,0,800,565)
    W.stops=panel
    panel:HookScript("OnHide",W.CloseStopPreview)
    panel:Hide()
    text(panel,"Explore",27,71,135,41,28,C.white,true)
    panel.count=text(panel,"",163,77,110,32,13,C.mint,true,"CENTER")
    panel.suggestions=button(panel,283,76,138,33,"Picks on","Signal",function()
        Z.char.suggestionsOff=not Z.char.suggestionsOff or nil
        page=1
        W.Draw()
        W.FadeIn(panel)
    end)
    W.Tip(panel.suggestions,"Suggest stops on Ride and For you using your quest log, group check-ins and recent trips. All suggestions stay local. Pins stay first.")
    panel.back=button(panel,431,76,124,33,"Back to Ride","Prev",function() W.Show("find") end)
    panel.search=W.Input(panel,25,116,266,"City, dungeon or shortcut",60,true)
    panel.search:HookScript("OnTextChanged",function(self)
        if opening or not panel:IsVisible() then return end
        mode,page=self:GetText()~="" and 6 or 1,1
        redraw()
    end)
    panel.search:SetScript("OnEnterPressed",function(self)
        local exact=Z.ScanPlace(self:GetText())
        if not results[1] then return end
        if #results==1 or exact==results[1].dest then
            if Z.ride then return W.Show("trip") end
            W.SelectSpot(results[1].dest,false,false,true)
        else W.Alert("Choose a destination below to check its listings.") end
    end)
    panel.live=button(panel,299,117,118,39,"Open now","Check",function()
        openOnly,page=not openOnly,1
        redraw()
        W.FadeIn(panel)
    end,"Button",12)
    W.Tip(panel.live,"Only show stops with a recent open driver at the exact destination. Area drop-offs are separate.")
    panel.order=button(panel,425,117,130,39,orders[1],"Sort",function()
        ordering,page=ordering%#orders+1,1
        redraw()
        W.FadeIn(panel)
    end,"Button",12)
    W.Tip(panel.order,"Cycle through suggestions, lowest fare, most open drivers and alphabetical order. Exact searches stay first.")
    panel.tabs,panel.cards={},{}
    local x=25
    for i,label in ipairs(categories) do
        local width=({91,75,103,72,75,59,85})[i]
        panel.tabs[i]=button(panel,x,170,width,35,label,nil,function()
            mode,page=i,1
            panel.search:ClearFocus()
            redraw()
            W.FadeIn(panel)
        end)
        x=x+width+6
    end
    panel.prev=button(panel,637,170,34,34,"","Prev",function() W.StopsPage(-1) end,"Icon")
    panel.page=text(panel,"",672,170,68,34,12,C.soft,true,"CENTER")
    panel.next=button(panel,741,170,34,34,"","Next",function() W.StopsPage(1) end,"Icon")
    for i=1,pageSize do panel.cards[i]=card(i) end
    panel.empty=text(panel,"No stops match. Clear your search or choose All.",45,341,710,40,16,C.soft,true,"CENTER")
    panel.reset=button(panel,316,396,168,36,"Clear filters",nil,function() W.OpenStops() end)
end

function W.OpenStops(input)
    if Z.ride then return W.Show("trip") end
    input=type(input)=="string" and Z.Trim(input) or ""
    mode,page,opening=input=="" and 1 or 6,1,true
    ordering,openOnly=1,false
    if not panel then
        if not W.window then W.Build() end
        W.BuildStops(W.window)
    end
    panel.search:SetText(input)
    opening=nil
    W.Show("stops")
end

function W.ReturnExplore()
    if Z.ride then return W.Show("trip") end
    if panel then return W.Show("stops") end
    return W.OpenStops()
end

function W.DrawStops()
    refresh()
    panel.suggestions.label:SetText(Z.char.suggestionsOff and "Picks off" or "Picks on")
    W.Paint(panel.suggestions,not Z.char.suggestionsOff)
    W.Paint(panel.live,openOnly)
    panel.order.label:SetText(orders[ordering])
    W.Paint(panel.order,ordering~=1)
    panel.count:SetText(#results..(#results==1 and " stop" or " stops"))
    panel.page:SetText(page.." / "..total)
    W.Enable(panel.next,page<total)
    W.Enable(panel.prev,page>1)
    panel.empty:SetShown(#results==0)
    panel.reset:SetShown(#results==0)
    if #results==0 then
        panel.empty:SetText(mode==7 and #Z.char.pinnedStops==0 and "Star a destination to keep it here."
            or openOnly and "No open drivers match. Clear filters to see every stop."
            or "No stops match. Try a city, zone or dungeon name.")
    end
    for i,b in ipairs(panel.tabs) do W.Paint(b,mode==i) end
    for i,b in ipairs(panel.cards) do
        local s=results[(page-1)*pageSize+i]
        b:SetShown(s~=nil)
        b.place=s and s.dest
        if s then
            local theme=Z.ThemeFor(s.dest)
            if b.theme~=theme then
                b.theme=theme
                W.Landscape(b.image,theme[1])
                b.placeName:SetTextColor(unpack(theme[2]))
            end
            W.StopLabel(b.placeName,s.dest,15)
            local label=Z.doors[s.dest] and "Entrance" or s.category
            local region=s.region and s.region~="" and s.region~=s.dest and s.region or nil
            local reason=s.pick and s.pick.reason
            b.info:SetText(label..(reason and ("   /   "..reason) or region and ("   /   "..region) or ""))
            b.info:SetTextColor(unpack(reason and C.lilac or C.muted))
            local fare=s.price and Z.Cost(s.price)
            b.status:SetText(fare and (s.open.." open   /   "..(s.price>0 and "from " or "")..fare)
                or s.busy and "Busy   /   Check again" or s.old and "Recheck listings" or s.area and "Area rides only" or "Check for drivers")
            b.status:SetTextColor(unpack(fare and C.mint or s.busy and C.gold or C.soft))
            b.pin.icon:SetTexture(W.art..(s.pin and "StarFill" or "Star"))
            b.pin.tip=(s.pin and "Unpin " or "Pin ")..s.dest.." on the Ride screen."
            W.Paint(b.pin,false,s.pin and C.gold or C.muted)
            if panel.preview and panel.preview.owner==b then showPreview(b) end
        end
    end
    if openOnly then return "Open drivers at exact stops. Hover for fares or right-click to compare." end
    if mode==1 and ordering==1 and not Z.char.suggestionsOff then
        return "Pins come first. Picks use your quest log, group and recent trips."
    end
    return "Star a stop to pin it on Ride. Hover to preview or right-click to compare."
end
