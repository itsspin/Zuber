"""Render each quick setup path using the corresponding in-game Lua controls."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def preview():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    for role in ("ride", "drive", "help"):
        rt = LuaRuntime()
        rt.globals().role = role
        rt.execute("""
            M=dofile("tests/Client.lua")
            M.class=role=="drive" and "WARLOCK" or "MAGE"
            Z=M.load("Zuber")
            M.login()
            M.advance(3)
            g=Z.ui.guide
            g.tabs[role]:Click()
        """)
        for step in range(1, 4):
            if step > 1:
                rt.execute("g.next:Click()")
            rt.execute("M.advance(.3) assert(g:IsVisible() and not Z.ui.window)")
            render(rt.globals().M, out / f"Setup-31-{role}-{step}.png",
                   scale=1.25, root_name="ZuberSetupWindow")


if __name__ == "__main__":
    preview()
