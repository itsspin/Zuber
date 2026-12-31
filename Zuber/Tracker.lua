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
    local x,y=Z.char.trackerX,Z.char.trackerY
    b:ClearAllPoints()
    if type(x)=="number" and type(y)=="number" and x>=0 and y>=0 and x<=1 and y<=1 then
        local cx=math.max(190,math.min(width-190,width*x))
        local cy=math.max(42,math.min(height-42,height*y))
        b:SetPoint("CENTER",UIParent,"BOTTOMLEFT",cx,cy)
    else b:SetPoint("TOP",UIParent,"TOP",0,-102) end
end

local function park(b)
    if not b.dragging then return end
    b:StopMovingOrSizing()
    b.dragging=nil
    local x,y=b:GetCenter()
    if x and y then
        Z.char.trackerX=x/UIParent:GetWidth()
        Z.char.trackerY=y/UIParent:GetHeight()
    end
    W.TrackerPosition()
    b.ignore=GetTime()+.15
end

local function open(b,mouse)
    if b.dragging or b.ignore and GetTime()<b.ignore then return end
    if mouse=="RightButton" then
        muted=b.activity
        b:Hide()
    elseif Z.ride then W.Show("trip")
    elseif D.active then W.Show("drive")
    elseif Z.ClickerPay.Helping() then W.OpenClickerShift()
    elseif b.offer then W.ReviewAlert(b.offer)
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
    b:SetScript("OnClick",open)
    pic(b,"Tray",0,0,372,76,nil,"BACKGROUND")
    b.image=pic(b,"StampTown",17,18,58,40)
    b.title=text(b,"",86,8,245,23,14,C.white,true)
    b.note=text(b,"",86,31,245,21,12,C.mint)
    b.meters={}
    for i=1,4 do b.meters[i]=W.Meter(b,86+(i-1)*62,57,58,4) end
    pic(b,"Next",337,28,19,19,C.soft)
    W.Tip(b)
end

local function rideNote(r)
    if r.state=="arrived" then
        local _,name=Z.Trader(r)
        return (r.landed and "Trade with " or "Verify arrival   /   ")..name,C.gold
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

function W.UpdateTracker()
    local b,r=W.tracker,Z.ride
    if not b then return end
    local s=Z.summary
    local pending=s and ((s.receipt and not s.receipt.stars) or s.fallback
        or (s.trip and not s.receipt and s.trip.state=="arrived"))
    local helper=Z.ClickerPay.Helping()
    local opening=Z.net.opening
    local activity=r or D.active and D or helper and Z.ClickerPay or opening or pending and s
    b.offer=activity==opening and opening or nil
    if Z.IsOpen() or not activity then
        muted,b.activity=nil,nil
        b:Hide()
        return
    end
    if W.toast:IsShown() or muted==activity then b:Hide() return end
    local title,note,tint,where,step,detail
    if r then
        where=r.d.dest
        title=where.."   /   "..Z.Cost(r.price)
        note,tint=rideNote(r)
        step=r.landed and 4 or r.summonAt and 3 or stage[r.state] or 1
        detail="Ride with "..r.d.name
    elseif D.active then
        where=D.dest
        title=(D.winding and "Finishing" or Z.DrivePaused() and "Paused" or "Driving").."   /   "..where
        note=dispatch()
        tint=Z.DrivePaused() and C.gold or C.mint
        detail=#D.queue.." in queue. Open Drive to review the next action."
    elseif helper then
        title,note=Z.ClickerPay.Tracker()
        detail="Review your clicker agreement and earnings."
    elseif opening then
        local d=Z.AlertOffer(opening)
        where=opening.rules.place
        title=where.."   /   "..(d and Z.Cost(d.price) or "Changed")
        note=d and ("Review offer   /   "..d.name) or "View latest listings"
        tint=d and C.mint or C.gold
        detail="Your private ride alert"
    else
        where=s.d.dest
        title=where.."   /   "..Z.Cost(s.price)
        note=s.receipt and "Rate your driver" or s.fallback and "Ride ended   /   Review other drivers" or "Review your trip"
        if s.fallback then
            local replacement=Z.Replacement(where,s.fallback,s.saved,s.rules,s.mode)
            if replacement then
                title=where.."   /   "..Z.Cost(replacement.price)
                note="Review offer   /   "..replacement.name
            end
        end
        tint=s.fallback and C.gold or C.mint
        detail=s.text
        step=s.receipt and 4 or nil
    end
    local theme=where and Z.ThemeFor(where)
    local art=theme and theme[1] or helper and "StampGrove" or "StampRuins"
    if b.art~=art then b.image:SetTexture(W.art..art) b.art=art end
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
end
