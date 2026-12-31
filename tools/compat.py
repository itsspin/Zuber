"""Smoke-test the local release ZIPs in both rider/driver directions."""
from pathlib import Path
import re
from zipfile import ZipFile
from lupa.lua51 import LuaRuntime
import check

LATEST = re.search(r"^## Version: ([0-9.]+)$", Path("Zuber/Zuber.toc").read_text(), re.M)[1]


def archived_client(name, version):
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.execute('M=dofile("tests/Client.lua"); M.player=...; Z={}; M.addon=Z; print=function() end', name)
    with ZipFile(f"Zuber-{version}.zip") as archive:
        assert archive.testzip() is None
        names = archive.namelist()
        assert len(set(names)) == len(names)
        assert all(name.startswith("Zuber/") and ".." not in name and "\\" not in name for name in names)
        toc = archive.read("Zuber/Zuber.toc").decode()
        assert "## Version: "+version in toc
        modules = [line for line in toc.splitlines() if line.endswith(".lua")]
        assert set("Zuber/"+module for module in modules) == {n for n in names if n.endswith(".lua")}
        for module in modules:
            rt.execute(archive.read("Zuber/"+module),"Zuber",rt.globals().Z)
        if version==LATEST:
            assert set(names)=={p.as_posix() for p in Path("Zuber").rglob("*") if p.is_file()}
            assert all(Path(n).read_bytes()==archive.read(n) for n in names)
    rt.execute('M.login(); M.advance(15); W=Z.ui; assert(Z.VERSION==...)',version)
    return rt


if __name__=="__main__":
    latest=LATEST
    original=check.client
    try:
        history = ("1.6.0","1.7.0","1.8.0","2.0.0","2.0.1","2.1.0","2.2.0","2.3.0","2.4.0","2.5.0","2.6.0","2.7.0")
        available = [v for v in history if v != latest and Path(f"Zuber-{v}.zip").is_file()]
        print(f"Testing {latest} and {len(available)} local historical builds.")
        for old in (*available, latest):
            pairs=[(old,latest),(latest,old)] if old!=latest else [(latest,latest)]
            for driver,rider in pairs:
                versions=iter((driver,rider))
                check.client=lambda name: archived_client(name,next(versions))
                check.paid_trip()
                print(f"Verified driver {driver} / rider {rider}")
    finally:
        check.client=original
