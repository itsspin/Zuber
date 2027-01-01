local _, Z = ...
local W = Z.ui
local C, text, button = W.c, W.Text, W.Button
local opts

function W.ToggleLargeText()
    Z.db.largeText=not Z.db.largeText
    W.Position()
    W.Draw()
end

function W.Scale(delta)
    Z.db.scale = math.min(1.30,math.max(.75,Z.db.scale+delta))
    W.Position()
    W.Draw()
end

-- Both entry points edit the same saved preferences. Realm and shoutout
-- mode belong to this character.
function W.SettingLabel(id)
    if id=="world" then
        if Z.char.world~=1 then return Z.worldNames[Z.char.world] end
        return Z.autoWorld~="" and "Auto / "..Z.WorldLabel() or "Auto / Unknown"
    elseif id=="choice" then return Z.db.lowestMatch and "Lowest fare" or "Balanced"
    elseif id=="shoutouts" then
        local mode=Z.ShoutoutMode()
        return mode=="request" and "On request" or mode=="manual" and "Manual" or "Off"
    elseif id=="pins" then return Z.db.mapPins and "Map pins on" or "Map pins off"
    elseif id=="whispers" then return Z.db.whispersOff and "Off" or Z.db.whisperOnly=="request" and "Request only"
        or Z.db.whisperOnly=="thanks" and "Thanks only" or "Request + thanks"
    elseif id=="plates" then return Z.db.hideRatings and "Hidden" or "Visible"
    elseif id=="effect" then return Z.db.auraOff and "Off" or Z.db.reducedMotion and "Reduced motion" or "Full motion" end
end

function W.ChangeSetting(id,direction)
    if id=="world" then
        if Z.drive.active then return nil,"End your shift before changing realms." end
        Z.char.world=direction==0 and 1 or (Z.char.world-1+(direction or 1))%#Z.worldNames+1
        if Z.char.world==1 then Z.RefreshRealm() end
        Z.ResetDirectoryRoute()
    elseif id=="choice" then Z.db.lowestMatch=not Z.db.lowestMatch
    elseif id=="pins" then W.SetMapPins(not Z.db.mapPins)
    elseif id=="whispers" then Z.db.whispersOff=not Z.db.whispersOff
    elseif id=="shoutouts" then
        Z.SetShoutoutMode(Z.ShoutoutMode()=="off" and "manual" or "off")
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
        local y = 188+(n-1)*40
        text(opts,name,48,y,458,21,15,C.white,true)
        local note=text(opts,hint,48,y+19,490,19,13,C.muted)
        return y+2,note
    end
    local y = row(1,"Listing freshness","Show all active offers or only ads from the last two minutes.")
    opts.fresh = button(opts,548,y,200,35,"All active offers",nil,function()
        Z.db.freshOnly = not Z.db.freshOnly W.Draw()
    end)
    y = row(2,"Realm","Auto checks your realm name and server ID.")
    opts.auto=button(opts,416,y,112,35,"Use Auto",nil,change("world",0))
    opts.world = button(opts,548,y,200,35,"Automatic",nil,change("world"))
    y = row(3,"Minimap button","You can always open Zuber with /zuber.")
    opts.access = button(opts,416,y,112,35,"Launchers",nil,function() W.Show("access") end)
    W.Tip(opts.access,"Choose a button, link your info bar or open Express with one click.")
    opts.mini = button(opts,548,y,200,35,"Visible",nil,W.ToggleMinimap)
    W.Tip(opts.mini,"Switch to the minimap button or hide it. Choose Launchers for more options.")
    y = row(4,"Interface scale","Large text also enlarges buttons and trip cards.")
    opts.large=button(opts,416,y,112,35,"Large text",nil,W.ToggleLargeText)
    W.Tip(opts.large,"Increase text and controls by 20% where space allows. Click again to restore your size. Shortcut  /zub text")
    opts.minus=button(opts,549,y,34,34,"","Minus",function() W.Scale(-.05) end,"Icon")
    opts.plus=button(opts,713,y,34,34,"","Plus",function() W.Scale(.05) end,"Icon")
    W.Tip(opts.minus,"Shrink the main window, setup, Express and Studio by one step.")
    W.Tip(opts.plus,"Enlarge the windows by one step. Zuber keeps them within the screen.")
    opts.scale = text(opts,"",584,y,129,34,15,C.mint,true,"CENTER")
    y = row(5,"Summon aura","Keep a glow while the summon prompt is open.")
    opts.preview = button(opts,416,y,112,35,"Preview",nil,function() Z.PreviewAura() end)
    opts.effect = button(opts,548,y,200,35,"Full motion",nil,change("effect"))
    W.Tip(opts.effect,"Reduced motion keeps the summon glow steady and stops transitions. Off also hides the glow.")
    y = row(6,"Whispers","Personalize ride messages and crew drafts.")
    opts.editWhispers=button(opts,416,y,112,35,"Edit","Message",function() W.Show("whispers") end)
    W.Tip(opts.editWhispers,"Customize each message and preview it privately. Shortcut  /zub whispers")
    opts.whispers = button(opts,548,y,200,35,"Request + thanks",nil,change("whispers"))
    W.Tip(opts.whispers,"Turn ride whispers on or off. Choose Edit to switch individual messages on or off.")
    y,opts.shoutNote=row(7,"Zuber Shoutouts","")
    opts.editShoutouts=button(opts,416,y,112,35,"Edit","Message",function() W.Show("shoutouts") end)
    W.Tip(opts.editShoutouts,"Choose Off, Manual or On request. Edit your messages with /zub shoutouts.")
    opts.shoutouts=button(opts,548,y,200,35,"Off",nil,change("shoutouts"))
    W.Tip(opts.shoutouts,"Turn shoutouts off or enable Manual. Choose Edit to post with Send request instead.")
    y = row(8,"Driver nameplates","Show a score above visible friendly summoners.")
    opts.plates = button(opts,548,y,200,35,"Visible",nil,change("plates"))
    W.Tip(opts.plates,"Uses friendly player nameplates when available. Your ratings are visible only to you.")
    opts.back=button(opts,48,513,100,35,"Back","Prev",W.CloseSettings)
    W.Tip(opts.back,"Return to the previous screen. Your changes are already saved.")
    opts.info = text(opts,"",162,512,240,41,12,C.muted)
    opts.guide=button(opts,407,513,154,35,"Quick setup",nil,function() W.OpenGuide(true) end)
    W.Tip(opts.guide,"Replay the three-step guide. You can also type /zuber setup.")
    button(opts,575,513,173,35,"Reset position",nil,function()
        Z.db.x, Z.db.y, Z.db.scale = nil, nil, 1
        Z.char.trackerX,Z.char.trackerY=nil,nil
        Z.char.expressX,Z.char.expressY=nil,nil
        Z.char.studioX,Z.char.studioY=nil,nil
        W.Position() W.ResetLaunchers() W.Draw()
    end)
end

function W.DrawOptions()
    opts.choice.label:SetText(W.SettingLabel("choice"))
    W.Paint(opts.choice,Z.db.lowestMatch)
    opts.pins.label:SetText(W.SettingLabel("pins"))
    W.Paint(opts.pins,Z.db.mapPins)
    opts.fresh.label:SetText(Z.db.freshOnly and "Last two minutes" or "All active offers")
    W.Enable(opts.mini,Minimap)
    opts.mini.label:SetText(not Minimap and "Unavailable" or W.MinimapActive() and "Visible" or "Hidden")
    opts.plates.label:SetText(W.SettingLabel("plates"))
    opts.whispers.label:SetText(W.SettingLabel("whispers"))
    opts.shoutouts.label:SetText(W.SettingLabel("shoutouts"))
    local mode=Z.ShoutoutMode()
    opts.shoutNote:SetText(mode=="request" and "Send request also posts the preview in /say."
        or mode=="manual" and "Click Say nearby, then press Enter in chat."
        or "Choose Edit to set when to post in /say.")
    W.Paint(opts.shoutouts,mode~="off")
    W.Paint(opts.large,Z.db.largeText)
    opts.scale:SetText(math.floor(W.window:GetScale()*100+.5).."%")
    W.Enable(opts.minus,Z.db.scale>.75001)
    W.Enable(opts.plus,Z.db.scale<1.29999)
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
    opts.info:SetText("Zuber "..Z.VERSION.."    /    "..Z.net.failures.." send errors")
    local state,hint=Z.DiscoveryHealth()
    if state=="Live" then hint=Z.WorldLabel().."   /   Listening on "..Z.net.ready..(Z.net.ready==1 and " channel" or " channels") end
    return Z.RideConflict() and Z.conflictMessage or state.."   /   "..hint
end
