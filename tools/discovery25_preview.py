"""Render the in-game network panel from synthetic driver packets."""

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
        local serial=0
        local function ad(name,place,channel,price,seats,world)
            serial=serial+1
            local f={place,1458,410,549,price or 9500,"","open",3,seats or 5,"A","3.0.3"}
            f[26],f[29],f[32]=serial,world or "F",(world or "F").."6796"
            local prefix=channel=="ZuberA" and "ZUBER" or "WUBER"
            M.event("CHAT_MSG_ADDON",prefix,Z.Encode("D",unpack(f,1,32)),
                channel and "CHANNEL" or "WHISPER",name,nil,nil,M.channels[channel],channel)
        end
        Z.char.fareLimit=12500
        ad("Silver Birch","Undercity","WuberRideA")
        ad("Azure Sky","Orgrimmar","ZuberA")
        M.advance(127)
        ad("Lark Finch","Undercity","WuberRideA",7000,0)
        ad("Cinder Vale","Blackrock Depths","WuberRideA",18500)
        ad("Summer Willow","Undercity",nil,8500,3,"G")
        ad("Sage Rowan","Dire Maul","ZuberA")
        ad("Willow Wren","Tarren Mill","ZuberA")
        M.advance(11)
        ad("Frost Glen","Stormwind",nil,5000)
        ad("Birch Wood","Dire Maul","WuberRideA",11500)
        ad("Kestrel Bell","Orgrimmar","WuberRideA",6000)
        M.advance(6)
        W.Show("settings")
        W.options.details:Click()
        M.advance(.3)
        assert(W.view=="discovery" and #M.sent==0 and #M.chat==0 and not Z.ride)
        assert(W.discovery.total:GetText()=="10 total" and W.discovery.rows.ready:GetText()=="5")
    """)
    render(rt.globals().M, Path("Preview") / "Discovery-25.png", scale=1.25)


if __name__ == "__main__":
    main()
