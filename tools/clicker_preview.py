"""Render the live recruit and crew pay panels in the offline WoW client."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    rt = LuaRuntime()
    rt.execute("""
        M=dofile("tests/Client.lua")
        Z=M.load()
        W=Z.ui
        M.login()
        M.advance(15)
        W.Show("clickers")
        p=W.clickers
        p.recruit:Click()
        p.rate:Click()
        p.length:Click()
        p.post:Click()
        function whisper(peer,body)
            M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",peer)
        end
        for _,s in ipairs(M.sent) do
            post=s.text:match("z20x45:(%a+)$") or post
        end
        a,b="Aqua Sky","Violet Rose"
        whisper(a,"H~1~O~A~C1~"..post)
        whisper(b,"H~1~O~A~C1~"..post)
        M.event("CHAT_MSG_ADDON","ZUBER","H~1~V~Stormwind~1453~A","CHANNEL","Sage Fern",nil,nil,M.channels.ZuberA,"ZuberA")
        M.advance(5)
        W.Draw()
    """)

    def show(name):
        render(rt.globals().M, out / (name + ".png"), scale=1.25)

    show("Recruit-23")
    rt.execute("""
        p.rows[1].go:Click()
        p.rows[2].go:Click()
        for _,s in ipairs(M.sent) do
            local id=s.text:match("^H~1~HC~(%a+)~")
            if id then whisper(s.target,"H~1~HA~"..id) end
        end
        M.group={a,b}
        M.event("GROUP_ROSTER_UPDATE")
        M.advance(5)
        assert(Z.StartDrive("Stormwind",12500))
        M.advance(5)
        function fare()
            Z.RecordFare({key="iris dew",name="Iris Dew",addr="Iris Dew",state="arrived",dest="Stormwind",
                id=Z.Id(6),price=12500,amount=13000,shift=Z.drive.shift})
        end
        for i=1,6 do fare() M.advance(60) end
        M.group={a}
        M.event("GROUP_ROSTER_UPDATE")
        M.advance(10)
        fare()
        M.advance(10)
        p.pay:Click()
        M.advance(1)
        W.Draw()
    """)
    show("Clickers-23")


if __name__ == "__main__":
    scenes()
