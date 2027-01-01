local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local P=Z.ClickerPay

-- Helper notices are short-lived and separate from passenger listings and fares.
local wanted,available,offers,cards={},{},{},{}
local outgoing,invited={},{}
local active,closing,crew
local nextPost,nextPrune,nextNotice=0,0,0
local panel,mode,page=nil,"V",1
local fromDrive
local rate,minutes,showPay=0,30,false
local canAnswer

local function location()
    local id=C_Map and C_Map.GetBestMapForUnit and Z.Public(C_Map.GetBestMapForUnit("player"))
    local place=Z.MapName(id) or (GetRealZoneText and Z.Public(GetRealZoneText()))
    if type(place)~="string" or #place>32 or place:find("[%c|~]") then place=nil end
    return id or 0,place
end

function Z.HelpingCrew()
    return crew~=nil or (active and active.role=="V") or P.Helping()
end

function Z.Recruiting()
    return active and active.role=="A"
end

-- Display can reuse a single roster pass. Posts and invitations always
-- recheck proximity, passenger exclusions and reserved seats at click time.
local function reason(role,ready)
    local d=Z.drive
    if Z.ride or d.active and role=="V" then return "Finish your ride or shift first." end
    if crew then return "Leave your current crew first." end
    if IsInInstance and Z.Public(IsInInstance()) then return "Leave the instance before posting." end
    if role=="V" then
        if Z.Public(IsInGroup()) then return "Leave your party before volunteering." end
    else
        if Z.Public(select(2,UnitClass("player")))~="WARLOCK" then return "Only Warlocks can recruit clickers." end
        if d.active and not d.short then
            return d.crew==3 and "Both helpers are nearby." or "Recruit when your shift pauses for helpers.",nil,d.crew
        end
        local seats,canInvite=Z.GroupSlots()
        if not canInvite then return "You need permission to invite helpers." end
        if seats==0 then return "Make room in your group for a helper." end
        ready=ready or Z.CrewSize()
        if ready==3 then return "Both helpers are nearby.",nil,ready end
        return nil,math.min(3-ready,seats),ready
    end
end

local function removeExpired(rows,now)
    for k,r in pairs(rows) do
        if r.expires<=now then rows[k]=nil end
    end
end

local function insert(rows,r)
    local previous=rows[r.key]
    if previous and r.seen-previous.seen<60 then return end
    local count,oldest=0,nil
    for _,old in pairs(rows) do
        count=count+1
        if not oldest or old.seen<oldest.seen then oldest=old end
    end
    if not previous and count>=32 then rows[oldest.key]=nil end
    rows[r.key]=r
    if W.view=="clickers" then Z.Changed() end
    return true
end

local function helper(key,addr,role,seconds)
    local now=GetTime()
    return {key=key,addr=addr,name=Z.Name(addr),role=role,seen=now,expires=now+seconds}
end

local function notify(role,message)
    if not Z.IsOpen() or W.view~="clickers" then mode,page,showPay=role,1,false end
    local now=GetTime()
    if now>=nextNotice then
        nextNotice=now+3
        Z.Notify(message)
    end
end

local function share(value)
    if value=="e" then return "Equal shares" end
    if type(value)~="string" then return end
    local percent=Z.Number(value:match("^c(%d%d?%d?)$"),0,100)
    if percent then return (100-percent).."% to clickers" end
end

function Z.ClickerMessage(f,addr,key,dist,channel,native)
    if key==Z.me or Z.char.blocks[key] then return end
    local kind=f[1]
    local fac=Z.myFaction
    if fac~="A" and fac~="H" then return end
    if dist=="WHISPER" then
        if kind=="O" and f[2]==fac and active and active.role=="A"
            and active.expires>GetTime() and not Z.IsPassenger(key)
            and not reason("A") and not Z.GroupUnit(key) then
            local r=helper(key,addr,kind,300)
            if f[3]=="C1" then
                if not native or #f~=4 or not active.terms or f[4]~=active.terms.id then return end
                r.terms=active.terms
            end
            if insert(offers,r) then notify("A",r.name.." offered to click. Open /zuber clickers to invite.") end
        elseif native and kind=="HC" then
            local sent=outgoing[key]
            if not sent or not Z.SamePeer(sent.addr,addr) or sent.expires<=GetTime() or not P.ValidOffer(f,sent.terms)
                or not canAnswer(key,addr) then return end
            local r=helper(key,addr,"card",120)
            r.id,r.terms=f[2],sent.terms
            if insert(cards,r) then notify("V",r.name.." sent terms. Review them in /zuber clickers.") end
        elseif native and (kind=="HA" or kind=="HP" or kind=="HX" or kind=="HR") then
            local card=cards[key]
            if kind=="HX" and #f==2 and card and Z.SamePeer(card.addr,addr) and card.id==f[2] then
                cards[key]=nil
                Z.Changed()
            end
            -- Only a withdrawal matching the private agreement ends the
            -- original offer. Reusing it would send a second game invite
            -- after the helper has already dismissed the terms.
            if P.Receive(f,addr,key) then invited[key],offers[key]=nil,nil end
        end
        return
    end
    if dist~="CHANNEL" then return end
    if kind=="W" or kind=="E" then
        if f[2]~=fac then return end
        local rows=kind=="W" and available or wanted
        if rows[key] and rows[key].addr==addr then rows[key]=nil Z.Changed() end
        return
    end
    local ask=kind=="A"
    if not ask and kind~="V" then return end
    if f[ask and 5 or 4]~=fac then return end
    local map=Z.Number(f[3],0,999999)
    local where=Z.Trim(f[2] or "")
    if not map or #where>32 or where=="" then return end
    local need=ask and Z.Number(f[4],1,2)
    local mins=ask and Z.Number(f[6],1,30)
    if ask and (not need or not mins) then return end
    local r=helper(key,addr,kind,ask and math.min(360,mins*60) or 360)
    r.native=native
    local place,_,category=Z.PlaceInfo(where)
    r.dest=category~="Other" and place or Z.MapName(map) or "Unknown zone"
    r.map,r.category,r.need,r.split=map,category,need,ask and share(f[7])
    if ask then r.terms=P.Terms(f[7]) end
    local rows=ask and wanted or available
    local old=rows[key]
    if native and old and old.addr==addr and old.map==map then old.native=true end
    insert(rows,r)
end

local function eligible(key,addr,now,grouped,member)
    local sent=outgoing[key]
    if Z.char.blocks[key] or Z.ride or Z.drive.active or crew or (active and active.role=="A") then return false end
    local match=sent and Z.SamePeer(sent.addr,addr) and sent.expires>now
    -- An actual party invitation can arrive before a crew invitation. An
    -- explicitly contacted Warlock in the group can still receive an answer.
    if grouped then return match and member(key) end
    return match or (active and active.role=="V" and active.expires>now)
end

canAnswer=function(key,addr)
    return eligible(key,addr,GetTime(),Z.Public(IsInGroup()),Z.GroupUnit)
end

-- Only a private, explicitly solicited helper invitation may become a card.
-- No service text, remote configuration, group commands or rosters are read.
function Z.ClickerInvite(body,addr,key)
    if key==Z.me or type(body)~="string" or #body>255 or body:find("[%c|]") then return end
    if body=="TL~1" or body=="TL~1~" then
        if cards[key] and not cards[key].terms and cards[key].addr==addr then cards[key]=nil Z.Changed() end
        if crew and not crew.terms and crew.addr==addr then
            crew=nil
            Z.Notify("Your clicker crew invitation ended.")
        end
    elseif body:match("^TO~1~[^~]*$") and body~="TO~1~raid" and canAnswer(key,addr) then
        local r=helper(key,addr,"card",300)
        if insert(cards,r) then
            notify("V",r.name.." invited you to help. Review the invitation in /zuber clickers.")
        end
    end
end

local function closePost(now)
    if not closing or now<closing.next then return end
    if now<closing.expires then
        for name in pairs(closing.channels) do
            if Z.Broadcast(closing.body,name) then closing.channels[name]=nil end
        end
    end
    if now>=closing.expires or not next(closing.channels) then
        closing=nil
    else
        closing.next=now+5
    end
end

function Z.StopClickers()
    -- An accepted crew lives only for this session. On logout, also tell
    -- the captain that the helper is leaving so a stale seat isn't held.
    if crew then
        local sent
        if crew.terms then sent=P.Leave() else sent=Z.CrewWhisper(crew.addr,"TL~1") end
        crew=nil
        Z.Changed()
        return true,sent and "Crew closed here. Your party stays unchanged."
            or "Crew closed here. Could not notify the Warlock."
    end
    if not active then return end
    local now=GetTime()
    local body=Z.Encode("H",active.role=="V" and "W" or "E",active.faction)
    closing={body=body,channels=active.channels,expires=now+45,next=now}
    active,offers=nil,{}
    for key,r in pairs(cards) do if not canAnswer(key,r.addr) then cards[key]=nil end end
    closePost(now)
    Z.Changed()
    return true
end

local function post(a,now,need)
    local packet
    if a.role=="V" then
        packet=Z.Encode("H","V",a.place,a.map,a.faction)
    else
        packet=Z.Encode("H","A",a.place,a.map,need,a.faction,math.ceil((a.expires-now)/60))
        if a.terms then packet=packet.."~"..a.terms.code end
    end
    local ok,err=Z.PublishListing(packet,a.channels)
    if not ok then a.next,nextPost=now+10,now+10 return nil,err end
    a.need=need
    a.next=now+300
    nextPost=now+61
    return true
end

function Z.StartClickers(role)
    if active or (role~="V" and role~="A") then return nil,"Stop your other listing first." end
    local now=GetTime()
    local err,need=reason(role)
    if err then return nil,err end
    if now<nextPost then return nil,"Post again in "..math.ceil(nextPost-now).."s." end
    if closing then return nil,"Finishing your previous listing. Try again shortly." end
    local map,place=location()
    if not place or place=="" or Z.myFaction=="" then return nil,"Waiting for your zone and faction." end
    local a={role=role,map=map,place=place,faction=Z.myFaction,expires=now+1800,channels={}}
    if role=="A" and rate>0 then
        a.terms=P.Terms("z"..rate.."x"..minutes..":"..Z.Id(8))
    end
    local ok,why=post(a,now,need)
    if not ok then return nil,why end
    active,mode,page=a,role,1
    Z.Changed()
    return true
end

function Z.ClickerTick(now)
    P.Tick(now)
    if crew and crew.pay and crew.pay.ended then
        crew=nil
        if Z.IsOpen() and W.view=="clickers" and not showPay then showPay,page=true,1 end
        Z.Notify("Your clicker shift ended. Check Crew pay for the estimate.")
        Z.Changed()
    end
    if closing then closePost(now) end
    if active then
        local map,place=location()
        local why,need=reason(active.role,Z.drive.active and Z.drive.crew or nil)
        if now>=active.expires or why or (map>0 and map~=active.map) or
            (place and place~=active.place) then
            Z.StopClickers()
            Z.Notify("Your clicker listing has closed.")
        elseif now>=active.next or need~=active.need and now>=nextPost then post(active,now,need) end
    end
    if now<nextPrune then return end
    nextPrune=now+5
    removeExpired(wanted,now)
    removeExpired(available,now)
    removeExpired(offers,now)
    removeExpired(cards,now)
    removeExpired(outgoing,now)
    removeExpired(invited,now)
end

local function isOpen(r)
    local d=Z.rows[r.key]
    return d and d.seen>=r.seen and Z.Visible(d) and Z.Available(d)
end

local function offer(r)
    if wanted[r.key]~=r or isOpen(r) then return nil,"This request has ended." end
    if active and active.role=="A" then return nil,"Stop recruiting before volunteering." end
    local err=reason("V")
    if err then return nil,err end
    local sent=outgoing[r.key]
    if sent and GetTime()-sent.seen<60 then return nil,"You just offered to help." end
    local body=Z.Encode("H","O",Z.myFaction)
    if r.terms then body=body.."~C1~"..r.terms.id end
    local ok,why=Z.Whisper(r.addr,body,r.terms~=nil or r.native)
    if not ok then return nil,why end
    sent=helper(r.key,r.addr,"sent",300)
    sent.terms=r.terms
    insert(outgoing,sent)
    return true,"Offer sent. Watch for an invitation or a whisper."
end

local function invite(r)
    if available[r.key]~=r and offers[r.key]~=r then return nil,"This helper is no longer listed." end
    local err,need=reason("A")
    if err then return nil,err end
    if Z.IsPassenger(r.key) then return nil,"This player is already a rider." end
    if active and active.role=="V" then return nil,"Stop volunteering before recruiting." end
    if InCombatLockdown() then return nil,"Invite this player after combat." end
    if Z.GroupUnit(r.key) then return nil,"Already in your group." end
    if r.terms and (not active or active.terms~=r.terms) then return nil,"These terms have expired." end
    if P.Pending(r.key) then return nil,"This crew agreement is still active." end
    if r.splitSent then return nil,"Ask the clicker for a fresh offer." end
    local pending=P.WaitingToJoin()
    for k,prior in pairs(invited) do
        if prior.expires>GetTime() and not P.Pending(k) and not Z.GroupUnit(k) then
            if k==r.key then return nil,"This invitation is still pending." end
            pending=pending+1
        end
    end
    if pending>=need then return nil,"Wait for your pending invitation." end
    if r.terms then
        local ok,why=P.Offer(r)
        if not ok then return nil,why end
    end
    local fn=C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit
    local ok,res=pcall(fn,r.name)
    if not ok or Z.Public(res)==false then
        if r.terms then P.Withdraw(r.key) end
        return nil,"Invitation failed. Check your party permissions."
    end
    invited[r.key]=helper(r.key,r.addr,"invite",60)
    if r.terms then
        -- Don't revive the same reply once its private review window closes.
        r.splitSent=true
        return true,"Terms sent. Check Crew pay for acceptance."
    end
    return true,"Party invite requested. Check your party roster."
end

local function answer(r,accept)
    if cards[r.key]~=r or not canAnswer(r.key,r.addr) then return nil,"This invitation has expired." end
    local ok,err
    if r.terms then ok,err=P.Answer(r,accept)
    else ok,err=Z.CrewWhisper(r.addr,accept and "TY~1~H" or "TN~1") end
    if not ok then return nil,err end
    cards[r.key],outgoing[r.key]=nil,nil
    if not accept then return true,"Invitation declined." end
    Z.StopClickers()
    crew,cards,outgoing=r,{},{}
    crew.accepted=GetTime()
    return true,"Crew accepted. Join the party through the normal game prompt."
end

local function action(r,decline)
    if not r then return nil,"Select a listing first." end
    if crew==r then
        if GetTime()-crew.accepted<.5 then return true end
        local ok,why=Z.StopClickers()
        if ok and r.pay then showPay,page=true,1 end
        return ok,why
    end
    if r.expires<=GetTime() or Z.char.blocks[r.key] then return nil,"This listing is no longer available." end
    if r.role=="card" then return answer(r,not decline) end
    if r.role=="A" then return offer(r) end
    return invite(r)
end

-- Read the roster at most once per draw, only for visible candidates.
-- Never retain it between draws or consult it when acting on a row.
local function displayRoster(recruit)
    local members={}
    if recruit then return members,Z.CrewSize(members) end
    local raid=IsInRaid and Z.Public(IsInRaid())
    local count=GetNumGroupMembers and Z.Public(GetNumGroupMembers()) or 0
    local prefix=raid and "raid" or "party"
    for i=1,math.min(raid and 40 or 4,raid and count or count-1) do
        local key=Z.UnitKey(prefix..i)
        if key and key~=Z.me then members[key]=true end
    end
    return members
end

local function earlier(a,b)
    if a.priority~=b.priority then return a.priority<b.priority end
    if a.seen~=b.seen then return a.seen>b.seen end
    return a.key<b.key
end

local function rowsForMode(map,now)
    if crew then return {crew} end
    local rows={}
    local requests=mode=="V"
    local first=requests and cards or offers
    local listings=requests and wanted or available
    if not next(first) and not next(listings) then return rows end
    local grouped=Z.Public(IsInGroup())
    local members,ready
    local function inGroup(key)
        if not requests and Z.IsPassenger(key) then return true end
        if not grouped then return end
        if not members then members,ready=displayRoster(not requests) end
        return members[key]
    end
    local seen={}
    for k,r in pairs(first) do
        if r.expires>now and not Z.char.blocks[k] and (not r.splitSent or P.Pending(k)) and
            ((requests and eligible(k,r.addr,now,grouped,inGroup)) or (not requests and not inGroup(k))) then
            rows[#rows+1]=r
            seen[k]=true
            r.priority=0
        end
    end
    for k,r in pairs(listings) do
        if r.expires>now and not seen[k] and not Z.char.blocks[k]
            and not (requests and isOpen(r)) and not inGroup(k) then
            rows[#rows+1]=r
            r.priority=map>0 and r.map==map and 1 or 2
        end
    end
    table.sort(rows,earlier)
    return rows,ready
end

local function result(ok,why)
    if why or not ok then W.Alert(why or "Please try again shortly.") end
    W.Draw()
end

function W.ClickerPage(delta)
    page=math.max(1,page+delta)
    W.Draw()
end

local function tab(role)
    if role==mode then return end
    mode,page=role,1
    W.Draw()
    W.FadeIn(panel.list)
end

local function togglePay()
    showPay,page=not showPay,1
    W.Draw()
    W.FadeIn(panel.list)
end

function W.OpenClickerShift(role)
    if role=="V" then mode="V" end
    fromDrive=nil
    showPay,page=false,1
    W.Show("clickers")
end

function W.OpenDriverCrew(pay,backToDrive)
    fromDrive=backToDrive
    mode=crew and "V" or active and active.role
        or (Z.Public(select(2,UnitClass("player")))=="WARLOCK" and "A" or "V")
    showPay,page=not not pay,1
    W.Show("clickers")
end

local function amount(value)
    return value>0 and Z.Cost(value) or "0c"
end

-- Rows are reused while offers arrive. A press belongs to the original
-- player and action, even if the button is relabeled before release.
local function bindPress(f,b)
    local click=b:GetScript("OnClick")
    b:SetScript("OnMouseDown",function(self)
        self.press={entry=f.entry,caption=self.label:GetText(),crew=crew,listing=active,
            mode=mode,pay=showPay,accepted=f.entry and f.entry.accepted,base=f.entry and f.entry.base}
    end)
    b:SetScript("OnClick",function(self,...)
        local down=self.press
        self.press=nil
        if not f.entry or not self:IsVisible() or not self:IsEnabled() then return end
        if down and (down.entry~=f.entry or down.caption~=self.label:GetText()
            or down.crew~=crew or down.listing~=active or down.mode~=mode
            or down.pay~=showPay or down.accepted~=f.entry.accepted or down.base~=f.entry.base) then
            return W.Alert("This crew offer changed. Check the name and terms before selecting again.")
        end
        return click(self,...)
    end)
end

local function buildRow(i)
    local f=W.Group(panel.list,0,(i-1)*72,752,66)
    pic(f,"Surface",0,0,752,66,nil,"BACKGROUND")
    f.scene=pic(f,"Grove",12,11,64,44)
    f.title=text(f,"",90,9,222,24,15,C.white,true)
    f.subtitle=text(f,"",90,33,222,22,13,C.muted)
    f.state=text(f,"",320,9,156,24,14,C.mint,true)
    f.note=text(f,"",320,33,156,22,12,C.soft)
    f.share=text(f,"",572,9,158,24,15,C.gold,true,"RIGHT")
    f.detail=text(f,"",478,33,252,22,12,C.soft,false,"RIGHT")
    f.chat=button(f,539,15,36,36,"","Message",function()
        -- The pay ledger can contain both roles, regardless of the current tab.
        local toWarlock=showPay and not f.entry.driver or f.entry.role=="A" or f.entry.role=="card"
        W.Chat(f.entry,Z.WhisperLine(toWarlock and "warlock" or "clicker",f.entry))
    end,"Icon")
    W.Tip(f.chat,"Open an editable whisper about location and payment.")
    f.decline=button(f,482,15,93,36,"Decline",nil,function() result(action(f.entry,true)) end)
    W.Paint(f.decline,false,C.red)
    f.go=button(f,587,15,147,36,"Offer help",nil,function() result(action(f.entry)) end,"Primary",13)
    W.Tip(f.go)
    f.withdraw=button(f,616,15,118,36,"Withdraw",nil,function()
        if P.Withdraw(f.entry.key,f.entry) then invited[f.entry.key],offers[f.entry.key]=nil,nil end
        W.Draw()
    end)
    W.Paint(f.withdraw,false,C.red)
    f.mark=button(f,311,4,151,30,"Mark settled","Check",function()
        if not P.Mark(f.entry) then return end
        result(true,f.entry.settled and "Marked settled for this session. No payment or message was sent."
            or "Private settlement note removed.")
    end)
    W.Tip(f.mark,"Toggle a private note after trading. This does not transfer money or notify anyone.")
    f.sync=button(f,311,35,151,27,"Sync final","Refresh",function()
        result(P.Sync(f.entry))
    end)
    W.Tip(f.sync,"Ask the original Warlock for a missing final estimate within three minutes of leaving.")
    bindPress(f,f.chat)
    bindPress(f,f.go)
    bindPress(f,f.decline)
    bindPress(f,f.withdraw)
    bindPress(f,f.mark)
    bindPress(f,f.sync)
    return f
end

local phases={
    confirm={"Confirming your split","Wait for the Warlock to acknowledge your acceptance.",C.lilac},
    retry={"No confirmation yet","Retry now. If there is no reply, whisper the Warlock.",C.gold},
    join={"Join your Warlock","Accept the party invite in game. Ask if you need another.",C.lilac},
    ready={"Your crew is together","Stay close. The clock starts when the Warlock goes live.",C.mint},
    group={"Check your group","Check the Warlock's connection and your party roster.",C.gold},
    live={"Ready to click","Stay near your Warlock and click each ritual portal in game.",C.mint},
    quiet={"No recent update","There may be no new fares. Sync once or whisper the Warlock.",C.gold},
}

-- Built once, only for a helper who has explicitly accepted a split.
local function buildShift()
    local s=W.Group(panel,24,175,752,384)
    panel.shift=s
    pic(s,"Surface",0,0,752,84,nil,"BACKGROUND")
    pic(s,"StampRuins",10,10,96,64)
    s.phase=text(s,"",117,12,439,30,18,C.mint,true)
    s.next=text(s,"",117,42,462,27,13,C.soft)
    s.sync=button(s,589,21,146,42,"Sync pay","Refresh",function() result(P.Sync(s.entry)) end)
    W.Tip(s.sync,"Request a private update from your Warlock. If it does not arrive, use Whisper.")
    bindPress(s,s.sync)
    pic(s,"Sheet",0,184,434,198,nil,"BACKGROUND")
    pic(s,"Clock",20,205,22,22,C.mint)
    text(s,"Shift clock",52,198,204,36,16,C.white,true)
    s.length=text(s,"",230,198,182,36,13,C.soft,false,"RIGHT")
    s.left=text(s,"",20,239,220,47,27,C.white,true)
    s.elapsed=text(s,"",212,244,200,40,14,C.mint,true,"RIGHT")
    s.bar=W.Meter(s,21,299,390,8)
    s.stamp=text(s,"",21,325,390,36,13,C.soft)
    pic(s,"Sheet",447,184,305,198,nil,"BACKGROUND")
    pic(s,"Mark",465,203,27,27)
    text(s,"Estimated share",502,198,236,36,16,C.white,true)
    s.amount=text(s,"",468,239,267,47,26,C.gold,true)
    s.fares=text(s,"",468,285,267,30,14,C.soft)
    s.rate=text(s,"",468,325,267,36,13,C.soft)
end

local function drawShift(r,now)
    if not panel.shift then buildShift() end
    local s=panel.shift
    s.entry=r
    local phase=P.Phase(r,now)
    local data=phases[phase]
    s.phase:SetText(data[1])
    s.phase:SetTextColor(unpack(data[3]))
    s.next:SetText(data[2])
    local delay=P.SyncDelay(r,now)
    s.sync.label:SetText(delay and delay>0 and ("Wait "..delay.."s") or r.seq==0 and "Retry" or "Sync pay")
    W.Paint(s.sync,phase=="quiet" or phase=="retry")
    W.Enable(s.sync,delay==0)
    local elapsed,left=P.Clock(r)
    s.length:SetText(r.minutes.." min agreed")
    s.left:SetText(r.started and P.Time(left).." left" or "Waiting")
    s.elapsed:SetText(r.started and P.Time(elapsed).." elapsed" or "Clock not started")
    W.Fill(s.bar,elapsed/(r.minutes*60),C.mint)
    s.stamp:SetText(phase=="join" and "Join within "..P.Time(math.max(0,math.ceil(r.acceptedAt+120-now)))
        or r.received and "Last driver update   /   "..Z.Age(now-r.received).." ago"
        or "Confirmation expires in "..math.max(0,math.ceil(r.acceptedAt+40-now)).."s")
    s.amount:SetText(amount(P.Amount(r)))
    s.fares:SetText(r.count..(r.count==1 and " paid fare" or " paid fares").."   /   "..amount(r.base))
    s.rate:SetText(r.rate.."% of base fares. Tips excluded.")
    s:Show()
end

function W.BuildClickers(root)
    panel=W.Group(root,0,0,800,616)
    W.clickers=panel
    panel:HookScript("OnHide",function() fromDrive=nil end)
    panel.title=text(panel,"Clickers",27,79,172,40,28,C.white,true)
    panel.back=button(panel,204,83,105,34,"Back","Prev",function()
        if showPay then togglePay() else W.Show(fromDrive and "drive" or nil) end
    end)
    panel.pay=button(panel,319,83,153,34,"Crew pay","Users",togglePay)
    W.Tip(panel.pay,"Review pending offers and private estimates for this session. Trade in game.")
    panel.subtitle=text(panel,"",28,123,470,30,14,C.soft)
    panel.volunteer=button(panel,25,182,143,36,"Volunteer","Users",function() tab("V") end)
    panel.recruit=button(panel,177,182,163,36,"Find clickers","Search",function() tab("A") end)
    panel.status=text(panel,"",347,182,216,36,13,C.mint,true,"RIGHT")
    panel.rate=button(panel,349,182,119,36,"Split off","Sort",function()
        rate=({[0]=20,[20]=25,[25]=30,[30]=10,[10]=15,[15]=0})[rate]
        W.Draw()
    end)
    W.Tip(panel.rate,"Choose a percentage per helper. Each gets a share of paid base fares. Tips stay with you.")
    panel.length=button(panel,477,182,93,36,"30 min","Clock",function()
        minutes=minutes%60+15
        W.Draw()
    end)
    W.Tip(panel.length,"Choose a shift length. Time starts when you are driving and the helper is in your group.")
    panel.post=button(panel,579,182,197,36,"I can click",nil,function(b)
        local down=b.down
        b.down=nil
        if down and down~=(active or mode) then return W.Draw() end
        if active then result(Z.StopClickers(),"Listing closed.")
        else result(Z.StartClickers(mode)) end
    end,"Primary",13)
    panel.post:HookScript("OnMouseDown",function(b) b.down=active or mode end)
    panel.post:HookScript("OnHide",function(b) b.down=nil end)
    W.Tip(panel.post)
    panel.totals=W.Group(panel,24,175,752,49)
    pic(panel.totals,"Surface",0,0,752,49,nil,"BACKGROUND")
    pic(panel.totals,"Users",17,13,23,23,C.mint)
    text(panel.totals,"For helpers",51,7,102,35,14,C.soft,true)
    panel.payout=text(panel.totals,"",154,7,187,35,16,C.gold,true)
    pic(panel.totals,"Mark",387,11,27,27)
    text(panel.totals,"As a helper",424,7,104,35,14,C.soft,true)
    panel.earned=text(panel.totals,"",535,7,202,35,16,C.gold,true)
    panel.label=text(panel,"",26,231,520,32,16,C.white,true)
    panel.prev=button(panel,629,231,32,32,"","Prev",function() W.ClickerPage(-1) end,"Icon")
    panel.next=button(panel,743,231,32,32,"","Next",function() W.ClickerPage(1) end,"Icon")
    panel.pages=text(panel,"",661,231,82,32,13,C.soft,true,"CENTER")
    panel.list=W.Group(panel,24,276,752,282)
    panel.rows={}
    for i=1,4 do panel.rows[i]=buildRow(i) end
    panel.empty=W.Group(panel.list,0,0,752,282)
    pic(panel.empty,"Sheet",0,0,752,282,nil,"BACKGROUND")
    pic(panel.empty,"Users",347,59,58,58,C.mint)
    panel.empty.title=text(panel.empty,"",20,128,712,31,18,C.white,true,"CENTER")
    panel.empty.body=text(panel.empty,"",20,165,712,30,14,C.soft,false,"CENTER")
end

local function drawRow(f,r,now,unavailable)
    f:SetShown(r~=nil)
    f.entry=r
    if not r then return end
    if f.payLayout~=showPay then
        f.payLayout=showPay
        f.chat:ClearAllPoints()
        f.chat:SetPoint("TOPLEFT",f,"TOPLEFT",showPay and 477 or 539,-15)
    end
    f.share:SetShown(showPay and r.accepted or false)
    f.detail:SetShown(showPay and r.accepted or false)
    f.withdraw:SetShown(showPay and not r.accepted)
    f.go:SetShown(not showPay)
    local mark=showPay and r.ended and not r.hold and P.Amount(r)>0
    local delay=showPay and r.ended and P.SyncDelay(r,now)
    f.state:SetShown(not mark)
    f.mark:SetShown(mark or false)
    f.note:SetShown(not delay)
    f.sync:SetShown(delay and true or false)
    if showPay then
        if mark then
            f.mark.label:SetText(r.settled and "Settled" or "Mark settled")
            W.Paint(f.mark,r.settled)
        end
        if delay then
            f.sync.label:SetText(delay==0 and "Sync final" or "Wait "..delay.."s")
            W.Enable(f.sync,delay==0)
        end
        local left=r.started and math.max(0,math.ceil((r.started+60*r.minutes-GetServerTime())/60))
        f.scene:SetTexture(W.art..(r.driver and "Grove" or "Ruins"))
        f.title:SetText(r.name)
        local provisional=r.ended and not r.driver and not r.final
        f.subtitle:SetText((r.driver and "Helper" or "Driver").."   /   "..r.rate.."%   /   "
            ..(provisional and "Last known" or r.minutes.." min"))
        f.state:SetText(r.hold and "Checking trade" or r.ended and ((r.driver or r.final) and "Shift ended" or "Last update")
            or not r.accepted and "Offer sent" or not r.driver and r.seq==0 and "Confirming"
            or r.missing and "Party change" or left and "On shift" or r.joined and "In party" or "Awaiting party")
        f.state:SetTextColor(unpack(r.ended and C.muted or r.started and C.mint or C.lilac))
        f.note:SetText(mark and (r.settled and "Private note" or "Trade in game")
            or r.ended and Z.Age(now-r.ended).." ago"
            or left and left.." min left" or not r.accepted and "Awaiting answer" or "Waiting to start")
        f.share:SetText(amount(P.Amount(r)))
        f.detail:SetText(r.count..(r.count==1 and " fare" or " fares").."   /   "..amount(r.base))
        f.decline:Hide()
        f.chat:Show()
        return
    end
    local card=r.role=="card" and crew~=r
    local ask=r.role=="A"
    local offered=ask and outgoing[r.key] and now-outgoing[r.key].seen<60
    local waiting=not ask and (P.Pending(r.key) or invited[r.key] and invited[r.key].expires>now)
    local why=not card and not crew and unavailable
    if not card and active and active.role~=mode then why="Stop your current listing first." end
    f.scene:SetTexture(W.art..(r.dest and W.Scene(r) or "Town"))
    f.title:SetText(r.name)
    f.subtitle:SetText(crew and r.pay and "Your Warlock"
        or r.dest or (crew and "Your Warlock" or card and "Crew invitation" or "Offered to help"))
    f.state:SetText(crew and (Z.GroupUnit(r.key) and "In your group" or "Awaiting party") or
        card and "Join crew?" or ask and (r.need==1 and "1 clicker needed" or "2 clickers needed")
        or r.role=="O" and "Direct offer" or r.priority==1 and "In your zone" or "Available")
    f.state:SetTextColor(unpack((card or r.role=="O") and C.lilac or C.mint))
    f.note:SetText(r.terms and P.Label(r.terms) or crew and "Click portals in game"
        or active and active.terms and "Discuss by whisper" or r.split or Z.Age(now-r.seen).." ago")
    f.decline:SetShown(card)
    f.chat:SetShown(not card)
    f.go.style=crew and "Button" or "Primary"
    f.go.label:SetText(crew and "Leave crew" or card and "Accept" or ask and (offered and "Offered" or "Offer help")
        or waiting and "Invited" or r.terms and "Invite + terms" or "Invite")
    f.go.tip=why or crew and "Tell the Warlock you are leaving. Your party stays unchanged."
        or r.terms and card and "Accept this share of paid base fares. Tips excluded. Join their group separately and trade in game."
        or r.terms and ask and "Offer to help. Review the exact split and duration before you accept."
        or r.terms and "Send a private offer and a party invitation. Check Crew pay for acceptance."
        or card and "Join as a helper until you leave or log out. Accept the game party invite separately."
        or ask and "Send this Warlock a private offer. Any advertised split is a suggestion."
        or "Send this player a party invitation."
    W.Paint(f.go,false,crew and C.red or nil)
    W.Enable(f.go,crew or (not why and not waiting and not offered))
end

function W.DrawClickers()
    local now=GetTime()
    local choose=mode=="V"
    local terms=not choose and not crew and not showPay
    local shift=not showPay and crew and crew.pay
    local map,place=location()
    local items,ready,why
    if showPay then items=P.Records()
    else
        items,ready=rowsForMode(map,now)
        local err,_,size=reason(mode,ready)
        why,ready=err,size
    end
    local pages=math.max(1,math.ceil(#items/4))
    page=math.min(page,pages)
    local drive=fromDrive or Z.drive.active
    local full=terms and ready==3
    local wait=not active and not why and now<nextPost and math.ceil(nextPost-now)
    panel.title:SetText(showPay and "Crew pay" or shift and "My shift" or "Clickers")
    panel.back:SetShown(not showPay)
    panel.back.label:SetText(drive and "Drive" or "Back")
    W.Paint(panel.back,drive and full)
    panel.pay.label:SetText(showPay and (crew and crew.pay and "My shift" or "Back to list") or "Crew pay")
    if shift then drawShift(shift,now)
    elseif panel.shift then panel.shift:Hide() end
    panel.totals:SetShown(showPay)
    if showPay then
        local payout,earned=0,0
        for _,r in ipairs(items) do
            if r.driver then payout=payout+P.Amount(r) else earned=earned+P.Amount(r) end
        end
        panel.payout:SetText(amount(payout))
        panel.earned:SetText(amount(earned))
    end
    panel.subtitle:SetText(showPay and "Private estimates for your current and last eight agreements."
        or shift and "Your Warlock reports paid fares. Settle by trade in game."
        or crew and "Meet your Warlock and click each ritual portal in game."
        or choose and items[1] and items[1].terms and "Splits are per helper. Tips stay with the Warlock."
        or choose and "Help a Warlock by clicking the ritual portal in game."
        or full and drive and (Z.drive.active and "Both helpers are nearby. Return to your queue." or "Both helpers are nearby. Return to Drive to go live.")
        or drive and ready and ((ready-1).." / 2 nearby    /    "..(Z.drive.short and "Requests paused until both are here."
            or Z.drive.active and "Early listing is on." or "Your spot and fare are saved in Drive."))
        or rate>0 and "Each helper gets a share of paid fares. You keep tips."
        or "Recruit helpers. Choose an optional split before posting.")
    panel.volunteer:SetShown(not showPay and not shift)
    panel.recruit:SetShown(not showPay and not shift)
    panel.status:SetShown(not showPay and not terms and not shift)
    panel.rate:SetShown(terms)
    panel.length:SetShown(terms)
    panel.rate.label:SetText(rate>0 and rate.."% each" or "Split off")
    panel.length.label:SetText(minutes.." min")
    W.Enable(panel.rate,not active)
    W.Enable(panel.length,not active and rate>0)
    W.Paint(panel.rate,rate>0)
    W.Paint(panel.volunteer,choose)
    W.Paint(panel.recruit,not choose)
    panel.volunteer.label:SetText(not choose and next(cards) and "Invitations" or "Volunteer")
    panel.recruit.label:SetText(choose and next(offers) and "View offers" or "Find clickers")
    W.Enable(panel.volunteer,not crew)
    W.Enable(panel.recruit,not crew)
    panel.status:SetText(active and ((active.role=="V" and "Available" or "Recruiting").."   /   "
        ..math.max(0,math.ceil((active.expires-now)/60)).." min") or place or "")
    panel.post:SetShown(not crew and not showPay)
    panel.post.style=active and "Button" or "Primary"
    panel.post.label:SetText(active and "Stop listing" or wait and ("Post in "..wait.."s")
        or choose and "I can click" or "Ask for clickers")
    panel.post.tip=active and "Remove your current listing." or why or "Share your zone for up to 30 minutes."
    W.Paint(panel.post,false,active and C.red or nil)
    W.Enable(panel.post,active or not why and not wait)
    panel.label:SetShown(not shift)
    panel.label:SetText(showPay and "This session" or crew and "Your crew" or (choose and "Warlocks recruiting" or "Available clickers").."  ("..#items..")")
    panel.prev:SetShown(pages>1)
    panel.next:SetShown(pages>1)
    panel.pages:SetShown(pages>1)
    panel.pages:SetText(page.."  /  "..pages)
    W.Enable(panel.prev,page>1)
    W.Enable(panel.next,page<pages)
    panel.empty:SetShown(#items==0)
    panel.empty.title:SetText(showPay and "No split offers yet" or choose and "No open calls yet"
        or full and "Your crew is ready" or active and active.role=="A" and "Waiting for helpers" or "No clickers listed yet")
    panel.empty.body:SetText(showPay and "Accept a split or invite a helper who replied to your split listing."
        or active and active.role~=mode and "Stop your current listing to switch roles."
        or active and "Your listing is live. New replies appear here automatically."
        or full and drive and (Z.drive.active and "Check Drive for requests and remaining Soul Shards." or "Review your fare in Drive and choose Go live.")
        or why or (choose and "Select I can click to let Warlocks know where you are." or "Ask for clickers to post your current zone."))
    for i,f in ipairs(panel.rows) do drawRow(f,items[(page-1)*4+i],now,why) end
    return showPay and "Trade in game. Settlement notes are private and last for this session."
        or shift and "Leaving or reloading ends your shift. You manage the party in game."
        or crew and "Leave crew ends this connection. Manage your party in game."
        or choose and next(cards) and "Accept terms and join the party separately. Tips excluded. Trade in game."
        or terms and rate>0 and "Only Invite + terms tracks a split. Agree by whisper for other helpers."
        or why or (active and "Stop listing at any time. Agree on payment by whisper."
            or "Posting shares your zone for up to 30 minutes.")
end
