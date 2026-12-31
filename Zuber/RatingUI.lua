local _,Z=...
local W,C=Z.ui,Z.ui.c
local unpack=unpack or table.unpack
local text,pic=W.Text,W.Pic

-- The fractional star clips the texture rather than squeezing it.
function W.ScoreBar(parent,x,y,size,step)
    local bar=W.Group(parent,x,y,4*step+size,size)
    bar.size=size
    for i=1,5 do
        pic(bar,"Star",(i-1)*step,0,size,size,C.dim,"BORDER")
        bar[i]=pic(bar,"StarFill",(i-1)*step,0,size,size,C.gold)
    end
    return bar
end

function W.PaintScore(bar,score)
    score=score or 0
    if bar.score==score then return end
    bar.score=score
    for i=1,5 do
        local fraction=math.min(1,score-i+1)
        bar[i]:SetShown(fraction>0)
        if fraction>0 then
            bar[i]:SetWidth(bar.size*fraction)
            bar[i]:SetTexCoord(0,fraction,0,1)
        end
    end
end

local function scoreLine(p,label,y)
    local line=W.Group(p,17,y,326,27)
    text(line,label,0,0,100,27,13,C.soft,true)
    line.bar=W.ScoreBar(line,98,5,17,20)
    line.value=text(line,"",198,0,128,27,13,C.gold,true,"RIGHT")
    return line
end

local function updateLine(line,avg,n,empty)
    W.PaintScore(line.bar,avg)
    line.value:SetText(avg and (Z.ScoreText(avg).."    ("..n..")") or empty)
    line.value:SetTextColor(unpack(not avg and C.muted or avg<3 and C.red or C.gold))
end

local function newCard()
    local p=CreateFrame("Frame",nil,W.window)
    p:SetFrameStrata("TOOLTIP")
    p:SetSize(360,161)
    p:EnableMouse(false)
    p:Hide()
    p.base=pic(p,"Sheet",0,0,360,161,nil,"BACKGROUND")
    p.surface=pic(p,"Sheet",0,0,360,161,nil,"BORDER")
    p.title=text(p,"",17,10,241,25,16,C.white,true)
    p.price=text(p,"",257,10,86,25,13,C.gold,true,"RIGHT")
    p.stats=text(p,"",17,35,326,20,12,C.muted)
    p.shared=scoreLine(p,"Reported",61)
    p.personal=scoreLine(p,"From you",89)
    p.note=text(p,"",17,123,326,25,12,C.mint)
    p.proof=text(p,"",17,150,326,22,12,C.mint,true)
    p.history=text(p,"",17,175,326,24,12,C.white,true)
    p.endings=text(p,"",17,198,326,22,12,C.muted)
    W.ratingCard=p
    return p
end

local function history(p,d)
    local title,s=Z.Reliability(d.key)
    local count=Z.VerifiedTrips(d)
    p.proof:SetText(count>0 and ("Verified with you   /   "..count..(count==1 and " trip" or " trips")) or "No verified trips with you yet")
    p.proof:SetTextColor(unpack(count>0 and C.mint or C.muted))
    local endings
    if s then
        local n=s.cancelled+s.lost
        if s.arrived>0 then
            local parts={}
            if s.declined>0 then parts[#parts+1]=s.declined.." declined" end
            if n>0 then parts[#parts+1]=n.." ended early" end
            if s.offline+s.timeout>0 then parts[#parts+1]=(s.offline+s.timeout).." missed" end
            if #parts>0 then endings=table.concat(parts,"   /   ") end
        end
    end
    p.history:SetText(title and ("With you     "..title) or "")
    p.endings:SetText(endings or "")
    local height=endings and 232 or title and 211 or 186
    p.base:SetHeight(height)
    p.surface:SetHeight(height)
    p:SetHeight(height)
end

local function position(p,b)
    p:ClearAllPoints()
    local win=W.window
    local scale=win:GetEffectiveScale()/UIParent:GetEffectiveScale()
    -- Prefer the margin next to the browser. Keep the card in the window
    -- when the window is at a screen edge or the display is narrow.
    if win:GetRight() and (win:GetRight()+362)*scale<UIParent:GetWidth() then
        p:SetPoint("BOTTOMLEFT",b,"BOTTOMRIGHT",14,-12)
    elseif win:GetLeft() and win:GetLeft()>362 then
        p:SetPoint("BOTTOMRIGHT",b,"BOTTOMLEFT",-14,-12)
    else
        p:SetPoint("BOTTOMLEFT",b,"TOPLEFT",70,4)
    end
end

local function show(b)
    local d=b.d
    if not d or not b:IsVisible() then return end
    local p=W.ratingCard or newCard()
    history(p,d)
    position(p,b)
    p.row=b
    p.title:SetText(d.name)
    p.price:SetText(Z.Cost(d.price))
    local info=d.team and d.team.." in crew" or "Crew unknown"
    if d.seats then info=info.."   /   "..d.seats..(d.seats==1 and " seat" or " seats") end
    local estimate=Z.WaitText(d)
    if estimate then info=info.."   /   ~"..estimate
    elseif d.avg then info=info.."   /   "..Z.Age(d.avg).." average" end
    p.stats:SetText(info)
    local avg,n=Z.Score("driver",d.key)
    updateLine(p.shared,d.reported,d.samples,"Not shared")
    updateLine(p.personal,avg,n,"No reviews yet")
    local risk=Z.Risk("driver",d.key,avg,n,nil,d)
    local note=risk and "Below 3 stars. Review before booking." or d.danger and "PvP activity reported"
        or d.landings and (d.landings..(d.landings==1 and " landing" or " landings").." reported by this driver")
        or (d.region~="" and d.region~=d.dest) and (d.dest.."   /   "..d.region) or d.dest
    p.note:SetText(note)
    p.note:SetTextColor(unpack((risk or d.danger) and C.red or C.mint))
    p:Show()
end

function W.CloseRatingCard(b)
    local p=W.ratingCard
    if p and (not b or p.row==b) then
        p.row=nil
        p:Hide()
    end
end

function W.BindRatingCard(b)
    local function enter() show(b) end
    local function leave() W.CloseRatingCard(b) end
    for _,area in ipairs({b,b.book}) do
        area:HookScript("OnEnter",enter)
        area:HookScript("OnLeave",leave)
        area:HookScript("OnHide",leave)
    end
end

function W.UpdateRatingCard(b)
    local p=W.ratingCard
    if p and p.row==b then
        if b.d then show(b) else W.CloseRatingCard(b) end
    end
end
