local _,Z=...
local W,C=Z.ui,Z.ui.c
local unpack=unpack or table.unpack

-- Every path stops on the same quote. Even a recommendation chosen by a
-- shortcut must go through the normal fare and identity checks at booking.
function W.Review(d,reason,saved,rules,mode)
    if Z.ride then return W.Show("trip") end
    if not d then return end
    local place=W.spot or W.scanPlace
    W.nearTarget=W.NearbyTarget()
    W.expressTarget=W.ExpressShown and W.ExpressShown() and d.dest or nil
    if W.nearTarget or W.expressTarget then place=nil end
    W.requestedDoor=Z.doors[d.dest] or (Z.NearStop(d,place) and Z.doors[place] or nil)
    W.quote,W.suggestion,W.quoteSaved=d,reason,saved
    W.quoteRules,W.quoteMode=rules,mode
    W.fromChoices=W.view=="choices" and W.choices and W.choices:IsVisible() or nil
    W.confirmQuote,Z.summary=nil,nil
    Z.CheckListing(d)
    W.Show("trip")
end

local function choose(p)
    local down,action=p.down,p.action
    p.down=nil
    if Z.ride then return W.Show("trip") end
    if not action or not p:IsVisible() then return end
    if p.summary and p.summary~=Z.summary and not (p.summary.quote and p.summary.quote==W.quote) then return end
    if down and (down.action~=action or down.place~=p.place or down.d~=p.d
        or down.confirm~=p.confirm or (action=="watch" and down.watch~=Z.WatchFor(p.place))) then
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
    local d,why=Z.Replacement(p.place,p.exclude,p.saved,p.rules,p.mode)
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
    p.go=W.Button(p,width-150,12,139,34,"Instant Match",nil,function() choose(p) end,"Primary",13)
    W.Tip(p.go)
    p.go:HookScript("OnMouseDown",function()
        p.down={action=p.action,d=p.d,place=p.place,confirm=p.confirm,watch=Z.WatchFor(p.place)}
    end)
    if width==498 then
        p.call=W.Button(p,width-272,12,114,34,"Call drivers",nil,function() call(p) end)
        p.call:Hide()
        W.Tip(p.call)
        p.call:HookScript("OnMouseDown",function()
            p.callDown={place=p.place,confirm=p.confirm}
        end)
    end
    p:HookScript("OnHide",function() p.down,p.confirm,p.callDown=nil,nil,nil end)
    return p
end

local matchHint="Review the recommended driver and fare before sending a request. Based on recent replies, crew, queue, price and your own trips."

function W.DrawPick(p,place,saved,summary)
    if not place or Z.ride or Z.drive.active then p:Hide() return end
    local exclude=summary and summary.quote and summary.fallback or Z.MatchExclusions(place)
    p.rules,p.mode=summary and summary.rules,summary and summary.mode
    local d,reason=Z.Replacement(place,exclude,saved,p.rules,p.mode)
    local watching=Z.WatchFor(place)
    p.place,p.saved,p.summary,p.d,p.exclude=place,saved,summary,d,exclude
    local title,note,label,tip,action
    if d then
        title,note,action=d.name,reason,"review"
        label,tip=summary and "Review offer" or "Instant Match",Z.db.lowestMatch and
            "Review the lowest eligible fare. Ties use replies, queue and your own trips. Change this in Settings." or matchHint
        if d.door then note="At door   /   "..reason end
    elseif summary then
        title,note="No other match yet","See current offers and busy drivers."
        if p.rules and p.rules.world==Z.World() and not Z.AlertAt(place) and #Z.alertSlots<Z.alertLimit then
            note="Keep your fare, crew and queue filters."
            label,tip,action="Watch again","Start a private ten-minute alert with the same preferences.","watchAgain"
        elseif p.rules or p.mode then
            note="View current options. No request sent."
            label,tip,action="View listings","Return to this destination.","browse"
        elseif Z.ScanPlace(place)==place then
            label,tip,action="Search spot","Look for new offers at this destination.","search"
        else
            label,tip,action="View listings","Return to this destination.","browse"
        end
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
    p.nameText:SetWidth(showCall and 172 or p:GetWidth()-(d and 316 or 214))
    p.why:SetWidth(showCall and 172 or p:GetWidth()-223)
    p.nameText:SetText(title)
    p.why:SetText(note)
    p.why:SetTextColor(unpack(d and C.mint or C.soft))
    p.icon:SetTexture(W.art..(d and "Signal" or "Clock"))
    p.fare:SetText(d and Z.Cost(d.price) or "")
    p.action,p.go.tip=action,tip
    p.go:SetShown(action~=nil)
    p.go.label:SetText(label or "")
    p.go.style=d and "Primary" or "Button"
    W.Paint(p.go,not p.confirm and action=="watch" and watching~=nil)
    p:Show()
end
