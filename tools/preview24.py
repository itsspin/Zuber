"""Render actual Lua controls with representative sample characters."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    lua = LuaRuntime()
    lua.execute("""
        M=dofile("tests/Client.lua")
        Z=M.load()
        W=Z.ui
        M.login()
        M.advance(15)
        function tell(name,body)
            M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",name)
        end
        function ad(name,place,fare,score,queue,state)
            local f={place,1458,501,633,fare,"",state or "open",3,6,"A",Z.VERSION}
            f[13],f[29],f[32],f[40]=queue or 0,"F","F7001",score or "Z1"
            tell(name,Z.Encode("D",unpack(f,1,40)))
        end
        ad("Ember Vale","Undercity",9000,"Z1:487:39",2)
        ad("Winter Dawn","Undercity",10500,"Z1:490:30",1)
        ad("Cinder Ash","Undercity",12000,"Z1:450:10")
        ad("Golden Sky","BRD entrance",9000,"Z1:480:72")
        ad("Silver Birch","Dire Maul North",19000,"Z1:487:39",0,"busy")
        ad("Frost Brook","Ironforge",12500)
        ad("Hollow Reed","BRD entrance",14000,"Z1:480:10")
        ad("Quiet Sail","Booty Bay",15200,"Z1:495:41")
        ad("Silent Oak","Stormwind",8500)
        assert(Z.PinStop("Blackrock Depths"))
        assert(Z.PinStop("Booty Bay"))
        assert(Z.PinStop("Undercity"))
        Z.char.recentStops={"Ironforge","Dire Maul North"}
    """)

    def show(name, code):
        lua.execute(code+"\nW.Draw() M.advance(.25)")
        render(lua.globals().M, out / (name + "-24.png"), scale=1.25)

    show("Ride", 'W.Show("find")')
    show("Stops", 'W.scan:Click()')
    show("Dungeons", 'W.stops.tabs[3]:Click()')
    show("Find", 'W.stops.back:Click() W.places[1]:Click()')
    show("Alert", """
        W.routesButton:Click()
        W.alerts.amount:SetText("1.10")
        W.alerts.ahead[3]:Click()
        W.alerts.crew:Click()
        W.alerts.save:Click()
        M.advance(6)
    """)
    show("AlertQuote", """
        W.window:Hide()
        ad("Violet Haze","Undercity",7500,"Z1:480:27",0)
        M.advance(.3)
        W.toast.basic.view:Click()
    """)
    lua.execute("""
        W.trip.book:Click()
        local r=assert(Z.ride)
        tell(r.addr,Z.Encode("S",r.id,"invited"))
        M.group={r.addr}
        M.event("GROUP_ROSTER_UPDATE")
        tell(r.addr,Z.Encode("J",r.id,1,2,2,"ready",22,32))
        W.window:Hide()
        M.advance(2)
        W.tracker.name="Tracking"
    """)
    render(lua.globals().M, out/"Tracker-24.png", scale=1.75, root_name="Tracking")


if __name__ == "__main__":
    scenes()
