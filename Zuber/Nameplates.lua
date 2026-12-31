local _,Z=...
local W,C=Z.ui,Z.ui.c
local unpack=unpack or table.unpack
local plates,spare={},{}
local created=0

-- These frames belong to our UI. Do not touch a unit frame or change the
-- player's nameplate settings. Recycle a badge only after detaching it.
local function release(item)
    local b=item.badge
    if not b then return end
    b:Hide()
    b:ClearAllPoints()
    item.badge,item.anchor,item.d,item.avg,item.crew=nil,nil,nil,nil,nil
    spare[#spare+1]=b
end

local function badge()
    if #spare>0 then return table.remove(spare) end
    if created>=32 then return end
    created=created+1
    local b=CreateFrame("Frame",nil,UIParent)
    b:Hide()
    b:SetFrameStrata("LOW")
    b:EnableMouse(false)
    b:SetSize(136,29)
    W.Pic(b,"Tray",0,0,136,29,nil,"BACKGROUND")
    b.icon=W.Pic(b,"StarFill",10,6,17,17,C.gold)
    b.value=W.Text(b,"",31,0,95,29,13,C.gold,true,"CENTER")
    b.source=W.Text(b,"",70,0,56,29,11,C.soft,false,"RIGHT")
    return b
end

local function safe(fn,...)
    if type(fn)~="function" then return end
    local ok,value=pcall(fn,...)
    if ok then return Z.Public(value) end
end

local function anchorFor(unit)
    local a=C_NamePlate and safe(C_NamePlate.GetNamePlateForUnit,unit)
    if not a or (a.IsForbidden and safe(a.IsForbidden,a)~=false)
        or (a.IsShown and safe(a.IsShown,a)~=true) then return end
    return a
end

local function refresh(unit,item)
    if not Z.char or Z.db.hideRatings then return release(item) end
    if not item.key then
        if safe(UnitIsPlayer,unit)~=true or (UnitCanAttack and safe(UnitCanAttack,"player",unit)~=false) then return end
        item.key=Z.UnitKey(unit)
    end
    local key=item.key
    if not key or key==Z.me then return release(item) end
    local d=Z.rows[key]
    if d and not Z.Visible(d) then return release(item) end
    -- Keep the driver's badge through the handoff, even after delisting.
    local trip=Z.ride or (Z.summary and Z.summary.trip)
    local crew=trip and trip.summoner==key and trip.key~=key
    if not d and trip and trip.key==key then d=trip.d end
    -- Most visible players have neither a listing nor a local rating.
    if not d and not crew and not Z.char.people.driver[key] then return release(item) end
    local avg=Z.Score("driver",key)
    if crew and not d and not avg then
        -- A different Warlock performed the booked ritual. Keep the
        -- rating attached to the booking and explicitly label it as such.
        local latest=Z.rows[trip.key]
        d=Z.Visible(latest) and Z.SamePeer(latest.addr,trip.d.addr) and latest or trip.d
        avg=Z.Score("driver",trip.key)
    else crew=false end
    if not d and not avg then return release(item) end
    if not d then
        local ok,_,class=pcall(UnitClass,unit)
        if not ok or Z.Public(class)~="WARLOCK" then return release(item) end
    end
    local anchor=anchorFor(unit)
    local actual,addr=Z.UnitIdentity(unit)
    local expected=crew and trip.summonerAddr or not crew and d and d.addr
    if not anchor or actual~=key or (expected and not Z.SamePeer(addr,expected)) or safe(UnitIsPlayer,unit)~=true
        or (UnitCanAttack and safe(UnitCanAttack,"player",unit)~=false) then return release(item) end
    if item.anchor~=anchor then
        release(item)
        local b=badge()
        if not b then return end
        item.badge=b
        if not pcall(b.SetPoint,b,"BOTTOM",anchor,"TOP",0,8) then return release(item) end
        item.anchor=anchor
    elseif item.d==d and item.avg==avg and item.crew==crew then return end
    item.d,item.avg,item.crew=d,avg,crew
    local b=item.badge
    local reported=d and d.reported and (not avg or (avg>=3 and d.reported<3))
    local score=reported and d.reported or avg
    local color=not score and C.mint or score<3 and C.red or C.gold
    b.icon:SetTexture(W.art..(score and "StarFill" or "Pin"))
    b.icon:SetVertexColor(unpack(color))
    b.value:SetTextColor(unpack(color))
    b.value:SetWidth(score and 38 or 95)
    b.source:SetShown(score~=nil)
    if score then
        b.value:SetText(Z.ScoreText(score))
        b.source:SetText(crew and "This ride" or reported and "Shared" or "From you")
    elseif crew then
        b.value:SetText("Your ride")
    elseif d.landings and d.landings<1000 then
        b.value:SetText(d.landings..(d.landings==1 and " landing" or " landings"))
    else
        b.value:SetText("Summoner")
    end
    b:Show()
end

function W.UpdateBadges()
    for unit,item in pairs(plates) do
        if item.badge or (Z.db and not Z.db.hideRatings and (item.key or GetTime()<=item.retryUntil)) then
            refresh(unit,item)
        end
    end
end

function W.BindBadges(events)
    if not C_NamePlate or not C_NamePlate.GetNamePlateForUnit then return end
    events.NAME_PLATE_UNIT_REMOVED=function(unit)
        if type(Z.Public(unit))~="string" then return end
        if plates[unit] then release(plates[unit]) plates[unit]=nil end
    end
    events.NAME_PLATE_UNIT_ADDED=function(unit)
        if type(Z.Public(unit))~="string" or not unit:match("^nameplate%d+$") then return end
        if plates[unit] then release(plates[unit]) end
        local item={retryUntil=GetTime()+4}
        plates[unit]=item
        if not Z.db or Z.db.hideRatings then
            if safe(UnitIsPlayer,unit) then item.key=Z.UnitKey(unit) end
        else refresh(unit,item) end
    end
    events.PLAYER_LEAVING_WORLD=function()
        for unit,item in pairs(plates) do release(item) plates[unit]=nil end
    end
end
