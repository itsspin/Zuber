local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local p,page,light= nil,1,false
local last,sorted
local function signal(s)
    if s.calls and s.calls>0 then
        return s.calls..(s.calls==1 and " call" or " calls").." in 5 min"..(s.queue>0 and ("   /   "..s.queue.." in line") or "")
    end
    if s.queue>0 then return s.queue.." in line" end
    if s.paid>0 then return s.paid..(s.paid==1 and " paid ride" or " paid rides").." in 7 days" end
    if s.count==0 then return "No recent listings" end
    if s.open==0 then return "All drivers busy" end
    if s.open==1 then return "One open driver" end
    return "No line reported"
end

function W.TrackingLine()
    local spot=Z.TrackedSpot()
    if spot then
        local m=Z.Market(spot)
        return "Tracking  "..spot.."    /    "..m.open.." open"
    end
end

function W.ScoutHint(active)
    if not active and Z.TrackedSpot() then return "Travel to your spot first. Check the destination before going live." end
    local here=active and Z.PlaceInfo(Z.drive.dest) or W.setup.guide.dest
    for _,s in ipairs(Z.Scout().rows) do
        if s.dest~=here and s.open<2 and (s.live>0 or (not active and s.paid>0)) then
            return "Scout "..s.dest.."    /    "..s.open.." open    /    "..signal(s)
        end
    end
    if active then return "" end
end

function W.OpenScout()
    page,light=1,false
    W.Show("market")
end

function W.ScoutPage(delta)
    page=math.max(1,page+delta)
    W.Draw()
end

local function track(row)
    local down=row.down
    row.down=nil
    if not row:IsVisible() or not row.dest then return end
    local dest=row.dest
    local pinned=Z.TrackedSpot()
    if down and (down.dest~=dest or down.pin~=pinned or down.world~=Z.MarketWorld()) then
        return W.Alert("The board changed. Check the destination again.")
    end
    if pinned==dest then
        Z.TrackSpot(nil)
    elseif Z.Scout().index[dest] then
        Z.TrackSpot(dest)
    else
        W.Draw()
        return W.Alert("This stop has no recent information.")
    end
    page=1
    W.Draw()
    W.FadeIn(p.top)
    W.Alert(pinned==dest and "Tracking cleared." or "Tracking "..dest..". Your listing and fare are unchanged.")
end

local function card(parent,y,hero)
    local height=hero and 84 or 58
    local r=W.Group(parent,24,y,752,height)
    pic(r,hero and "SpotActive" or "Surface",0,0,752,height,nil,"BACKGROUND")
    r.scene=pic(r,"Grove",12,hero and 12 or 8,hero and 86 or 61,hero and 60 or 42)
    local x=hero and 115 or 88
    if hero then
        r.label=text(r,"",x,6,253,19,12,C.mint,true)
        r.meter=W.Meter(r,378,67,85,5)
    end
    r.title=text(r,"",x,hero and 26 or 5,365-x,24,hero and 17 or 15,C.white,true)
    r.note=text(r,"",x,hero and 52 or 30,372-x,20,12,C.soft)
    r.open=text(r,"",378,hero and 18 or 6,115,23,14,C.mint,true)
    r.busy=text(r,"",378,hero and 43 or 30,115,20,12,C.muted)
    r.fare=text(r,"",479,hero and 18 or 6,131,23,14,C.gold,true,"RIGHT")
    r.unit=text(r,"",473,hero and 43 or 30,137,20,12,C.muted,false,"RIGHT")
    r.track=button(r,623,(height-34)/2,115,34,"Track","Pin",function() track(r) end)
    W.Tip(r.track,"Pin this destination for this session. Travel there and check your location before starting a shift.")
    r.track:HookScript("OnMouseDown",function()
        r.down={dest=r.dest,pin=Z.TrackedSpot(),world=Z.MarketWorld()}
    end)
    return r
end

function W.BuildScout(root)
    p=W.Group(root,0,0,800,616)
    W.market=p
    p:Hide()
    text(p,"Scout spots",27,79,310,40,28,C.white,true)
    p.scope=text(p,"",28,123,509,30,14,C.soft)
    p.back=button(p,336,83,140,34,"Drive","Prev",function() W.Show("drive") end)
    p.top=card(p,167,true)
    p.label=text(p,"",26,258,235,36,16,C.white,true)
    p.order=button(p,268,259,170,34,"Fewest open","Sort",function()
        light,page=not light,1
        W.Draw()
    end)
    W.Tip(p.order,"Prioritize the fewest open drivers. The top card stays on the best lead or your tracked spot.")
    p.refresh=button(p,449,259,135,34,"Refresh","Refresh",W.Refresh)
    W.Tip(p.refresh,"Ask for listings without starting a shift. While driving, fresh listings arrive passively.")
    p.prev=button(p,615,259,34,34,"","Prev",function() W.ScoutPage(-1) end,"Icon")
    p.counter=text(p,"",650,259,91,34,13,C.soft,true,"CENTER")
    p.next=button(p,742,259,34,34,"","Next",function() W.ScoutPage(1) end,"Icon")
    p.rows={}
    for i=1,4 do p.rows[i]=card(p,302+(i-1)*65) end
    p.empty=text(p,"",26,359,748,63,15,C.soft,false,"CENTER")
    p.empty:SetWordWrap(true)
end

local function paint(r,s,tracked)
    r:SetShown(s~=nil)
    if not s then r.dest=nil return end
    local moved=r.dest~=s.dest
    r.dest=s.dest
    local art=W.Scene(s)
    if art~=r.art then r.art=art r.scene:SetTexture(W.art..art) end
    if r.label then
        if moved then W.FadeIn(r) end
        r.meter:SetShown(s.count>0)
        W.Fill(r.meter,s.count>0 and s.open/s.count or 0,C.mint)
        r.label:SetText(tracked and "TRACKING" or (s.calls or 0)>0 and "RIDER INTEREST" or s.live>0 and "CHECK THIS SPOT"
            or s.paid>0 and "YOUR PAST RIDES" or "COVERAGE")
    end
    r.title:SetText(s.dest)
    r.note:SetText(signal(s))
    r.open:SetText(s.open.." open")
    r.open:SetTextColor(unpack(s.open==0 and C.lilac or C.mint))
    r.busy:SetText(s.busy.." busy")
    r.fare:SetText(s.mean and Z.Cost(s.mean) or "No quotes")
    r.fare:SetTextColor(unpack(s.mean and C.gold or C.muted))
    r.unit:SetText(s.count>1 and "Average fare" or s.count==1 and "Listed fare" or "")
    r.track.label:SetText(tracked and "Untrack" or "Track")
    W.Paint(r.track,tracked)
end

local function order(a,b)
    if a.open~=b.open then return a.open<b.open end
    if a.live~=b.live then return a.live>b.live end
    return a.dest<b.dest
end

function W.DrawScout()
    local board=Z.Scout()
    local pin=Z.TrackedSpot()
    local top=board.rows[1]
    if pin then top=board.index[pin] end
    if not top and pin then
        local _,_,category=Z.PlaceInfo(pin)
        top={dest=pin,category=category,open=0,busy=0,count=0,paid=0,queue=0,live=0}
    end
    local world=Z.MarketWorld()
    p.scope:SetText(world~="" and (Z.worldNames[world:byte()-63].."    /    Ads under 2 min    /    Other drivers")
        or "Select your realm in Settings to see local fares.")
    paint(p.top,top,pin~=nil)
    local rows=board.rows
    if light then
        if last~=board then
            last,sorted=board,{}
            for i,s in ipairs(rows) do sorted[i]=s end
            table.sort(sorted,order)
        end
        rows=sorted
    end
    local n=#rows-((top and board.index[top.dest]) and 1 or 0)
    local pages=math.max(1,math.ceil(n/4))
    page=math.min(pages,page)
    p.label:SetText(top and "Other stops  ("..n..")" or "Local coverage")
    W.Paint(p.order,light)
    W.Enable(p.prev,page>1)
    W.Enable(p.next,page<pages)
    W.Enable(p.refresh,not Z.drive.active and not Z.ride)
    p.counter:SetText(page.."  /  "..pages)
    local index=0
    local start=4*(page-1)
    for _,s in ipairs(rows) do
        if s~=top then
            index=index+1
            if index>start then paint(p.rows[index-start],s,false) end
            if index==start+4 then break end
        end
    end
    for i=index-start+1,4 do paint(p.rows[i]) end
    p.empty:SetShown(n==0)
    if n==0 then
        p.empty:SetText(world=="" and "Choose a realm before comparing destinations."
            or top and "New stops will appear here as drivers check in."
            or "Listening for recent offers.\nYou can scout once drivers report a spot or you have a paid ride here.")
    end
    return next(Z.Calls()) and "Calls show recent interest. Riders may have already found a summon."
        or "Drivers report their own queues. A quiet spot may have few riders too."
end
