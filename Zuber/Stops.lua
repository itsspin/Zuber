local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local guide,known={},{}
local categories={"For you","Cities","Dungeons","Raids","Zones","All"}
local category={City=2,Dungeon=3,Raid=4,Zone=5}
local panel,mode,page,results,total,opening
local pageSize=8
local maxPins=12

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
    if a.rank~=b.rank then return a.rank<b.rank end
    if a.open~=b.open then return a.open>b.open end
    return a.dest<b.dest
end
local horde={"Orgrimmar","Undercity","Thunder Bluff"}
local alliance={"Stormwind","Ironforge","Darnassus"}
local travel={"Blackrock Depths","Dire Maul","Stratholme","Gadgetzan","Booty Bay"}

-- One traversal regardless of how many stops the user browses. A nearby
-- drop-off never counts as an opening at a confirmed entrance.
local function refresh()
    local input=Z.Trim(panel.search:GetText())
    local q=input:lower()
    local target=Z.ScanPlace(input)
    local pins,recent=Z.char.pinnedStops,Z.char.recentStops
    local picks=mode==1 and q=="" and Z.StopSuggestions()
    local cities=Z.myFaction=="H" and horde or alliance
    local now=GetTime()
    for _,s in ipairs(guide) do
        s.open,s.price,s.busy,s.old,s.area=0,nil,nil,nil,nil
        s.pin,s.last=find(pins,s.dest),find(recent,s.dest)
    end
    for _,d in pairs(Z.rows) do
        local s=known[d.dest]
        if s and d.key~=Z.me and Z.Visible(d) then
            if not Z.ExactStop(d,d.dest) then s.area=true
            elseif not Z.Available(d) then s.busy=true
            elseif Z.NeedsReply(d,now) then s.old=true
            else
                s.open=s.open+1
                s.price=math.min(d.price,s.price or d.price)
            end
        end
    end
    local list=results or {}
    local n=0
    for _,s in ipairs(guide) do
        local include=mode==6 or mode==category[s.category]
        s.rank=0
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
        if include then n=n+1 list[n]=s end
    end
    for i=#list,n+1,-1 do list[i]=nil end
    table.sort(list,order)
    results,total=list,math.max(1,math.ceil(n/pageSize))
    page=math.min(page,total)
end

local function choose(b,pin)
    local place=b.place
    local control=pin and b.pin or b
    local pressed=control.pressed
    control.pressed=nil
    if not place or not b:IsVisible() then return end
    if pressed and pressed~=place then return W.Alert("The stops moved. Select your destination again.") end
    if pin then
        local ok,why=Z.PinStop(place)
        if not ok then return W.Alert(why) end
        W.Draw()
        return W.Alert(find(Z.char.pinnedStops,place) and ("Pinned "..place.." to Ride.") or ("Unpinned "..place.."."))
    end
    if Z.ride then return W.Show("trip") end
    W.SelectSpot(place,false,false)
end

local function card(index)
    local b=W.At(CreateFrame("Button",nil,panel),panel,24+(index-1)%2*382,218+math.floor((index-1)/2)*86,370,78)
    b.bg=pic(b,"Spot",0,0,370,78,nil,"BACKGROUND")
    b.image=pic(b,"StampGrove",11,11,79,56)
    b.placeName=text(b,"",103,9,222,25,15,C.white,true)
    b.info=text(b,"",103,33,253,19,12,C.muted)
    b.status=text(b,"",103,52,253,19,12,C.mint,true)
    b.pin=button(b,326,7,35,30,"","Star",function() choose(b,true) end,"Clear")
    b.pin:HookScript("OnMouseDown",function() b.pin.pressed=b.place end)
    b:SetScript("OnMouseDown",function() b.pressed=b.place end)
    b:SetScript("OnClick",function() choose(b,false) end)
    b:SetScript("OnEnter",function() b.bg:SetTexture(W.art.."SpotActive") end)
    b:SetScript("OnLeave",function() b.bg:SetTexture(W.art.."Spot") end)
    W.Tip(b.pin)
    W.Tip(b)
    return b
end

function W.StopsPage(delta)
    local n=math.max(1,math.min(page+delta,total))
    if n~=page then page=n W.Draw() W.FadeIn(panel) end
end

function W.BuildStops(root)
    panel=W.Group(root,0,0,800,565)
    W.stops=panel
    panel:Hide()
    text(panel,"Destinations",27,71,300,41,28,C.white,true)
    panel.suggestions=button(panel,283,76,138,33,"Picks on","Signal",function()
        Z.char.suggestionsOff=not Z.char.suggestionsOff or nil
        page=1
        W.Draw()
        W.FadeIn(panel)
    end)
    W.Tip(panel.suggestions,"Suggest stops on Ride and For you using your quest log, group check-ins and recent trips. All suggestions stay local. Pins stay first.")
    panel.back=button(panel,431,76,124,33,"Back to Ride","Prev",function() W.Show("find") end)
    panel.search=W.Input(panel,25,116,372,"City, dungeon, zone or shortcut",60,true)
    panel.search:HookScript("OnTextChanged",function(self)
        if opening or not panel:IsVisible() then return end
        mode,page=self:GetText()~="" and 6 or 1,1
        W.Draw()
    end)
    panel.search:SetScript("OnEnterPressed",function(self)
        local exact=Z.ScanPlace(self:GetText())
        if not results[1] then return end
        if #results==1 or exact==results[1].dest then
            if Z.ride then return W.Show("trip") end
            W.SelectSpot(results[1].dest,false,false)
        else W.Alert("Choose a destination below to check its listings.") end
    end)
    panel.count=text(panel,"",410,117,145,40,14,C.mint,true,"CENTER")
    panel.tabs,panel.cards={},{}
    local x=25
    for i,label in ipairs(categories) do
        local width=({104,86,111,83,84,63})[i]
        panel.tabs[i]=button(panel,x,170,width,35,label,nil,function()
            mode,page=i,1
            panel.search:ClearFocus()
            W.Draw()
        end)
        x=x+width+6
    end
    panel.prev=button(panel,637,170,34,34,"","Prev",function() W.StopsPage(-1) end,"Icon")
    panel.page=text(panel,"",672,170,68,34,12,C.soft,true,"CENTER")
    panel.next=button(panel,741,170,34,34,"","Next",function() W.StopsPage(1) end,"Icon")
    for i=1,pageSize do panel.cards[i]=card(i) end
    panel.empty=text(panel,"No stops match. Clear your search or choose All.",45,341,710,40,16,C.soft,true,"CENTER")
end

function W.OpenStops(input)
    if Z.ride then return W.Show("trip") end
    input=type(input)=="string" and Z.Trim(input) or ""
    mode,page,opening=input=="" and 1 or 6,1,true
    if not panel then
        if not W.window then W.Build() end
        W.BuildStops(W.window)
    end
    panel.search:SetText(input)
    opening=nil
    W.Show("stops")
end

function W.DrawStops()
    refresh()
    panel.suggestions.label:SetText(Z.char.suggestionsOff and "Picks off" or "Picks on")
    W.Paint(panel.suggestions,not Z.char.suggestionsOff)
    panel.count:SetText(#results..(#results==1 and " stop" or " stops"))
    panel.page:SetText(page.." / "..total)
    W.Enable(panel.next,page<total)
    W.Enable(panel.prev,page>1)
    panel.empty:SetShown(#results==0)
    for i,b in ipairs(panel.tabs) do W.Paint(b,mode==i) end
    for i,b in ipairs(panel.cards) do
        local s=results[(page-1)*pageSize+i]
        b:SetShown(s~=nil)
        b.place=s and s.dest
        if s then
            local theme=Z.ThemeFor(s.dest)
            if b.theme~=theme then
                b.theme=theme
                b.image:SetTexture(W.art..theme[1])
                b.placeName:SetTextColor(unpack(theme[2]))
            end
            b.placeName:SetText(s.dest)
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
            b.tip=(Z.doors[s.dest] and Z.doors[s.dest].label or s.dest)
                ..(reason and ("\n"..reason.."   /   Only visible to you.") or "")
                .."\nCheck listings and compare prices. You confirm the booking."
        end
    end
    if mode==1 and not Z.char.suggestionsOff then
        return "Pins come first. Picks use your quest log, group and recent trips."
    end
    return "Star a stop to pin it on Ride. Select a card to check drivers."
end
