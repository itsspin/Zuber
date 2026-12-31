local _,Z=...
local W=Z.ui
-- Only canonical, local guide names leave these readers. Don't select a
-- quest, expand its header, change the map, or store quest or roster data.
local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,v=pcall(fn,...)
    if ok then return Z.Public(v) end
end

local function field(t,name)
    if type(t)=="table" then return Z.Public(rawget(t,name)) end
end

local function id(n)
    return type(n)=="number" and n>0 and n<2147483648 and n%1==0 and n or nil
end

local function known(name)
    -- A quest header must match a complete place, never a prefix. Reject
    -- compact wire codes, tiny aliases, formatting, and placeholder data.
    if type(name)=="string" and #name>=3 and #name<=96 and not name:find("[|~%c#]")
        and not name:lower():match("^map[%s:]*%d") then return Z.PlaceAlias(name) end
end

local function mapStop(n)
    if not id(n) then return end
    local place=Z.MapName(n)
    if place then return place end
    local info=read(field(C_Map,"GetMapInfo"),n)
    if field(info,"mapID")==n then return known(field(info,"name")) end
end

local function flag(value)
    return value==true or value==1 or value==-1
end

local function entry(api,i)
    if type(api)=="function" then
        local info=read(api,i)
        if type(info)~="table" then return nil,false end
        if flag(field(info,"isHeader")) then return nil,known(field(info,"title")) or false end
        if issecretvalue and (issecretvalue(rawget(info,"uiMapID")) or issecretvalue(rawget(info,"isHidden"))) then return end
        if not flag(field(info,"isHidden")) and not flag(field(info,"isComplete"))
            and not flag(field(info,"isFailed")) then
            return id(field(info,"questID")),nil,id(field(info,"uiMapID"))
        end
    elseif type(GetQuestLogTitle)=="function" then
        local ok,name,_,_,header,_,done,_,quest,_,_,_,_,_,_,_,hidden=pcall(GetQuestLogTitle,i)
        if not ok then return nil,false end
        if flag(Z.Public(header)) then return nil,known(Z.Public(name)) or false end
        if not flag(Z.Public(done)) and not flag(Z.Public(hidden)) then return id(Z.Public(quest)) end
    end
end

local quests,group,ordered,byPlace={},{},{},{}
local questsDirty,groupDirty,locationDirty,dirty=true,true,true,true
local here,inside,expires
local function clear(t)
    for k in pairs(t) do t[k]=nil end
end

local function note(target,dest,tier,reason)
    if not dest then return end
    local row=target[dest]
    if not row then
        row={dest=dest,tier=tier,reason=reason,count=0}
        target[dest]=row
    elseif tier<row.tier then row.tier,row.reason=tier,reason end
    row.count=row.count+1
end

local function readQuests()
    clear(quests)
    local q=C_QuestLog
    local count=read(field(q,"GetNumQuestLogEntries"))
    if count==0 then return end
    count=id(count) or id(read(GetNumQuestLogEntries))
    if not count then return end
    local info=field(q,"GetInfo")
    local tracked=id(read(field(C_SuperTrack,"GetSuperTrackedQuestID"))) or id(read(GetSuperTrackedQuestID))
    local header
    for i=1,math.min(100,count) do
        local quest,heading,map=entry(info,i)
        if not quest then
            -- A hidden quest leaves its heading intact. An unknown header
            -- or an unreadable row clears the old location instead.
            if heading~=nil then header=heading or nil end
        elseif not flag(read(field(q,"IsComplete"),quest)) and not flag(read(field(q,"IsFailed"),quest)) then
            local target=mapStop(read(field(q,"GetNextWaypoint"),quest))
                or mapStop(map) or mapStop(read(field(q,"GetQuestUiMapID"),quest,true))
                or mapStop(read(GetQuestUiMapID,quest,true))
            local place=target or header
            if place then
                local watched=read(field(q,"GetQuestWatchType"),quest)
                if quest==tracked then note(quests,place,3,"Tracked quest")
                elseif type(watched)=="number" or flag(read(IsQuestWatched,i)) then
                    note(quests,place,4,"Watched quest")
                elseif target then note(quests,place,5,"Quest map")
                else note(quests,place,6,"Quest log") end
            end
        end
    end
end

local function readGroup()
    clear(group)
    expires=nil
    if not read(IsInGroup) then return end
    -- Reuse already-received check-ins, never request group updates here.
    local board=Z.party and read(Z.party.Board)
    if board and board.mode then
        local pin=Z.Beacon and Z.Beacon.Get(board)
        if pin then
            note(group,pin.place,0,"Leader's pin")
            expires=GetTime()+Z.Beacon.ttl+pin.stamp-GetServerTime()
        end
        for _,r in ipairs(board.members) do
            if r.unit~="player" and not r.unavailable and r.report and r.place and r.age
                and not Z.char.blocks[r.key] and r.age<Z.party.ttl then
                note(group,r.place,1,board.mode=="RAID" and "Raid check-in" or "Party check-in")
                local untilAt=GetTime()+Z.party.ttl-r.age
                if not expires or untilAt<expires then expires=untilAt end
            end
        end
    end
    local place=known(read(field(C_LFGInfo,"GetActiveLFGDungeonName"))) or known(read(GetActiveLFGDungeonName))
    if place then
        local _,_,kind=Z.PlaceInfo(place)
        if kind=="Dungeon" or kind=="Raid" then note(group,place,2,"Group finder") end
    end
end

local function order(a,b)
    if a.tier~=b.tier then return a.tier<b.tier end
    if a.count~=b.count then return a.count>b.count end
    return a.dest<b.dest
end

local function append(r)
    if r.dest==here or r.dest==inside or byPlace[r.dest] then return end
    ordered[#ordered+1],byPlace[r.dest]=r,r
end

function Z.SuggestionExpired()
    if expires and GetTime()>=expires then
        expires,groupDirty,dirty=nil,true,true
        return true
    end
end

function Z.StopSuggestions()
    if Z.char.suggestionsOff then return end
    Z.SuggestionExpired()
    if not dirty then return byPlace end
    dirty=false
    if questsDirty then questsDirty=false readQuests() end
    if groupDirty then groupDirty=false readGroup() end
    if locationDirty then
        locationDirty=false
        here=mapStop(read(field(C_Map,"GetBestMapForUnit"),"player")) or known(read(GetRealZoneText))
        inside=known(read(GetInstanceInfo))
    end
    clear(ordered)
    clear(byPlace)
    for _,r in pairs(group) do append(r) end
    for _,r in pairs(quests) do append(r) end
    for i,name in ipairs(Z.char.recentStops) do
        append({dest=name,tier=6+i,reason="Recent trip",count=1})
    end
    table.sort(ordered,order)
    for i,r in ipairs(ordered) do r.rank=i end
    return byPlace
end

function Z.SuggestedStop(skipPins)
    if not Z.StopSuggestions() then return end
    for _,r in ipairs(ordered) do
        local skip=false
        if skipPins then
            for _,place in ipairs(Z.char.pinnedStops) do if place==r.dest then skip=true break end end
        end
        if not skip then return r.dest,r.reason end
    end
end

-- Only invalidate on events. Read a source once when the player next uses
-- an eligible view. No scanning, additional timer or background quest walk.
local function invalidate()
    if dirty then return end
    dirty=true
    if not Z.char.suggestionsOff and (W.view=="find" or W.view=="stops") and Z.IsOpen() then Z.Changed() end
end

function Z.RefreshStopHistory()
    invalidate()
end

function Z.RefreshGroupStops()
    groupDirty=true
    invalidate()
end

function Z.BindSuggestions(handlers)
    local function bind(event,what)
        local old=handlers[event]
        handlers[event]=function(...)
            if old then old(...) end
            if what=="quest" or what=="all" then questsDirty=true end
            if what=="zone" or what=="all" then locationDirty=true end
            if what=="group" or what=="all" then groupDirty=true end
            invalidate()
        end
    end
    for _,event in ipairs({"QUEST_LOG_UPDATE","QUEST_WATCH_LIST_CHANGED","SUPER_TRACKING_CHANGED"}) do
        bind(event,"quest")
    end
    for _,event in ipairs({"GROUP_LEFT","GROUP_JOINED","GROUP_ROSTER_UPDATE","UNIT_CONNECTION","LFG_UPDATE"}) do
        bind(event,"group")
    end
    for _,event in ipairs({"ZONE_CHANGED","ZONE_CHANGED_NEW_AREA","ZONE_CHANGED_INDOORS"}) do bind(event,"zone") end
    bind("PLAYER_ENTERING_WORLD","all")
    local receive=handlers.CHAT_MSG_ADDON
    handlers.CHAT_MSG_ADDON=function(tag,body,dist,...)
        receive(tag,body,dist,...)
        if Z.Public(tag)=="ZUBER_P" and (Z.Public(dist)=="PARTY" or Z.Public(dist)=="RAID")
            and type(Z.Public(body))=="string" and body:sub(1,2)=="1~" then
            groupDirty=true
            invalidate()
        end
    end
end
