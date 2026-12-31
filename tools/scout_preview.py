"""Render real interface layouts with offline fixture data for the driver releases."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
from render import render

out=Path('Preview')
out.mkdir(exist_ok=True)
rt=LuaRuntime()
rt.execute("""
M=dofile("tests/Client.lua")
Z=M.load("Zuber")
M.login()
M.advance(15)
W=Z.ui
M.map=1428
local function ad(name,place,fare,q,status)
    local f={place,1428,517,521,fare,"",status or "open",3,2,"A",Z.VERSION,"",q}
    f[29]="F"
    M.event("CHAT_MSG_ADDON","WUBER",Z.Encode("D",unpack(f,1,29)),"CHANNEL",name,nil,nil,3,"WuberRideA")
end
ad("Cliff Ember","Blackrock Mountain",15000,1)
ad("Evening Mist","Blackrock Mountain",12500,0)
ad("Summer Rose","Blackrock Mountain",17500,0)
ad("Amber Fire","Stormwind",8000,0)
ad("Orchid Sky","Stormwind",12000,1)
ad("Coastal Fern","Booty Bay",12500,2)
ad("Lily Reed","Dire Maul",16500,4,"busy")
ad("Sage Light","Ironforge",9000,0)
ad("Willow Vale","Ironforge",10000,0)
ad("Silver Night","Gadgetzan",15000,0)
Z.RecordFare({name="Lunar Sky",key="lunar sky",price=15000,amount=15000,dest="Winterspring",state="arrived"})
""")

def scene(name,script):
    rt.execute(script+"\nW.Draw(); M.advance(.2)")
    render(rt.globals().M,out/(name+".png"))

scene("FareGuide",'W.Show("drive"); W.setup.dest:SetText("Blackrock Mountain")')
scene("Scout",'W.shift.scout:Click()')
scene("Tracked",'W.market.top.track:Click(); W.market.back:Click()')
scene("CompareFare",'W.Review(Z.rows["cliff ember"])')
if rt.globals().Z.Calls:
    scene("CallDrivers",'SlashCmdList.ZUBER("uc"); W.match.call:Click()')
    scene("ScoutLive", """
    Z.TrackSpot(nil)
    for _,name in ipairs({"Red Bird","Fox Fire","North Wind"}) do
        M.event("CHAT_MSG_ADDON","ZUBER","CALL~1~A~F~Undercity","CHANNEL",name,nil,nil,3,"WuberRideA")
    end
    W.OpenScout()
    """)
