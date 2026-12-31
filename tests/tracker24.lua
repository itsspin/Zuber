local M=dofile("tests/Client.lua")
local Z=M.load()
ZuberCharacter={trackerX=500,trackerY="bad"}
M.login()
M.advance(15)
local W=Z.ui
W.Show("find")
local b=W.tracker
assert(not b:IsVisible() and b:GetPoint()=="TOP")
local name="Hazel Shade"
local function tell(body) M.event("CHAT_MSG_ADDON","ZUBER",body,"WHISPER",name) end
local f={"Undercity",1458,511,610,9500,"","open",3,4,"A","2.4.0"}
f[29],f[32],f[40]="F","F7001","Z1"
tell(Z.Encode("D",unpack(f,1,40)))
assert(Z.Request(Z.rows[Z.Key(name)]))
W.window:Hide()
local r=Z.ride
assert(b:IsVisible() and b.phase==1 and b.title:GetText():find("95s"))
tell(Z.Encode("S",r.id,"invited"))
M.group={name}
M.event("GROUP_ROSTER_UPDATE")
M.advance(2)
assert(b.phase==2 and b.note:GetText():find("In group"))
local frames=#M.frames
M.advance(45)
assert(b.note:GetText():find("Check in") and #M.frames==frames)
local edit
ChatFrame_OpenChat=function(input) edit=input end
b:Click()
assert(W.trip.chat.label:GetText()=="Check in")
W.trip.chat:Click()
assert(edit:find("/w Hazel%-Shade %[Zuber%]") and edit:find("in the group") and #M.chat==0)
Z.db.whispersOff=true
W.Draw()
W.trip.chat:Click()
assert(W.trip.chat.label:GetText()=="Whisper" and not edit:find("Zuber") and #M.chat==0)
Z.db.whispersOff=false
W.window:Hide()
tell(Z.Encode("J",r.id,1,2,1,"crew",nil,nil))
M.advance(1)
assert(b.note:GetText():find("2 ahead") and b.image:GetTexture()==W.art.."Landscapes" and b.image.landscape=="StampBlight")
b:GetScript("OnDragStart")(b)
b:ClearAllPoints()
b:SetPoint("CENTER",UIParent,"CENTER",15,-18)
b:GetScript("OnDragStop")(b)
assert(b:GetPoint()=="CENTER" and math.abs(Z.char.trackerX-.5)<.1)
M.advance(1)
b:Click("RightButton")
M.advance(1)
assert(not b:IsVisible() and Z.ride==r)
W.Show("trip")
W.window:Hide()
assert(b:IsVisible())
tell(Z.Encode("S",r.id,"summoning"))
M.advance(5)
assert(b.phase==3 and b.meters[3].value==1 and b.meters[4].value==0)
r.state,r.landed,r.acceptedSummon,r.noPrompt="arrived",true,true,true
W.UpdateTracker()
assert(b.phase==4 and b.note:GetText()=="Trade with "..name and not Z.CheckInLine(r))
r.state,r.landed,r.acceptedSummon,r.noPrompt="summoning",nil,nil,nil
M.group={}
M.event("GROUP_ROSTER_UPDATE")
M.advance(10)
assert(not Z.ride and Z.summary.fallback and b:IsVisible() and b.note:GetText():find("Review"))
b:Click()
assert(W.view=="trip")
SlashCmdList.ZUBER("reset")
assert(b:GetPoint()=="TOP" and not Z.char.trackerX)
W.window:Hide()
M.advance(121)
assert(not b:IsVisible() and not Z.summary.fallback)
print("Passed draggable trip tracker, phase transitions, quiet check-in, mute and missed-ride recovery.")
