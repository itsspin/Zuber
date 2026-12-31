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
print(("Passed %d visible whisper checks under %s"):format(checks,_VERSION))
