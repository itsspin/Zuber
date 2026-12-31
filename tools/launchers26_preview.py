"""Render the live launcher controls with and without optional UI addons."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    lua = LuaRuntime()
    lua.execute("""
        M,Z,W=assert(loadfile("tests/launchers26.lua"))("preview")
        M.advance(15)
        SlashCmdList.ZUBER("access")
        W.access.express:Click()
        M.advance(.5)
    """)
    render(lua.globals().M, out / "Launchers-26.png", scale=1.25)
    lua.execute('W.access.back:Click() M.advance(.5)')
    render(lua.globals().M, out / "Settings-26.png", scale=1.25)
    lua = LuaRuntime()
    lua.execute("""
        M=dofile("tests/Client.lua")
        ZuberDB={setupDone=true}
        Z=M.load()
        M.login()
        M.advance(15)
        SlashCmdList.ZUBER("access")
        SlashCmdList.ZUBER("minimal")
        M.advance(.5)
    """)
    render(lua.globals().M, out / "Floating-26.png", scale=1.25)


if __name__ == "__main__":
    scenes()
