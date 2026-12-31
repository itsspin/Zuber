"""Run a full five-person party with three isolated Zuber clients and two helpers."""
from pathlib import Path
import sys

from lupa.lua51 import LuaRuntime


DRIVER, FIRST, SECOND = "River Mist", "Spring Oak", "Winter Ash"
HELPERS = ("Pine Leaf", "April Sky")


def client(name, folder):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("""
        local name,driver,folder,ids=...
        M=dofile("tests/Client.lua")
        print=function() end
        M.player,M.leader=name,name==driver
        if not M.leader then
            M.class,M.map,M.zone="MAGE",1455,"Ironforge"
            M.channels.LookingForGroup=3
        end
        ZuberDB={setupDone=true}
        function UnitGUID(unit)
            local first,last=UnitName(unit)
            if first then return ids[last and first.." "..last or first] end
        end
        function UnitIsConnected(unit) return UnitGUID(unit)~=M.offline end
        C_SummonInfo={
            ConfirmSummon=function() error("Must leave acceptance to the player") end,
            GetSummonConfirmSummoner=function() return M.caster end,
            GetSummonConfirmTimeLeft=function() return M.left end,
        }
        function hooksecurefunc(owner,method,fn)
            if owner==C_SummonInfo and method=="ConfirmSummon" then M.accept=fn end
        end
        function InitiateTrade(unit)
            M.attempts=(M.attempts or 0)+1
            M.payee=UnitGUID(unit)
            M.expected=ids[driver]
        end
        ERR_TRADE_COMPLETE="Trade complete."
        function GetPlayerTradeMoney() return M.given end
        function GetTargetTradeMoney() return M.received end
        Z=M.load(folder)
        M.login()
        M.advance(15)
        W=Z.ui
        function roster(...)
            M.group={...}
            M.event("GROUP_ROSTER_UPDATE")
        end
        function offer(partner,mine,theirs)
            M.npc,M.given,M.received=partner,0,0
            M.event("TRADE_SHOW")
            assert(Z.trade.matched and not Z.trade.covered and W.toast.fare:IsVisible())
            M.given,M.received=mine,theirs
            M.event("TRADE_MONEY_CHANGED")
            assert(Z.trade.covered and Z.trade.amount==mine+theirs)
            M.event("TRADE_CLOSED")
            M.event("TRADE_CLOSED")
        end
        function complete()
            M.event("UI_INFO_MESSAGE",1,ERR_TRADE_COMPLETE)
            M.event("UI_INFO_MESSAGE",1,ERR_TRADE_COMPLETE)
            M.npc=nil
        end
    """, name, DRIVER, str(folder), lua.table_from({
        player: f"Player-7001-{i:08X}"
        for i,player in enumerate((DRIVER, FIRST, SECOND, *HELPERS), 1)
    }))
    return lua


def run(folder):
    clients = {name:client(name,folder) for name in (DRIVER, FIRST, SECOND)}
    driver,first,second = clients.values()
    models = {name:rt.globals().M for name,rt in clients.items()}
    cursor = dict.fromkeys(clients, 0)

    def route():
        # Snapshot each batch, then let responses become the next batch.
        # A channel's numeric ID can differ on the receiving client.
        for _ in range(12):
            batch = [(name,m.sent[i]) for name,m in models.items()
                     for i in range(cursor[name]+1,len(m.sent)+1)]
            if not batch:
                return
            for src,p in batch:
                cursor[src] += 1
                if p.distribution=="CHANNEL":
                    channel = next(k for k,v in models[src].channels.items() if v==p.target)
                    assert FIRST not in p.text and SECOND not in p.text
                    for dest,m in models.items():
                        index = m.channels[channel]
                        if src!=dest and index and m.prefixes[p.prefix]:
                            m.event("CHAT_MSG_ADDON",p.prefix,p.text,"CHANNEL",src,None,None,index,channel)
                else:
                    assert p.distribution=="WHISPER" and (src==DRIVER)!=(p.target==DRIVER)
                    dest = models[p.target]
                    assert dest.prefixes[p.prefix]
                    dest.event("CHAT_MSG_ADDON",p.prefix,p.text,"WHISPER",src)
                    if p.text.startswith(("R~","T~")):
                        dest.event("CHAT_MSG_ADDON",p.prefix,p.text,"WHISPER",src)
        raise AssertionError("Message loop between clients")

    def advance(seconds):
        route()
        for _ in range(2*seconds):
            for m in models.values():
                m.advance(.5)
            route()

    driver.globals().roster(*HELPERS)
    driver.execute("""
        W.Show("drive")
        W.setup.fare:SetText("1.25")
        W.setup.start:Click()
        assert(Z.drive.active)
    """)
    route()
    for rider in (first,second):
        rider.execute("""
            SlashCmdList.ZUBER("match Stormwind")
            assert(W.view=="trip" and W.quote.addr==... and not Z.ride)
            W.trip.book:Click()
            assert(Z.ride.price==12500 and #M.chat==1)
            SlashCmdList.ZUBER("track")
        """, DRIVER)
    advance(5)
    invites = models[DRIVER].invites
    assert len(invites)==2 and invites[1]==FIRST and invites[2]==SECOND
    driver.globals().roster(*HELPERS,SECOND,FIRST)
    first.globals().roster(*HELPERS,DRIVER,SECOND)
    second.globals().roster(FIRST,DRIVER,*HELPERS)
    advance(4)
    for ahead,rider in enumerate((first,second)):
        rider.execute("""
            assert(Z.ride.joined and Z.ride.line.ahead==... and Z.ride.line.helpers==2)
            assert(W.tracker.card:IsVisible() and W.tracker.card.ride==Z.ride)
        """,ahead)

    # A passenger must not count as a replacement for the missing clicker.
    driver.execute('M.offline=UnitGUID("party2")')
    advance(4)
    for rider in (first,second):
        rider.execute('assert(Z.ride.line.helpers==1 and Z.ride.line.reason=="crew")')
    driver.execute('M.offline=nil')
    advance(4)
    driver.execute("""
        M.event("UNIT_SPELLCAST_SENT","player",...,"Cast-0",698)
        M.event("UNIT_SPELLCAST_START","player","Cast-0",698)
    """,FIRST)
    advance(1)
    first.execute('assert(Z.ride.state=="summoning")')
    driver.execute('M.event("UNIT_SPELLCAST_INTERRUPTED","player","Cast-0",698)')
    advance(3)
    first.execute('assert(Z.ride.state=="invited" and Z.ride.line.ahead==0)')
    second.execute('assert(Z.ride.state=="invited" and Z.ride.line.ahead==1)')

    for index,name in enumerate((FIRST,SECOND),1):
        rider = clients[name]
        driver.execute("""
            local name,id=...
            assert(Z.drive.queue[1].name==name)
            M.event("UNIT_SPELLCAST_SENT","player",name,id,698)
            M.event("UNIT_SPELLCAST_START","player",id,698)
            M.event("UNIT_SPELLCAST_CHANNEL_START","player",id,698)
            M.event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-0",698)
        """,name,f"Cast-{index}")
        advance(2)
        rider.execute('assert(Z.ride.state=="summoning")')
        driver.execute("""
            M.event("UNIT_SPELLCAST_SUCCEEDED","player",...,698)
            M.event("UNIT_SPELLCAST_CHANNEL_STOP","player",...,698)
        """,f"Cast-{index}")
        advance(3)
        rider.execute("""
            assert(Z.ride.state=="portal" and not Z.aura)
            M.caster,M.left=...,90
            M.event("CONFIRM_SUMMON")
        """,DRIVER)
        advance(1)
        if index==1:
            second.execute("""
                assert(Z.ride.state=="invited" and Z.ride.line.ahead==0 and not Z.aura)
                assert(W.tracker.card.next:GetText()=="You're next")
            """)
        rider.execute("""
            assert(Z.aura:IsVisible() and not W.tracker.card:IsVisible())
            M.accept()
            M.left=0
            M.event("CANCEL_SUMMON")
            M.map,M.zone=1453,"Stormwind City"
            M.event("PLAYER_ENTERING_WORLD")
            assert(Z.ride.landed and not Z.aura:IsVisible())
        """)
        advance(6)
        rider.execute("""
            local card=W.tracker.card
            assert(card:IsVisible() and card.go.label:GetText()=="Open trade")
            card.go:Click()
            card.go:Click()
            assert(M.attempts==1 and M.payee==M.expected and M.payee)
        """)
        amount = 12500 if index==1 else 15000
        rider.globals().offer(DRIVER,amount,0)
        driver.globals().offer(name,0,amount)
        # The first peer's rating arrives before the other's local trade
        # result. Reverse their order for the second rider.
        order = (driver,rider) if index==1 else (rider,driver)
        for peer in order:
            peer.globals().complete()
            advance(1)
            if peer is rider:
                rider.execute("""
                    local stars,tip=...
                    local receipt=Z.summary.receipt
                    assert(receipt.verified=="trade" and receipt.price==12500 and (receipt.tip or 0)==tip)
                    assert(W.trip.rating:IsVisible() and Z.db.pass.count==1)
                    W.trip.stars[stars]:Click()
                    assert(receipt.stars==stars and #M.chat==2 and M.chat[2].text==Z.thankLine)
                """,6-index,amount-12500)
            else:
                driver.execute("""
                    local name,n,amount=...
                    local e=Z.char.fares[1]
                    assert(e.verified and e.name==name and e.amount==amount)
                    assert(#Z.drive.queue==2-n and #Z.char.fares==n)
                    assert(Z.RateRider(e,3+n) and e.sent)
                """,name,index,amount)
            route()
            if peer is order[0]:
                if index==1:
                    rider.execute("assert(Z.db.pass.count==0 and not Z.Received('rider'))")
                else:
                    driver.execute("assert(#Z.char.fares==1 and Z.char.driverRatings.count==1)")
        advance(2)
        rider.execute("""
            assert(Z.char.riderRatings.count==1 and Z.char.riderRatings.sum==...)
            assert(not Z.ride and not Z.trade and not W.tracker.card.ride)
        """,3+index)
        if index==1:
            driver.globals().roster(SECOND,*HELPERS)
            second.globals().roster(HELPERS[0],DRIVER,HELPERS[1])
            first.globals().roster()
            advance(3)

    driver.execute("""
        local e=Z.char.earnings
        assert(e.count==2 and e.total==27500 and e.tips==2500)
        assert(Z.char.driverRatings.sum==9 and Z.char.driverRatings.count==2 and #M.invites==2)
        assert(not Z.trade and #Z.drive.queue==0)
    """)
    first.execute("assert(Z.char.riderRatings.sum==4 and #Z.db.pass.history==1)")
    print("Passed three-client queue, helper loss, ritual retry, two tracked arrivals, tips and two-way ratings.")


if __name__=="__main__":
    run(Path(sys.argv[1]) if len(sys.argv)>1 else Path("Zuber"))
