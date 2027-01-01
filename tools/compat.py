"""Smoke-test the local release ZIPs in both rider/driver directions."""
from pathlib import Path
import re
from zipfile import ZipFile
from lupa.lua51 import LuaRuntime, lua_type
import check

LATEST = re.search(r"^## Version: ([0-9.]+)$", Path("Zuber/Zuber.toc").read_text(), re.M)[1]


def archived_client(name, version, saved=None):
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.execute('M=dofile("tests/Client.lua"); M.player=...; Z={}; M.addon=Z; print=function() end', name)
    if saved:
        # Cross a fresh VM boundary. Only the two SavedVariables survive.
        def copy(value):
            if lua_type(value) == "table":
                return rt.table_from({k: copy(v) for k,v in value.items()})
            assert lua_type(value) is None
            return value
        g = saved.globals()
        rt.globals().ZuberDB = copy(g.ZuberDB)
        rt.globals().ZuberCharacter = copy(g.ZuberCharacter)
        rt.globals().M.serverStart = saved.eval("GetServerTime()") + 10
        rt.globals().M["class"] = g.M["class"]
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


def verify_upgrade(client, role):
    client.execute("""
        Z.db.setupDone,Z.db.mapPins,Z.char.autoInvite=true,false,false
        M.event("PLAYER_LOGOUT")
    """)
    new = archived_client(client.globals().M.player, LATEST, client)
    new.execute("""
        assert(Z.db.setupDone and Z.db.mapPins==false and Z.char.autoInvite==false)
        assert(not Z.ride and not Z.trade and not Z.drive.active and #M.chat==0 and Z.ShoutoutMode()=="off")
        if ...=="driver" then
            assert(Z.char.fares[1].amount==12500 and Z.char.fares[1].sent)
            assert(Z.Received("driver")==5 and Z.Score("rider","opal ash")==2)
        else
            assert(Z.db.pass.count==10 and Z.db.pass.history[1].stars==5)
            assert(Z.Received("rider")==2 and Z.Score("driver","river mist")==5)
            W.Show("pass")
            assert(W.pass.tier:GetText()=="Silver" and W.pass.rows[1].stars[5]:IsVisible())
        end
    """, role)


if __name__=="__main__":
    latest=LATEST
    original=check.client
    try:
        author=archived_client("Lantern Sky",latest)
        author.execute("""
            W.Show("whispers")
            W.whispers.input:SetText("Hello {name}! {stop} please.",true)
            W.whispers.save:Click()
            W.whispers.toggle:Click()
            W.whispers.items.thanks:Click()
            W.whispers.input:SetText("Unfinished",true)
            W.Show("shoutouts")
            assert(Z.ShoutoutMode()=="off")
            W.shoutouts.request:Click()
            W.shoutouts.items[3]:Click()
            W.shoutouts.input:SetText("Zuber bound for {stop}!",true)
            W.shoutouts.save:Click()
            W.shoutouts.only:Click()
            W.shoutouts.input:SetText("Private draft",true)
            Z.db.lastShoutout=GetServerTime()
            assert(#M.chat==0)
            M.event("PLAYER_LOGOUT")
        """)
        restored=archived_client("Lantern Sky",latest,author)
        restored.execute("""
            assert(Z.WhisperText("request")=="Hello {name}! {stop} please.")
            assert(not Z.db.whisperText.thanks and not Z.AutoWhisper("request") and Z.AutoWhisper("thanks"))
            assert(Z.ShoutoutMode()=="request" and Z.db.shoutoutSlot==3 and Z.ShoutoutCooldown()==875)
            local active=Z.char
            Z.char={}
            assert(Z.ShoutoutMode()=="off")
            Z.char=active
            W.Show("shoutouts")
            assert(W.shoutouts.current==3 and W.shoutouts.input:GetText()=="Zuber bound for {stop}!")
            assert(not Z.ride and #M.chat==0)
        """)
        print("Verified whisper preferences, shoutouts, cooldown and unsaved drafts across a fresh login.")
        history = ("1.6.0","1.7.0","1.8.0","2.0.0","2.0.1","2.1.0","2.2.0","2.3.0","2.4.0","2.5.0","2.6.0","2.7.0","2.8.0","2.9.0","3.0.0")
        # 3.1.0 cannot open a window on a real frame. Check that the stored
        # profile from that broken window can still open the current one.
        if latest!="3.1.0" and Path("Zuber-3.1.0.zip").is_file():
            broken=archived_client("Portal Sky","3.1.0")
            broken.execute("""
                Z.db.mapPins,Z.char.autoInvite=false,false
                local ok,err=pcall(W.Show,"find")
                assert(not ok and tostring(err):find("reserved widget[0]",1,true))
            """)
            upgraded=archived_client("Portal Sky",latest,broken)
            upgraded.execute("""
                W.Show("find")
                assert(W.view=="find" and W.CheckWindow() and Z.db.mapPins==false and Z.char.autoInvite==false)
                W.Show("clickers")
                assert(W.view=="clickers" and W.clickers:IsVisible() and not W.rows[1]:IsVisible())
            """)
            print("Confirmed upgrade from the interrupted 3.1.0 window.")
        available = [v for v in (*history,"3.1.1","3.2.0","3.3.0") if v != latest and Path(f"Zuber-{v}.zip").is_file()]
        print(f"Testing {latest} and {len(available)} local historical builds.")
        for old in (*available, latest):
            pairs=[(old,latest),(latest,old)] if old!=latest else [(latest,latest)]
            for driver,rider in pairs:
                versions=iter((driver,rider))
                check.client=lambda name: archived_client(name,next(versions))
                d,r = check.paid_trip()
                if driver==old:
                    verify_upgrade(d,"driver")
                if rider==old:
                    verify_upgrade(r,"rider")
                print(f"Verified driver {driver} / rider {rider}")
        print(f"Verified paid trip history, ratings and saved preferences on {2*(len(available)+1)} fresh logins.")
    finally:
        check.client=original
