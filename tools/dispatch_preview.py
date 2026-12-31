"""Render the live dispatch panel and a manual jump across queue pages."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    lua = LuaRuntime()
    lua.execute("""
        M=dofile("tests/Client.lua")
        Z=M.load()
        W,D=Z.ui,Z.drive
        M.login()
        M.advance(15)
        C_Item={GetItemCount=function(id) assert(id==6265) return 12 end}
        M.group,M.raid={"Ash Vale","Pine Brook"},true
        Z.char.autoInvite=false
        Z.SetShardReserve(2)
        assert(Z.StartDrive("BRD",12500,true))
        local names={"Cedar Moon","Violet Dawn","Juniper Bay","Ember Mist",
            "Rowan Sky","Winter Sun","Iris Vale","Jasper Thorn"}
        local states={"portal","arrived","invited","accepted","pending","invited","invited","pending"}
        for i,name in ipairs(names) do
            local packet=Z.Encode("R","river"..string.char(64+i),D.dest,D.price,2,40,Z.VERSION,
                nil,nil,nil,i==5 and "Z1:220:5" or i%2==0 and "Z1:485:24" or "Z1","Q1")
            M.event("CHAT_MSG_ADDON","ZUBER",packet,"WHISPER",name)
            local r=assert(D.queue[i])
            r.state=states[i]
            r.at=GetTime()-(9-i)*4
            if i==1 or i==2 or i==6 or i==7 then table.insert(M.group,name) end
        end
        M.event("GROUP_ROSTER_UPDATE")
        D.queue[6].retry=true
        W.Show("drive")
        M.advance(1)
        W.Draw()
        assert(W.service.card.row==D.queue[6])
    """)
    render(lua.globals().M, out / "Dispatch-24.png", scale=1.25)
    lua.execute("""
        W.service.card.jump:Click()
        M.advance(.35)
        W.Draw()
        assert(W.service.rows[1].row==D.queue[6])
    """)
    render(lua.globals().M, out / "Dispatch-Next-24.png", scale=1.25)


if __name__ == "__main__":
    scenes()
