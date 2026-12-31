"""Render the actual helper shift using two isolated offline clients."""
from pathlib import Path

from check import client, forward
from render import render


def scenes():
    output = Path("Preview")
    output.mkdir(exist_ok=True)
    driver, helper = client("Summer Rain"), client("Winter Thaw")

    def wait(seconds):
        for rt in (driver, helper):
            rt.execute("M.advance(...) W.Draw()", seconds)

    def show(name):
        helper.execute("W.Draw() M.advance(.25)")
        render(helper.globals().M, output / (name + ".png"), scale=1.25)

    for runtime in (driver, helper):
        runtime.execute('M.cursor=#M.sent W.Show("clickers") p=W.clickers f=p.rows[1]')
    helper.execute('M.class="MAGE"')
    driver.execute("p.recruit:Click() p.rate:Click() p.length:Click() p.post:Click()")
    forward(driver, helper)
    wait(2)
    helper.execute("f.go:Click()")
    forward(helper, driver)
    wait(2)
    driver.execute("f.go:Click()")
    forward(driver, helper)
    wait(2)
    helper.execute('f.go:Click() M.group={"Summer Rain"}')
    forward(helper, driver)
    driver.execute('M.group={"Winter Thaw","Other Helper"}')
    wait(4)
    forward(driver, helper)
    driver.execute("""
        assert(Z.StartDrive("Stormwind",12500))
        function fare()
            Z.RecordFare({key="iris dew",name="Iris Dew",addr="Iris Dew",state="arrived",dest="Stormwind",
                id=Z.Id(6),price=12500,amount=15000,shift=Z.drive.shift})
        end
    """)
    wait(4)
    forward(driver, helper)
    for _ in range(7):
        wait(102)
        driver.execute("fare()")
        wait(4)
        forward(driver, helper)
    wait(16)
    helper.execute('assert(p.shift:IsVisible() and p.shift.amount:GetText()=="1g 75s")')
    show("Helper-24")
    helper.execute('W.tracker.name="HelperTracker" W.window:Hide()')
    wait(2)
    render(helper.globals().M, output / "Helper-tracker-24.png", scale=1.5, root_name="HelperTracker")
    helper.execute('W.tracker:Click() assert(p.shift:IsVisible())')
    wait(119)
    show("Helper-quiet-24")
    driver.execute("Z.StopDrive()")
    wait(3)
    forward(driver, helper)
    wait(2)
    helper.execute("assert(f.mark:IsVisible()) f.mark:Click()")
    wait(6)
    show("Settlement-24")


if __name__ == "__main__":
    scenes()
