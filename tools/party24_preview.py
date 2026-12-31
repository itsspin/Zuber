"""Run five isolated Lua clients. Render the real party view after a late join."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


PLAYERS = ("Ember Vale", "Sage Rowan", "Kestrel Bell", "Finn West", "Nova Star")


def client(name, group):
    rt = LuaRuntime()
    rt.execute("""
        M=dofile("tests/Client.lua")
        M.player,M.group=...
        local classes={Ember="WARLOCK",Sage="DRUID",Kestrel="WARRIOR",Finn="MAGE",Nova="PRIEST"}
        function UnitClass(unit)
            local first=UnitName(unit)
            local token=first and classes[first:match("^%S+")]
            return token,token
        end
        function UnitIsGroupLeader(unit)
            local first=UnitName(unit)
            return first and first:match("^Kestrel")~=nil
        end
        M.class=UnitClass("player")
        ZuberDB={setupDone=true}
        Z=M.load()
        M.login()
        M.advance(14)
        W=Z.ui
        W.OpenParty("brd")
    """, name, rt.table_from(group))
    return rt


def updates(rt):
    return [p for p in rt.globals().M.sent.values() if p.prefix == "ZUBER_P"]


def forward(src, others):
    sender = src.globals().M.player
    packet = updates(src)[-1]
    assert packet.distribution == "PARTY" and not packet.target
    for recipient in others:
        if recipient is not src:
            recipient.globals().M.event("CHAT_MSG_ADDON", packet.prefix, packet.text, "PARTY", sender)


def show(rt, name):
    rt.execute("W.Draw() M.advance(.3)")
    render(rt.globals().M, Path("Preview") / (name + "-24.png"), scale=1.25)


def main():
    late = client(PLAYERS[-1], [])
    late.execute('W.party.input:SetText("")')
    show(late, "Party-Solo")
    group = [client(name, [p for p in PLAYERS[:-1] if p != name]) for name in PLAYERS[:-1]]
    for member, state in zip(group, "WCNT"):
        member.execute("W.party.options[...]:Click()", state)
        forward(member, group)
        member.execute("W.window:Hide()")
    # The fifth player misses the broadcasts and requests existing check-ins.
    for rt in group + [late]:
        name = rt.globals().M.player
        peers = rt.table_from([p for p in PLAYERS if p != name])
        rt.execute('M.advance(30) M.group=... M.event("GROUP_ROSTER_UPDATE")', peers)
    late.execute('M.event("GROUP_JOINED") W.OpenParty("ubrs") W.party.sync:Click()')
    assert len(updates(late)) == 1
    forward(late, group)
    for member in group:
        member.execute("M.advance(6)")
        original, replay = updates(member)
        assert original.text == replay.text
        forward(member, group + [late])
    late.execute("M.advance(6) assert(W.party.switch:IsVisible())")
    show(late, "Party-Follow")
    late.execute("W.party.switch:Click()")
    show(late, "Party")
    late.execute("W.party.options.C:Click()")
    forward(late, group)
    for rt in group + [late]:
        rt.execute("""
            local b=Z.party.Board("Blackrock Depths")
            assert(b.casters==1 and b.helpers==2 and b.need==1 and b.shared==5)
            assert(not Z.ride and #M.chat==0 and #M.invites==0)
            M.advance(150)
            local remaining=Z.party.Board("Blackrock Depths").shared
            assert(remaining==1, "sync must not renew an old check-in")
        """)


if __name__ == "__main__":
    main()
