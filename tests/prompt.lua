-- A live aura follows the real prompt, independently of remote trip updates.
local M=dofile("tests/Client.lua")
local Z=M.load()
local callbacks,n,who,left={},0,"Azure Light",nil
local function check(value,what)
    assert(value,what)
    n=n+1
end
local function noAnswer() error("The addon must not accept or decline a summon.") end
C_SummonInfo={
    GetSummonConfirmSummoner=function() return who end,
    GetSummonConfirmTimeLeft=function() return left end,
    ConfirmSummon=noAnswer,
    CancelSummon=noAnswer,
}
function hooksecurefunc(obj,key,callback)
    if obj==C_SummonInfo then callbacks[key]=callback end
end
M.login()
M.advance(15)
local function packet(text)
    M.event("CHAT_MSG_ADDON","WUBER",text,"WHISPER","Azure Light")
end
local function book()
    M.group,M.map,M.x,M.y={},1453,.41,.58
    M.advance(4)
    packet("D~1~Ironforge~1455~500~520~15000~~open~3~2~A")
    assert(Z.Request(Z.rows["azure light"]))
    M.group={"Azure Light"}
    M.event("GROUP_ROSTER_UPDATE")
    packet(Z.Encode("S",Z.ride.id,"portal"))
end
local function show()
    M.event("CONFIRM_SUMMON")
    M.advance(.5)
end
local function still()
    return Z.aura:IsVisible() and Z.aura:GetAlpha()>.4 and not Z.aura:GetScript("OnUpdate")
end
local function gone()
    return not Z.aura:IsVisible() and not Z.aura:GetScript("OnUpdate")
end
local function count(kind)
    local c=0
    for _,p in ipairs(M.sent) do if p.text:sub(1,3)==kind.."~1" then c=c+1 end end
    return c
end

check(callbacks.CancelSummon and callbacks.ConfirmSummon,"both game decisions are observed")
book()
check(not Z.aura,"remote status creates no effect")
Z.PreviewAura()
M.advance(.7)
left=100
show()
M.advance(4)
check(still(),"real prompt takes over from the preview and holds without animation work")
local frames=#M.frames
local elapsed=Z.aura.time
check(not Z.PreviewAura() and Z.aura.time==elapsed,"preview cannot replace a live prompt")
M.advance(35)
check(still() and #M.frames==frames and Z.aura.time==elapsed,"a long wait has no animation churn")
packet(Z.Encode("S",Z.ride.id,"failed"))
check(still(),"an out-of-order failure cannot dismiss a real prompt")
for _,stage in ipairs({"arrived","done","paid"}) do
    packet(Z.Encode("S",Z.ride.id,stage))
    check(still() and Z.ride and Z.ride.state=="portal" and not Z.summary,
        "remote "..stage.." cannot advance a live prompt")
end
callbacks.CancelSummon()
check(gone() and not Z.ride.summonAt and Z.ride.state=="invited","decline hook removes the aura immediately")
M.event("CANCEL_SUMMON")
check(gone() and count("Y")==0,"late cancellation event never acknowledges a decline")
show()
M.advance(3)
check(still() and #M.frames==frames,"a repeat summon reuses the same textures")
Z.db.reducedMotion=true
Z.RefreshAura()
M.advance(1)
check(still() and Z.aura.quiet and not Z.aura.regions[3]:IsVisible(),"reduced motion settles with no sparks")
Z.db.auraOff=true
Z.RefreshAura()
check(gone(),"off removes the live effect")
Z.db.auraOff=false
Z.RefreshAura()
M.advance(3)
check(still(),"re-enabling during the prompt restores the rim")
callbacks.ConfirmSummon()
callbacks.ConfirmSummon()
check(gone() and Z.ride.acceptedSummon and count("Y")==1,"acceptance hides the aura before travel and sends one acknowledgement")
packet(Z.Encode("S",Z.ride.id,"arrived"))
check(Z.ride.state=="arrived" and not Z.ride.landed,"actual acceptance allows the driver to report arrival")
M.event("CANCEL_SUMMON")
Z.RefreshAura()
check(gone() and Z.ride.summonAt,"closing after acceptance preserves arrival tracking")
M.map,M.x,M.y=1455,.50,.52
M.event("PLAYER_ENTERING_WORLD")
check(Z.ride.landed and count("L")==1 and gone(),"arrival still succeeds")
packet(Z.Encode("S",Z.ride.id,"paid"))
check(not Z.ride and Z.summary.trip.landed and not Z.summary.receipt,"post-arrival payment status still closes without issuing credit")
book()
left=40
show()
M.advance(2)
left=0
M.advance(1)
check(gone() and count("Y")==1,"expired timer without a cancel event removes the effect")
M.advance(9)
check(not Z.ride.summonAt and Z.ride.state=="invited","expiry clears the stale prompt")
left=80
show()
M.advance(2)
left=0
M.advance(1)
M.map,M.x,M.y=1455,.50,.52
M.event("PLAYER_ENTERING_WORLD")
check(Z.ride.landed and gone(),"missed acceptance hook still permits an actual landing")
Z.Cancel()
book()
left=nil
show()
M.advance(4)
check(still(),"missing timer API does not end a matched summon")
M.event("CANCEL_SUMMON")
check(gone(),"cancellation event clears the effect without any button hook")
show()
M.advance(151)
check(gone() and not Z.ride.summonAt,"fallback expiry clears the aura when all game signals are unavailable")
who=nil
show()
callbacks.CancelSummon()
who="Azure Light"
M.advance(6)
check(gone(),"late summoner resolution cannot revive a declined prompt")
show()
M.advance(3)
packet(Z.Encode("S",Z.ride.id,"done"))
check(still() and Z.ride.state=="portal","older client without a timer preserves an unanswered prompt")
M.map,M.x,M.y=1455,.50,.52
packet(Z.Encode("S",Z.ride.id,"done"))
check(gone() and not Z.ride and Z.summary.trip.landed,"an actual landing before the zone event permits legacy completion")
book()
show()
Z.Cancel()
check(gone(),"ending the ride cancels even an unfinished opening animation")
Z.PreviewAura()
M.advance(3)
check(gone(),"settings preview remains finite")
print(("Passed %d persistent summon prompt checks under %s"):format(n,_VERSION))
