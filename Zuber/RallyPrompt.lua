local _,Z=...
local P,R,W=Z.party,Z.Rally,Z.ui

-- Only local game events may light the screen. A reservation on its own
-- cannot create a prompt, a ride, an arrival, a receipt or a group message.
local function read(fn,...)
    if type(fn)=="function" then
        local ok,val=pcall(fn,...)
        if ok then return Z.Public(val) end
    end
end

function Z.EndRallyPrompt(accepted)
    local q=Z.rallyPrompt
    Z.rallyPrompt=nil
    if not q or not q.live then return end
    if not Z.ride then Z.StopAura() end
    if accepted and q.rec==P.Mine() then q.rec.accepted=true end
    if q.toast and W.toast and W.toast.serial==q.toast and not Z.trade then W.TradeNote() end
    P.Invalidate(true)
end

local function match(q,tries)
    if q~=Z.rallyPrompt then return end
    if Z.ride or Z.drive.active or P.Mine()~=q.rec then return Z.EndRallyPrompt() end
    local api=C_SummonInfo and C_SummonInfo.GetSummonConfirmSummoner or GetSummonConfirmSummoner
    local who=read(api)
    if type(who)~="string" or who=="" or who=="Unknown" or who==UNKNOWN or who==UNKNOWNOBJECT then
        if tries>=4 then return Z.EndRallyPrompt() end
        C_Timer.After(.5,function() match(q,tries+1) end)
        return
    end
    local me=R.Board(q.place).mine
    local caster=me and me.claim
    if not caster or caster.key~=q.key or caster.guid~=q.guid or Z.Key(who)~=caster.key
        or (Z.Name(who)~=who and who:lower()~=caster.key:gsub(" ","-")
            and who:match("%-([^%-]+)$")~=Z.localRealm) then return Z.EndRallyPrompt() end
    q.live=true
    if Z.IsOpen() and (W.view=="rally" or W.view=="party") then W.window:Hide() end
    Z.PlayAura()
    if not Z.trade then
        W.Toast("Group summon ready",caster.name.."   /   Check the game prompt")
        q.toast=W.toast.serial
    end
    P.Invalidate(true)
end

function Z.CheckRallyPrompt()
    local q=Z.rallyPrompt
    if Z.ride or Z.drive.active or GetTime()-q.at>150
        or GetTime()-q.at>=1 and Z.PromptTimeLeft()==0 then Z.EndRallyPrompt() end
end

function Z.RallyEvent(event,unit,_,spell)
    if event=="CANCEL_SUMMON" or event=="GROUP_LEFT" or event=="GROUP_JOINED" or event=="PLAYER_ENTERING_WORLD" then
        if Z.rallyPrompt then Z.EndRallyPrompt() end
        return
    end
    local prompt=event=="CONFIRM_SUMMON"
    if not prompt and not ((event=="UNIT_SPELLCAST_START" or event=="UNIT_SPELLCAST_CHANNEL_START")
        and Z.Public(spell)==698 and type(Z.Public(unit))=="string") then return end
    if prompt and Z.rallyPrompt then Z.EndRallyPrompt() end
    local rec=P.Mine()
    if Z.drive.active or not rec or rec.state~="N" then return end
    local me=R.Board(rec.place).mine
    local caster=me and me.claim
    if not caster then return end
    if prompt then
        local q={at=GetTime(),key=caster.key,guid=caster.guid,rec=rec,place=rec.place}
        Z.rallyPrompt=q
        match(q,0)
    elseif not Z.rallyPrompt and not rec.accepted and caster.key==Z.UnitKey(unit)
        and read(UnitIsUnit,unit.."target","player") and GetTime()>=(rec.nextNotice or 0) then
        rec.nextNotice=GetTime()+6
        W.Toast("Ritual started",caster.name.."   /   "..rec.place)
    end
end
