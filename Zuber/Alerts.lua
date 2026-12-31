local _,Z=...
local W=Z.ui
local text,pic,button,C=W.Text,W.Pic,W.Button,W.c
local unpack=unpack or table.unpack
local p,place,previous,draft,opening
local list,browsing
local lines={false,0,1,3}

local function update()
    if opening or W.view~="alerts" then return end
    p.confirm=nil
    W.Draw()
end

local function apply(self)
    local watch=self==p.save and p.replace
    if p.invalid then return end
    if Z.AlertAt(place)~=p.editing or p.editing and p.editing.offer
        or watch and watch~=Z.WatchFor(watch.place) then
        W.Draw()
        return W.Alert("Your alerts changed. Check the list before saving.")
    end
    if watch and (watch~=p.confirm or GetTime()>=p.confirmUntil) then
        p.confirm,p.confirmUntil=watch,GetTime()+5
        W.Draw()
        return W.Alert("Replace the alert for "..watch.place.."? Click again to confirm.")
    end
    local ok,why=Z.Watch(place,draft,draft.mode,draft.saved,watch)
    if not ok then return W.Alert(why) end
    p.confirm=nil
    p.amount:ClearFocus()
    if previous=="list" then W.OpenWatchList() else W.Draw() end
    W.Alert("Watching "..place.." for 10 minutes. You can close Zuber.")
end

local function pendingReceipt()
    local s=Z.summary
    if s and (s.reviewOnly or s.receipt and not s.receipt.stars or s.trip and not s.receipt and s.trip.state=="arrived") then
        W.Show("trip")
        W.Alert("Finish or dismiss this trip first, then check the Ride board.")
        return true
    end
end

function W.ReviewAlert(offer)
    if Z.ride then return W.Show("trip") end
    if Z.drive.active then return W.Show("drive") end
    if pendingReceipt() then return end
    local d=Z.AlertOffer(offer)
    Z.DismissAlert(offer)
    if not d or offer.simple or not Z.IsOpen() or W.view~="alerts" then
        W.ShowOpening(offer.rules.place,offer.rules.saved)
    end
    if not d then return W.Alert("This opening changed. Check current fares and availability.") end
    if offer.simple then return end
    W.Review(d,"Ride alert",offer.rules.saved,offer.rules,offer.rules.mode)
end

local function currentMatch()
    if p.invalid then return end
    return Z.Replacement(place,Z.MatchExclusions(place),draft.saved,draft,draft.mode or "cheapest")
end

local function review()
    local selected=p.down or p.best
    p.down=nil
    if pendingReceipt() then return end
    if p.pending then
        if not selected or selected~=Z.AlertOffer(p.pending) then
            W.Draw()
            return W.Alert("The opening changed. Check Ride alerts for new offers.")
        end
        return W.ReviewAlert(p.pending)
    end
    local d=currentMatch()
    if not d or d~=selected or not Z.QuoteValid(d,true) then
        W.Draw()
        return W.Alert("The offer changed. Review the new price and driver.")
    end
    local rules={world=draft.world,place=place,fare=draft.fare,ahead=draft.ahead,fullCrew=draft.fullCrew,
        saved=draft.saved,mode=draft.mode}
    W.Review(d,"Ride alert",rules.saved,rules,rules.mode)
end

local function slotClick(row,remove)
    local target=row.offer or row.slot or row.place
    local pressed=row.pressed
    row.pressed=nil
    if pressed and pressed~=target or Z.AlertAt(row.place)~=row.slot
        or row.slot and row.offer~=row.slot.offer then
        W.Draw()
        return W.Alert("That alert changed. Check the destination again.")
    end
    if remove and row.slot then
        Z.StopWatch(row.place)
        return W.Draw()
    end
    if row.offer then return W.ReviewAlert(row.offer) end
    W.OpenAlerts(row.place,"list")
end

local function watchRow(i)
    local r=W.Group(list,25,176+(i-1)*78,487,70)
    r.bg=pic(r,"Spot",0,0,487,70,nil,"BACKGROUND")
    r.image=pic(r,"StampTown",12,12,66,46)
    r.name=text(r,"",90,9,170,25,15,C.white,true)
    r.when=text(r,"",258,9,64,25,12,C.mint,true,"RIGHT")
    r.detail=text(r,"",90,34,234,24,12,C.muted)
    r.action=button(r,332,16,100,38,"Edit",nil,function() slotClick(r) end)
    r.remove=button(r,440,18,34,34,"","X",function() slotClick(r,true) end,"Clear")
    r.status=pic(r,"Clock",449,25,18,18,C.muted)
    local function remember() r.pressed=r.offer or r.slot or r.place end
    for _,b in ipairs({r.action,r.remove}) do
        b:HookScript("OnMouseDown",remember)
        W.Tip(b)
    end
    r:HookScript("OnHide",function() r.pressed=nil end)
    return r
end

local function findStop()
    local dest=Z.ScanPlace(list.input:GetText())
    if not dest then
        list.input:SetFocus()
        return W.Alert("Enter one destination or shortcut, such as Undercity or UC.")
    end
    local w=Z.AlertAt(dest)
    if w and w.offer then return W.ReviewAlert(w.offer) end
    if not w and #Z.alertSlots>=Z.alertLimit then return W.Alert("Remove an alert to make room for this stop.") end
    list.input:ClearFocus()
    W.OpenAlerts(dest,"list")
end

local function setupButton()
    local input=Z.Trim(list.input:GetText())
    local w=input~="" and Z.AlertAt(Z.ScanPlace(input))
    local room=#Z.alertSlots<Z.alertLimit
    list.add.label:SetText(w and (w.offer and "View alert" or "Edit alert") or room and "Set up alert" or "Slots full")
    list.add.icon:SetTexture(W.art..(w and "Clock" or room and "Plus" or "Minus"))
    list.add.style=(room or w) and "Primary" or "Button"
    W.Enable(list.add,room or w)
end

local function savedAction(self)
    local selected=Z.savedWatch
    local pressed=self.pressed
    self.pressed=nil
    if pressed and pressed~=(selected and (selected.offer or selected) or "off")
        or list.saved~=selected or list.offer~=(selected and selected.offer) then
        W.Draw()
        return W.Alert("Saved driver alerts changed. Check the new status.")
    end
    if list.offer then return W.ReviewAlert(list.offer) end
    local ok,why=Z.SetSavedWatch(not selected)
    if not ok then return W.Alert(why) end
    W.Draw()
end

local function clearAll()
    local revision=Z.net.alertRevision
    if list.confirm~=revision or not list.untilAt or GetTime()>=list.untilAt then
        list.confirm,list.untilAt=revision,GetTime()+5
        W.Draw()
        return W.Alert("Clear all stops, saved driver alerts and pending offers? Click again to confirm.")
    end
    list.confirm=nil
    Z.StopWatch()
    W.Draw()
end

local function buildList()
    list=W.Group(p,0,0,800,566)
    p.list=list
    list.back=button(list,26,79,107,36,"Ride","Prev",function() W.Show("find") end)
    text(list,"Ride alerts",152,73,238,43,28,C.white,true)
    pic(list,"Tray",386,80,126,32)
    list.count=text(list,"",386,80,126,32,14,C.mint,true,"CENTER")
    list.input=W.Input(list,25,119,318,"Destination or shortcut",60,true)
    list.input:SetScript("OnEnterPressed",findStop)
    list.add=button(list,353,121,159,38,"Set up alert","Plus",findStop,"Primary",13)
    list.input:HookScript("OnTextChanged",setupButton)
    list.rows={}
    for i=1,Z.alertLimit do list.rows[i]=watchRow(i) end
    pic(list,"Sheet",526,176,249,200,nil,"BACKGROUND")
    pic(list,"StarFill",545,195,21,21,C.gold)
    text(list,"Saved drivers",576,188,185,34,16,C.white,true)
    list.dismiss=button(list,730,188,33,33,"","X",function(self)
        if not self.press or self.press==list.offer then Z.DismissAlert(list.offer) end
        self.press=nil
        W.Draw()
    end,"Clear")
    list.dismiss:HookScript("OnMouseDown",function(self) self.press=list.offer end)
    W.Tip(list.dismiss,"Dismiss this opening. Your other alerts stay active.")
    list.savedState=text(list,"",546,229,209,24,13,C.mint,true)
    list.savedDetail=text(list,"",546,253,209,51,12,C.soft)
    list.savedDetail:SetWordWrap(true)
    list.favorite=button(list,545,315,211,41,"Watch saved",nil,savedAction,"Button",13)
    list.favorite:HookScript("OnMouseDown",function(self) self.pressed=list.offer or list.saved or "off" end)
    list.favorite:HookScript("OnHide",function(self) self.pressed=nil end)
    W.Tip(list.favorite)
    pic(list,"Sheet",526,386,249,172,nil,"BACKGROUND")
    pic(list,"Signal",545,403,19,19,C.mint)
    list.status=text(list,"",575,396,188,34,15,C.white,true)
    list.summary=text(list,"",546,432,209,56,12,C.soft)
    list.summary:SetWordWrap(true)
    list.clear=button(list,545,499,211,39,"Clear all",nil,clearAll)
    list:HookScript("OnHide",function() list.confirm=nil end)
end

local alliance={"Stormwind","Ironforge","Darnassus"}
local horde={"Orgrimmar","Undercity","Thunder Bluff"}
local common={"Blackrock Depths","Dire Maul","Stratholme","Gadgetzan","Booty Bay"}
local suggested,used={},{}
local function append(places)
    for _,dest in ipairs(places) do
        if #suggested+#Z.alertSlots>=Z.alertLimit then return end
        if not used[dest] and not Z.AlertAt(dest) then
            suggested[#suggested+1],used[dest]=dest,true
        end
    end
end

local function ruleSummary(w)
    local desc=w.fare and (w.fare==0 and "Free" or Z.Cost(w.fare).." max") or ""
    local function add(s) desc=desc=="" and s or desc.." / "..s end
    if w.ahead then add(w.ahead==0 and "No line" or "Up to "..w.ahead.." ahead") end
    if w.fullCrew then add("2 helpers") end
    if w.saved then add("Saved") end
    if w.mode then add(Z.pickNames[w.mode]) end
    return desc~="" and desc or "Next opening"
end

local function drawList()
    local now,count=GetTime(),#Z.alertSlots
    setupButton()
    for i=#suggested,1,-1 do used[suggested[i]],suggested[i]=nil,nil end
    append(Z.char.pinnedStops)
    append(Z.char.recentStops)
    append(Z.myFaction=="H" and horde or alliance)
    append(common)
    list.count:SetText(count.." / "..Z.alertLimit.." stops")
    for i,r in ipairs(list.rows) do
        local w=Z.alertSlots[i]
        local dest=w and w.place or suggested[i-count]
        local o=w and w.offer
        local label=Z.doors[dest] and Z.doors[dest].label or dest
        r.slot,r.place,r.offer=w,dest,o
        local theme=Z.ThemeFor(dest)
        W.Landscape(r.image,theme[1])
        r.image:SetAlpha(w and 1 or .65)
        r.bg:SetTexture(W.art..(o and "SpotActive" or "Spot"))
        r.name:SetText(label)
        r.name:SetTextColor(unpack(w and C.white or C.soft))
        r.when:SetText(w and Z.Age((o or w).untilAt-now) or "")
        r.when:SetTextColor(unpack(o and C.mint or C.muted))
        local detail=w and ruleSummary(w)
        r.detail:SetText(o and (o.d.name.."   /   "..Z.Cost(o.d.price))
            or detail or "Suggested stop")
        r.detail:SetTextColor(unpack(o and C.mint or C.muted))
        r.action.label:SetText(o and (o.simple and "View" or "Review") or w and "Edit" or "Add")
        r.action.style=o and "Primary" or "Button"
        W.Paint(r.action,false)
        r.action.tip=o and ("Opening for "..label..". Check within "..Z.Age(o.untilAt-now)..".")
            or detail and (label.."   /   "..detail) or "Choose your fare, queue and crew preferences before starting."
        r.remove:SetShown(not not w)
        r.remove.tip=(o and "Dismiss " or "Stop watching ")..label
        r.status:SetShown(not w)
        if o and r.previous~=o then W.FadeIn(r) end
        r.previous=o
    end
    local saved=Z.savedWatch
    local offer=saved and saved.offer
    local hasStars=next(Z.char.stars)~=nil
    list.saved,list.offer=saved,offer
    list.dismiss:SetShown(not not offer)
    list.savedState:SetText(offer and offer.d.dest or saved and (Z.Age(saved.untilAt-now).." left")
        or hasStars and "Any destination" or "No saved drivers")
    list.savedDetail:SetText(offer and (offer.d.name.."   /   "..Z.Cost(offer.d.price).."\n"..Z.Age(offer.untilAt-now).." left")
        or hasStars and "One alert when a starred driver opens at any listed stop."
        or "Star a driver on Ride to hear when they open at any stop.")
    list.favorite.label:SetText(offer and "Review ride" or saved and "Stop watching" or "Watch saved")
    list.favorite.style=offer and "Primary" or "Button"
    W.Enable(list.favorite,saved or hasStars)
    W.Paint(list.favorite,saved and not offer)
    list.favorite.tip="Watch all saved drivers for 10 minutes. Your fare and route limits apply. Uses a separate slot."
    local active,ready=Z.net.alertCount,Z.net.readyAlerts
    local pendingRealm=Z.char.world==1 and Z.World()==""
    list.status:SetText(ready>0 and (ready.." ready to view") or pendingRealm and "Checking realm" or active>0 and "Listening" or "Private alerts")
    list.summary:SetText(pendingRealm and "Waiting for your realm. Choose it in Settings if needed."
        or ready>0 and "Openings stay here for up to 45 seconds. Check the fare before booking."
        or count>=Z.alertLimit and "Remove a stop to make room for another. Saved drivers use a separate slot."
        or "Keep playing with Zuber closed. Only you see these alerts.")
    list.clear.label:SetText(list.confirm and list.confirm==Z.net.alertRevision and now<list.untilAt and "Confirm clear" or "Clear all")
    W.Enable(list.clear,active>0)
    return "Alerts last 10 minutes. Starting a ride or a shift clears them."
end

function W.OpenWatchList()
    if Z.ride then return W.Show("trip") end
    if Z.drive.active then return W.Show("drive") end
    Z.TickAlerts(GetTime())
    browsing=true
    W.Show("alerts")
    list.input:SetText("")
    W.FadeIn(list)
end

function W.BuildAlerts(root)
    p=W.Group(root,0,0,800,566)
    W.alerts=p
    p:Hide()
    local e=W.Group(p,0,0,800,566)
    p.editor=e
    p.back=button(e,26,81,108,37,"Back","Prev",function()
        if previous=="list" then return W.OpenWatchList() end
        if previous=="express" then return W.OpenExpress(place,true) end
        W.Show(previous)
    end)
    text(e,"Ride alert",151,76,280,43,28,C.white,true)
    p.manage=button(e,359,81,154,37,"All alerts","Clock",W.OpenWatchList)
    text(e,"One alert for the next opening here. Expires in 10 minutes.",29,124,542,28,14,C.soft)
    pic(e,"Sheet",25,170,449,389,nil,"BACKGROUND")
    p.image=pic(e,"StampFire",44,189,82,58)
    p.place=text(e,"",140,191,313,28,18,C.white,true)
    p.sub=text(e,"",140,220,313,22,13,C.soft)
    text(e,"Maximum fare",46,267,220,28,15,C.white,true)
    p.cap=text(e,"",46,294,242,23,12,C.muted)
    p.amount=W.Input(e,295,269,157,"Any fare",10)
    p.amount:HookScript("OnTextChanged",update)
    p.amount:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    text(e,"Riders ahead",46,331,180,26,15,C.white,true)
    p.ahead={}
    for i,label in ipairs({"Any","None","Up to 1","Up to 3"}) do
        p.ahead[i]=button(e,45+103*(i-1),363,97,37,label,nil,function()
            draft.ahead=lines[i] or nil
            update()
        end)
    end
    p.crew=button(e,45,419,407,41,"Require two helpers","Check",function()
        draft.fullCrew=not draft.fullCrew
        update()
    end)
    W.Tip(p.crew,"Require the driver to report a full crew. This cannot guarantee that both helpers will click.")
    p.rules=text(e,"",46,474,403,61,13,C.muted)
    p.rules:SetWordWrap(true)
    pic(e,"Sheet",488,170,287,389,nil,"BACKGROUND")
    p.icon=pic(e,"Signal",511,191,22,22,C.mint)
    p.heading=text(e,"",544,187,213,30,15,C.white,true)
    p.name=text(e,"",510,228,245,30,18,C.white,true)
    p.note=text(e,"",510,259,243,52,13,C.soft)
    p.note:SetWordWrap(true)
    p.review=button(e,509,320,244,41,"Review",nil,review)
    p.review:HookScript("OnMouseDown",function() p.down=p.best end)
    p.review:HookScript("OnHide",function() p.down=nil end)
    p.state=text(e,"",505,378,253,32,13,C.mint,true,"CENTER")
    p.save=button(e,509,418,244,46,"Start alert","Clock",apply,"Primary",14)
    p.add=button(e,509,418,244,46,"Add alert","Plus",apply,"Primary",14)
    p.stop=button(e,509,479,244,39,"Stop alert",nil,function()
        if p.editing and p.editing==Z.WatchFor(place) then
            Z.StopWatch(place)
            if previous=="list" then W.OpenWatchList() else update() end
        end
    end)
    p.reminder=text(e,"No booking or public chat.",501,480,260,38,12,C.muted,false,"CENTER")
end

function W.OpenAlerts(dest,back,savedOnly,filters)
    if Z.ride then return W.Show("trip") end
    if Z.drive.active then return W.Show("drive") end
    if not dest or Z.ScanPlace(dest)~=dest then return W.OpenStops() end
    Z.TickAlerts(GetTime())
    local w=Z.AlertAt(dest)
    if w and w.offer then return W.OpenWatchList() end
    local active=w or filters
    previous,place=back or "find",dest
    browsing=nil
    draft={ahead=active and active.ahead or nil,fullCrew=active and active.fullCrew or false}
    draft.fare=active and active.fare or nil
    draft.world=Z.World()
    draft.saved=active and active.saved or (not active and savedOnly) or false
    draft.mode=active and active.mode
    opening=true
    W.Show("alerts")
    p.amount:SetText(Z.GoldInput(draft.fare))
    p.confirm=nil
    opening=nil
    W.Draw()
    if previous=="list" then W.FadeIn(p.editor) end
end

function W.DrawAlerts()
    if opening then return end
    if browsing and not list then buildList() end
    if list then list:SetShown(not not browsing) end
    p.editor:SetShown(not browsing)
    if browsing then return drawList() end
    local active=Z.WatchFor(place)
    local pending=not active and Z.AlertAt(place)
    p.editing=active
    p.pending=pending and pending.offer
    local watch=not active and not pending and previous~="list" and #Z.alertSlots==1 and Z.net.watch
    local full=not active and #Z.alertSlots>=Z.alertLimit
    p.replace=watch
    local theme=Z.ThemeFor(place)
    local raw=Z.Trim(p.amount:GetText())
    draft.fare=Z.ParseGold(raw)
    p.invalid=not pending and raw~="" and not draft.fare
    local cap=Z.FareLimit({dest=place,door=Z.doors[place]~=nil})
    W.Landscape(p.image,theme[1])
    p.place:SetText(Z.doors[place] and Z.doors[place].label or place)
    p.place:SetTextColor(unpack(theme[2]))
    p.sub:SetText(Z.WorldLabel().."   /   "..(Z.doors[place] and "At the entrance" or "Exact destination"))
    p.cap:SetText(cap and ("Current limit   /   "..Z.Cost(cap)) or "In gold. Enter 0 for free.")
    for i,b in ipairs(p.ahead) do W.Paint(b,(lines[i] or nil)==draft.ahead) end
    W.Paint(p.crew,draft.fullCrew)
    local limits=(draft.saved and "Saved drivers only. " or "")..(draft.mode and (Z.pickNames[draft.mode]..". ") or "")
    p.rules:SetText(limits~="" and (limits.."Your fare and route limits still apply. Start a new alert to reset these preferences.")
        or (draft.ahead or draft.fullCrew) and "Only reported queue and crew details count for selected filters. Your fare and route limits still apply."
        or "Your fare and route limits still apply. Your gold and alert preferences stay on this character.")
    local d
    if p.pending then d=Z.AlertOffer(p.pending) else d=currentMatch() end
    p.best=d
    p.heading:SetText(p.pending and "Your alert" or "Available now")
    p.name:SetText(p.invalid and "Check fare" or d and d.name or "No match yet")
    p.note:SetText(p.invalid and "Enter gold like 1.25 or clear the field."
        or d and ((d.queueKnown and d.queue.." ahead" or "Queue unknown").."   /   "..(d.team and d.team.." in crew" or "Crew unknown"))
        or "You can watch for a new offer that meets these conditions.")
    p.review:SetShown(not not d)
    p.review.label:SetText(d and "Review ride   /   "..Z.Cost(d.price) or "")
    p.state:SetText(active and ("Watching   /   "..Z.Age(active.untilAt-GetTime()).." left")
        or pending and "Opening in All alerts" or full and "All five slots in use"
        or (#Z.alertSlots.." of 5 stops in use"))
    p.stop:SetShown(not not active)
    p.reminder:SetShown(not active and not watch)
    p.add:SetShown(not not watch)
    p.save:SetPoint("TOPLEFT",p.editor,"TOPLEFT",509,watch and -479 or -418)
    p.save.style=watch and "Button" or "Primary"
    p.save.label:SetText(active and "Update alert" or watch and (watch==p.confirm and GetTime()<p.confirmUntil and "Confirm change" or "Replace other alert")
        or #Z.alertSlots>0 and "Add alert" or "Start alert")
    local allowed=not pending and not full and not p.invalid and not Z.drive.active and not Z.ride
    W.Enable(p.add,allowed)
    W.Enable(p.save,allowed)
    return "Already open? Review a match now. Alerts only notify you when another offer qualifies."
end
