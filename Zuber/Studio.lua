local _,Z=...
local W,D=Z.ui,Z.drive
local C,text,pic,button=W.c,W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local p,view,index,alertUntil
local function board() W.Show("drive") end

function W.StudioShown()
    return p and p:IsShown()
end
function W.HideStudio()
    if W.StudioShown() then p:Hide() end
end
function W.StudioAlert(message)
    if not W.StudioShown() then return end
    alertUntil,p.message=GetTime()+5,nil
    p.note:SetTextColor(unpack(C.gold))
    p.note:SetText(message)
end
function W.PositionStudio()
    if not p then return end
    p:SetScale(math.max(.4,math.min(W.ComfortScale(),(UIParent:GetWidth()-12)/400,(UIParent:GetHeight()-12)/504)))
    p:ClearAllPoints()
    p:SetPoint("CENTER",UIParent,"CENTER",tonumber(Z.char.studioX) or 0,tonumber(Z.char.studioY) or 0)
end

local paint,selectTab
local function changed()
    paint()
    W.StudioAlert("The queue changed. Check the next rider.")
end

-- A single displayed job can change while hovering or holding a button.
-- Always compare against a fresh dispatch, even on keyboard activation.
local function command(row,job,risk)
    if D.active and D.short and not Z.trade and (not row or job and job.recruit) then return "recruit" end
    if not row then return D.active and "board" or "setup" end
    if not job.action or (risk or row.reviewHold) and job.action~="trade" then return "review" end
    return job.action
end
local function press(self)
    local q=p.queue
    self.down={row=q.row,state=q.state,price=q.price,job=q.job,shift=q.shift,action=q.action,winding=q.winding}
end
local function act(self)
    local down=self.down
    self.down=nil
    if not self:IsVisible() or view~="queue" then return end
    local q=p.queue
    if self==q.step and GetTime()<(q.nextStep or 0) then return end
    if q.shift~=D.shift or down and down.shift~=q.shift then return changed() end
    if self==q.wind then
        if D.winding~=q.winding or down and down.winding~=q.winding or not Z.SetWindDown(not D.winding) then
            return changed()
        end
        return paint()
    end
    local row,_,_,job=Z.Dispatch()
    local risk=row and Z.Risk("rider",row.key,nil,nil,nil,row)
    local action=command(row,job,risk)
    if row~=q.row or job~=q.job or q.action~=action
        or row and (not row.live or row.state~=q.state or row.price~=q.price)
        or down and (down.row~=row or down.job~=job or down.action~=action
            or down.state~=q.state or down.price~=q.price) then return changed() end
    if self==q.chat and row then return W.Chat(row,Z.WhisperLine("rider",row)) end
    if self==q.step and action=="recruit" then return W.OpenDriverCrew(false,true) end
    if not row then return board() end
    if self==q.all or action=="review" then return W.ShowRider(row) end
    local ok,why
    if action=="trade" then ok,why=Z.OpenTrade(row.key)
    elseif action=="invite" and GetTime()-row.since<.35 then
        return W.StudioAlert("Accepted. Give the rider a moment before inviting.")
    else ok,why=Z.DriverAction(row,action) end
    if not ok then W.StudioAlert(why)
    else
        q.nextStep=GetTime()+(action=="trade" and 1 or .35)
        alertUntil=nil
    end
    paint()
end
local captions={accept="Accept ride",invite="Invite rider",trade="Open trade",review="Review rider",recruit="Find helpers",
    board="Full queue",setup="Set up a shift"}

local function buildQueue(q)
    pic(q,"ExpressRow",0,0,364,73,nil,"BACKGROUND")
    q.photo=pic(q,"StampMoon",12,13,68,47)
    q.status=text(q,"",93,8,156,23,12,C.mint,true)
    q.dest=text(q,"",92,30,260,33,17,C.white,true)
    q.fare=text(q,"",240,8,109,23,12,C.gold,true,"RIGHT")
    pic(q,"Users",6,84,17,17,C.mint)
    q.crew=text(q,"",30,79,124,27,12,C.soft,true)
    q.stock=text(q,"",153,79,206,27,12,C.lilac,true,"RIGHT")
    pic(q,"ExpressGlass",0,112,364,176,nil,"BACKGROUND")
    q.title=text(q,"",17,122,232,22,13,C.mint,true)
    q.age=text(q,"",243,122,104,22,12,C.soft,false,"RIGHT")
    q.name=text(q,"",16,145,332,34,21,C.white,true)
    q.score=text(q,"",17,179,330,23,12,C.soft)
    q.hint=text(q,"",17,202,331,38,12,C.muted)
    q.hint:SetWordWrap(true)
    q.step=button(q,15,245,206,32,"",nil,act,"Primary",13)
    q.chat=button(q,230,245,119,32,"Whisper","Message",act)
    W.Tip(q.chat,"Open a whisper draft for this rider.")
    q.extra=button(q,230,245,119,32,"",nil,function()
        if q.shift~=D.shift then return changed() end
        if D.active then W.OpenLog() else W.OpenDriverCrew(false) end
    end)
    q.all=button(q,0,301,177,39,"Full queue","Users",act)
    q.wind=button(q,187,301,177,39,"Finish queue",nil,act)
    W.Tip(q.wind,"Pause new requests and end the shift when the last rider finishes. Reopen any time before then.")
    q.pay=button(q,187,301,177,39,"Crew pay","Coin",function() W.OpenDriverCrew(true) end)
    q.scout=button(q,0,301,177,39,"Scout spots","Signal",W.OpenScout)
    for _,b in ipairs({q.all,q.step,q.chat,q.wind}) do
        b:HookScript("OnMouseDown",press)
        b:HookScript("OnHide",function(self) self.down=nil end)
    end
end

local function drawQueue(q)
    local row,title,slot,job=Z.Dispatch()
    local active=D.active
    local n=#D.queue
    local dest=active and D.dest or "Prepare your shift"
    if dest~=q.place then
        q.place=dest
        W.StopLabel(q.dest,dest,17)
        W.Landscape(q.photo,active and W.Scene(D) or "StampMoon")
    end
    local status=not active and "OFF SHIFT" or D.winding and "FINISHING" or D.short and "CREW PAUSED"
        or D.shardPaused and "NEED SHARDS" or D.canInvite==false and "INVITES PAUSED"
        or (D.seats==0 or n>=D.limit) and "FULL" or "LIVE"
    q.status:SetText(status)
    q.status:SetTextColor(unpack(status=="LIVE" and C.mint or active and C.gold or C.lilac))
    q.fare:SetText(active and Z.Cost(D.price) or "")
    local helpers=math.max(0,(active and D.crew or Z.CrewSize())-1)
    q.crew:SetText(helpers.." / 2 helpers")
    q.crew:SetTextColor(unpack(helpers==2 and C.mint or C.gold))
    local _,_,held,spare=Z.ShardStatus()
    q.stock:SetText(spare and (held.." held    /    "..spare.." shards free") or "Check Soul Shards")
    local score,risk
    if row then score,risk=Z.ReviewInfo("rider",row) end
    q.row,q.job,q.shift,q.winding=row,job,D.shift,D.winding
    q.state,q.price,q.action=row and row.state,row and row.price,command(row,job,risk)
    local warning=risk and (row.state=="pending" or row.state=="accepted")
    q.title:SetText(row and (warning and "REVIEW RIDER" or title:upper()) or active and "DISPATCH" or "GET STARTED")
    q.title:SetTextColor(unpack(warning and C.red or job and C[job.tone] or C.mint))
    q.age:SetText(slot and ("#"..slot.." of "..n.."   /   "..Z.Age(GetTime()-row.at)) or "")
    q.name:SetText(row and row.name or active and title or "Ready to drive?")
    q.score:SetText(row and (Z.Cost(row.price).."   /   "..(score or "Unrated rider"))
        or active and (Z.char.autoInvite and "Auto-invite on" or "Manual invites") or "Choose a destination and set your fare.")
    q.score:SetTextColor(unpack(risk and C.red or C.soft))
    q.hint:SetText(warning and "Check the rating or block in the full queue before continuing." or job and job.hint
        or not active and "Bring two helpers and a Soul Shard for each summon."
        or Z.trade and "Finish the trade in game before moving on."
        or D.short and "Bring both helpers nearby to reopen requests."
        or D.shardPaused and "Gather more shards or lower your reserve in Drive."
        or D.canInvite==false and "Ask the leader for invite permissions."
        or "New requests appear here. You can close Studio and keep driving.")
    q.step.label:SetText(captions[q.action])
    q.chat:SetShown(row~=nil)
    q.extra:SetShown(not row)
    q.extra.label:SetText(active and "Ride log" or "Find clickers")
    q.wind:SetShown(n>0)
    q.wind.label:SetText(D.winding and "Reopen queue" or "Finish queue")
    W.Paint(q.wind,D.winding)
    q.all:SetShown(row~=nil)
    q.scout:SetShown(not row)
    q.pay:SetShown(n==0)
    return active and "Use Drive to change invites and shard reserves." or "Choose Go live in Drive to publish your listing."
end

local function money(value)
    return not value and "Unknown" or value==0 and "0c" or Z.Cost(value)
end
local function turn(delta)
    if not Z.Shifts()[index+delta] then return end
    index=index+delta
    paint()
    W.FadeIn(p.earnings)
end
local function buildEarnings(f)
    f.values={}
    pic(f,"ExpressGlass",0,0,364,137,nil,"BACKGROUND")
    f.when=text(f,"",16,9,215,22,12,C.lilac,true)
    f.dest=text(f,"",15,31,219,28,16,C.white,true)
    f.prev=button(f,237,18,31,31,"","Prev",function() turn(-1) end,"Icon")
    f.page=text(f,"",268,18,50,31,12,C.soft,true,"CENTER")
    f.next=button(f,318,18,31,31,"","Next",function() turn(1) end,"Icon")
    W.Tip(f.prev,"Newer shift")
    W.Tip(f.next,"Older shift")
    f.label=text(f,"",16,67,160,21,12,C.mint,true)
    f.net=text(f,"",15,87,330,37,23,C.white,true)
    f.count=text(f,"",174,67,174,21,12,C.soft,false,"RIGHT")
    local function line(name,y,color)
        text(f,name,6,y,136,25,13,C.soft)
        return text(f,"",145,y,211,25,14,color or C.white,true,"RIGHT")
    end
    f.base=line("Base fares",145)
    f.tips=line("Tips",173,C.gold)
    f.gross=line("Gross receipts",201)
    f.accrued=line("Crew shares",229,C.lilac)
    f.pace=line("Net / open hour",257,C.mint)
    f.split=button(f,0,301,177,39,"Calculator",nil,function() W.OpenHQ(index) end)
    W.Tip(f.split,"Try a different split of gross receipts including tips. Your agreements stay unchanged.")
    f.crew=button(f,187,301,177,39,"Crew pay","Coin",function() W.OpenDriverCrew(true) end)
    W.Tip(f.crew,"Check this session's agreements. Pay helpers manually in game.")
end

local function drawEarnings(f)
    local list=Z.Shifts()
    local s=list[index]
    local live=s and s==D.shift
    local r=Z.ShiftLedger(s,f.values)
    local minute=r and r.open and Z.Age(r.open)
    if f.last and f.shift==s and f.live==live and f.minute==minute and f.counted==(r and r.count)
        and f.rate==(r and r.perHour) and f.share==(r and r.accrued) and f.total==(r and r.gross)
        and f.index==index and f.size==#list then return f.last end
    f.shift,f.live,f.minute,f.counted,f.rate=s,live,minute,r and r.count,r and r.perHour
    f.share,f.total,f.index,f.size=r and r.accrued,r and r.gross,index,#list
    f.page:SetText((s and index or 0).." / "..#list)
    W.Enable(f.prev,index>1)
    W.Enable(f.next,index<#list)
    W.Enable(f.split,s~=nil)
    f.when:SetText(s and ((live and "LIVE" or "RECAP").."   /   "..date("%b %d, %H:%M",s.at)) or "SHIFT LEDGER")
    f.dest:SetText(s and s.dest or "No shifts yet")
    f.label:SetText(r and r.net and "AFTER SHARES" or "GROSS RECEIPTS")
    f.count:SetText(r and (r.count..(r.count==1 and " ride" or " rides").."   /   "..(minute and minute.." open" or "Time unknown")) or "")
    f.net:SetText(r and money(r.net or r.gross) or "Start a shift in Drive")
    f.gross:SetText(r and money(r.gross) or "-")
    f.base:SetText(r and money(r.base) or "-")
    f.tips:SetText(r and money(r.tips) or "-")
    f.accrued:SetText(r and money(r.accrued) or "-")
    f.pace:SetText(not r and "-" or r.perHour and money(r.perHour)
        or r.net and r.open and (live and "After 1 min" or "Under 1 min") or "Unknown")
    f.last=not s and "Settled rides will appear here." or not r.net and "Crew shares were not recorded for this shift."
        or "Shares use base fares only. Pay helpers in game."
    return f.last
end

local function forecast(upcoming)
    local f=p.demand
    if f.upcoming==upcoming then return end
    f.upcoming=upcoming
    alertUntil,p.message=nil,nil
    paint()
    W.FadeIn(f)
end

local function rememberPin(self)
    local f=p.demand
    self.down={dest=self.dest,slot=f.at,world=f.world,pin=f.pin,watch=f.watch}
end

-- This is the same session pin shown in Scout. Never move an active
-- alert to a new stop, even if its card moved under the pointer.
local function pinStop(self)
    local down,f=self.down,p.demand
    self.down=nil
    if not self:IsVisible() or view~="demand" then return end
    local rows,at=Z.Outlook(f.upcoming)
    local r=rows[self.index]
    if not r or r.dest~=self.dest or f.at~=at or Z.MarketWorld()~=f.world or Z.TrackedSpot()~=f.pin
        or Z.OpportunityEnabled()~=f.watch or down and (down.dest~=r.dest or down.slot~=at
            or down.world~=f.world or down.pin~=f.pin or down.watch~=f.watch) then
        paint()
        return W.StudioAlert("The suggestions changed. Check the stop again.")
    end
    if f.watch then
        if f.pin==r.dest then return W.OpenScout() end
        return W.StudioAlert("Manage your active alert in Scout spots first.")
    end
    local dest
    if r.dest~=f.pin then dest=r.dest end
    if not Z.TrackSpot(dest) then return W.StudioAlert("Check the destination in Scout spots.") end
    paint()
    W.StudioAlert(dest and "Tracking "..dest.." in Scout spots." or "Scout tracking cleared.")
end

local function buildDemand(f)
    text(f,"Where to drive",3,0,181,30,18,C.white,true)
    f.upcoming=false
    f.now=button(f,200,0,74,30,"Now",nil,function() forecast(false) end)
    f.next=button(f,280,0,84,30,"Next",nil,function() forecast(true) end)
    W.Tip(f.now,"Recent calls first. Stops with no other open driver lead, then calls per open driver.")
    W.Tip(f.next,"Plan for the next two-hour window using calls you heard on at least three previous days.")
    f.context=text(f,"",4,32,192,22,12,C.soft)
    f.slot=text(f,"",194,32,166,22,12,C.lilac,true,"RIGHT")
    f.cards={}
    for i=1,3 do
        local b=W.Group(f,0,58+(i-1)*79,364,73)
        f.cards[i]=b
        pic(b,"ExpressRow",0,0,364,73,nil,"BACKGROUND")
        b.image=pic(b,"StampMoon",10,17,55,39)
        b.dest=text(b,"",74,5,272,22,14,C.white,true)
        b.info=text(b,"",74,28,169,19,12,C.soft)
        b.label=text(b,"",74,47,61,20,10,C.muted,true)
        b.days={}
        for day=1,14 do
            local x=135+(14-day)*7.5+(day<=7 and 5 or 0)
            b.days[day]=pic(b,"PassFill",x,54,6,6)
        end
        b.pin=button(b,248,27,61,34,"Track",nil,pinStop)
        b.pin.index=i
        b.pin:HookScript("OnMouseDown",rememberPin)
        b.pin:HookScript("OnHide",function(self) self.down=nil end)
        W.Tip(b.pin)
        b.chart=W.TrendButton(b,315,27,35,"","studio")
    end
    f.empty=W.Group(f,0,73,364,186)
    pic(f.empty,"ExpressGlass",0,0,364,186,nil,"BACKGROUND")
    W.Landscape(pic(f.empty,"StampSea",136,20,92,64),"StampSea")
    f.empty.title=text(f.empty,"",10,92,344,30,17,C.white,true,"CENTER")
    f.empty.hint=text(f.empty,"",10,122,344,45,13,C.soft,false,"CENTER")
    f.empty.hint:SetWordWrap(true)
    f.all=button(f,0,301,177,39,"Demand map","Pin",W.OpenDemand)
    f.scout=button(f,187,301,177,39,"Scout spots","Signal",W.OpenScout)
end

local function drawDemand(f)
    local rows,slot=Z.Outlook(f.upcoming)
    local pin,watch=Z.TrackedSpot(),Z.OpportunityEnabled()
    if f.rows~=rows or f.pin~=pin or f.watch~=watch then
        f.rows,f.at,f.pin,f.watch,f.world=rows,slot,pin,watch,Z.MarketWorld()
        W.Paint(f.now,not f.upcoming)
        W.Paint(f.next,f.upcoming)
        f.context:SetText(f.upcoming and "Past calls at this time" or "Last 5 min + past calls")
        local hour=math.floor(slot/3600)%24
        f.slot:SetText(("%02d:00 - %02d:00 UTC"):format(hour,(hour+2)%24))
        f.empty:SetShown(#rows==0)
        if #rows==0 then
            f.empty.title:SetText(f.upcoming and "No pattern yet" or "No recent calls")
            f.empty.hint:SetText(f.upcoming and "A stop appears after calls in this window on three of the last 14 days."
                or "Scout open spots and check local fares.")
        end
        for i,b in ipairs(f.cards) do
            local r=rows[i]
            b:SetShown(r~=nil)
            b.chart.dest,b.pin.dest=r and r.dest,r and r.dest
            if r then
                local dest=r.dest
                if b.place~=dest then
                    b.place=dest
                    local theme=Z.ThemeFor(dest)
                    W.Landscape(b.image,theme[1])
                    W.StopLabel(b.dest,Z.doors[dest] and Z.doors[dest].label or dest,14)
                    b.dest:SetTextColor(unpack(theme[2]))
                end
                local recent=r.calls>0
                local signal=recent and r.calls..(r.calls==1 and " call" or " calls") or r.days.." of 14 days"
                b.info:SetText(signal.."  /  "..r.open.." open")
                b.info:SetTextColor(unpack(recent and C.mint or C.lilac))
                if b.history~=r.history then
                    b.history=r.history
                    b.label:SetText(r.weekly and "WEEKLY" or "HISTORY")
                    b.label:SetTextColor(unpack(r.weekly and C.gold or C.muted))
                    for day,t in ipairs(b.days) do
                        local weekly=r.weekly and (day==7 or day==14)
                        t:SetVertexColor(unpack(weekly and C.gold or r.history[day] and C.lilac or C.dim))
                        t:SetAlpha(r.history[day] and 1 or .35)
                    end
                end
                W.Paint(b.pin,pin==dest)
                b.pin.label:SetText(pin==dest and (watch and "Alerts" or "Clear") or "Track")
                b.pin.tip=watch and pin==dest and "Manage alerts for "..dest.." in Scout spots."
                    or watch and "Manage your active alert in Scout spots before switching stops."
                    or pin==dest and "Stop tracking "..dest.." in Scout spots."
                    or "Track "..dest.." in Scout spots for this session. Your listing stays the same."
                b.chart.tip="Compare fares for "..dest..".\n"..r.days.." of the last 14 days had calls at this time."
                    ..(r.weekly and "\nCalls heard on this weekday both weeks." or "")
            end
        end
    end
    if #rows==0 then return "Only calls you heard on this realm and faction." end
    return "Squares mark days with calls, oldest first.\nOpen counts show other drivers available now."
end

local function park(self)
    if not self.dragging then return end
    self.dragging=nil
    self:StopMovingOrSizing()
    local x,y=self:GetCenter()
    local cx,cy=UIParent:GetCenter()
    if x and cx then Z.char.studioX,Z.char.studioY=x-cx/self:GetScale(),y-cy/self:GetScale() end
end
local function build()
    p=CreateFrame("Frame","ZuberStudio",UIParent)
    W.studio=p
    p:Hide()
    p:SetSize(400,504)
    p:SetFrameStrata("DIALOG")
    p:SetClampedToScreen(true)
    p:SetMovable(true)
    p:EnableMouse(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart",function(self) self.dragging=true self:StartMoving() end)
    p:SetScript("OnDragStop",park)
    p:SetScript("OnHide",function(self)
        park(self)
        alertUntil=nil
        p.queue.row,p.queue.shift,p.demand.rows=nil,nil,nil
        W.UpdateTracker()
    end)
    table.insert(UISpecialFrames,"ZuberStudio")
    pic(p,"ExpressSky",0,0,400,504,nil,"BACKGROUND")
    pic(p,"Mark",17,14,37,37)
    text(p,"Zuber",61,15,83,31,22,C.white,true)
    text(p,"STUDIO",144,19,81,25,12,C.mint,true)
    p.full=button(p,238,14,104,34,"Drive","Wheel",board)
    p.close=button(p,352,15,30,30,"","X",W.HideStudio,"Icon")
    p.tabs={}
    for i,key in ipairs({"queue","earnings","demand"}) do
        local name=key
        local tab=button(p,18+(i-1)*124,62,116,34,({"Queue","Earnings","Demand"})[i],nil,function() selectTab(name) end)
        p.tabs[name]=tab
        p[name]=W.Group(p,18,108,364,340)
        p[name]:Hide()
    end
    buildQueue(p.queue)
    buildEarnings(p.earnings)
    buildDemand(p.demand)
    p.note=text(p,"",21,453,358,39,12,C.muted,false,"CENTER")
    p.note:SetWordWrap(true)
end

local draw={queue=drawQueue,earnings=drawEarnings,demand=drawDemand}
local function queueCount()
    local n=#D.queue
    if p.size~=n then
        p.size=n
        p.tabs.queue.label:SetText(n>0 and "Queue  ("..n..")" or "Queue")
    end
end
paint=function()
    queueCount()
    p.live,p.nextPaint=D.active,GetTime()+3
    local note=draw[view](p[view])
    if alertUntil and GetTime()>=alertUntil then
        alertUntil,p.message=nil,nil
    end
    if not alertUntil and p.message~=note then
        p.message=note
        alertUntil=nil
        p.note:SetTextColor(unpack(C.muted))
        p.note:SetText(note)
    end
end

selectTab=function(name)
    alertUntil,p.message,view=nil,nil,name
    for key,b in pairs(p.tabs) do
        p[key]:SetShown(view==key)
        W.Paint(b,view==key)
    end
    paint()
    W.FadeIn(p[view])
end

function W.StudioTick(t)
    if not W.StudioShown() then return end
    if Z.ride then return W.Show("trip") end
    if Z.ClickerPay.Helping() then return W.OpenClickerShift() end
    if view=="queue" and p.live and not D.active then
        index=1
        return selectTab("earnings")
    end
    if view=="earnings" or view=="queue" and D.active or t>=p.nextPaint or p.live~=D.active or alertUntil then paint()
    else queueCount() end
end

function W.OpenStudio(name,page)
    if Z.ride then return W.Show("trip") end
    if Z.ClickerPay.Helping() then return W.OpenClickerShift() end
    if Z.Public(select(2,UnitClass("player")))~="WARLOCK" then
        board()
        return W.Alert("Driver Studio is for Warlocks. Join a crew in Clickers.")
    end
    W.guideDue=nil
    if W.guide then W.guide:Hide() end
    W.HideExpress()
    if Z.IsOpen() then W.window:Hide() end
    if not p then build() end
    W.PositionStudio()
    index=page and Z.Shifts()[page] and page or 1
    p:Show()
    W.UpdateTracker()
    selectTab(draw[name] and name or "queue")
end
