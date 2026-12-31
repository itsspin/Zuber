"""Render Express and nearby travel with fictional local data and real Lua frames."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    lua=LuaRuntime()
    out=Path("Preview")
    out.mkdir(exist_ok=True)
    lua.execute("""
        M=dofile('tests/Client.lua')
        ZuberDB={setupDone=true,expressLaunch=true}
        ZuberCharacter={pinnedStops={"Undercity","Orgrimmar","Blackrock Depths"}}
        Z=M.load()
        M.login()
        M.advance(15)
        W=Z.ui
        function ad(name,dest,price,queue,pace,score,mode,x,y)
            local f={dest,1420,x or 603,y or 721,price,"",mode or "open",3,6,"A",Z.VERSION}
            f[13],f[29],f[32],f[39],f[40]=queue,"F","F7001",pace,score or "Z1:490:38"
            M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
        end
        ad("Ember Vale","Undercity",8500,1,"P1:4:16:19")
        ad("Winter Dawn","Undercity",11000,0,"P1:5:10:14","Z1:476:28")
        ad("Hollow Reed","Undercity",6500,5,"P1:3:21:25","Z1:470:10")
        ad("Rose Sky","BRD entrance",12500,1)
        ad("Amber Sky","Orgrimmar",9500,0)
        ad("Jade Wind","Orgrimmar",8500,1)
    """)
    def scene(title,code,root="ZuberExpress"):
        lua.execute(code+'\nM.advance(.27)')
        render(lua.globals().M,out/(title+'-26.png'),scale=1.35 if root=="ZuberExpress" else 1.25,root_name=root)
    scene("Express",'ZuberLauncher:Click() assert(W.ExpressShown() and not W.window)')
    scene("Express-Fast",'''W.express.home.cards[1]:Click()
        W.express.offer.tabs[2]:Click()
        assert(W.express.offer.d.name=="Winter Dawn")''')
    scene("Review",'W.express.offer.go:Click() assert(W.view=="trip" and not Z.ride)',"ZuberWindow")
    scene("Board",'W.trip.back:Click() W.express.board:Click() W.Draw()',"ZuberWindow")
    scene("Express-Busy",'''
        for _,name in ipairs({"Ember Vale","Winter Dawn","Hollow Reed"}) do
            ad(name,"Undercity",11000,2,nil,nil,"busy")
        end
        ad("Sage Sun","Tirisfal Glades",7000,1,nil,nil,"open",623,728)
        ad("Drift Blue","Ruins of Lordaeron",8500,0,nil,nil,"open",606,718)
        ad("Apple Blossom","Scarlet Monastery",10000,0,nil,nil,"open",871,355)
        function CreateVector2D(x,y) return {GetXY=function()return x*4200,y*2800 end} end
        C_Map.GetWorldPosFromMapPos=function(id,v)return 0,v end
        SlashCmdList.ZUBER("express UC")
    ''')
    scene("Nearby",'W.express.extra:Click() W.Draw()',"ZuberWindow")
    scene("Dropoff",'W.nearby.rows[1].go:Click() assert(W.nearTarget=="Undercity" and not Z.ride)',"ZuberWindow")


if __name__=="__main__":
    scenes()
