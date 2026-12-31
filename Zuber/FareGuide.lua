local _, Z = ...
local W, C = Z.ui, Z.ui.c
local text, button = W.Text, W.Button
local unpack=unpack or table.unpack

local function market()
    local m=Z.Market(W.setup.dest:GetText())
    local door=W.setup.confirmed and Z.doors[m.dest]~=nil
    return door and m.exact or m,m.dest,door
end

-- Compare a draft to the rounded suggestion without writing to the field.
local function compare()
    local p=W.setup.guide
    local input=Z.Trim(W.setup.fare:GetText())
    local amount=(input:match("^%d+$") or input:match("^%d+%.%d%d?$")) and tonumber(input)
    local copper=amount and math.floor(amount*10000+.5)
    if not p.value or not copper or copper<0 or copper>99999999 then
        p.delta:SetText("")
        return
    end
    local diff=copper-p.value
    local label=diff==0 and "At median" or (diff<0 and "-" or "+")..Z.Cost(math.abs(diff))
    p.delta:SetText(label)
    p.delta:SetTextColor(unpack(diff==0 and C.mint or C.lilac))
end

-- The comparison describes asking prices, never a bill. A stale suggestion
-- must not overwrite the driver's draft, even if a reply lands during a click.
local function useRate(p)
    local down = p.down
    p.down = nil
    if not p:IsVisible() or Z.drive.active or Z.ride then return end
    local m,dest,door=market()
    if not m.suggested or dest ~= p.dest or p.value ~= m.suggested or p.door~=door
        or p.world ~= Z.MarketWorld() or (down and (down.value ~= p.value
            or down.dest ~= p.dest or down.world ~= p.world or down.door~=door)) then
        W.DrawGuide()
        return W.Alert("The fare guide changed. Check the latest figures first.")
    end
    W.setup.fare:SetText(string.format("%d.%02d",math.floor(m.suggested/10000),
        math.floor(m.suggested/100)%100))
    W.setup.fare:ClearFocus()
    W.FadeIn(p)
    W.Alert("Suggested fare copied. You can still edit it before going live.")
end

function W.BuildGuide(setup)
    local p = W.Group(setup,28,112,696,91)
    setup.guide = p
    p.delta=text(setup,"",611,24,111,27,12,C.lilac,true,"RIGHT")
    setup.fare:HookScript("OnTextChanged",compare)
    W.Pic(p,"SpotActive",0,0,696,91,nil,"BACKGROUND")
    p.scene=W.Pic(p,"Town",14,15,84,60)
    p.title=text(p,"",113,9,354,25,14,C.white,true)
    p.data=text(p,"",113,33,355,23,13,C.mint)
    p.note=text(p,"",113,56,355,22,12,C.soft)
    p.use=button(p,479,7,156,35,"Use median",nil,function() useRate(p) end)
    W.Tip(p.use)
    p.use:HookScript("OnMouseDown",function()
        p.down={dest=p.dest,value=p.value,world=p.world,door=p.door}
    end)
    p:HookScript("OnHide",function() p.down=nil end)
    p.refresh=button(p,645,7,35,35,"","Refresh",W.Refresh,"Icon")
    W.Tip(p.refresh,"Ask for fresh listings. The fare guide counts other open and busy drivers in your selected realm from the last two minutes.")
    p.hint=text(p,"",474,52,210,22,12,C.muted,false,"CENTER")
    p.trend=W.TrendButton(p,479,48,201,"Fare trends","drive")
    setup.dest:HookScript("OnTextChanged",function()
        if p:IsVisible() and W.view=="drive" then W.DrawGuide() end
    end)
end

function W.DrawGuide()
    local p=W.setup.guide
    local m,dest,door=market()
    local world=Z.MarketWorld()
    local theme=Z.ThemeFor(m.dest)
    local scene=theme and theme[1] or W.Scene({dest=m.dest,category=select(3,Z.PlaceInfo(m.dest))})
    if p.art~=scene then p.scene:SetTexture(W.art..scene) p.art=scene end
    p.dest,p.value,p.world,p.door=dest,m.suggested,world,door
    compare()
    p.title:SetText("Fare guide    /    "..m.count..(m.count==1 and " recent driver" or " recent drivers"))
    if m.count>0 then
        p.data:SetText("Average  "..Z.Cost(m.mean).."     /     "..m.open.." open")
        p.note:SetText(m.low==m.high and ("Listed at  "..Z.Cost(m.low)) or
            ("Range  "..Z.Cost(m.low).."  -  "..Z.Cost(m.high)))
    else
        p.data:SetText(world=="" and "Select a realm in Settings." or "No recent local fares here.")
        p.note:SetText("Set your own price or refresh for offers.")
    end
    p.use.label:SetText(m.suggested and ("Use "..Z.Cost(m.suggested)) or "Use median")
    p.use.tip="Copy the middle fare, rounded to silver. At least three drivers are needed. A different price never changes your place in line."
    p.hint:SetText(m.suggested and "Suggested median" or "Needs 3 drivers")
    local known=world~="" and Z.ScanPlace(dest)==dest
    p.trend.dest=dest
    p.trend.label:SetText(Z.doors[dest] and "Entrance trends" or "Fare trends")
    p.trend:SetShown(known)
    p.hint:SetShown(not known)
    W.Enable(p.use,m.suggested and not Z.ride)
    W.Paint(p.use,m.suggested~=nil)
    W.Enable(p.refresh,not Z.ride)
end

function W.QuoteMarket(d)
    if d.world=="" or d.world~=Z.MarketWorld() then return end
    local m=Z.Market(d.dest)
    if d.door then m=m.exact or m end
    if d.door or not Z.doors[d.dest] then
        local hint,b=Z.UnusualFare(d.dest,d.price)
        if hint then return hint.."   /   "..(b.name or "Typical").."  "..Z.Cost(b.median) end
    end
    if m.count>=3 then
        return ("Local median  "..Z.Cost(m.median).."  /  "..m.count.." drivers")
    end
end
