-- Recommendations read local data only on demand, never scan or book.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
ZuberCharacter={pinnedStops={"Ironforge"},recentStops={"Stormwind","Booty Bay","Custom Name"}}
local reads,checks=0,0
local function check(value,why) assert(value,why) checks=checks+1 end
local entries={
    {title="Fossoyeuse",isHeader=true},
    {questID=1,title="Private task"},
    {questID=2,uiMapID=1446},
    {questID=3,uiMapID=1454,isHidden=true},
    {questID=4,uiMapID=1424,isComplete=true},
    {questID=5,uiMapID=1415,isFailed=true},
    {questID=6,uiMapID=1440},
    {questID=7,uiMapID=1453},
    {questID=8,uiMapID=1426},
    {questID=9,uiMapID=1418},
    {isHeader=true,title="No such zone"},
    {questID=10,title="BRD entrance"},
    {isHeader=true,title="Stratholme"},
    {questID=11},
}
local getInfo=C_Map.GetMapInfo
function C_Map.GetMapInfo(id)
    if id==1458 then return {mapID=id,name="Fossoyeuse"} end
    if id==999 then return {mapID=id,name="Blackrock Depths"} end
    return getInfo(id)
end
M.secret=1418
C_QuestLog={
    GetNumQuestLogEntries=function() return #entries end,
    GetInfo=function(i) reads=reads+1 return entries[i] end,
    IsComplete=function(id) return id==6 end,
    GetQuestWatchType=function(id) if id==1 then return 0 end end,
    GetNextWaypoint=function(id) if id==8 then return 999,.6,.2 end end,
}
C_SuperTrack={GetSuperTrackedQuestID=function() return 2 end}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
M.event("QUEST_LOG_UPDATE")
M.event("SUPER_TRACKING_CHANGED")
M.advance(60)
check(reads==0 and not W.window,"no hidden quest walk on login or updates")
W.Show("find")
local sent=#M.sent
local place,why=Z.SuggestedStop()
check(place=="Tanaris" and why=="Tracked quest","supertracked map wins")
check(W.places[1].dest=="Ironforge" and W.places[2].dest==place and W.places[2].detail:GetText()==why,
    "pin first and suggestion in one free slot")
local hints=Z.StopSuggestions()
check(hints.Undercity.reason=="Watched quest" and hints.Undercity.count==1,"localized header and zero watch enum")
check(hints.Stratholme.reason=="Quest log" and hints["Blackrock Depths"].reason=="Quest map",
    "dungeon header and game waypoint")
check(not hints["Dun Morogh"] and not hints.Orgrimmar and not hints.Ashenvale and not hints.Badlands
    and not hints.Stormwind and not hints["Hillsbrad Foothills"],"ignore hidden, completed, current and restricted destinations")
check(hints["Booty Bay"].reason=="Recent trip" and not hints["Custom Name"],"character history only")
for i=1,20 do W.Draw() end
check(reads==#entries and #M.sent==sent and not Z.net.scan,"cache through repeated paints")
W.OpenStops()
local p=W.stops
check(p.cards[1].place=="Ironforge" and p.cards[2].place==place and p.cards[2].info:GetText():find(why),
    "For you displays the reason without changing pins")
local frames=#M.frames
p.cards[2].pin:Click()
check(Z.SuggestedStop(true)=="Undercity","skip existing pins")
p.cards[1].pin:Click()
p.suggestions:Click()
check(Z.char.suggestionsOff and not Z.SuggestedStop(),"personal suggestions are optional")
M.event("QUEST_LOG_UPDATE")
W.Draw()
check(reads==#entries and not p.cards[1].info:GetText():find("quest"),"disabled means no data reads")
p.suggestions:Click()
check(reads==2*#entries and Z.SuggestedStop()==place,"re-enable refreshes once")
local function report(name,dest,dist,age)
    M.event("CHAT_MSG_ADDON","ZUBER_P","1~"..(GetServerTime()-(age or 0)).."~D~"..dest,dist or "PARTY",name)
end
M.group={"Amber Rain","Sage Fern","Frozen Wind","Quiet Snow"}
Z.char.blocks["quiet snow"]={}
M.event("GROUP_JOINED")
M.event("GROUP_ROSTER_UPDATE")
C_LFGInfo={GetActiveLFGDungeonName=function() return "Dire Maul West" end}
report("Other Name","Ironforge")
report("Quiet Snow","Orgrimmar")
report("Sage Fern","Booty Bay","CHANNEL")
report("Amber Rain","Scholomance","PARTY",180)
check(Z.SuggestedStop()=="Dire Maul West" and not Z.StopSuggestions().Orgrimmar,
    "active dungeon and validation of expired, blocked or unrelated check-ins")
report("Amber Rain","Scholomance")
report("Sage Fern","Scholomance")
report("Frozen Wind","Blackrock Depths")
W.Draw()
check(p.cards[2].place=="Scholomance" and p.cards[2].info:GetText():find("Party check%-in"),
    "fresh group consensus preferred over LFG and quest signals")
check(reads==2*#entries and #M.sent==sent and not Z.net.scan,"group changes never reread quests or trigger a search")
local function ad(name,dest,fare)
    local f={dest,1428,510,521,fare,"","open",3,6,"A",Z.VERSION}
    f[29],f[32],f[40]="F","F7001","Z1"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
end
ad("Moon One","Scholomance",12000)
ad("Moon Two","Orgrimmar",5000)
W.Show("find")
check(W.places[2].detail:GetText():find("1g 20s") and W.places[3].dest=="Orgrimmar"
    and W.rows[1].d.price==5000,"no duplicate cards and no change to booking order")
local list={{dest="Ironforge"},{dest="Orgrimmar"}}
W.saved=true
check(W.HomeStops(list)==list,"respect saved filter")
W.saved,W.ready=false,true
check(W.HomeStops(list)==list,"respect ready filter")
W.ready=false
W.search:SetText("Orgrimmar")
check(W.HomeStops(list)==list,"respect text search")
W.search:SetText("")
Z.db.freshOnly=true
check(not W.HomeStops(list)[2].suggestion,"respect freshness filter")
Z.db.freshOnly=nil
M.advance(182)
check(W.places[2].dest=="Dire Maul West" and not Z.StopSuggestions().Scholomance,
    "check-ins expire from a cached Ride view without new events")
M.group={}
M.event("GROUP_LEFT")
check(Z.SuggestedStop()=="Tanaris","remove old group on departure")
M.map=1446
M.event("ZONE_CHANGED_NEW_AREA")
check(Z.SuggestedStop()=="Undercity" and reads==2*#entries,"drop the current zone without rescanning quests")
W.window:Hide()
for i=1,30 do M.event("QUEST_LOG_UPDATE") end
M.advance(30)
check(reads==2*#entries,"hidden updates are coalesced")
C_QuestLog,C_SuperTrack,C_LFGInfo=nil,nil,nil
local legacy=0
function GetNumQuestLogEntries() return 7 end
function GetQuestLogTitle(i)
    legacy=legacy+1
    if i==1 then return "Stratholme",60,5,true end
    if i==2 then return "Private name",60,5,false,false,nil,nil,101 end
    if i==3 then return "Unknown place",60,0,true end
    if i==4 then return "BRD",60,0,false,false,1,nil,104 end
    if i==5 then return "Unknown",60,0,false,false,nil,nil,105 end
    if i==6 then return "Hidden",60,0,false,false,nil,nil,106,nil,nil,nil,nil,nil,nil,nil,true end
    error("unsupported row")
end
function IsQuestWatched(i) return i==5 end
function GetQuestUiMapID(quest)
    if quest==105 then return 1452 end
    if quest==106 then return 1454 end
    error("missing location")
end
W.OpenStops()
check(legacy==7 and Z.SuggestedStop()=="Winterspring" and Z.StopSuggestions().Stratholme
    and not Z.StopSuggestions().Orgrimmar,"legacy quest API with localized headers and guarded calls")
GetNumQuestLogEntries=function() return 1000000 end
M.event("QUEST_LOG_UPDATE")
W.Draw()
check(legacy==107,"bound malformed log sizes")
GetNumQuestLogEntries=nil
M.event("QUEST_LOG_UPDATE")
Z.RememberStop({receipt={},d={dest="Gadgetzan"}})
check(Z.SuggestedStop()=="Gadgetzan","new receipt invalidates history independently")
for _,s in ipairs(M.sent) do
    assert(not s.text:find("Private") and not s.text:find("Fossoyeuse") and s.prefix~="ZUBER_P")
end
check(not Z.net.scan and not Z.ride and #M.chat==0 and #M.invites==0 and #M.frames==frames,
    "personal data stays private with no allocations of new frames")
C_QuestLog={GetNumQuestLogEntries=function() return 0 end}
GetNumQuestLogEntries=function() return 7 end
M.event("QUEST_LOG_UPDATE")
check(Z.SuggestedStop()=="Gadgetzan" and legacy==107,"modern empty log overrides stale legacy globals")
print(("Passed %d destination suggestion checks under %s"):format(checks,_VERSION))
