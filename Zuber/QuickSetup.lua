local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local frame
local width,height=710,552

local function warlock()
    return Z.Public(select(2,UnitClass("player")))=="WARLOCK"
end

-- The first-run panel stands on its own. It never opens the browser, sends
-- a driver query or creates the heavier trip and queue controls on login.
-- Examples are local. Only the controls in the preference rows save changes.
local function pages(driver)
    local world={"world","Signal","Your realm","Auto checks this character's realm and server."}
    local plates={"plates","Star","Driver nameplates","See ratings above friendly drivers."}
    local ride={
        {
            title="What would you like to do?", sub="Try a sample ride. You can switch roles at any step.",
            art="StampBlight", heading="Undercity", value="95s",
            body="Type UC or use Explore to find a stop. Choose a ride to review the driver and fare before sending a request.",
            world,{"choice","Sort","Instant Match","Choose the lowest eligible fare first."},
        },
        {
            title="Compare your options", sub="Open the world map with M. Hold Shift to hide summon pins.",
            art="StampGrove", heading="One pin, several drivers", value="3 nearby",
            body="Click a pin to compare offers. If everyone is busy, set a private ride alert for the next opening.",
            {"pins","Pin","Summon pins","Works on the default map and in OpenMap."},plates,
        },
        {
            title="From portal to payment", sub="Choose 'Send request'. Check the driver before accepting.",
            art="StampBlight", heading="Trade after you land", value="95s",
            body="Check the name in the trade window and enter the agreed fare. Tips are optional. Pick a star to rate the ride.",
            {"whispers","Message","Ride whispers","Ask when booking and say thanks after rating."},
            {"effect","TickCircle","Summon aura","Choose full motion, reduced motion or off."},
            {"shoutouts","Signal","Zuber Shoutouts","Manual opens /say. Press Enter to send."},
        },
    }
    local help={
        {
            title="What would you like to do?", sub="Preview a crew. You can switch roles at any step.",
            art="StampMoon", heading="Help a Warlock", value="1 spot",
            body="In Clickers, use 'Offer help' to contact one nearby crew or 'I can click' to share your zone with Warlocks.",
            world,plates,
        },
        {
            title="Check the agreement", sub="Some crews share paid fares. Others need volunteers.",
            art="StampMoon", heading="10% of a 95s fare", value="9s 50c",
            body="Each helper earns 9s 50c per paid ride in this example. The Warlock keeps any tips.",
            {false,"Message","Offer help","Contact one Warlock privately.","Private offer"},
            {false,"Clock","Check the invitation","Confirm your share and the shift length.","10% for 30 min"},
        },
        {
            title="Join the ritual", sub="Accept the matching party invite. Stand near the Warlock.",
            art="StampMoon", heading="Click the portal", value="2 helpers",
            body="Click when the ritual starts. Stay still until the cast finishes, then watch for the next portal.",
            {false,"Users","Follow your shift","Check paid fares reported by your Warlock.","My shift"},
            {false,"Coin","Collect your share","Settle with your Warlock by trade in game.","Manual trade"},
        },
    }
    local drive=driver and {
        {
            title="What would you like to do?", sub="Preview a shift. Setup keeps your plans private.",
            art="StampFire", heading="Plan your summon spot", value="95s",
            body="Travel to your stop. Open Drive, check local fares and set your price. You can review everything before going live.",
            world,{"invite","Users","Invite riders","Invite eligible riders automatically when live."},
        },
        {
            title="Prepare your ritual crew", sub="Gather two nearby helpers and check your Soul Shards.",
            art="StampFire", heading="Recruit before going live", value="1 of 2",
            body="Choose 'Find 1 helper', then 'Ask for clickers' to recruit. You can offer a share of paid fares and keep your tips.",
            {"crew","Users","Crew check","Wait for both helpers before taking riders."},
            {false,"Coin","Example split","At 10% of 95s, pay each helper by trade.","9s 50c each"},
        },
        {
            title="Take your first request", sub="Check your fare, crew and invite settings in Drive.",
            art="StampFire", heading="Ready for riders", value="2 of 2",
            body="Choose 'Go live' when ready. Once a rider joins, target them and cast Ritual of Summoning in game.",
            {false,"Users","Lost a helper?","Recruit a replacement before taking riders.","Crew pause"},
            {false,"Coin","Collect the fare","Trade after arrival, then rate your rider.","95s + optional tip"},
        },
    }
    return {ride=ride,drive=drive,help=help}
end

local function drawChoices()
    local p=frame.pages[frame.role][frame.index]
    -- Only the last rider page needs three choices. Keep the guide the same
    -- size throughout and reuse its controls when changing roles or replaying.
    local compact=p[3]~=nil
    if frame.compact~=compact then
        frame.compact=compact
        frame.rows[3]:SetShown(compact)
        for i,row in ipairs(frame.rows) do
            local y=compact and 338+(i-1)*44 or 350+(i-1)*64
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT",frame.content,"TOPLEFT",36,-y)
        end
    end
    for i,opt in ipairs(p) do
        local row=frame.rows[i]
        local id=opt[1]
        local hint,color=opt[4],C.muted
        local label,tint=id and W.SettingLabel(id)
        local active=(id=="pins" and Z.db.mapPins) or (id=="whispers" and not Z.db.whispersOff)
            or (id=="plates" and not Z.db.hideRatings) or (id=="effect" and not Z.db.auraOff)
            or (id=="choice" and Z.db.lowestMatch) or (id=="shoutouts" and Z.ShoutoutMode()~="off")
        if id=="world" then
            active=Z.char.world==1
            if active then label=label:gsub("Hardcore","HC") end
            if Z.char.world==1 and Z.autoWorld=="" then
                hint,color="Realm unknown. Choose yours with the arrows.",C.gold
            elseif Z.char.world~=1 then
                hint="Manual override. Click the name for Auto."
            end
        elseif id=="invite" then
            active=Z.char.autoInvite
            label=active and "Auto-invite on" or "Manual invites"
            if not active then hint="Review each request before inviting." end
        elseif id=="crew" then
            local early=Z.char.requireCrew==false
            label=early and "List early   /   On" or "List early   /   Off"
            if early then hint,tint="Allow invites before both helpers join.",C.gold end
        elseif id=="shoutouts" and Z.ShoutoutMode()=="request" then
            hint="Send request also posts the preview in /say."
        elseif id=="choice" and not Z.db.lowestMatch then
            hint="Balance fares, queues and previous rides."
        elseif id=="pins" and OpenMapAPI then
            hint="Also available in OpenMap's Show menu."
        end
        local locked=Z.drive.active and (id=="world" or id=="invite" or id=="crew")
        if locked then hint="End your shift before changing this." end
        row.id=id
        row.icon:SetTexture(W.art..opt[2])
        row.name:SetText(opt[3])
        row.info:SetText(hint)
        row.info:SetTextColor(unpack(color))
        row.fact:SetShown(not id)
        row.fact:SetText(opt[5] or "")
        row.pick:SetShown(id and id~="world")
        row.realm:SetShown(id=="world")
        if id then
            local b=id=="world" and row.realm.value or row.pick
            b.label:SetText(label)
            W.Paint(b,active,tint)
            W.Enable(b,not locked)
            if id=="world" then
                W.Enable(row.realm.prev,not locked)
                W.Enable(row.realm.next,not locked)
            end
        end
    end
end

local function destination()
    if frame.returnTo then return frame.returnTo,"Done" end
    if Z.drive.active then return "drive","Back to Drive" end
    if Z.ride or Z.summary then return "trip","Back to trip" end
    if Z.Recruiting() then return "recruit","Back to crew" end
    if Z.HelpingCrew() then return "help","Back to crew" end
    if frame.role=="drive" and warlock() then return "drive","Open Drive" end
    if frame.role=="help" then return "help","Open Clickers" end
    return "find","Find a ride"
end

local function turn(index,role)
    role=role or frame.role
    local page=frame.pages[role] and frame.pages[role][index]
    if not page then return end
    frame.index,frame.role=index,role
    for name,b in pairs(frame.tabs) do W.Paint(b,name==role) end
    frame.count:SetText("Quick setup    /    "..index.." of 3")
    frame.title:SetText(page.title)
    local conflict=index==1 and role~="help" and Z.RideConflict()
    frame.sub:SetText(conflict and "Disable other summon managers and reload first." or page.sub)
    frame.sub:SetTextColor(unpack(conflict and C.gold or C.soft))
    W.Landscape(frame.art,page.art)
    frame.heading:SetText(page.heading)
    frame.value:SetText(page.value)
    frame.body:SetText(page.body)
    frame.back:SetShown(index>1)
    frame.next.label:SetText(index==3 and select(2,destination()) or "Continue")
    frame.hint:SetText(index==1 and "Changes save as you go" or index==2 and "Replay with /zuber setup" or "Open Zuber with /zuber")
    W.Fill(frame.progress,index/3,C.mint)
    drawChoices()
    W.FadeIn(frame.content)
end

local function done(finish)
    if not frame:IsVisible() then return end
    local view=finish and destination() or frame.returnTo
    frame:Hide()
    if view=="help" then W.OpenClickerShift("V")
    elseif view=="recruit" then W.OpenDriverCrew(false,true)
    elseif view then W.Show(view) end
end

local function choose(row,direction)
    if not row:IsVisible() or not row.id then return end
    if row.id=="invite" or row.id=="crew" then
        if not warlock() or Z.drive.active then return end
        if row.id=="invite" then Z.char.autoInvite=not Z.char.autoInvite
        else Z.char.requireCrew=Z.char.requireCrew==false end
        return drawChoices()
    end
    local ok,why=W.ChangeSetting(row.id,direction)
    if ok then drawChoices() else Z.Notify(why) end
end

local function setting(parent,first)
    local row=W.Group(parent,36,0,638,44)
    row.icon=pic(row,"Signal",8,11,22,22,C.mint)
    row.name=text(row,"",45,0,355,21,15,C.white,true)
    row.info=text(row,"",45,21,355,20,13,C.muted)
    row.fact=text(row,"",408,3,218,38,14,C.lilac,true,"RIGHT")
    row.pick=button(row,411,3,221,38,"",nil,function() choose(row) end,nil,13)
    row.realm=W.Group(row,411,3,221,38)
    if first then
        row.realm.prev=button(row.realm,0,2,32,34,"","Prev",function() choose(row,-1) end,"Icon")
        row.realm.next=button(row.realm,189,2,32,34,"","Next",function() choose(row,1) end,"Icon")
        row.realm.value=button(row.realm,35,0,151,38,"",nil,function() choose(row,0) end,nil,13)
        W.Tip(row.realm.value,"Use automatic realm detection. The arrows select a specific realm for this character.")
    end
    return row
end

local function build()
    local p=CreateFrame("Frame","ZuberSetupWindow",UIParent)
    frame,W.guide=p,p
    p:Hide()
    p:SetSize(width,height)
    p:SetPoint("CENTER",UIParent,"CENTER")
    p:SetFrameStrata("DIALOG")
    p:SetClampedToScreen(true)
    p:EnableMouse(true)
    p:SetMovable(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart",function(self) self:StartMoving() end)
    p:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
    p:SetScript("OnHide",function(self) self.returnTo,self.automatic=nil,nil end)
    table.insert(UISpecialFrames,"ZuberSetupWindow")
    local driver=warlock()
    p.pages=pages(driver)
    pic(p,"Night",0,0,width,height,nil,"BACKGROUND")
    pic(p,"Mark",24,15,38,38)
    text(p,"Zuber",69,14,85,39,22,C.white,true)
    p.count=text(p,"",164,17,175,35,13,C.mint,true)
    p.large=button(p,502,16,52,34,"Aa",nil,W.ToggleLargeText,nil,15)
    W.Tip(p.large,"Toggle larger text across Zuber. The window still fits your screen.")
    p.skip=button(p,566,16,117,34,"Skip setup",nil,function() done(false) end,nil,13)
    p.tabs={}
    local span=driver and 212 or 323
    local function tab(i,role,label,icon)
        local b=button(p,27+i*(span+10),148,span,43,label,icon,function()
            if role~=p.role and p:IsVisible() then turn(1,role) end
        end,nil,14)
        b.icon:ClearAllPoints()
        W.At(b.icon,b,math.floor((span-b.label:GetStringWidth()-30)/2),13,17,17)
        p.tabs[role]=b
    end
    tab(0,"ride","Find a ride","Pin")
    if driver then tab(1,"drive","Drive","Wheel") end
    tab(driver and 2 or 1,"help","Help a crew","Users")
    p.progress=W.Meter(p,350,32,133,5)
    local body=W.Group(p,0,0,width,474)
    p.content=body
    p.title=text(body,"",27,62,508,40,27,C.white,true)
    p.sub=text(body,"",28,103,508,25,14,C.soft)
    p.title:SetShadowColor(.03,.06,.13,.9)
    p.title:SetShadowOffset(1,-1)
    pic(body,"SpotActive",22,211,666,115,nil,"BACKGROUND")
    p.art=pic(body,"StampTown",39,221,128,96)
    p.heading=text(body,"",188,224,348,27,17,C.white,true)
    p.value=text(body,"",540,224,124,27,16,C.gold,true,"RIGHT")
    p.body=text(body,"",188,253,476,61,14,C.soft)
    p.body:SetWordWrap(true)
    pic(body,"Sheet",22,336,666,136,nil,"BACKGROUND")
    p.rows={setting(body,true),setting(body),setting(body)}
    W.Tip(p.rows[3].pick,"Enable a manual button to share with nearby players in /say, or turn it off. Use /zub shoutouts to post with your request.")
    p.back=button(p,27,490,106,39,"Back","Prev",function() turn(p.index-1) end,nil,13)
    p.hint=text(p,"",143,490,340,39,13,C.muted,false,"CENTER")
    p.next=button(p,499,488,184,43,"Continue",nil,function()
        if p.index==3 then done(true) else turn(p.index+1) end
    end,"Primary",14)
end

function W.SizeGuide()
    if not frame then return end
    frame:SetScale(math.min(W.ComfortScale(),(UIParent:GetWidth()-16)/width,(UIParent:GetHeight()-16)/height))
    W.Paint(frame.large,Z.db.largeText)
end

local function visible(panel)
    if not panel or not panel.IsShown then return false end
    if panel.IsForbidden and panel:IsForbidden() then return true end
    return Z.Public(panel:IsShown())
end

local function busy()
    if InCombatLockdown() or Z.trade or visible(TradeFrame)
        or (Z.ride and Z.ride.summonAt and not Z.ride.landed) then return true end
    local left=Z.PromptTimeLeft()
    return type(left)=="number" and left>0
end

function W.OpenGuide(settings,automatic)
    if busy() then
        return Z.Notify("Open /zuber setup after combat, trade or the summon prompt.")
    end
    if not frame then build() end
    W.HideStudio()
    W.HideExpress()
    W.guideDue=nil
    Z.db.setupDone=true
    frame.automatic=automatic
    frame.returnTo=settings and "settings" or nil
    if Z.IsOpen() then W.window:Hide() end
    W.SizeGuide()
    frame:Show()
    local resume=automatic and W.guideStep
    turn(resume or 1,resume and frame.role or "ride")
    W.guideStep=nil
end

function W.InterruptGuide()
    if not frame or not frame:IsShown() then return end
    if frame.automatic then
        Z.db.setupDone=false
        W.guideDue,W.guideStep=GetTime()+3,frame.index
    end
    frame:Hide()
end

-- Reuse the existing tick until the first safe moment. A player going
-- straight into a trip or opening another view gets no surprise overlay.
function W.TryGuide(t)
    if t<W.guideDue then return end
    if Z.db.setupDone or Z.IsOpen() or Z.ride or Z.summary or Z.drive.active or Z.HelpingCrew() or Z.Recruiting() then
        W.guideDue=nil
        return
    end
    if busy() or visible(WorldMapFrame) or (IsInInstance and Z.Public(IsInInstance()))
        or (UnitIsDeadOrGhost and Z.Public(UnitIsDeadOrGhost("player"))) then
        W.guideDue=t+3
        return
    end
    W.OpenGuide(false,true)
end

function W.RefreshGuide()
    if frame and frame:IsShown() then drawChoices() end
end
