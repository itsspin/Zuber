local _,Z=...
local W,N=Z.ui,Z.net
local C,text,pic,button=W.c,W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local p
local groups={
    {"ready","Recent and open",C.mint},
    {"over","Above your fare limit",C.gold},
    {"busy","Busy, paused or full",C.soft},
    {"old","Older or checking",C.soft},
    {"hidden","Hidden by freshness",C.lilac},
    {"foreign","Other realms",C.muted},
}

-- One pass over accepted first-hand offers, only while this panel is visible.
-- Each driver appears in one row. Never count directory hints or expired ads.
local counts={}
local function snapshot(now)
    local world=Z.World()
    counts.total=0
    for _,g in ipairs(groups) do counts[g[1]]=0 end
    for _,d in pairs(Z.rows) do
        if d.expires>now then
            local key
            if world~="" and d.world~="" and d.world~=world then key="foreign"
            elseif not Z.Visible(d) then key="hidden"
            elseif not Z.Available(d) then key="busy"
            else
                local health=Z.ListingHealth(d,now)
                if health=="stale" or health=="checking" then key="old"
                else
                    local cap=Z.FareLimit(d)
                    key=cap and d.price>cap and "over" or "ready"
                end
            end
            counts[key]=counts[key]+1
            counts.total=counts.total+1
        end
    end
    return counts
end

local function recommend(n)
    if Z.ride then
        return "ride","My ride","Your ride is active","Wider searches pause during a ride.","Open the trip to see its latest status."
    elseif Z.drive.active then
        return "drive","My shift","Your shift is active","The driver queue takes priority.","End your shift to search for rides."
    elseif not C_ChatInfo or not C_ChatInfo.SendAddonMessage then
        return "settings","Settings","Messaging offline","The game cannot send addon messages.","Try /reload when it is convenient."
    elseif N.nativeRegistered==false or N.sharedRegistered==false then
        return "repair","Retry listeners","Listener unavailable","The game could not register a listener.","Retry locally without leaving channels."
    elseif N.crewRegistered==false then
        return "repair","Retry listeners","Crew listener off","Some clicker invites may be missed.","Retry locally without leaving channels."
    elseif Z.char.world~=1 and Z.char.world~=12 and Z.autoWorld~="" and Z.autoWorld~=Z.World() then
        return "auto","Use Auto","Check your realm","Auto detected "..Z.worldNames[Z.autoWorld:byte()-63]..".","Your manual filter may hide local offers."
    elseif Z.char.world==1 and Z.autoWorld=="" then
        return "settings","Realm settings","Realm unknown","The game has not identified your realm.","Pick your realm manually if needed."
    elseif n.ready>0 then
        if W.spot or W.saved or W.ready or Z.Trim(W.search:GetText())~="" then
            return "all","Clear Ride filters","Check your filters","Search, Saved and Ready narrow Ride.","Show all offers on the selected realm."
        end
        return "ride","Browse rides","Offers available","Compare drivers, fares and wait times.","Check the exact stop before requesting."
    elseif n.over>0 then
        return "limit","Review limit","Check your budget","Recent offers exceed your fare limit.","Compare fares or review route limits."
    elseif n.hidden>0 then
        return "settings","Listing settings","Freshness filter","Your two-minute filter hides older ads.","Review listing freshness in Settings."
    elseif N.full then
        return "ride","Browse rides","Channels full","Leave an unused custom chat channel.","Zuber will check for a free slot."
    elseif Z.RideConflict() then
        return "ride","Browse rides","Extra checks paused","Another ride addon is running.","Zuber still listens on joined channels."
    elseif InCombatLockdown() or IsInInstance and Z.Public(IsInInstance()) then
        return "ride","Browse rides","Extra checks paused","Wider searches wait during combat","and while you are inside an instance."
    elseif N.searching then
        return "ride","Resume search","Search paused","Return to Ride to use the time left","on your current channel checks."
    elseif N.ready==0 then
        return "ride","Browse rides","Joining channels","Open Ride while channels connect.","New offers will appear as they arrive."
    end
    local wait=Z.RefreshDelay()
    if wait>0 then
        return "ride","Browse rides","Listening for offers","Next refresh available in "..wait.."s.","You can browse the current listings."
    end
    return "refresh","Check again","No recent openings","Refresh Ride to look for open drivers.","No invite or booking will be sent."
end

local function act(self)
    local action,down=self.action,self.down
    self.down=nil
    if down and down~=action then return W.Alert("Network details changed. Check the next step again.") end
    if action=="ride" then return W.Show(Z.ride and "trip" or "find") end
    if action=="drive" or action=="settings" then return W.Show(action) end
    if action=="limit" then return W.OpenCompare() end
    if action=="all" then return W.ShowOpening(nil) end
    if action=="repair" then
        local ok,why=Z.RepairListeners()
        W.Draw()
        return W.Alert(ok and "Listener check complete." or why)
    end
    if action=="auto" then
        local ok,why=W.ChangeSetting("world",0)
        W.Draw()
        return W.Alert(ok and "Realm set to "..W.SettingLabel("world").."." or why)
    end
    if action=="refresh" then
        W.Show("find")
        if not N.searching and not N.sweep and Z.RefreshDelay()==0 then Z.Discover(true) end
    end
end

local function signal(x,title,icon)
    local f=W.Group(p,x,164,370,104)
    pic(f,"Sheet",0,0,370,104,nil,"BACKGROUND")
    f.icon=pic(f,icon,20,17,21,21,C.mint)
    text(f,title,52,12,188,31,16,C.white,true)
    f.channels=text(f,"",226,12,124,31,13,C.mint,true,"RIGHT")
    f.last=text(f,"",21,51,213,31,13,C.soft)
    f.prefix=text(f,"",230,51,120,31,12,C.muted,true,"RIGHT")
    return f
end

local function drawSignal(f,n,registered,last,now)
    local color=n>0 and registered~=false and C.mint or C.gold
    f.channels:SetText(n..(n==1 and " channel" or " channels"))
    f.channels:SetTextColor(unpack(color))
    f.icon:SetVertexColor(unpack(color))
    f.last:SetText(last and ("Last signal   /   "..Z.Age(now-last).." ago") or "No signal yet")
    f.prefix:SetText(registered==nil and "Unverified" or not registered and "Listener off" or n>0 and "Listening" or "Connecting")
    f.prefix:SetTextColor(unpack(registered and n>0 and C.soft or C.gold))
end

function W.BuildDiscovery(root)
    p=W.Group(root,0,0,800,566)
    W.discovery=p
    p:Hide()
    text(p,"Network details",26,77,294,42,27,C.white,true)
    p.back=button(p,315,81,132,35,"Settings","Prev",function() W.Show("settings") end)
    p.helper=button(p,460,81,204,35,"Helper","Signal",function()
        Z.DirectoryCommand()
    end)
    W.Tip(p.helper,"Print local helper details. Only a driver's live offer can appear on Ride. Type /zub helper off or /zub helper on to change this.")
    p.realm=text(p,"",28,119,517,32,14,C.soft)
    p.native=signal(24,"Zuber","Signal")
    p.shared=signal(406,"Shared","Users")

    local f=W.Group(p,24,280,370,278)
    pic(f,"Sheet",0,0,370,278,nil,"BACKGROUND")
    text(f,"Driver offers",20,12,181,35,17,C.white,true)
    p.total=text(f,"",207,12,143,35,14,C.soft,true,"RIGHT")
    p.rows={}
    for i,g in ipairs(groups) do
        local y=49+(i-1)*35
        pic(f,"Dot",22,y+14,8,8,g[3])
        text(f,g[2],43,y,250,35,13,C.soft)
        p.rows[g[1]]=text(f,"",282,y,66,35,14,g[3],true,"RIGHT")
    end

    local r=W.Group(p,406,280,370,278)
    pic(r,"Sheet",0,0,370,278,nil,"BACKGROUND")
    text(r,"Next step",20,12,162,35,17,C.white,true)
    p.state=text(r,"",187,12,163,35,13,C.mint,true,"RIGHT")
    p.stamp=pic(r,"StampTown",21,62,83,58)
    p.title=text(r,"",118,62,237,29,15,C.white,true)
    p.stats=text(r,"",118,91,237,26,12,C.muted)
    p.line1=text(r,"",21,136,329,25,13,C.soft)
    p.line2=text(r,"",21,161,329,25,13,C.soft)
    p.action=button(r,20,211,184,42,"",nil,act,"Primary",13)
    p.action:HookScript("OnMouseDown",function(self) self.down=self.action end)
    p.action:HookScript("OnHide",function(self) self.down=nil end)
    p.print=button(r,215,211,135,42,"Print status","Message",function()
        SlashCmdList.ZUBER("status")
        W.Alert("Connection details printed in your chat window.")
    end)
    W.Tip(p.print,"Print a local /zuber status report. No chat is sent to other players.")
end

function W.DrawDiscovery()
    local now=GetTime()
    local n=snapshot(now)
    local status,_,level=Z.DiscoveryHealth()
    p.helper:SetShown(type(ZuberHelperData)=="table" and ZuberHelperData.v==1)
    if p.helper:IsShown() then
        local label=Z.DirectoryStatus()
        p.helper.label:SetText(label)
    end
    p.realm:SetText(W.SettingLabel("world").."    /    "..(Z.myFaction=="A" and "Alliance" or Z.myFaction=="H" and "Horde" or "Unknown faction"))
    drawSignal(p.native,N.nativeReady,N.nativeRegistered,N.nativeSignal,now)
    drawSignal(p.shared,N.sharedReady,N.sharedRegistered,N.sharedSignal,now)
    p.total:SetText(n.total.." total")
    for _,g in ipairs(groups) do p.rows[g[1]]:SetText(n[g[1]]) end
    p.state:SetText(status)
    p.state:SetTextColor(unpack(level=="ok" and C.mint or C.gold))
    local action,label,title,line1,line2=recommend(n)
    p.action.action=action
    p.action.label:SetText(label)
    p.title:SetText(title)
    p.stats:SetText(N.failures==0 and N.refused==0 and "No send errors or refused joins"
        or N.failures..(N.failures==1 and " send error" or " send errors").."   /   "..N.refused.." refused")
    p.line1:SetText(line1)
    p.line2:SetText(line2)
    local theme=W.spot and Z.ThemeFor(W.spot)
    p.stamp:SetTexture(W.art..(theme and theme[1] or Z.myFaction=="H" and "StampFire" or "StampTown"))
    return N.publicAds..(N.publicAds==1 and " public update" or " public updates").."   /   "..N.directAds
        ..(N.directAds==1 and " direct reply" or " direct replies").."   /   This session"
end

function W.OpenDiscovery()
    W.Show("discovery")
end
