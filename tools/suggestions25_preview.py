"""Render For you and the matching Ride shortcuts from the Lua widgets."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    output = Path("Preview")
    output.mkdir(exist_ok=True)
    lua = LuaRuntime()
    lua.execute("""
        M=dofile("tests/Client.lua")
        local entries={
            {isHeader=true,title="Stratholme"},
            {questID=10},
            {questID=12,uiMapID=1446},
        }
        C_QuestLog={
            GetInfo=function(i) return entries[i] end,
            GetNumQuestLogEntries=function() return #entries end,
        }
        C_SuperTrack={GetSuperTrackedQuestID=function() return 12 end}
        ZuberDB={setupDone=true}
        ZuberCharacter={pinnedStops={"Ironforge"},recentStops={"Booty Bay","Dire Maul East"}}
        Z=M.load()
        W=Z.ui
        M.login()
        M.advance(15)
        M.group={"Ember Vale","Sable Rain"}
        M.event("GROUP_JOINED")
        M.event("GROUP_ROSTER_UPDATE")
        M.event("CHAT_MSG_ADDON","ZUBER_P","1~"..GetServerTime().."~D~Blackrock Depths","PARTY","Ember Vale")
        function ad(name,dest,price)
            local f={dest,1428,510,521,price,"","open",3,6,"A",Z.VERSION}
            f[29],f[32],f[40]="F","F7001","Z1:487:39"
            M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
        end
        ad("Rose Sky","BRD entrance",12500)
        ad("Summer Dawn","BRD entrance",11000)
        ad("Amber Rose","Ironforge",8500)
        ad("Sage Fern","Tanaris",8000)
        ad("Ocean Blue","Booty Bay",7500)
        ad("Moon Light","Stratholme",12000)
        ad("Azure Sun","Orgrimmar",16000)
        ad("Nova Mist","DM East entrance",9000)
        ad("Wind Bell","Winterspring",10000)
        W.Show("find")
        M.advance(.5)
    """)
    render(lua.globals().M, output / "Picks-25.png", scale=1.25)
    lua.execute('W.OpenStops() M.advance(.5)')
    render(lua.globals().M, output / "Suggestions-25.png", scale=1.25)


if __name__ == "__main__":
    scenes()
