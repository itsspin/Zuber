local _,Z=...
local W=Z.ui
local text,pic,button,C=W.Text,W.Pic,W.Button,W.c
local unpack=unpack or table.unpack
local p,place,previous,draft,opening
local lines={false,0,1,3}

local function update()
    if opening or W.view~="alerts" then return end
    p.confirm=nil
    W.Draw()
end

local function apply()
    local watch=Z.net.watch
    if p.invalid then return end
    if watch and watch.place~=place and (watch~=p.confirm or GetTime()>=p.confirmUntil) then
        p.confirm,p.confirmUntil=watch,GetTime()+5
        W.Draw()
        return W.Alert("Replace the alert for "..watch.place.."? Click again to confirm.")
    end
    local ok,why=Z.Watch(place,draft,draft.mode,draft.saved)
    if not ok then return W.Alert(why) end
    p.confirm=nil
    p.amount:ClearFocus()
    W.Draw()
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
    local d=Z.net.opening==offer and Z.AlertOffer(offer)
    if Z.net.opening==offer then Z.net.opening=nil end
    W.ShowOpening(offer.rules.place,offer.rules.saved)
    if not d then return W.Alert("This opening changed. Check current fares and availability.") end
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
    local d=currentMatch()
    if not d or d~=selected or not Z.QuoteValid(d,true) then
        W.Draw()
        return W.Alert("The offer changed. Review the new price and driver.")
    end
    local rules={world=draft.world,place=place,fare=draft.fare,ahead=draft.ahead,fullCrew=draft.fullCrew,
        saved=draft.saved,mode=draft.mode}
    W.ShowOpening(place,rules.saved)
    W.Review(d,"Ride alert",rules.saved,rules,rules.mode)
end

function W.BuildAlerts(root)
    p=W.Group(root,0,0,800,566)
    W.alerts=p
    p:Hide()
    p.back=button(p,26,81,108,37,"Back","Prev",function() W.Show(previous) end)
    text(p,"Ride alert",151,76,280,43,28,C.white,true)
    text(p,"One private alert for a new opening in the next 10 minutes.",29,124,542,28,14,C.soft)
    pic(p,"Sheet",25,170,449,389,nil,"BACKGROUND")
    p.image=pic(p,"StampFire",44,189,82,58)
    p.place=text(p,"",140,191,313,28,18,C.white,true)
    p.sub=text(p,"",140,220,313,22,13,C.soft)
    text(p,"Maximum fare",46,267,220,28,15,C.white,true)
    p.cap=text(p,"",46,294,242,23,12,C.muted)
    p.amount=W.Input(p,295,269,157,"Any fare",10)
    p.amount:HookScript("OnTextChanged",update)
    p.amount:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    text(p,"Riders ahead",46,331,180,26,15,C.white,true)
    p.ahead={}
    for i,label in ipairs({"Any","None","Up to 1","Up to 3"}) do
        p.ahead[i]=button(p,45+103*(i-1),363,97,37,label,nil,function()
            draft.ahead=lines[i] or nil
            update()
        end)
    end
    p.crew=button(p,45,419,407,41,"Require two helpers","Check",function()
        draft.fullCrew=not draft.fullCrew
        update()
    end)
    W.Tip(p.crew,"Require the driver to report a full crew. This cannot guarantee that both helpers will click.")
    p.rules=text(p,"",46,474,403,61,13,C.muted)
    p.rules:SetWordWrap(true)
    pic(p,"Sheet",488,170,287,389,nil,"BACKGROUND")
    p.icon=pic(p,"Signal",511,191,22,22,C.mint)
    p.heading=text(p,"",544,187,213,30,15,C.white,true)
    p.name=text(p,"",510,228,245,30,18,C.white,true)
    p.note=text(p,"",510,259,243,52,13,C.soft)
    p.note:SetWordWrap(true)
    p.review=button(p,509,320,244,41,"Review",nil,review)
    p.review:HookScript("OnMouseDown",function() p.down=p.best end)
    p.review:HookScript("OnHide",function() p.down=nil end)
    p.state=text(p,"",505,378,253,32,13,C.mint,true,"CENTER")
    p.save=button(p,509,418,244,46,"Start alert","Clock",apply,"Primary",14)
    p.stop=button(p,509,479,244,39,"Stop alert",nil,function()
        if Z.net.watch and Z.net.watch.place==place then Z.StopWatch() update() end
    end)
    p.reminder=text(p,"No booking or public chat.",501,480,260,38,12,C.muted,false,"CENTER")
end

function W.OpenAlerts(dest,back,savedOnly,filters)
    if Z.ride then return W.Show("trip") end
    if Z.drive.active then return W.Show("drive") end
    if not dest or Z.ScanPlace(dest)~=dest then return W.OpenStops() end
    local watch=Z.net.watch
    local active=watch and watch.place==dest and watch or filters
    previous,place=back or "find",dest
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
end

function W.DrawAlerts()
    if opening then return end
    local watch=Z.net.watch
    local active=watch and watch.place==place
    local theme=Z.ThemeFor(place)
    local raw=Z.Trim(p.amount:GetText())
    draft.fare=Z.ParseGold(raw)
    p.invalid=raw~="" and not draft.fare
    local cap=Z.FareLimit({dest=place,door=Z.doors[place]~=nil})
    p.image:SetTexture(W.art..theme[1])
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
    local d=currentMatch()
    p.best=d
    p.heading:SetText("Available now")
    p.name:SetText(p.invalid and "Check fare" or d and d.name or "No match yet")
    p.note:SetText(p.invalid and "Enter gold like 1.25 or clear the field."
        or d and ((d.queueKnown and d.queue.." ahead" or "Queue unknown").."   /   "..(d.team and d.team.." in crew" or "Crew unknown"))
        or "You can watch for a new offer that meets these conditions.")
    p.review:SetShown(not not d)
    p.review.label:SetText(d and "Review   /   "..Z.Cost(d.price) or "")
    p.state:SetText(active and ("Watching   /   "..Z.Age(watch.untilAt-GetTime()).." left")
        or watch and ("Watching "..watch.place) or "Alert off")
    p.stop:SetShown(not not active)
    p.reminder:SetShown(not active)
    p.save.label:SetText(active and "Update alert" or watch and (watch==p.confirm and GetTime()<p.confirmUntil and "Confirm change" or "Replace alert") or "Start alert")
    W.Enable(p.save,not p.invalid and not Z.drive.active and not Z.ride)
    return "Already open? Review a match now. Alerts only notify you when another offer qualifies."
end
