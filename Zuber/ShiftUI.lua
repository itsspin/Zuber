local _, Z = ...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local floor=math.floor
local p
local index,helpers,choice=1,2,1
local rates={false,10,20,25}

local function coins(n)
    return n==0 and "0g" or Z.Cost(n)
end

local function duration(n)
    if n>=3600 then return floor(n/3600).."h "..(floor(n/60)%60).."m" end
    if n>=60 then return floor(n/60).."m "..(n%60).."s" end
    return n.."s"
end

function W.OpenHQ(page)
    index=type(page)=="number" and Z.Shifts()[page] and page or 1
    W.Show("hq")
end

function W.HQPage(step)
    local i=index+step
    if not Z.Shifts()[i] then return end
    index=i
    W.Draw()
    W.FadeIn(p.body)
end

local function changeCrew(delta)
    helpers=math.min(4,math.max(1,helpers+delta))
    W.Draw()
end

local function line(parent,label,y,color)
    text(parent,label,22,y,144,28,14,C.soft)
    return text(parent,"",164,y,183,28,15,color or C.white,true,"RIGHT")
end

local function buildRecap(body)
    local f=W.Group(body,0,99,369,292)
    pic(f,"Sheet",0,0,369,292,nil,"BACKGROUND")
    pic(f,"TickCircle",22,19,20,20,C.mint)
    text(f,"Collected",51,14,271,30,17,C.white,true)
    p.total=text(f,"",22,44,327,43,25,C.gold,true)
    p.pace=line(f,"Per open hour",94,C.mint)
    local paceInfo=button(f,128,94,27,28,"?",nil,function()
        W.Alert("Open time includes waiting for riders. Pauses and full queues are excluded.")
    end,"Clear")
    W.Tip(paceInfo,"Total collected, including tips, per hour accepting requests. Waiting for riders counts. Full groups, full queues, pauses and finishing up do not.")
    p.fares=line(f,"Base fares",128)
    p.tips=line(f,"Tips",162)
    p.trips=line(f,"Rides",196)
    p.returns=line(f,"Repeat rides",230,C.lilac)
    local info=button(f,108,230,27,28,"?",nil,function()
        W.Alert("A returning rider has a settled fare in your last 40 entries.")
    end,"Clear")
    W.Tip(info,"Riders with a prior settled fare in your last 40 records on this realm. Queue order stays the same.")
end

local function buildSplit(body)
    local f=W.Group(body,383,99,369,292)
    pic(f,"Sheet",0,0,369,292,nil,"BACKGROUND")
    pic(f,"Users",22,19,20,20,C.lilac)
    text(f,"Crew split",51,14,158,30,17,C.white,true)
    text(f,"Calculator",221,15,126,29,13,C.muted,false,"RIGHT")
    text(f,"Clickers",22,56,104,30,14,C.soft)
    p.less=button(f,211,54,34,34,"","Minus",function() changeCrew(-1) end,"Icon")
    p.helpers=text(f,"",245,54,68,34,17,C.white,true,"CENTER")
    p.more=button(f,313,54,34,34,"","Plus",function() changeCrew(1) end,"Icon")
    p.options={}
    for i,rate in ipairs(rates) do
        local n=i
        local b=button(f,22+(i-1)*83,104,76,34,rate and rate.."%" or "Equal",nil,function()
            choice=n
            W.Draw()
        end)
        W.Tip(b,rate and "Each clicker gets "..rate.."% of total earnings, including tips."
            or "Split all receipts equally between you and your clickers. You keep any leftover copper.")
        p.options[i]=b
    end
    p.each=line(f,"Per clicker",153,C.lilac)
    p.kept=line(f,"You keep",188,C.mint)
    p.share=W.Meter(f,22,229,325,9)
    text(f,"Trade each share manually in game.",22,244,325,29,12,C.muted)
end

function W.BuildHQ(root)
    p=W.Group(root,0,0,800,616)
    W.hq=p
    p:Hide()
    text(p,"Earnings",27,79,211,40,28,C.white,true)
    p.back=button(p,234,83,153,34,"Back to Drive","Prev",function() W.Show("drive") end)
    p.log=button(p,399,83,111,34,"Ride log",nil,W.OpenLog)
    p.ledger=button(p,679,123,97,34,"Ledger","Coin",function() W.OpenStudio("earnings",index) end)
    W.Tip(p.ledger,"What you keep after agreed crew shares. The calculator below is for hypothetical splits.")
    p.ledger:SetShown(Z.Public(select(2,UnitClass("player")))=="WARLOCK")
    text(p,"Your last 8 shifts on this character",28,123,355,30,14,C.soft)
    p.scout=button(p,399,123,111,34,"My pace",nil,function() W.OpenScout(true) end)
    W.Tip(p.scout,"Compare earnings per open hour by destination on this realm.")

    local body=W.Group(p,24,167,752,391)
    p.body=body
    pic(body,"Surface",0,0,752,86,nil,"BACKGROUND")
    p.image=pic(body,"Grove",14,11,92,64)
    p.status=text(body,"",123,12,290,25,13,C.mint,true)
    p.place=text(body,"",123,37,305,33,19,C.white,true)
    pic(body,"Clock",439,18,18,18,C.soft)
    p.elapsed=text(body,"",465,10,120,34,15,C.white,true)
    p.open=text(body,"",439,40,148,29,12,C.mint)
    p.prev=button(body,590,26,34,34,"","Prev",function() W.HQPage(-1) end,"Icon")
    p.next=button(body,701,26,34,34,"","Next",function() W.HQPage(1) end,"Icon")
    p.pages=text(body,"",624,26,77,34,13,C.soft,true,"CENTER")
    W.Tip(p.prev,"Newer shift")
    W.Tip(p.next,"Older shift")
    buildRecap(body)
    buildSplit(body)

    local empty=W.Group(p,24,167,752,391)
    p.empty=empty
    pic(empty,"Sheet",0,0,752,391,nil,"BACKGROUND")
    pic(empty,"Town",307,55,138,96)
    text(empty,"Your first shift",24,171,704,40,22,C.white,true,"CENTER")
    text(empty,"Go live to track hourly earnings, tips and your crew's share.",24,215,704,30,15,C.soft,false,"CENTER")
    empty.scout=button(empty,278,277,196,41,"Scout a location",nil,W.OpenScout,"Primary",14)
end

function W.DrawHQ()
    local list=Z.Shifts()
    if not list[index] then index=1 end
    local s=list[index]
    p.body:SetShown(s~=nil)
    p.empty:SetShown(s==nil)
    if not s then return "Previous fares are still in your ride log." end

    local live=s==Z.drive.shift
    local changed=p.current~=s or p.live~=live or p.size~=#list or p.index~=index
    if changed then
        p.current,p.live,p.size,p.index=s,live,#list,index
        local _,_,category=Z.PlaceInfo(s.dest)
        p.image:SetTexture(W.art..W.Scene({dest=s.dest,category=category}))
        p.status:SetText((live and "LIVE" or "RECAP").."    /    "..date("%b %d, %H:%M",s.at))
        p.place:SetText(s.dest)
        p.pages:SetText(index.." / "..#list)
        W.Enable(p.prev,index>1)
        W.Enable(p.next,index<#list)
    end
    local seconds,pace,open=Z.ShiftPace(s)
    if p.seconds~=seconds then
        p.seconds=seconds
        p.elapsed:SetText(duration(seconds))
    end
    if changed or p.openTime~=open then
        p.openTime=open
        p.open:SetText(open and duration(open).." open" or "Open time unknown")
    end
    if changed or p.hourly~=pace then
        p.hourly=pace
        p.pace:SetText(pace and coins(pace) or not open and "Untracked" or (live and "After 1 min" or "Under 1 min"))
    end
    local receipt=changed or p.count~=s.count
    if receipt then
        p.count=s.count
        p.total:SetText(coins(s.total))
        p.fares:SetText(coins(s.total-s.tips))
        p.tips:SetText(coins(s.tips))
        p.trips:SetText(s.count)
        p.returns:SetText(s.returns)
    end
    local settings=p.crew~=helpers or p.choice~=choice
    if settings then
        p.crew,p.choice=helpers,choice
        p.helpers:SetText(helpers)
        W.Enable(p.less,helpers>1)
        W.Enable(p.more,helpers<4)
        for i,b in ipairs(p.options) do W.Paint(b,i==choice) end
    end
    if receipt or settings then
        local each,kept=Z.ShiftSplit(s,helpers,rates[choice])
        p.each:SetText(coins(each))
        p.kept:SetText(coins(kept))
        W.Fill(p.share,s.total>0 and kept/s.total or 0,C.mint)
    end
    return "Only completed trades count toward earnings. Tips are included."
end
