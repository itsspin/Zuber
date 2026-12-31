local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local p

function W.TrendButton(parent,x,y,w,caption,from)
    local b=button(parent,x,y,w,34,caption,"Signal",function(self)
        local down=self.down
        self.down=nil
        if not self:IsVisible() or not self.dest or down and
            (down.dest~=self.dest or down.world~=Z.MarketWorld()) then
            return W.Alert("The stop changed. Check the new destination.")
        end
        W.OpenTrend(self.dest,from)
    end,caption=="" and "Icon" or "Button")
    W.Tip(b,"Fare trends. Compare observed asking prices over 14 days and by local time. Based only on quotes this character has seen.")
    b:HookScript("OnMouseDown",function(self) self.down={dest=self.dest,world=Z.MarketWorld()} end)
    b:HookScript("OnHide",function(self) self.down=nil end)
    return b
end

local function close()
    local from=W.market.trendFrom
    W.market.trendDest=nil
    if from=="studio" then W.OpenStudio("demand")
    elseif from=="market" then
        W.Draw()
        W.FadeIn(W.market.base)
    else W.Show(from) end
end

function W.OpenTrend(dest,from)
    if not Z.FareTrend(dest) then
        local alert=Z.IsOpen() and W.Alert or Z.Notify
        return alert("Choose a known stop and realm to view trends.")
    end
    if not W.window then W.Build() end
    if not W.market then W.BuildScout(W.window) end
    W.market.trendDest,W.market.trendFrom=dest,from or "market"
    if W.view=="market" and Z.IsOpen() then W.ClearAlert() W.Draw() else W.Show("market") end
    W.FadeIn(p)
end

local function hours(n)
    return n..(n==1 and " hour" or " hours")
end

local function inspect()
    local item=p.hover or p.latest
    if not item then p.readout:SetText("") return end
    local day=item.day
    p.readout:SetText(day.label.."    /    "..(day.median and Z.Cost(day.median).."    /    "..hours(day.n) or "No sample"))
end

local function highlight(c,on)
    c.track:SetAlpha(on and 1 or .55)
    c.ink:SetVertexColor(unpack(on and C.lilac or c.tint))
    c.label:SetTextColor(unpack(on and C.lilac or c.dateColor))
end

local function column(i)
    local c=W.At(CreateFrame("Frame",nil,p),p,284+(i-1)*34,220,34,154)
    c:EnableMouse(true)
    c.tint,c.dateColor=i==14 and C.gold or C.mint,i==14 and C.gold or C.soft
    c.track=pic(c,"PassTrack",8,0,18,119,nil,"BACKGROUND")
    c.track:SetAlpha(.55)
    c.ink=pic(c,"PassFill",8,0,18,119,c.tint)
    c.dot=pic(c,"Dot",14,113,6,6,C.dim)
    c.label=text(c,"",0,122,34,27,12,c.dateColor,i==14,"CENTER")
    c:SetScript("OnEnter",function(self)
        p.hover=self
        highlight(self,true)
        inspect()
    end)
    c:SetScript("OnLeave",function(self)
        if p.hover==self then p.hover=nil end
        highlight(self,false)
        inspect()
    end)
    return c
end

local function tile(i)
    local t=W.Group(p,24+(i-1)*191,440,179,116)
    t.bg=pic(t,"Surface",0,0,179,116,nil,"BACKGROUND")
    t.title=text(t,"",15,8,152,24,14,C.white,true)
    t.time=text(t,"",15,31,150,20,12,C.muted)
    t.amount=text(t,"",15,52,152,30,17,C.gold,true)
    t.sample=text(t,"",15,83,152,22,12,C.soft)
    return t
end

local function build()
    p=W.Group(W.market,0,0,800,566)
    W.market.trend=p
    p.back=button(p,25,78,99,36,"Back","Prev",close)
    text(p,"Fare trends",143,72,365,46,28,C.white,true)
    p.caption=text(p,"",29,122,532,29,15,C.soft)
    pic(p,"Sheet",24,162,752,231,nil,"BACKGROUND")
    p.art=pic(p,"Town",44,180,82,57)
    text(p,"LIVE MEDIAN",140,184,128,22,12,C.mint,true)
    p.drivers=text(p,"",140,208,135,22,12,C.soft)
    p.live=text(p,"",44,241,225,37,21,C.white,true)
    p.verdict=text(p,"",45,276,221,25,13,C.soft,true)
    p.typical=text(p,"",45,315,226,24,13,C.gold,true)
    p.basis=text(p,"",45,339,225,24,12,C.muted)
    text(p,"Daily medians",290,174,175,28,15,C.white,true)
    p.readout=text(p,"",453,176,296,25,12,C.mint,true,"RIGHT")
    p.cols={}
    for i=1,14 do p.cols[i]=column(i) end
    p.empty=text(p,"",290,240,462,81,14,C.soft,false,"CENTER")
    p.empty:SetWordWrap(true)
    text(p,"Typical by local time",27,399,294,37,18,C.white,true)
    text(p,"At least 5 previous hours across 3 days",334,399,435,37,13,C.muted,false,"RIGHT")
    p.tiles={}
    for i=1,4 do p.tiles[i]=tile(i) end
    p:HookScript("OnHide",function()
        if p.hover then highlight(p.hover,false) p.hover=nil end
    end)
end

local function graph(report)
    p.latest=nil
    local days=report and report.days
    for i,c in ipairs(p.cols) do
        local d=days and days[i]
        c.day=d
        c:SetShown(d~=nil)
        if d then
            c.label:SetText(d.short)
            c.ink:SetShown(d.median~=nil)
            c.dot:SetShown(d.median==nil)
            if d.median then
                p.latest=c
                local h=math.max(3,119*d.median/math.max(1,report.peak))
                c.ink:ClearAllPoints()
                W.At(c.ink,c,8,119-h,18,h)
            end
        end
    end
    p.empty:SetShown(not p.latest)
    if not p.latest then
        p.empty:SetText(report and "Each hour needs 3 drivers at this stop.\nDaily prices will appear as you play." or "Select a realm in Settings to see your local history.")
        for _,c in ipairs(p.cols) do c:Hide() end
        p.hover=nil
    end
    inspect()
    for i,t in ipairs(p.tiles) do
        local b=report and report.bands[i]
        t:SetShown(b~=nil)
        if b then
            local current=i==report.current
            t.bg:SetTexture(W.art..(current and "SpotActive" or "Surface"))
            t.title:SetText(b.name)
            t.title:SetTextColor(unpack(current and C.mint or C.white))
            t.time:SetText(b.time..(current and "    /    Now" or ""))
            t.amount:SetText(b.median and Z.Cost(b.median) or "Learning")
            t.amount:SetTextColor(unpack(b.median and C.gold or C.muted))
            t.sample:SetText(hours(b.n).."   /   "..b.days..(b.days==1 and " day" or " days"))
        end
    end
end

function W.DrawTrend()
    if not p then build() end
    p:Show()
    local dest=W.market.trendDest
    local report=Z.FareTrend(dest)
    local world=Z.MarketWorld()
    local market=Z.Market(dest)
    local m=market.exact or market
    if p.report~=report or p.dest~=dest then
        p.report,p.dest=report,dest
        local theme=Z.ThemeFor(dest)
        W.Landscape(p.art,theme and theme[1] or W.Scene({dest=dest,category=select(3,Z.PlaceInfo(dest))}))
        p.caption:SetText((Z.doors[dest] and Z.doors[dest].label or dest).."    /    "
            ..(world~="" and Z.worldNames[world:byte()-63] or "Unknown realm").."    /    14 days")
        graph(report)
    end
    local b=report and report.basis
    local signal=m.count>=3 and Z.UnusualFare(dest,m.median)
    p.drivers:SetText(m.count..(m.count==1 and " driver" or " drivers").."    /    2 min")
    p.live:SetText(m.median and Z.Cost(m.median) or "No quotes")
    local verdict=m.count<3 and "Needs 3 drivers" or "No baseline yet"
    if m.count>=3 and b then
        local diff=m.median-b.median
        verdict=diff==0 and "At typical price" or Z.Cost(math.abs(diff))..(diff>0 and " above usual" or " below usual")
    end
    p.verdict:SetText(verdict)
    p.verdict:SetTextColor(unpack(signal and C.gold or C.soft))
    p.typical:SetText(b and "Typical   "..Z.Cost(b.median) or "Building history")
    p.basis:SetText(b and ((b.name or "All hours").."    /    "..hours(b.n)) or "Only your observations")
    return "Hourly medians from 3+ drivers. Hover a day for its price. A dot means no sample."
end
