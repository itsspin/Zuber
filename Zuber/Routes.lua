local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,button,pic=W.Text,W.Button,W.Pic
local unpack=unpack or table.unpack
local maxStops=5

-- One local itinerary. Store settled amounts on the stops themselves, never
-- a second mutable balance or a driver identity. Zero is a real free receipt.
local function valid(value,high)
    return type(value)=="number" and value>=0 and value<=high and value%1==0
end

local function copy(route)
    if type(route)~="table" or type(route.stops)~="table"
        or #route.stops<1 or #route.stops>maxStops then return end
    if route.budget~=nil and not valid(route.budget,99999999) then return end
    if route.any and (route.any~=true or not route.budget) then return end
    local plan={any=route.any,budget=route.budget,stops={}}
    for i=1,#route.stops do
        local stop=route.stops[i]
        if type(stop)~="table" or type(stop.dest)~="string" or #stop.dest>60
            or Z.ScanPlace(stop.dest)~=stop.dest then return end
        local row={dest=stop.dest}
        if stop.paid~=nil then
            if not valid(stop.paid,99999999) or not valid(stop.tip,99999999999) then return end
            row.paid,row.tip=stop.paid,stop.tip
        end
        plan.stops[i]=row
    end
    return plan
end

function Z.InitRoute()
    Z.char.route=copy(Z.char.route)
end

local function totals(plan)
    local spent,finished,nextStop=0,0
    for i,s in ipairs(plan.stops) do
        if s.paid then
            spent,finished=spent+s.paid+s.tip,finished+1
        elseif not nextStop then nextStop=i end
    end
    return spent,finished,nextStop
end

local function applies(plan,d)
    for _,s in ipairs(plan.stops) do
        if not s.paid then
            if Z.ExactStop(d,s.dest) then return s end
            if not plan.any then return end
        end
    end
end

function Z.RouteLimit(d)
    local plan=Z.char.route
    if plan and plan.budget and d and applies(plan,d) then
        return math.max(0,plan.budget-totals(plan))
    end
end

-- Called only by the receipt path. A quote, listing change, summon, canceled
-- trade or restored receipt never consumes a leg, even on a return journey.
function Z.RouteComplete(r)
    if not r or not r.receipt or r.routeCounted or r.receipt~=Z.db.pass.history[1] then return end
    r.routeCounted=true
    local plan=Z.char.route
    local stop=plan and applies(plan,r.d)
    if not stop then return end
    stop.paid,stop.tip=r.receipt.price,r.receipt.tip or 0
    Z.Changed()
end

local presets={
    {"Dungeon tour","ZF","Maraudon","DM East","BRD"},
    {"Blackrock Mountain","BRD","LBRS","UBRS"},
    {"Dire Maul wings","DM East","DM West","DM North"},
    {"Plaguelands","Scholo","Strat Live","Strat UD"},
}
local p,draft,confirm
local function gold(value)
    return value>0 and Z.Cost(value) or "0c"
end

-- A peer can close the request just before the trade result arrives.
-- Hold the itinerary steady until the player settles or dismisses that ride.
local function booked()
    local trip=Z.summary and Z.summary.trip
    return Z.ride or (trip and not trip.receipt and trip.state=="arrived" and trip)
end

local function editing()
    return draft and not booked()
end

local function redraw()
    confirm=nil
    W.ClearAlert()
    W.Draw()
end

local function begin()
    if booked() then return end
    draft=copy(Z.char.route) or {stops={}}
    p.budget:SetText(Z.GoldInput(draft.budget))
    p.input:SetText("")
    redraw()
end

local function add()
    if not editing() or #draft.stops>=maxStops then return end
    local place=Z.ScanPlace(p.input:GetText())
    if not place then return W.Alert("Enter a specific destination or alias, such as Ironforge or BRD.") end
    table.insert(draft.stops,{dest=place})
    p.input:SetText("")
    p.input:ClearFocus()
    redraw()
end

local function preset(i)
    if not editing() or #draft.stops>0 then return end
    local data=presets[i]
    for j=2,#data do draft.stops[#draft.stops+1]={dest=Z.ScanPlace(data[j])} end
    p.input:SetText("")
    redraw()
    W.FadeIn(p.stops)
end

local function save()
    if not editing() then return end
    local raw=Z.Trim(p.budget:GetText())
    draft.budget=Z.ParseGold(raw)
    if not draft.budget and (raw~="" or draft.any) then
        return W.Alert(draft.any and "Any stop needs a budget. Enter gold or 0 for free rides."
            or "Enter up to 9,999.9999 gold or leave the budget blank.")
    end
    if Z.Trim(p.input:GetText())~="" then return W.Alert("Add the destination or clear it before saving.") end
    local plan=copy(draft)
    if not plan then return W.Alert("Add at least one stop before saving.") end
    Z.char.route,draft=plan,nil
    redraw()
    W.FadeIn(p.live)
end

local function clear()
    if booked() or draft or not Z.char.route then return end
    if not confirm or confirm<GetTime() then
        confirm=GetTime()+5
        W.Draw()
        return W.Alert("Select Clear again to remove your route and its progress.")
    end
    Z.char.route=nil
    begin()
end

local function candidate(plan,stop)
    return Z.Match(stop.dest,Z.MatchExclusions(stop.dest),false,plan.any)
end

-- At most five local comparisons, only while the page is visible. Never
-- start a search or send a request until the player presses a control.
local function best(plan,first,rows)
    local pick,driver
    for i,s in ipairs(plan.stops) do
        if not s.paid and (i==first or plan.any) then
            local d,why=candidate(plan,s)
            if rows then rows[i].driver,rows[i].why=d,why end
            if d and (not pick or d.price<driver.price) then pick,driver=i,d end
        elseif rows then rows[i].driver,rows[i].why=nil,nil end
    end
    return pick or first,driver
end

local function visit(index)
    if booked() then return W.Show("trip") end
    if Z.drive.active then return W.Show("drive") end
    local plan=Z.char.route
    if not plan or draft then return end
    local _,_,first=totals(plan)
    if not first then return end
    local primary=not index
    local d,why
    if primary then
        index,d=best(plan,first)
        if index~=p.pick then
            W.Draw()
            return W.Alert("The best opening changed. Review the new fare.")
        end
        why=p.rows[index].why
    else
        if not plan.any and index~=first then return end
        d,why=candidate(plan,plan.stops[index])
    end
    local s,f=plan.stops[index],p.rows[index]
    if s.paid then return end
    if d~=f.driver or (d and d.price~=f.price) then
        W.Draw()
        return W.Alert("This opening changed. Please review the new details.")
    end
    if d then return W.Review(d,why) end
    W.ShowOpening(s.dest)
    W.Scan(s.dest)
end

-- A scan button can become a review, or the lowest fare can change while
-- the button is held. Require a fresh press for a different recommendation.
local function bindVisit(b,index)
    b:SetScript("OnMouseDown",function(self)
        local i=index or p.pick
        local row=p.rows[i]
        self.press={i=i,driver=row and row.driver,price=row and row.price,label=self.label:GetText()}
    end)
    b:SetScript("OnClick",function(self)
        local down=self.press
        self.press=nil
        if not self:IsVisible() or not self:IsEnabled() then return end
        local i=index or p.pick
        local row=p.rows[i]
        if down and (i~=down.i or down.driver~=(row and row.driver) or down.price~=(row and row.price)
            or self.label:GetText()~=down.label) then
            return W.Alert("This opening changed. Please review the new details.")
        end
        visit(index)
    end)
end

local function buildRow(i)
    local f=W.Group(p.stops,0,(i-1)*61,465,56)
    pic(f,"Surface",0,0,465,56,nil,"BACKGROUND")
    f.scene=pic(f,"Town",10,9,55,38)
    f.name=text(f,"",77,5,256,23,14,C.white,true)
    f.note=text(f,"",77,28,270,20,12,C.soft)
    f.action=button(f,352,10,101,36,"Review")
    bindVisit(f.action,i)
    f.remove=button(f,418,10,36,36,"","X",function()
        if editing() and not draft.stops[i].paid then table.remove(draft.stops,i) redraw() end
    end,"Icon")
    W.Tip(f.remove,"Remove this stop from the plan.")
    f.done=pic(f,"TickCircle",418,13,30,30,C.mint)
    f.later=text(f,"Later",347,8,96,40,13,C.muted,true,"RIGHT")
    return f
end

local function buildEditor()
    local edit=W.Group(p,0,0,800,565)
    p.edit=edit
    p.input=W.Input(edit,24,177,350,"Destination or alias",60,true)
    p.input:SetScript("OnEnterPressed",add)
    p.add=button(edit,383,177,106,42,"Add","Plus",add)
    p.presets=W.Group(edit,24,257,465,302)
    p.presets.rows={}
    for i,data in ipairs(presets) do
        local b=button(p.presets,0,(i-1)*76,465,69,"",nil,function() preset(i) end,"Surface")
        pic(b,W.Scene({dest=Z.ScanPlace(data[2]),category="Dungeon"}),12,11,68,47)
        text(b,data[1],94,8,304,26,15,C.white,true)
        text(b,table.concat(data,"   /   ",2),94,34,331,24,12,C.soft)
        pic(b,"Next",424,23,22,22,C.mint)
        p.presets.rows[i]=b
    end
    local card=W.Group(edit,501,177,275,381)
    pic(card,"Sheet",0,0,275,381,nil,"BACKGROUND")
    text(card,"Visit stops",17,13,238,29,17,C.white,true)
    p.order=button(card,16,51,117,36,"In order",nil,function()
        if editing() then draft.any=nil redraw() end
    end)
    p.any=button(card,141,51,117,36,"Any stop",nil,function()
        if editing() then draft.any=true redraw() end
    end)
    W.Tip(p.any,"Compare the lowest eligible fare across all remaining stops. You choose whether to book.")
    p.hint=text(card,"",17,94,245,24,12,C.soft)
    text(card,"Trip budget in gold",17,135,243,28,15,C.white,true)
    p.budget=W.Input(card,15,169,245,"0 for free rides only",15)
    p.budget:SetScript("OnEnterPressed",save)
    p.help=text(card,"",17,217,244,21,12,C.soft)
    text(card,"Paid fares and tips count.",17,238,245,21,12,C.soft)
    p.save=button(card,16,276,243,42,"Save route",nil,save,"Primary",14)
    p.cancel=button(card,16,328,243,36,"Cancel",nil,function()
        draft=nil
        if Z.char.route then redraw() else W.Show() end
    end)
end

local function buildLive()
    local card=W.Group(p,501,177,275,381)
    p.live=card
    pic(card,"Sheet",0,0,275,381,nil,"BACKGROUND")
    p.head=text(card,"",17,14,242,24,13,C.mint,true)
    p.place=text(card,"",17,43,242,31,17,C.white,true)
    p.info=text(card,"",17,76,242,24,13,C.soft)
    p.action=button(card,16,112,243,42,"Review",nil,nil,"Primary",14)
    bindVisit(p.action)
    text(card,"Trip budget",17,176,242,26,15,C.white,true)
    text(card,"Spent",17,208,70,26,13,C.soft)
    text(card,"Left",17,238,70,26,13,C.soft)
    p.spent=text(card,"",85,208,172,26,14,C.white,true,"RIGHT")
    p.left=text(card,"",85,238,172,26,14,C.gold,true,"RIGHT")
    p.money=W.Meter(card,17,278,240,6)
    p.change=button(card,16,325,117,38,"Edit route",nil,begin)
    p.clear=button(card,141,325,117,38,"Clear",nil,clear)
    W.Paint(p.clear,false,C.red)
    p.progress=W.Group(p,24,177,465,47)
    p.mode=text(p.progress,"",2,0,260,27,16,C.white,true)
    p.counter=text(p.progress,"",250,0,211,27,14,C.mint,true,"RIGHT")
    p.bar=W.Meter(p.progress,2,36,459,7)
end

function W.BuildRoutes(root)
    p=W.Group(root,0,0,800,616)
    W.routes=p
    text(p,"Routes",27,79,153,40,28,C.white,true)
    p.back=button(p,176,83,121,34,"Back","Prev",function()
        if draft and Z.char.route and not booked() then draft=nil redraw()
        else draft=nil W.Show() end
    end)
    p.subtitle=text(p,"",28,123,480,30,14,C.soft)
    p.label=text(p,"",26,222,459,31,15,C.lilac,true)
    buildEditor()
    buildLive()
    p.stops=W.Group(p,24,257,465,302)
    p.rows={}
    for i=1,maxStops do p.rows[i]=buildRow(i) end
end

function W.OpenRoutes()
    draft,confirm=nil,nil
    W.Show("routes")
end

local function drawRow(f,s,i,edit,first,any)
    f:SetShown(s~=nil)
    if not s then return end
    local _,_,category=Z.PlaceInfo(s.dest)
    local door=Z.doors[s.dest]
    f.scene:SetTexture(W.art..W.Scene({dest=s.dest,category=category}))
    f.name:SetText(s.dest)
    local driver=f.driver
    f.price=driver and driver.price
    f.remove:SetShown(edit and not s.paid)
    f.done:SetShown(s.paid~=nil)
    f.later:SetShown(not edit and not s.paid and not any and i~=first)
    f.action:SetShown(not edit and not s.paid and (any or i==first))
    W.Enable(f.action,not booked() and not Z.drive.active)
    f.action.label:SetText(driver and "Review ride" or "Scan")
    W.Paint(f.action,p.pick==i and not edit)
    local label=door and "Entrance" or category
    local note=s.paid and ("Paid   /   "..Z.Cost(s.paid)..(s.tip>0 and "   +   "..Z.Cost(s.tip).." tip" or ""))
        or edit and ("Stop "..i.."   /   "..label)
        or driver and (driver.name.."   /   "..Z.Cost(driver.price))
        or f.why or label
    f.note:SetText(note)
    f.note:SetTextColor(unpack(s.paid and C.mint or driver and C.gold or C.soft))
end

function W.DrawRoutes()
    local ride=booked()
    if ride then draft=nil end
    if not ride and not draft and not Z.char.route then
        draft={stops={}}
        p.budget:SetText("")
        p.input:SetText("")
    end
    local edit=draft~=nil
    local plan=draft or Z.char.route or {stops={}}
    local n=#plan.stops
    local spent,finished,first=totals(plan)
    p.edit:SetShown(edit)
    p.live:SetShown(not edit)
    p.progress:SetShown(not edit)
    p.stops:SetShown(n>0)
    p.back.label:SetText(ride and "My ride" or "Back")
    p.pick=nil
    if edit then
        p.subtitle:SetText("Add up to five stops. Review each ride before booking.")
        p.label:SetText(n>0 and ("Your stops   /   "..n.." of 5") or "Or start with a dungeon preset")
        p.presets:SetShown(n==0)
        W.Enable(p.add,n<maxStops)
        W.Enable(p.save,n>0)
        W.Paint(p.order,not plan.any)
        W.Paint(p.any,plan.any)
        p.hint:SetText(plan.any and "Cheapest opening across stops." or "Follow the stops from top to bottom.")
        p.help:SetText(plan.any and "Required for Any stop." or "Leave blank for no route limit.")
    else
        local idle=not ride and not Z.drive.active
        local index,d
        if first and idle then index,d=best(plan,first,p.rows) end
        p.pick=index
        p.subtitle:SetText(ride and "Your route is locked until this ride ends."
            or not first and "Route complete. Edit to add stops or clear to start over."
            or "Completed rides update your route and budget.")
        p.label:SetText(n==0 and "No saved route" or "Your stops")
        p.mode:SetText(plan.any and "Any stop" or "In order")
        p.counter:SetText(finished.." of "..n.." complete")
        W.Fill(p.bar,n>0 and finished/n or 0,C.mint)
        p.head:SetText(not idle and "On the road" or not first and "All done" or not d and "Find a driver"
            or plan.any and "Lowest fare" or "Next stop")
        local place=index and plan.stops[index].dest
        p.place:SetText(ride and ride.d.dest or Z.drive.active and Z.drive.dest
            or place and (Z.doors[place] and Z.doors[place].label or place) or "Route complete")
        p.info:SetText(not idle and "Finish your trip to continue." or not first and "Every stop reached."
            or d and d.name or p.rows[index].why or "No fresh openings")
        p.action.label:SetText(ride and "Return to ride" or Z.drive.active and "Return to shift"
            or d and "Review ride   /   "..Z.Cost(d.price) or "Scan this stop")
        p.action:SetShown(not idle or first~=nil)
        p.spent:SetText(gold(spent))
        p.left:SetText(plan.budget and gold(math.max(0,plan.budget-spent)) or "No limit")
        p.money:SetShown(plan.budget~=nil)
        W.Fill(p.money,plan.budget and plan.budget>0 and spent/plan.budget or 0,C.gold)
        W.Enable(p.change,not ride)
        W.Enable(p.clear,not ride)
        p.clear.label:SetText(confirm and confirm>=GetTime() and "Clear again" or "Clear")
    end
    for i,f in ipairs(p.rows) do
        if edit or ride or Z.drive.active then f.driver,f.why=nil,nil end
        drawRow(f,plan.stops[i],i,edit,first,plan.any)
    end
    return edit and "Private to this character. Changes take effect when you save."
        or "Only exact stops count. Pay on arrival. Tips reduce the remaining budget."
end
