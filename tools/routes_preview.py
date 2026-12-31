"""Render the character route planner using the real Lua controls."""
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
        M.login()
        M.advance(15)
        W=Z.ui
        W.OpenRoutes()
        p=W.routes
        function ad(name,where,fare)
            local f={where,1428,513,600,fare,"","open",3,2,"A",Z.VERSION}
            f[29],f[32],f[40]="F","F7001","Z1:487:39"
            M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
        end
    """)

    def show(name, script):
        lua.execute(script + "\nW.Draw() M.advance(.31)")
        render(lua.globals().M, out / (name + ".png"), scale=1.25)

    show("Itinerary-23", "")
    show("Routes-23", """
        p.presets.rows[1]:Click()
        p.input:SetText("Ironforge")
        p.add:Click()
        p.budget:SetText("5")
        p.any:Click()
        p.save:Click()
        ad("Gold Dune","ZF",10000)
        ad("Aqua Sky","Maraudon",9000)
        ad("Sage Fern","DM East entrance",8000)
        ad("Ruby Spark","BRD entrance",11000)
        assert(Z.Request(Z.rows["gold dune"]))
        Z.ride.state="arrived"
        Z.ride.tip=1500
        Z.Complete(Z.ride)
        W.OpenRoutes()
        M.advance(4)
    """)


if __name__ == "__main__":
    scenes()
