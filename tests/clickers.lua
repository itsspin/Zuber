local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui
local count=0
local function check(ok,msg)
    assert(ok,msg)
    count=count+1
end
local function click(b)
    assert(b and b:IsVisible() and b:IsEnabled(),"expected visible control")
    b:Click()
end
local function msg(who,body,dist,prefix)
    local ch="WuberRideA"
    M.event("CHAT_MSG_ADDON",prefix or "WUBER",body,dist or "CHANNEL",who,nil,nil,M.channels[ch],ch)
end
local function crew(who,body) msg(who,body or "TO~1~Recruiting","WHISPER","WUBERT") end
local function sent(text)
    local n,last=0,nil
    for _,s in ipairs(M.sent) do
        if s.text==text then n,last=n+1,s end
    end
    return n,last
end
SlashCmdList.ZUBER("clickers")
local p=W.clickers
local first=p.rows[1]
local frames=#M.frames
check(p:IsVisible() and p.empty:IsVisible(),"empty helper board")
local who="Pearl Sky"
local ask="H~1~A~Ironforge~1455~2~A~30~c40"
M.class="MAGE"
crew(who)
msg(who,ask,"WHISPER")
msg("Horde Lock","H~1~A~Durotar~1411~1~H~12")
msg("Wide Crew","H~1~A~Durotar~1411~3~A~20~e")
msg("Broken","H~1~A~Durotar~1411~2~A~99")
msg("Blocked Sponsor","H~1~O~A","WHISPER")
Z.char.blocks["ignored player"]={}
msg("Ignored Player",ask)
msg(M.player,ask)
M.advance(2)
check(p.empty:IsVisible() and not next(Z.rows),"no solicitation, self, blocked or invalid packets")
msg(who,ask)
msg(who,"H~1~A~Crossroads~1413~1~A~5~e")
M.advance(2)
check(first.title:GetText()==who and first.subtitle:GetText()=="Ironforge","first verified name and location")
check(first.note:GetText()=="60% to clickers","combined suggested helper share")
click(first.go)
local n,last=sent("H~1~O~A")
check(n==1 and last.target==who and last.distribution=="WHISPER","offer targets a single Warlock")
check(not first.go:IsEnabled() and #M.invites==0 and not Z.ride,"offer never requests a ride")
crew("Other Sender")
msg(who,"TO~1~Other","CHANNEL","WUBERT")
crew(who,"TO~1~raid")
M.advance(2)
check(not first.decline:IsVisible(),"unrelated crew events ignored")
crew(who)
M.advance(2)
check(first.decline:IsVisible() and first.go.label:GetText()=="Accept","incoming crew card")
click(first.go)
local _,yes=sent("TY~1~H")
check(yes and yes.prefix=="WUBERT" and yes.target==who and first.go.label:GetText()=="Leave crew","volunteer acceptance")
check(#M.invites==0 and not p.post:IsVisible(),"no automatic party action")
crew("Wrong Person","TL~1")
M.advance(2)
check(first.go.label:GetText()=="Leave crew","crew removal is sender bound")
click(first.go)
check(sent("TL~1")==1 and p.post:IsVisible(),"explicit crew exit")
msg(who,"H~1~E~A")
M.advance(2)
check(p.empty:IsVisible(),"withdrawal")
click(p.post)
check(sent("H~1~V~Stormwind~1453~A")==2 and not next(Z.rows),"dual volunteer post separate from ride list")
crew("Young Sky")
M.advance(2)
click(first.decline)
check(sent("TN~1")==1 and p.empty:IsVisible(),"private crew decline")
M.group={"Warlock Leader"}
M.advance(2)
check(sent("H~1~W~A")==2 and not p.post:IsEnabled(),"party join withdraws both copies")
M.group={}
check(not Z.StartClickers("V"),"restart cooldown")
M.advance(62)
click(p.recruit)
check(not p.post:IsEnabled(),"only Warlocks recruit")
M.class="WARLOCK"
M.advance(3)
click(p.post)
check(sent("H~1~A~Stormwind~1453~2~A~30")==2,"recruit on both networks before going live")
msg("Nearby Person","H~1~V~Stormwind City~1453~A")
msg("Far Person","H~1~V~Ironforge~1455~A")
msg("Away Person","H~1~V~Orgrimmar~1454~H")
msg("Spam Person","H~1~O~A")
M.advance(2)
check(first.title:GetText()=="Nearby Person" and not p.rows[3]:IsVisible(),"nearby first, faction and route filtered")
msg("Far Person","H~1~O~A","WHISPER")
M.advance(2)
check(first.title:GetText()=="Far Person" and not p.rows[3]:IsVisible(),"direct offers prioritized without duplicates")
M.combat=true
click(first.go)
check(#M.invites==0,"no invite in combat")
M.combat=false
click(first.go)
check(M.invites[1]=="Far Person" and not first.go:IsEnabled(),"party invite requires a click")
M.group={"Far Person"}
M.advance(2)
click(first.go)
check(#M.invites==2 and M.invites[2]=="Nearby Person","group members leave the available list")
M.group[2]="Nearby Person"
M.advance(2)
check(sent("H~1~E~A")==2 and not p.post:IsEnabled(),"full crew closes recruitment on both networks")
M.group={}
msg("Nearby Person","H~1~W~A")
msg("Far Person","H~1~W~A")
M.advance(62)
check(p.empty:IsVisible(),"availability withdrawn")
click(p.volunteer)
for i=1,9 do msg("Name "..string.char(64+i),"H~1~A~Stormwind~1453~1~A~1~e") end
M.advance(2)
check(p.next:IsVisible() and p.pages:GetText()=="1  /  3","pagination")
click(p.next)
check(first.title:GetText()=="Name E","second page")
M.advance(60)
check(p.empty:IsVisible() and not p.next:IsVisible() and #M.frames==frames,"honor short lifetimes and pool rows")
click(p.post)
M.map=1455
M.advance(2)
check(sent("H~1~W~A")==4,"zone change ends stale advertising")
M.advance(62)
click(p.post)
click(p.back)
check(not p:IsVisible() and W.view=="find","Back to ride view")
W.window:Hide()
M.advance(1801)
check(sent("H~1~V~Ironforge~1455~A")==12 and sent("H~1~W~A")==6,"expire 30-minute session and cap announcements per network")
check(not Z.drive.active and not Z.ride and not next(Z.rows),"no passenger or driver state created")
W.Show("find")
click(W.tabs.clickers)
msg(who,ask)
M.advance(2)
click(first.go)
M.group={who}
crew(who)
M.advance(2)
check(first.go.label:GetText()=="Accept","matched private invitation can follow a party join")
click(first.go)
click(first.go)
check(first.go.label:GetText()=="Leave crew","guard accidental leave on double-click")
M.advance(2)
M.event("PLAYER_LOGOUT")
check(sent("TL~1")==2,"close crew participation on logout")
print(("Passed %d clicker checks under %s"):format(count,_VERSION))
