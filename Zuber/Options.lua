local _, Z = ...
local W = Z.ui
local C, text, button = W.c, W.Text, W.Button
local opts, mini

local function placeMini()
    if not mini then return end
    local a = math.rad(Z.db.angle)
    local radius = Minimap:GetWidth()/2 + 5
    mini:ClearAllPoints()
    mini:SetPoint("CENTER",Minimap,"CENTER",radius*math.cos(a),radius*math.sin(a))
    mini:SetShown(not Z.db.hideIcon)
end

function W.Launcher()
    if not Minimap then return end
    mini = CreateFrame("Button","ZuberLauncher",Minimap)
    mini:SetSize(35,35)
    mini:SetFrameStrata("MEDIUM")
    mini:SetFrameLevel(Minimap:GetFrameLevel()+8)
    W.Pic(mini,"Mark",0,0,35,35)
    mini:RegisterForClicks("LeftButtonUp","RightButtonUp")
    mini:RegisterForDrag("LeftButton")
    mini:SetScript("OnClick",function(_,b)
        if b=="RightButton" then W.Show("settings") else Z.Toggle() end
    end)
    mini:SetScript("OnDragStart",function(self)
        self:SetScript("OnUpdate",function()
            local x,y = GetCursorPosition()
            local mx,my = Minimap:GetCenter()
            local s = Minimap:GetEffectiveScale()
            if mx then
                Z.db.angle = math.deg(math.atan2(y/s-my,x/s-mx))
                placeMini()
            end
        end)
    end)
    mini:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
    W.Tip(mini,"Zuber\nLeft-click to open. Right-click for settings.\nDrag to reposition.")
    placeMini()
end

function W.Scale(delta)
    Z.db.scale = math.min(1.30,math.max(.75,Z.db.scale+delta))
    W.Position()
    W.Draw()
end

-- Both entry points edit the same saved preferences. The realm belongs to
-- this character. Other choices apply to the entire account.
function W.SettingLabel(id)
    if id=="world" then
        if Z.char.world~=1 then return Z.worldNames[Z.char.world] end
        return Z.autoWorld~="" and "Auto / "..Z.WorldLabel() or "Auto / Unknown"
    elseif id=="choice" then return Z.db.lowestMatch and "Lowest fare" or "Balanced"
    elseif id=="pins" then return Z.db.mapPins and "Map pins on" or "Map pins off"
    elseif id=="whispers" then return Z.db.whispersOff and "Off" or "Request + thanks"
    elseif id=="plates" then return Z.db.hideRatings and "Hidden" or "Visible"
    elseif id=="effect" then return Z.db.auraOff and "Off" or Z.db.reducedMotion and "Reduced motion" or "Full motion" end
end

function W.ChangeSetting(id,direction)
    if id=="world" then
        if Z.drive.active then return nil,"End your shift before changing realms." end
        Z.char.world=direction==0 and 1 or (Z.char.world-1+(direction or 1))%#Z.worldNames+1
        if Z.char.world==1 then Z.RefreshRealm() end
    elseif id=="choice" then Z.db.lowestMatch=not Z.db.lowestMatch
    elseif id=="pins" then W.SetMapPins(not Z.db.mapPins)
    elseif id=="whispers" then Z.db.whispersOff=not Z.db.whispersOff
    elseif id=="plates" then
        Z.db.hideRatings=not Z.db.hideRatings
        W.UpdateBadges()
    elseif id=="effect" then
        if Z.db.auraOff then Z.db.auraOff, Z.db.reducedMotion = false,false
        elseif Z.db.reducedMotion then Z.db.auraOff, Z.db.reducedMotion = true,false
        else Z.db.reducedMotion=true end
        Z.RefreshAura()
    else return end
    return true
end

local function change(id,direction)
    return function()
        local ok,why=W.ChangeSetting(id,direction)
        if not ok then return W.Alert(why) end
        W.Draw()
    end
end

function W.BuildOptions(root)
    opts = W.Group(root,0,0,800,616)
    W.options = opts
    text(opts,"Settings",27,79,440,40,28,C.white,true)
    opts.choice=button(opts,189,82,159,36,"Lowest fare",nil,change("choice"))
    W.Tip(opts.choice,"Instant Match uses the lowest eligible fare by default. Switch to Balanced to weigh line length, earlier trips and reply speed too.")
    opts.pins=button(opts,360,82,164,36,"Map pins on","Pin",change("pins"))
    W.Tip(opts.pins,"Group recent offers on the world map. Also available in OpenMap's Show menu or with /zuber map.")
    W.Pic(opts,"SpotActive",27,124,148,36,nil,"BACKGROUND")
    opts.signal=W.Pic(opts,"Signal",41,133,18,18,C.mint)
    opts.network=text(opts,"",65,124,108,36,13,C.mint,true,"CENTER")
    opts.shared=text(opts,"",189,124,167,36,14,C.soft)
    opts.details=button(opts,360,124,164,36,"Network details","Signal",function() W.OpenDiscovery() end)
    W.Tip(opts.details,"Check connections, review hidden offers and see why a search may be quiet.")
    W.Pic(opts,"Sheet",24,183,752,375,nil,"BACKGROUND")
    local function row(n, name, hint)
        local y = 190+(n-1)*46
        text(opts,name,48,y,458,25,15,C.white,true)
        text(opts,hint,48,y+21,490,24,13,C.muted)
        return y+7
    end
    local y = row(1,"Listing freshness","Show all active offers or only ads from the last two minutes.")
    opts.fresh = button(opts,548,y,200,35,"All active offers",nil,function()
        Z.db.freshOnly = not Z.db.freshOnly W.Draw()
    end)
    y = row(2,"Realm","Auto checks your realm name and server ID.")
    opts.auto=button(opts,416,y,112,35,"Use Auto",nil,change("world",0))
    opts.world = button(opts,548,y,200,35,"Automatic",nil,change("world"))
    y = row(3,"Minimap button","You can always open the window with /zuber.")
    opts.mini = button(opts,548,y,200,35,"Visible",nil,function()
        Z.db.hideIcon = not Z.db.hideIcon placeMini() W.Draw()
    end)
    y = row(4,"Interface scale","The window shrinks to fit small screens.")
    button(opts,549,y,34,34,"","Minus",function() W.Scale(-.05) end,"Icon")
    button(opts,713,y,34,34,"","Plus",function() W.Scale(.05) end,"Icon")
    opts.scale = text(opts,"",584,y,129,34,15,C.mint,true,"CENTER")
    y = row(5,"Summon aura","Keep a glow while the summon prompt is open.")
    opts.preview = button(opts,416,y,112,35,"Preview",nil,function() Z.PreviewAura() end)
    opts.effect = button(opts,548,y,200,35,"Full motion",nil,change("effect"))
    y = row(6,"Ride whispers","Ask your driver when you book and say thanks when you rate.")
    opts.whispers = button(opts,548,y,200,35,"Request + thanks",nil,change("whispers"))
    W.Tip(opts.whispers,"Send a [Zuber] whisper when you request a ride and when you click a star to rate your driver.")
    y = row(7,"Driver nameplates","Show a score above visible friendly summoners.")
    opts.plates = button(opts,548,y,200,35,"Visible",nil,change("plates"))
    W.Tip(opts.plates,"Uses friendly player nameplates when available. Your ratings are visible only to you.")
    opts.info = text(opts,"",48,512,358,41,13,C.muted)
    opts.guide=button(opts,407,513,154,35,"Quick setup",nil,function() W.OpenGuide(true) end)
    W.Tip(opts.guide,"Replay the three-step guide. You can also type /zuber setup.")
    button(opts,575,513,173,35,"Reset position",nil,function()
        Z.db.angle, Z.db.x, Z.db.y, Z.db.scale = 205, nil, nil, 1
        Z.char.trackerX,Z.char.trackerY=nil,nil
        W.Position() placeMini() W.Draw()
    end)
end

function W.DrawOptions()
    opts.choice.label:SetText(W.SettingLabel("choice"))
    W.Paint(opts.choice,Z.db.lowestMatch)
    opts.pins.label:SetText(W.SettingLabel("pins"))
    W.Paint(opts.pins,Z.db.mapPins)
    opts.fresh.label:SetText(Z.db.freshOnly and "Last two minutes" or "All active offers")
    opts.mini.label:SetText(Z.db.hideIcon and "Hidden" or "Visible")
    opts.plates.label:SetText(W.SettingLabel("plates"))
    opts.whispers.label:SetText(W.SettingLabel("whispers"))
    opts.scale:SetText(math.floor(Z.db.scale*100+.5).."%")
    opts.effect.label:SetText(W.SettingLabel("effect"))
    opts.world.label:SetText(W.SettingLabel("world"))
    opts.auto:SetShown(Z.char.world~=1)
    local color=Z.net.nativeReady>0 and Z.net.nativeRegistered~=false and C.mint or C.gold
    opts.network:SetText(Z.NativeLabel())
    opts.network:SetTextColor(unpack(color))
    opts.signal:SetVertexColor(unpack(color))
    local shared=Z.net.sharedReady
    opts.shared:SetText(Z.net.sharedRegistered==false and "Shared unavailable"
        or shared..(shared==1 and " shared channel" or " shared channels"))
    opts.shared:SetTextColor(unpack((Z.net.sharedRegistered==false or (Z.net.factionReady or 0)==0) and C.gold or C.soft))
    opts.info:SetText("Zuber "..Z.VERSION.."    /    "..Z.net.received.." messages    /    "..Z.net.failures.." send errors")
    local state,hint=Z.DiscoveryHealth()
    if state=="Live" then hint=Z.WorldLabel().."   /   Listening on "..Z.net.ready..(Z.net.ready==1 and " channel" or " channels") end
    return Z.RideConflict() and Z.conflictMessage or state.."   /   "..hint
end
