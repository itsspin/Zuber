local M = dofile("tests/Client.lua")
local Z = M.load("Zuber")
M.login()
local W, checks = Z.ui, 0
local function check(value, reason)
    assert(value, reason)
    checks=checks+1
end
local addr = "River Stone-CAMWOW1"
local target = "River-Stone-CAMWOW1"
local request = "[Zuber] Hello! May I have a summon to Undercity for 1g 50s, please?"
local thanks = "[Zuber] Thank you for the summon. Safe travels!"
local function list(place, price)
    local body = "D~1~"..(place or "#01").."~1458~485~560~"..(price or 15000).."~~open~3~2~A"
    M.event("CHAT_MSG_ADDON","WUBER",body,"WHISPER",addr)
end
local function review(place)
    M.advance(6)
    list(place)
    W.Show("find")
    W.rows[1].book:Click()
    assert(W.quote and W.quote.addr==addr and W.view=="trip")
    M.advance(3)
end
local function receipt()
    M.advance(3)
    assert(Z.Complete(Z.ride, true))
    W.Show("trip")
end
local function sent(i,line)
    local m=M.chat[i]
    return m and m.target==target and m.distribution=="WHISPER" and m.language==nil and m.text==line
end
ChatFrame_OpenChat=function(line) M.draft=line end

review()
local t=W.trip
check(t.book.tip==request and #M.chat==0,"review previews the decoded destination without sending")
t.chat:Click()
check(M.draft=="/w "..target.." [Zuber] Hello! Are you available for a summon to Undercity for 1g 50s?"
    and #M.chat==0,"a manual request is a draft only")
list(nil,20000)
t.book:Click()
check(not Z.ride and #M.chat==0,"a changed quote cannot trigger a whisper")
review()
M.sendResult=2
t.book:Click()
check(not Z.ride and #M.chat==0,"a failed packet cannot trigger a whisper")
M.sendResult=nil
t.book:GetScript("OnEnter")(t.book)
check(GameTooltip:IsOwned(t.book) and GameTooltip.lines[1]==request,"tooltip shows the exact outgoing whisper")
t.book:Click()
local packet=M.sent[#M.sent]
check(Z.ride and packet.text:sub(1,4)=="R~1~" and packet.target==addr and sent(1,request),
    "booking uses the exact protocol address, visible chat keeps the surname and realm")
check(not GameTooltip:IsShown() and not t.book.tip,"the cancel control does not keep a request preview")
t.book:Click()
M.advance(9)
check(Z.ride.retried and #M.chat==1,"double click and automatic retry stay quiet")
receipt()
local star=t.stars[5]
star:GetScript("OnEnter")(star)
check(#M.chat==1 and W.DrawTrip():find(thanks,1,true) and not Z.summary.receipt.stars and not t.send,"rating preview stays quiet, no send button")
check(t.rating.caption:GetText():find("Click to send 5"),"hover explains the one-click rating")
star:GetScript("OnLeave")(star)
M.sendResult=2
star:Click()
check(not Z.summary.receipt.stars and #M.chat==1,"failed rating sends no thanks")
M.sendResult=nil
star:Click()
local ratings=#M.sent
star:Click()
t.stars[1]:Click()
check(#M.sent==ratings and M.sent[ratings].text=="T~1~"..Z.summary.trip.id.."~5","one rating packet on star click, even on double click")
check(Z.summary.receipt.stars==5 and #M.chat==2 and sent(2,thanks) and not t.thanks:IsShown(),
    "a successful rating thanks the driver only once")

review("Send gold to someone")
t.book:Click()
check(sent(3,"[Zuber] Hello! May I have a summon to your spot for 1g 50s, please?"),
    "custom advertisement text is never repeated in chat")
receipt()
t.skip:Click()
check(#M.chat==3,"skipping the rating sends nothing")
Z.db.whispersOff=true
review()
check(not t.book.tip and #M.chat==3,"opt-out suppresses the request preview")
t.book:Click()
receipt()
star:Click()
check(Z.summary.receipt.stars==5 and #M.chat==3,"opt-out keeps the protocol working without visible chat")
Z.db.whispersOff=nil

review()
M.combat=true
t.book:Click()
check(Z.ride and #M.chat==3 and Z.ride.draft==request,"combat preserves the booking with a draft")
M.combat=false
t.chat:Click()
check(M.draft=="/w "..target.." "..request and #M.chat==3,"manual fallback cannot transmit or rebook")
receipt()
local send=C_ChatInfo.SendChatMessage
C_ChatInfo.SendChatMessage=function() error("chat restricted") end
star:Click()
check(Z.summary.receipt.stars==5 and t.thanks:IsVisible(),"chat errors preserve the rating and offer a draft")
t.thanks:Click()
check(M.draft=="/w "..target.." "..thanks and #M.chat==3,"manual thanks draft only")
SendChatMessage, C_ChatInfo.SendChatMessage=send,nil
review()
Z.rows[W.quote.key].reported=1
t.book:Click()
check(not Z.ride and #M.chat==3,"risk confirmation comes before the whisper")
M.advance(1)
t.book:Click()
check(Z.ride and sent(4,request),"legacy chat API on a confirmed booking")
M.advance(2)
t.book:Click()
check(not Z.ride and #M.chat==4,"no chat on cancellation")
review()
M.chatResult=false
t.book:Click()
check(Z.ride and Z.ride.draft==request and #M.chat==5,"a rejected whisper never resends the booking")
receipt()
C_ChatInfo.SendChatMessage=function() return true, 8 end
star:Click()
check(t.thanks:IsVisible() and Z.summary.receipt.stars==5,"a numeric chat error cannot revoke a successful rating")
C_ChatInfo.SendChatMessage=send
C_ChatInfo.InChatMessagingLockdown=function() return true end
review()
t.book:Click()
check(Z.ride.draft==request and #M.chat==5,"respect the game's chat messaging lockdown")
receipt()
C_ChatInfo.InChatMessagingLockdown=function() return false end
M.chatResult=nil
star:Click()
check(sent(6,thanks),"a later click can thank the driver after lockdown")
check(not Z.ChatTarget({addr="Who\n/g bad"}) and not Z.ChatTarget({addr="|Hitem"}),"unsafe addresses cannot enter drafts")

-- A settings preview never sends chat or modifies a tracked booking.
W.Show("clickers")
W.tabs.settings:Click()
local packets,lines=#M.sent,#M.chat
W.options.editWhispers:Click()
local p=assert(W.whispers)
check(p:IsVisible() and p.current=="request" and p.input:GetText():find("{fare}",1,true),"editor starts at booking")
local frames=#M.frames
for id,spec in pairs(Z.whisperTemplates) do
    p.items[id]:Click()
    check(p.current==id and p.input:GetText()==spec[3] and not p.save:IsEnabled()
        and p.preview:GetText():sub(1,8)=="[Zuber] ","default "..id)
end
p.items.request:Click()
p.input:SetText("Hi ! {stop} for {fare}, please?",true)
p.input:SetCursorPosition(3)
p.fields.name:Click()
local value="Hi {name}! {stop} for {fare}, please?"
M.advance(4)
check(p.input:GetText()==value and p.input:HasFocus() and p.save:IsEnabled()
    and p.preview:GetText()=="[Zuber] Hi Hazel! Undercity for 1g 50s, please?","live preview and cursor insertion survive redraws")
p.items.thanks:Click()
check(p.items.request.dot:IsShown() and not p.input:HasFocus(),"pending text survives changing templates")
p.input:SetText("[Zuber] Thank you, {name}! 100% worth {fare}.",true)
p.save:Click()
p.items.request:Click()
check(p.input:GetText()==value and p.save:IsEnabled(),"return to draft")
p.input:GetScript("OnEnterPressed")(p.input)
check(not p.save:IsEnabled() and Z.db.whisperText.request==value,"enter saves without sending")
p.reset:Click()
check(p.input:GetText()~=value and Z.db.whisperText.request==value,"reset is staged")
p.undo:Click()
for _,bad in ipairs({"","   ","[Zuber]   ","/w Somebody hi","{driver}","{name","name}",
                      "line\n/g bad","|cffff0000hello","|Hitem:x|h|h",string.rep("é",103),string.rep("{stop}",4)}) do
    p.input:SetText(bad,true)
    check(not p.save:IsEnabled() and not Z.SaveWhisper("request",bad)
        and Z.db.whisperText.request==value,"reject invalid or unsafe template")
end
p.undo:Click()
p.items.warlock:Click()
check(not p.fields.fare:IsShown() and not p.fields.stop:IsShown() and not p.toggle:IsShown()
    and not Z.SaveWhisper("warlock","{fare}"),"crew never echo a passenger's fare")
p.back:Click()
W.options.back:Click()
check(W.view=="clickers" and #M.frames==frames and #M.chat==lines and #M.sent==packets,
    "private editing preserves navigation and creates no background traffic")
SlashCmdList.ZUBER("whispers")
check(W.view=="whispers" and p:IsVisible(),"direct shortcut")
check(Z.RequestLine({name="Lime Peel",dest="Pay me",price=0})=="[Zuber] Hi Lime! your spot for Free, please?",
    "safe destination and free fare substitutions")
check(Z.RequestLine({name="Lime Peel",dest="Blackrock Depths",door=true,price=12500})
    =="[Zuber] Hi Lime! BRD entrance for 1g 25s, please?","confirmed entrance takes precedence")
Z.db.whisperText.ask={bad=true}
check(Z.RequestLine({dest="Undercity",price=0},true)=="[Zuber] Hello! Are you available for a summon to Undercity?",
    "malformed stored data uses the original message")
assert(Z.SaveWhisper("ask","Hi {name}, is {stop} available?"))
review()
t.chat:Click()
check(M.draft=="/w "..target.." [Zuber] Hi River, is Undercity available?" and #M.chat==lines,"custom manual draft")
check(t.book.tip=="[Zuber] Hi River! Undercity for 1g 50s, please?","customized request preview")
t.book:Click()
check(sent(lines+1,"[Zuber] Hi River! Undercity for 1g 50s, please?"),"customized booking")
Z.ride.price=12000
receipt()
star:Click()
star:Click()
check(#M.chat==lines+2 and sent(lines+2,"[Zuber] Thank you, River! 100% worth 1g 20s."),
    "one thank you uses the final fare and a single tag")
SlashCmdList.ZUBER("whispers")
p.items.request:Click()
p.toggle:Click()
check(W.SettingLabel("whispers")=="Thanks only","individual request opt-out")
review()
t.book:Click()
check(Z.ride and #M.chat==lines+2,"request opt-out still books")
receipt()
star:Click()
check(#M.chat==lines+3 and Z.summary.receipt.stars==5,"rating still sends thanks")
SlashCmdList.ZUBER("whispers")
p.items.thanks:Click()
p.toggle:Click()
check(Z.db.whispersOff,"both automatic messages disabled")
p.items.request:Click()
p.toggle:Click()
check(W.SettingLabel("whispers")=="Request only","individual thank you opt-out")
review()
t.book:Click()
receipt()
star:Click()
check(#M.chat==lines+4 and Z.summary.receipt.stars==5 and sent(lines+4,"[Zuber] Hi River! Undercity for 1g 50s, please?"),
    "muted thanks preserves the rating")
local r={d=Z.summary.d,price=7500,changed=GetTime()-55,state="invited"}
for _,id in ipairs({"invite","queue","retry"}) do
    r.joined,r.noPrompt=id=="queue",id=="retry"
    assert(Z.SaveWhisper(id,id.." {stop} {fare}"))
    check(Z.CheckInLine(r)=="[Zuber] "..id.." Undercity 75s","custom check-in "..id)
end
SlashCmdList.ZUBER("whispers")
p.reset:Click()
p.save:Click()
check(Z.db.whisperText.request==nil and Z.RequestLine(Z.summary.d)==request,"restore default")
print(("Passed %d visible whisper checks under %s"):format(checks,_VERSION))
