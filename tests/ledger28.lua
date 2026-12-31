-- Exercise the same receipts, helper messages and shift hooks as the game.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local Z=M.load()
M.login()
M.advance(15)
local D,P=Z.drive,Z.ClickerPay
local a,b="Ash Birch","Rose Sky"
local offline
function UnitIsConnected(unit) return unit~=offline end
function GetPlayerTradeMoney() return 0 end
function GetTargetTradeMoney() return M.received end
local function packet(name,body)
    M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",name)
end
local function offer(name,rate)
    local code="z"..rate.."x15:AsDfGhJK"
    assert(P.Offer({name=name,key=Z.Key(name),addr=name,terms=P.Terms(code)}))
    for _,r in ipairs(P.Records()) do
        if r.name==name and not r.ended then return r end
    end
    error("missing seat")
end
local function accept(r)
    packet(r.name,"H~1~HA~"..r.id)
    assert(r.accepted)
end
local function fare(name)
    local id=Z.Id(6)
    packet(name,Z.Encode("R",id,D.dest,D.price))
    local row=assert(D.queue[1])
    assert(row.id==id and row.name==name)
    row.state="arrived"
    return row
end
local function close(row,amount)
    M.npc,M.received=row.name,amount
    M.event("TRADE_SHOW")
    M.event("TRADE_MONEY_CHANGED")
    M.event("TRADE_CLOSED")
    M.event("TRADE_CLOSED")
    assert(Z.trade and Z.trade.row==row and Z.trade.closed)
end
local function confirm()
    M.event("UI_INFO_MESSAGE",0,"Trade complete.")
    M.event("UI_INFO_MESSAGE",0,"Trade complete.")
end

-- Reading a legacy shift must never turn an unknown cut into zero. Reuse
-- one result table to catch stale fields when changing between recaps.
local function old(cut)
    return {dest="Stormwind",at=GetServerTime(),seconds=120,openSeconds=60,
        total=10000,tips=2500,count=2,returns=0,accrued=cut}
end
Z.char.shifts={old(1500),old(),old(-1),old(7501),old(1.5),old("bad")}
local history=Z.Shifts()
local out={}
assert(#history==6 and not Z.ShiftLedger(nil))
assert(Z.ShiftLedger(history[1],out)==out and out.net==8500 and out.perHour==510000)
for i=2,#history do
    local v=Z.ShiftLedger(history[i],out)
    assert(v.gross==10000 and v.base==7500 and v.tips==2500 and v.count==2)
    assert(v.accrued==nil and v.net==nil and v.perHour==nil)
end

M.group={a,b}
M.event("GROUP_ROSTER_UPDATE")
Z.char.autoInvite=false
local one,two=offer(a,20),offer(b,30)
accept(one)
assert(Z.StartDrive("Stormwind",10003))
local first=D.shift
M.advance(6)
local e=Z.ShiftLedger(first,out)
assert(e.net==0 and e.accrued==0 and e.open==6 and not e.perHour)

-- A helper accepting after close must wait for the next base fare.
local row=fare("Iris Cloud")
close(row,12000)
accept(two)
M.advance(1)
assert(first.total==0 and one.base==0 and two.base==0)
confirm()
assert(one.base==10003 and two.base==0,"late acceptance credited a prior trade")
Z.ClickerReceipt(row)
Z.ShiftReceipt(row)
Z.SettleFare(row,13000)
local v=Z.ShiftLedger(first)
assert(v.gross==12000 and v.base==10003 and v.tips==1997 and v.count==1)
assert(v.accrued==2000 and v.net==10000 and not v.perHour)

M.advance(3)
row=fare("Dawn Vale")
close(row,10003)
confirm()
assert(P.Amount(one)==4001 and P.Amount(two)==3000)
assert(first.accrued==7001,"crew rounding is cumulative per contract")
M.advance(4)
row=fare("June Rain")
assert(Z.DriverAction(row,"done") and Z.ResolveFare(row.entry,"manual"))
assert(first.count==2 and first.total==22003 and first.accrued==7001)

-- Failed trade is ignored. A retry on the same row uses the new crew.
M.advance(4)
row=fare("Light Fern")
close(row,11000)
M.event("TRADE_REQUEST_CANCEL")
assert(not Z.trade and not one.hold and not two.hold and first.count==2)
close(row,11000)
assert(one.hold and two.hold)
offline="party1"
close(row,13000)
assert(not one.hold and two.hold==Z.trade,"new trade retained a stale hold")
offline=nil
M.advance(1)
confirm()
assert(one.base==20006 and two.base==20006 and first.accrued==10002)
assert(first.total==35003 and first.count==3)

-- A valid helper leaves after closing, before the delayed trade result.
M.advance(4)
row=fare("Dusk Mist")
close(row,11000)
packet(a,"H~1~HX~"..one.id)
M.advance(2)
assert(one.ended and one.hold and not P.Mark(one))
confirm()
assert(not one.hold and one.base==30009 and two.base==30009)
assert(first.accrued==P.Amount(one)+P.Amount(two))
local due=first.accrued
assert(P.Mark(one) and first.accrued==due,"private note changed an accrual")
M.advance(45)
v=Z.ShiftLedger(first)
assert(v.open>=60 and v.perHour==math.floor((v.gross-due)*3600/v.open+.5))

-- A new contract with an old helper gets its own percentage and clock.
local replacement=offer(a,10)
accept(replacement)
M.advance(4)
row=fare("Rain Cloud")
close(row,20000)
Z.StopDrive()
assert(replacement.hold and two.hold and first.accrued==due)
M.advance(1)
assert(Z.StartDrive("Ironforge",0))
local second=D.shift
confirm()
assert(replacement.base==10003 and two.base==40012 and first.count==5)
assert(first.accrued==P.Amount(one)+P.Amount(two)+P.Amount(replacement))
assert(second.accrued==0 and second.total==0 and D.earned==0)
v=Z.ShiftLedger(first,out)
assert(v.gross==66003 and v.base==50015 and v.tips==15988 and v.net==v.gross-first.accrued)
local frozen=v.net
M.advance(6)
row=fare("Olive Leaf")
assert(Z.DriverAction(row,"done"))
v=Z.ShiftLedger(second,out)
assert(v.count==1 and v.gross==0 and v.accrued==0 and v.net==0 and not v.perHour)
Z.StopDrive()
local char=Z.char
Z.char={}
assert(#Z.Shifts()==0)
Z.char=char
assert(Z.ShiftLedger(Z.Shifts()[2]).net==frozen)
local frames,sends=#M.frames,#M.sent
local before=os.clock()
for i=1,10000 do
    assert(Z.ShiftLedger(first,out)==out and out.net==frozen)
end
local elapsed=(os.clock()-before)*1000
assert(#M.frames==frames and #M.sent==sends and #M.invites==0 and #M.chat==0)

-- Reject impossible increases in a helper statement, even if the new
-- cumulative total on its own would be within the legal range.
local card={name=a,key=Z.Key(a),addr=a,id="ZXFadsLK",terms=P.Terms("z20x15:AsDfGhJK")}
assert(P.Answer(card,true))
local clock=GetServerTime()
local function statement(seq,base,n)
    packet(a,Z.Encode("H","HP",card.id,seq,"live",base,n,clock))
end
statement(1,500,1)
assert(card.pay.seq==1)
statement(2,501,3)
statement(3,100000500,2)
assert(card.pay.seq==1 and card.pay.base==500)
statement(4,502,3)
assert(card.pay.seq==4 and card.pay.base==502)
print(("Shift ledger passed: delayed trades, rate changes, rounding and 10,000 local reads in %.2f ms."):format(elapsed))
