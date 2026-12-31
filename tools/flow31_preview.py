"""Show actual rider widgets with fictional drivers and local trade events."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    lua=LuaRuntime()
    lua.execute("""
        M=dofile("tests/Client.lua")
        M.class="MAGE"
        ZuberDB={setupDone=true}
        Z=M.load()
        W=Z.ui
        M.login()
        M.advance(15)
        function tell(name,body)
            M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",name)
        end
        function ad(who,fare,line,score,state)
            local f={"Undercity",1458,511,606,fare,"",state or "open",3,8,"A",Z.VERSION}
            f[13],f[29],f[32],f[39],f[40]=line,"F","F7001","P1:5:16:24","Z1:"..score..":42"
            tell(who,Z.Encode("D",unpack(f,1,40)))
        end
        name="Hazel Shade"
        nextName="Willow Dawn"
        ad(name,9500,0,487)
        ad("Ash Grove",10000,1,462)
        ad("Rain Sun",10000,3,494,"busy")
        W.Show("find")
        W.search:SetText("UC",true)
    """)

    def shot(key,code="",root="ZuberWindow"):
        lua.execute(code+"\n M.advance(.32)")
        render(lua.globals().M,out/(key+"-31.png"),scale=1.25 if root=="ZuberWindow" else 1.9,root_name=root)

    shot("Board")
    shot("Review",'W.match.go:Click() assert(W.quote and W.quote.name==name)')
    shot("Waiting",'''
        W.trip.book:Click()
        tell(name,Z.Encode("N",Z.ride.id,"busy"))
        W.Draw()
    ''')
    shot("Recovery",'''
        ad(nextName,8500,1,498)
        W.Draw()
        assert(W.trip.alternative.d.name==nextName)
    ''')
    shot("Track",'''
        W.trip.alternative.go:Click()
        W.trip.book:Click()
        r=assert(Z.ride)
        tell(nextName,Z.Encode("S",r.id,"invited"))
        M.group={nextName}
        M.event("GROUP_ROSTER_UPDATE")
        M.advance(12)
        tell(nextName,Z.Encode("J",r.id,1,1,2,"ready",18,32))
        W.Show("trip")
    ''')
    shot("Landed",'''
        r.state,r.landed="arrived",true
        W.Draw()
    ''')
    shot("Trade",'''
        function GetPlayerTradeMoney() return M.given end
        function GetTargetTradeMoney() return 0 end
        M.npc,M.given=nextName,0
        M.event("TRADE_SHOW")
        W.toast.name="FareCard"
        W.toast.fare.tips.buttons[2]:Click()
        M.given=10200
        M.event("TRADE_MONEY_CHANGED")
    ''',"FareCard")
    shot("Rate",'''
        M.event("TRADE_CLOSED")
        M.event("UI_INFO_MESSAGE",0,"Trade complete.")
        W.Show("trip")
        W.trip.stars[5]:GetScript("OnEnter")(W.trip.stars[5])
    ''')
    shot("Settings",'W.Show("settings") W.options.large:Click()')


if __name__=="__main__":
    scenes()
