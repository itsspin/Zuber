"""Render the rider's actual controls with simulated packets and local receipts."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    lua=LuaRuntime()
    out=Path("Preview")
    out.mkdir(exist_ok=True)
    lua.execute("""
        M=dofile('tests/Client.lua')
        Z=M.load()
        M.login()
        M.advance(15)
        W=Z.ui
        function send(name,data)
            M.event("CHAT_MSG_ADDON","ZUBER",data,"WHISPER",name)
        end
        function advert(name,price,queue,pace,score)
            local f={"Undercity",1458,502,644,price,"","open",3,6,"A",Z.VERSION}
            f[13],f[29],f[32],f[39],f[40]=queue,"F","F7001",pace,score
            send(name,Z.Encode("D",unpack(f,1,40)))
        end
        advert("Ember Vale",8500,1,"P1:4:16:19","Z1:490:62")
        advert("Winter Dawn",11000,0,"P1:5:10:14","Z1:476:28")
        advert("Hollow Reed",6500,5,"P1:3:21:25","Z1:470:10")
        advert("Golden Skies",9900,3,nil,"Z1")
        Z.char.rideOutcomes={
            {key="ember vale",addr="Ember Vale",world="F",node=7001,outcome="arrived",proof="trade",reply=3.1},
            {key="ember vale",addr="Ember Vale",world="F",node=7001,outcome="arrived",proof="free",reply=1.5}}
        Z.char.people.driver["ember vale"]={sum=10,count=2}
    """)
    def scene(title,code,root="ZuberWindow"):
        lua.execute(code+'\nW.Draw() M.advance(.27)')
        render(lua.globals().M,out/(title+'-25.png'),scale=1.25,root_name=root)
    scene("Ride",'SlashCmdList.ZUBER("UC")')
    scene("Proof",'''
        for _,b in ipairs(W.rows) do
            if b.d and b.d.key=="ember vale" then
                b:GetScript("OnEnter")(b)
                W.ratingCard.name="Proof"
                assert(W.ratingCard.proof:GetText():find("2 trips"))
            end
        end
    ''',"Proof")
    scene("Choices",'''
        W.CloseRatingCard()
        W.limit:Click()
        assert(W.choices.cards[1].d.key=="ember vale")
        assert(W.choices.cards[2].d.key=="winter dawn")
        assert(W.choices.cards[3].d.key=="hollow reed")
    ''')
    scene("Selected",'W.choices.cards[2].go:Click()')
    scene("Recovery",'''
        W.trip.book:Click()
        local r=assert(Z.ride)
        send(r.addr,Z.Encode("N",r.id,"busy"))
        assert(not Z.ride)
    ''')
    scene("Replacement",'W.trip.alternative.go:Click() assert(not Z.ride and #M.chat==1)')
    scene("Single",'''
        Z.char.fareLimit=7000
        W.OpenChoices("Undercity")
        assert(W.choices.solo:IsVisible())
    ''')
    scene("Line",'''
        Z.char.fareLimit=nil
        M.advance(46)
        W.Draw()
        assert(not W.choices.report.fastest and W.choices.cards[2].mode=="line")
    ''')
    scene("Capitals",'''
        for _,city in ipairs({"Darnassus","Thunder Bluff","Stormwind","Orgrimmar"}) do
            assert(Z.PinStop(city))
        end
        W.OpenStops()
    ''')


if __name__=="__main__":
    scenes()
