-- Exercise the real review and booking buttons. The addon protocol, private
-- driver whisper and nearby public message have separate consent and outcomes.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
local addr,target="River Stone-CAMWOW1","River-Stone-CAMWOW1"
local checks=0
local function check(ok,what)
    assert(ok,what)
    checks=checks+1
end
ZuberDB={setupDone=true,shoutouts=true} -- 3.3.0 offered a manual button only
M.login()
M.advance(15)

local function advertise(price)
    local body="D~1~#01~1458~485~560~"..(price or 15000).."~~open~3~2~A"
    M.event("CHAT_MSG_ADDON","WUBER",body,"WHISPER",addr)
end
local function review()
    local count=#M.chat
    if Z.ride then Z.Cancel() end
    M.group={}
    M.advance(6)
    advertise()
    W.Show("find")
    W.rows[1].book:Click()
    M.advance(3)
    assert(W.view=="trip" and W.quote.addr==addr and W.trip.book:IsEnabled())
    assert(#M.chat==count,"cancellation and review must not send visible chat")
    M.chat={}
end
local function book()
    local b=W.trip.book
    b:GetScript("OnMouseDown")(b,"LeftButton")
    b:Click()
end
local function echo(line)
    M.event("CHAT_MSG_SAY",line,M.player,"","","","","",0,0,"",1,UnitGUID("player"))
end
local function preview()
    local group=W.trip.shoutPreview
    assert(group:IsVisible() and group.skip:IsVisible())
    local line=group.line:GetText()
    assert(line:find("Undercity",1,true) and W.trip.book.tip:find(line,1,true))
    return line
end
local function exactly(whisper,say)
    for _,m in ipairs(M.chat) do
        if m.distribution=="WHISPER" and m.target==target and m.text==whisper then
            whisper=nil
        elseif m.distribution=="SAY" and not m.target and m.text==say then
            say=nil
        else
            return false
        end
    end
    return not whisper and not say
end

check(Z.ShoutoutMode()=="manual","upgrades preserve manual consent")
review()
local request=Z.RequestLine(W.quote)
book()
check(Z.ride and exactly(request),"manual opt-in never posts at booking")
Z.Cancel()
M.chat={}
SlashCmdList.ZUBER("shoutouts request")
local p=W.shoutouts
check(p:IsVisible() and Z.char.shoutoutMode=="request" and Z.ShoutoutMode()=="request","character shortcut")
p.off:Click()
check(Z.ShoutoutMode()=="off","editor off")
p.manual:Click()
check(Z.ShoutoutMode()=="manual","editor manual")
p.request:Click()
p.input:SetText("Taking a Zuber to {stop}! 100% ready.",true)
p.save:Click()
p.only:Click()
check(Z.ShoutoutMode()=="request" and #M.chat==0,"editing and choosing a mode never posts")

review()
local t=W.trip
local custom="Taking a Zuber to Undercity! 100% ready."
check(preview()==custom and t.book.tip:find(request,1,true),"review shows both exact messages")
t.book:Click("RightButton")
check(not Z.ride and #M.chat==0,"right click never posts or books")
t.book:GetScript("OnMouseDown")(t.book,"LeftButton")
t.shoutPreview.skip:Click()
t.book:Click()
check(not Z.ride and #M.chat==0,"a changed shoutout choice cancels the pending button press")
t.shoutPreview.skip:Click()
check(preview()==custom,"including again keeps the same preview")
t.shoutPreview.skip:Click()
W.Draw()
book()
check(Z.ride and exactly(request) and not Z.ride.shouted and Z.ShoutoutCooldown()==0,"skip preserves driver whisper")
review()
check(preview()==custom,"skip is scoped to one review")
t.book:GetScript("OnMouseDown")(t.book,"LeftButton")
advertise(20000)
t.book:Click()
check(not Z.ride and #M.chat==0,"changed quote between press and release")
review()
M.sendResult=2
book()
M.sendResult=nil
check(not Z.ride and #M.chat==0 and Z.ShoutoutCooldown()==0,"failed request packet never posts")

-- Restrictions can begin after the quote has already been drawn.
review()
M.combat=true
W.Draw()
check(not t.book.shout and t.shoutPreview.line:GetText():find("combat") and not t.shoutPreview.skip:IsVisible(),
    "combat explains why the public preview is unavailable")
M.combat=false
W.Draw()
assert(preview()==custom)
C_ChatInfo.InChatMessagingLockdown=function() return true end
book()
C_ChatInfo.InChatMessagingLockdown=nil
check(Z.ride and Z.ride.draft==request and #M.chat==0 and not Z.ride.shouted,"chat lockdown keeps booking and private draft")
review()
assert(preview()==custom)
M.instance="party"
book()
M.instance=nil
check(Z.ride and exactly(request) and not Z.ride.shouted,"instance blocks only the public line")

review()
local send=C_ChatInfo.SendChatMessage
local attempts=0
C_ChatInfo.SendChatMessage=function(line,distribution,...)
    if distribution=="SAY" then attempts=attempts+1 return false end
    return send(line,distribution,...)
end
book()
M.advance(9)
C_ChatInfo.SendChatMessage=send
check(Z.ride and attempts==1 and exactly(request) and not Z.ride.shouted and Z.ShoutoutCooldown()==0,
    "rejected public chat never retries or repeats the whisper")

-- A protected call can report success by returning nothing at all.
review()
C_ChatInfo.SendChatMessage=function(line,distribution,...)
    if distribution=="SAY" then
        attempts=attempts+1
        M.event("ADDON_ACTION_BLOCKED","Zuber","C_ChatInfo.SendChatMessage()")
        return
    end
    return send(line,distribution,...)
end
book()
check(Z.ride and Z.ride.shoutWaiting and W.DrawTrip():find("Checking /say",1,true),"wait for actual confirmation")
M.advance(9)
C_ChatInfo.SendChatMessage=send
check(exactly(request) and attempts==2 and not Z.ride.shoutWaiting and not Z.ride.shouted and Z.ShoutoutCooldown()==0,
    "a silent block never claims success or retries the chat call")
SlashCmdList.ZUBER("say")
check(W.shoutCopy:IsVisible() and W.shoutCopy.input:GetText()=="/say "..custom,"copy after blocked request")
W.shoutCopy.close:Click()

review()
Z.rows[W.quote.key].reported=1
W.Draw()
book()
check(not Z.ride and #M.chat==0,"first low-rating click only asks for confirmation")
M.advance(1)
check(preview()==custom,"risk confirmation preserves the selected line")
book()
check(not Z.ride.shouted and Z.ShoutoutCooldown()==0 and exactly(request,custom),"an attempt is not delivery")
M.advance(.5)
echo(custom)
check(Z.ride and Z.ride.shouted and exactly(request,custom) and Z.ShoutoutCooldown()==900,
    "confirmation posts exactly the displayed public and private lines")
t.book:Click()
M.advance(9)
check(Z.ride and Z.ride.retried and exactly(request,custom),"double click and protocol retry stay silent")
Z.rows[W.quote.key].reported=nil
review()
check(Z.ShoutoutCooldown()>0,"cooldown survives changing rides")
check(not t.book.shout and t.shoutPreview.line:GetText():find("Available in") and not t.shoutPreview.skip:IsVisible(),
    "review explains the cooldown and never previews an unsendable line")
book()
check(Z.ride and not Z.ride.shouted and exactly(request),"second ride during cooldown keeps only the whisper")

Z.Cancel()
M.serverStart=M.serverStart+Z.ShoutoutCooldown()
SlashCmdList.ZUBER("shoutouts")
p.shuffle:Click()
Z.ToggleAutoWhisper("request")
IsInInstance=function() return nil,"none" end
review()
local shuffled=preview()
check(shuffled~=custom and not t.book.tip:find(request,1,true),"shuffle avoids the last post and honors private opt-out")
for i=1,8 do
    W.Draw()
    assert(preview()==shuffled,"redrawing the same quote rerolled the message")
end
check(#M.chat==0,"redrawing stays private")
advertise()
C_ChatInfo.SendChatMessage=function(line,distribution,...)
    if distribution=="SAY" then echo(line) end
    return send(line,distribution,...)
end
book()
C_ChatInfo.SendChatMessage=send
check(Z.ride and Z.ride.shouted and exactly(nil,shuffled),"public choice survives disabling the driver whisper")
check(W.DrawTrip():find("confirmed in /say",1,true) and not t.shoutPreview:IsShown(),"the waiting screen reports confirmation")
M.group={addr}
M.event("GROUP_ROSTER_UPDATE")
C_SummonInfo={GetSummonConfirmSummoner=function() return addr end,GetSummonConfirmTimeLeft=function() return 60 end}
M.event("CONFIRM_SUMMON")
M.advance(1)
check(Z.ride.summonAt and not Z.ride.shoutout and exactly(nil,shuffled),"game prompt never duplicates a booking post")
print(("Passed %d booking shoutout checks under %s"):format(checks,_VERSION))
