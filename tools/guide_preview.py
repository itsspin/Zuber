"""Render the first-login guide and the replay control from real Lua widgets."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def preview():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    rt = LuaRuntime()
    rt.execute("""
        M=dofile("tests/Client.lua")
        Z=M.load("Zuber")
        M.login()
        M.advance(15)
        W=Z.ui
        g=W.guide
        assert(g:IsVisible() and not W.window)
    """)
    for number in range(1, 4):
        if number > 1:
            rt.execute("g.next:Click() M.advance(.3)")
        render(rt.globals().M, out / f"Quick-setup-{number}.png", root_name="ZuberSetupWindow")
    rt.execute('g.skip:Click() W.Show("settings") M.advance(.3)')
    render(rt.globals().M, out / "Settings-22.png", scale=1.25)


if __name__ == "__main__":
    preview()
