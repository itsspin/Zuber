"""Render the actual 3.0 widgets with local fictional listings and history."""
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
        local slot=GetServerTime()-GetServerTime()%7200
        ZuberCharacter={callWindows={},pinnedStops={"Undercity","Stormwind","Blackrock Depths"}}
        local function add(dest,n,offset)
            table.insert(ZuberCharacter.callWindows,{at=slot-n*86400+(offset or 0),dest=dest,scope="FA"})
        end
        for i=14,1,-1 do
            if i%2==0 then add("Orgrimmar",i) end
            if i%3==0 then add("Undercity",i) end
            if i%7==0 or i<5 then add("Darnassus",i) end
            if i%2==1 or i==14 then add("Blackrock Depths",i,7200) end
            if i%3==0 then add("Stratholme",i,7200) end
            if i%4==0 then add("Upper Blackrock Spire",i,7200) end
        end
        Z=M.load()
        M.login()
        M.advance(15)
        W=Z.ui
        function ad(name,dest,price,line,rating,state)
            local f={dest,1458,510,521,price,"",state or "open",3,6,"A",Z.VERSION}
            f[13],f[29],f[32],f[40]=line,"F","F7001","Z1:"..rating..":39"
            M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
        end
        ad("Hollow Reed","Undercity",8500,1,491)
        for i=1,6 do
            assert(Z.ReceiveCall("CALL~1~A~F~"..(i>4 and "Undercity" or "Orgrimmar"),"", "caller"..i))
        end
        W.OpenStudio("demand")
    """)

    def shot(label, code="", root="ZuberWindow"):
        lua.execute(code+"\n M.advance(.4)")
        render(lua.globals().M,out/(label+"-30.png"),scale=1.55 if root=="ZuberStudio" else 1.25,root_name=root)

    shot("Forecast",root="ZuberStudio")
    shot("Next", "W.studio.demand.next:Click()", "ZuberStudio")
    shot("Ride", """
        W.HideStudio()
        ad("Rose Sky","BRD entrance",12500,1,480)
        ad("Summer Dawn","BRD entrance",11000,2,475)
        ad("Amber Rose","Ironforge",9500,1,495)
        ad("Sage Fern","Tanaris",8000,0,493)
        ad("Ocean Blue","Booty Bay",7500,0,460)
        ad("Flint Ash","Orgrimmar",16000,1,500)
        ad("Winter Vale","Stormwind",7000,0,483)
        ad("Nova Mist","DM East entrance",9000,1,474)
        ad("Hazel Shade","Undercity",9500,0,489)
        ad("Willow Dawn","Undercity",10500,3,480,"busy")
        ad("Moon Mist","Darnassus",10000,0,495)
        ad("Silent Sky","Stormwind",6000,3,476)
        W.Show("find")
    """)
    shot("Explore","W.scan:Click() p=W.stops assert(p.cards[1].place=='Undercity')")
    shot("Open","p.live:Click() p.order:Click()")
    shot("Pinned","p.tabs[7]:Click() p.order:Click()")
    shot("Peek","c=p.cards[3] assert(c.place=='Undercity') c:GetScript('OnEnter')(c) p.preview.name='PreviewCard'", "PreviewCard")
    shot("Compare","c:Click('RightButton') assert(W.view=='choices')")
    shot("Focus","W.choices.back:Click() c:Click() assert(W.spot=='Undercity')")
    shot("Return","W.places[1]:Click() assert(W.view=='stops')")


if __name__=="__main__":
    scenes()
