local M=dofile("tests/Client.lua")
local Z=M.load()
local W=Z.ui
local now=M.serverStart
ZuberDB={pass={count=12,history={
    {name="Oak",price=0,dest="UC",at=now-5,stars=4},
    {name="Oak",price=300,dest="Undercity",at=now-40},
    {name="Oak",price=300,dest="Unknown",at=now-80},
},stamps={["Booty Bay"]=now-84,["A custom stop"]=now-25,Ironforge=math.huge}}}
M.login()
M.advance(15)
local pass=Z.db.pass
assert(pass.count==12 and pass.history[1].stars==4 and pass.stamps.Undercity==now-40,
    "credit the earliest retained receipt for each guide stop without changing the original history")
assert(pass.stamps["Booty Bay"]==now-84 and not pass.stamps["A custom stop"] and not pass.stamps.Unknown)
assert(not pass.stamps.Ironforge and W.PassportTitle()=="Wayfarer")
assert(not Z.StampRide({dest="Undercity",at=now}) and not Z.StampRide({dest="US1 Custom",at=now}))
assert(Z.ThemeFor("dme")==Z.ThemeFor("Dire Maul") and Z.ThemeFor("strat ud")==Z.ThemeFor("uc"))
assert(Z.ThemeFor("Blackrock Mountain")==Z.ThemeFor("brd") and not Z.ThemeFor("Somewhere Else"))
SlashCmdList.ZUBER("pass")
assert(not W.pass.album and W.pass.passport:IsVisible(),"lazy collection UI")
W.pass.passport:Click()
local p=W.pass.album
assert(p:IsVisible() and not W.pass.body:IsVisible() and not p.prev:IsEnabled())
assert(p.cards[1].dest=="Undercity" and p.cards[1].scene:GetTexture()==W.art.."StampBlight")
assert(p.cards[2].dest=="Booty Bay" and p.cards[3].date:GetText()=="Not visited")
p.cards[1]:Click()
assert(Z.aura.theme==Z.ThemeFor("UC") and Z.aura.gate:GetTexture()==W.art.."AuraHalo")
p.cards[2]:Click()
assert(Z.aura.theme==Z.ThemeFor("Booty Bay"),"preview another palette immediately")
M.advance(3)
assert(not Z.aura:IsShown() and not Z.aura:GetScript("OnUpdate"))
local frames,seen=#M.frames,{}
for page=1,math.ceil(#Z.Places/8) do
    for _,card in ipairs(p.cards) do
        if card:IsVisible() then
            local dest=card.dest
            assert(dest and not seen[dest] and Z.ThemeFor(dest),"each stop is present once and has art")
            seen[dest]=true
        end
    end
    W.PassPage(1)
end
for _,dest in ipairs(Z.Places) do assert(seen[dest]) end
assert(not p.next:IsEnabled() and #M.frames==frames,"recycle cards, including a partial last page")
p.back:Click()
assert(W.pass.body:IsVisible() and not p:IsVisible())
SlashCmdList.ZUBER("passport")
assert(p.page==1 and p:IsVisible())
W.passButton:Click()
assert(not p:IsVisible() and W.pass.body:IsVisible() and #M.frames==frames)
SlashCmdList.ZUBER("passport")
SlashCmdList.ZUBER("pass")
assert(not p:IsVisible() and W.pass.body:IsVisible())
SlashCmdList.ZUBER("aura brm")
assert(Z.aura.theme==Z.ThemeFor("Blackrock Mountain"))
M.advance(3)
Z.PreviewAura()
assert(Z.aura.gate:GetTexture()==W.art.."AuraGate" and not Z.aura.theme)
Z.db.reducedMotion=true
local function packet(payload)
    M.event("CHAT_MSG_ADDON","WUBER",payload,"WHISPER","Aster Star")
end
packet("D~1~Ironforge~1455~500~520~25000~~open~3~2~A")
W.Review(Z.rows["aster star"])
W.trip.book:Click()
assert(Z.ride and not pass.stamps.Ironforge)
M.group={"Aster Star"}
M.event("GROUP_ROSTER_UPDATE")
packet(Z.Encode("S",Z.ride.id,"gift"))
C_SummonInfo={GetSummonConfirmSummoner=function() return "Aster Star" end}
M.event("CONFIRM_SUMMON")
M.advance(1)
local a=Z.aura
assert(a.theme==Z.ThemeFor("Ironforge") and a.hold and a.quiet and not a:GetScript("OnUpdate"))
assert(not a.regions[3]:IsVisible() and not Z.PreviewAura("uc") and not pass.stamps.Ironforge,
    "a real prompt displaces previews but cannot itself be replaced or earn stamps")
M.map,M.x,M.y=1455,.50,.52
M.event("ZONE_CHANGED_NEW_AREA")
M.advance(.6)
assert(not a:IsVisible() and Z.summary and Z.summary.receipt and pass.stamps.Ironforge)
assert(pass.count==13 and Z.summary.receipt.stamp==3 and Z.summary.receipt.title=="Gate Hopper")
assert(W.trip.rating.progress:GetText():find("Gate Hopper") and W.trip.photo:GetTexture()==W.art.."StampFrost")
assert(not Z.Complete(Z.summary.trip) and pass.count==13,"one receipt per completion")
local writes=0
for _,scene in ipairs({W.trip.photo,p.cards[1].scene}) do
    local set=scene.SetTexture
    function scene:SetTexture(...)
        writes=writes+1
        return set(self,...)
    end
end
for i=1,10 do W.Draw() end
assert(writes==0,"arrival artwork is only selected once")
W.ShowPassport()
assert(p.head:GetText()=="Gate Hopper" and p.cards[1].dest=="Ironforge")
writes=0
for i=1,100 do W.DrawPassport() end
assert(#M.frames==frames and writes==0,"idle cards reuse their texture and frames")
pass.history={}
Z.InitPassport()
assert(pass.stamps.Undercity==now-40 and pass.stamps.Ironforge and W.PassportTitle()=="Gate Hopper",
    "earned stamps survive history rollover")
for _,dest in ipairs(Z.Places) do Z.StampRide({dest=dest,at=now+100}) end
W.DrawPassport()
assert(p.nextTitle:GetText()=="All stamps collected" and pass.count==13)
print("Passed passport migration, unique stops, paging, aura previews, live prompts, arrivals and titles.")
