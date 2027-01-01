-- Standalone Lua 5.1 test client. This file is never loaded by the game.
-- Run dofile("tests/Client.lua"), then Mock.load("Zuber") and Mock.login().
local M = {
    now = 0, frames = {}, sent = {}, chat = {}, channels = {}, prefixes = {}, messages = {},
    player = "Nova Star", class = "WARLOCK", faction = "Alliance",
    zone = "Stormwind City", map = 1453, realm = "CAMWOW US1 Realm 1 PvE",
    x = .52, y = .64, combat = false, group = {}, invites = {}, money = 2000000,
    serverStart = 1798632000, cursorX = 960, cursorY = 540,
}
Mock = M
local unpack = unpack or table.unpack
local Widget = {}
Widget.__index = Widget
-- WoW stores a native object handle at widget[0]. Ordinary Lua tables in
-- this client would otherwise let an addon replace it without an error.
function Widget:__newindex(key,value)
    assert(key~=0,"attempt to overwrite WoW's reserved widget[0]")
    rawset(self,key,value)
end

local function invoke(w, event, ...)
    local fn = w.scripts[event]
    if fn then return fn(w, ...) end
end

local function new(kind, name, parent, template, layer, sublevel)
    local region = kind == "Texture" or kind == "FontString" or kind == "MaskTexture"
    local w = setmetatable({
        kind = kind, name = name, parent = parent, template = template,
        width = 0, height = 0, points = {}, shown = true, enabled = true,
        layer = layer or (kind == "FontString" and "OVERLAY" or "ARTWORK"),
        sublevel = sublevel or 0, level = parent and parent.level + (region and 0 or 1) or 0,
        strata = parent and parent.strata or "MEDIUM", alpha = 1, scale = 1,
        color = {1,1,1,1}, coords = {0,1,0,1}, text = "", textColor = {1,1,1,1},
        fontPath = STANDARD_TEXT_FONT, fontSize = 12, fontFlags = "",
        justifyH = "CENTER", justifyV = "MIDDLE", scripts = {}, events = {},
        attributes = {}, children = {}, regions = {}, region = region,
    }, Widget)
    if name then
        assert(not _G[name], "duplicate widget: " .. name)
        _G[name] = w
    end
    M.frames[#M.frames+1] = w
    if parent then
        local group = region and parent.regions or parent.children
        group[#group+1] = w
    end
    return w
end

function CreateFrame(kind, name, parent, template)
    return new(kind, name, parent or UIParent, template)
end
function Widget:CreateTexture(name, layer, template, sublevel)
    return new("Texture", name, self, template, layer, sublevel)
end
function Widget:CreateFontString(name, layer, template)
    return new("FontString", name, self, template, layer)
end
function Widget:GetChildren() return unpack(self.children) end
function Widget:GetRegions() return unpack(self.regions) end
function Widget:GetObjectType() return self.kind end
function Widget:GetName() return self.name end
function Widget:GetParent() return self.parent end
function Widget:SetScript(event, fn) self.scripts[event] = fn end
function Widget:GetScript(event) return self.scripts[event] end
function Widget:HookScript(event, fn)
    local prev = self.scripts[event]
    self.scripts[event] = function(...)
        if prev then prev(...) end
        return fn(...)
    end
end
function Widget:RegisterEvent(event) self.events[event] = true return true end
function Widget:UnregisterEvent(event) self.events[event] = nil end
function Widget:UnregisterAllEvents() self.events = {} end
function Widget:IsEventRegistered(event) return self.events[event] == true end
function Widget:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Widget:IsShown() return self.shown end
function Widget:SetShown(v)
    if self.shown == not not v then return end
    self.shown = not not v
    if not self.parent or self.parent:IsVisible() then invoke(self, v and "OnShow" or "OnHide") end
end
function Widget:Show() self:SetShown(true) end
function Widget:Hide() self:SetShown(false) end
function Widget:IsEnabled() return self.enabled end
function Widget:SetEnabled(v) self.enabled = not not v end
function Widget:Enable() self:SetEnabled(true) end
function Widget:Disable() self:SetEnabled(false) end
function Widget:Click(button, down)
    if not self.enabled then return end
    button = button or "LeftButton"
    if self.kind == "CheckButton" then self.checked = not self.checked end
    invoke(self, "PreClick", button, down)
    invoke(self, "OnClick", button, down)
    invoke(self, "PostClick", button, down)
end
function Widget:SetAttribute(k,v) self.attributes[k] = v end
function Widget:GetAttribute(k) return self.attributes[k] end

-- A point is readable by both field name and the indices returned by GetPoint.
local function anchor(point, relative, rp, x, y)
    return {point,relative,rp,x,y, point=point,relative=relative,relativePoint=rp,x=x,y=y}
end
function Widget:ClearAllPoints() self.points = {} end
function Widget:GetNumPoints() return #self.points end
function Widget:GetPoint(i) return unpack(self.points[i or 1] or {}) end
function Widget:SetPoint(point, relative, rp, x, y)
    if type(relative) == "number" then
        relative, rp, x, y = self.parent, point, relative, rp
    elseif type(rp) == "number" then
        rp, x, y = point, rp, x
    end
    if type(relative) == "string" then relative = assert(_G[relative], "unknown relative frame") end
    local a = anchor(point, relative or self.parent or UIParent, rp or point, x or 0, y or 0)
    for i, old in ipairs(self.points) do
        if old[1] == point then self.points[i] = a return end
    end
    self.points[#self.points+1] = a
end
function Widget:SetAllPoints(relative)
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", relative, "TOPLEFT")
    self:SetPoint("BOTTOMRIGHT", relative, "BOTTOMRIGHT")
end
function Widget:SetSize(width, height)
    local changed = self.width ~= width or self.height ~= height
    self.width, self.height = width, height
    if changed then invoke(self, "OnSizeChanged", width, height) end
end
function Widget:SetWidth(width) self:SetSize(width, self.height) end
function Widget:SetHeight(height) self:SetSize(self.width, height) end
local function offset(point, min, max)
    if point:find(min, 1, true) then return 0 end
    if point:find(max, 1, true) then return 1 end
    return .5
end
local function axis(w, horizontal, depth)
    assert(depth < 64, "circular frame anchors")
    local size = horizontal and w.width or w.height
    local min, max = horizontal and "LEFT" or "BOTTOM", horizontal and "RIGHT" or "TOP"
    local pos, frac
    for _, a in ipairs(w.points) do
        local base, len = axis(a[2], horizontal, depth+1)
        local p = base + offset(a[3], min, max) * len + a[horizontal and 4 or 5]
        local f = offset(a[1], min, max)
        if not pos then pos, frac = p, f
        elseif f ~= frac then size = (p-pos)/(f-frac) break end
    end
    return pos and pos - frac * size or 0, size
end
function Widget:GetRect()
    local x,w = axis(self, true, 0)
    local y,h = axis(self, false, 0)
    return x,y,w,h
end
function Widget:GetLeft() return (axis(self, true, 0)) end
function Widget:GetBottom() return (axis(self, false, 0)) end
function Widget:GetWidth() return select(2, axis(self, true, 0)) end
function Widget:GetHeight() return select(2, axis(self, false, 0)) end
function Widget:GetSize() return self:GetWidth(), self:GetHeight() end
function Widget:GetRight() return self:GetLeft() + self:GetWidth() end
function Widget:GetTop() return self:GetBottom() + self:GetHeight() end
function Widget:GetCenter()
    local x,y,w,h = self:GetRect()
    return x + w/2, y + h/2
end
function Widget:GetEffectiveScale() return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1) end
function Widget:StartMoving() self.moving = true end
function Widget:StopMovingOrSizing() self.moving = false end
function Widget:IsMouseOver() return self.mouseOver or false end
function Widget:Raise() self.raised = true end

-- Only explicitly supported setters exist. Unknown methods fail normally.
local function property(method, key)
    Widget["Set"..method] = function(self, value) self[key] = value end
    Widget["Get"..method] = function(self) return self[key] end
end
for method, key in pairs({
    FrameLevel="level", FrameStrata="strata", Alpha="alpha", Scale="scale", Movable="movable",
    ClampedToScreen="clamped", UserPlaced="placed", Toplevel="toplevel", Checked="checked",
    Texture="path", BlendMode="blendMode", Rotation="rotation", Desaturated="desaturated",
    JustifyH="justifyH", JustifyV="justifyV", WordWrap="wrap", NonSpaceWrap="nonSpaceWrap",
    MaxLines="maxLines", Spacing="spacing", FontObject="fontObject", AutoFocus="autoFocus",
    MaxLetters="maxLetters", Numeric="numeric", MultiLine="multiLine", CursorPosition="cursor",
    NormalTexture="normal", HighlightTexture="highlight", PushedTexture="pushed",
    DisabledTexture="disabled", SnapToPixelGrid="pixelGrid", TexelSnappingBias="texelBias",
    ClipsChildren="clips", PropagateKeyboardInput="propagate", MouseClickEnabled="mouseClick",
    MouseMotionEnabled="mouseMotion", ScrollChild="scrollChild", VerticalScroll="verticalScroll",
}) do property(method,key) end
function Widget:EnableMouse(v) self.mouse = v end
function Widget:EnableMouseWheel(v) self.mouseWheel = v end
function Widget:RegisterForDrag(...) self.dragButtons = {...} end
function Widget:RegisterForClicks(...) self.clickButtons = {...} end
function Widget:SetHitRectInsets(...) self.hitInsets = {...} end
function Widget:SetClampRectInsets(...) self.clampInsets = {...} end
function Widget:SetDrawLayer(layer, sublevel) self.layer,self.sublevel = layer, sublevel or 0 end
function Widget:GetDrawLayer() return self.layer,self.sublevel end
function Widget:SetTexCoord(...) self.coords = {...} end
function Widget:GetTexCoord() return unpack(self.coords) end
function Widget:SetVertexColor(r,g,b,a) self.color = {r,g,b,a or 1} end
function Widget:GetVertexColor() return unpack(self.color) end
function Widget:SetColorTexture(r,g,b,a)
    self.path = nil
    self:SetVertexColor(r,g,b,a)
end
function Widget:SetFont(path, size, flags)
    self.fontPath,self.fontSize,self.fontFlags = path,size,flags or ""
    return true
end
function Widget:GetFont() return self.fontPath,self.fontSize,self.fontFlags end
function Widget:SetTextColor(r,g,b,a) self.textColor = {r,g,b,a or 1} end
function Widget:GetTextColor() return unpack(self.textColor) end
function Widget:SetTextInsets(...) self.textInsets = {...} end
function Widget:SetShadowOffset(...) self.shadowOffset = {...} end
function Widget:SetShadowColor(...) self.shadowColor = {...} end
function Widget:SetText(text, userInput)
    self.text = tostring(text or "")
    if self.kind == "EditBox" then invoke(self, "OnTextChanged", userInput or false) end
end
function Widget:SetFormattedText(fmt, ...) self:SetText(string.format(fmt, ...)) end
function Widget:GetText() return self.text end
function Widget:Insert(value)
    assert(self.kind=="EditBox")
    local cursor=self.cursor or #self.text
    local result=self.text:sub(1,cursor)..value..self.text:sub(cursor+1)
    self.cursor=cursor+#value
    self:SetText(result,true)
end
function Widget:SetNumber(n) self:SetText(n) end
function Widget:GetNumber() return tonumber(self.text) or 0 end
function Widget:GetStringWidth()
    local text = self.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return #text * self.fontSize * .54
end
function Widget:GetStringHeight() return self.fontSize end
function Widget:HighlightText(...) self.selection = {...} end
function Widget:HasFocus() return M.focus == self end
function Widget:SetFocus()
    if M.focus == self then return end
    if M.focus then M.focus:ClearFocus() end
    M.focus = self
    invoke(self,"OnEditFocusGained")
end
function Widget:ClearFocus()
    if M.focus ~= self then return end
    M.focus = nil
    invoke(self,"OnEditFocusLost")
end

STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
UIParent = CreateFrame("Frame", "UIParent")
UIParent:SetSize(1920,1080)
Minimap = CreateFrame("Frame", "Minimap", UIParent)
Minimap:SetSize(150,150)
Minimap:SetPoint("TOPRIGHT",-32,-32)
GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
GameTooltip:Hide()
function GameTooltip:SetOwner(owner, pos) self.owner,self.position,self.lines = owner,pos,{} end
function GameTooltip:IsOwned(owner) return self.owner == owner end
function GameTooltip:ClearLines() self.lines = {} end
function GameTooltip:AddLine(text) self.lines[#self.lines+1] = text end
DEFAULT_CHAT_FRAME = { AddMessage = function(_,text) M.messages[#M.messages+1] = text end }
SlashCmdList, UISpecialFrames = {}, {}
function M.event(event, ...)
    for i = 1, #M.frames do
        local w = M.frames[i]
        if w.events[event] then invoke(w, "OnEvent", event, ...) end
    end
end

-- Timers fire in deadline order. Repeating timers can cancel themselves.
local timers = {}
local function schedule(delay, fn, count)
    local t = {at=M.now+delay, delay=delay, fn=fn, left=count}
    function t:Cancel() self.cancelled = true end
    function t:IsCancelled() return self.cancelled == true end
    timers[#timers+1] = t
    return t
end
C_Timer = {}
function C_Timer.After(delay, fn) schedule(delay, function() fn() end, 1) end
function C_Timer.NewTimer(delay, fn) return schedule(delay, fn, 1) end
function C_Timer.NewTicker(delay, fn, count) return schedule(math.max(.001,delay),fn,count or math.huge) end
function M.advance(seconds)
    assert(seconds >= 0)
    local finish, iterations = M.now + seconds, 0
    while true do
        local nextIndex, t
        for i, entry in ipairs(timers) do
            if entry.at <= finish and (not t or entry.at < t.at) then nextIndex,t = i,entry end
        end
        local before = M.now
        M.now = t and t.at or finish
        if M.now > before then
            for i = 1,#M.frames do
                local w = M.frames[i]
                if w.scripts.OnUpdate and w:IsVisible() then invoke(w, "OnUpdate", M.now-before) end
            end
        end
        if not t then break end
        table.remove(timers, nextIndex)
        if not t.cancelled then
            t.fn(t)
            t.left = t.left - 1
            if t.left > 0 and not t.cancelled then
                t.at = M.now + t.delay
                timers[#timers+1] = t
            end
        end
        iterations = iterations + 1
        assert(iterations < 100000, "timer loop")
    end
end
function GetTime() return M.now end
function GetServerTime() return M.serverStart + math.floor(M.now) end
time, date = GetServerTime, os.date
function GetCursorPosition() return M.cursorX,M.cursorY end
function GetLocale() return "enUS" end
function GetBuildInfo() return "1.16.1", "0", "", 16001 end
function GetRealmName() return M.realm end
function GetNormalizedRealmName() return (M.realm:gsub(" ","")) end
function GetZoneText() return M.zone end
function GetRealZoneText() return M.zone end
function GetSubZoneText() return M.subzone or "" end
function GetMoney() return M.money end
function InCombatLockdown() return M.combat end
function IsInInstance() return M.instance ~= nil, M.instance or "none" end
function IsInGroup() return #M.group > 0 end
function IsInRaid() return M.raid or false end
function GetNumGroupMembers() return IsInGroup() and #M.group+1 or 0 end
function GetNumSubgroupMembers() return #M.group end
function UnitIsGroupLeader(unit) return unit == "player" and M.leader ~= false end
function UnitIsGroupAssistant() return false end
function UnitName(unit)
    if unit == "player" then return M.player end
    if unit == "raid1" and M.raid then return M.player end
    local index = tonumber(unit:match("^party(%d+)$"))
    if unit:match("^raid%d+$") then index = tonumber(unit:sub(5))-1 end
    local name = M.group[index] or M[unit]
    if name then return name:match("^(%S+)%s*(.*)$") end
end
function UnitExists(unit) return UnitName(unit) ~= nil end
function UnitGUID(unit) if UnitExists(unit) then return "Player-7001-00000ABC" end end
function UnitFactionGroup() return M.faction,M.faction end
function UnitClass() return M.class,M.class,9 end
function UnitLevel() return 60 end
function UnitAffectingCombat() return M.combat end
function UnitIsDeadOrGhost() return M.dead or false end
function UnitOnTaxi() return M.taxi or false end
function IsShiftKeyDown() return M.shift or false end
function IsControlKeyDown() return M.control or false end
function IsAltKeyDown() return M.alt or false end
function issecretvalue(value) return M.secret ~= nil and value == M.secret end
C_PartyInfo = {}
function C_PartyInfo.InviteUnit(name) M.invites[#M.invites+1] = name end
InviteUnit = C_PartyInfo.InviteUnit
C_Map = {}
function C_Map.GetBestMapForUnit() return M.map end
function C_Map.GetMapInfo(id) if id == M.map then return {name=M.zone,mapID=id} end end
function C_Map.GetPlayerMapPosition(id)
    if id ~= M.map then return nil end
    return {x=M.x, y=M.y, GetXY=function(p) return p.x,p.y end}
end

function GetChannelName(request)
    for name,id in pairs(M.channels) do
        if request == id or name:lower() == tostring(request):lower() then return id,name end
    end
    return 0,nil
end
function GetChannelList()
    local list = {}
    for name,id in pairs(M.channels) do
        list[#list+1],list[#list+2],list[#list+3] = id,name,false
    end
    return unpack(list)
end
function JoinTemporaryChannel(name)
    if GetChannelName(name) > 0 then return end
    if M.refuseJoin then return false end
    local id = 3
    while GetChannelName(id) > 0 do id = id+1 end
    M.channels[name] = id
    C_Timer.After(.01,function()
        if M.channels[name] == id then
            M.event("CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", "", "", id..". "..name, "", "", "", id, name)
        end
    end)
    return true
end
JoinChannelByName = JoinTemporaryChannel
function LeaveChannelByName(name) M.channels[name] = nil end
C_ChatInfo = {}
function C_ChatInfo.RegisterAddonMessagePrefix(prefix) M.prefixes[prefix] = true return true end
function C_ChatInfo.IsAddonMessagePrefixRegistered(prefix) return M.prefixes[prefix] == true end
function C_ChatInfo.SendAddonMessage(prefix,text,dist,target)
    assert(#prefix <= 16 and #text <= 255, "overlong packet")
    M.sent[#M.sent+1] = {prefix,text,dist,target, prefix=prefix,text=text,distribution=dist,target=target,at=M.now}
    if M.sendResult ~= nil then return M.sendResult end
    return 0
end
function C_ChatInfo.SendChatMessage(text,dist,language,target)
    assert(#text <= 255, "overlong chat message")
    M.chat[#M.chat+1] = {text=text,distribution=dist,language=language,target=target,at=M.now}
    return M.chatResult
end
function M.load(folder)
    folder = folder or "Zuber"
    local addon = {}
    for line in io.lines(folder.."/Zuber.toc") do
        local file = line:match("^%s*([^#]+%.lua)%s*$")
        if file then assert(loadfile(folder.."/"..file:gsub("\\","/")))("Zuber",addon) end
    end
    M.addon = addon
    return addon
end
function M.login()
    M.event("ADDON_LOADED","Zuber")
    M.event("PLAYER_LOGIN")
    M.event("PLAYER_ENTERING_WORLD",true,false)
end
return M
