-- No game traffic. Drive discovery through the actual UI and event handlers.
local M=dofile("tests/Client.lua")
local Z=M.load()
local W,n=Z.ui,0
local channel="WuberRideH"
local function check(ok,why)
    assert(ok,why)
    n=n+1
end
local function packet(who,msg,public)
    local route=public and channel or nil
    M.event("CHAT_MSG_ADDON","WUBER",msg,route and "CHANNEL" or "WHISPER",who,nil,nil,M.channels[route],route)
end
local function ad(who,place,public,world,state,seats,order)
    local f={place,1458,400,500,12000,"",state or "open",3,seats or 14,"H","2.9.33"}
    f[26],f[32]=order,world or "F6923"
    packet(who,Z.Encode("D",unpack(f,1,32)),public)
    return Z.rows[Z.Key(who)]
end
local function queries()
    local t={}
    for _,p in ipairs(M.sent) do
        if p.distribution=="WHISPER" then t[#t+1]=p end
    end
    return t
end
local function status(label,severity)
    local text,detail,level=Z.DiscoveryHealth()
    return text==label and #detail>10 and level==severity
end

M.realm,M.faction="","Horde"
M.login()
check(status("Joining","wait"),"connecting at login")
M.combat=true
check(status("Waiting","wait"),"combat explains delay")
M.combat=false
Z.net.full=true
check(status("Blocked","warn"),"free a channel")
Z.net.full=nil
M.advance(15)
check(status("Realm?","warn"),"late realm remains unknown")
W.Show("find")
check(Z.Watch("Undercity"),"watch while resolving realm")
M.realm="CAMWOW US1 Realm 1 PvE"
M.advance(1)
check(Z.World()=="F" and status("Looking","wait") and Z.net.watch.world=="F" and Z.net.searching.world=="F",
    "auto detection updates the opening search and watch after login")
Z.StopWatch()
Z.char.world=2
check(status("Realm?","warn") and Z.World()=="A","explain manual override without changing it")
Z.char.world=1
local sender=C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage=nil
check(status("Offline","warn"),"messaging unavailable")
C_ChatInfo.SendAddonMessage=sender
M.advance(2)
check(#M.sent==3 and M.sent[2].target==M.channels.ZuberH and M.sent[3].target==M.channels.WuberLiftH,
    "empty board checks native and secondary channels within three seconds")

-- The initial lookup is active. A short card selection must leave it intact.
local source="First Leaf"
ad(source,"Orgrimmar",true)
M.advance(2)
check(status("Live","ok") and not Z.net.searching,"a local opening ends recovery")
local broad=Z.net.lookup
check(broad and #queries()==1 and queries()[1].target==source,"general lookup reached a useful source")
W.SelectSpot("Orgrimmar",true,true)
local pending=Z.net.scan
check(pending and pending.automatic and pending.pending and W.saved and W.ready,"automatic scan preserves filters")
packet(source,"M~1~1~s~Orgrimmar;Undercity~~Far Tree:o:5000:0:1~Cloud Fall:o:5000:1:1:2")
W.SelectSpot(nil)
check(Z.net.lookup==broad and broad.found==2 and not Z.net.scan,"in-flight general replies survive a cancelled selection")
W.SelectSpot("Ironforge")
M.advance(.1)
W.SelectSpot("Undercity")
M.advance(.5)
check(#queries()==1,"rapid switches send nothing")
M.advance(.5)
local q=queries()
check(#q==2 and q[2].target=="Cloud Fall" and not Z.rows["cloud fall"],"fresh exact lead gets immediate private verification")
check(not Z.net.lookup and not Z.net.scan.leads["far tree"] and not Z.net.scan.pending,"only a location match carries over")
packet(source,"M~1~1~s~Undercity~~Late Name:o:5000:1:1")
check(not Z.net.scan.leads["late name"],"old lookup cannot append names to a new scan")
local current=ad("Cloud Fall","Undercity",false,"F6923","open",nil,40)
M.advance(2)
check(Z.ListingHealth(current)=="direct" and #queries()==2,"fresh response is not probed or relayed again")
W.SelectSpot("Ironforge")
W.window:Hide()
local sent=#M.sent
M.advance(12)
check(#M.sent==sent and not Z.net.scan and not Z.net.lookup,"closing during debounce cancels it")

-- Only a recent, first-hand timeout can be checked once when the spot
-- remains empty. A close (including a late close), pause or full crew wins.
ad("Wrong Realm","Undercity",false,"G6924")
ad("Other Spot","Ironforge")
ad("Public Only","Undercity",true)
ad("No Seats","Undercity",false,nil,"open",0)
ad("Full Line","Undercity",false,nil,"busy")
ad("On Break","Undercity",false,nil,"paused")
ad("Closed Driver","Undercity")
packet("Closed Driver","X~1")
ad("Closed Later","Undercity",false,nil,"open",nil,45)
local survivor="Morning Grove"
ad(survivor,"Undercity")
M.advance(666)
packet("Closed Later","X~1")
packet("Cloud Fall","X~1")
check(#Z.List()==0,"expired direct offers are not visible")
W.Show("find")
W.Scan("UC")
M.advance(7)
check(#queries()==2,"new discovery gets the first chance")
M.advance(2)
q=queries()
check(#q==3 and q[3].target==survivor and not q[3].text:find("Undercity"),"one prior direct offer checked for current availability")
check(#Z.List()==0 and not Z.ride,"checking a driver never restores an old price")
W.window:Hide()
M.advance(62)
W.Show("find")
W.Scan("UC")
M.advance(12)
check(#queries()==3,"a consumed lead is not contacted again")
local active=ad(survivor,"Undercity",false)
check(active and Z.ListingHealth(active)=="direct","only the driver can restore the listing")
W.window:Hide()
M.advance(46)
check(Z.CheckListing(active,true) and Z.ListingHealth(active)=="checking","manual recheck")
M.advance(9)
check(Z.ListingHealth(active)=="stale","newer unanswered check overrides an old direct response")
Z.NoteContact(active)
ad(survivor.."-CAMWOWUS1Realm1PvE","Undercity",true)
M.event("CHAT_MSG_SYSTEM","No player named 'Morning Grove' is currently playing.")
check(not Z.rows["morning grove"],"late suffix in public listing cannot cancel an exact offline report")
check(not ad(survivor.."-CAMWOWUS1Realm1PvE","Undercity",true),"alias of an unreachable driver stays offline")
check(ad(survivor.."-CAMWOWUS1Realm1PvE","Undercity",false),"direct answer clears unreachable status")
M.advance(122)
Z.db.freshOnly=true
W.Show("find")
W.Scan("UC")
local before=#queries()
M.advance(9)
check(#queries()==before+1 and #Z.List()==0,"a hidden old direct offer can be rechecked without relaxing freshness")
ad(survivor,"Undercity",false)
check(#Z.List()==1 and Z.db.freshOnly,"a fresh direct offer clears the freshness threshold")
check(not Z.ride and #M.chat==0 and #M.invites==0,"scanning has no visible side effects")
print(("Passed %d automatic discovery and channel diagnostics checks under %s"):format(n,_VERSION))
