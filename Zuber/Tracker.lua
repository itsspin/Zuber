local _,Z=...
local W,D=Z.ui,Z.drive
local C,text,pic=W.c,W.Text,W.Pic
local unpack=unpack or table.unpack
local muted
local status={
    requesting="Request sent",queued="In queue",accepted="Accepted",invited="Check invite",
    summoning="Ritual started",portal="Ritual complete",arrived="Verify arrival",
}
local stage={requesting=1,queued=1,accepted=2,invited=2,summoning=3,portal=3,arrived=3}

-- Store the center as a fraction of the screen. Changing UI scale or
-- resolution must not strand the tracker off-screen.
function W.TrackerPosition()
    local b=W.tracker
    if not b or b.dragging then return end
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    local scale=math.min(W.ReadingScale(),(width-8)/380,(height-8)/b:GetHeight())
    if scale<=0 then return end
    b:SetScale(scale)
    width,height=width/scale,height/scale
    local x,y=Z.char.trackerX,Z.char.trackerY
    b:ClearAllPoints()
    if type(x)=="number" and type(y)=="number" and x>=0 and y>=0 and x<=1 and y<=1 then
        local cx=math.max(190,math.min(width-190,width*x))
        -- Positions refer to the header so toggling the details doesn't
        -- push the controls away from the pointer near the top of the UI.
        local half=b:GetHeight()/2
        local cy=math.max(half+4,math.min(height-half-4,height*y+38-half))
        b:SetPoint("CENTER",UIParent,"BOTTOMLEFT",cx,cy)
    else b:SetPoint("TOP",UIParent,"TOP",0,-math.max(4,math.min(102,height-b:GetHeight()-4))) end
end

local function park(b)
    if not b.dragging then return end
    b:StopMovingOrSizing()
    b.dragging=nil
    local x,y=b:GetCenter()
    if x and y then
        local scale=b:GetScale()
        Z.char.trackerX=x*scale/UIParent:GetWidth()
        Z.char.trackerY=(y+b:GetHeight()/2-38)*scale/UIParent:GetHeight()
    end
    W.TrackerPosition()
    b.ignore=GetTime()+.15
end

local function clearRally(b)
    if b.rallyTimer then b.rallyTimer:Cancel() end
    b.rallyTimer,b.rally=nil,nil
end

local function open(b,mouse)
    local press=b.press
    b.press=nil
    if not b:IsVisible() or press and press~=b.activity then return end
    if b.dragging or b.ignore and GetTime()<b.ignore then return end
    if b.rally then
        local previous=b.rally
        W.UpdateTracker()
        if not b:IsVisible() or b.rally~=previous then return end
    end
    if mouse=="RightButton" then
        muted=b.activity
        b:Hide()
    elseif Z.ride and IsShiftKeyDown and IsShiftKeyDown() then W.ToggleCard(b)
    elseif Z.ride then W.Show("trip")
    elseif D.active and IsShiftKeyDown and IsShiftKeyDown() then W.OpenStudio()
    elseif D.active then W.Show("drive")
    elseif Z.ClickerPay.Helping() then W.OpenClickerShift()
    elseif b.offer then W.ReviewAlert(b.offer)
    elseif b.rally then W.OpenRally(b.rally.place)
    elseif Z.summary then W.Show("trip")
    else W.Show("find") end
end

function W.BuildCompanion()
    local b=CreateFrame("Button",nil,UIParent)
    W.tracker=b
    b:Hide()
    b:SetSize(372,76)
    b:SetMovable(true)
    b:SetClampedToScreen(true)
    W.TrackerPosition()
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart",function(self)
        if not InCombatLockdown() then self.dragging=true self:StartMoving() end
    end)
    b:SetScript("OnDragStop",park)
    b:SetScript("OnHide",park)
    b:HookScript("OnHide",function(self) if not self:IsShown() then clearRally(self) end end)
    b:SetScript("OnClick",open)
    b:HookScript("OnMouseDown",function(self) self.press=self.activity end)
    b.compact=pic(b,"Tray",0,0,372,76,nil,"BACKGROUND")
    b.image=pic(b,"StampTown",17,18,58,40)
    b.title=text(b,"",86,8,245,23,14,C.white,true)
    b.note=text(b,"",86,31,245,21,12,C.mint)
    b.meters={}
    for i=1,4 do b.meters[i]=W.Meter(b,86+(i-1)*62,57,58,4) end
    b.arrow=pic(b,"Next",337,28,19,19,C.soft)
    W.BuildRideToggle(b)
    b.full=false
    W.Tip(b)
end

local function rideNote(r,partner)
    local t=Z.trade
    if t and t.ride==r and t.closed and t.matched and t.covered and not t.invalid then
        return "Waiting for trade result",C.gold
    end
    if r.state=="arrived" then
        return (r.landed and "Trade with " or "Verify arrival   /   ")..partner,C.gold
    end
    if r.lostAt then return "Group changed   /   Checking roster",C.gold end
    if r.acceptedSummon then return "In transit   /   Wait for arrival",C.lilac end
    if r.summonAt and not r.landed then return "Check the summon prompt",C.gold end
    if r.noPrompt then return "No prompt   /   Check with driver",C.gold end
    local line=Z.RitualStatus(r)
    if line then
        local crew=line.reason=="stock" and "Low shards" or line.reason=="combat" and "In combat" or line.helpers.."/2 helpers"
        return (line.ahead==0 and "First in line" or line.ahead.." ahead").."   /   "..crew,line.reason=="ready" and C.mint or C.gold
    end
    if r.state=="invited" and r.joined then
        if Z.CheckInLine(r) then return "In group   /   Check in with driver",C.gold end
        return "In group   /   "..r.d.name,C.mint
    end
    if Z.CheckInLine(r) then return "Invite delayed   /   Check in",C.gold end
    if r.position then return "No. "..r.position.." in line   /   "..r.d.name,C.mint end
    return (status[r.state] or "Review ride").."   /   "..r.d.name,C.mint
end

local function dispatch()
    local row,action=Z.Dispatch()
    if row then return action.."   /   "..row.name end
    return D.short and "Waiting for helpers" or D.winding and "Finishing this queue"
        or D.shardPaused and "Shard limit reached" or D.canInvite==false and "No invite permission" or action
end

local function rallyNote(board,soon)
    local me,crew=board.mine,board.party
    if not me or not me.status then return "Check your availability",C.gold end
    if Z.rallyPrompt and Z.rallyPrompt.live then return "Check the summon prompt",C.gold,4 end
    if crew.mine and crew.mine.accepted then return "At the stop? Tap to check in",C.mint,4 end
    if soon and not me.claim and not board.assigned then return "Refresh your check-in soon",C.gold end
    if crew.casters==0 then return "Waiting for a Warlock",C.gold end
    if crew.helpers<2 then return crew.helpers==1 and "Need one more clicker" or "Need two clickers",C.gold end
    if me.claim then return "Warlock   /   "..me.claim.name,C.lilac,4 end
    if board.assigned then return "Rider   /   "..board.assigned.name,C.lilac,4 end
    if me.status=="C" and #board.claimed>0 then return "Watch for the portal",C.lilac,4 end
    if me.position then return "No. "..me.position.." in line   /   Crew ready",C.mint end
    if me.status=="W" and board.next then return "Next   /   "..board.next.name,C.mint end
    if #board.waiting>0 then return "Ready to click   /   "..#board.waiting.." waiting",C.mint end
    if #board.claimed>0 then return "All riders paired",C.mint end
    return "Crew ready   /   No one waiting",C.mint
end

-- A public listing can dirty the UI, but only a group change or a deadline
-- needs another roster read. No ticking countdown runs under the tracker.
local function wakeRally()
    W.tracker.rallyTimer=nil
    W.UpdateTracker()
end

local function rallyInfo(b,rec)
    local now=Z.Public(GetServerTime())
    if not now then return end
    local board=Z.Rally.Board(rec.place)
    local crew=board.party
    if not crew.mode or crew.mine~=rec then return end
    local left=rec.stamp+Z.party.ttl-now
    local delay=left>20 and left-20 or left
    for _,m in ipairs(crew.members) do
        if m.status and m.status~="D" and m.status~="T" then delay=math.min(delay,m.stamp+Z.party.ttl-now) end
        if m.left then delay=math.min(delay,m.left) end
    end
    clearRally(b)
    b.rally,b.rallyRevision=rec,Z.party.revision
    b.rallyTimer=C_Timer.NewTimer(math.max(1,delay),wakeRally)
    local note,tint,step=rallyNote(board,left<=20)
    local ready=math.min(1,crew.casters)+math.min(2,crew.helpers)
    local door=Z.doors[rec.place]
    local label=door and door.label or rec.place
    local title=#label<=20 and "Rally  /  "..label or label
    local detail="Free group summons   /   "..#board.waiting.." waiting, "..#board.claimed.." paired."
        .."\nThe bars show one Warlock, two clickers and a pairing. Cast and accept in game."
    return title,note,tint,step or ready,detail
end

function W.UpdateTracker(reveal)
    local b,r=W.tracker,Z.ride
    if not b then return end
    local s=Z.summary
    local pending=s and ((s.receipt and not s.receipt.stars) or s.fallback
        or (s.trip and not s.receipt and s.trip.state=="arrived"))
    local helper=Z.ClickerPay.Helping()
    local opening=Z.net.opening
    local activity=r or D.active and D or helper and Z.ClickerPay or opening or pending and s
    b.offer=activity==opening and opening or nil
    local rally=not activity and Z.party.Mine()
    if rally and (rally.state=="N" or rally.state=="W" or rally.state=="C") then activity=rally
    else rally=nil end
    local full=W.SyncCard(b,r)
    if Z.IsOpen() or W.ExpressShown() or W.StudioShown() or not activity then
        muted,b.activity=nil,nil
        b:Hide()
        W.PaintCard(b,nil,false)
        return
    end
    if reveal==true then muted=nil end
    if W.toast:IsShown() or muted==activity then b:Hide() return end
    if b.rally and not rally then clearRally(b) end
    local title,note,tint,where,step,detail,key,partner
    if r then
        where=r.d.dest
        local dest=r.d.door and Z.doors[where] and Z.doors[where].label or where
        title=full and dest or dest.."   /   "..Z.Cost(r.price)
        if r.state=="arrived" then key,partner=Z.Trader(r) end
        note,tint=rideNote(r,partner)
        if full and r.landed then note="Arrived   /   Check the fare" end
        step=r.landed and 4 or r.summonAt and 3 or stage[r.state] or 1
        detail="Ride with "..r.d.name.." to "..dest.." for "..Z.Cost(r.price)..".\nShift-click to toggle trip details."
    elseif D.active then
        where=D.dest
        title=(D.winding and "Finishing" or Z.DrivePaused() and "Paused" or "Driving").."   /   "..where
        note=dispatch()
        tint=Z.DrivePaused() and C.gold or C.mint
        detail=#D.queue.." in queue. Shift-click for Driver Studio."
    elseif helper then
        title,note=Z.ClickerPay.Tracker()
        detail="Review your clicker agreement and earnings."
    elseif opening then
        local d=Z.AlertOffer(opening)
        where=opening.rules.place
        title=where.."   /   "..(d and Z.Cost(d.price) or "Changed")
        note=d and ("Review ride   /   "..d.name) or "View latest listings"
        tint=d and C.mint or C.gold
        detail=Z.net.readyAlerts>1 and (Z.net.readyAlerts.." openings in Ride alerts. Type /zuber alerts to see all.")
            or "Your private ride alert"
    elseif rally then
        if b:IsShown() and b.rally==rally and b.rallyTimer and b.rallyRevision==Z.party.revision then return end
        where=rally.place
        title,note,tint,step,detail=rallyInfo(b,rally)
        if not title then b:Hide() return end
    else
        where=s.d.dest
        title=where.."   /   "..Z.Cost(s.price)
        note=s.receipt and "Rate your driver" or "Review your trip"
        tint=s.fallback and C.gold or C.mint
        detail=s.text
        if s.fallback then
            local replacement=Z.Replacement(where,Z.MatchExclusions(where),s.saved,s.rules,s.mode)
            local limit=Z.RecoveryLimit(s.rules,s.d)
            detail=detail.."\n"..limit..". You choose whether to send a new request."
            if replacement then
                title=where.."   /   "..Z.Cost(replacement.price)
                note="Review ride   /   "..replacement.name
                tint=C.mint
            else
                title=where.."   /   "..limit
                note="Ride ended   /   Review options"
            end
        end
        step=s.receipt and 4 or nil
    end
    local theme=where and Z.ThemeFor(where)
    local art=theme and theme[1] or helper and "StampGrove" or "StampRuins"
    if b.art~=art then W.Landscape(b.image,art) b.art=art end
    if b.title:GetText()~=title then b.title:SetText(title) end
    if b.note:GetText()~=note then b.note:SetText(note) end
    if b.tint~=tint then b.note:SetTextColor(unpack(tint or C.mint)) b.tint=tint end
    if step~=b.phase or b.activity~=activity then
        b.phase,b.activity=step,activity
        for i,m in ipairs(b.meters) do
            m:SetShown(step~=nil)
            W.Fill(m,step and i<=step and 1 or 0,i==step and C.lilac or C.mint)
        end
        b.title:SetPoint("TOPLEFT",b,"TOPLEFT",86,step and -8 or -14)
        b.note:SetPoint("TOPLEFT",b,"TOPLEFT",86,step and -31 or -38)
    end
    b.tip=(detail or title).."\n"..title.."\n"..note.."\nClick to open. Drag to move. Right-click to hide."
    b:Show()
    W.PaintCard(b,r,full,key,partner)
end
