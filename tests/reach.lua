-- Real addon event handlers driven only by the isolated test client.
local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
local n,channel,W=0,"WuberRideA",Z.ui
local function check(ok,why)
    assert(ok,why)
    n=n+1
end
local function ad(addr,order,direct,tag)
    local f={"Booty Bay",1434,423,501,15000,"","open",3,2,"A"}
    f[26],f[32]=order,tag
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("D",unpack(f,1,32)),direct and "WHISPER" or "CHANNEL",
        addr,nil,nil,M.channels[channel],channel)
    return Z.rows[Z.Key(addr)]
end
local function bounce(who)
    M.event("CHAT_MSG_SYSTEM","No player named '"..who.."' is currently playing.")
end

M.advance(2.5)
check(Z.net.ready>=1 and #M.sent==0,"passive discovery ready promptly")
check(Z.RealmTag()=="F7001" and Z.RealmMatches("F7010") and not Z.RealmMatches("B7050"),
    "matching worlds allow different nodes")
local server=Z.net.server
Z.net.server=nil
M.secret=UnitGUID("player")
check(not Z.RealmTag(),"restricted GUID is never parsed")
M.secret=nil
check(Z.RealmTag()=="F"..server,"server available later")
C_AddOns={IsAddOnLoaded=function(name) return name=="WuberHelper" end}
check(not Z.RideConflict(),"an unrelated helper does not trigger a conflict")
C_AddOns.IsAddOnLoaded=function(name) return name=="Wyft" end
check(Z.RideConflict(),"active alternative owner")
C_AddOns=nil
IsAddOnLoaded=function(name) return name=="Wuber" end
check(Z.RideConflict(),"legacy loader")
IsAddOnLoaded=nil
check(not Z.RideConflict(),"unknown loader")

W.Show("find")
local paints,draw=0,W.Draw
W.Draw=function(...) paints=paints+1 return draw(...) end
local name="Gray Willow-CAMWOWUS1Realm1PvE"
local d=ad(name,11,false,"F7001")
local other=ad("Other World",1,false,"B7033")
check(not Z.Visible(other) and Z.World()=="F","foreign ruleset claim never changes my world")
ad("Gray Willow-CAMWOWEU2Realm4PvP",13,false,"B7050")
check(Z.rows[d.key]==d and d.sameServer,"ignore conflicting world namesake")
check(Z.ListingHealth(d)=="recent","fresh public listing is not a direct confirmation")
M.advance(.15)
check(paints==1,"incoming batch redraws once in under a second")
W.Draw=draw
check(not Z.CheckListing(d),"new same-world listing needs no probe")
bounce("Gray-Willow")
check(Z.rows[d.key],"status unrelated to a recent contact is ignored")
W.window:Hide()
M.advance(65)
check(Z.CheckListing(d) and Z.ListingHealth(d)=="checking","opening older quote checks just its sender")
local packet=M.sent[#M.sent]
local kind,f=Z.Decode(packet.text)
check(packet.target==name and packet.distribution=="WHISPER" and kind=="Q" and f[9]=="F7001",
    "address retained and direct check scoped to our server")
check(not Z.CheckListing(d,true),"duplicate checks respect cooldown")
M.advance(8.1)
check(Z.ListingHealth(d)=="stale" and Z.Visible(d),"silence is not proof of logout")
check(not Z.Request(d) and not Z.ride,"an unanswered quote needs a fresh reply before booking")
ad(name,11,true,"F7001")
check(Z.ListingHealth(d)=="direct" and d.seen<10,"same-sequence reply verifies without changing listing age")
bounce("Gray-Willow")
check(Z.rows[d.key],"late error cannot remove directly reverified listing")
Z.NoteContact(d)
bounce("Gray-Willow-CAMWOWEU2Realm4PvP")
bounce("Gray-Willowz")
M.event("CHAT_MSG_SYSTEM","No player named 'Gray-Willow' is currently playing. extra")
check(Z.rows[d.key],"no fuzzy removal from unrelated names or partial lines")
M.secret="No player named 'Gray-Willow' is currently playing."
bounce("Gray-Willow")
M.secret=nil
check(Z.rows[d.key],"restricted system line ignored")
bounce("Gray-Willow")
check(not Z.rows[d.key] and Z.net.unreachable==1,"manual contact offline removes the exact listing")
check(not ad(name,12,false,"F7001"),"immediate stale rebroadcast held back")
d=ad(name,13,true,"F7001")
check(Z.ListingHealth(d)=="direct","fresh direct answer restores a reachable contact")
Z.NoteContact(d)
M.advance(31)
bounce("Gray Willow")
check(Z.rows[d.key],"contact window expires")
check(Z.Request(d),"start a real request")
local sent=#M.sent
ERR_CHAT_PLAYER_NOT_FOUND_S="Joueur [%1$s] introuvable !"
M.event("CHAT_MSG_SYSTEM","Joueur [Gray Willow] introuvable !")
check(not Z.ride and Z.summary and not Z.rows[d.key],"localized missing player ends an unconfirmed request")
M.advance(10)
check(#M.sent==sent,"offline request is never retried or cancelled over chat")
ERR_CHAT_PLAYER_NOT_FOUND_S=nil
d=ad(name,14,true,"F7001")
Z.NoteContact(d)
M.group={"Gray Willow"}
bounce("Gray-Willow")
check(Z.rows[d.key],"already grouped driver is not hidden")
M.group={}
local unknown=ad("Golden Sky",22,false)
check(Z.ListingHealth(unknown)=="unknown","unknown realm stays explicit")
M.advance(121)
check(Z.ListingHealth(unknown)=="stale","old silent listing ages out of fresh state")
local requests=0
for i=1,10 do
    local row=ad("Place "..string.char(64+i),31,false)
    if Z.CheckListing(row,true) then requests=requests+1 end
    M.advance(2)
end
check(requests==8,"bounded selected-driver probes")
M.advance(4)
local crew,missed=0,0
Z.ClickerInvite=function() crew=crew+1 end
Z.MissedSummon=function(id,addr) if id=="Ticket" and addr==name then missed=missed+1 end end
local function chat(prefix,body,dist)
    M.event("CHAT_MSG_ADDON",prefix,body,dist,name,nil,nil,M.channels[channel],channel)
end
chat("WUBERT","TO~1~Test","CHANNEL")
chat("WUBERT","TO~1~Test|h","WHISPER")
chat("WUBERT","TO~1~Test~more","WHISPER")
chat("WUBERT","TX~1~Test","WHISPER")
chat("WUBERT","TO~1~Test","WHISPER")
chat("WUBERT","TL~1","WHISPER")
check(crew==2,"crew protocol only permits direct invite or leave")
chat("WUBER","V~1~nosummon~Ticket","CHANNEL")
chat("WUBER","V~1~other~Ticket","WHISPER")
chat("WUBER","V~1~nosummon~Ticket","WHISPER")
check(missed==1,"missed summon is only routed privately")
print(("Passed %d listing refresh and reachability checks under %s"):format(n,_VERSION))
