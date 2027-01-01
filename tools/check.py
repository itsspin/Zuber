"""Offline Lua 5.1 tests, two isolated clients and a release tree audit."""
from pathlib import Path
import runpy
from struct import unpack_from
from lupa.lua51 import LuaRuntime


def client(name):
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.execute("""
        M = dofile("tests/Client.lua")
        M.player = ...
        Z = M.load("Zuber")
        M.login()
        M.advance(15)
        W = Z.ui
        """, name)
    return rt


def forward(src, dst, *, public_only=False):
    """Route only fresh packets by actual recipient and channel membership."""
    a, b = src.globals().M, dst.globals().M
    for i in range((a.cursor or 0) + 1, len(a.sent)+1):
        packet = a.sent[i]
        channel, index = None, None
        if packet.distribution == "CHANNEL":
            channel = next(c for c, idx in a.channels.items() if idx == packet.target)
            index = b.channels[channel]
            if not index:
                continue
        elif public_only:
            continue
        else:
            assert packet.distribution == "WHISPER" and packet.target == b.player
        b.event("CHAT_MSG_ADDON", packet.prefix, packet.text, packet.distribution, a.player,
                None, None, index, channel)
    a.cursor = len(a.sent)


def pair():
    driver, rider = client("Aurora Sky"), client("Juniper Leaf")
    driver.execute("""
        Z.char.autoInvite=false
        W.Show("drive")
        W.setup.guard:Click()
        W.setup.start:Click()
        assert(Z.drive.active and not Z.drive.short)
    """)
    # A newly logged-in rider has missed the driver's original announcement.
    driver.execute("M.cursor = #M.sent")
    rider.execute('W.Show("find"); assert(not next(Z.rows))')
    forward(rider, driver)
    driver.execute('M.advance(4); assert(M.sent[#M.sent].distribution=="WHISPER")')
    forward(driver, rider)
    rider.execute("""
        M.advance(2)
        assert(W.rows[1].nameText:GetText()=="Aurora Sky")
        W.rows[1].book:Click()
        W.trip.book:Click()
        assert(Z.ride.state=="requesting" and Z.ride.price==10000)
        """)
    forward(rider, driver)
    driver.execute('assert(#Z.drive.queue==1 and Z.drive.queue[1].name=="Juniper Leaf")')
    for state in ("accepted", "invited", "summoning", "portal", "arrived", "done"):
        driver.execute('M.advance(3); W.service.rows[1].step:Click()')
        forward(driver, rider)
        rider.execute("M.advance(3)")
        if state != "done":
            assert rider.globals().Z.ride.state == state
        else:
            rider.execute('assert(not Z.ride and Z.summary.price==10000)')
    driver.execute('assert(#M.invites==1 and #Z.drive.queue==0); W.service.stop:Click()')
    forward(driver, rider)
    rider.execute('assert(not next(Z.rows)); W.trip.book:Click(); assert(not W.rows[1]:IsVisible())')
    print("Passed complete trip across two independent Lua runtimes.")


def shared_board():
    """One channel, two simultaneous browsers and an idle driver."""
    driver, auction, main = (client(n) for n in ("Cloud Rider","Golden Coin","Main Leaf"))
    driver.execute("""
        M.group={"One Helper","Two Helper"}
        W.Show("drive")
        W.setup.start:Click()
        assert(Z.drive.active and not Z.drive.short)
        M.advance(12)
        M.cursor=#M.sent
    """)
    for rt in (auction, main):
        rt.execute('M.advance(12); W.Show("find"); assert(not next(Z.rows))')
        forward(rt, driver)
    offset = driver.globals().M.cursor
    driver.execute("M.advance(4)")
    assert len(driver.globals().M.sent)==offset+1
    p=driver.globals().M.sent[offset+1]
    assert p.distribution=="CHANNEL" and p.text.startswith("D~1~")
    assert all(who not in p.text for who in ("Golden Coin","Main Leaf"))
    for rt in (auction, main):
        driver.globals().M.cursor=offset
        forward(driver,rt)
        rt.execute('M.advance(.2); assert(Z.rows["cloud rider"] and W.rows[1].d==Z.rows["cloud rider"])')
    auction.execute('W.window:Hide(); M.channels.WuberRideA=nil; M.advance(4)')
    main.execute('M.advance(4); assert(W.rows[1].d and M.channels.WuberRideA and not Z.ride and #M.chat==0)')
    print("Passed simultaneous discovery on two browsers with one shared driver announcement.")


def paid_trip():
    driver, rider = client("River Mist"), client("Opal Ash")
    driver.execute("""
        M.group={"One Helper", "Two Helper"}
        W.Show("drive")
        W.setup.fare:SetText("1.25")
        W.setup.start:Click()
        assert(Z.drive.active and Z.char.autoInvite)
    """)
    forward(driver, rider)
    rider.execute("""
        M.map=1455
        M.class="MAGE"
        Z.db.pass.count=9
        SlashCmdList.ZUBER("match Stormwind")
        assert(not Z.ride and W.view=="trip" and W.quote.name=="River Mist" and W.suggestion)
        W.trip.book:Click()
    """)
    forward(rider, driver)
    driver.execute("""
        M.advance(3)
        assert(#M.invites==1 and M.invites[1]=="Opal Ash")
        assert(Z.drive.queue[1].tier==1 and Z.drive.queue[1].rides==9)
        table.insert(M.group,"Opal Ash")
        M.event("GROUP_ROSTER_UPDATE")
        if Z.RitualTick then M.advance(2) end
    """)
    forward(driver, rider)
    rider.execute("""
        M.group={"River Mist","One Helper","Two Helper"}
        M.event("GROUP_ROSTER_UPDATE")
        M.advance(3)
        assert(Z.ride.state=="invited" and Z.ride.joined)
    """)
    if driver.globals().Z.RitualTick and rider.globals().Z.AcceptRitual:
        driver.execute('assert(Z.drive.queue[1].ritualUpdates)')
        rider.execute('assert(W.trip.line:IsVisible() and Z.ride.line.ahead==0 and Z.ride.line.helpers==2)')
    elif rider.globals().Z.AcceptRitual:
        rider.execute('assert(not W.trip.line:IsVisible() and not Z.ride.line)')
    driver.execute("""
        M.event("UNIT_SPELLCAST_SENT","player","Opal Ash","Cast-24",698)
        M.event("UNIT_SPELLCAST_START","player","Cast-24",698)
    """)
    forward(driver, rider)
    rider.execute('assert(Z.ride.state=="summoning" and W.toast:IsVisible())')
    driver.execute('M.event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-24",698); M.advance(3)')
    forward(driver, rider)
    rider.execute("""
        assert(Z.ride.state=="portal" and not Z.aura)
        C_SummonInfo = {GetSummonConfirmSummoner=function() return "River Mist" end}
        M.event("CONFIRM_SUMMON")
        M.advance(.4)
        assert(Z.aura:IsVisible() and Z.aura:GetAlpha()>.5)
        M.map=1453
        M.event("PLAYER_ENTERING_WORLD",false,false)
        assert(Z.ride.landed and not Z.aura:IsVisible())
        InitiateTrade=function(unit) M.trading=unit end
        W.Show("trip")
        W.trip.book:Click()
        assert(M.trading=="party1")
    """)
    for rt, name, mine, other in ((driver,"Opal Ash",0,12500), (rider,"River Mist",12500,0)):
        rt.execute("""
            local name,mine,other=...
            M.npc=name
            ERR_TRADE_COMPLETE="Trade complete!"
            GetPlayerTradeMoney=function() return mine end
            GetTargetTradeMoney=function() return other end
            M.event("TRADE_SHOW")
            M.event("TRADE_MONEY_CHANGED")
            assert(Z.trade.matched and Z.trade.exact and W.toast:IsVisible())
            M.event("TRADE_CLOSED")
            M.event("TRADE_CLOSED")
        """,name,mine,other)
    driver.execute('M.event("UI_INFO_MESSAGE",1,ERR_TRADE_COMPLETE); assert(#Z.drive.queue==0)')
    # The driver's payment notice may arrive before the rider's own confirmation.
    forward(driver, rider)
    rider.execute("""
        assert(Z.db.pass.count==9)
        M.event("UI_INFO_MESSAGE",1,ERR_TRADE_COMPLETE)
        M.event("UI_INFO_MESSAGE",1,ERR_TRADE_COMPLETE)
        M.advance(2)
        assert(Z.db.pass.count==10 and Z.summary.earned==2 and W.trip.rating:IsVisible())
        local label,history=Z.Reliability("river mist")
        assert(label and history.arrived==1 and history.replies==1)
        W.trip.stars[5]:Click()
        assert(Z.db.pass.history[1].stars==5 and not Z.Rate(1))
        W.passButton:Click()
        assert(W.pass.tier:GetText()=="Silver" and W.pass.rows[1].stars[5]:IsVisible())
    """)
    forward(rider,driver)
    driver.execute("assert(Z.char.driverRatings.sum==5 and Z.char.driverRatings.count==1)")
    driver.execute("""
        M.advance(3)
        assert(Z.char.fares[1].amount==12500 and Z.char.fares[1].reviews)
        W.Show("drive")
        W.shift.log:Click()
        W.log.list.rows[1].open:Click()
        W.log.detail.stars[2]:Click()
        assert(Z.char.fares[1].sent and Z.Score("rider","opal ash")==2)
        assert(M.sent[#M.sent].prefix=="ZUBER")
        M.advance(12)
    """)
    forward(driver, rider)
    rider.execute("""
        assert(Z.char.riderRatings.count==1 and Z.char.riderRatings.sum==2)
        local t=Z.Encode("T",Z.summary.trip.id,5)
        M.event("CHAT_MSG_ADDON","ZUBER",t,"WHISPER","River Mist")
        assert(Z.char.riderRatings.count==1)
        assert(Z.Score("driver","river mist")==5)
        W.Show("pass")
        assert(W.pass.asRider:GetText()=="2.0 / 5")
        assert(not W.pass.driverLabel:IsVisible() and not W.pass.average:IsVisible())
        W.Show("find")
        local b=W.rows[1]
        b:GetScript("OnEnter")(b)
        assert(W.ratingCard.shared.bar.score==5 and W.ratingCard.personal.bar.score==5)
        assert(b.d.samples==1)
    """)
    print("Passed Instant Match, automatic invite, summon, paid trade, driver history, Silver upgrade and two-way ratings.")
    return driver, rider


def call_to_ride():
    """A rider can volunteer interest without exposing private searches."""
    driver, rider = client("Night Ember"), client("Lemon Berry")
    driver.execute('M.map=1458; M.zone="Undercity"; W.Show("drive")')
    rider.execute("""
        SlashCmdList.ZUBER("uc")
        assert(W.match.call:IsVisible() and not Z.ride)
        local before=#M.sent
        W.match.call:Click()
        W.match.call:Click()
        assert(W.match.confirm and #M.sent==before)
        W.match.go:Click()
        assert(not W.match.confirm and not Z.net.watch and #M.sent==before)
        W.match.call:Click()
        M.advance(.5)
        W.match.call:Click()
        assert(M.sent[#M.sent].text=="CALL~1~A~F~Undercity")
        assert(not W.match.call:IsEnabled() and not Z.ride and #M.chat==0)
        W.match.go:Click()
        assert(Z.net.watch)
    """)
    forward(rider,driver)
    driver.execute("""
        M.advance(1)
        assert(Z.Scout().index.Undercity.calls==1 and not Z.drive.active and #M.invites==0)
        W.shift.scout:Click()
        assert(W.market.top.dest=="Undercity" and W.market.top.note:GetText()=="1 call in 5 min")
        W.market.back:Click()
        M.advance(3)
        W.setup.guard:Click()
        W.setup.start:Click()
        assert(Z.drive.active and #Z.drive.queue==0)
    """)
    forward(driver,rider)
    rider.execute("""
        M.advance(1.5)
        assert(not Z.net.watch and not Z.ride and not W.match.call:IsVisible())
        assert(W.match.d and W.match.d.name=="Night Ember")
        W.match.go:Click()
        assert(W.view=="trip" and not Z.ride)
        W.trip.book:Click()
        assert(Z.ride and Z.ride.price==10000)
    """)
    forward(rider,driver)
    driver.execute('assert(#Z.drive.queue==1 and Z.drive.queue[1].name=="Lemon Berry")')
    print("Passed confirmed call, scout, private alert and booking between two clients.")


def ritual_pace():
    """A sixth rider should see only a fresh measured pace on the public board."""
    driver, rider = client("Rift Caller"), client("Ember Rose")
    driver.execute("""
        M.raid=true
        M.group={"One Helper","Two Helper"}
        W.Show("drive")
        W.setup.start:Click()
        assert(Z.drive.active and Z.drive.crew==3)
    """)
    forward(driver, rider)
    rider.execute("""
        W.OpenChoices("Stormwind")
        local d=assert(Z.rows["rift caller"])
        assert(not d.intervals and W.choices.report.line==d and not W.choices.report.fastest)
    """)
    # Book against the same opening announcement. Private status packets
    # for these five passengers must never enter the observer's client.
    for name in ("Ash Bell", "Frost Oak", "Iris Vale", "Birch Wood", "Holly Moss"):
        passenger = client(name)
        driver.globals().M.cursor = 0
        forward(driver, passenger, public_only=True)
        passenger.execute('W.Show("find"); W.rows[1].book:Click(); W.trip.book:Click(); assert(Z.ride)')
        forward(passenger, driver)
    driver.execute("""
        M.advance(18)
        assert(#M.invites==5)
        for _,name in ipairs(M.invites) do table.insert(M.group,name) end
        M.event("GROUP_ROSTER_UPDATE")
        M.advance(2)
        function CheckInteractDistance() return true end
        -- Only a successful cast with another rider already waiting can
        -- provide a sample. Four real casts yield three distinct intervals.
        for i,delay in ipairs({0,14,10,12}) do
            if i>1 then M.advance(delay-3) end
            local row,cast=Z.drive.queue[i],"Cast-Pace-"..i
            assert(row.joinedForLine and row.state=="invited")
            M.event("UNIT_SPELLCAST_SENT","player",row.name,cast,698)
            M.event("UNIT_SPELLCAST_START","player",cast,698)
            M.event("UNIT_SPELLCAST_SUCCEEDED","player",cast,698)
            M.advance(3)
            assert(row.state=="arrived")
            if i<4 then assert(not Z.RitualPace()) end
        end
        M.advance(10)
        local ad
        for _,msg in ipairs(M.sent) do
            if msg.distribution=="CHANNEL" and msg.prefix=="ZUBER" then
                local kind,fields=Z.Decode(msg.text)
                if kind=="D" then ad=fields end
            end
        end
        assert(ad and ad[39]=="P1:3:10:14" and ad[13]=="1")
    """)
    forward(driver, rider, public_only=True)
    rider.execute("""
        M.advance(2)
        local d=assert(Z.rows["rift caller"])
        local p=W.choices
        assert(d.native and d.intervals==3 and d.queue==1 and p.report.fastest==d)
        assert(p.cards[1].time:IsVisible() and p.cards[1].time:GetText()=="20s - 28s")
        assert(p.solo.buttons[2].mode=="fastest")
        M.advance(46)
        assert(not Z.WaitRange(d) and not p.report.fastest and p.report.line==d)
        assert(p.solo.buttons[2].mode=="line" and p.cards[1].time:GetText()=="No time estimate")
        assert(not Z.ride and #M.chat==0)
    """)
    # A later heartbeat remains bookable but must not carry the old range.
    driver.execute("M.advance(110)")
    forward(driver, rider, public_only=True)
    rider.execute("""
        M.advance(2)
        local d=Z.rows["rift caller"]
        assert(d and not d.intervals and W.choices.report.cheapest==d)
        assert(W.choices.report.line==d and not W.choices.report.fastest)
    """)
    print("Passed measured ritual pace, live wait estimate and queue fallback across independent clients.")


def helper_board():
    warlock, helper = client("Moon Vale"), client("River Ash")
    warlock.execute("""
        W.Show("clickers")
        W.clickers.recruit:Click()
        W.clickers.post:Click()
    """)
    forward(warlock,helper)
    helper.execute("""
        M.class="MAGE"
        W.Show("clickers")
        assert(W.clickers.rows[1].title:GetText()=="Moon Vale")
        W.clickers.rows[1].go:Click()
        assert(not Z.ride)
    """)
    forward(helper,warlock)
    warlock.execute("""
        M.advance(2)
        local f=W.clickers.rows[1]
        assert(f.title:GetText()=="River Ash" and #M.invites==0)
        f.go:Click()
        assert(M.invites[1]=="River Ash")
        M.group={"River Ash","Other Helper"}
        M.advance(2)
        assert(not Z.drive.active)
    """)
    forward(warlock,helper)
    helper.execute("M.advance(2);assert(W.clickers.empty:IsVisible() and not Z.ride)")
    print("Passed clicker recruitment, private offer, explicit invite and withdrawal across two clients.")


def paid_crew():
    """A paid volunteer sees the same settlement as the driver, excluding tips."""
    driver, helper = client("Moon Vale"), client("River Ash")
    for rt in (driver,helper):
        rt.execute("""
            ChatFrame_OpenChat=function(line) draft=line end
            W.Show("clickers")
            p=W.clickers
            f=p.rows[1]
            P=Z.ClickerPay
        """)

    def advance(seconds):
        for rt in (driver,helper):
            rt.execute("M.advance(...)", seconds)
        forward(driver,helper)
        forward(helper,driver)
        for rt in (driver,helper):
            rt.execute("W.Draw()")

    driver.execute("""
        M.group={"Quiet Pine"}
        M.event("GROUP_ROSTER_UPDATE")
        p.recruit:Click()
        p.rate:Click()
        p.post:Click()
    """)
    helper.execute('M.class="MAGE"')
    advance(2)
    helper.execute("""
        assert(f.entry.terms.rate==20)
        assert(Z.SaveWhisper("warlock","Hi {name}! Where should we meet?"))
        f.chat:Click()
        assert(draft=="/w Moon-Vale [Zuber] Hi Moon! Where should we meet?")
        f.go:Click()
    """)
    advance(2)
    driver.execute("""
        assert(f.go.label:GetText()=="Invite + terms")
        f.go:Click()
        assert(#M.invites==1 and M.invites[1]=="River Ash")
    """)
    advance(2)
    helper.execute("""
        assert(f.decline:IsVisible() and not P.Helping())
        f.go:Click()
        assert(P.Helping())
    """)
    advance(2)
    driver.execute('M.group={"Quiet Pine","River Ash"}')
    helper.execute('M.group={"Moon Vale","Quiet Pine"}')
    for rt in (driver,helper):
        rt.execute('M.event("GROUP_ROSTER_UPDATE")')
    driver.execute('assert(Z.StartDrive("Stormwind",12500))')
    advance(4)
    driver.execute("""
        local row={name="Opal Sun",key="opal sun",addr="Opal Sun",id=Z.Id(6),shift=Z.drive.shift,
            state="arrived",dest="Stormwind",price=12500,amount=15000}
        Z.RecordFare(row)
        Z.ClickerReceipt(row)
        assert(row.helperCounted)
    """)
    advance(5)
    for rt in (driver,helper):
        rt.execute("""
            local r=assert(P.Records()[1])
            assert(r.started and r.base==12500 and r.count==1 and P.Amount(r)==2500)
            assert(#M.chat==0 and not Z.ride and not Z.trade)
        """)
    driver.execute("Z.StopDrive()")
    advance(4)
    helper.execute("""
        local r=assert(P.Records()[1])
        assert(r.ended and r.final and P.Amount(r)==2500 and not P.Helping())
        assert(#M.invites==0 and #M.chat==0)
    """)
    print("Passed two-client split agreement, private draft, tipped receipt and final crew pay.")


def audit():
    root = Path("Zuber")
    files = [p for p in root.rglob("*") if p.is_file()]
    assert not any(p.is_symlink() for p in root.rglob("*"))
    assert all(not part.startswith(".") for f in files for part in f.parts)
    assert (root / "Art/bitstream-vera-license.txt").is_file()
    toc = (root / "Zuber.toc").read_text(encoding="utf8")
    assert "## Interface: 16001" in toc
    assert {file.name for file in files if file.suffix == ".lua"} == {
        line for line in toc.splitlines() if line.endswith(".lua")}
    assert all(f.suffix in {".toc",".lua",".tga",".ttf",".txt"} for f in files)
    for f in files:
        if f.suffix == ".tga":
            data = f.read_bytes()
            w, h, bits = unpack_from("<HHB", data, 12)
            assert data[2] == 2 and bits==32 and len(data)>=18+w*h*4
            assert all(n and n & (n-1) == 0 for n in (w,h))
        elif f.suffix in {".lua", ".toc"}:
            source = f.read_text(encoding="utf8").lower()
            for forbidden in ("loadstring", "runmacro", "sendmail(", "accepttrade(", "mock.", "dofile("):
                assert forbidden not in source, (f, forbidden)
            if f.name != "Network.lua":
                assert "wuber" not in source and "wyft" not in source
    print(f"Checked {len(files)} release files and the TOC.")


if __name__ == "__main__":
    for test in ("scenarios", "ui", "network", "driver", "journey", "motion", "match", "discovery", "reputation",
                 "clickers","reach","recovery","realm","whispers","coverage","prompt","fare","search","ratings",
                 "matching16","discovery16","resume","instant","market","fareguide","scout",
                 "perf20","calls20","fair20","quiet303","slots303","rotating303","ratings21","network21",
                 "shared_network","passport","worldmap","shift","entrances","focused","crew22","fair22","guide",
                 "ritual23","fare23","capacity23","clickpay23","local23","earnings23","routes23","actions23","perf23",
                 "stops24","tracker24","dispatch24","helper24","alerts24","network24","perf24",
                 "suggestions25","choices25","discovery25","recovery25","demand25","proof25","perf25",
                 "launchers26","nearby26","express26","alerts26","trends26","opportunity26","network26","perf26",
                 "queue28","ledger28","crewlist28","trip28","studio28","outlook28","perf28",
                 "map29","search29","travel29","companion29","perf29","soak29",
                 "explore30","express30","forecast30","perf30",
                 "crew31","setup31","navigation31","recovery31","receipt31","comfort31","partial311",
                 "directory32","groups32","crew32","shoutouts33","booking331","directory331"):
        LuaRuntime().execute(f'dofile("tests/{test}.lua")')
    pair()
    shared_board()
    paid_trip()
    ritual_pace()
    helper_board()
    paid_crew()
    call_to_ride()
    runpy.run_path("tests/native_trips.py", run_name="__main__")
    runpy.run_path("tests/free_trip.py", run_name="__main__")
    runpy.run_path("tests/rehearsal30.py", run_name="__main__")
    audit()
