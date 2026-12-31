local _, Z = ...

-- A live prompt settles into a soft rim. Only the opening pulse animates.
-- A settings preview has the same opening and fades away on its own.
local folder = "Interface\\AddOns\\Zuber\\Art\\Aura"
local duration = 2.45
local sparks = {}
local sin, cos, abs, min = math.sin, math.cos, math.abs, math.min
local unpack = unpack or table.unpack
local mint, violet = {.62,1,.92}, {.74,.63,1}

local function texture(parent, name, layer)
    local t = parent:CreateTexture(nil, layer)
    if name then t:SetTexture(folder .. name) end
    if layer ~= "BACKGROUND" then t:SetBlendMode("ADD") end
    return t
end

local function build()
    local f = CreateFrame("Frame", nil, UIParent)
    f:Hide()
    f:SetAllPoints(UIParent)
    f:SetFrameStrata("HIGH")
    f:EnableMouse(false)
    f.veil = texture(f, "Veil", "BACKGROUND")
    f.veil:SetAllPoints(f)
    f.gate = texture(f, nil, "ARTWORK")
    f.gate:SetPoint("CENTER", f, "CENTER", 0, 0)
    Z.aura = f
    return f
end

-- Reduced motion never needs the spark texture or its 24 animated regions.
local function buildSparks(f)
    for i = 1, 24 do
        local star = texture(f, "Spark", "OVERLAY")
        -- Angular offsets are fixed, so replaying never perturbs the game's RNG.
        local angle = (i + .28*sin(i*1.8)) * math.pi/12
        local x, y = cos(angle), sin(angle)
        local edge = (abs(x)^3 + abs(y)^3)^(-1/3)
        sparks[i] = {
            t = star, x = edge*x, y = edge*y, size = 13 + (i*17)%32,
            radius = .78 + .15 * ((i*7)%13)/12, speed = .07 + .085 * sin(i*.93)^2,
        }
    end
end

function Z.StopAura()
    local f = Z.aura
    if not f then return end
    f.hold = nil
    f:SetScript("OnUpdate", nil)
    f:Hide()
    f:SetAlpha(0)
end

local function ease(v)
    v = min(v, 1)
    return v*v*(3-2*v)
end

local function update(f, elapsed)
    f.time = min(duration, f.time + elapsed)
    if f.time >= duration and not f.hold then Z.StopAura() return end
    local time = f.time
    local u = time / duration
    if f.quiet then
        f:SetAlpha(.52 * ease(time/.68) * (f.hold and 1 or ease((duration-time)/1.6)))
        if f.hold and time>=.68 then f:SetScript("OnUpdate", nil) end
        return
    end
    local fade = ease((duration-time)/1.93)
    f:SetAlpha(ease(time/.36) * (f.hold and (.55+.45*fade) or fade))
    local expansion = 1 + (f.hold and .055 or .105) * (1-(1-u)^3)
    f.gate:SetSize(f.w*expansion, f.h*expansion)
    local w, h, turn = f.w*.5, f.h*.5, u*(1-u*.5)
    for i = 1, #sparks do
        local s = sparks[i]
        local radius = s.radius + u*s.speed
        local drift = turn*s.speed
        s.t:SetPoint("CENTER", f, "CENTER",
            (s.x*radius - s.y*drift)*w, (s.y*radius + s.x*drift)*h)
    end
    if time>=duration then f:SetScript("OnUpdate", nil) end
end

local function waiting()
    local r=Z.ride
    if not r then return Z.rallyPrompt and Z.rallyPrompt.live end
    return r and r.summonAt and not r.acceptedSummon and not r.landed and not r.promptClosedAt
end

local function play(preview, dest)
    if not Z.db or (Z.db.auraOff and not preview) then return false end
    local hold = not preview and waiting()
    local f = Z.aura or build()
    local theme=Z.ThemeFor and Z.ThemeFor(dest)
    -- A live prompt always takes priority. While browsing the passport, a
    -- different color can replace a preview without waiting for its fade.
    local switch=preview and f.preview and f.theme~=theme
    if f:IsShown() and (f.hold or (not hold and not switch)) then return false end
    f.preview=preview
    f.w, f.h = UIParent:GetSize()
    local gate=theme and "Halo" or "Gate"
    if gate~=f.gateName then
        f.gateName=gate
        f.gate:SetTexture(folder..gate)
    end
    if f.theme~=theme then
        if theme then f.gate:SetVertexColor(unpack(theme[3]))
        else f.gate:SetVertexColor(1,1,1) end
        f.theme=theme
    end
    local quiet = not not Z.db.reducedMotion
    if quiet then
        f.gate:SetSize(f.w,f.h)
    else
        if not sparks[1] then buildSparks(f) end
        if f.sparkTheme~=theme or not f.sparkScale then
            local primary,secondary=theme and theme[3] or mint,theme and theme[4] or violet
            for i=1,#sparks do
                sparks[i].t:SetVertexColor(unpack(i%3==0 and secondary or primary))
            end
            f.sparkTheme=theme
        end
        local scale = min(f.w/1600, f.h/900)
        if f.sparkScale ~= scale then
            f.sparkScale = scale
            for i = 1, #sparks do
                local size = sparks[i].size*scale
                sparks[i].t:SetSize(size,size)
            end
        end
    end
    if f.quiet ~= quiet then
        for i = 1, #sparks do sparks[i].t:SetShown(not quiet) end
    end
    f.quiet, f.time, f.hold = quiet, 0, hold
    update(f, 0)
    f:SetScript("OnUpdate", update)
    f:Show()
    return true
end

function Z.PlayAura()
    return play(false,Z.ride and Z.ride.d and Z.ride.d.dest or Z.rallyPrompt and Z.rallyPrompt.place)
end
function Z.PreviewAura(dest) return play(true,dest) end

function Z.RefreshAura()
    Z.StopAura()
    if waiting() then return Z.PlayAura() end
end
