"""Driver Studio with fictional data using the addon's Lua frames and art."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    lua = LuaRuntime()
    lua.execute("""
        M=dofile("tests/Client.lua")
        ZuberDB={setupDone=true}
        local now=GetServerTime()
        local slot=now-now%7200
        ZuberCharacter={callWindows={},autoInvite=false,shardReserve=2}
        for days=6,1,-1 do
            table.insert(ZuberCharacter.callWindows,{at=slot-days*86400,dest="Darnassus",scope="FA"})
        end
        C_Item={GetItemCount=function() return 14 end}
        Z=M.load()
        M.login()
        M.advance(15)
        W,D=Z.ui,Z.drive
        M.group,M.raid={"Oak Leaf","Vale Ash"},true
        W.OpenStudio()
        p=W.studio
    """)

    def shot(label, code="", root="ZuberStudio"):
        lua.execute(code+"\n M.advance(.3)")
        render(lua.globals().M, out/(label+"-28.png"), scale=1.35 if root=="ZuberStudio" else 1.2,root_name=root)

    shot("Setup")
    shot("Studio", """
        assert(Z.StartDrive("Stormwind",12500))
        M.advance(741)
        for i,name in ipairs({"Ember Vale","Azure Sky","Juniper Rose","Summer Rain"}) do
            local request=Z.Encode("R","rider"..string.char(64+i),D.dest,D.price,1,5,Z.VERSION,nil,nil,nil,"Z1","Q1")
            M.event("CHAT_MSG_ADDON","ZUBER",request,"WHISPER",name)
        end
        D.queue[1].reported,D.queue[1].samples=4.9,24
        M.advance(6)
        assert(#D.queue==4 and p.queue.row==D.queue[1])
    """)
    shot("Drive",'p.full:Click()', "ZuberWindow")
    shot("Review", """
        D.queue[1].reported,D.queue[1].samples,D.queue[1].reviewHold=2.2,5,true
        W.shift.studio:Click()
    """)
    shot("Trade", """
        D.queue[1].reported,D.queue[1].samples,D.queue[1].reviewHold=4.9,24,false
        D.queue[1].state="arrived"
        M.group[3]=D.queue[1].name
        M.event("GROUP_ROSTER_UPDATE")
        W.StudioTick(GetTime())
        assert(p.queue.action=="trade")
    """)
    shot("Ledger", """
        D.shift.total,D.shift.tips,D.shift.count,D.shift.accrued=108750,8750,8,20000
        p.tabs.earnings:Click()
    """)
    shot("Outlook", """
        for i=1,6 do
            assert(Z.ReceiveCall("CALL~1~A~F~"..(i>4 and "Undercity" or "Orgrimmar"),"", "caller"..i))
        end
        local f={"Undercity",1420,603,720,8500,"","open",3,6,"A",Z.VERSION}
        f[13],f[29],f[32],f[40]=0,"F","F7001","Z1"
        M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER","Hollow Reed")
        p.tabs.demand:Click()
        assert(#Z.Outlook()==3)
    """)
    shot("Finish", """
        p.tabs.queue:Click()
        p.queue.wind:Click()
        assert(D.winding)
    """)


if __name__ == "__main__":
    scenes()
