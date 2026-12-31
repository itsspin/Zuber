"""Render live alert controls with a full private watch list in an offline client."""

from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def main():
    rt = LuaRuntime()
    rt.execute("""
        M=dofile("tests/Client.lua")
        ZuberDB={setupDone=true}
        local Z=M.load()
        local W=Z.ui
        M.login()
        M.advance(15)
        assert(Z.Watch("Undercity",{fare=11000,ahead=0,fullCrew=true}))
        M.advance(70)
        assert(Z.Watch("Blackrock Depths",{fare=18000,fullCrew=true}))
        M.advance(45)
        assert(Z.Watch("Ironforge",{fare=15000,ahead=1}))
        M.advance(40)
        assert(Z.Watch("Dire Maul",{fullCrew=true}))
        M.advance(30)
        assert(Z.Watch("Gadgetzan",{fare=12000}))
        Z.char.stars["lark vale"]=true
        SlashCmdList.ZUBER("alerts")
        local list=W.alerts.list
        list.favorite:Click()
        W.window:Hide()
        M.advance(62)
        local function announce(name,place,fare)
            local f={place,1458,512,610,fare,"","open",3,5,"A",Z.VERSION}
            f[13],f[29],f[32],f[40]=0,"F","F7001","Z1"
            M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
        end
        announce("Amber Willow","Undercity",7500)
        M.advance(6)
        announce("Frost Rowan","Dire Maul",12500)
        M.advance(7)
        W.OpenWatchList()
        M.advance(.4)
        assert(Z.net.readyAlerts==2 and #Z.alertSlots==5 and Z.savedWatch)
        assert(W.view=="alerts" and #M.sent==0 and #M.chat==0 and not Z.ride)
    """)
    render(rt.globals().M, Path("Preview") / "Alerts-26.png", scale=1.25)


if __name__ == "__main__":
    main()
