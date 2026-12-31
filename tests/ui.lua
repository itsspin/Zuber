-- Run from the repository root with Lua 5.1. Drive the same buttons and
-- event handlers used in game. The only data source here is the test client.
local M = dofile("tests/Client.lua")
math.randomseed(731)
local Z = M.load("Zuber")
ZuberDB = {sort=1} -- exercise a returning player's saved sort and every option
M.login()
M.advance(15)
local W, checks = Z.ui, 0
local function check(value, why)
    assert(value,why)
    checks = checks + 1
end
local function click(b,mouse)
    assert(b and b:IsVisible() and b:IsEnabled(),"control is hidden or disabled")
    b:Click(mouse)
end
local function button(parent,label,icon)
    for _,b in ipairs(M.frames) do
        if b.kind=="Button" and b:IsVisible() and (not parent or b.parent==parent)
            and (not label or b.label and b.label:GetText()==label)
            and (not icon or b.icon and b.icon:GetTexture()==W.art..icon) then
            return b
        end
    end
    error("missing button "..(label or icon))
end
local function script(w,name,...) w:GetScript(name)(w,...) end
local function sent(kind)
    local n,last=0
    for _,p in ipairs(M.sent) do
        if p.text:sub(1,3)==kind.."~1" then n,last=n+1,p end
    end
    return n,last
end
local function whisper(from,body)
    M.event("CHAT_MSG_ADDON","WUBER",body,"WHISPER",from)
end
local function list(from,dest,cost,state)
    local data = "D~1~"..dest.."~1455~450~550~"..cost.."~~"..(state or "open").."~3~2~A"
    M.event("CHAT_MSG_ADDON","WUBER",data,"CHANNEL",from,nil,nil,M.channels.WuberRideA,"WuberRideA")
end

-- Launch, dismiss, reopen. The UI is allocated only when requested.
local mini = ZuberLauncher
local slash = SlashCmdList.ZUBER
check(not W.window and mini:IsVisible() and slash and SLASH_ZUBER1=="/zuber","login launcher")
script(mini,"OnEnter")
check(GameTooltip:IsOwned(mini) and GameTooltip:IsVisible(),"launcher tooltip")
script(mini,"OnLeave")
check(not GameTooltip:IsShown(),"tooltip dismissal")
script(mini,"OnDragStart")
M.advance(.1)
script(mini,"OnDragStop")
check(not mini:GetScript("OnUpdate") and Z.db.angle~=205,"launcher reposition")
click(mini)
check(Z.IsOpen() and W.view=="find" and not W.rows[1]:IsVisible(),"open empty browser")
check(UISpecialFrames[#UISpecialFrames]=="ZuberWindow","escape dismissal registered")
local frameCount=#M.frames
click(button(W.window,nil,"X"))
check(not Z.IsOpen(),"close button")
click(mini,"RightButton")
local opts = W.options
check(opts:IsVisible() and not W.search:IsVisible(),"right-click settings")
click(opts.fresh)
check(Z.db.freshOnly and not opts.vip,"change listing freshness")
click(opts.fresh)
check(not Z.db.freshOnly,"restore listing freshness")
click(opts.world)
check(Z.char.world==2,"manual realm")
for i=2,#Z.worldNames do click(opts.world) end
check(Z.char.world==1 and Z.World()=="F","return to automatic realm")
click(opts.mini)
check(not mini:IsShown(),"hide launcher")
click(opts.mini)
check(mini:IsShown(),"restore launcher")
click(button(opts,nil,"Plus"))
check(opts.scale:GetText()=="105%" and W.window:GetScale()>1,"scale up")
click(button(opts,nil,"Minus"))
check(opts.scale:GetText()=="100%","scale down")
click(button(opts,"Reset position"))
check(Z.db.angle==205 and W.window:GetScale()==1,"restore defaults")
UIParent:SetSize(700,550)
M.event("DISPLAY_SIZE_CHANGED")
check(W.window:GetScale()<1 and W.window:GetScale()*800<=700,"fit small viewport")
UIParent:SetSize(1920,1080)
M.event("UI_SCALE_CHANGED")
slash("")
check(not Z.IsOpen(),"slash toggles closed")
slash("reset")
check(Z.IsOpen() and W.view=="find" and #M.frames==frameCount,"reuse window")

-- Five reusable rows per page. Test both mouse-wheel and button navigation.
local stops={"Ironforge","Gadgetzan","Booty Bay","Molten Core","Everlook","Stratholme","Stormwind"}
for i,stop in ipairs(stops) do
    list("Cloud "..string.char(64+i),stop,10000+i*100,i==7 and "paused" or nil)
end
M.advance(2)
local first = W.rows[1]
check(first.dest:GetText()=="Ironforge" and first.cost:GetText()=="1g 1s","lowest fare first")
check(W.next:IsVisible() and not W.prev:IsEnabled(),"first page")
click(W.next)
check(not W.next:IsEnabled() and first.d.dest=="Stratholme" and not W.rows[3]:IsVisible(),"short last page")
click(W.rows[2].book)
check(W.view=="trip" and not W.trip.book:IsEnabled(),"paused details only")
click(W.trip.back)
click(W.prev)
script(W.window,"OnMouseWheel",-1)
check(first.d.dest=="Stratholme","mouse-wheel next")
script(W.window,"OnMouseWheel",1)
check(first.d.dest=="Ironforge","mouse-wheel previous")
click(first.star)
click(W.filters.saved)
check(W.saved and Z.char.stars["cloud a"] and not W.rows[2]:IsVisible(),"saved only")
click(first.star)
check(not first:IsVisible() and not Z.char.stars["cloud a"],"unsave last match")
click(button(nil,"Clear filters"))
check(not W.saved and first:IsVisible(),"recover from empty favorites")
click(W.filters.ready)
click(W.next)
check(W.ready and first:IsVisible() and not W.rows[2]:IsVisible(),"hide paused listings")
click(W.filters.ready)
for i=2,#Z.sortNames do
    click(W.filters.sort)
    check(W.filters.sort.label:GetText()==Z.sortNames[i],"sort choice "..i)
end
check(first.d.dest=="Booty Bay","alphabetic sort")
click(W.filters.sort)
slash("Gadgetzan")
check(W.search:GetText()=="Gadgetzan" and first.d.dest=="Gadgetzan" and not W.next:IsVisible(),"slash search")
W.search:SetText("cloud d",true)
check(first.dest:GetText()=="Molten Core" and W.search.clear:IsVisible(),"driver search")
click(W.search.clear)
check(W.search:HasFocus() and W.search:GetText()=="" and first.d.dest=="Ironforge","clear and refocus")
W.search:SetText("No such stop",true)
check(not first:IsVisible(),"no matches")
click(button(nil,"Clear filters"))
check(W.search:GetText()=="" and first:IsVisible(),"clear search and filters")

-- Review never sends a request. Only confirmation can start a trip.
local trip = W.trip
click(first)
check(trip:IsVisible() and trip.d==first.d and not W.search:HasFocus(),"review row")
check(trip.driver:GetText()=="Cloud A" and trip.price:GetText()=="1g 1s","review quote")
click(trip.back)
click(first.book)
check(not Z.ride and sent("R")==0 and #M.invites==0,"no side effects before confirmation")
whisper("Cloud A","X~1")
M.advance(2)
check(not trip.book:IsEnabled() and sent("R")==0,"closed listing disables booking")
click(trip.back)
click(first.book)
click(trip.book)
local n,request=sent("R")
check(n==1 and request.target=="Cloud B" and Z.ride and Z.ride.state=="requesting","confirm once")
local id=Z.ride.id
click(W.tabs.drive)
check(not W.setup.start:IsEnabled(),"cannot drive during a ride")
click(mini)
whisper("Cloud B","A~1~"..id.."~10000~15")
M.advance(2)
check(not Z.IsOpen() and Z.ride.state=="accepted","background acceptance")
click(mini)
check(trip:IsVisible() and trip.heading:GetText()=="Ride accepted" and trip.price:GetText()=="1g","reopen active trip")
whisper("Cloud B","S~1~"..id.."~portal")
M.advance(2)
check(trip.heading:GetText()=="Ritual complete" and #M.invites==0,"stage alone does not confirm a game prompt")
click(trip.book)
check(not Z.ride and sent("C")==1 and trip.heading:GetText()=="Trip ended","cancel and summarize")
click(trip.book)
check(W.view=="find" and not Z.summary,"back to listings")

-- Driver setup, one complete request and explicit stop with a nonempty queue.
Z.char.autoInvite=false
M.class="MAGE"
slash("drive")
local setup, service = W.setup, W.service
check(setup:IsVisible() and not setup.start:IsEnabled(),"warlock class gate")
M.class="WARLOCK"
M.advance(3)
setup.dest:SetText("Elsewhere",true)
click(button(setup,"Use zone"))
check(setup.dest:GetText()=="Stormwind","zone shortcut")
for _,bad in ipairs({"","-1","1.001","10000","1e2"}) do
    setup.fare:SetText(bad,true)
    click(setup.start)
    check(not Z.drive.active and sent("D")==0,"invalid fare "..bad)
end
setup.fare:SetText("1.25",true)
click(setup.guard) -- explicitly accept riders before helpers arrive
assert(Z.char.requireCrew==false)
click(setup.start)
check(Z.drive.active and Z.drive.price==12500 and Z.char.fare=="1.25","publish fare")
check(service:IsVisible() and service.empty:IsVisible() and not setup:IsVisible(),"live queue")
click(W.tabs.settings)
click(opts.world)
check(Z.char.world==1,"realm locked while driving")
click(W.tabs.drive)
click(mini)
for i=1,6 do whisper("Rider "..string.char(64+i),"R~1~abcde"..string.char(64+i).."~Stormwind~12500") end
M.advance(2)
check(not Z.IsOpen() and #Z.drive.queue==6 and #M.invites==0,"incoming queue without automatic invites")
click(mini)
check(service:IsVisible() and not service.empty:IsVisible() and service.next:IsVisible(),"reopen active shift")
click(service.next)
local row=service.rows[1]
check(row.nameText:GetText()=="Rider F" and not service.rows[2]:IsVisible(),"queue second page")
click(service.prev)
check(row.nameText:GetText()=="Rider A","queue first page")
for _,step in ipairs({"accept","invite","summoning","portal","arrived","done"}) do
    M.advance(2)
    check(row.action==step,"queue action "..step)
    click(row.step)
    if step=="accept" then check(#M.invites==0 and sent("A")==1,"accept without invite") end
end
check(#M.invites==1 and M.invites[1]=="Rider A","manual invite only")
check(#Z.drive.queue==5 and not service.next:IsVisible() and row.nameText:GetText()=="Rider B","completed row removed")
M.advance(3)
click(row.remove)
check(#Z.drive.queue==4 and sent("N")==1,"decline pending request")
click(service.stop)
check(Z.drive.active and service.stop.label:GetText()=="Confirm stop","confirm stopping busy shift")
M.advance(7)
click(service.stop)
check(Z.drive.active,"expired confirmation does not stop")
click(service.stop)
check(not Z.drive.active and setup:IsVisible() and #Z.drive.queue==0,"second click ends shift")
M.advance(12)
check(sent("N")==5 and sent("X")>=1,"remaining riders notified")
check(#M.frames==frameCount,"no new widgets while browsing or handling requests")
print(("Passed %d UI checks under %s"):format(checks,_VERSION))
