local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack

-- Helper notices are short-lived and separate from passenger listings and fares.
local wanted,available,offers,cards={},{},{},{}
local outgoing,invited={},{}
local active,closing,crew
local nextPost,nextPrune,nextNotice=0,0,0
local panel,mode,page=nil,"V",1

local function location()
    local id=C_Map and C_Map.GetBestMapForUnit and Z.Public(C_Map.GetBestMapForUnit("player"))
    local place=Z.MapName(id) or (GetRealZoneText and Z.Public(GetRealZoneText()))
    if type(place)~="string" or #place>32 or place:find("[%c|~]") then place=nil end
    return id or 0,place
end

local function missing()
    return math.max(0,3-math.max(1,Z.Public(GetNumGroupMembers()) or 0))
end

local function reason(role)
    if Z.ride or Z.drive.active then return "Finish your ride or shift first." end
    if crew then return "Leave your current crew first." end
    if role=="V" then
        if Z.Public(IsInGroup()) then return "Leave your party before volunteering." end
    else
        if Z.Public(select(2,UnitClass("player")))~="WARLOCK" then return "Only Warlocks can recruit clickers." end
        if missing()==0 then return "Your group already has three or more players." end
        if Z.Public(IsInGroup()) and not Z.Public(UnitIsGroupLeader("player")) then return "Only the group leader can recruit." end
    end
    if IsInInstance and Z.Public(IsInInstance()) then return "Leave the instance before posting." end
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
    if not Z.IsOpen() or W.view~="clickers" then mode,page=role,1 end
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
            and active.expires>GetTime() and not reason("A") and not Z.GroupUnit(key) then
            local r=helper(key,addr,kind,300)
            if insert(offers,r) then notify("A",r.name.." offered to click. Open /zuber clickers to invite.") end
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
    local rows=ask and wanted or available
    local old=rows[key]
    if native and old and old.addr==addr and old.map==map then old.native=true end
    insert(rows,r)
end

local function canAnswer(key,addr)
    local now=GetTime()
    local sent=outgoing[key]
    if Z.char.blocks[key] or Z.ride or Z.drive.active or crew or (active and active.role=="A") then return false end
    local match=sent and sent.addr==addr and sent.expires>now
    -- An actual party invitation can arrive before a crew invitation. An
    -- explicitly contacted Warlock in the group can still receive an answer.
    if Z.Public(IsInGroup()) then return match and Z.GroupUnit(key) end
    return match or (active and active.role=="V" and active.expires>now)
end

-- Only a private, explicitly solicited helper invitation may become a card.
-- No service text, remote configuration, group commands or rosters are read.
function Z.ClickerInvite(body,addr,key)
    if key==Z.me or type(body)~="string" or #body>255 or body:find("[%c|]") then return end
    if body=="TL~1" or body=="TL~1~" then
        if cards[key] and cards[key].addr==addr then cards[key]=nil Z.Changed() end
        if crew and crew.addr==addr then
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
        local sent=Z.CrewWhisper(crew.addr,"TL~1")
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

local function post(a,now)
    local packet
    if a.role=="V" then
        packet=Z.Encode("H","V",a.place,a.map,a.faction)
    else
        -- Leave the optional payout field absent. Players agree in person.
        packet=Z.Encode("H","A",a.place,a.map,missing(),a.faction,math.ceil((a.expires-now)/60))
    end
    local ok,err=Z.PublishListing(packet,a.channels)
    if not ok then a.next=now+10 return nil,err end
    a.next=now+300
    nextPost=now+61
    return true
end

function Z.StartClickers(role)
    if active or (role~="V" and role~="A") then return nil,"Stop your other listing first." end
    local now=GetTime()
    local err=reason(role)
    if err then return nil,err end
    if now<nextPost then return nil,"Post again in "..math.ceil(nextPost-now).."s." end
    if closing then return nil,"Finishing your previous listing. Try again shortly." end
    local map,place=location()
    if not place or place=="" or Z.myFaction=="" then return nil,"Waiting for your zone and faction." end
    local a={role=role,map=map,place=place,faction=Z.myFaction,expires=now+1800,channels={}}
    local ok,why=post(a,now)
    if not ok then return nil,why end
    active,mode,page=a,role,1
    Z.Changed()
    return true
end

function Z.ClickerTick(now)
    if closing then closePost(now) end
    if active then
        local map,place=location()
        if now>=active.expires or reason(active.role) or (map>0 and map~=active.map) or
            (place and place~=active.place) then
            Z.StopClickers()
            Z.Notify("Your clicker listing has closed.")
        elseif now>=active.next then post(active,now) end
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
    local ok,why=Z.Whisper(r.addr,Z.Encode("H","O",Z.myFaction),r.native)
    if not ok then return nil,why end
    insert(outgoing,helper(r.key,r.addr,"sent",300))
    return true,"Offer sent. Watch for an invitation or a whisper."
end

local function invite(r)
    if available[r.key]~=r and offers[r.key]~=r then return nil,"This helper is no longer listed." end
    local err=reason("A")
    if err then return nil,err end
    if active and active.role=="V" then return nil,"Stop volunteering before recruiting." end
    if InCombatLockdown() then return nil,"Invite this player after combat." end
    if Z.GroupUnit(r.key) then return nil,"Already in your group." end
    local pending=0
    for k,prior in pairs(invited) do
        if prior.expires>GetTime() and not Z.GroupUnit(k) then
            if k==r.key then return nil,"This invitation is still pending." end
            pending=pending+1
        end
    end
    if pending>=missing() then return nil,"Wait for your pending invitation." end
    local fn=C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit
    local ok,res=pcall(fn,r.name)
    if not ok or Z.Public(res)==false then return nil,"Invitation failed. Check your party permissions." end
    invited[r.key]=helper(r.key,r.addr,"invite",60)
    return true,"Party invite requested. Check your party roster."
end

local function answer(r,accept)
    if cards[r.key]~=r or not canAnswer(r.key,r.addr) then return nil,"This invitation has expired." end
    local ok,err=Z.CrewWhisper(r.addr,accept and "TY~1~H" or "TN~1")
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
        return Z.StopClickers()
    end
    if r.expires<=GetTime() or Z.char.blocks[r.key] then return nil,"This listing is no longer available." end
    if r.role=="card" then return answer(r,not decline) end
    if r.role=="A" then return offer(r) end
    return invite(r)
end

local function rowsForMode()
    if crew then return {crew} end
    local rows={}
    local map=location()
    local now=GetTime()
    local requests=mode=="V"
    local first=requests and cards or offers
    local seen={}
    for k,r in pairs(first) do
        if r.expires>now and not Z.char.blocks[k] and
            ((requests and canAnswer(k,r.addr)) or (not requests and not Z.GroupUnit(k))) then
            rows[#rows+1]=r
            seen[k]=true
            r.priority=0
        end
    end
    for k,r in pairs(requests and wanted or available) do
        if r.expires>now and not seen[k] and not Z.char.blocks[k] and not Z.GroupUnit(k)
            and not (requests and isOpen(r)) then
            rows[#rows+1]=r
            r.priority=map>0 and r.map==map and 1 or 2
        end
    end
    table.sort(rows,function(a,b)
        if a.priority~=b.priority then return a.priority<b.priority end
        if a.seen~=b.seen then return a.seen>b.seen end
        return a.key<b.key
    end)
    return rows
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

local function buildRow(i)
    local f=W.Group(panel.list,0,(i-1)*72,752,66)
    pic(f,"Surface",0,0,752,66,nil,"BACKGROUND")
    f.scene=pic(f,"Grove",12,11,64,44)
    f.title=text(f,"",90,9,222,24,15,C.white,true)
    f.subtitle=text(f,"",90,33,222,22,13,C.muted)
    f.state=text(f,"",320,9,156,24,14,C.mint,true)
    f.note=text(f,"",320,33,156,22,12,C.soft)
    f.chat=button(f,539,15,36,36,"","Message",function() W.Chat(f.entry) end,"Icon")
    W.Tip(f.chat,"Whisper to discuss location and payment.")
    f.decline=button(f,482,15,93,36,"Decline",nil,function() result(action(f.entry,true)) end)
    W.Paint(f.decline,false,C.red)
    f.go=button(f,587,15,147,36,"Offer help",nil,function() result(action(f.entry)) end,"Primary",13)
    W.Tip(f.go)
    return f
end

function W.BuildClickers(root)
    panel=W.Group(root,0,0,800,616)
    W.clickers=panel
    text(panel,"Clickers",27,79,245,40,28,C.white,true)
    panel.back=button(panel,282,83,128,34,"Back","Prev",function() W.Show() end)
    panel.subtitle=text(panel,"",28,123,470,30,14,C.soft)
    panel.volunteer=button(panel,25,182,143,36,"Volunteer","Users",function() tab("V") end)
    panel.recruit=button(panel,177,182,163,36,"Find clickers","Search",function() tab("A") end)
    panel.status=text(panel,"",347,182,216,36,13,C.mint,true,"RIGHT")
    panel.post=button(panel,579,182,197,36,"I can click",nil,function()
        if active then result(Z.StopClickers(),"Listing closed.")
        else result(Z.StartClickers(mode)) end
    end,"Primary",13)
    W.Tip(panel.post)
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

local function drawRow(f,r,now)
    f:SetShown(r~=nil)
    f.entry=r
    if not r then return end
    local card=r.role=="card" and crew~=r
    local ask=r.role=="A"
    local offered=ask and outgoing[r.key] and now-outgoing[r.key].seen<60
    local waiting=not ask and invited[r.key] and invited[r.key].expires>now
    local why=not card and not crew and reason(mode)
    if not card and active and active.role~=mode then why="Stop your current listing first." end
    f.scene:SetTexture(W.art..(r.dest and W.Scene(r) or "Town"))
    f.title:SetText(r.name)
    f.subtitle:SetText(r.dest or (crew and "Your Warlock" or card and "Crew invitation" or "Offered to help"))
    f.state:SetText(crew and (Z.GroupUnit(r.key) and "In your group" or "Awaiting party") or
        card and "Join crew?" or ask and (r.need==1 and "1 clicker needed" or "2 clickers needed")
        or r.role=="O" and "Direct offer" or r.priority==1 and "In your zone" or "Available")
    f.state:SetTextColor(unpack((card or r.role=="O") and C.lilac or C.mint))
    f.note:SetText(crew and "Click portals in game" or r.split or Z.Age(now-r.seen).." ago")
    f.decline:SetShown(card)
    f.chat:SetShown(not card)
    f.go.style=crew and "Button" or "Primary"
    f.go.label:SetText(crew and "Leave crew" or card and "Accept" or ask and (offered and "Offered" or "Offer help")
        or waiting and "Invited" or "Invite")
    f.go.tip=why or crew and "Tell the Warlock you are leaving. Your party stays unchanged."
        or card and "Join as a helper until you leave or log out. Accept the game party invite separately."
        or ask and "Send this Warlock a private offer. Any advertised split is a suggestion."
        or "Send this player a party invitation."
    W.Paint(f.go,false,crew and C.red or nil)
    W.Enable(f.go,crew or (not why and not waiting and not offered))
end

function W.DrawClickers()
    local now=GetTime()
    local choose=mode=="V"
    local items=rowsForMode()
    local pages=math.max(1,math.ceil(#items/4))
    page=math.min(page,pages)
    local why=reason(mode)
    local _,place=location()
    panel.subtitle:SetText(crew and "Meet your Warlock and click each ritual portal in game."
        or choose and "Help a Warlock by clicking the ritual portal in game."
        or "Recruit two helpers before going live.")
    W.Paint(panel.volunteer,choose)
    W.Paint(panel.recruit,not choose)
    panel.volunteer.label:SetText(not choose and next(cards) and "Invitations" or "Volunteer")
    panel.recruit.label:SetText(choose and next(offers) and "View offers" or "Find clickers")
    W.Enable(panel.volunteer,not crew)
    W.Enable(panel.recruit,not crew)
    panel.status:SetText(active and ((active.role=="V" and "Available" or "Recruiting").."   /   "
        ..math.max(0,math.ceil((active.expires-now)/60)).." min") or place or "")
    panel.post:SetShown(not crew)
    panel.post.style=active and "Button" or "Primary"
    panel.post.label:SetText(active and "Stop listing" or choose and "I can click" or "Ask for clickers")
    panel.post.tip=active and "Remove your current listing." or why or "Share your zone for up to 30 minutes."
    W.Paint(panel.post,false,active and C.red or nil)
    W.Enable(panel.post,active or not why)
    panel.label:SetText(crew and "Your crew" or (choose and "Warlocks recruiting" or "Available clickers").."  ("..#items..")")
    panel.prev:SetShown(pages>1)
    panel.next:SetShown(pages>1)
    panel.pages:SetShown(pages>1)
    panel.pages:SetText(page.."  /  "..pages)
    W.Enable(panel.prev,page>1)
    W.Enable(panel.next,page<pages)
    panel.empty:SetShown(#items==0)
    panel.empty.title:SetText(choose and "No open calls yet" or "No clickers listed yet")
    panel.empty.body:SetText(active and active.role~=mode and "Stop your current listing to switch roles."
        or active and "Your listing is live. New replies appear here automatically."
        or why or (choose and "Select I can click to let Warlocks know where you are." or "Ask for clickers to post your current zone."))
    for i,f in ipairs(panel.rows) do drawRow(f,items[(page-1)*4+i],now) end
    return crew and "Leave crew ends this connection. Manage your party in game."
        or why or (active and "Stop listing at any time. Agree on payment by whisper."
            or "Posting shares your zone for up to 30 minutes.")
end
