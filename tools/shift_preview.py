"""Render the real earnings panel with synthetic receipts in the mock client."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def preview():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    lua = LuaRuntime()
    lua.execute("""
        M = dofile('tests/Client.lua')
        Z = M.load('Zuber')
        W = Z.ui
        M.login()
        M.advance(15)
        W.OpenHQ()
        M.advance(.3)
    """)
    render(lua.globals().M, out / "Shift-empty.png")
    lua.execute("""
        M.group={'Aqua Sky','Violet Rose'}
        assert(Z.StartDrive("Orgrimmar",12000))
        M.advance(62)
        Z.StopDrive()
        assert(Z.StartDrive("Blackrock Mountain",15000))
        local riders={"Blue Leaf","Tide Star","Gold Mist","Lilac Rose","Aria Moon","Blue Leaf","Tide Star","Cedar Lake"}
        for i,name in ipairs(riders) do
            M.advance(302)
            Z.RecordFare({name=name,addr=name,key=Z.Key(name),state="arrived",price=Z.drive.price,
                amount=15000+(i%2==0 and 3000 or 0),dest=Z.drive.dest,shift=Z.drive.shift})
        end
        W.OpenHQ()
        M.advance(.3)
    """)
    render(lua.globals().M, out / "Shift.png")
    lua.execute("Z.StopDrive() W.hq.options[3]:Click() M.advance(.3)")
    render(lua.globals().M, out / "Shift-recap.png")


if __name__ == "__main__":
    preview()
