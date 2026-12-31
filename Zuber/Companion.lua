local _,Z=...
local W,C=Z.ui,Z.ui.c
local pic,text,button=W.Pic,W.Text,W.Button
local unpack=unpack or table.unpack
local card,expanded

-- The compact tracker owns the only clock. Expanding adds no timer,
-- ticker, network query or saved rider details.
local function obstructed(r)
    return Z.trade or r.pending or r.summonAt and not r.landed
        or TradeFrame and TradeFrame:IsShown()
end
function W.CanTrack(r)
    return r and not obstructed(r)
end

function W.ToggleCard(b)
    if b.activity~=Z.ride or not W.CanTrack(Z.ride) or not b:IsVisible() then return end
    if expanded then expanded=nil else expanded=Z.ride end
    W.UpdateTracker()
end

function W.BuildRideToggle(b)
    b.toggle=button(b,330,21,33,33,"","Plus",function() W.ToggleCard(b) end,"Icon")
    W.Tip(b.toggle,"Expand trip details. Shift-click the tracker to toggle.")
    b.toggle:Hide()
end

function W.SyncCard(b,r)
    if expanded and expanded~=r then expanded=nil end
    local can=W.CanTrack(r)
    b.toggle:SetShown(can or false)
    b.arrow:SetShown(not can)
    return can and expanded==r
end

function W.TrackRide()
    local r=Z.ride
    if not r then return W.Show(Z.summary and "trip" or Z.drive.active and "drive" or "find") end
    if not W.CanTrack(r) then return Z.Notify("Check the in-game prompt or trade first.") end
    if not W.tracker then W.BuildTracker() end
    W.HideStudio()
    W.HideExpress()
    if W.guide then W.guide:Hide() end
    if Z.IsOpen() then W.window:Hide() end
    expanded=r
    W.UpdateTracker(true)
end

local function seconds(n)
    if n<60 then return n.."s" end
    return math.floor(n/60).."m"..(n%60==0 and "" or " "..(n%60).."s")
end

-- Use the original quote for the driver and the live trade recipient
-- for payment. An alternate caster may be a different person.
local function nextStep(r,line,partner)
    if r.landed and r.state=="arrived" then
        return "Trade with "..partner,"Check the name and amount before paying.",C.gold
    end
    if r.state=="arrived" then return "Check your arrival","Verify where you landed before opening trade.",C.gold end
    if r.lostAt then return "Checking the group","Wait for the roster to update.",C.gold end
    if r.noPrompt then return "No summon prompt","Check with your driver before trying again.",C.gold end
    if line then
        if line.reason=="crew" then return "Waiting for helpers","Stay in the group while the crew gets ready.",C.gold end
        if line.reason=="stock" then return "Waiting for a shard","The driver needs another Soul Shard.",C.gold end
        if line.reason=="combat" then return "Driver in combat","The ritual can resume after combat.",C.gold end
        if line.ahead==0 then return "You're next","Stay in the group and watch for the prompt.",C.mint end
        if line.low then
            local wait=seconds(line.low)..(line.low==line.high and "" or " to "..seconds(line.high))
            local age=math.max(0,math.floor(GetTime()-line.at))
            return "About "..wait,"Driver estimate   /   "..(age<2 and "Just now" or age.."s ago"),C.mint
        end
        return "Crew ready","Stay in the group until your turn.",C.mint
    end
    if r.state=="invited" and r.joined then
        if r.lineSeq then return "Queue update overdue","Ask your driver for a fresh update.",C.gold end
        return "Waiting for the ritual","Stay in the group until your turn.",C.lilac
    end
    if r.state=="portal" or r.state=="summoning" then
        return "Watch for the prompt","Check the destination before accepting.",C.lilac
    end
    if r.state=="requesting" then return "Waiting for a reply","Your request is with the driver.",C.soft end
    if r.state=="queued" then return "In the driver's queue","Keep a group slot free for the invite.",C.soft end
    return "Watch for the invite","Check who invited you before joining.",C.mint
end

local function draft(r)
    if not Z.db.whispersOff then return Z.CheckInLine(r) or r.state=="requesting" and r.draft or nil end
end

local function stamp(b)
    b.down={ride=card.ride,state=card.state,price=card.price,key=card.key,trade=card.trade,line=card.line}
end

local function click(b)
    local f,r,down=card,Z.ride,b.down
    b.down=nil
    if not b:IsVisible() or not r or r~=f.ride or expanded~=r or not W.CanTrack(r) then return end
    local key=r.state=="arrived" and Z.Trader(r) or r.key
    local trade=r.landed and r.state=="arrived" and r.price>0 or false
    local line=draft(r)
    if r.state~=f.state or r.price~=f.price or key~=f.key or trade~=f.trade or line~=f.line
        or down and (down.ride~=r or down.state~=r.state or down.price~=r.price
            or down.key~=key or down.trade~=trade or down.line~=line) then
        W.UpdateTracker()
        return Z.Notify("Ride updated. Check the current details before continuing.")
    end
    if b==f.chat then
        if InCombatLockdown() then return Z.Notify("Open chat after combat.") end
        return W.Chat(r.d,line)
    end
    if not trade then return W.Show("trip") end
    if r.tradeClick and GetTime()-r.tradeClick<1 then return end
    local ok,why=Z.OpenTrade(key)
    if ok then r.tradeClick=GetTime() else Z.Notify(why) end
end

local function build(b)
    local f=W.Group(b,0,75,372,190)
    card,b.card=f,f
    f:Hide()
    b.backdrop=pic(b,"RallyPanel",0,0,372,265,nil,"BACKGROUND")
    f.driver=text(f,"",17,9,208,26,15,C.white,true)
    f.fare=text(f,"",219,9,136,26,15,C.gold,true,"RIGHT")
    f.star=pic(f,"StarFill",17,39,15,15,C.gold)
    f.rating=text(f,"",38,35,196,23,12,C.soft)
    f.elapsed=text(f,"",239,35,116,23,12,C.soft,false,"RIGHT")
    pic(f,"Field",13,64,346,65,nil,"BACKGROUND")
    f.next=text(f,"",28,71,316,24,14,C.mint,true)
    f.hint=text(f,"",28,94,316,24,12,C.soft)
    f.chat=button(f,14,140,162,36,"Whisper","Message",click)
    f.go=button(f,184,140,174,36,"Ride details",nil,click,"Primary",13)
    for _,btn in ipairs({f.chat,f.go}) do
        W.Tip(btn)
        btn:HookScript("OnMouseDown",stamp)
        btn:HookScript("OnHide",function(self) self.down=nil end)
    end
end

local function put(field,value)
    if field:GetText()~=value then field:SetText(value) end
end

function W.PaintCard(b,r,show,key,name)
    show=not not show
    if show~=b.full then
        b.full=show
        if show and not card then build(b) end
        b.toggle.icon:SetTexture(W.art..(show and "Minus" or "Plus"))
        b.toggle.tip=show and "Collapse trip details." or "Expand trip details. Shift-click the tracker to toggle."
        b:SetHeight(show and 265 or 76)
        b.compact:SetShown(not show)
        b.backdrop:SetShown(show)
        W.TrackerPosition()
        if card then
            card:SetShown(show)
            if not show then card.ride,card.key,card.line=nil,nil,nil end
        end
    end
    if not show then return end
    local f=card
    key=key or r.key
    local line=Z.RitualStatus(r)
    local heading,hint,color=nextStep(r,line,name)
    local score,stars=Z.ArrivalScore(r.d)
    local trade=r.landed and r.state=="arrived" and r.price>0 or false
    if r~=f.ride or f.state~=r.state or trade~=f.trade then W.FadeIn(f) end
    f.ride,f.state,f.key,f.trade,f.price,f.line=r,r.state,key,trade,r.price,draft(r)
    put(f.driver,r.d.name)
    put(f.fare,Z.Cost(r.price))
    put(f.rating,score)
    if stars~=f.stars or not f.painted then
        f.painted,f.stars=true,stars
        f.star:SetVertexColor(unpack(stars and (stars<3 and C.red or C.gold) or C.dim))
        f.star:SetTexture(W.art..(stars and "StarFill" or "Star"))
    end
    put(f.elapsed,"Elapsed  "..seconds(math.max(0,math.floor(GetTime()-r.at))))
    put(f.next,heading)
    if f.ink~=color then f.ink=color f.next:SetTextColor(unpack(color)) end
    put(f.hint,hint)
    put(f.chat.label,f.line and "Check in" or "Whisper")
    f.chat.tip=f.line and "Edit before sending.\n"..f.line or "Whisper "..r.d.name
    put(f.go.label,trade and "Open trade" or "Ride details")
    f.go.tip=trade and ("Open trade with "..name.." for "..Z.Cost(r.price)..". Enter gold and confirm in game.")
        or "Open the full ride for details and controls."
    W.Enable(f.go,not trade or not InCombatLockdown())
    W.Enable(f.chat,not InCombatLockdown())
end
