local _,Z=...
local W=Z.ui
local C,text,pic,button=W.c,W.Text,W.Pic,W.Button
local lines={
    "My Zuber to {stop} is here!",
    "Catching a Zuber to {stop}!",
    "Next stop, {stop}. Thanks, Zuber!",
    "Why walk when you can Zuber? Off to {stop}!",
    "Zuber express to {stop}. See you there!",
}
Z.shoutoutDefaults=lines

-- Only an explicit player click may post in nearby chat. No ad text,
-- character names, fares, addon payloads or chat links are substituted.
function Z.CheckShoutout(value)
    if type(value)~="string" or #value>512 or value:find("[%c|]") then
        return nil,"Use one line of plain text without chat links."
    end
    value=Z.Trim(value)
    if value=="" then return nil,"Enter a message or restore the default." end
    if value:sub(1,1)=="/" then return nil,"Leave out the slash command. Zuber uses /say." end
    local rest,count=value:gsub("{stop}","")
    if count>1 or rest:find("[{}]") then return nil,"Use {stop} once or leave it out." end
    if #value>84 then return nil,"Shorten your message to fit the summon notice." end
    return value
end

function Z.ShoutoutText(i)
    local saved=Z.db.shoutoutLines
    return type(saved)=="table" and Z.CheckShoutout(saved[i]) or lines[i]
end

function Z.ShoutoutLine(value,d)
    local stop,_,category=Z.PlaceInfo(d.dest)
    if category=="Other" then stop="a mystery stop"
    elseif d.door and Z.doors[stop] then stop=Z.doors[stop].label end
    return (value:gsub("{stop}",function() return stop end))
end

function Z.SaveShoutout(i,value)
    local clean,why=Z.CheckShoutout(value)
    if not clean or not lines[i] then return nil,why end
    local db=Z.db
    if type(db.shoutoutLines)~="table" then db.shoutoutLines={} end
    db.shoutoutLines[i]=clean~=lines[i] and clean or nil
    W.CloseShoutout()
    return true
end

function Z.ShoutoutCooldown()
    local last=Z.db.lastShoutout
    if type(last)~="number" then return 0 end
    return math.max(0,math.min(900,last+900-GetServerTime()))
end

local function pick()
    local selected,previous=Z.db.shoutoutSlot,Z.db.lastShoutoutSlot
    if lines[selected] then return selected end
    if not lines[previous] then return math.random(#lines) end
    local i=math.random(#lines-1)
    return i>=previous and i+1 or i
end

-- The prompt can expire, change summoner, or be answered between mouse
-- down and mouse up. A driver reporting a portal never qualifies on its own.
local function eligible(r)
    if Z.db.shoutouts~=true or Z.ride~=r or r.shouted or r.state~="portal"
        or not r.summonAt or r.acceptedSummon or r.landed or r.promptClosedAt
        or Z.trade or Z.ShoutoutCooldown()>0 or not Z.ChatAllowed() then return false end
    local ok,inside=pcall(IsInInstance)
    if not ok or Z.Public(inside)~=false then return false end
    local left=Z.PromptTimeLeft()
    if type(left)~="number" or left<=0 then return false,true end
    local api=C_SummonInfo and C_SummonInfo.GetSummonConfirmSummoner or GetSummonConfirmSummoner
    local read,who=pcall(api)
    return read and Z.SamePeer(Z.Public(who),r.summonerAddr)
end

-- Share the notification area with the normal ready notice. Never modify
-- the game's confirmation window, the aura or the trade controls.
function W.CloseShoutout()
    local t=W.toast
    local f=t and t.shout
    if not f or not f.token then return end
    f.ride.shoutout=nil
    f.ride,f.token=nil,nil
    f:Hide()
    t:Hide()
    t.basic:Show()
    t:SetSize(444,68)
    W.PositionToast()
    Z.Changed()
end

function W.CheckShoutout(r)
    if not eligible(r) then W.CloseShoutout() end
end

local function click(b,mouse)
    local f=W.toast.shout
    local token,r,down=f.token,f.ride,b.down
    b.down=nil
    if not token or not f:IsVisible() or mouse~="LeftButton" or down and down~=token then return end
    if b==f.dismiss then return W.CloseShoutout() end
    if token~=r.shoutout or not eligible(r) or token.line~=Z.ShoutoutLine(Z.ShoutoutText(token.slot),r.d) then
        return W.CloseShoutout()
    end
    W.CloseShoutout()
    if not Z.SendChatLine(token.line,"SAY") then
        return Z.Notify("Nearby chat was blocked. Your summon is still waiting.")
    end
    r.shouted=true
    Z.db.lastShoutout,Z.db.lastShoutoutSlot=GetServerTime(),token.slot
end

local function build(t)
    local f=W.Group(t,0,0,444,100)
    t.shout=f
    pic(f,"Surface",0,0,444,100,nil,"BACKGROUND")
    f.image=pic(f,"StampTown",14,11,56,39)
    f.title=text(f,"Summon ready",82,8,186,23,15,C.white,true)
    text(f,"Check the in-game prompt",82,29,187,20,12,C.soft)
    f.say=button(f,271,13,124,35,"Say nearby","Message",click,"Primary")
    f.dismiss=button(f,401,15,30,30,"","X",click,"Clear")
    W.Tip(f.say)
    W.Tip(f.dismiss,"Dismiss the shoutout. Your summon stays open.")
    f.preview=text(f,"",18,50,408,44,13,C.mint)
    f.preview:SetWordWrap(true)
    f.preview:SetNonSpaceWrap(true)
    for _,b in ipairs({f.say,f.dismiss}) do
        b:RegisterForClicks("LeftButtonUp")
        b:HookScript("OnMouseDown",function(self) self.down=f.token end)
    end
    return f
end

local function offer(r,token)
    token.slot=pick()
    token.line=Z.ShoutoutLine(Z.ShoutoutText(token.slot),r.d)
    W.TradeNote("Summon ready",r.d.dest.."   /   Check the in-game prompt")
    local t=W.toast
    local f=t.shout or build(t)
    f.ride,f.token,r.shoutout=r,token,token
    f.say.tip="Post to nearby players in /say. This leaves your summon open.\n"..token.line
    f.preview:SetFont(W.art.."Vera.ttf",13,"")
    f.preview:SetText(token.line)
    if f.preview.IsTruncated and f.preview:IsTruncated() then
        f.preview:SetFont(W.art.."Vera.ttf",11,"")
    end
    W.Landscape(f.image,W.Scene(r.d))
    t.basic:Hide()
    t:SetSize(444,100)
    f:Show()
    W.PositionToast()
    W.FadeIn(f)
end

function W.SummonReady(r,token)
    local ready,waiting=eligible(r)
    if ready then return offer(r,token) end
    W.Toast("Summon ready",r.d.dest.."   /   Check the in-game prompt")
    if not waiting or not W.toast then return end
    -- The name can become available one frame before the timer. Check just
    -- once more, without replacing a newer notice or reviving a closed prompt.
    local serial,at=W.toast.serial,r.summonAt
    C_Timer.After(.3,function()
        if W.toast.serial==serial and W.toast.basic:IsVisible() and r.summonAt==at and eligible(r) then
            offer(r,token)
        end
    end)
end
