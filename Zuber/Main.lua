local _, Z = ...
local W = Z.ui
local eventFrame = CreateFrame("Frame")

function Z.Toggle()
    if W.StudioShown() then W.HideStudio()
    elseif W.ExpressShown and W.ExpressShown() then W.HideExpress()
    elseif Z.IsOpen() then W.window:Hide() else W.Show() end
end

local function slash(input)
    local arg = Z.Trim(input or "")
    local cmd = arg:lower()
    if cmd=="hide" or cmd=="show" or cmd=="minimal" then W.LauncherCommand(cmd)
    elseif cmd=="helper" or cmd:match("^helper%s") then Z.DirectoryCommand(Z.Trim(arg:sub(7)))
    elseif cmd~="status" and cmd~="watch off" and not W.CheckWindow() then return
    elseif cmd == "" then Z.Toggle()
    elseif cmd=="access" then W.Show("access")
    elseif cmd=="express" or cmd:match("^express%s") then W.OpenExpress(Z.Trim(arg:sub(8)))
    elseif cmd=="nearby" or cmd:match("^nearby%s") then
        local place=cmd=="nearby" and W.scanPlace or Z.ScanPlace(Z.Trim(arg:sub(7)))
        if place then W.OpenNearby(place,W.saved) else W.OpenStops() end
    elseif cmd == "drive" then W.Show("drive")
    elseif cmd=="studio" then W.OpenStudio()
    elseif cmd=="ledger" then W.OpenStudio("earnings")
    elseif cmd=="track" then W.TrackRide()
    elseif cmd=="routes" or cmd=="route" then W.OpenRoutes()
    elseif cmd=="stops" or cmd:match("^stops%s") then W.OpenStops(Z.Trim(arg:sub(6)))
    elseif cmd=="explore" or cmd:match("^explore%s") then W.OpenStops(Z.Trim(arg:sub(8)))
    elseif cmd=="limit" or cmd=="compare" then W.OpenCompare()
    elseif cmd=="picks" or cmd:match("^picks%s") then
        local dest=cmd=="picks" and W.scanPlace or Z.ScanPlace(Z.Trim(arg:sub(6)))
        if not dest then return W.OpenStops() end
        if not Z.ride and not Z.drive.active and W.spot~=dest then W.ShowOpening(dest,W.saved) end
        W.OpenChoices(dest)
    elseif cmd=="alerts" then W.OpenWatchList()
    elseif cmd=="alert" or cmd:match("^alert%s") then
        local place=cmd=="alert" and (W.scanPlace or Z.net.watch and Z.net.watch.place) or Z.ScanPlace(Z.Trim(arg:sub(6)))
        if place then W.OpenAlerts(place) else W.OpenWatchList() end
    elseif cmd == "scout" or cmd == "market" then W.OpenScout()
    elseif cmd=="demand" then W.OpenDemand()
    elseif cmd=="trends" or cmd:match("^trends%s") then
        local dest=cmd=="trends" and W.scanPlace or Z.ScanPlace(Z.Trim(arg:sub(7)))
        if dest then W.OpenTrend(dest,"market") else W.OpenScout() end
    elseif cmd=="network" then W.OpenDiscovery()
    elseif cmd == "clickers" or cmd == "clicker" then W.Show("clickers")
    elseif cmd == "list" or cmd=="back" then W.Show("find")
    elseif cmd == "ride" then W.Show((Z.ride or Z.summary) and "trip" or "find")
    elseif cmd == "log" then W.OpenLog()
    elseif cmd=="hq" or cmd=="earnings" then W.OpenHQ()
    elseif cmd=="passport" then W.ShowPassport()
    elseif cmd=="map" or cmd:match("^map%s") then W.MapCommand(cmd)
    elseif cmd:match("^aura%s") then Z.PreviewAura(Z.ScanPlace(Z.Trim(arg:sub(5))))
    elseif cmd=="setup" or cmd=="guide" then W.OpenGuide()
    elseif cmd == "settings" then W.Show("settings")
    elseif cmd=="whispers" then W.Show("whispers")
    elseif cmd=="say" then Z.CopyShoutout()
    elseif cmd=="shoutouts" or cmd:match("^shoutouts ") then
        local mode=cmd:match("^shoutouts +(%a+)$")
        if mode then Z.SetShoutoutMode(mode) end
        W.Show("shoutouts")
    elseif cmd=="text" then
        W.ToggleLargeText()
        Z.Notify(Z.db.largeText and "Large text on. Type /zub text to restore your size." or "Large text off.")
    elseif cmd == "pass" then W.ShowPass()
    elseif cmd == "aura" then Z.PreviewAura()
    elseif cmd=="match" or cmd:match("^match%s") then
        W.Show("find")
        W.Instant(cmd=="match" and W.search:GetText() or Z.Trim(arg:sub(6)))
    elseif cmd=="scan" or cmd:match("^scan%s") then
        W.Show("find")
        W.Scan(cmd=="scan" and W.search:GetText() or Z.Trim(arg:sub(5)))
    elseif cmd=="watch off" then
        Z.StopWatch()
        Z.Notify("All ride alerts cleared.")
    elseif cmd=="watch" or cmd:match("^watch%s") then
        local place=cmd=="watch" and W.scanPlace or Z.ScanPlace(Z.Trim(arg:sub(6)))
        local ok,why=Z.Watch(place)
        Z.Notify(ok and ("Watching "..place.." for a new opening for 10 minutes.") or why)
    elseif cmd == "reset" then
        Z.db.x, Z.db.y, Z.db.scale = nil, nil, 1
        Z.char.trackerX,Z.char.trackerY=nil,nil
        Z.char.expressX,Z.char.expressY=nil,nil
        Z.char.studioX,Z.char.studioY=nil,nil
        if W.ResetLaunchers then W.ResetLaunchers() end
        W.Position() W.Show()
    elseif cmd == "status" then
        local _,n,hidden = Z.List()
        local state,detail=Z.DiscoveryHealth()
        Z.Notify(Z.VERSION.."   /   "..state.."   /   "..detail)
        local source=Z.char.world==1 and "Auto / "..Z.realmSource or "manual"
        local faction=Z.myFaction=="H" and "Horde" or Z.myFaction=="A" and "Alliance" or "Unknown faction"
        Z.Notify(faction.." / "..Z.WorldLabel().." ("..source..", node "..(Z.ServerID() or "?").."). "
            ..Z.net.shared.." public refreshes, "..Z.net.focused.." destination checks.")
        Z.Notify(string.format("%d channels, %d listings, %d filtered, %d packets received, %d send errors.",
            Z.net.ready, n, hidden, Z.net.received, Z.net.failures))
        Z.Notify(Z.NativeReport())
        Z.Notify(Z.RouteReport())
        Z.Notify(Z.DiscoveryReport())
        local shout=Z.ShoutoutMode()
        Z.Notify("Shoutouts   /   "..W.SettingLabel("shoutouts").."   /   "
            ..(shout=="off" and "Type /zub shoutouts to enable" or Z.ShoutoutBlock()
                or (shout=="request" and "Ready with Send request" or "Click Say nearby, then press Enter in chat")))
        if Z.DirectoryEnabled() then Z.DirectoryCommand() end
        Z.Notify(string.format("This session received %d public listings and %d direct listings, including updates.",
            Z.net.publicAds,Z.net.directAds))
        Z.Notify(string.format("%d availability checks, %d unreachable drivers.",Z.net.checks,Z.net.unreachable))
        local report=Z.net.scan and Z.ScanReport(Z.net.scan) or Z.net.lastScan
        if report then Z.Notify(report) end
        if Z.net.alertCount>0 then
            Z.Notify("Ride alerts   /   "..#Z.alertSlots.." of 5 destinations, saved drivers "
                ..(Z.savedWatch and "on" or "off")..", "..Z.net.readyAlerts.." ready. Type /zuber alerts to review.")
        end
        local r=Z.ride
        if r then
            Z.Notify("Ride "..r.state.."   /   "..(r.joined and "group seen" or "no group yet")
                .."   /   "..(r.summonAt and "prompt seen" or "no prompt yet"))
        end
        if Z.net.missing then Z.Notify("Unavailable game events:"..Z.net.missing) end
        if Z.RideConflict() then Z.Notify(Z.conflictMessage) end
    else
        W.Show("find")
        local place,_,category=Z.PlaceInfo(arg)
        if category~="Other" then W.SelectSpot(place,W.saved,W.ready)
        else W.search:SetText(arg) end
    end
end

local nextExpiry, nextPaint = 0, 0
local function tick()
    local t = GetTime()
    Z.NetTick(t)
    if W.guideDue then W.TryGuide(t) end
    if t >= nextExpiry then Z.Expire(t) Z.MarketTick(t) nextExpiry = t+5 end
    if Z.ride then Z.RideTick() end
    Z.DriverTick()
    Z.ClickerTick(t)
    if Z.drive.active and #Z.drive.queue>0 then Z.RitualTick(t) end
    W.MapTick(t)
    W.UpdateBadges()
    if W.ExpressShown() then W.ExpressTick(t) end
    if W.StudioShown() then
        W.StudioTick(t)
        Z.dirty=false
        return
    end
    if Z.IsOpen() and (Z.dirty or t >= nextPaint) then
        W.Clock()
        nextPaint = t+(Z.net.scan and 1 or 2)
    elseif not Z.IsOpen() and (Z.dirty or W.tracker and W.tracker:IsShown()
        and (Z.ride or Z.ClickerPay.Helping() or Z.drive.active and #Z.drive.queue>0)) then
        W.UpdateTracker()
        Z.dirty = false
    end
end

local function login()
    Z.Init()
    Z.Connect()
    Z.ObserveSummon()
    if Z.RideConflict() then Z.Notify(Z.conflictMessage) end
    W.Launcher()
    W.MapInit()
    SLASH_ZUBER1 = "/zuber"
    SLASH_ZUBER2 = "/zub"
    SlashCmdList.ZUBER = slash
    C_Timer.NewTicker(1,tick)
end

local handlers = {
    PLAYER_LOGIN = login,
    CHAT_MSG_ADDON = Z.Receive,
    CHAT_MSG_CHANNEL_NOTICE = Z.ChannelNotice,
    CHANNEL_UI_UPDATE = Z.ChannelUpdate,
    PLAYER_MONEY = function() if Z.IsOpen() or W.ExpressShown() then Z.Changed() end end,
    CHAT_MSG_SYSTEM = function(msg)
        if type(Z.Public(msg))~="string" then return end
        Z.SystemNotice(msg)
        if Z.ride and Z.ride.joined and ERR_UNINVITE_YOU and Z.Public(msg)==ERR_UNINVITE_YOU then
            Z.RosterChanged(Z.ride,true)
        end
    end,
    PLAYER_LOGOUT = function()
        Z.SaveDirectory()
        Z.SaveRide()
        if Z.drive.active then Z.StopDrive() end
        Z.CloseClickerShift()
        Z.StopClickers()
    end,
    UI_SCALE_CHANGED = W.Position,
    DISPLAY_SIZE_CHANGED = W.Position,
}
Z.BindJourney(handlers)
local entered=handlers.PLAYER_ENTERING_WORLD
handlers.PLAYER_ENTERING_WORLD=function(...)
    Z.WorldEntry()
    entered(...)
    Z.RestoreRide()
    if Z.db and not Z.db.setupDone and not W.window then W.guideDue=GetTime()+2 end
end
handlers.PLAYER_REGEN_DISABLED=function()
    W.InterruptGuide()
    W.CloseShoutout()
end
for _,event in ipairs({"CONFIRM_SUMMON","TRADE_SHOW"}) do
    local handle=handlers[event]
    handlers[event]=function(...)
        W.InterruptGuide()
        handle(...)
    end
end
W.BindBadges(handlers)
Z.BindSuggestions(handlers)
for event in pairs(handlers) do
    -- Optional spell and trade events vary between client builds.
    local ok,registered=pcall(eventFrame.RegisterEvent,eventFrame,event)
    if not ok or registered==false then
        Z.net.missing = (Z.net.missing or "") .. " " .. event
    end
end
eventFrame:SetScript("OnEvent",function(_,event,...) handlers[event](...) end)
