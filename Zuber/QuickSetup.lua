local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local frame
local width,height=668,482

-- The first-run panel stands on its own. It never opens the browser, sends
-- a driver query or creates the heavier trip and queue controls on login.
local function pages()
    return {
        {
            title="Find your first ride", sub="Open Zuber with /zuber or the Z button.",
            art="StampBlight", heading="Try UC for Undercity",
            body="Choose Explore to browse stops. Hover to compare fares or star a favorite. Select Instant Match to review, then Send request to book.",
            a={"world","Signal","Your realm","Auto checks this character's realm and server."},
            b={"choice","Sort","Instant Match","Compare eligible offers by price first."},
        },
        {
            title="Explore the map", sub="Press M to see fresh summons with map coordinates.",
            art="StampGrove", heading="One pin, several summoners",
            body="The number on a pin counts nearby drivers. Click to compare offers without booking. Hold Shift to hide the pins.",
            a={"pins","Pin","Summon pins","Works on the default map and in OpenMap."},
            b={"plates","Star","Driver nameplates","Show available ratings above friendly drivers."},
        },
        {
            title="From portal to payment", sub="Check the summoner's name before accepting.",
            art="StampFire", heading="Pay after you arrive",
            body="Accept the invite and summon. Trade the agreed fare in game. Tips are optional. Click a star to rate your driver. First visits earn passport stamps.",
            a={"whispers","Message","Ride whispers","Ask when booking and say thanks after rating."},
            b={"effect","TickCircle","Summon aura","Choose full motion, reduced motion or off."},
        },
    }
end

local function drawChoices()
    local p=frame.pages[frame.index]
    for i,row in ipairs(frame.rows) do
        local opt=i==1 and p.a or p.b
        local id=opt[1]
        local hint,color=opt[4],C.muted
        if id=="world" then
            if Z.char.world==1 and Z.autoWorld=="" then
                hint,color="Realm unknown. Choose yours with the arrows.",C.gold
            elseif Z.char.world~=1 then
                hint="Manual override. Click the name for Auto."
            end
        elseif id=="choice" and not Z.db.lowestMatch then
            hint="Balance fares, queues and previous rides."
        elseif id=="pins" and OpenMapAPI then
            hint="Also available in OpenMap's Show menu."
        end
        local active=(id=="pins" and Z.db.mapPins) or (id=="whispers" and not Z.db.whispersOff)
            or (id=="plates" and not Z.db.hideRatings) or (id=="effect" and not Z.db.auraOff)
            or (id=="choice" and Z.db.lowestMatch) or (id=="world" and Z.char.world==1)
        row.id=id
        row.icon:SetTexture(W.art..opt[2])
        row.name:SetText(opt[3])
        row.info:SetText(hint)
        row.info:SetTextColor(unpack(color))
        row.pick:SetShown(id~="world")
        row.realm:SetShown(id=="world")
        local b=id=="world" and row.realm.value or row.pick
        local label=W.SettingLabel(id)
        if id=="world" and Z.char.world==1 then label=label:gsub("Hardcore","HC") end
        b.label:SetText(label)
        W.Paint(b,active)
    end
end

local function turn(index)
    local page=frame.pages[index]
    if not page then return end
    frame.index=index
    frame.count:SetText("Quick setup    /    "..index.." of 3")
    frame.title:SetText(page.title)
    local conflict=index==1 and Z.RideConflict()
    frame.sub:SetText(conflict and "Disable other summon managers and reload to book rides." or page.sub)
    frame.sub:SetTextColor(unpack(conflict and C.gold or C.soft))
    W.Landscape(frame.art,page.art)
    frame.heading:SetText(page.heading)
    frame.body:SetText(page.body)
    frame.back:SetShown(index>1)
    frame.next.label:SetText(index==3 and (frame.returnTo and "Done" or "Find a ride") or "Continue")
    frame.hint:SetText(index==1 and "Replay with /zuber setup" or index==2 and "Changes save as you go" or "Try Drive, Clickers or Party")
    W.Fill(frame.progress,index/3,C.mint)
    drawChoices()
    W.FadeIn(frame.content)
end

local function done(finish)
    local view=frame.returnTo
    frame:Hide()
    if view then W.Show(view)
    elseif finish then W.Show() end
end

local function choose(row,direction)
    if not frame:IsVisible() then return end
    local ok,why=W.ChangeSetting(row.id,direction)
    if ok then drawChoices() else Z.Notify(why) end
end

local function setting(parent,y,first)
    local row=W.Group(parent,36,y,596,62)
    row.icon=pic(row,"Signal",8,20,22,22,C.mint)
    row.name=text(row,"",45,7,334,24,15,C.white,true)
    row.info=text(row,"",45,32,339,21,13,C.muted)
    row.pick=button(row,393,12,197,38,"",nil,function() choose(row) end)
    row.realm=W.Group(row,393,12,197,38)
    if first then
        row.realm.prev=button(row.realm,0,2,32,34,"","Prev",function() choose(row,-1) end,"Icon")
        row.realm.next=button(row.realm,165,2,32,34,"","Next",function() choose(row,1) end,"Icon")
        row.realm.value=button(row.realm,35,0,127,38,"",nil,function() choose(row,0) end)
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
    p.pages=pages()
    pic(p,"Night",0,0,width,height,nil,"BACKGROUND")
    pic(p,"Mark",24,15,38,38)
    text(p,"Zuber",69,14,85,39,22,C.white,true)
    p.count=text(p,"",164,17,202,35,13,C.mint,true)
    p.skip=button(p,527,16,116,34,"Skip setup",nil,function() done(false) end)
    p.content=W.Group(p,0,0,width,409)
    local body=p.content
    p.title=text(body,"",27,66,531,40,27,C.white,true)
    p.sub=text(body,"",28,105,515,25,14,C.soft)
    p.progress=W.Meter(body,28,141,611,5)
    pic(body,"SpotActive",22,160,624,107,nil,"BACKGROUND")
    p.art=pic(body,"StampTown",36,171,128,85)
    p.heading=text(body,"",183,169,442,27,16,C.white,true)
    p.body=text(body,"",183,196,440,61,13,C.soft)
    p.body:SetWordWrap(true)
    pic(body,"Sheet",22,278,624,132,nil,"BACKGROUND")
    p.rows={setting(body,282,true),setting(body,344,false)}
    p.back=button(p,25,425,93,38,"Back","Prev",function() turn(p.index-1) end)
    p.hint=text(p,"",130,425,335,38,13,C.muted,false,"CENTER")
    p.next=button(p,481,423,162,42,"Continue",nil,function()
        if p.index==3 then done(true) else turn(p.index+1) end
    end,"Primary",14)
end

function W.SizeGuide()
    if not frame then return end
    frame:SetScale(math.min(Z.db.scale,(UIParent:GetWidth()-16)/width,(UIParent:GetHeight()-16)/height))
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
    turn(automatic and W.guideStep or 1)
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
    if Z.db.setupDone or Z.IsOpen() or Z.ride or Z.summary or Z.drive.active then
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
