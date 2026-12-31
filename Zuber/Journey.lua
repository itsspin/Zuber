local _, Z = ...
local function read(fn,...)
    if type(fn) ~= "function" then return nil end
    local ok,v = pcall(fn,...)
    if ok then return Z.Public(v) end
    return nil
end

function Z.Position()
    local map = C_Map and read(C_Map.GetBestMapForUnit,"player")
    local p = map and read(C_Map.GetPlayerMapPosition,map,"player")
    local point = {map=map}
    if p then
        local ok,x,y = pcall(function() return p:GetXY() end)
        if ok and type(Z.Public(x))=="number" and type(Z.Public(y))=="number" then
            point.x,point.y = x*1000,y*1000
        end
    end
    return point
end

local function near(unit)
    return unit and read(CheckInteractDistance,unit,2)
end

-- For two matching keys the longer spelling retains a realm suffix.
-- A later short name should not erase the earlier, more specific one.
local function address(first,second)
    if first and (not second or #first>=#second) then return first end
    return second
end

local function samePartner(person,key,addr,guid)
    if key==person.key and not Z.SamePeer(addr,person.addr) then return false end
    if key==person.summoner then
        if person.summonerAddr and not Z.SamePeer(addr,person.summonerAddr) then return false end
        if person.summonerGUID and guid and person.summonerGUID~=guid then return false end
        local alt=person.d.summoner
        if alt and Z.Key(alt)==key and not Z.SamePeer(alt,addr) then return false end
    end
    return true
end

local function nearCaster(r)
    local unit=Z.GroupUnit(r.summoner)
    if not unit then return end
    local key,addr=Z.UnitIdentity(unit)
    return key==r.summoner and samePartner(r,key,addr,read(UnitGUID,unit)) and near(unit)
end

function Z.Trader(r)
    if r.summoner and r.summoner~=r.key and Z.GroupUnit(r.summoner) then
        return r.summoner,r.summonerName or r.d.summoner
    end
    return r.key,r.d.name
end

function Z.Summoning(r)
    if Z.ride~=r or Z.steps[r.state]>=Z.steps.summoning then return end
    r.line=nil
    r.state,r.changed,r.position,r.eta = "summoning",GetTime(),nil,nil
    Z.ui.Toast("Summoning started",r.d.name .. "   /   "..r.d.dest)
    Z.Notify(r.d.name.." started the summon to "..r.d.dest..".")
end

function Z.ResetSummon(r)
    r.line=nil
    r.pending,r.summonAt,r.summoner,r.castOrigin = nil,nil,nil,nil
    r.summonerAddr,r.summonerGUID=nil,nil
    r.summonerName,r.watchAt,r.lastCastNote,r.noPrompt,r.told=nil,nil,nil,nil,nil
    r.acceptedSummon,r.acceptedAt,r.promptClosedAt=nil,nil,nil
    Z.StopAura()
end

local function dismissPrompt(r)
    Z.ResetSummon(r)
    if r.state=="portal" then r.state,r.changed="invited",GetTime() end
    Z.RosterChanged(r)
    Z.Changed()
end

local matchSummon
-- Observe the game's answer buttons. Never answer either way for the player.
local function accepted()
    if Z.rallyPrompt then Z.EndRallyPrompt(true) end
    local r=Z.ride
    if not r or r.acceptedSummon or r.landed then return end
    -- The name may resolve between CONFIRM_SUMMON and a quick click, before
    -- the next timer. Verify it once now without opening an already answered prompt.
    if r.pending then matchSummon(r,r.pending,0,true) end
    if not r.summonAt then return end
    r.acceptedSummon,r.acceptedAt=true,GetTime()
    Z.StopAura()
    Z.Whisper(r.addr,Z.Encode("Y",r.id))
    Z.Changed()
end

local function declined()
    if Z.rallyPrompt then Z.EndRallyPrompt() end
    local r=Z.ride
    if r and not r.landed and not r.acceptedSummon and (r.pending or r.summonAt) then dismissPrompt(r) end
end

local function observe(name,fn)
    if C_SummonInfo and type(C_SummonInfo[name])=="function" then
        if pcall(hooksecurefunc,C_SummonInfo,name,fn) then return end
    end
    if type(_G[name])=="function" then pcall(hooksecurefunc,name,fn) end
end

function Z.ObserveSummon()
    if type(hooksecurefunc)~="function" then return end
    observe("ConfirmSummon",accepted)
    observe("CancelSummon",declined)
end

local function retrySummon(r,token,tries,answered)
    if answered or tries>=5 then r.pending=nil return end
    C_Timer.After(1,function() matchSummon(r,token,tries+1) end)
end

matchSummon=function(r, token, tries, answered)
    if r~=Z.ride or r.pending~=token or r.landed or r.summonAt then return end
    if tries>0 and Z.PromptTimeLeft()==0 then r.pending=nil return end
    local api = C_SummonInfo and C_SummonInfo.GetSummonConfirmSummoner or GetSummonConfirmSummoner
    local who = read(api)
    if type(who)~="string" or who=="" or who=="Unknown" or who==UNKNOWN or who==UNKNOWNOBJECT then
        return retrySummon(r,token,tries,answered)
    end
    if token.who and not Z.SamePeer(token.who,who) then r.pending=nil return end
    who=address(token.who,who)
    local key = Z.Key(who)
    local unit=Z.GroupUnit(key)
    local member
    if unit then
        member=select(2,Z.UnitIdentity(unit))
        if not Z.SamePeer(who,member) then r.pending=nil return end
        who=address(who,member)
    end
    if key==r.key then
        if not Z.SamePeer(who,r.addr) then r.pending=nil return end
    else
        -- An advertised alternate is not authority to redirect a trade.
        local advertised=r.d.summoner and Z.Key(r.d.summoner)==key
        if advertised and not Z.SamePeer(who,r.d.summoner) then r.pending=nil return end
        if not (advertised or (r.crew and r.crew[key])) then r.pending=nil return end
        -- The prompt can arrive before the roster names. Stay bound to
        -- this caster, this request and the original five-second deadline.
        if not unit or not (r.caster==key and r.joined) and not Z.GroupUnit(r.key) then
            token.who=who
            return retrySummon(r,token,tries,answered)
        end
        r.summonerName=Z.Name(who)
    end
    r.pending=nil
    r.summonerAddr,r.summonerGUID=who,unit and read(UnitGUID,unit)
    r.summoner,r.summonAt,r.castOrigin = key,GetTime(),Z.Position()
    r.noPrompt,r.watchAt,r.lostAt=nil,nil,nil
    r.state,r.changed,r.position,r.eta = "portal",GetTime(),nil,nil
    if answered then return end
    if Z.IsOpen() and Z.ui.view=="trip" then Z.ui.window:Hide() end
    Z.PlayAura()
    Z.ui.Toast("Summon ready",r.d.dest.."   /   Check the in-game prompt")
    Z.Changed()
end

function Z.PromptTimeLeft()
    return read(C_SummonInfo and C_SummonInfo.GetSummonConfirmTimeLeft or GetSummonConfirmTimeLeft)
end

-- A restored portal status is not proof that the game still offers a summon.
-- Reuse the normal identity checks only when a real prompt is counting down.
function Z.RestorePrompt(r)
    if r~=Z.ride or r.landed or r.summonAt or not r.joined or r.state=="arrived" then return end
    local left=Z.PromptTimeLeft()
    if type(left)~="number" or left<=0 then return end
    r.pending={}
    matchSummon(r,r.pending,0)
end

function Z.CheckLanding(r)
    if Z.ride~=r or r.landed or not r.summonAt then return end
    local now=GetTime()
    if not r.acceptedSummon then
        -- A missed close event must not leave the effect on screen. Allow
        -- travel to finish if this client also lacked the acceptance hook.
        local left=Z.PromptTimeLeft()
        if type(left)=="number" and left>0 and not r.promptClosedAt then return end
        if left==0 and not r.promptClosedAt and now-r.summonAt>=1 then
            r.promptClosedAt=now
            Z.StopAura()
        end
    end
    if now-(r.acceptedAt or r.summonAt)>150 then dismissPrompt(r) return end
    local here,from,d = Z.Position(),r.castOrigin,r.d
    local travelled = from.map and here.map and from.map~=here.map
    if from.x and here.x then
        travelled = travelled or (from.x-here.x)^2+(from.y-here.y)^2>20^2
    end
    local landed = here.map and here.map==d.map
    if landed and d.x and d.y and here.x then
        landed = (here.x-d.x)^2+(here.y-d.y)^2<=30^2
    end
    if not travelled or (not landed and not nearCaster(r)) then
        -- A loading screen can outlast the grace period. Check actual
        -- movement and destination on the first frame back before expiry.
        if r.promptClosedAt and now-r.promptClosedAt>=8 then dismissPrompt(r) end
        return
    end
    r.landed,r.state,r.changed = true,"arrived",GetTime()
    Z.ObserveRide(r,"arrived")
    Z.Whisper(r.addr,Z.Encode("L",r.id))
    Z.StopAura()
    if r.price==0 then Z.Complete(r) return end
    local _,name = Z.Trader(r)
    Z.ui.Toast("Welcome to "..d.dest,name.."    /    "..Z.ArrivalScore(d).."    /    "..Z.Cost(r.price))
    Z.Changed()
end

local function byRider(key)
    if not key or not Z.drive.active then return end
    for _,row in ipairs(Z.drive.queue) do
        if row.key==key and (row.state=="portal" or row.state=="arrived") then return row end
    end
end

function Z.OpenTrade(key)
    local t=Z.trade
    if t and not t.closed then return nil,"A trade is already open." end
    if t and t.matched and t.covered and not t.invalid then
        return nil,"Wait for the previous trade result before paying again."
    end
    if InCombatLockdown() then return nil,"Open trade after combat." end
    local r = Z.ride
    local row = byRider(key)
    if not ((r and r.state=="arrived" and key==Z.Trader(r)) or (row and row.state=="arrived")) then
        return nil,"Wait for the rider to arrive."
    end
    local unit = Z.GroupUnit(key)
    if not unit and Z.UnitKey("target")==key then unit="target" end
    if not unit or near(unit)==false then return nil,"Stand close to your trade partner and target them." end
    local id,addr=Z.UnitIdentity(unit)
    if id~=key or not samePartner(r or row,key,addr,read(UnitGUID,unit)) then
        return nil,"The trade partner changed. Check the name and realm."
    end
    local ok,result = pcall(InitiateTrade,unit)
    if not ok or Z.Public(result)==false then return nil,"Open trade from the player's portrait." end
    return true
end

local function partner()
    local unit="npc"
    local key,addr=Z.UnitIdentity(unit)
    if not key then
        unit="NPC"
        key,addr=Z.UnitIdentity(unit)
    end
    if key then return key,addr,read(UnitGUID,unit) end
end

local function changedPartner(t,key,addr,guid)
    if not key then return false end
    return (t.addr and not Z.SamePeer(t.addr,addr)) or (t.guid and guid and t.guid~=guid)
        or (t.matched and not samePartner(t.ride or t.row,key,addr,guid))
end

local function updateTrade()
    local t = Z.trade
    if not t or t.closed or t.changedFare then return end
    local key,addr,guid=partner()
    local r = t.ride
    if not key then
        -- An unresolved unit cannot carry forward a matching gold offer.
        -- Retry only the open window, even if the name vanished mid-trade.
        t.matched,t.covered,t.exact=nil,nil,nil
        if (r or t.row) and not t.invalid then
            Z.ui.TradeNote("Checking trade partner","Wait for a matching name before paying.",true)
        end
        if not t.resolving then
            t.resolving=true
            local function retry()
                if Z.trade==t and not t.closed and t.resolving then updateTrade() end
            end
            C_Timer.After(.12,retry)
            C_Timer.After(.5,retry)
        end
        return
    end
    t.resolving=nil
    t.key=t.key or key
    if not r and not t.row then t.row=byRider(t.key) end
    local person = r or t.row
    t.matched = person~=nil and key==(t.expected or person.key)
    if changedPartner(t,key,addr,guid) then t.invalid=true end
    t.addr,t.guid=address(t.addr,addr),t.guid or guid
    if not t.matched or t.invalid then
        t.exact,t.covered=nil,nil
        if person then
            local expected=t.expectedName or (t.row and t.row.name)
            Z.ui.TradeNote("Check trade partner","Cancel. Expected "..(expected or "your booked partner")..".",true)
        end
        return
    end
    local mine,other = tonumber(read(GetPlayerTradeMoney)),tonumber(read(GetTargetTradeMoney))
    if r then t.amount,t.returned = mine,other else t.amount,t.returned = other,mine end
    t.quote=t.quote or person.price
    if t.quote~=person.price then
        t.invalid,t.changedFare=true,true
        return Z.ui.TradeNote("Fare changed","Cancel this trade and check the new fare.",true)
    end
    t.exact = t.quote>0 and t.amount==t.quote and t.returned==0
    t.covered = t.quote>0 and t.amount and t.amount>=t.quote and t.returned==0
    local who = t.expectedName or person.name
    if not t.announced then
        t.announced=true
        if t.row then Z.DriverArrived(t.key) end
        if Z.IsOpen() then Z.ui.window:Hide() end
        Z.ui.HideStudio()
    end
    Z.ui.TradeFare(t,who)
end

local function clearTrade(t,success)
    if not t or Z.trade~=t then return end
    if t.row then Z.EndClickerTrade(t,success) end
    Z.trade=nil
    Z.ui.TradeNote()
    Z.Changed()
end

function Z.ClearRideTrade(r)
    if Z.trade and Z.trade.ride==r then clearTrade(Z.trade) end
end

local function tradeResult(t)
    if not t.matched or t.invalid or not t.closed and changedPartner(t,partner()) then return clearTrade(t) end
    -- Completion messages contain no trade ID. A late result for a closed
    -- window cannot be credited to another rider or a newly edited offer.
    if t.prior and (not t.closed or t.prior~=(t.ride or t.row)) then
        clearTrade(t)
        return Z.ui.Toast("Check both trades","Verify the amounts before trading again.")
    end
    local paid=t.covered and t.quote==(t.ride or t.row).price
    clearTrade(t,paid)
    if not paid then
        if t.ride and Z.ride==t.ride then
            t.ride.state,t.ride.changed = "arrived",GetTime()
        end
        local short=t.amount and t.returned==0 and t.amount<t.quote and t.quote-t.amount
        local note=short and (Z.Cost(short).." short. Check before paying more.") or "Check your gold before trading again."
        Z.ui.Toast("Trade differs from fare",note)
        Z.Notify("Could not verify the agreed fare. "..note)
        return
    end
    if t.ride then
        if not t.exact then t.ride.tip=t.amount-t.quote end
        t.ride.traded=true
        Z.Complete(t.ride)
    elseif t.row and byRider(t.key)==t.row then
        t.row.traded=true
        Z.DriverPaid(t.key,t.amount)
    elseif t.row and t.row.entry then
        t.row.traded=true
        Z.SettleFare(t.row,t.amount)
    end
end

local failures = {"ERR_TRADE_CANCELLED","ERR_TRADE_BAG_FULL","ERR_TRADE_TARGET_BAG_FULL","ERR_TRADE_TOO_FAR",
    "ERR_TRADE_TARGET_DEAD","ERR_TRADE_MAX_COUNT_EXCEEDED","ERR_TRADE_TARGET_MAX_COUNT_EXCEEDED","ERR_TRADE_WRONG_REALM"}

local function handleTrade(event,a,b)
    if event=="TRADE_SHOW" then
        local previous=Z.trade
        local prior=previous and previous.closed and previous.covered and not previous.invalid
            and (previous.ride or previous.row)
        clearTrade(previous)
        local r = Z.ride
        local s=Z.summary
        if not r and s and not s.receipt and not s.reviewOnly and s.trip and s.trip.state=="arrived" and GetTime()-s.at<10 then
            r=s.trip
        end
        if not Z.drive.active and (not r or Z.steps[r.state]<Z.steps.portal or r.price==0) then return end
        local pending={ride=not Z.drive.active and r or nil,prior=prior}
        if pending.ride then
            -- Resolve the displayed payee once. Roster changes must not turn
            -- a wrong-partner warning into a valid trade on the next gold edit.
            pending.expected,pending.expectedName=Z.Trader(r)
            pending.quote=r.price
            r.askPaid=nil
        end
        Z.trade=pending
        updateTrade()
        return
    end
    local t=Z.trade
    if not t then return end
    if event=="TRADE_REQUEST_CANCEL" then clearTrade(t)
    elseif event=="TRADE_CLOSED" then
        if t.closed then return end
        -- The localized success event can arrive after two close events.
        -- The NPC may already be gone. Reject a conflicting name if still present.
        if t.matched and changedPartner(t,partner()) then t.invalid=true end
        t.closed=true
        if t.row and t.matched and not t.invalid and t.covered then Z.HoldClickers(t) end
        Z.ui.TradeNote()
        C_Timer.After(5,function() clearTrade(t) end)
    elseif event=="UI_INFO_MESSAGE" or event=="UI_ERROR_MESSAGE" then
        local msg=Z.Public(b) or Z.Public(a)
        if type(msg)~="string" then return end
        if msg==(ERR_TRADE_COMPLETE or "Trade complete.") then tradeResult(t) return end
        for _,id in ipairs(failures) do if msg==_G[id] then clearTrade(t) return end end
    else updateTrade() end
end

local cast = {UNIT_SPELLCAST_START=true,UNIT_SPELLCAST_CHANNEL_START=true}
local function journeyEvent(event,a,b,c)
    local r=Z.ride
    if not r then return end
    if event=="CONFIRM_SUMMON" then
        if r.promptClosedAt and not r.acceptedSummon and not r.landed then Z.ResetSummon(r) end
        if not r.joined and Z.steps[r.state]<Z.steps.accepted then Z.RosterChanged(r) end
        if Z.steps[r.state]<Z.steps.accepted or r.landed or r.summonAt then return end
        r.pending = {}
        matchSummon(r,r.pending,0)
    elseif event=="CANCEL_SUMMON" then
        if not r.landed and not r.acceptedSummon and (r.pending or r.summonAt or r.state=="portal") then
            dismissPrompt(r)
        end
    elseif cast[event] then
        local unit=Z.Public(a)
        if type(unit)~="string" or Z.Public(c)~=698 or Z.steps[r.state]<Z.steps.accepted then return end
        local caster=Z.UnitKey(unit)
        if caster and (caster==r.key or caster==r.caster or (r.d.summoner and Z.Key(r.d.summoner)==caster))
            and read(UnitIsUnit,unit.."target","player") then Z.Summoning(r) end
    elseif event=="GROUP_ROSTER_UPDATE" or event=="GROUP_LEFT" or event=="GROUP_JOINED" then
        Z.RosterChanged(r)
    elseif event=="PLAYER_ENTERING_WORLD" or event:find("^ZONE_CHANGED") then Z.CheckLanding(r) end
end

function Z.BindJourney(handlers)
    local retryRealm
    for _,e in ipairs({"TRADE_SHOW","TRADE_UPDATE","TRADE_MONEY_CHANGED","PLAYER_TRADE_MONEY","TRADE_ACCEPT_UPDATE",
        "TRADE_CLOSED","TRADE_REQUEST_CANCEL","UI_INFO_MESSAGE","UI_ERROR_MESSAGE"}) do
        local event=e
        handlers[e]=function(...) handleTrade(event,...) end
    end
    for _,e in ipairs({"CONFIRM_SUMMON","CANCEL_SUMMON","PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","ZONE_CHANGED","GROUP_LEFT","GROUP_JOINED",
        "ZONE_CHANGED_INDOORS","GROUP_ROSTER_UPDATE","UNIT_SPELLCAST_SENT","UNIT_SPELLCAST_START","UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_CHANNEL_STOP","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED"}) do
        local event=e
        handlers[e]=function(...)
            if event=="PLAYER_ENTERING_WORLD" then
                Z.RefreshRealm()
                -- Some clients expose neither the realm nor the GUID at login.
                if Z.autoWorld=="" and not retryRealm then
                    retryRealm=true
                    C_Timer.After(2,function()
                        retryRealm=nil
                        if Z.autoWorld=="" then Z.RefreshRealm() end
                    end)
                end
            end
            if Z.ride then journeyEvent(event,...)
            elseif Z.RallyEvent then Z.RallyEvent(event,...) end
            if event=="GROUP_ROSTER_UPDATE" or event=="GROUP_LEFT" then
                Z.PruneGuests()
                Z.CheckClickerRoster()
            end
            if Z.drive.active then Z.DriverEvent(event,...) end
        end
    end
end
