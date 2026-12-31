"""Offline native-network tests. Run from the project root with Python and Lupa."""
from pathlib import Path
import sys
from unittest.mock import patch

from lupa.lua51 import LuaRuntime

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import check


def session(name, route=None, offset=False):
    """No shared membership if route is specified. Each client owns its channel IDs."""
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.execute("""
        M=dofile("tests/Client.lua")
        print=function() end
        local name,route,offset=...
        M.player=name
        if offset then M.channels.Unrelated=3 end
        local join=JoinTemporaryChannel
        JoinTemporaryChannel=function(channel,...)
            if route=="ZuberA2" and channel=="ZuberA" then
                -- The server can refuse a full channel and leave a numbered slot.
                M.full=(M.full or 0)+1
                M.channels[channel]=11
                C_Timer.After(.05,function()
                    M.event("CHAT_MSG_CHANNEL_NOTICE","CHANNEL_FULL","","","11. "..channel,"","","",11,channel)
                end)
                return true
            end
            if route and channel~=route then return false end
            return join(channel,...)
        end
        JoinChannelByName=JoinTemporaryChannel
        local send=C_ChatInfo.SendAddonMessage
        C_ChatInfo.SendAddonMessage=function(prefix,body,dist,target)
            local result=send(prefix,body,dist,target)
            if dist=="CHANNEL" then
                local _,channel=GetChannelName(target)
                M.sent[#M.sent].channel=channel
            end
            return result
        end
        Z=M.load("Zuber")
        M.login()
        M.advance(15)
        W=Z.ui
        if route then
            assert(M.channels[route],"did not join "..route)
            if route=="ZuberA2" then assert(M.full==1,"expected one refused primary join") end
        end
        if offset then assert(M.channels.Unrelated==3) end
    """, name, route, offset)
    return rt


def paid_trip(route):
    clients = []

    def create(name):
        rt = session(name, route, offset=bool(clients))
        clients.append(rt)
        return rt

    # Reuse the complete invite, ritual, trade, pass and two-way rating scenario.
    with patch.object(check, "client", create):
        check.paid_trip()
    driver, rider = clients
    assert driver.globals().M.channels[route] != rider.globals().M.channels[route]
    for rt in clients:
        rt.execute("""
            local route,aboutDriver=...
            local reviews=0
            for _,p in ipairs(M.sent) do
                assert(p.prefix=="ZUBER","non-native packet "..p.prefix.." "..p.text)
                if p.distribution=="CHANNEL" then
                    assert(p.channel==route,"packet on unavailable channel")
                else
                    assert(p.distribution=="WHISPER")
                    if p.text:match("^T~") then
                        reviews=reviews+1
                        if aboutDriver then assert(p.text:match("~5~driver$"),"wrong review role") end
                    end
                end
            end
            assert(reviews==1,"expected a single private review")
        """, route, rt is rider)
    print(f"Passed complete native-only trip via {route}, with different local channel IDs.")


def late_browser():
    """A late arrival must find a driver without waiting for a periodic ad."""
    driver = session("Moon Stone", "ZuberA")
    rider = session("River Cloud", "ZuberA", offset=True)
    driver.execute("""
        M.group={"One Helper","Two Helper"}
        W.Show("drive")
        W.setup.start:Click()
        assert(Z.drive.active)
        M.advance(12)
        M.cursor=#M.sent
    """)
    rider.execute('M.advance(12); W.Show("find"); assert(not next(Z.rows))')
    for _ in range(15):
        check.forward(rider, driver)
        driver.execute("M.advance(1)")
        check.forward(driver, rider)
        rider.execute("M.advance(1)")
        if rider.globals().Z.rows["moon stone"]:
            break
    driver.execute("""
        local replied=false
        for _,p in ipairs(M.sent) do
            assert(p.prefix=="ZUBER","driver responded outside the native network")
            if p.distribution=="WHISPER" and p.target=="River Cloud" and p.text:match("^D~") then
                replied=true
            end
        end
        assert(replied,"missing direct driver reply")
    """)
    rider.execute("""
        local queried=false
        for _,p in ipairs(M.sent) do
            if p.prefix=="ZUBER" and p.channel=="ZuberA" and p.text:match("^Q~") then queried=true end
        end
        assert(queried and Z.rows["moon stone"] and W.rows[1].d==Z.rows["moon stone"])
        assert(not Z.ride and #M.chat==0)
    """)
    print("Passed native discovery after missing the original driver announcement.")


def offers(rt, kind):
    packets = [p for p in rt.globals().M.sent.values()
               if p.distribution == "CHANNEL" and p.text.startswith(kind + "~")]
    assert any(p.prefix == "ZUBER" and p.channel == "ZuberA" for p in packets), kind
    assert any(p.prefix == "WUBER" and p.channel.startswith("Wuber") for p in packets), kind
    return packets


def dual_delivery():
    """Duplicate delivery in either order must produce one bookable driver."""
    driver = session("Cloud Star")
    driver.execute("""
        M.group={"One Helper","Two Helper"}
        W.Show("drive")
        W.setup.start:Click()
        assert(Z.drive.active and not Z.drive.short)
        M.advance(5)
    """)
    listings = offers(driver, "D")

    def deliver(rider, packet):
        m = rider.globals().M
        channel_id = m.channels[packet.channel]
        assert channel_id, packet.channel
        m.event("CHAT_MSG_ADDON", packet.prefix, packet.text, "CHANNEL", "Cloud Star",
                None, None, channel_id, packet.channel)

    for native_first in (True, False):
        rider = session("Stone Leaf", offset=True)
        for p in sorted(listings, key=lambda p: (p.prefix == "ZUBER") != native_first):
            for _ in range(2):
                deliver(rider, p)
        rider.execute("""
            W.Show("find")
            M.advance(.2)
            local _,count=Z.List()
            assert(count==1 and W.rows[1].d==Z.rows["cloud star"] and not W.rows[2].d)
            W.rows[1].book:Click()
            W.trip.book:Click()
            assert(Z.ride and Z.ride.state=="requesting")
            local requests=0
            for _,p in ipairs(M.sent) do
                if p.text:match("^R~") then
                    requests=requests+1
                    assert(p.prefix=="ZUBER" and p.distribution=="WHISPER" and p.target=="Cloud Star")
                end
            end
            assert(requests==1,"duplicate booking")
        """)
    driver.execute('W.service.stop:Click(); M.advance(5); assert(not Z.drive.active)')
    closing = offers(driver, "X")
    for prefix in ("ZUBER", "WUBER"):
        observer = session("Wild Leaf", offset=True)
        for p in listings:
            deliver(observer, p)
        observer.execute('assert(Z.rows["cloud star"])')
        # Either close packet must remove the row even if its twin goes missing.
        deliver(observer, next(p for p in closing if p.prefix == prefix))
        for p in listings:
            deliver(observer, p)
        observer.execute('assert(not next(Z.rows),"a delayed duplicate reopened a closed listing")')
    print("Passed dual announcements, deduplication in both orders, native booking and dual close.")


def native_features():
    for scenario in (check.helper_board, check.call_to_ride):
        clients=[]
        def create(name):
            rt=session(name, "ZuberA", offset=bool(clients))
            clients.append(rt)
            return rt
        with patch.object(check, "client", create):
            scenario()
        for rt in clients:
            for packet in rt.globals().M.sent.values():
                assert packet.prefix=="ZUBER", packet.text
                if packet.distribution=="CHANNEL":
                    assert packet.channel=="ZuberA"
    print("Passed native-only clicker recruitment, driver call and booking.")


def main():
    paid_trip("ZuberA")
    paid_trip("ZuberA2")
    late_browser()
    dual_delivery()
    native_features()


if __name__ == "__main__":
    main()
