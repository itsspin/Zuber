-- Rider-side regressions from a real invitation followed by loss of the group.
local M=dofile("tests/Client.lua")
local Z=M.load()
local confirmed
C_SummonInfo={
    ConfirmSummon=function() error("Do not confirm a summon in an addon") end,
    GetSummonConfirmSummoner=function() return M.who end,
}
function hooksecurefunc(obj,key,fn)
    if obj==C_SummonInfo and key=="ConfirmSummon" then confirmed=fn end
end
M.login()
M.advance(10)
local W,checks=Z.ui,0
local function check(value,why)
    assert(value,why)
    checks=checks+1
end
local function click(b)
    assert(b:IsVisible() and b:IsEnabled(),"hidden or disabled")
    b:Click()
end
local function send(name,kind,...)
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode(kind,...),"WHISPER",name)
end
local function ad(name,place,cost,queue)
    local args={place,1455,520,640,cost,"","open",3,37,"A","2.9.33","",queue or 0}
    args[29]="F"
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("D",unpack(args,1,29)),"CHANNEL",
        name,nil,nil,M.channels.WuberRideA,"WuberRideA")
end
local function sent(kind)
    local n,body=0,nil
    for _,p in ipairs(M.sent) do
        if p.text:sub(1,3)==kind.."~1" then n=n+1 body=p.text end
    end
    return n,body
end
local a,b="Cloud Vale","Lark Steel"
W.Show("find")
ad(a,"Ironforge",20000)
ad(b,"Ironforge",15000)
ad("Sun Leaf","Stormwind",5000)
ad("River Rose","Gadgetzan",12000)
ad("Fern Vale","Booty Bay",10000)
M.advance(.2)
check(W.places[1].dest=="Ironforge" and W.places[1].detail:GetText():find("1g 50s"),"popular by active driver count, lowest advertised fare")
check(W.rows[1].d.name==b and W.rows[2].d.name==a,"popular groups first then fare")
click(W.filters.popular)
check(W.rows[1].d.name=="Sun Leaf","unweighted ordinary sorting")
click(W.filters.popular)
click(W.places[1])
check(W.spot=="Ironforge" and W.search:GetText()=="Ironforge" and not W.rows[3]:IsVisible(),"one-click destination")
click(W.places[1])
check(not W.spot and W.rows[5]:IsVisible(),"toggle spot without losing filters")
W.places[1]:GetScript("OnMouseDown")(W.places[1])
ad("Cloud Rock","Stormwind",5000)
ad("Cloud Lake","Stormwind",7500)
M.advance(.2)
click(W.places[1])
check(not W.spot and not Z.net.scan and W.places[1].dest=="Stormwind","a reordered shortcut cannot start either scan")
check(W.places[2].dest=="Ironforge","original destination is still available")
click(W.places[2])
check(W.spot=="Ironforge" and W.rows[1].d.name==b,"deliberate selection after a reorder")
C_AddOns={IsAddOnLoaded=function(n) return n=="Wuber" end}
click(W.rows[1].book)
check(not W.trip.book:IsEnabled() and W.trip.info:GetText():find("cancel") and W.trip.chat:IsEnabled(),"other ride owner explained and whisper left available")
check(not Z.Request(W.quote) and not Z.StartDrive("Town",10000) and sent("R")==0,"don't start a doomed ride or duplicate shift")
C_AddOns=nil
W.Draw()
local function join()
    click(W.trip.book)
    local r=Z.ride
    assert(r and r.addr==b)
    send(b,"A",r.id,15000,8)
    send(b,"S",r.id,"invited")
    M.group={b}
    M.event("GROUP_ROSTER_UPDATE")
    M.advance(2)
    return r
end
local r=join()
check(r.joined and W.trip.heading:GetText()=="In the group" and W.trip.back:IsVisible(),"Back available after joining")
click(W.trip.back)
check(W.view=="find" and Z.ride==r and sent("C")==0 and W.spot=="Ironforge","Back keeps the trip and destination")
click(W.tabs.ride)
check(W.view=="trip" and W.trip.driver:GetText()==b and sent("R")==1,"return to the active ride")
SlashCmdList.ZUBER("list")
click(W.rows[2].book)
check(Z.ride==r and W.view=="trip" and sent("R")==1,"second row does not book another ride")
M.group={}
M.event("GROUP_ROSTER_UPDATE")
M.advance(2)
M.group={b}
M.event("GROUP_ROSTER_UPDATE")
M.advance(6)
check(Z.ride==r and not r.lostAt and sent("R")==1,"temporary roster loss recovers without duplicate request")
M.group={}
M.event("GROUP_LEFT")
M.advance(6)
check(not Z.ride and Z.summary and Z.summary.text:find("left") and sent("C")==0,"group removal ends the stalled trip")
check(Z.db.pass.count==0 and #Z.char.fares==0,"no payment or penalty for group removal")
click(W.trip.book)
click(W.rows[1].book)
r=join()
ERR_UNINVITE_YOU="You have been removed."
M.group={}
M.event("CHAT_MSG_SYSTEM",ERR_UNINVITE_YOU)
check(not Z.ride,"explicit removal ends immediately")
M.advance(2)
click(W.trip.book)
click(W.rows[1].book)
r=join()
M.advance(31)
check(W.trip.info:GetText():find("Whisper") and sent("V")==0,"no cast yet means a manual reminder only")
send(b,"S",r.id,"summoning")
M.advance(3)
send(b,"S",r.id,"portal")
M.advance(14)
check(sent("V")==0 and not Z.aura,"no premature failed cast or aura")
M.advance(7)
local n,body=sent("V")
check(n==1 and body=="V~1~nosummon~"..r.id and r.noPrompt,"missing prompt tells the right driver")
send(b,"S",r.id,"portal")
M.advance(25)
check(sent("V")==1,"duplicate stage doesn't flood driver")
send(b,"S",r.id,"failed")
send(b,"S",r.id,"summoning","Second Moon","Helper Sky")
send(b,"S",r.id,"portal","Second Moon","Helper Sky")
M.who="Second Moon"
M.event("CONFIRM_SUMMON")
check(not Z.aura and not r.summoner,"remote stage alone cannot redirect trade")
M.group={b,"Second Moon","Stranger"}
M.event("GROUP_ROSTER_UPDATE")
M.who="Stranger"
M.event("CONFIRM_SUMMON")
check(not r.summoner,"unidentified bystander rejected")
M.who="Second Moon"
M.event("CONFIRM_SUMMON")
M.advance(.4)
check(r.summoner=="second moon" and Z.aura:IsVisible() and sent("Y")==0,"grouped crew member confirmed by WoW")
confirmed()
confirmed()
check(r.acceptedSummon and sent("Y")==1,"manual acceptance acknowledged once")
M.event("CANCEL_SUMMON")
M.map=1455
M.event("PLAYER_ENTERING_WORLD")
M.advance(25)
check(r.landed and Z.Trader(r)=="second moon" and sent("L")==1 and sent("V")==1,"actual arrival sent once and no missed alert")
W.Show("trip")
click(W.trip.back)
check(Z.ride==r and Z.ride.landed and W.view=="find","Back remains non-destructive after landing")
SlashCmdList.ZUBER("ride")
check(W.trip.cancel:IsVisible() and W.trip.manual:IsVisible(),"cancel is separate from Back and trade")
click(W.trip.cancel)
check(not Z.ride and sent("C")==1,"explicit cancellation still works")
click(W.trip.book)
W.search:SetText("")
M.advance(125)
check(W.rows[1].state:GetText()=="Recheck","old ads no longer show ready")
click(W.tabs.settings)
click(W.options.fresh)
click(W.tabs.ride)
check(not W.rows[1]:IsVisible() and not W.places[1]:IsVisible(),"fresh-only mode filters both cards and drivers")
ad(a,"Ironforge",13000)
M.advance(.2)
check(W.rows[1].d.name==a and W.rows[1].state:GetText()=="Open","fresh ad appears promptly")
click(W.tabs.clickers)
check(W.clickers:IsVisible() and not W.rows[1]:IsVisible(),"top-level clicker navigation")
print(("Passed %d navigation, grouping and recovery checks under %s"):format(checks,_VERSION))
