-- Exercise the same widget, broker and host block callbacks as in the game.
local M,Z,W,slash
local count=0
local function check(ok,note) assert(ok,note) count=count+1 end
local function click(b,key)
    assert(b and b:IsVisible() and b:IsEnabled(),"expected an active control")
    b:Click(key)
end
local function invoke(b,name) b:GetScript(name)(b) end
local function start(db)
    if M then
        for _,f in ipairs(M.frames) do if f.name and _G[f.name]==f then _G[f.name]=nil end end
    end
    ZulUI,EllesmereUI,LibStub=nil,nil,nil
    ZuberDB,ZuberCharacter=db or {setupDone=true},nil
    M=dofile("tests/Client.lua")
end
local function load()
    Z=M.load()
    W=Z.ui
end
local function login()
    M.login()
    slash=SlashCmdList.ZUBER
end

local function installBar()
    local host={defs={},blocks={}}
    function host:RegisterBlock(key,def)
        assert(not self.frame and not self.defs[key],"native block registered late or twice")
        self.defs[key]=def
    end
    function host:UpdateBlock(b)
        if not b:IsShown() then return end
        b.lastText=b.def.update(b)
        b:SetAlpha(b.empty and 0 or 1)
        b:EnableMouse(not b.empty)
    end
    function host:Init()
        self.frame=CreateFrame("Frame","ZulUI_InfoBar",UIParent)
        for k,def in pairs(self.defs) do
            local b=CreateFrame("Button","ZulUI_Block_"..k,self.frame)
            b.def=def
            self.blocks[k]=b
            def.setup(b)
            b:SetScript("OnClick",def.click)
            self:UpdateBlock(b)
        end
        return self.blocks.zuber
    end
    ZulUI={InfoBar=host,TT={
        Begin=function(b,title)
            GameTooltip:SetOwner(b,"ANCHOR_NONE")
            GameTooltip:AddLine(title)
            return GameTooltip
        end,
        Show=function() GameTooltip:Show() end,
    }}
    return host
end
local function installBroker()
    local lib={calls=0}
    function lib:NewDataObject(key,obj)
        self.calls=self.calls+1
        assert(key=="Zuber" and not self.object)
        self.object=obj
        return obj
    end
    EllesmereUI={}
    LibStub=function(name,silent)
        if name=="LibDataBroker-1.1" and silent then return lib end
    end
    return lib
end

start()
local bar,lib=installBar(),installBroker()
load()
local b=bar:Init()
login()
if ...=="preview" then return M,Z,W end
check(not W.window and not ZuberLauncher:IsShown() and not ZuberFloatingButton,"one native slot, no duplicate launcher")
check(b and b.mouse and not b.empty and b.def.icon==W.art.."Mark" and b.def.side=="left","native order and icon")
check(b.lastText=="" and b.def.keepIconColor and not b.def.interval,"compact idle block without a timer")
local source=lib.object
check(source and source.type=="launcher" and source.icon==W.art.."Mark" and lib.calls==1,"launcher broker")
W.Launcher()
M.event("ADDON_LOADED","ZulUI")
M.event("ADDON_LOADED","EllesmereUIDataBars")
check(lib.calls==1 and bar.blocks.zuber==b,"repeat events are idempotent")
b.def.tooltip(b)
check(GameTooltip:IsOwned(b) and GameTooltip.lines[1]=="Zuber" and GameTooltip:IsShown(),"native tooltip")
click(b,"RightButton")
check(not GameTooltip:IsShown() and W.view=="settings" and not W.access,"settings shortcut and lazy page")
click(W.options.access)
local p=W.access
check(p:IsVisible() and p.modes.auto.tick:IsShown() and p.modes.auto.detail:GetText()=="ZulUI info bar","Auto in host")
click(p.label)
check(b.lastText=="Zuber" and Z.db.launchLabel,"host name toggle")
click(p.express)
check(Z.db.expressLaunch and p.express.active and not p.full.active,"compact opening choice")
click(b)
check(W.ExpressShown() and not Z.IsOpen() and W.express.home:IsVisible(),"native launch uses preference")
click(b)
check(not W.ExpressShown() and not Z.IsOpen(),"repeat launch closes Express")
source.OnClick(b,"LeftButton")
check(W.ExpressShown() and not Z.IsOpen(),"broker opens Express")
M.shift=true
source.OnClick(b,"LeftButton")
check(not W.ExpressShown() and Z.IsOpen() and W.view=="find","Shift overrides Express even while open")
M.shift=false
GameTooltip:SetOwner(UIParent,"ANCHOR_NONE")
source.OnTooltipShow(GameTooltip)
check(GameTooltip:IsOwned(UIParent) and GameTooltip.lines[2]:find("Express"),"broker tooltip keeps display owner")
source.OnClick(b,"RightButton")
check(W.view=="settings" and not W.ExpressShown(),"shared right-click action")
slash("access")
click(p.full)
M.shift=true
source.OnClick(b,"LeftButton")
M.shift=false
check(W.ExpressShown() and not Z.IsOpen() and not Z.db.expressLaunch,"Shift overrides full window")
click(b,"RightButton")
check(not W.ExpressShown() and Z.IsOpen() and W.view=="settings","right-click goes from Express to settings")
click(b)
check(not Z.IsOpen() and not W.ExpressShown(),"full preference toggles off")
click(b)
check(Z.IsOpen() and not W.ExpressShown() and W.view=="find","full preference toggles back on")
slash("access")
local n=#M.sent
slash("hide")
bar:UpdateBlock(b)
check(b.empty and b:GetAlpha()==0 and not b.mouse and p.modes.hidden.tick:IsShown() and Z.db.hideIcon,
    "native empty slot removes its hitbox across repaints")
local mini=ZuberLauncher
local setShown=mini.SetShown
local trayState
function mini:SetShown(value)
    setShown(self,value)
    trayState=value -- a minimap manager updates its cache after Show returns
end
mini:Show()
check(not mini:IsShown() and trayState,"a tray refresh cannot resurface a hidden button")
M.advance(0)
check(not trayState and not mini:IsShown(),"deferred hide reconciles the tray visibility cache")
check(source==lib.object and lib.calls==1,"hiding does not mutate a saved broker slot")
slash("hide")
slash("show")
check(not b.empty and b:GetAlpha()==1 and b.mouse and p.modes.auto.tick:IsShown() and not mini:IsShown(),"restore Auto after repeated hide")
mini:SetShown(true)
check(not mini:IsShown(),"tray refresh cannot duplicate a native button")
b:Hide()
M.advance(0)
check(mini:IsShown() and W.MinimapActive() and trayState,"restoring minimap before deferred reconciliation keeps it active")
mini.SetShown=nil
mini:Hide()
W.ResetLaunchers()
check(not mini:IsShown(),"resetting does not force-show the tray's hidden button")
mini:Show()
check(mini:IsShown(),"host may show the selected launcher")
slash("hide")
slash("show")
check(not b:IsShown() and mini:IsShown(),"restoring cannot unhide host's hidden block")
b:Show()
bar:UpdateBlock(b)
check(not mini:IsShown() and b.mouse,"host slot returns without duplicates")
click(p.modes.minimap)
check(b.empty and mini:IsShown() and mini.icon:GetTexture()==W.art.."Mark","explicit minimap placement")
mini:SetScript("OnDragStart",nil)
mini:ClearAllPoints()
mini:SetPoint("TOPLEFT",UIParent,"TOPLEFT",77,-98)
click(p.reset)
local _,relative,_,x,y=mini:GetPoint()
check(relative==UIParent and x==77 and y==-98,"do not move a managed minimap button")
slash("minimal")
local z=ZuberFloatingButton
check(z and z:IsVisible() and z.clamped and b.empty and not mini:IsShown(),"one small floating button")
mini:Show()
check(not mini:IsShown() and z:IsVisible(),"tray refresh cannot duplicate the floating Z")
invoke(z,"OnDragStart")
z:ClearAllPoints()
z:SetPoint("CENTER",UIParent,"BOTTOMLEFT",480,810)
invoke(z,"OnDragStop")
check(not z.moving and Z.db.floatX==.25 and Z.db.floatY==.75 and not z:GetScript("OnUpdate"),"fractional drag and idle")
UIParent:SetSize(1440,800)
M.event("DISPLAY_SIZE_CHANGED")
x,y=z:GetCenter()
check(x==360 and y==600,"proportional position survives resizing")
invoke(z,"OnDragStart")
slash("hide")
check(not z:IsShown() and not z.moving and not mini:IsShown() and b.empty,"hide during drag is safe")
slash("show")
check(z:IsShown() and not mini:IsShown() and p.modes.minimal.tick:IsShown(),"restore prior floating choice")
click(p.reset)
check(not Z.db.floatX and not Z.db.floatY,"reset floating position")
check(#M.sent==n and #M.chat==0,"placement changes cause no network activity")
click(p.back)
check(W.view=="settings" and not p:IsShown(),"back to settings")
click(W.options.mini)
check(mini:IsShown() and not z:IsShown() and b.empty,"settings minimap toggle replaces floating placement")
click(W.options.mini)
check(not mini:IsShown() and not z:IsShown() and b.empty,"settings can hide all owned buttons")
W.window:Hide()
slash("")
check(Z.IsOpen(),"slash access while hidden")

start({setupDone=true,hideIcon=true})
load()
bar=installBar()
M.event("ADDON_LOADED","ZulUI")
login()
b=bar:Init()
check(b.empty and not ZuberLauncher:IsShown() and not ZuberFloatingButton,"legacy hidden setting, reversed load order")
slash("show")
check(not b.empty and b.mouse,"restore from legacy hidden preference")
lib=installBroker()
M.event("ADDON_LOADED","EllesmereUIDataBars")
check(lib.calls==1,"late broker registration")
local prefs=ZuberDB
slash("minimal")
start(prefs)
load()
login()
check(ZuberFloatingButton:IsVisible() and not ZuberLauncher:IsShown(),"remember placement across login without hosts")
click(ZuberFloatingButton,"RightButton")
check(W.view=="settings","right-click the floating Z")
click(W.options.access)
click(W.access.modes.auto)
check(ZuberLauncher:IsShown() and not ZuberFloatingButton:IsShown() and not W.access.label:IsShown(),"automatic default without hosts")
local frames=#M.frames
for i=1,20 do click(W.access.modes.minimal) click(W.access.modes.auto) end
check(#M.frames==frames,"switching placement reuses existing buttons")

start()
bar=installBar()
bar:Init()
LibStub=function() error("optional library unavailable") end
load()
login()
check(not bar.defs.zuber and ZuberLauncher:IsVisible(),"already built host and broken library fall back safely")

start()
Minimap=nil
load()
login()
check(ZuberFloatingButton:IsVisible() and not ZuberLauncher,"missing minimap has an accessible fallback")
slash("access")
check(not W.access.modes.minimap:IsEnabled() and W.access.modes.auto.detail:GetText()=="Floating Z",
    "missing minimap cannot be chosen")
click(W.access.back)
check(not W.options.mini:IsEnabled() and W.options.mini.label:GetText()=="Unavailable","fallback status on settings")
print("Passed "..count.." launcher checks under Lua 5.1")
