"""Two isolated clients. A free booking should settle without a trade."""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from check import client, forward


def free_trip(driver_first):
    driver, rider = client("River Mist"), client("Opal Ash")
    driver.execute("""
        M.group={"One Helper","Two Helper"}
        W.Show("drive")
        W.setup.fare:SetText("0.00")
        W.setup.start:Click()
        assert(Z.drive.active and Z.drive.price==0 and Z.char.autoInvite)
    """)
    forward(driver, rider)
    rider.execute("""
        M.map=1455
        M.class="MAGE"
        InitiateTrade=function() error("no trade for a free ride") end
        SlashCmdList.ZUBER("match Stormwind")
        assert(W.view=="trip" and W.quote and W.quote.price==0)
        W.trip.book:Click()
        assert(Z.ride and Z.ride.price==0)
    """)
    forward(rider, driver)
    driver.execute("""
        M.advance(3)
        row=assert(Z.drive.queue[1])
        assert(row.native and row.price==0 and #M.invites==1 and M.invites[1]=="Opal Ash")
        table.insert(M.group,"Opal Ash")
        M.event("GROUP_ROSTER_UPDATE")
        landing=Z.Encode("L",row.id)
        M.event("CHAT_MSG_ADDON","ZUBER",landing,"WHISPER","Opal Ash")
        assert(not row.entry and row.state=="invited","landing before ritual")
    """)
    forward(driver, rider)
    rider.execute("""
        M.group={"River Mist","One Helper","Two Helper"}
        M.event("GROUP_ROSTER_UPDATE")
        M.advance(3)
        assert(Z.ride.state=="invited" and Z.ride.joined)
    """)
    driver.execute("""
        M.event("UNIT_SPELLCAST_SENT","player","Opal Ash","Cast-Free",698)
        M.event("UNIT_SPELLCAST_START","player","Cast-Free",698)
    """)
    forward(driver, rider)
    rider.execute('assert(Z.ride.state=="summoning")')
    driver.execute("""
        M.event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-Free",698)
        M.advance(3)
        M.event("CHAT_MSG_ADDON","ZUBER",landing,"WHISPER","Other Rider")
        local wrong=row.id=="abCDef" and "ghIJkl" or "abCDef"
        M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("L",wrong),"WHISPER","Opal Ash")
        assert(not row.entry and row.state=="portal","unrelated landing")
    """)
    forward(driver, rider)
    rider.execute("""
        assert(Z.ride.state=="portal")
        C_SummonInfo={GetSummonConfirmSummoner=function() return "River Mist" end}
        M.event("CONFIRM_SUMMON")
        M.advance(.4)
        assert(Z.aura:IsVisible())
    """)
    if driver_first:
        # The warlock can see the rider arrive before their loading screen clears.
        driver.execute("assert(Z.DriverArrived(row.key) and row.entry and #Z.drive.queue==0)")
        forward(driver, rider)
        rider.execute("assert(Z.ride and Z.db.pass.count==0 and not Z.trade)")
    rider.execute("""
        M.map=1453
        M.event("PLAYER_ENTERING_WORLD",false,false)
        M.event("PLAYER_ENTERING_WORLD",false,false)
        M.advance(2)
        assert(not Z.ride and not Z.trade and not Z.aura:IsVisible())
        assert(Z.db.pass.count==1 and Z.summary.price==0 and W.trip.rating:IsVisible())
        W.trip.stars[5]:Click()
        assert(Z.db.pass.history[1].stars==5)
    """)
    forward(rider, driver)
    driver.execute("""
        M.event("CHAT_MSG_ADDON","ZUBER",landing,"WHISPER","Opal Ash")
        M.advance(3)
        assert(#Z.drive.queue==0 and #Z.char.fares==1 and row.entry.amount==0)
        assert(not Z.trade and not next(Z.char.blocks) and not Z.ResolveFare(row.entry,"block"))
        assert(Z.drive.shift.count==1 and Z.drive.shift.total==0 and Z.drive.shift.tips==0)
        assert(Z.char.driverRatings.count==1 and Z.char.driverRatings.sum==5)
        W.OpenLog()
        W.log.list.rows[1].open:Click()
        assert(W.log.detail.status:GetText()=="Free ride")
        assert(not W.log.detail.block:IsVisible() and not W.log.detail.paid:IsVisible())
        W.log.detail.stars[4]:Click()
        assert(row.entry.sent and Z.Score("rider","opal ash")==4)
    """)
    forward(driver, rider)
    rider.execute("""
        assert(Z.char.riderRatings.count==1 and Z.char.riderRatings.sum==4)
        assert(Z.Score("driver","river mist")==5 and Z.db.pass.count==1)
    """)


if __name__ == "__main__":
    free_trip(False)
    free_trip(True)
    print("Passed free summon, both landing orders, duplicate rejection and two-way ratings.")
