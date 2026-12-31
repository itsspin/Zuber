-- Regression for a populated board with only one busy Undercity driver.
-- All traffic is simulated. Replies use literal wire examples.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W,n=Z.ui,0
local function check(ok,why)
    assert(ok,why)
    n=n+1
end
M.faction,M.realm="Horde",""
UnitGUID=function() return "Player-6923-0000ABCD" end
M.login()
M.advance(15)
local a,b="WuberRideH","WuberLiftH"
local function receive(name,body,route)
    M.event("CHAT_MSG_ADDON","WUBER",body,route and "CHANNEL" or "WHISPER",name,nil,nil,M.channels[route],route)
end
local function ad(name,place,state,route,where,order)
    local fields={place,place=="Orgrimmar" and 1454 or 1458,410,545,10000,"",state or "open",3,20,"H","2.9.33"}
    fields[26],fields[32]=order,where or "F6796"
    receive(name,Z.Encode("D",unpack(fields,1,32)),route)
end
local function count(dist)
    local c=0
    for _,p in ipairs(M.sent) do if p.distribution==dist then c=c+1 end end
    return c
end
local function last() return M.sent[#M.sent] end
local function reply(name,rows,route)
    receive(name,"M~1~1~s~Undercity;Orgrimmar~~"..rows,route)
end
local one="Ash Willow"
ad(one,"#01","busy",a)
for i=1,16 do ad("Cloud "..string.char(64+i).."all","Orgrimmar","open",a) end
check(#Z.List()==17 and #Z.List("uc")==1,"initial set with one busy match")
W.Show("find")
check(#M.sent==1 and last().target==M.channels[a] and last().text:match("~%a%a%a%a~F6923$"),"quick request on the primary channel")
M.advance(6)
local shared="Q~1~~~~~~~Zuber-"..Z.VERSION.."~~F6923"
check(count("CHANNEL")==3 and Z.net.nativeQueries==1 and last().target==M.channels[b] and last().text==shared,"17 drivers do not prevent a native or public secondary search")
M.advance(16)
check(count("CHANNEL")==4 and last().target==M.channels[a] and last().text==shared,"busy board still gets full primary refresh")
local broad=count("WHISPER")
check(broad==2,"browsing checks two advertisers for leads even with a full board")
check(not M.channels.WuberNet and not Z.net.sweep,"no needless legacy join")
ad("Cloud Aall","Orgrimmar","open",b)
ad("Another Ember","Orgrimmar","open",b)
check(#Z.List()==18,"distinct advertisers merged across channels")
W.Show("settings")
W.options.world:Click()
check(W.options.auto:IsVisible(),"manual choice offers a shortcut back to auto")
W.options.auto:Click()
check(not W.options.auto:IsShown() and W.options.world.label:GetText()=="Auto / US PvE","restore detected realm")
W.options.whispers:Click()
check(Z.db.whispersOff and W.options.whispers.label:GetText()=="Off","visible whisper toggle")
W.options.whispers:Click()
check(not Z.db.whispersOff,"restore request and thanks")
W.Show("find")
W.search:SetText("Cloud Aall")
W.scan:Click()
check(not Z.net.scan and #M.sent==4+broad,"driver names and free text never leave search")
W.search:SetText("UC")
check(W.scan.label:GetText()=="Scan Undercity" and not Z.net.scan,"local alias matches without sending")
W.filters.saved:Click()
W.filters.ready:Click()
W.scan:Click()
check(Z.net.scan and W.spot=="Undercity" and W.search:GetText()=="Undercity" and not W.ready and not W.saved,"focused search clears restrictive filters")
check(W.scope:GetText():find("0 open") and W.scope:GetText():find("1 busy"),"busy counted separately")
check(last().target==one and last().text=="Q~1~~~~Undercity~s~~Zuber-"..Z.VERSION.."~~F6923","ask about one specific destination and recheck busy driver")
local lead="River Oak:o:5000:11:1"
reply("Stranger Vale",lead)
reply(one,lead,a)
reply(one,"Bad Oak:o:5000:999:1~Expensive Ash:o:100000000:0:1~Wrong Place:o:5000:9:1:2~Cold Tip:o:5000:5:0~"..lead)
local s=Z.net.scan
check(s.leads["river oak"] and not s.leads["river oak"].confirmed and not s.leads["bad oak"]
    and not s.leads["expensive ash"] and not s.leads["wrong place"] and not s.leads["cold tip"],"only fresh requested direct leads for the exact place")
reply(one,lead)
M.advance(2)
local two=last().target
check(two~=one and two~="River Oak" and s.sources==2 and not Z.rows["river oak"],"another source gets a chance before checking the lead")
reply(two,lead)
check(s.leads["river oak"].confirmed and not Z.rows["river oak"],"even two reports do not create a listing")
M.advance(2)
check(last().target=="River Oak" and last().text==shared and last().distribution=="WHISPER","corroborated leads get priority for a private check")
ad("River Oak","UC","open",nil,nil,12)
ad("Second Willow","Undercity","open",b)
ad("Far Away","Undercity","open",a,"G6924")
M.advance(.2)
check(#Z.List("uc")==3 and W.scope:GetText():find("2 open") and W.scope:GetText():find("1 busy"),"two additional real openings on the right realm")
check(W.rows[3].d.name==one and W.rows[1].d.dest=="Undercity" and W.rows[1].book.label:GetText()=="Review ride","open drivers before busy ones")
check(W.toast and W.toast:IsVisible() and W.toast.title:GetText()=="Undercity","alert the first time a driver opens")
check(not Z.ride and #M.chat==0 and #M.invites==0,"scan sends no visible chat, invites, or bookings")
M.advance(42)
check(not Z.net.scan and W.spot=="Undercity" and W.scan.label:GetText()=="Scan Undercity","45 second end retains the filter")
check(count("WHISPER")==broad+6 and s.sources==5 and s.checks==1,"bounded private queries")
M.advance(60)
check(count("CHANNEL")==4 and count("WHISPER")==broad+6,"idle board does not poll")
SlashCmdList.ZUBER("scan uc")
check(Z.net.scan and Z.net.scan.place=="Undercity","slash scan starts a focused check")
W.scan:Click()
check(not Z.net.scan and W.spot=="Undercity","stop keeps the filtered list")
local old=count("WHISPER")
M.advance(12)
check(count("WHISPER")==old,"stop cancels pending checks")
W.search:SetText("unde")
W.search:GetScript("OnEnterPressed")(W.search)
check(Z.net.scan and W.spot=="Undercity","Enter resolves a unique prefix")
W.search:SetText("ironforge")
check(not Z.net.scan and not W.spot,"editing search cancels the old scan")
M.advance(12)
W.scan:Click()
check(Z.net.scan and W.spot=="Ironforge" and not W.rows[1]:IsVisible(),"empty destination can be scanned")
W.window:Hide()
local total=#M.sent
M.advance(65)
check(not Z.net.scan and #M.sent==total,"hidden browser cancels scans")
W.Show("find")
SlashCmdList.ZUBER("scan UC")
W.rows[1].book:Click()
check(not Z.net.scan and not Z.ride,"selecting an offer stops the scan before booking")
check(not W.trip.book:IsEnabled() and W.trip.chat:IsEnabled(),"only manual contact until an older offer refreshes")
ad(W.quote.name,W.quote.wire,"open",nil,nil,13)
M.advance(.2)
check(W.trip.book:IsEnabled(),"fresh direct response enables booking")
W.trip.book:Click()
check(Z.ride and #M.chat==1,"the chosen driver alone receives the visible request")
local requests=count("CHANNEL")
M.advance(25)
check(count("CHANNEL")==requests and #M.chat==1,"no scan or duplicate whisper while awaiting a ride")
print(("Passed %d multi-channel and destination scan checks under %s"):format(n,_VERSION))
