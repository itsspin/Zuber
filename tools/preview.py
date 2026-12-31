"""Offline interface review. No sample data is loaded by the in-game addon."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
from render import render

out = Path("Preview")
out.mkdir(exist_ok=True)
lua = LuaRuntime()
lua.execute("""
M = dofile('tests/Client.lua')
local plates={}
C_NamePlate={GetNamePlateForUnit=function(unit) return plates[unit] end}
function UnitIsPlayer() return true end
function UnitCanAttack() return false end
function plateFor(unit,name,x,frame)
    M[unit]=name
    local p=W.Group(frame,x,76,148,22)
    W.Text(p,name,0,0,148,22,14,W.c.soft,true,"CENTER")
    plates[unit]=p
    M.event("NAME_PLATE_UNIT_ADDED",unit)
    for _,b in ipairs(M.frames) do
        if b.points[1] and b.points[1].relative==p and b.kind=="Frame" then b.parent=frame end
    end
end
Z = M.load('Zuber')
M.login()
M.advance(15)
SlashCmdList.ZUBER('')
W = Z.ui
function ad(name, place, price, map, age, line, state, score)
    local f={place, map, 513, 624, price, "", state or "open", 3, 2, "A", "1.0.0", "", line or 0}
    f[29],f[32],f[40]="F","F7001",score
    local message = Z.Encode("D", unpack(f,1,40))
    M.event("CHAT_MSG_ADDON","WUBER",message,"CHANNEL",name,nil,nil,3,"WuberRideA")
    Z.rows[Z.Key(name)].seen = M.now - age
end
""")


def scene(name, script=""):
    lua.execute(script + "\nW.Draw(); M.advance(.14)")
    render(lua.globals().M, out / (name + ".png"))


scene("Listening")
scene("Summons", """
ad('Eris Moon','Stormwind',5000,1453,8,0,"open","Z1:483:24")
ad('Vale Nightfall','Blackrock Mountain',10000,1428,24)
ad('Ivy Whisper','Booty Bay',15000,1434,12,2)
ad('Ash Hollow','Dire Maul',17500,1444,49)
ad('Nox Vale','Winterspring',20000,1452,65)
ad('Grove','Ashenvale',20000,1440,16,3,'busy')
ad('Kyra','Orgrimmar',23000,1454,67,0,'paused')
Z.char.stars['vale nightfall']=true
Z.char.people.driver['nox vale']={sum=4,count=2}
""")
scene("DriverCard","""
UIParent:SetWidth(1000)
Z.char.people.driver['eris moon']={sum=5,count=1}
W.rows[1]:GetScript('OnEnter')(W.rows[1])
""")
lua.execute("""
W.rows[1]:GetScript('OnLeave')(W.rows[1])
UIParent:SetWidth(1920)
""")
scene("Booking","W.rows[2].book:Click()")
scene("InTransit", """
W.trip.book:Click()
M.advance(3)
M.event('CHAT_MSG_ADDON','WUBER',Z.Encode('A',Z.ride.id,10000,10),'WHISPER','Vale Nightfall')
""")
scene("Settings", "W.tabs.settings:Click()")
scene("Ritual", """
W.tabs.ride:Click()
M.event('CHAT_MSG_ADDON','WUBER',Z.Encode('S',Z.ride.id,'summoning'),'WHISPER','Vale Nightfall')
""")
scene("Arrival", """
M.group={'Vale Nightfall'}
C_SummonInfo = {GetSummonConfirmSummoner=function() return 'Vale Nightfall' end}
M.event('CONFIRM_SUMMON')
M.advance(3)
M.map=1428
M.event('ZONE_CHANGED_NEW_AREA')
M.advance(5)
W.Show('trip')
""")
scene("Rating", """
Z.db.pass.count=9
Z.db.pass.history={
    {name='Eris Moon',dest='Stormwind',price=5000,stars=5,at=GetServerTime()-18000},
    {name='Ivy Whisper',dest='Booty Bay',price=15000,stars=4,at=GetServerTime()-98600}}
M.npc='Vale Nightfall'
ERR_TRADE_COMPLETE='Trade complete.'
GetPlayerTradeMoney=function() return 10000 end
GetTargetTradeMoney=function() return 0 end
M.event('TRADE_SHOW')
M.event('TRADE_CLOSED')
M.event('UI_INFO_MESSAGE',1,ERR_TRADE_COMPLETE)
M.advance(1)
W.trip.stars[5]:GetScript("OnEnter")(W.trip.stars[5])
""")
scene("Rated", "W.trip.stars[5]:Click()")
scene("RiderPass","""
M.class='MAGE'
Z.db.pass.count=2
Z.db.pass.history[3]=nil
W.passButton:Click()
""")
scene("RiderReviewed","Z.char.riderRatings={sum=9,count=2}")
scene("Pass","""
M.class='WARLOCK'
Z.db.pass.count=10
Z.db.pass.history[3]={name='Ivy Whisper',dest='Booty Bay',price=15000,stars=4,at=GetServerTime()-98600}
Z.char.driverRatings={sum=24,count=5}
Z.char.riderRatings={sum=17,count=4}
W.passButton:Click()
""")
scene("Driver", "M.map=1453; M.group={}; W.tabs.drive:Click()")
scene("Queue", """
M.advance(5)
W.setup.guard:Click()
W.setup.start:Click()
function passenger(name, token)
    M.event('CHAT_MSG_ADDON','WUBER',Z.Encode('R',token,Z.drive.dest,10000,2,18),'WHISPER',name)
end
passenger("Cedar Brook","abcdef")
Z.char.people.rider["cora vale"]={sum=2,count=1}
passenger("Cora Vale","ghijkl")
M.advance(2)
""")
scene("RideLog", """
local function record(name,dest,amount,stars)
    local r={name=name,key=Z.Key(name),dest=dest,price=10000,amount=amount,state="arrived"}
    Z.RecordFare(r)
    if stars then Z.RateRider(r.entry,stars) end
end
record("Birch Ember","Booty Bay",10000,4)
record("Reed Bay","Blackrock Mountain",15000,5)
record("Sun Dawn","Gadgetzan",10000)
record("Sky Violet","Stormwind")
W.shift.log:Click()
""")
scene("ReviewFare","W.log.list.rows[1].open:Click(); W.log.detail.stars[3]:Click()")
scene("LowRating","Z.StopDrive(); W.Show('find'); W.search:SetText('Nox Vale'); W.rows[1].book:Click()")
scene("Popular","""
W.trip.back:Click()
W.search:SetText("")
ad("Lake Blossom","Stormwind",9500,1453,17,1)
ad("Reed Pine","Blackrock Mountain",12500,1428,23,1)
ad("Dara Ash","Blackrock Mountain",8800,1428,36,0)
ad("Fenn Rose","Gadgetzan",10000,1446,140,0)
""")
scene("Clickers","""
Z.ClickerMessage({"A","Booty Bay","1434","2","A","15","e"},"Violet Sky","violet sky","CHANNEL")
Z.ClickerMessage({"A","Blackrock Mountain","1428","1","A","26","c40"},"Owen Ember","owen ember","CHANNEL")
W.tabs.clickers:Click()
""")
scene("InGroup","""
M.advance(5)
W.Show("find")
W.places[1]:Click()
W.rows[1].book:Click()
W.trip.book:Click()
M.group={Z.ride.d.name}
M.event("GROUP_ROSTER_UPDATE")
M.advance(12)
""")
scene("Scan", """
Z.Cancel()
M.group={}
M.advance(6)
ad('Moss Thorn','Undercity',15000,1458,23,0,'busy')
ad('Fern Wind','UC',12500,1458,30)
ad('Laurel Vale','Undercity',10000,1458,50,2)
SlashCmdList.ZUBER('scan uc')
M.advance(6)
""")

scene("InstantMatch", """
ad("Fern Wind","Undercity",12500,1458,2,0,'open','Z1:483:24')
ad("Autumn Vale","Undercity",14500,1458,12,1)
ad("Dawn Lily","Undercity",16000,1458,25,0)
Z.char.rideOutcomes={
 {key='fern wind',outcome='arrived',reply=3},
 {key='fern wind',outcome='arrived',reply=5},
 {key='fern wind',outcome='cancelled'}}
assert(W.spot=='Undercity')
""")
scene("Reliability", """
UIParent:SetWidth(1000)
for _,row in ipairs(W.rows) do
    if row.d and row.d.name=='Fern Wind' then
        row:GetScript('OnEnter')(row)
    end
end
""")
scene("ReviewMatch", """
UIParent:SetWidth(1920)
W.CloseRatingCard()
W.match.go:Click()
assert(W.view=='trip' and not Z.ride)
""")
scene("Fallback", """
M.advance(3)
W.trip.book:Click()
M.advance(2)
M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("N",Z.ride.id,"busy"),"WHISPER",Z.ride.addr)
assert(Z.summary.fallback)
""")
scene("Watch", """
W.trip.book:Click()
ad("Reed Ember","Ironforge",12500,1455,5,0,"busy")
SlashCmdList.ZUBER("ironforge")
""")

# The trade card lives outside the main window. Frame names in this isolated
# client select the preview crop without changing the in-game layout.
lua.execute("""
M.npc='Aster Stone'
ad(M.npc,'Undercity',15000,1458,0)
assert(Z.Request(Z.rows[Z.Key(M.npc)]))
M.event('CHAT_MSG_ADDON','WUBER',Z.Encode('S',Z.ride.id,'arrived'),'WHISPER',M.npc)
GetPlayerTradeMoney=function() return 5000 end
GetTargetTradeMoney=function() return 0 end
M.event('TRADE_SHOW')
M.advance(.15)
assert(W.toast.fare:IsVisible())
W.window.name=nil
W.toast.name='ZuberWindow'
""")
render(lua.globals().M, out / "Fare.png", scale=2)

# Isolated badges on sample friendly nameplates. Render the addon's own frames.
lua.execute("""
W.toast.name=nil
local frame=CreateFrame("Frame",nil,UIParent)
frame:SetSize(576,136)
frame:SetPoint("CENTER",UIParent,"CENTER")
frame:SetFrameStrata("BACKGROUND")
frame.name="ZuberWindow"
local bg=W.Pic(frame,"Night",0,0,576,136,nil,"BACKGROUND")
bg:SetTexCoord(.025,.67,0,.29)
Z.char.people.driver['eris moon']=nil
plateFor("nameplate1","Vale Nightfall",22,frame)
plateFor("nameplate2","Nox Vale",214,frame)
plateFor("nameplate3","Eris Moon",406,frame)
""")
render(lua.globals().M, out / "Nameplates.png", scale=2)
