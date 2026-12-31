local _,Z=...
local W,C,P=Z.ui,Z.ui.c,Z.party
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local p
local labels={D="At entrance",C="Can click",N="Needs summon",T="On the way",W="Can summon"}
local colors={D=C.soft,C=C.mint,N=C.gold,T=C.soft,W=C.lilac}
local classes={WARLOCK="Warlock",HUNTER="Hunter",ROGUE="Rogue",MAGE="Mage",PRIEST="Priest",
    SHAMAN="Shaman",PALADIN="Paladin",DRUID="Druid",WARRIOR="Warrior"}

local function selectPlace(place)
    p.input:ClearFocus()
    p.input:SetText(place)
end

local function share(self)
    p.input:ClearFocus()
    local ok,why=P.Share(p.place,self.state)
    W.ClearAlert()
    W.Draw()
    if not ok then W.Alert(why) end
end

local function draft(self)
    if InCombatLockdown() then return W.Alert("Open chat after combat.") end
    local msg,why
    if self==p.leader then msg,why=P.RejoinDraft()
    else msg,why=P.Draft(p.place) end
    if not msg then return W.Alert(why) end
    p.input:ClearFocus()
    local open=ChatFrame_OpenChat or ChatFrameUtil and ChatFrameUtil.OpenChat
    if not open or not pcall(open,msg) then return W.Alert("Open chat manually.") end
    W.Alert("Edit your message in chat. Press Enter to send or Escape to discard.")
end

local function leader(self)
    if self.away then return draft(self) end
    if self.forget then P.ForgetLeader()
    else
        local ok,why=P.SaveLeader(self.key)
        if not ok then return W.Alert(why) end
    end
    W.ClearAlert()
    W.Draw()
end

local function page(delta)
    local n=math.max(1,math.min(p.pages,p.index+delta))
    if n~=p.index then p.index=n W.Draw() end
end

local function sync()
    p.input:ClearFocus()
    local ok,why=P.Sync()
    W.ClearAlert()
    W.Draw()
    if not ok then W.Alert(why) end
end

local function solo(f)
    p.empty=W.Group(f,12,55,426,211)
    pic(p.empty,"StampGrove",166,3,94,66)
    text(p.empty,"Need a summon?",5,78,416,26,19,C.white,true,"CENTER")
    text(p.empty,"Browse live offers without forming a group.",5,107,416,26,13,C.soft,false,"CENTER")
    p.browse=button(p.empty,112,151,202,40,"Browse rides","Search",function()
        if Z.ride or Z.drive.active then return W.Show(Z.ride and "trip" or "drive") end
        if p.place then W.ShowOpening(p.place) else W.Show("find") end
    end,"Primary",13)
    W.Tip(p.browse,"See current drivers and fares. This does not request a ride.")

    local guide=W.Group(p,486,277,290,281)
    p.solo=guide
    pic(guide,"Sheet",0,0,290,281,nil,"BACKGROUND")
    text(guide,"Planning a group run?",18,10,254,36,16,C.white,true)
    local function step(y,icon,title,detail)
        pic(guide,icon,18,y+2,18,18,C.mint)
        text(guide,title,45,y,228,21,13,C.white,true)
        text(guide,detail,45,y+21,228,19,12,C.muted)
    end
    step(54,"Users","Join a party or raid","Return here with your group.")
    step(103,"Pin","Agree on an entrance","Sync to find a shared stop.")
    step(152,"TickCircle","Choose your status","Ask for a summon or offer help.")
    text(guide,"Try a stop",18,201,252,20,11,C.mint,true)
    p.samples={}
    for i,label in ipairs({"BRD","DM East","Strat UD"}) do
        local place=Z.ScanPlace(label)
        local b=button(guide,16+(i-1)*88,226,81,36,label,nil,function() selectPlace(place) end)
        b.place=place
        W.Tip(b,place)
        p.samples[i]=b
    end
end

local function roster()
    local f=W.Group(p,24,277,450,281)
    pic(f,"Sheet",0,0,450,281,nil,"BACKGROUND")
    pic(f,"Users",20,19,19,19,C.mint)
    p.group=text(f,"",48,6,126,25,16,C.white,true)
    p.count=text(f,"",48,29,133,18,11,C.muted)
    p.sync=button(f,181,12,101,32,"Sync","Refresh",sync)
    W.Tip(p.sync,"Ask your group for current Zuber check-ins. Only active volunteers reply. This never shares your own status.")
    p.prev=button(f,288,13,30,30,"","Prev",function() page(-1) end,"Icon")
    p.page=text(f,"",319,13,78,30,13,C.soft,true,"CENTER")
    p.next=button(f,398,13,30,30,"","Next",function() page(1) end,"Icon")
    p.rows={}
    for i=1,5 do
        local row=button(f,10,50+(i-1)*43,430,40,"",nil,function(self)
            if self.other then selectPlace(self.other) end
        end,"Clear")
        row.dot=pic(row,"Dot",12,16,8,8,C.mint)
        row.name=text(row,"",30,0,173,40,13,C.white,true)
        row.class=text(row,"",205,0,74,40,12,C.muted)
        row.status=text(row,"",278,0,141,40,12,C.mint,true,"RIGHT")
        row.arrow=pic(row,"Next",413,13,14,14,C.mint)
        W.Tip(row)
        p.rows[i]=row
    end
    solo(f)
end

local function actions()
    local f=W.Group(p,486,277,290,281)
    p.actions=f
    pic(f,"Sheet",0,0,290,281,nil,"BACKGROUND")
    text(f,"My status",19,10,160,36,16,C.white,true)
    p.clear=button(f,195,13,78,30,"Clear","X",share,"Clear")
    p.clear.state="X"
    W.Tip(p.clear,"Withdraw your current status from the group.")
    p.options={}
    local function add(state,caption,x,y,width,tip)
        local b=button(f,x,y,width,37,caption,nil,share)
        b.state=state
        p.options[state]=b
        W.Tip(b,tip.." Your group, including late joiners, can sync this status for 3 minutes. Select again to refresh after 10 seconds.")
    end
    add("T","On the way",17,54,124,"Tell the group you're travelling.")
    add("D","At entrance",148,54,125,"You're here but haven't volunteered to click.")
    add("N","Need summon",17,99,124,"Ask the group for a free summon. No ride is booked.")
    add("C","I can click",148,99,125,"Offer to help at this entrance.")
    add("W","I can summon",17,144,256,"Offer to cast at this entrance.")
    p.guide=text(f,"",13,145,264,35,12,C.muted,false,"CENTER")
    p.timer=text(f,"",13,184,264,29,12,C.mint,false,"CENTER")
    p.draft=button(f,17,222,256,40,"Draft party chat","Message",draft,"Primary",13)
    W.Tip(p.draft,"Open an editable chat message for everyone in the group, including players without Zuber.")
end

function W.BuildParty(root)
    p=W.Group(root,0,0,800,616)
    W.party=p
    p:Hide()
    p.index,p.pages=1,1
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel",function(_,delta) page(delta>0 and -1 or 1) end)
    p.heading=text(p,"Meet at the door",26,78,309,40,26,C.white,true)
    p.rally=button(p,218,81,113,34,"Rally","Users",function()
        if p.place then W.OpenRally(p.place) else p.input:SetFocus() end
    end,"Primary",13)
    W.Tip(p.rally,"Open the free group summon queue for this stop. Leaders can pin a meeting point.")
    p.leader=button(p,343,81,174,34,"Save leader","Users",leader)
    W.Tip(p.leader)
    p.forget=button(p,522,81,34,34,"","X",leader,"Icon")
    p.forget.forget=true
    W.Tip(p.forget,"Forget the saved leader now.")
    p.input=W.Input(p,24,122,307,"Destination, e.g. BRD",45,true)
    p.input:HookScript("OnTextChanged",function(self)
        p.place=Z.ScanPlace(self:GetText())
        if W.view=="party" then W.ClearAlert() W.Draw() end
    end)
    p.input:SetScript("OnEnterPressed",function(self)
        if p.place then selectPlace(p.place)
        else W.Alert("Enter a specific stop, such as DM East or Strat UD.") end
    end)
    p.switch=button(p,343,122,214,42,"Follow party","Pin",function(self)
        if self.place then selectPlace(self.place) end
    end)
    p.switch.label:ClearAllPoints()
    W.At(p.switch.label,p.switch,25,2,180,20)
    p.switch.detail=text(p.switch,"",25,20,180,18,11,C.soft,false,"CENTER")
    W.Paint(p.switch,false,C.mint)
    W.Tip(p.switch)
    pic(p,"Surface",24,178,752,86,nil,"BACKGROUND")
    p.stamp=pic(p,"StampRuins",39,189,92,64)
    p.stop=text(p,"",147,189,290,33,18,C.white,true)
    p.zone=text(p,"",147,221,290,29,13,C.soft)
    p.crew=text(p,"",459,185,295,30,14,C.white,true)
    p.progress=W.Meter(p,459,218,292,7)
    p.waiting=text(p,"",459,227,296,29,13,C.soft)
    roster()
    actions()
end

local function nextStep(b,mine)
    if not b.mode then return "One warlock and two clickers" end
    if b.reason then return Z.ride and "Finish your current ride first." or "Finish your shift before checking in." end
    if not b.place then
        if b.suggested then return "Follow the shared stop to check in." end
        if b.syncDelay>25 then return "Checking for group stops..." end
        return "Type a stop or sync your group."
    end
    if b.shared==0 then
        if b.suggested then return "Follow the group to see their stop." end
        if b.syncDelay>25 then return "Checking for group updates..." end
        return b.syncDelay>0 and "No check-ins yet. Try group chat." or "Choose your status or sync first."
    end
    if b.casters==0 then
        return b.warlock and "At the door? Offer to summon." or "Ask a warlock to help in chat."
    end
    if b.helpers<2 then
        if not mine or mine.state=="D" then return "At the entrance? Offer to click." end
        if mine.state=="T" then return "Check in when you reach the door." end
        return b.helpers==1 and "Ask for one more clicker in chat." or "Ask for two clickers in chat."
    end
    if not mine then return "Ready to summon. Check in now." end
    if mine.state=="C" and b.need>0 then return "Click the portal when it appears." end
    if mine.state=="W" and b.need>0 then return "Choose a waiting player to summon." end
    if mine.state=="N" then return "Watch for the summon prompt." end
    if mine.state=="T" then return "Check in when you reach the door." end
    return b.need>0 and "Ready for the ritual." or "Ready. No one is waiting."
end

local function drawRow(row,r)
    row:SetShown(r~=nil)
    if not r then return end
    row.name:SetText(r.unit=="player" and "You" or r.name)
    row.class:SetText(classes[r.class] or "")
    row.class:SetTextColor(unpack(r.class=="WARLOCK" and C.lilac or C.muted))
    row.other=not r.unavailable and r.place~=p.place and r.place or nil
    local status=r.offline and "Offline" or r.unavailable and "Away" or labels[r.status]
    local color=colors[r.status] or row.other and C.soft or C.muted
    local door=Z.doors[row.other]
    row.arrow:SetShown(row.other~=nil)
    row.status:SetWidth(row.other and 132 or 141)
    row.status:SetText(status or (door and door.label) or row.other or "No update")
    row.status:SetTextColor(unpack(color))
    row.dot:SetVertexColor(unpack(row.other and colors[r.report] or color))
    row.tip=r.name..(r.place and ("  /  "..labels[r.report].."  /  "..r.place.."  /  "..r.age.."s ago") or "")
        ..(row.other and "\nSelect to view this stop." or "")
end

function W.DrawParty()
    local place=p.place
    local b=P.Board(place)
    local active=place and not b.reason
    local mine=b.mine
    local other=mine and place~=mine.place
    local raid=b.mode=="RAID"
    local members=#b.members
    p.leader:SetShown(b.leader~=nil or b.saved~=nil)
    p.leader.key,p.leader.forget,p.leader.away=b.leader and b.leader.key,b.saved~=nil,b.away
    p.leader.label:SetText(b.away and "Ask to rejoin" or b.saved and "Forget leader" or "Save leader")
    p.leader.tip=b.away and "Open a whisper to "..b.saved.name..". You decide when to send it."
        or b.saved and "Forget "..b.saved.name.." now."
        or b.leader and "Remember "..b.leader.name.." for 10 minutes. If you leave for a summon, come back here for a rejoin whisper."
    p.forget:SetShown(not not b.away)
    p.heading:SetText(not b.mode and "Meet at the door" or raid and "Raid travel" or "Party travel")
    p.rally:SetShown(b.mode~=nil)
    W.Enable(p.rally,active)
    local pin=Z.Beacon.Get(b)
    local follow=pin and (place~=pin.place or not other)
    p.switch.place=follow and pin.place or other and mine.place or b.suggested
    p.switch:SetShown(p.switch.place~=nil and (place~=p.switch.place or follow))
    p.switch.label:SetText(follow and "Leader's pin" or other and "My check-in" or (raid and "Follow raid" or "Follow party").."  /  "..b.support)
    local target=p.switch.place
    p.switch.detail:SetText(Z.doors[target] and Z.doors[target].label or target or "")
    p.switch.tip=follow and pin.name.." pinned "..target..". Select to view this stop without changing your check-in."
        or target and "View "..target.." without changing your shared status."

    local theme=place and Z.ThemeFor(place)
    local door=Z.doors[place]
    local _,region,category=Z.PlaceInfo(place)
    p.stamp:SetTexture(W.art..(theme and theme[1] or "StampRuins"))
    p.stop:SetText(place or "Choose a destination")
    p.stop:SetTextColor(unpack(theme and theme[2] or C.white))
    p.zone:SetText(door and door.label.."  /  "..door.area or place and (region~="" and region or category)
        or "Try BRD, DM East or Strat UD")
    local ready=math.min(1,b.casters)+math.min(2,b.helpers)
    local count=b.helpers>2 and b.helpers.." clickers" or b.helpers.." of 2 clickers"
    p.crew:SetText(not b.mode and "Ritual checklist" or (b.casters>0 and "Warlock ready" or "Need warlock").."   /   "..count)
    W.Fill(p.progress,ready/3,ready==3 and C.mint or C.lilac)
    p.waiting:SetText(nextStep(b,not other and mine))

    p.group:SetText(b.mode and ((raid and "Raid" or "Party").."   /   "..members) or "Solo travel")
    p.count:SetText(b.mode and (b.shared.." shared  /  "..b.need.." waiting") or "Rider options")
    p.sync:SetShown(b.mode~=nil)
    p.sync.label:SetText(b.syncDelay>25 and "Syncing" or b.syncDelay>0 and "Sync "..b.syncDelay.."s" or "Sync")
    W.Enable(p.sync,not b.reason and b.syncDelay==0)
    if b.syncDelay>0 and not b.reason then p.sync:SetAlpha(.74) end
    p.pages=math.max(1,math.ceil(members/5))
    p.index=math.min(p.index,p.pages)
    p.page:SetText(p.index.." / "..p.pages)
    p.page:SetShown(p.pages>1)
    p.prev:SetShown(p.pages>1)
    p.next:SetShown(p.pages>1)
    W.Enable(p.prev,p.index>1)
    W.Enable(p.next,p.index<p.pages)
    p.empty:SetShown(not b.mode)
    p.solo:SetShown(not b.mode)
    p.actions:SetShown(b.mode~=nil)
    if not b.mode then
        p.browse.label:SetText(Z.ride and "Return to ride" or Z.drive.active and "Return to shift"
            or place and "See rides here" or "Browse rides")
        for _,btn in ipairs(p.samples) do W.Paint(btn,btn.place==place) end
    end
    for i,row in ipairs(p.rows) do drawRow(row,b.mode and b.members[(p.index-1)*5+i] or nil) end

    p.clear:SetShown(mine~=nil)
    p.options.W:SetShown(b.warlock)
    for state,btn in pairs(p.options) do
        W.Paint(btn,mine and not other and mine.state==state or false,colors[state])
        W.Enable(btn,active)
    end
    p.guide:SetShown(not b.warlock)
    p.guide:SetText("Only volunteers count as clickers.")
    local left=mine and math.max(0,mine.stamp+P.ttl-GetServerTime())
    p.timer:SetText(other and "You're sharing at another stop" or left and
        string.format("Status expires in %d:%02d",math.floor(left/60),left%60) or "Shared with group for 3 minutes")
    W.Enable(p.draft,active)
    p.draft.label:SetText(raid and "Draft raid chat" or "Draft party chat")
    if b.saved then
        return b.saved.name.." saved for "..math.ceil((b.saved.untilAt-GetTime())/60).." min. "
            ..(b.away and "Ask to rejoin drafts a whisper." or "Come back here to ask for a reinvite.")
    end
    if not b.mode then return "Try a destination above. Your choices stay private until you check in." end
    if b.reason then return b.reason end
    if not place then return "Choose the same stop as your group. Typing never shares a status." end
    return "Open Rally to see the queue, pair up or share a meeting point with your group."
end

function W.OpenParty(input)
    local b=P.Board()
    local pin=Z.Beacon.Get(b)
    local place=input and input~="" and input or b.mine and b.mine.place or pin and pin.place or p and p.place or W.spot or W.scanPlace or b.suggested
    W.Show("party")
    p.index=1
    if place then selectPlace(place) else W.Draw() end
end
