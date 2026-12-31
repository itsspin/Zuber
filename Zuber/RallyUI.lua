local _,Z=...
local P,R,B,W=Z.party,Z.Rally,Z.Beacon,Z.ui
local C,text,pic,button=W.c,W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local p
local groups={"waiting","claimed","here","others"}
local headings={"Line","Paired","Here","Other"}
local labels={N="Waiting",W="Warlock",C="Clicker",D="At the stop",T="On the way"}
local colors={N=C.gold,W=C.lilac,C=C.mint,D=C.soft,T=C.soft}
local function label(place)
    return Z.doors[place] and Z.doors[place].label or place
end

local function timer(secs)
    return string.format("%d:%02d",math.floor(secs/60),secs%60)
end

local function page(delta)
    local index=math.max(1,math.min(p.pages,p.index+delta))
    if index~=p.index then p.index=index W.Draw() W.FadeIn(p.list) end
end

local function focus(key,index)
    p.tab,p.index=key,index or 1
    W.Draw()
    W.FadeIn(p.list)
end

local function redraw(ok,why)
    W.ClearAlert()
    W.Draw()
    if not ok then W.Alert(why) end
end

local function changed()
    redraw(nil,"The group changed. Review the current names and try again.")
end

-- A new packet may advance the queue between button press and release.
-- Never transfer that click to the next occupant of a pooled row.
local function remember(self)
    self.press={action=self.action,key=self.key,stamp=self.stamp,guid=self.guid,place=W.rallyPlace,
        mine=self.mine,mode=self.mode,pin=self.pin,session=self.session}
end

local function postDraft(line)
    if InCombatLockdown() then return W.Alert("Open chat after combat.") end
    local open=ChatFrame_OpenChat or ChatFrameUtil and ChatFrameUtil.OpenChat
    if not line or not open or not pcall(open,line) then return W.Alert("Open chat manually.") end
    W.Alert("Edit in chat. Press Enter to send or Escape to discard.")
end

local function updateLine(place,b)
    local a=b.party
    local ask=a.casters==0 and "We need a Warlock." or a.helpers==0 and "We need two clickers."
        or a.helpers==1 and "We need one more clicker." or "Crew ready."
    local channel=a.mode=="RAID" and "/raid " or "/p "
    return channel.."[Zuber] Meet at "..label(place)..". "..ask.." "..#b.waiting.." waiting, "
        ..#b.claimed.." paired. Type /zub rally "..place.." or ask here for a summon."
end

local function act(self)
    local h=self.press
    self.press=nil
    local place,action=W.rallyPlace,self.action
    if W.view~="rally" or not self:IsVisible() or not action then return end
    if h and (h.action~=action or h.key~=self.key or h.stamp~=self.stamp or h.guid~=self.guid or h.place~=place
        or h.mine~=self.mine or h.mode~=self.mode or h.pin~=self.pin or h.session~=self.session) then return changed() end
    if self.cooldown and self.cooldown>GetTime() then return end
    local b=R.Board(place)
    local a=b.party
    if a.mode~=self.mode or a.mine~=self.mine or P.session~=self.session then return changed() end
    if action=="back" then return W.OpenParty(place) end
    if action=="mine" and a.mine then return W.OpenRally(a.mine.place) end
    if a.reason then return redraw(nil,a.reason) end
    if action=="sync" then return redraw(P.Sync()) end
    if action=="track" then return W.window:Hide() end
    if action=="line" then return focus("waiting") end
    if action=="draft" then return postDraft(updateLine(place,b)) end
    if action=="pin" or action=="unpin" or action=="follow" then
        local pin=B.Get(a)
        if self.pin~=pin then return changed() end
        if action=="follow" then return W.OpenRally(pin.place) end
        self.cooldown=GetTime()+.35
        return redraw(B.Set(action=="pin" and place or nil))
    end
    local target
    if self.key then
        for _,m in ipairs(a.members) do
            if m.key==self.key then
                if target or m.guid~=self.guid or m.stamp~=self.stamp then return changed() end
                target=m
            end
        end
        if not target or Z.UnitKey(target.unit)~=target.key or Z.char.blocks[target.key] then return changed() end
    end
    if action=="claim" then
        if self==p.primary and target~=b.next then return changed() end
        local ok,why=R.Claim(place,self.key,self.stamp)
        if ok then
            self.cooldown=GetTime()+.35
            p.tab,p.index="claimed",1
        end
        return redraw(ok,why)
    elseif action=="release" then
        if target~=b.assigned then return changed() end
        local ok,why=R.Release(place,self.key,self.stamp)
        if ok then self.cooldown=GetTime()+.35 p.tab,p.index="waiting",1 end
        return redraw(ok,why)
    elseif action=="message" then
        if target.offline or target.unit=="player" then return changed() end
        local addr=Z.ChatTarget(target)
        if not addr or Z.Key(addr)~=self.key then return changed() end
        local line=target==b.assigned and "I'm ready to summon you to "..label(place)..". Are you ready?"
            or b.mine and b.mine.claim==target and "I'm ready for the summon to "..label(place)..". Thank you!"
            or "Are you joining us at "..label(place).."?"
        return postDraft("/w "..addr.." [Zuber] "..line)
    elseif action=="visit" then
        if target.place and not target.unavailable then return W.OpenRally(target.place) end
        return changed()
    end
    if #action==1 then
        if a.mine and a.mine.state==action and (b.assigned or b.mine and b.mine.claim) then return changed() end
        local ok,why=P.Share(place,action)
        if ok then
            self.cooldown=GetTime()+.35
            local key=action=="N" and "waiting" or action=="T" and "others" or action=="D" and "here" or "waiting"
            if action=="N" or action=="D" or action=="T" then
                local fresh=R.Board(place)
                for i,m in ipairs(fresh[key]) do
                    if m.unit=="player" then p.tab,p.index=key,math.ceil(i/5) break end
                end
            elseif action~="X" then p.tab,p.index=key,1 end
        end
        return redraw(ok,why)
    end
end

local function control(f,x,y,w,h,icon,skin,size)
    local b=button(f,x,y,w,h," ",icon,act,skin,size)
    b:HookScript("OnMouseDown",remember)
    W.Tip(b)
    return b
end

local function show(btn,action,caption,tip,member,enabled,tint)
    btn.action=action
    btn.key,btn.stamp,btn.guid=member and member.key,member and member.stamp,member and member.guid
    btn.mode,btn.mine,btn.session=p.mode,p.mine,P.session
    btn.tip=tip
    btn:SetShown(action~=nil)
    if not action then return end
    btn.label:SetText(caption)
    W.Paint(btn,false,tint)
    W.Enable(btn,enabled~=false)
end

local function selectTab(self)
    focus(self.key)
end

local function buildList()
    local f=W.Group(p,24,228,456,330)
    pic(f,"Sheet",0,0,456,330,nil,"BACKGROUND")
    p.tabs={}
    for i,key in ipairs(groups) do
        local tab=button(f,12+(i-1)*109,12,104,32,"",nil,selectTab,"Button",12)
        tab.key=key
        p.tabs[i]=tab
    end
    W.Tip(p.tabs[1],"Requests at this stop, oldest first. A Warlock can claim one rider at a time.")
    W.Tip(p.tabs[2],"Riders with a Warlock assigned. A pairing is a short reservation, not proof of a cast.")
    W.Tip(p.tabs[3],"Players who reported being here, including Warlocks and volunteer clickers.")
    W.Tip(p.tabs[4],"Travelling, unavailable, at another stop or without a recent check-in.")
    local list=W.Group(f,8,51,440,230)
    p.list=list
    p.rows={}
    for i=1,5 do
        local row=W.Group(list,0,(i-1)*46,440,46)
        row.pos=text(row,"",6,0,33,46,14,C.mint,true,"CENTER")
        row.dot=pic(row,"Dot",18,19,8,8,C.mint)
        row.name=text(row,"",46,0,172,46,13,C.white,true)
        row.status=text(row,"",224,0,112,46,12,C.soft)
        row.go=control(row,337,7,93,32)
        row.info=W.Group(row,0,0,334,46)
        row.info:EnableMouse(true)
        W.Tip(row.info)
        row.ink=pic(row,"ExpressRow",0,1,440,44,nil,"BACKGROUND")
        p.rows[i]=row
    end
    p.blank=W.Group(list,0,0,440,230)
    pic(p.blank,"RallyCrest",184,34,72,72)
    p.empty=text(p.blank,"",10,113,420,32,17,C.white,true,"CENTER")
    p.explain=text(p.blank,"",10,149,420,28,12,C.soft,false,"CENTER")
    p.draft=control(f,13,285,161,33,"Message")
    p.count=text(f,"",183,285,124,33,12,C.muted,false,"CENTER")
    p.prev=button(f,311,286,31,31,"","Prev",function() page(-1) end,"Icon")
    p.page=text(f,"",344,286,63,31,12,C.soft,true,"CENTER")
    p.next=button(f,409,286,31,31,"","Next",function() page(1) end,"Icon")
end

local function buildCard()
    local f=W.Group(p,492,228,284,330)
    pic(f,"RallyPanel",0,0,284,330,nil,"BACKGROUND")
    p.role=text(f,"",19,14,172,26,12,C.mint,true)
    p.timer=text(f,"",193,14,71,26,13,C.soft,true,"RIGHT")
    p.bar=W.Meter(f,20,46,244,5)
    p.title=text(f,"",19,62,246,34,19,C.white,true)
    p.note=text(f,"",19,97,246,23,13,C.soft)
    p.detail=text(f,"",19,122,246,21,12,C.muted)
    p.primary=control(f,17,156,250,42,nil,"Primary",14)
    p.second=control(f,17,205,250,35)
    p.third=control(f,17,247,250,35)
    p.clear=control(f,17,287,250,32,nil,"Clear")
end

function W.BuildRally(root)
    p=W.Group(root,0,0,800,616)
    p:Hide()
    W.rally=p
    p.tab,p.index,p.pages="waiting",1,1
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel",function(_,delta) page(delta>0 and -1 or 1) end)
    p.back=button(p,24,79,101,36,"Party","Prev",function() W.OpenParty(W.rallyPlace) end)
    W.Tip(p.back,"Return to Party to choose a stop or change your status.")
    p.heading=text(p,"",140,74,174,46,25,C.white,true)
    p.sync=control(p,318,79,105,36,"Refresh")
    p.pin=control(p,432,79,136,36,"Pin")
    pic(p,"RallyBand",24,126,752,92,nil,"BACKGROUND")
    pic(p,"RallyCrest",38,135,74,74)
    p.place=text(p,"",128,138,359,34,20,C.white,true)
    p.info=text(p,"",128,172,358,30,12,C.soft)
    p.crew=text(p,"",506,140,252,30,14,C.mint,true)
    p.need=text(p,"",506,175,252,25,12,C.soft)
    p.ready=W.Meter(p,506,171,247,4)
    buildList()
    buildCard()
end

local blanks={
    waiting={"No one in line","Choose Need summon to ask this group for help."},
    claimed={"No active pairs","Warlocks can claim a waiting rider from the Line."},
    here={"No one here yet","At the stop? Check in or volunteer to click."},
    others={"Everyone checked in","All current members are in the other three tabs."}
}
local function drawRow(row,m,b)
    row:SetShown(m~=nil)
    if not m then return end
    local mine=m.unit=="player"
    local visit=m.place and m.place~=b.place and not m.unavailable
    local status=m.offline and "Offline" or m.unavailable and "Away" or visit and label(m.place)
        or m.claim and (m==b.assigned and "With you" or m.claim.name)
        or m.position and (timer(math.max(0,GetServerTime()-m.since)).." wait") or labels[m.status] or "No update"
    local tint=m.claim and C.lilac or m.position and C.gold or colors[m.status] or C.muted
    row.ink:SetShown(mine or m==b.assigned or m==b.next)
    row.name:SetText(mine and "You" or m.name)
    row.name:SetTextColor(unpack(mine and C.mint or C.white))
    row.status:SetText(status)
    row.status:SetTextColor(unpack(tint))
    row.dot:SetShown(not m.position)
    row.dot:SetVertexColor(unpack(tint))
    row.pos:SetText(m.position or "")
    row.info.tip=m.name..(m.place and "\n"..label(m.place).."   /   "..labels[m.report].."   /   "..m.age.."s ago" or "")
        ..(m.claim and "\nPaired with "..m.claim.name.." for up to "..m.left.."s." or "")
    if visit then
        show(row.go,"visit","View stop","See "..m.place.." without changing your status.",m)
    elseif m.position and b.mine and b.mine.status=="W" and not b.assigned then
        show(row.go,"claim","Claim",b.reason or "Reserve "..m.name.." briefly. Cast manually in game.",m,b.canClaim,C.mint)
    elseif m==b.assigned then
        show(row.go,"release","Release","Return this rider to the line. This does not cancel a spell.",m,b.canRelease,C.gold)
    elseif not mine and not m.offline and not Z.char.blocks[m.key] and not b.party.reason then
        show(row.go,"message","Whisper","Draft a private message to "..m.name..".",m)
    else show(row.go) end
end

local function drawList(b)
    local grouped=b.party.mode~=nil
    for i,key in ipairs(groups) do
        p.tabs[i].label:SetText(headings[i].."  "..(grouped and #b[key] or 0))
        W.Paint(p.tabs[i],p.tab==key)
        W.Enable(p.tabs[i],grouped)
    end
    local rows=b[p.tab]
    local n=grouped and #rows or 0
    p.pages=math.max(1,math.ceil(n/5))
    p.index=math.min(p.index,p.pages)
    for i,row in ipairs(p.rows) do drawRow(row,grouped and rows[(p.index-1)*5+i] or nil,b) end
    p.blank:SetShown(n==0)
    if n==0 then
        p.empty:SetText(grouped and blanks[p.tab][1] or "Rally ended")
        p.explain:SetText(grouped and blanks[p.tab][2] or "Your check-in and pairings have cleared.")
    end
    local multiple=p.pages>1
    p.prev:SetShown(multiple)
    p.page:SetShown(multiple)
    p.next:SetShown(multiple)
    p.page:SetText(p.index.." / "..p.pages)
    W.Enable(p.prev,p.index>1)
    W.Enable(p.next,p.index<p.pages)
    p.count:SetText(grouped and #b.party.members.." in group" or "Solo")
    show(p.draft,"draft","Draft update","Open an editable group message with this stop, crew needs and counts. You decide when to send.",nil,not b.party.reason)
end

local function message(role,heading,note,detail,tint)
    p.role:SetText(role)
    p.role:SetTextColor(unpack(tint or C.mint))
    p.title:SetText(heading)
    p.note:SetText(note)
    p.detail:SetText(detail)
end

local function drawCard(b)
    local a,me=b.party,b.mine
    local mine=a.mine
    local state=mine and mine.state
    local sent=mine and mine.place==b.place
    local seconds=mine and math.max(0,mine.stamp+P.ttl-GetServerTime()) or 0
    local partner=b.assigned or me and me.claim and me
    local tint=partner and C.lilac or seconds<30 and C.gold or C.mint
    local left=partner and partner.left or seconds
    p.timer:SetText(mine and timer(left) or "")
    p.timer:SetTextColor(unpack(tint))
    p.bar:SetShown(mine~=nil)
    W.Fill(p.bar,left/(partner and R.ttl or P.ttl),tint)
    local track="Close the window and follow the group in the compact tracker."
    if a.reason then
        message("TRAVEL PAUSED",not a.mode and "Join a group" or "Rally paused",
            not a.mode and "Your group is no longer active." or "Finish your ride or shift first.",
            "Choose Party to return.",C.gold)
        show(p.primary,"back","Back to Party")
        return
    end
    local share="Share your status with this group for 3 minutes. Late arrivals can sync it."
    if mine and not sent then
        message("YOUR CHECK-IN","Another stop",label(mine.place),"Return before changing status.",C.lilac)
        show(p.primary,"mine","My check-in","View your current check-in without changing it.")
        show(p.second,"X","Clear check-in","Withdraw your status at "..mine.place..".")
        return
    end
    if not mine then
        message("CHECK IN","Join the rally","Ask for a free group summon","or help out at this stop.")
        show(p.primary,"N","Need summon",share)
        show(p.second,"C","I can click",share)
        if a.warlock then show(p.third,"W","I can summon",share)
        else show(p.third,"D","I'm here",share) end
        show(p.clear,"T","On my way",share)
        return
    end
    show(p.clear,"X","Clear check-in","Withdraw your status and end any pairing.")
    local canRefresh=seconds<=P.ttl-10
    if not partner then
        show(p.third,state,"Refresh check-in",canRefresh and share or "You can refresh after ten seconds.",nil,canRefresh)
    end
    if not me or not me.status then
        message("CHECK-IN","Unavailable","Check your connection or AFK","status before joining the line.",C.gold)
        show(p.primary,"back","Back to Party")
    elseif b.assigned then
        local r=b.assigned
        if b.ready then
            message("YOUR RIDER",r.name,"Select your rider and cast","Ritual of Summoning in game.",C.lilac)
        else
            message("YOUR RIDER",r.name,"Check your clickers first.","Your pairing is still active.",C.gold)
        end
        show(p.primary,"message","Whisper rider","Draft a message to confirm your rider is ready.",r)
        show(p.second,"release","Release rider","Return this rider to the line. This does not cancel a spell.",r,b.canRelease,C.gold)
        show(p.third,"back","View party","See everyone's status.")
    elseif state=="W" then
        message("WARLOCK",b.next and b.next.name or "No one waiting",
            b.next and (b.ready and "Next in line at this stop." or "Waiting for two clickers.") or "Riders appear as they check in.",
            "Claim first, then cast in game.",C.lilac)
        show(p.primary,"claim","Claim next rider",b.reason or "Pair up for up to 45 seconds. Check the name before casting.",b.next,b.canClaim)
        show(p.second,"track","Use tracker",track)
    elseif state=="N" then
        if mine.accepted then
            message("SUMMON ACCEPTED","At the stop?","Confirm once you've arrived.","Your group is waiting for you.")
            show(p.second,"track","Use tracker",track)
        elseif me.claim then
            message("YOUR WARLOCK",me.claim.name,"Watch for the game prompt.","Check in once you arrive.",C.lilac)
            show(p.second,"message","Whisper Warlock","Draft a message to your Warlock.",me.claim)
        else
            message("YOUR REQUEST","No. "..me.position.." in line",b.ready and "Waiting for a Warlock to pair." or "Waiting for the crew.",
                "Keep playing with the tracker.",C.gold)
            show(p.second,"track","Use tracker",track)
        end
        show(p.primary,"D","I'm here","After arrival, leave the line and tell the group you are here.")
    elseif state=="C" then
        message("CLICKER",#b.claimed>0 and "Watch for a portal" or "Ready to help",
            "Click the portal when it opens.","Stay close to your Warlock.")
        show(p.primary,"track","Use tracker",track)
        show(p.second,"D","Stop helping","Switch to At the stop. Your group will need another clicker.")
    elseif state=="T" then
        message("TRAVELLING","On your way","Check in when you reach","the meeting point.")
        show(p.primary,"D","I'm here",share)
        show(p.second,"N","Need summon",share)
    else
        message("AT THE STOP","You're here","Help the next person get here.","Only volunteers count as crew.")
        show(p.primary,"C","I can click",share)
        if a.warlock then show(p.second,"W","I can summon",share)
        else show(p.second,"line","See waiting riders","View the current line.") end
    end
end

function W.DrawRally()
    local b=R.Board(W.rallyPlace)
    local a=b.party
    p.mine,p.mode=a.mine,a.mode
    local pin=B.Get(a)
    local pinned=pin and pin.place==b.place
    p.heading:SetText(a.mode=="RAID" and "Raid rally" or "Party rally")
    p.place:SetText(b.place)
    local door=Z.doors[b.place]
    local region=door and door.label or select(2,Z.PlaceInfo(b.place))
    p.info:SetText(pinned and ("Pinned by "..(pin.body and "you" or pin.name).."   /   "..timer(math.max(0,pin.stamp+B.ttl-GetServerTime())))
        or region and region~="" and (region.."   /   Free summons") or "Free group summons")
    local delay=a.syncDelay
    show(p.sync,"sync",delay>25 and "Syncing" or delay>0 and "Sync "..delay.."s" or "Sync",
        "Ask for current check-ins, pairings and the leader's pin. Their expiry stays the same.",nil,not a.reason and delay==0)
    p.pin.pin=pin
    if B.CanPin(a) then
        show(p.pin,pinned and "unpin" or "pin",pinned and "Clear pin" or pin and "Move pin" or "Pin stop",
            pinned and "Remove your group's meeting point." or "Suggest "..b.place.." to your group for 10 minutes. This leaves check-ins unchanged.")
    elseif pin and not pinned then show(p.pin,"follow","Leader's pin","View "..pin.place.." without changing your status.")
    else show(p.pin) end
    local ready=math.min(1,a.casters)+math.min(2,a.helpers)
    local crew=a.casters.." Warlock"..(a.casters==1 and "" or "s").."   /   "..a.helpers.." clicker"..(a.helpers==1 and "" or "s")
    p.crew:SetText(crew)
    p.crew:SetTextColor(unpack(b.ready and C.mint or C.soft))
    W.Fill(p.ready,ready/3,b.ready and C.mint or C.lilac)
    p.need:SetText(not a.mode and "No active group" or b.ready and "Crew ready" or a.casters==0 and "Need a Warlock"
        or a.helpers==1 and "Need one more clicker" or "Need two clickers")
    -- Keep your pair in view when the reservation changes, then leave
    -- manual tab and page choices alone until the next change.
    local partner=b.assigned or b.mine and b.mine.claim and b.mine
    local key=partner and partner.key
    if key~=p.pair then
        if partner and (p.tab=="waiting" or p.tab=="claimed") then
            for i,m in ipairs(b.claimed) do
                if m==partner then p.tab,p.index="claimed",math.ceil(i/5) break end
            end
        elseif not partner and p.tab=="claimed" and #b.waiting>0 then p.tab,p.index="waiting",1 end
        p.pair=key
    end
    drawList(b)
    p.primary.action,p.second.action,p.third.action,p.clear.action=nil,nil,nil,nil
    drawCard(b)
    if not p.primary.action then p.primary:Hide() end
    if not p.second.action then p.second:Hide() end
    if not p.third.action then p.third:Hide() end
    if not p.clear.action then p.clear:Hide() end
    if a.reason then return a.reason end
    if b.assigned or b.mine and b.mine.claim then return "The timer shows the pairing. Confirm the name in game. A pairing does not cast a spell." end
    if not a.mine then return "Your check-in is shared with this group for 3 minutes. No public listing or fare." end
    if a.mine.state=="T" or a.mine.state=="D" then return "Check-ins last 3 minutes. Select a role or update your status when you arrive." end
    return "The timer shows your check-in. Close this window to follow a summon in the tracker."
end

function W.OpenRally(input)
    local a=P.Board()
    local pin=B.Get(a)
    local explicit=input and input~=""
    local place
    if explicit then place=Z.ScanPlace(input)
    else place=a.mine and a.mine.place or pin and pin.place or W.party and W.party.place or a.suggested or W.spot or W.scanPlace end
    if not a.mode or not place then
        W.OpenParty(input)
        if a.mode then W.party.input:SetFocus() W.Alert("Choose a specific stop, then open Rally.")
        else W.Alert("Join a party or raid to open Rally.") end
        return
    end
    if not W.window then W.Build() end
    if not p then W.BuildRally(W.window) end
    W.rallyPlace=place
    local b=R.Board(place)
    p.tab,p.index,p.pair="waiting",1,nil
    if b.assigned or b.mine and b.mine.claim or not b.next and #b.claimed>0 then p.tab="claimed"
    elseif not b.next and #b.here>0 then p.tab="here" end
    W.Show("rally")
end
