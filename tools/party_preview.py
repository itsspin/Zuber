"""Render the party view from the same Lua scripts and artwork the game loads."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def main():
    runtime = LuaRuntime()
    runtime.execute("""
        M=dofile("tests/Client.lua")
        M.class="PRIEST"
        M.group={"Ember Vale","Sage Rowan","Kestrel Bell","Finn West"}
        local classes={party1="WARLOCK",party2="DRUID",party3="WARRIOR",party4="MAGE"}
        function UnitIsGroupLeader(unit) return unit=="party3" end
        function UnitClass(unit)
            local token=classes[unit] or M.class
            return token,token
        end
        ZuberDB={setupDone=true}
        local Z=M.load()
        M.login()
        M.advance(14)
        SlashCmdList.ZUBER("party brd")
        for i,state in ipairs({"W","C","N","T"}) do
            M.event("CHAT_MSG_ADDON","ZUBER_P","1~"..GetServerTime().."~"..state.."~Blackrock Depths","PARTY",M.group[i])
        end
        Z.ui.party.options.C:Click()
        M.advance(.35)
    """)
    render(runtime.globals().M, Path("Preview") / "Party-23.png", scale=1.25)


if __name__ == "__main__":
    main()
