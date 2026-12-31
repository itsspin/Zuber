local _,Z=...
local W=Z.ui
local C,text,pic,button=W.c,W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local p,place,saved,quote,rules,previous

local function apply()
    local value=Z.Trim(p.amount:GetText())
    local cap=Z.ParseGold(value)
    if value~="" and not cap then
        return W.Alert("Use gold, for example 1.25 for 1g 25s. Leave blank for no limit.")
    end
    Z.char.fareLimit=cap
    p.amount:SetText(Z.GoldInput(cap))
    p.amount:ClearFocus()
    Z.Changed()
    W.Draw()
    W.Alert(cap==0 and "Free rides only." or cap and ("Limit saved at "..Z.Cost(cap).." per ride.") or "Fare limit cleared.")
end

local function pick(row)
    local d=row.d
    if not d or row.down and row.down~=d or not Z.QuoteValid(d,true) then
        row.down=nil
        W.Draw()
        return W.Alert("This offer changed. Check the driver and fare again.")
    end
    row.down=nil
    local options=Z.Compare(place,saved,rules).options
    for _,candidate in ipairs(options) do
        if candidate==d then return W.Review(d,"Price comparison",saved,rules) end
    end
    W.Draw()
    W.Alert("That fare is no longer in the comparison.")
end

local skipLabels={{"conditions","outside alert"},{"busy","busy"},{"over","over limit"},{"short","short on gold"},{"area","area only"},{"old","outdated"},
    {"risk","rating alert"},{"retry","recent miss"},{"unsaved","unsaved"}}
local function explain(report)
    local reasons={}
    for _,pair in ipairs(skipLabels) do
        local n=report[pair[1]]
        if n then reasons[#reasons+1]=n.." "..pair[2] end
    end
    if #reasons==0 then return report.open>0 and "Every visible offer here qualifies." or "No visible listings for this destination." end
    return "Skipped   /   "..table.concat(reasons,"   /   ")
end

function W.BuildCompare(root)
    p=W.Group(root,0,0,800,566)
    W.compare=p
    p:Hide()
    p.back=button(p,26,79,98,34,"Back","Prev",function()
        W.Show(previous or (quote and W.quote==quote and "trip" or "find"))
    end)
    p.title=text(p,"",142,74,423,43,25,C.white,true)
    p.picks=button(p,425,79,129,34,"Ride picks","Sort",function()
        W.OpenChoices(place,"compare",saved,rules)
    end)
    W.Tip(p.picks,"Compare value, queue timing and price before requesting.")
    p.hint=text(p,"",29,121,555,26,14,C.soft)
    pic(p,"Sheet",25,164,750,93,nil,"BACKGROUND")
    text(p,"Fare limit",46,177,231,27,17,C.white,true)
    p.limit=text(p,"",46,206,234,31,13,C.muted)
    p.amount=W.Input(p,282,189,140,"Gold",10)
    p.amount:SetScript("OnEnterPressed",apply)
    p.save=button(p,433,190,95,40,"Apply",nil,apply,"Primary",13)
    p.clear=button(p,537,190,83,40,"Clear",nil,function() p.amount:SetText("") apply() end)
    p.route=button(p,629,190,125,40,"Routes","Pin",function()
        if place and Z.ScanPlace(place)==place then W.OpenAlerts(place,"compare",saved,rules) else W.OpenRoutes() end
    end)
    W.Tip(p.save,"1.25 means 1g 25s. Use 0 for free rides only. Your gold and budget stay private.")
    W.Tip(p.route,"A route's remaining budget can lower the effective fare limit.")
    p.label=text(p,"",28,266,553,31,17,C.white,true)
    p.count=text(p,"",595,266,175,31,14,C.mint,true,"RIGHT")
    p.reason=text(p,"",28,298,745,23,12,C.soft)
    p.excluded=text(p,"",28,321,745,22,12,C.muted)
    p.empty=W.Group(p,25,357,750,173)
    pic(p.empty,"Sheet",0,0,750,173,nil,"BACKGROUND")
    p.empty.title=text(p.empty,"",20,23,710,32,17,C.white,true,"CENTER")
    p.empty.note=text(p.empty,"",20,58,710,30,13,C.soft,false,"CENTER")
    p.browse=button(p.empty,267,105,216,42,"Browse destinations","Search",function()
        if place then W.SelectSpot(place,false,false) else W.Show("find") end
    end,"Primary")
    p.rows={}
    for i=1,3 do
        local row=W.Group(p,25,352+68*(i-1),750,62)
        p.rows[i]=row
        row.bg=pic(row,"Spot",0,0,750,62,nil,"BACKGROUND")
        row.icon=pic(row,"Signal",17,21,20,20,C.mint)
        row.name=text(row,"",51,6,299,25,15,C.white,true)
        row.note=text(row,"",51,31,421,23,12,C.soft)
        row.badge=text(row,"",326,6,146,25,12,C.mint,true,"RIGHT")
        row.fare=text(row,"",474,11,132,40,16,C.gold,true,"RIGHT")
        row.review=button(row,623,13,111,36,"Review ride",nil,function() pick(row) end)
        W.Tip(row.review,"Check this driver and the full fare before sending a request.")
        row.review:HookScript("OnMouseDown",function() row.down=row.d end)
        row.review:HookScript("OnHide",function() row.down=nil end)
    end
end

function W.OpenCompare(d,from,dest,onlySaved,filters)
    if Z.ride then return W.Show("trip") end
    quote=d
    previous=from
    rules=d and W.quoteRules or filters
    place=dest or d and d.dest or W.spot or W.scanPlace
    saved=d and W.quoteSaved or not d and W.saved
    if onlySaved~=nil then saved=onlySaved end
    W.Show("compare")
    p.amount:SetText(Z.GoldInput(Z.char.fareLimit))
end

function W.DrawCompare()
    local cap=Z.char.fareLimit
    local alert=place and Z.ScanPlace(place)==place
    p.picks:SetShown(not not (alert and previous~="choices" and not Z.drive.active))
    p.route.label:SetText(alert and "Ride alert" or "Routes")
    p.route.icon:SetTexture(W.art..(alert and "Clock" or "Pin"))
    p.route.tip=alert and "Choose a maximum fare, queue and crew size. Watch for one opening." or "Plan a route and set a trip budget."
    p.title:SetText(quote and "Why this driver?" or "Compare fares")
    p.hint:SetText("Private per character. Your balance and limits stay on your device.")
    p.limit:SetText(cap==0 and "Free rides only" or cap and Z.Cost(cap).." per ride" or "No limit per ride")
    local report=place and Z.Compare(place,saved,rules)
    local best=report and report.best
    p.label:SetText(place and ((Z.doors[place] and Z.doors[place].label or place).."    /    Lowest fares") or "How Instant Match works")
    p.count:SetText(report and report.open.." eligible" or "")
    local method=Z.db.lowestMatch and "Lowest eligible fare first. Ties weigh replies, crew, queue and your own trips."
        or "Balanced matching weighs fare, queue, crew, replies and your own experience."
    p.reason:SetText(method)
    p.excluded:SetText(report and explain(report)
        or "Busy, old and over-limit offers stay visible in the full list. Rating alerts require review.")
    local hasBest=false
    for i,row in ipairs(p.rows) do
        local d=report and report.options[i]
        row.d=d
        row:SetShown(d~=nil)
        if d then
            local isBest=best==d
            hasBest=hasBest or isBest
            local current=quote and quote.key==d.key and quote.price==d.price
            row.bg:SetTexture(W.art..(isBest and "SpotActive" or "Spot"))
            row.name:SetText(d.name)
            row.badge:SetText(isBest and "Instant Match" or current and "Selected" or "")
            row.fare:SetText(Z.Cost(d.price))
            local direct=Z.ListingHealth(d)=="direct"
            row.note:SetText((direct and "Direct reply" or "Recent listing").."   /   "..(d.queueKnown and d.queue.." ahead" or "Queue unknown").."   /   "
                ..(d.team and d.team.." in crew" or "Crew unknown"))
            row.review.label:SetText(current and "Your quote" or "Review ride")
            row.review.style=isBest and "Primary" or "Button"
            W.Paint(row.review,false)
        end
    end
    p.empty:SetShown(not best)
    if not best then
        p.empty.title:SetText(report and report.reason or "Pick a spot to compare live fares")
        p.empty.note:SetText(place and "Browse all offers, scan again, or watch this spot for an opening."
            or "Choose a destination, then open Fare limit or Compare on a quote.")
        p.browse.label:SetText(place and "View all offers" or "Browse destinations")
    end
    if best and not hasBest then return "Balanced match   /   "..best.name.."   /   "..Z.Cost(best.price)..". Showing the three lowest fares." end
    if best and quote and quote.key~=best.key then return "Your pick   /   "..quote.name.."   /   "..Z.Cost(quote.price)..". You can return to your original quote." end
    return "Review a fare before requesting. No gold or requests are sent here."
end
