-- Public chat must always be the result of an explicit, current rider choice.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
local callbacks,n,who,left={},0,"Azure Light",70
local function check(value,what)
    assert(value,what)
    n=n+1
end
local function noAnswer() error("The game owns both summon decisions.") end
C_SummonInfo={
    GetSummonConfirmSummoner=function() return who end,
    GetSummonConfirmTimeLeft=function() return left end,
    ConfirmSummon=noAnswer,
    CancelSummon=noAnswer,
}
function hooksecurefunc(obj,key,callback)
    if obj==C_SummonInfo then callbacks[key]=callback end
end
ZuberDB={setupDone=true}
M.login()
M.advance(15)
local function book()
    M.group={}
    M.advance(4)
    M.event("CHAT_MSG_ADDON","WUBER","D~1~Undercity~1458~500~520~15000~~open~3~2~A","WHISPER","Azure Light")
    assert(Z.Request(Z.rows["azure light"]))
    M.group={"Azure Light"}
    M.event("GROUP_ROSTER_UPDATE")
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("S",Z.ride.id,"portal"),"WHISPER","Azure Light")
end
local function show()
    M.event("CONFIRM_SUMMON")
    return W.toast.shout and W.toast.shout:IsVisible()
end
local function again()
    callbacks.CancelSummon()
    assert(show(),"expected a new offer")
end
check(not Z.db.shoutouts and not W.shoutouts,"opt-in and lazy UI")
book()
check(not show() and W.toast.basic:IsVisible() and not W.toast.shout,"unchanged default ready notice")
callbacks.CancelSummon()
W.Show("settings")
W.options.editShoutouts:Click()
local p=W.shoutouts
check(W.view=="shoutouts" and p.preview:GetText()=="My Zuber to Undercity is here!","private example")
p.toggle:Click()
check(Z.db.shoutouts and Z.AutoWhisper("request"),"independent switch")
for _,bad in ipairs({""," |Hitem:1|h","/say Hi","{name}","{stop} {stop}","Hi\nhi","{","Yo}","a\tb",string.rep("y",85)}) do
    check(not Z.CheckShoutout(bad),"invalid message accepted")
end
check(Z.ShoutoutLine("Zuber to {stop}!",{dest="Blackrock Depths",door=true})=="Zuber to BRD entrance!","confirmed door")
check(Z.ShoutoutLine("To {stop}!",{dest="|Hitem:111|h"})=="To a mystery stop!","never echoes unknown ad text")
p.input:SetText("{fare}",true)
check(not p.save:IsEnabled() and not p.only:IsEnabled(),"broken message cannot be selected")
p.items[2]:Click()
p.items[1]:Click()
check(p.input:GetText()=="{fare}" and p.items[1].dot:IsVisible(),"preserve draft across slots")
p.undo:Click()
check(not p.save:IsEnabled() and p.input:GetText()==Z.shoutoutDefaults[1],"discard edits")
p.input:SetText("100% Zuber to {stop}!",true)
p.save:Click()
p.only:Click()
check(Z.db.shoutoutSlot==1 and p.preview:GetText()=="100% Zuber to Undercity!","favorite and literal percent")
p.reset:Click()
check(p.save:IsEnabled() and Z.ShoutoutText(1)=="100% Zuber to {stop}!","reset requires saving")
p.undo:Click()
p.back:Click()
check(W.view=="settings" and W.options.shoutouts.label:GetText()=="On","return to settings")
SlashCmdList.ZUBER("shoutouts")
check(W.view=="shoutouts" and #M.chat==0 and not Z.ride.shoutout,"no advertisement from preview or driver status")
W.Show("trip")
who="Someone Else"
check(not show(),"unrelated summoner")
who="Azure Light"
M.combat=true
check(not show(),"combat")
callbacks.CancelSummon()
M.combat=false
M.instance="party"
check(not show(),"in an instance")
callbacks.CancelSummon()
M.instance=nil
C_ChatInfo.InChatMessagingLockdown=function() return true end
check(not show(),"chat restricted")
callbacks.CancelSummon()
C_ChatInfo.InChatMessagingLockdown=nil
left=nil
check(not show(),"timer unavailable")
M.advance(.5)
check(not W.toast.shout and W.toast.basic:IsVisible(),"missing timer keeps the standard notice")
callbacks.CancelSummon()
check(not show(),"delayed timer starts with the standard notice")
left=70
M.advance(.5)
check(W.toast.shout:IsVisible() and #M.chat==0,"the countdown can start just after the summon event")
callbacks.CancelSummon()
left=nil
check(not show(),"second delayed timer")
callbacks.CancelSummon()
left=70
M.advance(.5)
check(not W.toast.shout:IsVisible(),"the delayed check never reopens a declined prompt")
again()
local f=W.toast.shout
M.advance(5)
check(f:IsVisible() and f.preview:GetText()=="100% Zuber to Undercity!" and not W.toast.basic:IsVisible(),
    "keeps the full preview through normal toast expiry")
local original=f.token
show()
check(f.token==original,"duplicate game event leaves the original offer")
f.say:Click("RightButton")
check(f:IsVisible() and #M.chat==0,"ignore non-left clicks")
f.say:GetScript("OnMouseDown")(f.say,"LeftButton")
again()
f.say:Click()
check(#M.chat==0 and f:IsVisible() and f.token~=original,"mouse held across two prompts")
f.dismiss:Click()
f.say:Click()
check(not f:IsVisible() and Z.aura:IsVisible() and Z.ride.summonAt and not Z.ride.shoutout,"dismiss keeps the real prompt and aura")
again()
who="Different Name"
f.say:Click()
check(not f:IsVisible() and #M.chat==0,"summoner must still match at release")
who="Azure Light"
again()
left=0
f.say:Click()
check(not f:IsVisible() and #M.chat==0,"expired before the timer tick")
left=70
again()
M.combat=true
M.event("PLAYER_REGEN_DISABLED")
check(not f:IsVisible(),"combat interrupts a pending offer")
M.combat=false
again()
M.instance="raid"
M.advance(2)
check(not f:IsVisible(),"instance transition")
M.instance=nil
again()
W.ChangeSetting("shoutouts")
check(not f:IsVisible() and #M.chat==0,"opting out clears a pending offer")
W.ChangeSetting("shoutouts")
again()
W.Toast("Another notice","Check your ride.")
check(not f:IsVisible() and W.toast.basic:IsVisible() and W.toast:GetHeight()==68,"ordinary notice reclaims the toast")
again()
callbacks.ConfirmSummon()
f.say:Click()
check(Z.ride.acceptedSummon and not f:IsVisible() and #M.chat==0,"normal acceptance never posts")
Z.Cancel()
book()
check(not f:IsVisible() and #M.chat==0,"remote portal update alone is insufficient")
assert(show())
M.chatResult=false
f.say:Click()
M.advance(5)
check(#M.chat==1 and not Z.ride.shouted and Z.ShoutoutCooldown()==0 and not f:IsVisible(),"failed send never retries")
M.chatResult=nil
again()
f.say:Click()
f.say:Click()
local sent=M.chat[2]
check(#M.chat==2 and sent.distribution=="SAY" and sent.text=="100% Zuber to Undercity!" and not sent.target,
    "one click sends exactly the displayed line to nearby players once")
check(Z.ride.shouted and Z.ride.summonAt and not Z.ride.acceptedSummon and Z.aura:IsVisible(),"posting leaves summon open")
Z.SaveRide()
check(Z.char.resume.shouted and Z.ShoutoutCooldown()==900,"save the trip marker and cooldown")
Z.Cancel()
book()
check(not show() and Z.ShoutoutCooldown()>0,"second ride suppressed")
callbacks.CancelSummon()
M.serverStart=M.serverStart+Z.ShoutoutCooldown()-1
check(not show(),"still suppressed one second before cooldown ends")
callbacks.CancelSummon()
M.serverStart=M.serverStart+1
p.shuffle:Click()
check(show() and not Z.db.shoutoutSlot and f.token.slot~=1,"shuffle avoids the last posted slot")
local line=f.preview:GetText()
f.say:Click()
check(#M.chat==3 and M.chat[3].text==line and M.chat[3].distribution=="SAY","shuffle does not reroll on click")
callbacks.CancelSummon()
M.serverStart=M.serverStart+900
check(not show() and #M.chat==3,"one post per ride even after a long delay")
print(("Passed %d nearby shoutout checks under %s"):format(n,_VERSION))
