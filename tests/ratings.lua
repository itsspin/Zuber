-- Simulate a rider with two completed trips but no feedback yet.
local M=dofile("tests/Client.lua")
M.class="MAGE"
local plates={}
C_NamePlate={GetNamePlateForUnit=function(unit) return plates[unit] end}
local hostile,restricted=false,false
function UnitIsPlayer(unit) return unit~="nameplate2" end
function UnitCanAttack() return hostile end
local Z=M.load()
M.login()
M.advance(13)
local W=Z.ui
local count=0
local function check(ok,why) assert(ok,why) count=count+1 end
local function whisper(name,body,prefix)
    M.event("CHAT_MSG_ADDON",prefix or "WUBER",body,"WHISPER",name)
end
local name,addr="Lake Bloom","Lake Bloom-CAMWOWUS1Realm1PvE"
local function ad(score,rank)
    local fields={"Undercity",1458,513,624,12500,"","open",3,2,"A","2.9.33"}
    fields[21],fields[22],fields[30],fields[40]=24,rank,"5",score
    whisper(addr,Z.Encode("D",unpack(fields,1,40)))
    M.advance(.2)
end
Z.db.pass.count=2
Z.db.pass.history={{name=name,dest="Undercity",price=12500,at=GetServerTime(),stars=5}}
W.Show("pass")
local p=W.pass
check(not p.driverLabel:IsVisible() and not p.average:IsVisible() and p.title:GetText()=="Your rider rating","only show relevant role")
check(p.total:GetText()=="2 lifetime rides" and p.progress:GetText()=="1 ride to Bronze","lifetime count preserved")
check(p.asRider:GetText()=="No reviews yet" and p.rows[1].stars[5]:IsVisible() and not Z.Received("rider"),"ratings given cannot become ratings received")
W.Show("find")
ad(nil,198)
local row=W.rows[1]
local function enter(b) b:GetScript("OnEnter")(b) end
local function leave(b) b:GetScript("OnLeave")(b) end
enter(row)
local card=W.ratingCard
check(card:IsVisible() and card.title:GetText()==name and not card.mouse,"hover card is visible and click through")
check(card.shared.value:GetText()=="Not shared" and card.note:GetText():find("198 landings") and not row.d.reported,"duration, landing count and other marks never create stars")
check(card.personal.value:GetText()=="No reviews yet" and card:GetRight()<=UIParent:GetWidth(),"card fits next to window")
leave(row)
check(not card:IsVisible(),"hover card dismissed")
UIParent:SetWidth(850)
enter(row.book)
check(card:IsVisible() and card:GetLeft()>=W.window:GetLeft() and card:GetRight()<W.window:GetRight()
    and card:GetBottom()>row:GetTop(),"narrow view keeps hover inside panel and away from button")
ad("Z1:467:3")
check(card.shared.value:GetText():find("4.7",1,true) and card.shared.value:GetText():find("(3)",1,true) and card.shared.bar[5]:GetWidth()<17,"live update and fractional fifth star")
local key=Z.Key(name)
Z.RememberDriver({key=key},5)
W.Draw()
check(card.personal.bar.score==5 and card.shared.bar.score==4.67 and row.nameText:GetText():find("from you"),"own score stays separate")
ad("Z1:299:28")
check(card.note:GetText():find("Below") and row.book.label:GetText()=="Low rating","reported risk is visible despite own score")
W.Show("pass")
check(not card:IsShown(),"no lingering tooltip on navigation")
M.class="WARLOCK"
W.Draw()
check(p.driverLabel:IsVisible() and p.average:IsVisible() and p.riderLabel:IsVisible() and not p.riderStars:IsVisible(),"two roles on Warlocks")
M.class="MAGE"
W.window:Hide()
local plate=CreateFrame("Frame",nil,UIParent)
plate:SetPoint("CENTER",UIParent,"CENTER",0,0)
plate:SetSize(110,26)
function plate:IsForbidden() return restricted end
plates.nameplate1=plate
local function badge()
    for _,v in ipairs(M.frames) do
        if v.kind=="Frame" and v:IsVisible() and v.points[1] and v.points[1].relative==plate then return v end
    end
end
M.event("NAME_PLATE_UNIT_ADDED","nameplate1")
check(not badge(),"wait for identity")
M.nameplate1=name
M.advance(1)
local b=badge()
check(b and b:GetParent()==UIParent and not b.mouse and b:GetBottom()>plate:GetTop() and b.value:GetText()=="2.99" and b.source:GetText()=="Shared","warn on low shared score above correct nameplate")
ad("Z1:480:10")
M.advance(1)
check(badge()==b and b.value:GetText()=="5.0" and b.source:GetText()=="From you","personal score after refresh")
local frames=#M.frames
M.advance(5)
check(#M.frames==frames and not b:GetScript("OnUpdate"),"no frame churn or animation loop")
hostile=true
M.advance(1)
check(not badge(),"enemy player excluded")
hostile=false
restricted=true
M.advance(1)
check(not badge(),"forbidden nameplate ignored")
restricted=false
M.advance(1)
check(badge()==b,"badge recycled after restrictions")
W.Show("settings")
W.options.plates:Click()
check(not badge() and Z.db.hideRatings,"setting removes immediately")
W.options.plates:Click()
check(badge()==b,"setting restores visible badges")
M.event("NAME_PLATE_UNIT_REMOVED","nameplate1")
check(not badge() and b:GetNumPoints()==0,"released before nameplate reuse")
M.nameplate2=name
plates.nameplate2=plate
M.event("NAME_PLATE_UNIT_ADDED","nameplate2")
check(not badge(),"NPC with a matching name is ignored")
M.nameplate1="Another Friend"
M.event("NAME_PLATE_UNIT_ADDED","nameplate1")
check(not badge(),"unrelated player has no badge")
Z.ride={key=key,d=row.d,summoner="another friend",state="portal"}
W.UpdateBadges()
check(badge()==b and b.value:GetText()=="5.0" and b.source:GetText()=="This ride","alternate caster labeled by ride")
Z.ride=nil
M.event("PLAYER_LEAVING_WORLD")
check(not badge(),"world transition clears badges")
-- Only a matching recent receipt should accept one late review.
local function receipt(token)
    Z.TrackReceipt({id=token,addr=addr,key=key,d={reviews=true},receipt={}})
end
receipt("LateXX")
Z.Init()
local review=Z.Encode("T","LateXX",5)
whisper(addr,review,"WUBER")
whisper("Lake Bloom-CAMWOWEU1Realm1PvE",review,"ZUBER")
whisper("Other Friend",review,"ZUBER")
check(not Z.Received("rider") and not Z.Received("driver"),"wrong prefix, realm and sender rejected")
whisper(name,review,"ZUBER")
whisper(addr,Z.Encode("T","LateXX",1),"ZUBER")
W.Show("pass")
check(Z.char.riderRatings.count==1 and p.asRider:GetText()=="5.0 / 5" and p.riderStars.score==5,"one late review even when realm suffix omitted")
receipt("OldOne")
M.serverStart=M.serverStart+901
whisper(addr,Z.Encode("T","OldOne",4),"ZUBER")
check(Z.char.riderRatings.count==1,"old review expired")
M.class="WARLOCK"
Z.CreditDriver({completed=true,addr=addr,id="Return"})
Z.Init()
whisper(name,Z.Encode("T","Return",4))
whisper(name,Z.Encode("T","Return",3))
check(Z.char.driverRatings.count==1 and Z.Received("driver")==4 and Z.ShareScore("driver")=="Z1:400:1","late driver review once")
check(#M.chat==0 and #M.invites==0,"reading reviews and badges never contacts a player")
print(("Passed %d rating card, nameplate and feedback checks under %s"):format(count,_VERSION))
