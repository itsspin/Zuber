-- A pairing is not a game event. Require a real prompt from the matched
-- Warlock before showing an effect. Observing it never answers or checks in.
local M=dofile("tests/Client.lua")
local name,stop="Rose Sky","Blackrock Depths"
M.class,M.group="PRIEST",{name,"Moss Vale","Fern Bell","Ash Grove"}
function UnitClass(unit)
    local c=(unit=="party1" or unit=="party4") and "WARLOCK" or M.class
    return c,c
end
local target
function UnitIsUnit(unit,other) return unit==target and other=="player" end
local hooks,who,left={},nil,nil
local function never() error("The player must answer.") end
C_SummonInfo={
    GetSummonConfirmSummoner=function() return who end,
    GetSummonConfirmTimeLeft=function() return left end,
    ConfirmSummon=never, CancelSummon=never,
}
function hooksecurefunc(obj,key,fn)
    if obj==C_SummonInfo then hooks[key]=fn end
end
ZuberDB={setupDone=true}
local Z=M.load()
M.login()
M.advance(15)
local W,P=Z.ui,Z.party
local function post(i,msg)
    M.event("CHAT_MSG_ADDON","ZUBER_P",msg,"PARTY",M.group[i])
end
local s=GetServerTime()
for i,role in ipairs({"W","C","C","W"}) do post(i,table.concat({"1",s,role,stop},"~")) end
W.OpenRally("brd")
W.rally.primary:Click()
local sent=#M.sent
local function summon(w)
    who=w
    M.event("CONFIRM_SUMMON")
end
summon(name)
assert(not Z.rallyPrompt and not Z.aura and W.window:IsVisible())
local function pair()
    post(1,table.concat({"3",GetServerTime(),"A",s,P.Mine().stamp,Z.me},"~"))
    assert(Z.Rally.Board(stop).mine.claim)
end
pair()
assert(not Z.aura and not Z.rallyPrompt)
for _,bad in ipairs({"Ash Grove","Rose Sky-CAMWOW9999","Rose-Sky-Wrong","Rose"}) do
    summon(bad)
    assert(not Z.rallyPrompt and not Z.aura and W.window:IsVisible())
end
M.secret=name
summon(name)
assert(Z.rallyPrompt and not Z.rallyPrompt.live)
hooks.CancelSummon()
M.secret=nil
M.advance(3)
assert(not Z.rallyPrompt and not Z.aura)
target="party4target"
M.event("UNIT_SPELLCAST_START","party4","other",698)
M.event("UNIT_SPELLCAST_START","party1","other",698)
target="party1target"
M.event("UNIT_SPELLCAST_CHANNEL_START","party1","other",123)
assert(not W.toast:IsVisible())
M.event("UNIT_SPELLCAST_START","party1","cast",698)
assert(W.toast:IsVisible() and W.toast.title:GetText()=="Ritual started" and not Z.aura)
local serial=W.toast.serial
M.event("UNIT_SPELLCAST_CHANNEL_START","party1","cast",698)
assert(W.toast.serial==serial)
left=110
summon(nil)
who="Rose-Sky"
M.advance(1)
assert(Z.rallyPrompt.live and Z.aura:IsVisible() and not Z.IsOpen())
M.advance(47)
assert(not Z.Rally.Board(stop).mine.claim and Z.aura.hold and not Z.aura:GetScript("OnUpdate"))
assert(W.tracker.note:GetText():find("prompt"))
Z.db.reducedMotion=true
Z.RefreshAura()
M.advance(1)
assert(Z.aura.quiet and Z.aura:IsVisible() and not Z.aura:GetScript("OnUpdate"))
hooks.CancelSummon()
assert(not Z.rallyPrompt and not Z.aura:IsVisible() and not P.Mine().accepted)
pair()
summon(name)
left=0
M.advance(2)
assert(not Z.rallyPrompt and not Z.aura:IsVisible())
left=90
summon(name)
assert(Z.aura:IsVisible())
M.event("CANCEL_SUMMON")
assert(not Z.rallyPrompt and not Z.aura:IsVisible())
summon(name)
hooks.ConfirmSummon()
M.event("CANCEL_SUMMON")
M.event("PLAYER_ENTERING_WORLD")
M.advance(1)
assert(not Z.aura:IsVisible() and P.Mine().state=="N" and P.Mine().accepted)
assert(W.tracker.note:GetText():find("At the stop"))
assert(not Z.ride and not Z.summary and Z.db.pass.count==0 and #M.sent==sent and #M.chat==0)
W.tracker:Click()
assert(W.rally.role:GetText()=="SUMMON ACCEPTED")
W.rally.primary:Click()
assert(P.Mine().state=="D" and #M.sent==sent+1 and not Z.Rally.Board(stop).mine.claim)
M.advance(1)
assert(P.Share(stop,"N"))
pair()
summon(nil)
M.group={}
M.event("GROUP_LEFT")
who=name
M.advance(3)
assert(not Z.rallyPrompt and not Z.aura:IsVisible() and not W.tracker:IsVisible())
print("Passed matched Rally ritual, prompt lifetime, cancel, accept and deliberate arrival.")
