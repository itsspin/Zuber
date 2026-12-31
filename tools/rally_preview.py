"""Render the real party and raid controls with fictional check-ins."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
from render import render

def group(role,raid=True):
    lua=LuaRuntime()
    lua.execute("""
        M=dofile("tests/Client.lua")
        M.class,M.raid=...
        ZuberDB={setupDone=true}
        M.group={"Sable Vale","River Bell","Basil Sun","Rowan Frost"}
        if M.raid then
            for _,name in ipairs({"Mint Leaf","Elara Birch","Olive Fern","Juno Mist","Iris Sky","Lucky Dusk","Sage Stone"}) do
                table.insert(M.group,name)
            end
        end
        M.leader=M.class=="WARLOCK"
        function UnitIsGroupLeader(unit) return M.leader and unit=="player" or not M.leader and unit=="raid2" end
        function UnitClass(unit)
            local token=unit=="player" and M.class or (unit=="raid2" or unit=="party1") and "WARLOCK" or "MAGE"
            return token,token
        end
        Z=M.load()
        M.login()
        M.advance(15)
        W,P=Z.ui,Z.party
        dest="Blackrock Depths"
        function send(i,msg)
            M.event("CHAT_MSG_ADDON","ZUBER_P",msg,M.raid and "RAID" or "PARTY",M.group[i])
        end
        function report(i,role,age,place)
            send(i,"1~"..(GetServerTime()-age).."~"..role.."~"..(place or dest))
        end
        report(1,"W",87)
        report(2,"C",64)
        report(3,"C",42)
        report(4,"N",38)
        if M.raid then
            report(5,"N",23)
            report(6,"N",22)
            report(7,"N",9)
            report(8,"N",3)
            report(9,"T",4)
            report(10,"D",1,"Upper Blackrock Spire")
            if not M.leader then send(1,"4~"..GetServerTime().."~"..dest) end
        end
    """,role,raid)
    return lua

def scenes():
    out=Path("Preview")
    out.mkdir(exist_ok=True)
    def scene(title,code,tracker=False):
        lua.execute(code+'\nM.advance(.3)')
        render(lua.globals().M,out/(title+'-27.png'),scale=1.35 if tracker else 1.25,root_name="RallyTracker" if tracker else "ZuberWindow")
    lua=group("WARLOCK")
    scene("Party",'W.OpenParty("BRD")')
    scene("Join",'W.party.rally:Click() assert(W.view=="rally")')
    scene("Rally",'''W.rally.pin:Click() W.rally.third:Click() assert(P.Mine().state=="W" and W.rally.primary:IsEnabled())''')
    scene("Claim",'W.rally.primary:Click() assert(Z.Rally.Board(dest).assigned)')
    scene("Crew",'W.rally.tabs[3]:Click()')
    scene("Other",'W.rally.tabs[4]:Click()')
    lua=group("PRIEST")
    scene("Leader",'W.OpenParty("UBRS")')
    scene("Rider",'''SlashCmdList.ZUBER("rally") W.rally.primary:Click() assert(P.Mine().state=="N")''')
    scene("Together",'''M.advance(2)
        send(1,table.concat({"3",GetServerTime(),"A",M.serverStart+15-87,P.Mine().stamp,Z.me},"~"))
        W.Draw() W.rally.tabs[2]:Click() assert(Z.Rally.Board(dest).mine.claim)''')
    scene("RallyTracker",'W.tracker.name="RallyTracker" W.window:Hide()',True)
    scene("Arrival",'W.tracker:Click() W.rally.primary:Click() assert(P.Mine().state=="D")')
    lua=group("MAGE",False)
    scene("SmallParty",'SlashCmdList.ZUBER("rally brd") W.rally.second:Click()')
    scene("AllClear",'M.group={} M.event("GROUP_LEFT") W.Draw()')

if __name__=="__main__":
    scenes()
