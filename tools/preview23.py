"""Render the 2.3 rider experience directly from the offline Lua UI."""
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
            local f={place,1458,501,633,fare,"",state or "open",3,5,"A","2.3.0"}
            f[13],f[29],f[32],f[40]=queue or 0,"F","F7001",score or "Z1"
            tell(name,Z.Encode("D",unpack(f,1,40)))
        end
        ad("Ember Vale","Undercity",9000,"Z1:487:39",2)
        ad("Winter Dawn","Undercity",10500,"Z1:490:30",1)
        ad("Cinder Ash","Undercity",12000,"Z1:450:10")
        ad("Sable Rose","Undercity",25000,"Z1:470:10")
        ad("Ash Mist","Undercity",5000,"Z1:475:9",3,"busy")
        ad("Frost Brook","Ironforge",12500)
        ad("Hollow Reed","BRD entrance",14000)
        ad("Golden Sky","BRD entrance",9000)
        ad("Silent Oak","Stormwind",8500)
        Z.char.fareLimit=15000
    """)

    def show(name, code):
        lua.execute(code + "\nW.Draw() M.advance(.24)")
        render(lua.globals().M, out / (name + "-23.png"), scale=1.25)

    show("Ride", 'W.Show("find")')
    show("Find", 'W.SelectSpot("Undercity")')
    show("Quote", "W.match.go:Click()")
    show("Compare", "W.trip.compare:Click()")
    show("Queue", """
        W.compare.back:Click()
        W.trip.book:Click()
        local r=assert(Z.ride)
        tell(r.addr,Z.Encode("S",r.id,"invited"))
        M.group={r.addr}
        M.event("GROUP_ROSTER_UPDATE")
        tell(r.addr,Z.Encode("J",r.id,1,2,2,"ready",22,32))
        M.advance(3)
    """)
    show("Waiting", """
        local r=Z.ride
        tell(r.addr,Z.Encode("J",r.id,2,0,1,"crew",nil,nil))
    """)


if __name__ == "__main__":
    scenes()
