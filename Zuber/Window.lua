local _, Z = ...
local W, C = Z.ui, Z.ui.c
local unpack = unpack or table.unpack
local text, pic, button = W.Text, W.Pic, W.Button
local rows, page, pages = {}, 1, 1
local find, empty, saved, ready, sort, clear, count, counter, prev, nextPage, status, statusDot
local rideTab, driveTab, clicksTab, gear, footer, alertUntil
local popular, bar, compact, placeButtons, picking=nil,nil,nil,{},false
local board
local function texture(widget,name)
    if widget.artName==name then return end
    widget.artName=name
    widget:SetTexture(W.art..name)
end

local function hasTrip()
    local s=Z.summary
    return Z.ride or (s and (s.fallback or (s.receipt and not s.receipt.stars) or (s.trip and not s.receipt and s.trip.state=="arrived")))
end

function Z.IsOpen()
    return W.window and W.window:IsShown()
end

function W.Alert(msg)
    if W.StudioShown() then return W.StudioAlert(msg) end
    if W.ExpressShown and W.ExpressShown() then return W.ExpressAlert(msg) end
    if not footer then return Z.Notify(msg) end
    footer:SetText(msg or "")
    footer:SetTextColor(unpack(C.gold))
    alertUntil = GetTime() + 5
end

function W.ClearAlert()
    alertUntil=nil
end

function W.Page(n)
    page = math.min(pages, math.max(1,n))
    W.Draw()
end

local function changePage(delta)
    if W.view == "find" then W.Page(page + delta)
    elseif W.view=="stops" then W.StopsPage(delta)
    elseif W.view == "pass" then W.PassPage(delta)
    elseif W.view == "log" then W.LogPage(delta)
    elseif W.view == "hq" then W.HQPage(delta)
    elseif W.view == "clickers" then W.ClickerPage(delta)
    elseif W.view == "market" then W.ScoutPage(delta)
    elseif W.view == "demand" then W.DemandPage(delta)
    elseif W.view == "drive" then W.QueuePage(delta) end
end

local function makeRow(n)
    local b = W.At(CreateFrame("Button",nil,find), find,24,228+(n-1)*68,752,62)
    local bg = pic(b,"Frosted",0,0,752,62,nil,"BACKGROUND")
    b.bg=bg
    b.scene = pic(b,"Grove",10,9,64,44)
    b.dest = text(b,"",88,7,245,24,16,C.white,true)
    b.nameText = text(b,"",88,31,249,22,13,C.muted)
    b.dot = pic(b,"Dot",342,16,8,8)
    b.state = text(b,"",358,7,112,25,13,C.mint,true)
    b.age = text(b,"",342,31,107,22,12,C.muted)
    b.cost = text(b,"",443,10,126,42,15,C.gold,true,"RIGHT")
    local function selectRow()
        if not b.d then return end
        if Z.ride then return W.Show("trip") end
        if b.down and b.d~=b.down then
            b.down=nil
            return W.Alert("That listing just changed. Review the new details and select it again.")
        end
        b.down=nil
        W.Review(b.d,nil,W.saved)
    end
    b:SetScript("OnClick",selectRow)
    b:SetScript("OnEnter",function() texture(bg,"Hover") end)
    b:SetScript("OnLeave",function() texture(bg,"Frosted") end)
    b.book = button(b,584,14,110,34,"Review ride",nil,selectRow,"Primary",13)
    W.BindRatingCard(b)
    local function remember() b.down=b.d end
    b:HookScript("OnMouseDown",remember)
    b.book:HookScript("OnMouseDown",remember)
    b.star = button(b,703,14,34,34,"","Star",function()
        local selected=b.saving
        b.saving=nil
        if not b.d or not b:IsVisible() then return end
        local k = b.d.key
        if selected and selected~=k or not Z.Visible(Z.rows[k]) then
            return W.Alert("The listing changed. Check the driver's name and try again.")
        end
        Z.char.stars[k] = not Z.char.stars[k] or nil
        if Z.savedWatch and not Z.char.stars[k] then Z.TickAlerts(GetTime()) end
        if W.saved then board=nil end
        W.Draw()
    end,"Clear")
    b.star:HookScript("OnMouseDown",function() b.saving=b.d and b.d.key end)
    W.Tip(b.star,"Save or unsave this driver")
    return b
end

local function elapsed(b,d,now)
    local health=Z.ListingHealth(d,now)
    local old=health=="stale"
    local label, color
    if d.state=="paused" then label,color="Paused",C.dim
    elseif d.seats==0 then label,color="Full",C.gold
    elseif not Z.Available(d) then label,color="Busy",C.gold
    elseif health=="checking" then label,color="Checking",C.lilac
    elseif old then label,color="Recheck",C.gold
    elseif d._area or (Z.doors[d.dest] and not d.door) then label,color="Area only",C.gold
    elseif d.door then label,color="At door",C.mint
    elseif d.queue>0 then label,color=d.queue.." ahead",C.lilac
    elseif health=="direct" then label,color="Replied",C.mint
    else label,color="Open",C.mint end
    if b.stateLabel~=label then
        b.stateLabel=label
        b.state:SetText(label)
    end
    if b.stateColor~=color then
        b.stateColor=color
        b.state:SetTextColor(unpack(color))
        b.dot:SetVertexColor(unpack(color))
    end
    local age=math.floor(now-d.seen)
    local bucket=age<60 and age or age-age%60
    if b.ageBucket~=bucket then
        b.ageBucket=bucket
        b.age:SetText(age<5 and "Just now" or "Ad "..Z.Age(age).." ago")
    end
    if b.old~=old then
        b.old=old
        b.age:SetTextColor(unpack(old and C.gold or C.muted))
    end
end

local function updateRow(b,d)
    b.d = d
    b:SetShown(d ~= nil)
    W.UpdateRatingCard(b)
    if not d then return end
    local can, star = Z.Available(d), Z.char.stars[d.key]
    local theme=Z.ThemeFor(d.dest)
    W.Landscape(b.scene,theme and theme[1] or W.Scene(d))
    b.dest:SetText(d.door and Z.doors[d.dest].label or d.dest)
    local _,risk,value,reported = Z.ReviewInfo("driver",d)
    b.nameText:SetText(d.name..(value and ("   /   "..Z.ScoreText(value)..(reported and " shared" or " from you")) or ""))
    b.nameText:SetTextColor(unpack(risk and C.red or C.muted))
    b.cost:SetText(Z.Cost(d.price))
    elapsed(b,d,GetTime())
    texture(b.star.icon,star and "StarFill" or "Star")
    W.Paint(b.star, false, star and C.gold or C.muted)
    local limit=can and Z.FareLimit(d)
    local over=limit and d.price>limit
    local focus=W.match:IsShown() and W.match.d
    b.book.style = can and not over and not risk and not Z.ride and not focus and "Primary" or "Button"
    b.book.label:SetText(Z.ride and "My ride" or can and (risk and "Low rating" or over and "Over limit" or "Review ride") or "Details")
    W.Paint(b.book,false,risk and C.red or over and C.gold or nil)
end

local function destination(i)
    local b=W.At(CreateFrame("Button",nil,find),find,24+(i-1)*254,168,244,58)
    b.bg=pic(b,"Spot",0,0,244,58,nil,"BACKGROUND")
    b.scene=pic(b,"Town",6,5,68,48)
    b.title=text(b,"",84,5,154,24,14,C.white,true)
    b.detail=text(b,"",84,29,154,22,12,C.mint)
    b.pin=pic(b,"StarFill",4,3,16,16,C.gold)
    b.pin:Hide()
    b:SetScript("OnEnter",function() b.hovered=true texture(b.bg,"SpotActive") end)
    b:SetScript("OnLeave",function() b.hovered=false texture(b.bg,W.spot==b.dest and "SpotActive" or "Spot") end)
    b:SetScript("OnMouseDown",function() b.down,b.selected=b.dest,W.spot end)
    b:SetScript("OnHide",function() b.down,b.selected,b.hovered=nil,nil,nil end)
    b:SetScript("OnClick",function()
        local dest,down,selected=b.dest,b.down,b.selected
        b.down,b.selected=nil,nil
        if not b:IsVisible() or not dest then return end
        if down and (down~=dest or selected~=W.spot) then
            return W.Alert("The destinations changed. Select your stop again.")
        end
        if W.spot==dest and W.fromExplore==dest then return W.ReturnExplore() end
        W.SelectSpot(W.spot~=dest and dest or nil,W.saved,W.ready)
    end)
    W.Tip(b)
    return b
end

local function showPlaces(places)
    local target=W.spot
    if not target and W.scanPlace then
        local _,_,category=Z.PlaceInfo(W.search:GetText())
        if category~="Other" then target=W.scanPlace end
    end
    local focus=not Z.ride and not Z.drive.active and target
    if not focus then places=W.HomeStops(places) end
    local n=focus and 1 or math.min(3,#places)
    local small=n>0
    if small~=compact then
        compact=small
        bar:SetPoint("TOPLEFT",find,"TOPLEFT",0,small and -234 or -182)
        for i,b in ipairs(rows) do
            local offset=small and 4 or 0
            W.At(b,find,24,(small and 277 or 228)+(i-1)*(small and 58 or 68),752,62-2*offset)
            b.bg:SetHeight(62-2*offset)
            local function at(obj,x,y) obj:SetPoint("TOPLEFT",b,"TOPLEFT",x,offset-y) end
            at(b.scene,10,9) at(b.dest,88,7) at(b.nameText,88,31)
            at(b.dot,342,16) at(b.state,358,7) at(b.age,342,31)
            at(b.cost,443,10) at(b.book,584,14) at(b.star,703,14)
        end
        W.At(empty,find,24,small and 277 or 228,752,small and 283 or 334)
        empty.bg:SetHeight(small and 283 or 334)
    end
    for i,b in ipairs(placeButtons) do
        local p=i<=n and places[i] or nil
        if focus and i==1 then
            local _,_,category=Z.PlaceInfo(focus)
            p={dest=focus,category=category}
        end
        b:SetShown(p~=nil)
        if p then
            local width=focus and 244 or 762/n-10
            if width~=b.spotWidth then
                b.spotWidth=width
                W.At(b,find,24+(i-1)*(width+10),168,width,58)
                b.bg:SetWidth(width)
                b.title:SetWidth(width-92)
                b.detail:SetWidth(width-92)
            end
            b.dest=p.dest
            local theme=Z.ThemeFor(p.dest)
            W.Landscape(b.scene,theme and theme[1] or W.Scene(p))
            W.StopLabel(b.title,p.dest,14)
            b.title:SetTextColor(unpack(theme and theme[2] or C.white))
            b.pin:SetShown(p.pinned==true)
            texture(b.bg,(W.spot==p.dest or b.hovered) and "SpotActive" or "Spot")
            local selected=W.spot==p.dest
            local back=selected and W.fromExplore==p.dest
            b.detail:SetText(back and "Back to Explore" or focus and (selected and "Show all spots" or "Check this spot")
                or p.suggestion and (p.suggestion..(p.asking and ("  /  "..Z.Cost(p.asking)) or ""))
                or not p.total and "Check for drivers"
                or p.fresh==0 and "Recheck listings" or not p.exact and "Area rides only"
                or p.exact.." open   /   "..(p.asking>0 and "from " or "")..Z.Cost(p.asking))
            b.detail:SetTextColor(unpack(not focus and not p.total and C.soft or (focus or p.exact) and C.mint or C.gold))
            b.tip=back and ("Return to your Explore results.\n"..p.dest)
                or focus and (selected and "Show all destinations. Keep your filters." or "Select to scan this destination.")
                or p.suggestion and (p.suggestion.."\n"..p.dest..". Select to check current listings.")
                or not p.total and "Pinned destination. Select to look for a driver."
                or p.dest.."\n"..p.total.." advertised openings. Select to check this destination and find a match."
        end
    end
    W.DrawPick(W.match,focus,W.saved)
end

local function reset()
    W.saved, W.ready = false, false
    picking=true
    W.search:SetText("")
    picking=false
    W.spot,W.fromExplore=nil,nil
    if Z.net.scan then Z.StopScan() end
    W.Page(1)
end

local function focusSpot(place,savedOnly,openOnly)
    W.fromExplore=nil
    W.spot,W.ready,W.saved=place,openOnly or false,savedOnly or false
    picking=true
    W.search:SetText(place or "")
    W.search:ClearFocus()
    picking=false
    alertUntil=nil
end

function W.SelectSpot(place,savedOnly,openOnly,fromExplore)
    if W.view~="find" or not Z.IsOpen() then W.Show("find") end
    if Z.net.scan then Z.StopScan() end
    focusSpot(place,savedOnly,openOnly)
    if fromExplore then W.fromExplore=place end
    if place and Z.ScanPlace(place)==place and not Z.ride and not Z.drive.active then
        Z.StartScan(place,true)
    end
    W.Page(1)
end

function W.Instant(input)
    if Z.ride then return W.Show("trip") end
    if Z.drive.active then return W.Alert("Finish your current shift before matching.") end
    local place=Z.ScanPlace(input)
    if not place then
        W.search:SetFocus()
        return W.Alert("Choose a destination or type /zuber match uc for Undercity.")
    end
    W.SelectSpot(place,W.saved,W.ready)
    local match=W.match
    if match.d then W.Review(match.d,match.why:GetText(),match.saved) end
end

function W.ShowOpening(place,savedOnly)
    if Z.ride or Z.drive.active then return W.Show(Z.ride and "trip" or "drive") end
    Z.StopScan()
    W.Show("find")
    focusSpot(place,savedOnly)
    W.Page(1)
end

function W.Scan(input)
    local place=Z.ScanPlace(input)
    if not place then
        W.search:SetFocus()
        return W.Alert("Enter a destination such as Undercity or UC, then select Scan.")
    end
    local ok,err=Z.StartScan(place)
    if not ok then return W.Alert(err) end
    focusSpot(place)
    Z.ScanTick(GetTime(),true)
    W.Page(1)
end

local function scanLabel()
    local scan=Z.net.scan
    if scan then
        return "Stop  "..math.max(0,math.ceil(scan.untilAt-GetTime())).."s"
    end
    local place=W.scanPlace
    if not place and Z.Trim(W.search:GetText())=="" then return "Explore" end
    return place and #place<=10 and "Scan "..place or "Scan spot"
end

function W.WatchSpot(place)
    place=place or W.scanPlace
    if Z.WatchFor(place) then
        Z.StopWatch(place)
        W.Alert("Opening alert cancelled.")
    elseif not place or Z.AlertAt(place) or #Z.alertSlots>=Z.alertLimit then
        return W.OpenWatchList()
    else
        local ok,why=Z.Watch(place)
        W.Alert(ok and ("Watching "..place.." for 10 minutes. You can close Zuber.") or why)
    end
    W.Draw()
end

local function buildFind(root)
    find = W.Group(root,0,0,800,566)
    text(find,"Where to?",27,71,168,39,27,C.white,true)
    W.shortcut=button(find,198,76,93,31,"Express",nil,function()
        if W.scanPlace then W.OpenNearby(W.scanPlace,W.saved,"find") else W.OpenExpress() end
    end,"Button",12)
    W.Tip(W.shortcut)
    W.scopeBg=pic(find,"Tray",298,77,145,29)
    W.scope=text(find,"",298,77,145,29,12,C.mint,true,"CENTER")
    W.search = W.Input(find,26,113,281,"Destination or driver",60,true)
    W.scan=button(find,316,114,127,40,"Scan spot",nil,function()
        if Z.net.scan then Z.StopScan() W.Draw() return end
        if Z.Trim(W.search:GetText())=="" then return W.OpenStops() end
        W.Scan(W.search:GetText())
    end,"Button",12)
    W.Tip(W.scan)
    W.routesButton=button(find,452,114,104,40,"Routes","Pin",function()
        if W.routesButton.place then W.OpenAlerts(W.routesButton.place) else W.OpenRoutes() end
    end)
    W.Tip(W.routesButton,"Plan stops, set a trip budget or find the cheapest of several destinations.")
    W.limit=button(find,452,76,104,31,"Fare limit",nil,function()
        if W.scanPlace and not Z.ride and not Z.drive.active then W.OpenChoices(W.scanPlace)
        else W.OpenCompare() end
    end,"Button",12)
    W.Tip(W.limit)
    W.search:HookScript("OnTextChanged", function()
        W.scanPlace=Z.ScanPlace(W.search:GetText())
        if not picking then
            W.spot,W.fromExplore=nil,nil
            if Z.net.scan then Z.StopScan() end
        end
        page = 1
        if not picking and Z.IsOpen() and W.view == "find" then W.Draw() end
    end)
    W.search:HookScript("OnEnterPressed",function()
        if W.scanPlace and not Z.net.scan then W.Scan(W.scanPlace) end
    end)
    for i=1,3 do placeButtons[i]=destination(i) end
    W.places=placeButtons
    W.match=W.BuildPick(find,278,168,498)
    bar=W.Group(find,0,182,800,34)
    text(bar,"Summoners",26,0,132,34,17,C.white,true)
    pic(bar,"Tiny",153,6,42,22)
    count = text(bar,"",153,6,42,22,12,C.mint,true,"CENTER")
    popular=button(bar,210,0,160,34,"Popular first","Pin",function()
        Z.db.popular=not Z.db.popular W.Page(1)
    end)
    W.Tip(popular,"Prioritize destinations with more open drivers. The cards above filter to a single spot.")
    saved = button(bar,380,0,102,34,"Saved","Star",function()
        W.saved = not W.saved W.Page(1)
    end)
    ready = button(bar,490,0,124,34,"Open only","Check",function()
        W.ready = not W.ready W.Page(1)
    end)
    sort = button(bar,622,0,154,34,"Lowest fare","Sort",function()
        Z.db.sort = (Z.db.sort or 1)%#Z.sortNames+1 W.Page(1)
    end)
    W.Tip(sort)
    W.Tip(saved,"Only show drivers you starred. Click again to see everyone.")
    W.Tip(ready,"Hide busy, paused and full listings. Check the last reply before booking.")
    W.filters = {saved=saved,ready=ready,sort=sort,popular=popular}
    for i=1,5 do rows[i]=makeRow(i) end
    W.rows = rows
    empty = W.Group(find,24,228,752,334)
    empty.bg=pic(empty,"Sheet",0,0,752,334,nil,"BACKGROUND")
    pic(empty,"Mark",342,54,68,68)
    empty.title = text(empty,"",20,135,712,32,19,C.white,true,"CENTER")
    empty.help = text(empty,"",14,174,724,30,14,C.muted,false,"CENTER")
    clear = button(empty,299,226,154,36,"Clear filters",nil,function()
        if clear.mode == "settings" then W.Show("settings")
        elseif clear.mode == "refresh" then W.Refresh()
        else reset() end
    end)
end

function W.Refresh()
    local ok, err = Z.Discover(true)
    W.Alert(ok and "Checking for new drivers..." or err or "Listening for new drivers.")
    W.Draw()
end

-- Reuse a sorted snapshot for typing and paging. During ad bursts, sort
-- just the active search results instead of every driver in the market.
local function nextBoundary(now)
    local deadline,direct,variable=math.huge,math.huge,false
    for _,d in pairs(Z.rows) do
        if d.expires>now then
            deadline=math.min(deadline,d.expires)
            if d.checkAt and d.checkAt+8>now then deadline=math.min(deadline,d.checkAt+8) end
            if d.seen+120>now then deadline=math.min(deadline,d.seen+120) end
            if d.directAt and d.directAt+90>now then
                direct=math.min(direct,d.directAt+90)
                -- A repeated direct quote can outlive the ad freshness window.
                -- Its age credit stops changing while younger offers still age.
                if d.seen+120<=now then
                    variable=true
                    deadline=math.min(deadline,d.directAt+90)
                end
            end
        end
    end
    return deadline,direct,variable
end

local function results()
    local input=W.search:GetText()
    local query=Z.Trim(input):lower()
    local now=GetTime()
    local db=Z.db
    local exact=W.spot or (Z.doors[W.scanPlace] and W.scanPlace)
    -- A focused pick can omit the popular cards. Rebuild their counts if
    -- a ride begins or a selected door turns back into a typed prefix.
    local needCards=board and board.focus and (Z.ride or Z.drive.active or not board.narrow and not W.spot)
    local rebuild=not board or now>=board.deadline or board.world~=Z.World() or board.fresh~=db.freshOnly
        or board.saved~=W.saved or board.ready~=W.ready or board.popular~=db.popular or board.sort~=db.sort
        or board.spot~=exact or needCards
    if rebuild or board.narrow and (query~=board.narrow or W.scanPlace~=board.target) then
        -- The first edit after a filtered refresh restores the broad
        -- order once. Backspace, pastes and translated aliases can all
        -- introduce matches that weren't in the previous set.
        local narrow=rebuild and not exact and query~="" and query or nil
        local focus=(narrow or exact) and not Z.ride and not Z.drive.active
            and (W.spot or narrow and W.scanPlace and Z.PlaceAlias(input))
        board={narrow=narrow,target=W.scanPlace,focus=focus,spot=exact,
            saved=W.saved,ready=W.ready,popular=db.popular,sort=db.sort,world=Z.World(),fresh=db.freshOnly}
        board.list,board.total,board.hidden,board.places=Z.List(narrow or "",W.saved,W.ready,true,exact,board)
        board.deadline,board.direct,board.variable=nextBoundary(now)
    end
    local list=board.list
    if not exact and query~="" and not board.narrow then
        local filtered=board.filtered or {}
        local target=W.scanPlace
        if board.filter~=query or board.target~=target then
            local n=0
            for _,d in ipairs(list) do
                if d.dest==target or d.search:find(query,1,true) then
                    n=n+1
                    filtered[n]=d
                end
            end
            for i=#filtered,n+1,-1 do filtered[i]=nil end
            board.filtered,board.filter,board.target=filtered,query,target
        end
        list=filtered
    end
    return list,board.total,board.hidden,board.places
end

local function scanHint(scan)
    local history=Z.DirectoryHistory(scan.place,scan)
    return history and (history.."   /   Waiting for live replies.") or "Checking live listings. You can stop the scan at any time."
end

local resultHint
local function drawFind()
    local list,total,hidden,places = results()
    local scan=Z.net.scan
    W.scan.label:SetText(scanLabel())
    local watch=Z.WatchFor(W.scanPlace)
    local alertPlace=not Z.ride and not Z.drive.active and W.scanPlace or nil
    local tools=W.routesButton
    if tools.place~=alertPlace then
        tools.place=alertPlace
        tools.label:SetText(alertPlace and "Alerts" or "Routes")
        texture(tools.icon,alertPlace and "Clock" or "Pin")
        tools.tip=alertPlace and "Wait for one new opening with your preferred price, queue and crew."
            or "Plan stops, set a trip budget or find the cheapest of several destinations."
    end
    showPlaces(places)
    local canWatch=not Z.ride and not Z.drive.active
    W.watch:SetShown(not not canWatch)
    if canWatch then
        W.watch.manage=not W.scanPlace or W.match:IsShown() and W.match.action=="watch"
            or Z.net.opening~=nil or not watch and #Z.alertSlots>=Z.alertLimit
        local caption=Z.net.readyAlerts>0 and ("Alerts  /  "..Z.net.readyAlerts.." ready")
            or Z.net.alertCount>0 and ("Ride alerts ("..Z.net.alertCount..")") or "Ride alerts"
        W.watch.label:SetText(W.watch.manage and caption or watch and "Stop alert" or "Watch spot")
        W.watch.tip=W.watch.manage and "Manage up to five stops and watch for saved drivers. All alerts are private."
            or watch and ("Watching "..watch.place..". Click to cancel this alert.")
            or "Notify me about the next driver opening here for 10 minutes, even with Zuber closed. No booking or messages."
        W.Paint(W.watch,W.watch.manage and Z.net.alertCount>0 or watch~=nil)
    end
    W.scan.style=not scan and not (W.match:IsShown() and W.match.d)
        and (W.scanPlace or Z.Trim(W.search:GetText())=="") and "Primary" or "Button"
    W.Enable(W.scan,not Z.ride and not Z.drive.active)
    W.scan.tip=scan and "Stop checking this destination. Keep the current results."
        or Z.Trim(W.search:GetText())=="" and "Explore every destination, pin favorites and see recent trips."
        or W.scanPlace and ("Check "..W.scanPlace.." for 45 seconds. Includes unsaved and busy drivers. No ride is requested.")
        or "Enter a destination or abbreviation like UC. Press Enter or click Scan to find more drivers."
    W.Paint(popular,Z.db.popular)
    local n = #list
    local scope=Z.WorldLabel()
    if W.spot then
        local open,busy,within=0,0,0
        for _,d in ipairs(list) do
            if Z.ExactStop(d,W.spot) and Z.Available(d) and not d._old then
                open=open+1
                local cap=scan and Z.FareLimit(d)
                if scan and (not cap or d.price<=cap) and not Z.AlertAt(scan.place) then within=within+1 end
            elseif d.state=="busy" then busy=busy+1 end
        end
        local countText=open..(Z.doors[W.spot] and " at door" or " open")
        scope=n>open and (countText.." / "..(n-open)..(busy==n-open and " busy" or " other"))
            or scope.." / "..countText
        if #scope>20 then scope=scope:gsub(" at door"," open"):gsub(" / ","/") end
        if scan then
            if scan.open==0 and within>0 and scan.started and not scan.notified and not Z.net.opening then
                scan.notified=true
                W.Toast(scan.place,"A driver is open. Check the fare to book.")
            end
            scan.open,scan.started=within,true
        end
    end
    W.StopLabel(W.scope,scope,12)
    pages = math.max(1,math.ceil(n/5))
    if canWatch then W.watch:SetPoint("TOPLEFT",W.window,"TOPLEFT",pages>1 and 455 or 625,-570) end
    footer:SetWidth(canWatch and pages>1 and 386 or 532)
    page = math.min(pages,page)
    count:SetText(tostring(n))
    W.Paint(saved,W.saved)
    W.Paint(ready,W.ready)
    sort.label:SetText(Z.sortNames[Z.db.sort] or Z.sortNames[1])
    sort.tip=Z.SortHint(Z.db.sort).."\nClick to change the order."
    for i=1,5 do updateRow(rows[i],list[(page-1)*5+i]) end
    empty:SetShown(n == 0)
    if n == 0 then
        local h, sub, mode
        if scan and not W.saved and not W.ready then
            h,sub="Scanning "..scan.place,scanHint(scan)
        elseif W.spot and not W.saved and not W.ready then
            h,sub="No listings for "..W.spot,"Try another spot or watch for a new opening."
        elseif W.scanPlace and not W.saved and not W.ready and not Z.ride and not Z.drive.active then
            h,sub="No listings for "..W.scanPlace,"Press Enter or choose "..scanLabel().." to look for more drivers."
        elseif total > 0 or W.saved or W.ready or W.search:GetText() ~= "" then
            h = W.saved and "No saved drivers match" or "No matching summons"
            sub = "Try another destination or clear your filters to see all live listings."
        elseif Z.RideConflict() then
            h,sub,mode="Another summon addon is active","For a full search, enable only Zuber for this character and reload.","conflict"
        elseif Z.net.sharedRegistered==false or Z.net.nativeRegistered==false then
            local _,hint=Z.DiscoveryHealth()
            h,sub,mode="Check your connection",hint,"settings"
        elseif Z.net.searching and not Z.net.full then
            local s=Z.net.searching
            h,mode="Looking for summoners","refresh"
            if InCombatLockdown() or (IsInInstance and Z.Public(IsInInstance())) then
                sub="Extra checks pause in combat and instances. Refresh once you're clear."
            elseif s.asked>0 then
                sub=string.format("%s    /    %d additional %s checked. New offers appear here.",Z.WorldLabel(),
                    s.asked,s.asked==1 and "channel" or "channels")
            else
                sub="Keep this window open. Zuber will try more channels if the first ones are quiet."
            end
        elseif hidden > 0 then
            h,sub,mode = "No drivers match your settings", "Check your realm and listing preferences.", "settings"
        elseif Z.net.full then
            h,sub,mode="No free chat channels","Free up a custom chat channel and try again.","refresh"
        elseif Z.net.quiet then
            h,sub,mode="No new offers yet","Refresh to check again, or type /zuber status for connection details.","refresh"
        elseif Z.net.ready > 0 then
            h,sub,mode = "Listening for summoners", "New listings appear here automatically. The first ones can take a few minutes.", "refresh"
        else
            h = "Connecting to summoners"
            sub = "Waiting for your faction channels. You can keep playing with this window closed."
            mode = "refresh"
        end
        empty.title:SetText(h)
        empty.help:SetText(sub)
        clear.mode = mode
        clear:SetShown(mode~="conflict")
        if mode=="refresh" then
            local delay=Z.RefreshDelay()
            clear.label:SetText(Z.net.searching and "Searching..." or delay>0 and "Refresh in "..delay.."s" or "Refresh")
            W.Enable(clear,not Z.net.searching and delay==0)
        else
            clear.label:SetText(mode=="settings" and "Open settings" or "Clear filters")
            W.Enable(clear,true)
        end
    end
    counter:SetText(page.."  /  "..pages)
    W.Enable(prev,page>1)
    W.Enable(nextPage,page<pages)
    resultHint = n > 0 and (n == total and "Live listings" or n.." of "..total.." summoners") or "Waiting for listings"
    if scan then
        resultHint=Z.ScanReport(scan,true)
    elseif Z.net.readyAlerts>0 then
        resultHint="Open Ride alerts to review new offers."
    elseif watch then
        resultHint="Watching "..watch.place.." for a new opening. You can close Zuber."
    elseif Z.net.sweep or Z.net.searching then
        resultHint=resultHint.."    /    Checking summon channels..."
    elseif W.scanPlace then
        resultHint="Select Scan to check "..W.scanPlace.." for more drivers."
    elseif n>0 and n<=3 and n==total then resultHint = "Use Refresh to ask more summoners for listings."
    elseif n>0 and not W.spot and #places>0 then resultHint="Choose a spot above for Instant Match." end
    if Z.ride then resultHint="Ride active. Select My ride to return or cancel before booking again."
    elseif Z.RideConflict() then resultHint=Z.conflictMessage
    elseif Z.char.world==1 and Z.World()=="" then resultHint="Realm unknown. Choose your realm in Settings to filter listings." end
    return resultHint
end

local function connection()
    local state,hint,severity=Z.DiscoveryHealth()
    local color=severity=="ok" and C.mint or severity=="warn" and C.red or C.gold
    if status:GetText()~=state then
        statusDot:SetVertexColor(unpack(color))
        status:SetText(state)
        status:SetTextColor(unpack(color))
    end
    W.connection.tip=Z.WorldLabel().."\n"..hint.."\n"..Z.DiscoveryReport().."\nClick for settings and channel details."
end

-- Periodic time labels do not need to refilter, resort, or repaint the list.
function W.Clock()
    local now = GetTime()
    if W.view=="stops" and not Z.dirty and W.StopsCurrent(now)
        and (not alertUntil or now<alertUntil) then
        connection()
        return
    end
    if W.view ~= "find" or Z.dirty or not board or now>=board.deadline then W.Draw() return end
    connection()
    if empty:IsShown() and clear.mode=="refresh" and not Z.net.searching and not clear:IsEnabled() then
        local delay=Z.RefreshDelay()
        clear.label:SetText(delay>0 and "Refresh in "..delay.."s" or "Refresh")
        if delay==0 then W.Enable(clear,true) end
    end
    if W.match:IsShown() and (W.match.exclude or W.match.call:IsShown() or board.variable or now>=board.direct) then
        -- Catch an offer crossing the freshness threshold between messages.
        local previous=W.match.action
        if now>=board.direct then board.deadline,board.direct,board.variable=nextBoundary(now) end
        W.DrawPick(W.match,W.spot or W.scanPlace,W.saved)
        if W.match.action~=previous then return W.Draw() end
    end
    if Z.net.scan then
        W.scan.label:SetText(scanLabel())
        if empty:IsShown() and not W.saved and not W.ready then
            local hint=scanHint(Z.net.scan)
            if hint~=empty.help:GetText() then empty.help:SetText(hint) end
        end
        if not Z.RideConflict() and not (Z.char.world==1 and Z.World()=="") then
            resultHint=Z.ScanReport(Z.net.scan,true)
            if not alertUntil then footer:SetText(resultHint) end
        end
    end
    for _, b in ipairs(rows) do
        if b.d then elapsed(b,b.d,now) end
    end
    if alertUntil and now >= alertUntil then
        footer:SetText(resultHint)
        footer:SetTextColor(unpack(C.muted))
        alertUntil = nil
    end
end

function W.Draw()
    if not Z.IsOpen() then return end
    if Z.dirty or W.view~="find" then board=nil end
    Z.dirty = false
    connection()
    W.Paint(rideTab,W.view=="find" or W.view=="trip" or W.view=="routes" or W.view=="compare" or W.view=="stops" or W.view=="alerts" or W.view=="choices" or W.view=="nearby")
    W.Paint(driveTab,W.view=="drive" or W.view=="log" or W.view=="hq" or W.view=="market" or W.view=="demand")
    W.Paint(clicksTab,W.view=="clickers")
    W.Paint(gear,false,(W.view=="settings" or W.view=="discovery" or W.view=="access" or W.view=="whispers" or W.view=="shoutouts") and C.mint or C.soft)
    rideTab.label:SetText(hasTrip() and (W.view=="trip" and "Browse" or "My ride") or "Ride")
    driveTab.label:SetText(Z.drive.active and Z.DrivePaused() and "Paused" or Z.drive.active and "Live ("..#Z.drive.queue..")" or "Drive")
    local browse = W.view == "find"
    if browse then
        local cap=Z.char.fareLimit
        W.shortcut:SetShown(not Z.ride and not Z.drive.active)
        W.shortcut.label:SetText(W.scanPlace and "Nearby" or "Express")
        W.shortcut.tip=W.scanPlace and "Review other drop-offs in this area. You travel the remaining distance." or "Search for a ride in a compact window."
        local pick=W.scanPlace and not Z.ride and not Z.drive.active
        W.limit.label:SetText(pick and "Ride picks" or cap and (cap==0 and "Free only" or Z.GoldInput(cap).."g max") or "Fare limit")
        W.limit.tip=pick and ("Compare value, timing and price."..(cap and ("\nYour limit   /   "..Z.Cost(cap)) or ""))
            or "Set a private fare limit and see how drivers are selected."
        W.Paint(W.limit,not not pick)
    end
    find:SetShown(browse)
    W.trip:SetShown(W.view=="trip")
    W.shift:SetShown(W.view=="drive")
    W.options:SetShown(W.view=="settings")
    W.pass:SetShown(W.view=="pass")
    if W.clickers then W.clickers:SetShown(W.view=="clickers") end
    if W.whispers then W.whispers:SetShown(W.view=="whispers") end
    if W.shoutouts then W.shoutouts:SetShown(W.view=="shoutouts") end
    if W.routes then W.routes:SetShown(W.view=="routes") end
    if W.compare then W.compare:SetShown(W.view=="compare") end
    if W.choices then W.choices:SetShown(W.view=="choices") end
    if W.stops then W.stops:SetShown(W.view=="stops") end
    if W.alerts then W.alerts:SetShown(W.view=="alerts") end
    if W.hq then W.hq:SetShown(W.view=="hq") end
    if W.log then W.log:SetShown(W.view=="log") end
    if W.market then W.market:SetShown(W.view=="market") end
    if W.demand then W.demand:SetShown(W.view=="demand") end
    if W.discovery then W.discovery:SetShown(W.view=="discovery") end
    if W.access then W.access:SetShown(W.view=="access") end
    if W.nearby then W.nearby:SetShown(W.view=="nearby") end
    W.DrawPassButton()
    W.refresh:SetShown(browse)
    if not browse then W.CloseRatingCard() W.watch:Hide() footer:SetWidth(706) end
    local hint
    if browse then
        hint = drawFind()
    elseif W.view=="trip" then hint = W.DrawTrip()
    elseif W.view=="drive" then hint = W.DrawShift()
    elseif W.view=="pass" then hint = W.DrawPass()
    elseif W.view=="hq" then hint = W.DrawHQ()
    elseif W.view=="log" then hint = W.DrawLog()
    elseif W.view=="market" then hint = W.DrawScout()
    elseif W.view=="demand" then hint = W.DrawDemand()
    elseif W.view=="discovery" then hint = W.DrawDiscovery()
    elseif W.view=="access" then hint = W.DrawAccess()
    elseif W.view=="nearby" then hint = W.DrawNearby()
    elseif W.view=="clickers" then hint = W.DrawClickers()
    elseif W.view=="whispers" then hint = W.DrawWhispers()
    elseif W.view=="shoutouts" then hint = W.DrawShoutouts()
    elseif W.view=="routes" then hint = W.DrawRoutes()
    elseif W.view=="compare" then hint = W.DrawCompare()
    elseif W.view=="choices" then hint = W.DrawChoices()
    elseif W.view=="stops" then hint = W.DrawStops()
    elseif W.view=="alerts" then hint = W.DrawAlerts()
    else hint = W.DrawOptions() end
    prev:SetShown(browse and pages>1)
    nextPage:SetShown(browse and pages>1)
    counter:SetShown(browse and pages>1)
    if not alertUntil or GetTime() >= alertUntil then
        alertUntil=nil
        footer:SetText(hint or "")
        footer:SetTextColor(unpack(hint==Z.conflictMessage and C.gold or C.muted))
    end
end

-- Settings is a short detour. Keep one return point across Launchers and
-- Network details, and never resurrect an old trip after a state change.
local settingsReturn
local function preferences(view)
    return view=="settings" or view=="access" or view=="discovery" or view=="whispers" or view=="shoutouts"
end

function W.CloseSettings()
    local last=settingsReturn
    if last and last.ride==Z.ride and last.summary==Z.summary and last.drive==Z.drive.active
        and (last.view~="trip" or Z.ride or Z.summary or W.quote) then
        return W.Show(last.view)
    end
    W.Show()
end

-- An interrupted build leaves a hidden named frame. Do not expose partial
-- controls or start searches that depend on panels that were never built.
local windowReady=false
function W.CheckWindow()
    if not W.window or windowReady then return true end
    Z.Notify("The window did not finish loading. Type /reload to try again.")
    return false
end

function W.Show(view)
    if not W.CheckWindow() then return end
    W.HideStudio()
    if W.HideExpress then W.HideExpress() end
    W.guideDue=nil
    if W.guide and W.guide:IsShown() then W.guide:Hide() end
    board=nil
    local previous=Z.IsOpen() and W.view
    if not preferences(view) then settingsReturn=nil
    elseif not preferences(previous) then
        settingsReturn=previous and {view=previous,ride=Z.ride,summary=Z.summary,drive=Z.drive.active} or nil
    end
    if not W.window then W.Build() end
    if view=="hq" and not W.hq then W.BuildHQ(W.window) end
    if view=="log" and not W.log then W.BuildLog(W.window) end
    if view=="market" and not W.market then W.BuildScout(W.window) end
    if view=="demand" and not W.demand then W.BuildDemand(W.window) end
    if view=="discovery" and not W.discovery then W.BuildDiscovery(W.window) end
    if view=="access" and not W.access then W.BuildAccess(W.window) end
    if view=="nearby" and not W.nearby then W.BuildNearby(W.window) end
    if view=="clickers" and not W.clickers then W.BuildClickers(W.window) end
    if view=="whispers" and not W.whispers then W.BuildWhispers(W.window) end
    if view=="shoutouts" and not W.shoutouts then W.BuildShoutouts(W.window) end
    if view=="routes" and not W.routes then W.BuildRoutes(W.window) end
    if view=="compare" and not W.compare then W.BuildCompare(W.window) end
    if view=="choices" and not W.choices then W.BuildChoices(W.window) end
    if view=="alerts" and not W.alerts then W.BuildAlerts(W.window) end
    alertUntil = nil
    W.view = view or (Z.drive.active and "drive" or (Z.ride or Z.summary) and "trip" or "find")
    if previous~=W.view then W.confirmQuote=nil W.ClearTip() end
    if W.view ~= "find" then W.match.confirm=nil Z.StopScan() W.search:ClearFocus() end
    W.window:Show()
    W.Draw()
    if previous~=W.view then
        W.FadeIn(W.view=="find" and find or W.view=="drive" and W.shift
            or W.view=="settings" and W.options or W[W.view])
    end
    if W.view=="find" or W.view=="market" and not W.market.trendDest or W.view=="stops" or W.view=="demand" then Z.Discover() else Z.net.want = nil end
end

function W.Position()
    W.CloseStopPreview()
    W.PositionStudio()
    W.PositionExpress()
    W.TrackerPosition()
    if W.PositionToast then W.PositionToast() end
    W.SizeGuide()
    local f = W.window
    if not f then return end
    f:SetScale(math.min(W.ComfortScale(),(UIParent:GetWidth()-12)/800,(UIParent:GetHeight()-12)/616))
    f:ClearAllPoints()
    f:SetPoint("CENTER",UIParent,"CENTER",tonumber(Z.db.x) or 0,tonumber(Z.db.y) or 0)
end

function W.Build()
    local root = CreateFrame("Frame","ZuberWindow",UIParent)
    W.window = root
    root:Hide()
    root:SetSize(800,616)
    root:SetFrameStrata("DIALOG")
    root:SetClampedToScreen(true)
    root:SetMovable(true)
    root:EnableMouse(true)
    W.Position()
    root:RegisterForDrag("LeftButton")
    root:SetScript("OnDragStart",function(self) self:StartMoving() end)
    root:SetScript("OnDragStop",function(self)
        self:StopMovingOrSizing()
        local x,y = self:GetCenter()
        local px,py = UIParent:GetCenter()
        if x and px then Z.db.x, Z.db.y = x-px/self:GetScale(), y-py/self:GetScale() end
    end)
    root:EnableMouseWheel(true)
    root:SetScript("OnMouseWheel",function(_,v) changePage(v>0 and -1 or 1) end)
    root:SetScript("OnHide",function()
        board=nil
        W.ClearTip()
        if W.match then W.match.confirm=nil end
        W.CloseRatingCard()
        W.CloseStopPreview()
        Z.net.want = nil
        Z.StopScan()
        W.UpdateTracker()
    end)
    root:SetScript("OnShow",function() W.UpdateTracker() end)
    table.insert(UISpecialFrames,"ZuberWindow")
    pic(root,"Night",0,0,800,616,nil,"BACKGROUND")
    pic(root,"Mark",21,11,44,44)
    text(root,"Zuber",73,11,96,44,26,C.white,true)
    W.connection=W.At(CreateFrame("Button",nil,root),root,164,18,78,32)
    W.connection:SetScript("OnClick",function() W.Show("settings") end)
    W.Tip(W.connection)
    statusDot = pic(W.connection,"Dot",4,12,8,8,C.mint)
    status = text(W.connection,"",17,0,60,32,12,C.mint,true)
    pic(root,"Tray",242,13,322,40)
    rideTab = button(root,246,17,99,32,"Ride","Pin",function()
        W.Show(hasTrip() and W.view~="trip" and "trip" or "find")
    end,"Clear",12)
    driveTab = button(root,347,17,103,32,"Drive","Wheel",function() W.Show("drive") end,"Clear",12)
    clicksTab = button(root,452,17,108,32,"Clickers","Users",function() W.Show("clickers") end,"Clear",12)
    gear = button(root,696,16,34,34,"","Cog",function()
        if W.view == "settings" then W.CloseSettings() else W.Show("settings") end
    end,"Icon")
    W.Tip(gear,"Settings and network status")
    local close=button(root,741,16,34,34,"","X",function() root:Hide() end,"Icon")
    W.Tip(close,"Close the window. Your active ride, shift and alerts continue.")
    W.Tip(rideTab,"Browse destinations or return to My ride to follow your request.")
    W.Tip(driveTab,"Warlocks can set a fare, recruit helpers and manage requests here.")
    W.Tip(clicksTab,"Volunteer to help a Warlock or recruit a crew for your shift.")
    W.tabs = {ride=rideTab, drive=driveTab, clickers=clicksTab, settings=gear}
    buildFind(root)
    W.BuildTrips(root)
    W.BuildTracker()
    W.BuildOptions(root)
    W.BuildPass(root)
    W.refresh = button(root,22,571,34,34,"","Refresh",W.Refresh,"Clear")
    W.Tip(W.refresh,"Check for new listings. Requests are rate limited.")
    W.watch = button(root,625,570,150,34,"Watch spot","Clock",function(self)
        local press=self.press
        self.press=nil
        if press and (press.manage~=self.manage or press.place~=W.scanPlace or press.watch~=Z.WatchFor(W.scanPlace)) then
            return W.Alert("Your alerts changed. Check the destination again.")
        end
        if self.manage then return W.OpenWatchList() end
        W.WatchSpot()
    end)
    W.watch:HookScript("OnMouseDown",function(self)
        self.press={manage=self.manage,place=W.scanPlace,watch=Z.WatchFor(W.scanPlace)}
    end)
    W.watch:HookScript("OnHide",function(self) self.press=nil end)
    W.Tip(W.watch)
    footer = text(root,"",63,572,532,32,12,C.muted)
    prev = button(root,629,572,32,32,"","Prev",function() W.Page(page-1) end,"Icon")
    counter = text(root,"",661,572,82,32,13,C.soft,true,"CENTER")
    nextPage = button(root,743,572,32,32,"","Next",function() W.Page(page+1) end,"Icon")
    W.Tip(prev,"Previous page. You can also scroll up.")
    W.Tip(nextPage,"Next page. You can also scroll down.")
    W.prev, W.next = prev, nextPage
    windowReady=true
end
