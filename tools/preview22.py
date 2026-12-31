"""Render interactive Zuber 2.2 views from the actual Lua widgets in a mock game."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    lua = LuaRuntime()
    lua.execute("""
        M=dofile('tests/Client.lua')
        Z=M.load('Zuber')
        M.login()
        M.advance(15)
        W=Z.ui
        function ad(name,place,fare,score)
            local f={place,1428,513,600,fare,"","open",3,2,"A","2.2.0"}
            f[29],f[32],f[40]="F","F7001",score
            M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
        end
        ad("Ember Vale","BRD entrance",12500,"Z1:487:39")
        ad("Cinder Ash","Blackrock Mountain",8000,"Z1:450:10")
        ad("Sable Rose","Blackrock Depths",9500,"Z1:470:10")
    """)

    def show(name, script):
        lua.execute(script + "\nW.Draw() M.advance(.23)")
        render(lua.globals().M, out / (name + ".png"), scale=1.25)

    show("Settings-22", 'W.Show("settings")')
    show("Crew-22", """
        M.map=1428 M.zone="Burning Steppes"
        M.group={"Rose Quartz","Winter Gale"}
        W.Show("drive") W.setup.dest:SetText("BRD") W.setup.door:Click()
    """)
    show("Door-22", 'M.group={} W.Show("find") W.Scan("BRD")')
    show("Area-22", 'W.rows[2].book:Click()')
    show("Quote-22", 'W.trip.back:Click() W.rows[1].book:Click()')
    show("Arrival-22", """
        W.trip.book:Click()
        M.advance(2)
        Z.ride.state="arrived" Z.ride.landed=true
    """)
    lua.execute("""
        M.npc="Ember Vale"
        function GetPlayerTradeMoney() return 0 end
        function GetTargetTradeMoney() return 0 end
        M.event("TRADE_SHOW")
        W.toast.fare.tips.buttons[2]:Click()
        W.window.name="HiddenBrowser"
        W.toast.name="ZuberWindow"
    """)
    render(lua.globals().M, out / "Tips-22.png")
    show("Receipt-22", """
        W.toast.name=nil
        W.window.name="ZuberWindow"
        M.event("TRADE_REQUEST_CANCEL")
        Z.Complete(Z.ride)
        M.advance(1)
        W.trip.stars[5]:Click()
    """)


if __name__ == "__main__":
    scenes()
