"""Use actual Lua widgets and fictional ride events for 2.9 previews."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    lua=LuaRuntime()
    out=Path("Preview")
    out.mkdir(exist_ok=True)
    lua.execute("""
        M=dofile("tests/Client.lua")
        M.class="MAGE"
        ZuberDB={setupDone=true}
        Z=M.load()
        M.login()
        M.advance(15)
        W=Z.ui
        W.Show("find")
        name="Hazel Shade"
        function tell(body) M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",name) end
        local f={"Undercity",1458,511,610,9500,"","open",3,4,"A",Z.VERSION}
        f[29],f[32],f[40]="F","F7001","Z1:487:43"
        tell(Z.Encode("D",unpack(f,1,40)))
        assert(Z.Request(Z.rows[Z.Key(name)]))
        r=Z.ride
        tell(Z.Encode("S",r.id,"invited"))
        M.group={name}
        M.event("GROUP_ROSTER_UPDATE")
        M.advance(12)
        tell(Z.Encode("J",r.id,1,2,2,"ready",28,42))
        W.Show("trip")
        b=W.tracker
        b.name="RideTracker"
    """)
    def scene(title,code,board=False):
        lua.execute(code+"\n M.advance(.28)")
        render(lua.globals().M,out/(title+"-29.png"),scale=1.25 if board else 1.65,
               root_name="ZuberWindow" if board else "RideTracker")
    scene("Track","assert(W.trip.track:IsVisible())",True)
    scene("Companion","W.trip.track:Click() assert(b.full)")
    scene("CrewWait",'tell(Z.Encode("J",r.id,2,1,1,"crew",nil,nil)) W.UpdateTracker()')
    scene("CheckIn",'M.advance(25) assert(b.card.chat.label:GetText()=="Check in")')
    scene("Next",'tell(Z.Encode("J",r.id,3,0,2,"ready",nil,nil)) W.UpdateTracker()')
    scene("Ritual",'tell(Z.Encode("S",r.id,"summoning")) M.advance(5)')
    scene("Landed",'r.state,r.landed="arrived",true W.UpdateTracker()')
    scene("Compact","b.toggle:Click() assert(not b.full)")


if __name__=="__main__":
    scenes()
