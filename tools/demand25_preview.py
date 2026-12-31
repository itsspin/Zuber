"""Render the interactive demand panel from an offline test market."""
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
        local id=0
        local function ad(dest,price,line,busy)
            id=id+1
            local f={dest,1428,510,521,price,"",busy and "busy" or "open",3,6,"A",Z.VERSION}
            f[13],f[29],f[32],f[40]=line,"F","F7001","Z1"
            M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER","Driver "..string.char(64+id))
        end
        local function calls(dest,n)
            for i=1,n do
                id=id+1
                local name="Rider "..string.char(64+id)
                assert(Z.ReceiveCall("CALL~1~A~F~"..dest,name,Z.Key(name)))
            end
        end
        calls("Blackrock Depths",5)
        calls("Gadgetzan",2)
        calls("Orgrimmar",3)
        calls("Ironforge",1)
        calls("Undercity",3)
        calls("Stratholme Main Gate",1)
        calls("Booty Bay",2)
        ad("BRD entrance",12500,2,true)
        ad("BRD entrance",13500,1,true)
        ad("BRD entrance",16000,1,true)
        ad("Undercity",9500,1,true)
        ad("Orgrimmar",8500,1)
        ad("Gadgetzan",11000,1)
        ad("Booty Bay",10500,0)
        ad("Ironforge",7500,0)
        ad("Strat Live entrance",9500,2)
        for _,price in ipairs({10000,12000,12500,17500}) do
            table.insert(Z.char.fares,{dest="BRD entrance",price=price,amount=price+2000,status="paid",
                world="F",faction="A",at=GetServerTime()-3600})
        end
        W.OpenScout()
        M.advance(.4)
    """)
    render(lua.globals().M, out / "Scout-25.png", scale=1.25)
    lua.execute("W.market.demand:Click() M.advance(.4) W.Draw()")
    render(lua.globals().M, out / "Demand-25.png", scale=1.25)
    lua.execute("W.demand.markers[4]:Click() M.advance(.4) W.Draw()")
    render(lua.globals().M, out / "Demand-North-25.png", scale=1.25)


if __name__ == "__main__":
    scenes()
