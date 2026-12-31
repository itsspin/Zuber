local _,Z=...
local W,C=Z.ui,Z.ui.c
local unpack=unpack or table.unpack
local text,pic,button=W.Text,W.Pic,W.Button
local p,place,saved,mode,editing,lastPaint,paintedRevision,noteUntil
local function pending()
    local s=Z.summary
    return s and (s.reviewOnly or s.fallback or s.receipt and not s.receipt.stars
        or s.trip and not s.receipt and s.trip.state=="arrived")
end

function W.ExpressShown()
    return p and p:IsShown()
end
function W.HideExpress()
    if W.ExpressShown() then p:Hide() end
end
function W.ExpressAlert(msg)
    if not W.ExpressShown() then return end
    p.hint:SetText(msg)
    p.hint:SetTextColor(unpack(C.gold))
    noteUntil=GetTime()+4
end
local function hint(msg)
    if noteUntil and GetTime()<noteUntil then return end
    p.hint:SetText(msg)
    p.hint:SetTextColor(unpack(C.muted))
end

-- Resolve only known stops. A partial query is local until the player
-- chooses a card. Each keystroke reuses the current market snapshot.
-- Only three cards are visible. Keep the best matches in their existing
-- slots instead of allocating and sorting a row for every matching stop.
local function keep(rows,name,offer,priority)
    local open=offer and offer.n or 0
    local index=#rows+1
    for i=#rows,1,-1 do
        local old=rows[i]
        if old.name and (old.priority<priority or old.priority==priority and
            (old.open>open or old.open==open and old.name<name)) then break end
        index=i
    end
    if index>#rows then return end
    local slot=rows[#rows]
    for i=#rows,index+1,-1 do rows[i]=rows[i-1] end
    rows[index]=slot
    slot.name,slot.offer,slot.priority,slot.open=name,offer,priority,open
end
local function home(refresh)
    local board=p.home
    if refresh or not board.offers then board.offers=Z.GuideOffers(Z.stopGuide,saved) end
    local input=Z.Trim(board.input:GetText())
    local q=input:lower()
    local exact=q~="" and Z.ScanPlace(input)
    local pins=Z.char.pinnedStops
    local pinned={}
    for i,name in ipairs(pins) do pinned[name]=i end
    local suggested,why
    if q=="" and not saved then suggested,why=Z.SuggestedStop(true) end
    local rows=board.results
    for _,row in ipairs(rows) do row.name,row.offer=nil,nil end
    for name,s in pairs(Z.stopGuide) do
        local offer=board.offers[name]
        local match=q=="" or exact==name or s.search:find(q,1,true)
        if match and (q~="" or offer or pinned[name] or suggested==name) then
            local priority=exact==name and -2 or q~="" and name:lower():sub(1,#q)==q and -1 or
                pinned[name] or suggested==name and 13 or 14
            keep(rows,name,offer,priority)
        end
    end
    if not rows[1].name and q=="" then
        local main=Z.myFaction=="H" and {"Orgrimmar","Undercity"} or {"Stormwind","Ironforge"}
        main[3]="Blackrock Depths"
        for i,name in ipairs(main) do rows[i].name,rows[i].open=name,0 end
    end
    for i,b in ipairs(board.cards) do
        local row=rows[i]
        b:SetShown(row.name~=nil)
        b.place=row.name
        if row.name then
            local name,offer=row.name,row.offer
            local theme=Z.ThemeFor(name)
            W.Landscape(b.photo,theme[1])
            b.stop:SetText(Z.doors[name] and Z.doors[name].label or name)
            b.stop:SetTextColor(unpack(theme[2]))
            local reason=pinned[name] and "Pinned" or suggested==name and why
            local detail=offer and (row.open.." open") or "Check for drivers"
            b.note:SetText(reason and reason.."   /   "..detail or detail)
            b.cost:SetText(offer and Z.Cost(offer.d.price) or "")
            b.tip=name.."\n"..(offer and "From "..Z.Cost(offer.d.price)..". Review a recommendation." or "Check for a current offer. No booking.")
        end
    end
    board.empty:SetShown(not rows[1].name)
    hint(saved and "Saved drivers only. Use Full board to change." or "Choose a stop to review an offer.")
end

local function detail()
    local b=p.offer
    local report=Z.RideChoices(place,saved)
    local timed=report.fastest and "fastest" or "line"
    local choice=mode=="time" and timed or mode
    local d=report[choice]
    local theme=Z.ThemeFor(place)
    b.place:SetText(Z.doors[place] and Z.doors[place].label or place)
    b.sub:SetText(report.open..(saved and " eligible saved" or " eligible")..(report.open==1 and " driver" or " drivers").."    /    "..Z.WorldLabel())
    W.Landscape(b.photo,theme[1])
    b.driver:SetText(d and d.name or report.open>0 and "Timing unavailable" or "No match yet")
    b.rating:SetText(d and Z.ScoreSource(d) or report.open>0 and "Choose value or price" or report.reason)
    b.cost:SetText(d and Z.Cost(d.price) or "")
    b.line:SetWidth(d and 211 or 332)
    b.line:SetText(d and ((d.queueKnown and d.queue.." ahead" or "Queue unknown").."   /   "
        ..(d.team and d.team.." in crew" or "Crew unknown")) or "Check nearby stops or set an alert.")
    local eta=Z.WaitText(d)
    b.time:SetText(eta and ("Estimated ritual   "..eta) or d and "No recent ritual times" or Z.net.scan and "Listening for new offers" or "Alerts last ten minutes")
    b.time:SetTextColor(unpack(eta and C.mint or C.muted))
    b.tabs[2].label:SetText(report.fastest and "Fastest" or "Queue")
    for i,t in ipairs(b.tabs) do
        W.Paint(t,mode==t.key)
        W.Enable(t,i~=2 or report[timed] or mode=="time")
    end
    if b.d and d and b.d.key~=d.key then W.FadeIn(b.card) end
    b.d,b.choice,b.action=d,choice,d and "quote" or report.open>0 and "picks" or "alert"
    b.go.label:SetText(d and ("Review ride   /   "..Z.Cost(d.price)) or report.open>0 and "Compare choices" or "Set a ride alert")
    hint(eta and "Invite and travel time may vary." or "Every booking requires your confirmation.")
end

local function paint()
    local chosen=place~=nil
    p.home:SetShown(not chosen)
    p.offer:SetShown(chosen)
    p.extra.label:SetText(chosen and "Nearby" or "Explore")
    local status=Z.DiscoveryHealth()
    p.network:SetText(status)
    p.network:SetTextColor(unpack(status=="Live" and C.mint or C.gold))
    if chosen then detail() else home(true) end
    lastPaint,paintedRevision=GetTime(),Z.viewRevision
end
function W.ExpressTick(now)
    if not W.ExpressShown() then return end
    if Z.ride or Z.drive.active or pending() then W.HideExpress() return end
    if paintedRevision~=Z.viewRevision or now-lastPaint>=2 then paint() end
end
local function choose(dest,noScan)
    noteUntil=nil
    p.home.input:ClearFocus()
    if Z.net.scan then Z.StopScan() end
    place=dest
    if dest and not noScan then Z.StartScan(place,true) end
    paint()
    W.FadeIn(dest and p.offer or p.home)
end
local function review()
    local b=p.offer
    local press=b.press
    b.press=nil
    if not b:IsVisible() then return end
    if press and (press.place~=place or press.d~=b.d or press.choice~=b.choice or press.action~=b.action) then
        return W.ExpressAlert("The offer changed. Check it again.")
    end
    if Z.ride or pending() then return W.Show("trip") end
    if Z.drive.active then return W.Show("drive") end
    if b.action=="alert" then return W.OpenAlerts(place,"express",saved) end
    if b.action=="picks" then return W.OpenChoices(place,"express",saved) end
    local r=Z.RideChoices(place,saved)
    if b.d~=r[b.choice] or b.choice=="line" and r.fastest or not Z.QuoteValid(b.d,true) then
        paint()
        return W.ExpressAlert("The offer changed. Check it again.")
    end
    W.Review(b.d,Z.pickNames[b.choice],saved,nil,b.choice)
end

function W.PositionExpress()
    if not p then return end
    p:SetScale(math.max(.4,math.min(W.ComfortScale(),(UIParent:GetWidth()-12)/400,(UIParent:GetHeight()-12)/504)))
    p:ClearAllPoints()
    p:SetPoint("CENTER",UIParent,"CENTER",tonumber(Z.char.expressX) or 0,tonumber(Z.char.expressY) or 0)
end
local function build()
    p=CreateFrame("Frame","ZuberExpress",UIParent)
    W.express=p
    p:Hide()
    p:SetSize(400,504)
    p:SetFrameStrata("DIALOG")
    p:SetClampedToScreen(true)
    p:SetMovable(true)
    p:EnableMouse(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart",function(self) self:StartMoving() end)
    p:SetScript("OnDragStop",function(self)
        self:StopMovingOrSizing()
        local x,y=self:GetCenter()
        local cx,cy=UIParent:GetCenter()
        if x and cx then Z.char.expressX,Z.char.expressY=x-cx/self:GetScale(),y-cy/self:GetScale() end
    end)
    p:SetScript("OnHide",function()
        Z.net.want=nil
        Z.StopScan()
        p.home.offers=nil
        for _,row in ipairs(p.home.results) do row.offer=nil end
        W.UpdateTracker()
    end)
    table.insert(UISpecialFrames,"ZuberExpress")
    pic(p,"ExpressSky",0,0,400,504,nil,"BACKGROUND")
    pic(p,"Mark",17,14,37,37)
    text(p,"Zuber",61,15,84,31,22,C.white,true)
    text(p,"EXPRESS",145,19,81,25,12,C.mint,true)
    p.network=text(p,"",224,16,76,28,12,C.mint,true,"RIGHT")
    button(p,313,15,30,30,"","Cog",function() W.Show("access") end,"Icon")
    button(p,352,15,30,30,"","X",W.HideExpress,"Icon")
    local h=W.Group(p,0,0,400,411)
    p.home=h
    text(h,"Where to?",21,60,341,40,26,C.white,true)
    h.input=W.Input(h,18,110,364,"Destination or shortcut",60,true)
    h.input:HookScript("OnTextChanged",function()
        if not editing and not place and W.ExpressShown() then home() end
    end)
    h.input:SetScript("OnEnterPressed",function(self)
        local dest=Z.ScanPlace(self:GetText())
        if dest then choose(dest) else W.ExpressAlert("Choose a stop from the results.") end
    end)
    h.cards,h.results={},{}
    for i=1,3 do
        local b=W.At(CreateFrame("Button",nil,h),h,18,166+81*(i-1),364,73)
        h.cards[i]=b
        h.results[i]={}
        b.base=pic(b,"ExpressRow",0,0,364,73,nil,"BACKGROUND")
        b.photo=pic(b,"StampTown",10,10,77,53)
        b.stop=text(b,"",98,10,190,28,15,C.white,true)
        b.note=text(b,"",98,37,240,24,12,C.soft)
        b.cost=text(b,"",269,11,82,26,13,C.gold,true,"RIGHT")
        pic(b,"Next",330,39,17,17,C.mint)
        W.Tip(b)
        b:HookScript("OnEnter",function() b.base:SetTexture(W.art.."ExpressGlass") end)
        b:HookScript("OnLeave",function() b.base:SetTexture(W.art.."ExpressRow") end)
        b:SetScript("OnMouseDown",function() b.down=b.place end)
        b:SetScript("OnHide",function() b.down=nil b.base:SetTexture(W.art.."ExpressRow") end)
        b:SetScript("OnClick",function()
            local dest=b.down or b.place
            b.down=nil
            if dest and dest==b.place and b:IsVisible() then choose(dest) end
        end)
    end
    h.empty=W.Group(h,18,167,364,232)
    pic(h.empty,"StampGrove",126,27,112,79)
    text(h.empty,"No matching destination",8,122,348,32,17,C.white,true,"CENTER")
    text(h.empty,"Try a city, dungeon or shortcut like BRD.",7,160,350,30,13,C.soft,false,"CENTER")
    local b=W.Group(p,0,0,400,411)
    p.offer=b
    b.back=button(b,18,68,34,35,"","Prev",function() choose(nil) end,"Icon")
    b.place=text(b,"",63,59,321,37,21,C.white,true)
    b.sub=text(b,"",64,94,318,25,13,C.soft)
    local f=W.Group(b,18,134,364,168)
    b.card=f
    pic(f,"ExpressGlass",0,0,364,168,nil,"BACKGROUND")
    b.photo=pic(f,"StampTown",14,15,101,68)
    b.driver=text(f,"",129,17,222,28,17,C.white,true)
    b.rating=text(f,"",129,47,222,25,13,C.soft)
    b.line=text(f,"",16,97,230,25,13,C.soft)
    b.time=text(f,"",16,126,330,24,13,C.mint,true)
    b.cost=text(f,"",223,87,124,41,21,C.gold,true,"RIGHT")
    b.tabs={}
    for i,key in ipairs({"value","time","cheapest"}) do
        local t=button(b,18+(i-1)*124,315,116,37,({"Best value","Fastest","Cheapest"})[i],nil,function()
            if mode~=key then mode=key noteUntil=nil paint() W.FadeIn(f) end
        end,"Button",12)
        t.key=key
        b.tabs[i]=t
    end
    b.go=button(b,18,366,364,46,"Review",nil,review,"Primary",15)
    b.go:HookScript("OnMouseDown",function()
        b.press={place=place,action=b.action,choice=b.choice,d=b.d}
    end)
    b.go:HookScript("OnHide",function() b.press=nil end)
    p.hint=text(p,"",13,416,374,29,12,C.muted,false,"CENTER")
    p.board=button(p,18,451,128,36,"Full board","Sort",function() W.ShowOpening(place,saved) end)
    p.alerts=button(p,154,451,102,36,"Alerts","Clock",function() W.OpenWatchList() end)
    p.extra=button(p,264,451,118,36,"All stops","Pin",function()
        if place then W.OpenNearby(place,saved,"express") else W.OpenStops(h.input:GetText()) end
    end)
end

function W.OpenExpress(input,restore)
    W.HideStudio()
    if W.ExpressShown() and (not input or input=="") then return W.HideExpress() end
    if Z.ride or pending() then return W.Show("trip") end
    if Z.drive.active then return W.Show("drive") end
    W.guideDue=nil
    if W.guide then W.guide:Hide() end
    if not p then build() end
    if not restore or not mode then
        mode=Z.db.lowestMatch and "cheapest" or "value"
        saved=W.saved
    end
    local dest=Z.ScanPlace(input)
    if Z.IsOpen() then W.window:Hide() end
    if not restore then
        editing=true
        p.home.input:SetText(dest and "" or input or "")
        editing=nil
    end
    W.PositionExpress()
    p:Show()
    W.UpdateTracker()
    choose(dest,restore)
    W.FadeIn(p)
    Z.Discover()
end
