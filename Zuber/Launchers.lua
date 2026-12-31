local _, Z = ...
local W = Z.ui
local C, text, pic, button = W.c, W.Text, W.Pic, W.Button
local unpack = unpack or table.unpack
local icon = W.art.."Mark"
local mini, floating, block, bar, broker, panel
local started, current, miniShown
local modes = {auto=true, minimap=true, minimal=true, hidden=true}

-- ZulUI may create its bar during PLAYER_LOGIN before Zuber initializes.
-- Read the previous minimap preference without seeding a first-run profile.
local function placement()
    local db = Z.db or ZuberDB
    if type(db)~="table" then return "auto" end
    return modes[db.launcher] and db.launcher or db.hideIcon and "hidden" or "auto"
end

local function open(self, key)
    if not started then return end
    if self and GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    if key=="RightButton" then return W.Show("settings") end
    if key and key~="LeftButton" then return end
    local express = not not Z.db.expressLaunch
    if IsShiftKeyDown and IsShiftKeyDown() then express = not express end
    if express and W.OpenExpress then return W.OpenExpress() end
    if W.ExpressShown and W.ExpressShown() then return W.Show() end
    Z.Toggle()
end

local function lines(tip)
    local express = Z.db and Z.db.expressLaunch
    tip:AddLine(express and "Left-click for Express" or "Left-click for the full window",unpack(C.white))
    tip:AddLine(express and "Shift-click for the full window" or "Shift-click for Express",unpack(C.soft))
    tip:AddLine("Right-click for settings",unpack(C.soft))
end

local function brokerTip(tip)
    tip:AddLine("Zuber",unpack(C.mint))
    lines(tip)
end

local function showTip(self)
    GameTooltip:SetOwner(self,(self:GetRight() or 0)>UIParent:GetWidth()/2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    brokerTip(GameTooltip)
    if self==floating or self:GetParent()==Minimap and self:GetScript("OnDragStart") then
        GameTooltip:AddLine("Drag to reposition",unpack(C.muted))
    end
    GameTooltip:Show()
end

local function hideTip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local function launcher(name, parent, size)
    local b = CreateFrame("Button",name,parent)
    b:Hide()
    b:SetSize(size,size)
    b:SetFrameStrata("MEDIUM")
    b.icon = pic(b,"Mark",0,0,size,size)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick",open)
    b:SetScript("OnEnter",showTip)
    b:SetScript("OnLeave",hideTip)
    return b
end

-- A minimap manager may reparent the button or place it in a row and
-- remove its drag handlers. Visibility requests must not undo that layout.
local function placeMini()
    if not mini or mini:GetParent()~=Minimap or not mini:GetScript("OnDragStart") then return end
    local angle = math.rad(Z.db.angle)
    local radius = Minimap:GetWidth()/2 + 5
    mini:ClearAllPoints()
    mini:SetPoint("CENTER",Minimap,"CENTER",radius*math.cos(angle),radius*math.sin(angle))
end

local function dragMini(self)
    local mx,my = Minimap:GetCenter()
    if not mx or self:GetParent()~=Minimap then return end
    local x,y = GetCursorPosition()
    local s = Minimap:GetEffectiveScale()
    Z.db.angle = math.deg(math.atan2(y/s-my,x/s-mx))
    placeMini()
end

local function stopMini(self)
    if self:GetScript("OnUpdate")==dragMini then self:SetScript("OnUpdate",nil) end
end

-- A minimap tray can call Show on every collected icon while rebuilding.
-- Suppress our inactive button immediately, then notify visibility trackers
-- after any post-Show hooks. Never force-show an icon the tray has hidden.
local hiding, queued
local function rehide()
    hiding=true
    mini:SetShown(false)
    hiding=nil
end
local function finishHide()
    if not miniShown then rehide() end
    queued=nil
end
local function guardMini()
    if miniShown or hiding then return end
    rehide()
    if not queued then
        queued=true
        C_Timer.After(0,finishHide)
    end
end

local function makeMini()
    mini = launcher("ZuberLauncher",Minimap,35)
    mini:SetFrameLevel(Minimap:GetFrameLevel()+8)
    mini:SetScript("OnDragStart",function(self)
        if self:GetParent()==Minimap and not self:GetScript("OnUpdate") then
            hideTip(self)
            self:SetScript("OnUpdate",dragMini)
        end
    end)
    mini:SetScript("OnDragStop",stopMini)
    mini:SetScript("OnHide",stopMini)
    mini:SetScript("OnShow",guardMini)
    placeMini()
end

-- Save a fraction of the display so the same spot survives UI scaling.
local function fraction(v, default)
    return type(v)=="number" and v>=0 and v<=1 and v or default
end

local function placeFloating()
    if not floating then return end
    local x = fraction(Z.db.floatX,.92)*UIParent:GetWidth()
    local y = fraction(Z.db.floatY,.34)*UIParent:GetHeight()
    floating:ClearAllPoints()
    floating:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x,y)
end

local function finishDrag(self)
    if not self.dragging then return end
    self.dragging = nil
    self:StopMovingOrSizing()
    local x,y = self:GetCenter()
    if x and y then
        Z.db.floatX = fraction(x/UIParent:GetWidth(),.92)
        Z.db.floatY = fraction(y/UIParent:GetHeight(),.34)
    end
    self:SetUserPlaced(false)
    placeFloating()
end

local function makeFloating()
    floating = launcher("ZuberFloatingButton",UIParent,32)
    floating:SetMovable(true)
    floating:SetClampedToScreen(true)
    floating:SetScript("OnDragStart",function(self)
        hideTip(self)
        self.dragging = true
        self:StartMoving()
    end)
    floating:SetScript("OnDragStop",finishDrag)
    floating:SetScript("OnHide",finishDrag)
    floating:HookScript("OnEnter",function(self) self:SetAlpha(1) end)
    floating:HookScript("OnLeave",function(self) self:SetAlpha(.87) end)
    floating:SetAlpha(.87)
    placeFloating()
end

function W.ResetLaunchers()
    Z.db.angle, Z.db.floatX, Z.db.floatY = 205,nil,nil
    placeMini()
    placeFloating()
end

local function barShown()
    return block and bar and block:IsShown() and bar.frame and bar.frame:IsShown()
end

local function autoPlacement()
    if barShown() then return "bar" end
    return Minimap and "minimap" or "minimal"
end

local function sync()
    if not started then return end
    local mode = placement()
    if mode=="auto" then mode = autoPlacement() end
    if mode=="minimap" and not Minimap then mode = "minimal" end
    if mode==current then return end
    current = mode
    if miniShown~=(mode=="minimap") then
        miniShown = mode=="minimap"
        if miniShown and not mini then makeMini() end
        if mini then mini:SetShown(miniShown) end
    end
    if mode=="minimal" and not floating then makeFloating() end
    if floating then floating:SetShown(mode=="minimal") end
end

-- Native unprotected block. An empty block has no slot, mouse target or
-- separator. Use the host's update path so its own hide/order choices win.
local function registerBar()
    if bar then return end
    local host = type(ZulUI)=="table" and ZulUI.InfoBar
    if type(host)~="table" or host.frame or type(host.RegisterBlock)~="function"
        or type(host.UpdateBlock)~="function" or type(host.defs)~="table" or host.defs.zuber then return end
    bar = host
    local ok = pcall(host.RegisterBlock,host,"zuber",{
        side="left", order=85, label="Zuber", icon=icon, round=true, keepIconColor=true,
        setup=function(b)
            block=b
            b:HookScript("OnShow",sync)
            b:HookScript("OnHide",sync)
            sync()
        end,
        update=function(b)
            b.empty = placement()~="auto"
            local db = Z.db or ZuberDB
            return type(db)=="table" and db.launchLabel and "Zuber" or ""
        end,
        tooltip=function(b)
            local tt=ZulUI.TT
            if not tt or not tt.Begin or not tt.Show then return showTip(b) end
            local tip=tt.Begin(b,"Zuber",icon)
            lines(tip or GameTooltip)
            tt.Show()
        end,
        click=open,
    })
    if not ok then bar,block=nil,nil end
end

-- Publish just one source. Broker displays own their pinned placements.
local function getBroker()
    if type(LibStub)=="table" and LibStub.GetLibrary then
        return LibStub:GetLibrary("LibDataBroker-1.1",true)
    end
    return LibStub("LibDataBroker-1.1",true)
end

local function registerBroker()
    if broker or not LibStub then return end
    local ok,lib = pcall(getBroker)
    if not ok or type(lib)~="table" or type(lib.NewDataObject)~="function" then return end
    local created,obj = pcall(lib.NewDataObject,lib,"Zuber",{
        type="launcher", icon=icon, label="Zuber", text="Zuber",
        OnClick=open, OnTooltipShow=brokerTip,
    })
    if created then broker=obj end
end

-- Register before ZulUI builds its one-time block list on PLAYER_LOGIN.
-- Late broker loads can still discover us. No ongoing polling is needed.
registerBar()
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:SetScript("OnEvent",function(_,event,addon)
    if event=="ADDON_LOADED" then
        if addon=="ZulUI" then registerBar() end
        if started and not broker then registerBroker() end
        if bar and broker then events:UnregisterEvent("ADDON_LOADED") end
    elseif floating and not floating.dragging then
        placeFloating()
    end
end)

function W.Launcher()
    if started then return end
    registerBroker()
    if bar and broker then events:UnregisterEvent("ADDON_LOADED") end
    -- Minimap trays scan their children on login, including hidden ones.
    -- Keep the original frame name to preserve saved ungrouping choices.
    if Minimap then makeMini() end
    started = true
    sync()
end

local function refresh()
    if block then pcall(bar.UpdateBlock,bar,block) end
    sync()
    if Z.IsOpen() then W.Draw() end
end

local function choose(mode)
    local db = Z.db
    local previous = placement()
    if mode=="hidden" and previous~="hidden" then db.restoreLauncher=previous end
    db.launcher, db.hideIcon = mode, mode=="hidden"
    refresh()
end

function W.MinimapActive()
    return miniShown
end

function W.ToggleMinimap()
    choose(miniShown and "hidden" or "minimap")
end

function W.LauncherCommand(cmd)
    if cmd=="hide" then
        choose("hidden")
        Z.Notify("Buttons hidden. Use /zuber show to restore them or /zuber to open.")
    elseif cmd=="show" then
        if placement()=="hidden" then
            local last = Z.db.restoreLauncher
            choose(modes[last] and last~="hidden" and last or "auto")
        end
        Z.Notify("Launcher restored. Choose its placement with /zuber access.")
    elseif cmd=="minimal" then
        choose("minimal")
        Z.Notify("Drag the floating Z anywhere. Use /zuber access for more options.")
    end
end

local placements = {
    {"auto", "Auto", "Signal", "", "Use the ZulUI info bar when visible. Otherwise use the minimap or a floating Z."},
    {"minimap", "Minimap", "Pin", "By the map", "Use your minimap or its button tray. Drag the button around the default minimap."},
    {"minimal", "Floating Z", "Mark", "Drag anywhere", "Show one small, movable Z. Drag it to a free spot on your screen."},
    {"hidden", "Hidden", "X", "Use /zuber", "Hide Zuber's buttons. Your own pinned broker entries stay in their display."},
}

local function modeButton(parent,i,spec)
    local b = button(parent,44+(i-1)*180,317,172,87,spec[2],nil,function() choose(spec[1]) end,"Spot",13)
    b.label:ClearAllPoints()
    W.At(b.label,b,0,34,172,23)
    b.glyph = pic(b,spec[3],75,9,22,22)
    b.tick = pic(b,"TickCircle",145,10,16,16,C.mint)
    b.detail = text(b,spec[4],0,56,172,20,12,C.muted,false,"CENTER")
    W.Tip(b,spec[5])
    return b
end

function W.BuildAccess(root)
    local p = W.Group(root,0,0,800,566)
    panel,W.access = p,p
    p:Hide()
    text(p,"Launchers",27,77,215,43,28,C.white,true)
    p.back=button(p,235,82,135,35,"Settings","Prev",function() W.Show("settings") end)
    text(p,"Choose where the button appears and what it opens.",28,119,514,32,14,C.soft)

    pic(p,"Sheet",24,164,752,83,nil,"BACKGROUND")
    pic(p,"Mark",43,181,49,49)
    text(p,"Left-click opens",106,178,244,29,17,C.white,true)
    p.alternate=text(p,"",106,206,292,23,13,C.muted)
    local function prefer(express)
        return function() Z.db.expressLaunch=express W.Draw() end
    end
    p.full=button(p,407,185,171,41,"Full window","Users",prefer(false))
    p.express=button(p,586,185,170,41,"Express","Arrow",prefer(true))
    W.Tip(p.full,"Browse rides, drive, help a crew and manage trips in one window.")
    W.Tip(p.express,"Use the compact ride finder. Shift-click still opens the full window.")

    pic(p,"Sheet",24,259,752,163,nil,"BACKGROUND")
    text(p,"Button placement",45,271,260,32,17,C.white,true)
    p.reset=button(p,581,270,175,34,"Reset position","Refresh",function()
        W.ResetLaunchers()
        W.Alert("Zuber button positions reset.")
    end)
    W.Tip(p.reset,"Return the floating Z and the default minimap button to their starting positions.")
    p.modes={}
    for i,spec in ipairs(placements) do p.modes[spec[1]]=modeButton(p,i,spec) end

    pic(p,"Sheet",24,434,752,124,nil,"BACKGROUND")
    p.hostTitle=text(p,"",45,447,490,24,15,C.white,true)
    p.hostDetail=text(p,"",45,471,691,22,13,C.soft)
    p.label=button(p,586,451,170,35,"Icon only",nil,function()
        Z.db.launchLabel=not Z.db.launchLabel
        refresh()
    end)
    W.Tip(p.label,"Toggle the name beside the Z on the ZulUI info bar.")
    p.brokerTitle=text(p,"",45,500,590,24,15,C.white,true)
    p.brokerDetail=text(p,"",45,524,708,22,13,C.soft)
end

function W.DrawAccess()
    local p,mode,express=panel,placement(),Z.db.expressLaunch
    if mode=="minimap" and not Minimap then mode="minimal" end
    W.Enable(p.modes.minimap,Minimap)
    p.modes.minimap.detail:SetText(Minimap and "By the map" or "Unavailable")
    W.Paint(p.full,not express)
    W.Paint(p.express,express)
    p.alternate:SetText(express and "Shift-click for the full window." or "Shift-click for Express.")
    local automatic=autoPlacement()
    p.modes.auto.detail:SetText(automatic=="bar" and "ZulUI info bar" or automatic=="minimap" and "Minimap" or "Floating Z")
    for _,spec in ipairs(placements) do
        local b=p.modes[spec[1]]
        local active=mode==spec[1]
        b.style=active and "SpotActive" or "Spot"
        W.Paint(b,false,active and C.mint or C.white)
        b.tick:SetShown(active)
        if spec[1]~="minimal" then b.glyph:SetVertexColor(unpack(active and C.mint or C.soft)) end
        b.detail:SetTextColor(unpack(active and C.soft or C.muted))
    end
    p.label:SetShown(block~=nil)
    if block then
        local used=current=="bar"
        p.hostTitle:SetText(used and "ZulUI info bar   /   Active" or "ZulUI info bar")
        p.hostDetail:SetText(not barShown() and "Enable the bar and Zuber under ZulUI > Info bar > Blocks."
            or used and "Move Zuber in ZulUI under Info bar > Blocks."
            or "Select Auto to use the bottom bar.")
        p.label.label:SetText(Z.db.launchLabel and "Icon + name" or "Icon only")
        W.Paint(p.label,Z.db.launchLabel)
    else
        p.hostTitle:SetText("Chat shortcuts")
        p.hostDetail:SetText("Type /zuber minimal for a floating Z or /zuber hide to hide your button.")
    end
    if broker then
        p.brokerTitle:SetText(EllesmereUI and "EllesmereUI DataBars" or "Broker displays")
        p.brokerDetail:SetText(EllesmereUI and "Choose Broker Plugin > Zuber in DataBars. Unpin it there to hide it."
            or "Select Zuber in your broker display. Unpin it there to hide it.")
    else
        p.brokerTitle:SetText("Quick access")
        p.brokerDetail:SetText("Use /zuber show to restore your button or /zuber access for this page.")
    end
    return "Right-click a button for settings. You can always open Zuber with /zuber."
end
