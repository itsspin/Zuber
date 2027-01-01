local _,Z=...
local W,C=Z.ui,Z.ui.c
local unpack=unpack or table.unpack

-- Every path stops on the same quote. Even a recommendation chosen by a
-- shortcut must go through the normal fare and identity checks at booking.
function W.Review(d,reason,saved,rules,mode)
    if Z.ride then return W.Show("trip") end
    if not d then return end
    W.reviewFrom=Z.IsOpen() and W.view or nil
    -- Only a manual row on the search board can be a substitute for a
    -- requested entrance. Other pages choose an exact destination.
    local place=W.reviewFrom=="find" and (W.spot or W.scanPlace)
    local continuing=W.reviewFrom=="trip" and W.quote and W.quote.dest==d.dest
    W.nearTarget=W.NearbyTarget() or continuing and W.nearTarget or nil
    W.expressTarget=W.ExpressShown and W.ExpressShown() and d.dest or nil
    local prior=continuing and W.requestedDoor
    W.requestedDoor=Z.doors[d.dest] or prior or (place and Z.NearStop(d,place) and Z.doors[place] or nil)
    W.quote,W.suggestion,W.quoteSaved=d,reason,saved
    if W.trip and W.trip.shoutPreview then W.trip.shoutPreview.token=nil end
    W.quoteRules,W.quoteMode=rules,mode
    W.fromChoices=W.view=="choices" and W.choices and W.choices:IsVisible() or nil
    W.confirmQuote,Z.summary=nil,nil
    Z.CheckListing(d)
    W.Show("trip")
end

local function exclusions(place,s)
    local exclude=Z.MatchExclusions(place)
    if s and s.quote then
        exclude=exclude or {}
        exclude[s.quote.key]=true
    end
    return exclude
end

local function choose(p,listen)
    local down,action=p.down,listen and "watchAgain" or p.action
    p.down=nil
    if Z.ride then return W.Show("trip") end
    if not action or not p:IsVisible() or listen and not p.listen:IsVisible() then return end
    local s=p.summary
    if s and not (s==Z.summary and s.fallback or s.quote and s.quote==W.quote and not Z.summary) then
        W.Draw()
        return W.Alert("This offer ended. Check current listings.")
    end
    if down and (down.action~=action or down.place~=p.place or down.d~=p.d
        or down.subject~=(s and (s.quote or s)) or down.confirm~=p.confirm
        or (action=="watch" and down.watch~=Z.WatchFor(p.place))) then
        return W.Alert("The recommendation changed. Review the new details before continuing.")
    end
    if action=="watch" then
        if p.confirm then p.confirm=nil return W.Draw() end
        return W.WatchSpot(p.place)
    end
    if action=="all" then
        W.saved=false
        return W.Page(1)
    end
    if action=="watchAgain" then
        if not s or not p.rules or p.rules.world~=Z.World() then
            W.Draw()
            return W.Alert("Realm changed. Check current listings first.")
        end
        if Z.Replacement(p.place,exclusions(p.place,s),p.saved,p.rules,p.mode) then
            W.Draw()
            return W.Alert("A ride is available. Review the driver and fare.")
        end
        if Z.AlertAt(p.place) then return W.Alert("This stop already has an alert. Review it in Ride alerts.") end
        local ok,why=Z.Watch(p.place,p.rules,p.mode,p.saved)
        if not ok then return W.Alert(why) end
        Z.summary,W.quote,W.suggestion=nil,nil,nil
        W.ShowOpening(p.place,p.saved)
        return W.Alert("Your filters are active for another ten minutes.")
    end
    if action=="search" then
        Z.summary,W.quote,W.suggestion=nil,nil,nil
        return W.SelectSpot(p.place,p.saved)
    end
    if action=="browse" then
        Z.summary,W.quote,W.suggestion=nil,nil,nil
        return W.ShowOpening(p.place,p.saved)
    end
    local d,why=Z.Replacement(p.place,exclusions(p.place,s),p.saved,p.rules,p.mode)
    if not d or d~=p.d or not Z.QuoteValid(d,true) then
        W.Draw()
        return W.Alert("This match changed. Check the latest driver and fare.")
    end
    W.Review(d,why,p.saved,p.rules,p.mode)
end

-- A watch is private. Sending a call is a separate two-click action. Keep
-- consent scoped to the spot, realm and short confirmation window.
local function call(p)
    local down=p.callDown
    p.callDown=nil
    if not p.call:IsVisible() or p.action~="watch" then return end
    if down and (down.place~=p.place or down.confirm~=p.confirm) then
        return W.Alert("The destination changed. Check the new stop first.")
    end
    local ok,why=Z.CallReady(p.place)
    if not ok then p.confirm=nil W.Draw() return W.Alert(why) end
    local d,reason=Z.Match(p.place,Z.MatchExclusions(p.place),p.saved)
    if d or reason~="No fresh openings" then
        p.confirm=nil
        W.Draw()
        return W.Alert(d and "A driver is now available." or "Review the latest listings before calling.")
    end
    local now=GetTime()
    local c=p.confirm
    if not c or c.place~=p.place or c.world~=Z.MarketWorld() or now-c.time>=10 then
        p.confirm={place=p.place,world=Z.MarketWorld(),time=now}
        W.Draw()
        W.FadeIn(p)
        return W.Alert("Share your name, realm and "..p.place.." on the faction channel?")
    end
    if now-c.time<.4 then return end
    p.confirm=nil
    local sent,err=Z.CallDrivers(p.place)
    W.Draw()
    W.Alert(sent and "Call shared for 5 minutes. Watch spot for an opening alert." or err)
end

function W.BuildPick(parent,x,y,width)
    local p=W.Group(parent,x,y,width,58)
    p:Hide()
    p.bg=W.Pic(p,"SpotActive",0,0,width,58,nil,"BACKGROUND")
    p.icon=W.Pic(p,"Signal",15,17,24,24,C.mint)
    p.nameText=W.Text(p,"",50,6,width-323,23,15,C.white,true)
    p.why=W.Text(p,"",50,30,width-223,20,12,C.mint)
    p.fare=W.Text(p,"",width-261,6,99,23,14,C.gold,true,"RIGHT")
    p.go=W.Button(p,width-150,12,139,34,"Review ride",nil,function() choose(p) end,"Primary",13)
    W.Tip(p.go)
    p.go:HookScript("OnMouseDown",function()
        p.down={action=p.action,d=p.d,place=p.place,confirm=p.confirm,watch=Z.WatchFor(p.place),
            subject=p.summary and (p.summary.quote or p.summary)}
    end)
    if width==498 then
        p.call=W.Button(p,width-272,12,114,34,"Call drivers",nil,function() call(p) end)
        p.call:Hide()
        W.Tip(p.call)
        p.call:HookScript("OnMouseDown",function()
            p.callDown={place=p.place,confirm=p.confirm}
        end)
    else
        p.listen=W.Button(p,width-280,12,122,34,"Watch 10 min",nil,function() choose(p,true) end,"Primary",13)
        p.listen:Hide()
        W.Tip(p.listen)
        p.listen:HookScript("OnMouseDown",function()
            p.down={action="watchAgain",place=p.place,subject=p.summary and (p.summary.quote or p.summary)}
        end)
    end
    p:HookScript("OnHide",function() p.down,p.confirm,p.callDown=nil,nil,nil end)
    return p
end

local matchHint="Instant Match weighs replies, crew, queue, price and your own trips. Review the driver and fare before sending a request."

-- A focused scan would probe individual drivers. On an interrupted ride,
-- only ask the existing channel once, after the rider has had time to
-- leave. The normal network budget and live ads do the rest.
local function refreshRecovery(s)
    if s~=Z.summary or s.refreshQueued or Z.net.sweep or Z.net.searching or Z.RefreshDelay()>0 then return end
    s.refreshQueued=true
    C_Timer.After(.8,function()
        if s~=Z.summary or not s.fallback or Z.ride or Z.drive.active or Z.trade or not Z.IsOpen()
            or W.view~="trip" or s.rules.world~=Z.World() or InCombatLockdown()
            or IsInInstance and Z.Public(IsInInstance()) or Z.RideConflict() or Z.net.sweep
            or Z.net.searching or Z.RefreshDelay()>0 or not Z.CanSendExtra() then return end
        local place=s.d.dest
        if not Z.Replacement(place,Z.MatchExclusions(place),s.saved,s.rules,s.mode) then Z.Discover(true) end
    end)
end

function W.DrawPick(p,place,saved,summary)
    if not place or Z.ride or Z.drive.active then p:Hide() return end
    local exclude=exclusions(place,summary)
    p.rules,p.mode=summary and summary.rules,summary and summary.mode
    local d,reason=Z.Replacement(place,exclude,saved,p.rules,p.mode)
    local watching=Z.WatchFor(place)
    p.place,p.saved,p.summary,p.d,p.exclude=place,saved,summary,d,exclude
    local title,note,label,tip,action,listen
    local rules=p.rules
    local limit=summary and rules and rules.recovery and Z.RecoveryLimit(rules,summary.d or summary.quote)
    if d then
        title,note,action=d.name,reason,"review"
        label,tip="Review ride",Z.db.lowestMatch and
            "Instant Match finds the lowest eligible fare. Ties use replies, queue and your own trips. Change this in Settings." or matchHint
        if d.door then note="At door   /   "..reason end
        if limit then
            note=limit.." / "..(p.mode and Z.pickNames[p.mode] or d.door and "At door" or reason)
            if d.reported or Z.Score("driver",d.key) then note=note.." / "..Z.ScoreSource(d) end
            tip="Review this driver and fare. A new request requires your confirmation."
        end
    elseif summary then
        title,note="No other match yet","See current offers and busy drivers."
        local canWatch=rules and rules.world==Z.World() and Z.ScanPlace(place)==place
            and not Z.AlertAt(place) and #Z.alertSlots<Z.alertLimit
        if limit then
            local filters=(saved and " / Saved" or "")..(p.mode and (" / "..Z.pickNames[p.mode]) or "")
            if rules.fullCrew then filters=filters.." / Full crew" end
            if rules.ahead then filters=filters..(rules.ahead==0 and " / No queue" or " / "..rules.ahead.." ahead max") end
            note=limit..filters
            if rules.world==Z.World() then refreshRecovery(summary) else title,note="Realm changed","Review offers on your current realm." end
        end
        if canWatch and (rules.fromAlert or not rules.recovery) then
            label,tip,action="Watch again","Start a private ten-minute alert with the same preferences.","watchAgain"
        elseif p.mode or rules and (rules.fromAlert or not rules.recovery or rules.world~=Z.World()) then
            label,tip,action="View listings","Browse current fares at this destination without the replacement limit.","browse"
        elseif Z.ScanPlace(place)==place then
            label,tip,action="Search spot","Scan this destination and show all current fares.","search"
        else
            label,tip,action="View listings","Return to this destination.","browse"
        end
        listen=canWatch and action~="watchAgain"
    elseif saved then
        title,note="No saved match",reason
        label,tip,action="All drivers","Clear the Saved filter for this destination.","all"
    elseif Z.ScanPlace(place)==place then
        title=watching and ("Watching "..watching.place) or reason
        note=watching and "One alert, even with Zuber closed" or "One alert for an opening within 10 min"
        label=watching and "Stop alert" or (#Z.alertSlots>=Z.alertLimit or Z.AlertAt(place)) and "All alerts" or "Watch spot"
        tip=watching and ("Cancel the alert for "..watching.place..".") or "Notify me once when a driver opens here. No booking."
        action="watch"
    else
        title,note=reason,"Waiting for a new offer here"
    end
    local showCall=p.call and action=="watch" and reason=="No fresh openings"
    if p.call then p.call:SetShown(not not showCall) end
    if showCall then
        local ok,why=Z.CallReady(place)
        local c=p.confirm
        if c and (not ok or c.place~=place or c.world~=Z.MarketWorld() or GetTime()-c.time>=10) then
            p.confirm=nil
        end
        local wait=why and why:match("^Call again in (%d+:%d%d)")
        p.call.label:SetText(p.confirm and "Send call" or wait and ("Wait  "..wait) or "Call drivers")
        p.call.tip=why or "Share your name, realm and this spot once on your faction channel. Zuber shows a count for 5 minutes. No booking or visible chat."
        W.Enable(p.call,ok)
        W.Paint(p.call,p.confirm~=nil,C.lilac)
        title=watching and "Watching spot" or Z.doors[place] and "No door match" or "No match yet"
        note=watching and "One opening alert" or #Z.alertSlots>=Z.alertLimit and "All slots in use" or "Watch for 10 min"
        if p.confirm then
            title,note="Share this spot?","Name + realm included"
            label,tip="Cancel","Keep your search private."
        end
    else p.confirm=nil end
    if p.listen then
        p.listen:SetShown(not not listen)
        if listen then p.listen.tip="Keep these preferences for 10 minutes. One private alert, no booking." end
    end
    p.nameText:SetWidth(showCall and 172 or p:GetWidth()-(listen and 346 or d and 316 or 214))
    p.why:SetWidth(showCall and 172 or p:GetWidth()-(listen and 346 or 223))
    p.nameText:SetText(title)
    p.why:SetText(note)
    p.why:SetTextColor(unpack(d and C.mint or C.soft))
    p.icon:SetTexture(W.art..(d and "Signal" or "Clock"))
    p.fare:SetText(d and Z.Cost(d.price) or "")
    p.action,p.go.tip=action,tip
    p.go:SetShown(action~=nil)
    p.go.label:SetText(label or "")
    p.go.style=(d or action=="watchAgain") and "Primary" or "Button"
    W.Paint(p.go,not p.confirm and action=="watch" and watching~=nil)
    p:Show()
end
