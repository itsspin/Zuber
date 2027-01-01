local _, Z = ...
local W = {}
Z.ui = W
W.art = "Interface\\AddOns\\Zuber\\Art\\"
local regular, bold = W.art .. "Vera.ttf", W.art .. "VeraBd.ttf"
local unpack = unpack or table.unpack
local C = {
    white={.95,.98,1}, soft={.77,.84,.94}, muted={.62,.71,.83}, dim={.46,.56,.7},
    mint={.41,.97,.84}, dark={.035,.14,.19}, gold={1,.81,.43}, red={1,.54,.59}, lilac={.78,.71,1},
}
W.c = C

-- Enlarge labels and their hit areas together. Keep the personal zoom
-- independent so toggling large text always restores the previous size.
function W.ReadingScale()
    return Z.db and Z.db.largeText and 1.2 or 1
end

function W.ComfortScale()
    return (Z.db and Z.db.scale or 1)*W.ReadingScale()
end

function W.At(obj, parent, x, y, w, h)
    obj:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    obj:SetSize(w, h)
    return obj
end

function W.Group(parent,x,y,w,h)
    return W.At(CreateFrame("Frame", nil, parent), parent, x,y,w,h)
end

function W.Pic(p, name, x,y,w,h, color, layer)
    local t = W.At(p:CreateTexture(nil, layer or "ARTWORK"), p, x,y,w,h)
    t:SetTexture(W.art .. name)
    if color then t:SetVertexColor(unpack(color)) end
    return t
end

-- Twelve 170x128 cells share one 512px texture. Keep the original stamps
-- for the passport. Scrolling to another region only changes UVs.
local landscapes={}
for i,name in ipairs({"Fire","Blight","Grove","Frost","Town","Dune","Sea","Ruins","Bastion","Crown","Mesa","Moon"}) do
    local x,y=(i-1)%3*170,math.floor((i-1)/3)*128
    landscapes["Stamp"..name]={(x+1)/512,(x+169)/512,(y+1)/512,(y+127)/512}
end
function W.Landscape(t,name)
    if t.landscape==name then return end
    local region=landscapes[name]
    if region then
        if not landscapes[t.landscape] then t:SetTexture(W.art.."Landscapes") end
        t:SetTexCoord(unpack(region))
    else
        t:SetTexture(W.art..name)
        t:SetTexCoord(0,1,0,1)
    end
    t.landscape=name
end

function W.Text(p, value, x,y,w,h, size, color, strong, align)
    local f = W.At(p:CreateFontString(nil, "OVERLAY"), p, x,y,w,h)
    f:SetFont(strong and bold or regular, size, "")
    f:SetTextColor(unpack(color or C.white))
    f:SetJustifyH(align or "LEFT")
    f:SetJustifyV("MIDDLE")
    f:SetWordWrap(false)
    f:SetText(value)
    return f
end

-- Avoid resizing a long destination over adjacent actions. Measure again
-- only when the text or its available width actually changes.
function W.StopLabel(f,value,size)
    local width=f:GetWidth()
    if f.stopWidth==width and f.stopName==value then return end
    f.stopWidth,f.stopName=width,value
    if f.stopSize and f.stopSize~=size then f:SetFont(bold,size,"") end
    f:SetText(value)
    local len=f.GetUnboundedStringWidth and f:GetUnboundedStringWidth() or f:GetStringWidth()
    if len>width-3 then
        size=math.max(11,math.floor((width-3)*size/len))
        f:SetFont(bold,size,"")
    end
    f.stopSize=size
end

local tipOwner
local function showTip(self)
    if not self.tip or self.tip == "" then return end
    tipOwner=self
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    GameTooltip:AddLine(self.tip, .9,.97,1,true)
    GameTooltip:Show()
end
local function hideTip(self)
    if self~=tipOwner then return end
    tipOwner=nil
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
function W.ClearTip()
    if tipOwner then hideTip(tipOwner) end
end
function W.Tip(b, text)
    b.tip = text
    b:HookScript("OnEnter",showTip)
    b:HookScript("OnLeave",hideTip)
    b:HookScript("OnHide",hideTip)
end

local function motion()
    return Z.db and not Z.db.reducedMotion and not Z.db.auraOff
end

-- Width changes are confined to one texture. A new event can redirect
-- an in-flight transition without moving the controls or starting a timer.
local function fill(bar,value)
    bar.value=value
    bar.ink:SetShown(value>0)
    if value>0 then bar.ink:SetWidth(math.max(1,bar.span*value)) end
end
local function stopFill(bar)
    bar:SetScript("OnUpdate",nil)
    fill(bar,bar.goal)
end
local function advance(bar,dt)
    bar.time=bar.time+dt
    if bar.time>=.18 or not motion() then return stopFill(bar) end
    local remaining=1-bar.time/.18
    fill(bar,bar.goal+(bar.start-bar.goal)*remaining*remaining*remaining)
end
function W.Meter(parent,x,y,width,height)
    local bar=W.Group(parent,x,y,width,height)
    bar.value,bar.goal,bar.span=0,0,width
    W.Pic(bar,"PassTrack",0,0,width,height,nil,"BACKGROUND")
    bar.ink=W.Pic(bar,"PassFill",0,0,width,height,C.mint)
    bar.ink:Hide()
    bar:HookScript("OnHide",stopFill)
    return bar
end
function W.Fill(bar,value,color)
    value=math.max(0,math.min(1,value))
    if color~=bar.tint then
        bar.tint=color
        bar.ink:SetVertexColor(unpack(color or C.mint))
    end
    if value==bar.goal then return end
    bar.start,bar.time,bar.goal=bar.value,0,value
    if not motion() or not bar:IsVisible() then return stopFill(bar) end
    bar:SetScript("OnUpdate",advance)
end

-- Page changes lift the incoming content briefly, without moving its hit targets.
local function finishFade(f)
    if not f.fadeTime then return end
    f.fadeTime = nil
    f:SetScript("OnUpdate",nil)
    f:SetAlpha(1)
end

local function fade(f,dt)
    f.fadeTime = f.fadeTime + dt
    if f.fadeTime >= .11 or not motion() then return finishFade(f) end
    local remaining = 1 - f.fadeTime / .11
    f:SetAlpha(1 - .16 * remaining * remaining)
end

function W.FadeIn(f)
    if not f or not motion() or not f:IsVisible() or f:GetScript("OnUpdate") or f:GetAlpha() ~= 1 then return end
    if not f.fadeHook then
        f:HookScript("OnHide",finishFade)
        f.fadeHook = true
    end
    f.fadeTime = 0
    f:SetAlpha(.84)
    f:SetScript("OnUpdate",fade)
end

-- Only buttons under transition receive updates. Reversing direction mid-fade
-- reuses the current brightness, including when crossing a row of rating stars.
local function brighten(b,amount)
    b.light = amount
    local u = amount*amount*(3-2*amount)
    local clear = b.skin == "Clear"
    b.bg:SetVertexColor(.90+.10*u, .93+.07*u, .97+.03*u, clear and u or 1)
    if clear and amount == 0 and not b.hover then b.bg:Hide() end
end

local function highlight(b,dt)
    local target = b.hover and 1 or 0
    local delta = target-b.light
    if not motion() or math.abs(delta) <= dt*10 then
        b:SetScript("OnUpdate",nil)
        brighten(b,target)
    else
        brighten(b,b.light+(b.hover and dt or -dt)*10)
    end
end

local function enter(b)
    if not b:IsEnabled() then return end
    b.hover = true
    if b.skin == "Clear" then b.bg:Show() end
    if motion() then
        b:SetScript("OnUpdate",highlight)
    else
        b:SetScript("OnUpdate",nil)
        brighten(b,1)
    end
end

local function reset(b)
    if not b.hover and b.light == 0 then return end
    b.hover = false
    b:SetScript("OnUpdate",nil)
    brighten(b,0)
end

local function leave(b)
    if not b.hover then return end
    if not motion() or b.light == 0 or not b:IsVisible() then return reset(b) end
    b.hover = false
    b:SetScript("OnUpdate",highlight)
end

local function paint(b)
    local color = b.tint or C.soft
    local style = b.style
    if b.active then style, color = "Pressed", C.mint end
    if style == "Primary" then color = C.dark end
    if b.ink ~= color then
        b.ink = color
        b.label:SetTextColor(unpack(color))
        if b.icon then b.icon:SetVertexColor(unpack(color)) end
    end
    if b.skin ~= style then
        b.skin = style
        b.bg:SetTexture(W.art .. (style=="Primary" and "Opal" or style == "Clear" and "Icon" or style))
        b.bg:SetShown(style ~= "Clear" or b.hover or b.light > 0)
        brighten(b,b.light)
    end
end

function W.Paint(b, selected, tint)
    b.active, b.tint = selected, tint
    paint(b)
end

function W.Enable(b, value)
    local enabled = not not value
    if b:IsEnabled() ~= enabled then
        b:SetEnabled(enabled)
        b:SetAlpha(enabled and 1 or .45)
        if not enabled then reset(b) end
    end
    paint(b)
end

function W.Button(p, x,y,w,h, caption, icon, action, style, size)
    local b = W.At(CreateFrame("Button", nil, p), p, x,y,w,h)
    b.style = style or "Button"
    b.light = 0
    b.bg = W.At(b:CreateTexture(nil,"BACKGROUND"),b,0,0,w,h)
    local pad = 0
    if icon then
        local s = caption == "" and 20 or 17
        pad = caption ~= "" and 21 or 0
        b.icon = W.Pic(b, icon, pad > 0 and 11 or (w-s)/2, (h-s)/2, s,s)
    end
    b.label = W.Text(b,caption,pad,0,w-pad,h,size or 12,C.soft,true,"CENTER")
    b:SetScript("OnClick", action)
    b:SetScript("OnEnter",enter)
    b:SetScript("OnLeave",leave)
    b:SetScript("OnHide",reset)
    paint(b)
    return b
end

function W.Input(p, x,y,w, placeholder, max, search)
    local host = W.Group(p,x,y,w,42)
    local bg = W.Pic(host,"Field",0,0,w,42,nil,"BACKGROUND")
    local l, r = search and 43 or 15, search and 38 or 14
    if search then W.Pic(host,"Search",14,11,20,20,C.mint) end
    local edit = W.At(CreateFrame("EditBox", nil, host), host,l,0,w-l-r,42)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(max)
    edit:SetFont(regular,14,"")
    edit:SetTextColor(unpack(C.white))
    edit:SetJustifyH("LEFT")
    edit:SetHitRectInsets(-l,0,0,0)
    local hint = W.Text(host,placeholder,l,0,w-l-r,42,14,C.muted)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEditFocusGained", function() bg:SetTexture(W.art.."Focus") end)
    edit:SetScript("OnEditFocusLost", function() bg:SetTexture(W.art.."Field") end)
    edit:SetScript("OnHide", function(self) self:ClearFocus() end)
    if search then
        edit.clear = W.Button(host,w-35,6,29,29,"","X",function() edit:SetText("") edit:SetFocus() end,"Clear")
        edit.clear:Hide()
    end
    edit:SetScript("OnTextChanged", function(self)
        local empty = self:GetText() == ""
        hint:SetShown(empty)
        if self.clear then self.clear:SetShown(not empty) end
    end)
    return edit
end

function W.SceneKey(d)
    local s = d.dest:lower()
    if s:find("dire maul") then return "Grove" end
    if s:find("blackwing") or s:find("blackrock") or s:find("molten") or s:find("burning") or s:find("searing") then return "Fire" end
    if s:find("tanaris") or s:find("ahn'q") or s:find("gadgetzan") or s:find("farrak") then return "Dune" end
    if s:find("winter") or s:find("ironforge") or s:find("dun morogh") or s:find("everlook") then return "Frost" end
    if s:find("bay") or s:find("harbor") or s:find("theramore") or s:find("shore") then return "Sea" end
    if d.category == "City" then return "Town" end
    if d.category == "Dungeon" or d.category == "Raid" then return "Ruins" end
    return "Grove"
end

function W.Scene(d)
    local theme=Z.ThemeFor(d.dest)
    return theme and theme[1] or W.SceneKey(d)
end

function W.Chat(d, line)
    if not d or InCombatLockdown() then return W.Alert("Open chat after combat.") end
    local who = Z.ChatTarget(d)
    if not who then return W.Alert("Check the player's name before whispering.") end
    if d.key and Z.rows[d.key] then Z.NoteContact(d) end
    local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
    if not line and W.view == "trip" and not Z.ride and not Z.summary and Z.QuoteValid(d) then
        line = W.requestedDoor and not d.door and Z.WhisperLine("door",{
            dest=W.requestedDoor.label,door=true,name=d.name,price=d.price}) or Z.RequestLine(d, true)
    end
    if open and line and pcall(open, "/w " .. who .. " " .. line) then return end
    local fn = ChatFrame_SendTell or (ChatFrameUtil and ChatFrameUtil.SendTell)
    if fn and pcall(fn, who) then return end
    if open and pcall(open, "/w " .. who .. " ") then return end
    W.Alert("Whisper " .. who .. " using /w in chat.")
end
