"""Drive and recruitment previews using the addon's actual controls and sample players."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def preview():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    lua = LuaRuntime()
    lua.execute("""
        M=dofile("tests/Client.lua")
        ZuberDB={setupDone=true}
        ZuberCharacter={shardReserve=2}
        C_Item={GetItemCount=function() return 14 end}
        Z=M.load()
        M.login()
        M.advance(15)
        W=Z.ui
        W.Show("drive")
        W.setup.fare:SetText("1.25")
    """)

    def shot(name, code=""):
        lua.execute(code + "\n M.advance(.35)")
        render(lua.globals().M, out / f"{name}-31.png", scale=1.25)

    shot("Drive")
    shot("Recruit", """
        W.setup.find:Click()
        for _,r in ipairs({{"Amber Mist","Stormwind",1453},{"Clear Sky","Ironforge",1455}}) do
            Z.ClickerMessage({"V",r[2],tostring(r[3]),"A"},r[1],Z.Key(r[1]),"CHANNEL",nil,true)
        end
        W.Draw()
        assert(W.clickers.rate:IsVisible() and W.clickers.rows[1]:IsVisible())
    """)
    shot("CrewPaused", """
        W.clickers.back:Click()
        M.group={"Green Leaf"}
        M.event("GROUP_ROSTER_UPDATE")
        W.Draw()
        W.setup.start:Click()
        assert(Z.drive.short and W.service.find:IsVisible())
    """)


if __name__ == "__main__":
    preview()
