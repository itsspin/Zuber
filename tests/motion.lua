local M = dofile("tests/Client.lua")
local Z = {db={}}
assert(loadfile("Zuber/Widgets.lua"))("Zuber",Z)
local W, checks = Z.ui, 0
local function check(value, why)
    assert(value,why)
    checks = checks+1
end
local function idle(f) return not f:GetScript("OnUpdate") end
local function enter(f) f:GetScript("OnEnter")(f) end
local function leave(f) f:GetScript("OnLeave")(f) end
local pane = W.Group(UIParent,0,0,200,200)
local b = W.Button(pane,8,8,36,36,"","Star",function() end,"Clear")
local regular = W.Button(pane,8,52,114,36,"Request",nil,function() end,"Primary")
local frames = #M.frames
check(idle(pane) and idle(b) and idle(regular) and not b.bg:IsShown(),"no update loop at rest")
enter(b)
M.advance(.04)
local alpha = select(4,b.bg:GetVertexColor())
check(b.bg:IsShown() and alpha>0 and alpha<1,"soft hover")
leave(b)
M.advance(.02)
local lower = select(4,b.bg:GetVertexColor())
check(lower>0 and lower<alpha,"reverse from current position")
enter(b)
M.advance(.12)
check(idle(b) and select(4,b.bg:GetVertexColor())==1,"complete hover")
leave(b)
M.advance(.12)
check(idle(b) and not b.bg:IsShown(),"clear button at rest")
enter(b)
leave(b)
check(idle(b) and not b.bg:IsShown(),"cross within a single frame")
enter(b)
b:Hide()
check(idle(b) and not b.bg:IsShown(),"hidden buttons cancel")
b:Show()
W.Paint(b,true)
enter(b)
W.Paint(b,false)
M.advance(.12)
check(idle(b) and b.bg:IsShown() and b.bg:GetTexture()==W.art.."Icon","selection updated during hover")
leave(b)
M.advance(.12)

local writes, original = 0, regular.bg.SetTexture
function regular.bg:SetTexture(...)
    writes = writes+1
    original(self,...)
end
local idleColor = regular.bg:GetVertexColor()
enter(regular)
M.advance(.04)
W.Paint(regular)
check(regular.bg:GetVertexColor()>idleColor and writes==0,"ordinary hover avoids texture changes")
W.Enable(regular,false)
enter(regular)
check(idle(regular) and regular:GetAlpha()<1 and regular.bg:GetVertexColor()==idleColor,"disabled button stays dim")
W.Enable(regular,true)
check(regular:GetAlpha()==1,"re-enabled")
for i=1,1000 do
    enter(regular)
    W.Paint(regular)
    leave(regular)
end
check(writes==0 and idle(regular) and #M.frames==frames,"no texture churn or frame allocations")
regular.style = "Button"
W.Enable(regular,true)
check(writes==1 and regular.bg:GetTexture()==W.art.."Button","changing style still paints")

W.FadeIn(pane)
local start = pane:GetAlpha()
M.advance(.04)
local mid = pane:GetAlpha()
check(start>0 and mid>start and mid<1,"short page fade")
W.FadeIn(pane)
check(pane:GetAlpha()==mid,"no restart mid-transition")
M.advance(.08)
check(idle(pane) and pane:GetAlpha()==1,"page fully visible")
W.FadeIn(pane)
pane:Hide()
check(idle(pane) and pane:GetAlpha()==1,"page transitions cancel on hide")
pane:Show()
local function other() end
pane:SetScript("OnUpdate",other)
W.FadeIn(pane)
check(pane:GetScript("OnUpdate")==other,"unrelated update preserved")
pane:SetScript("OnUpdate",nil)

for _,field in ipairs({"reducedMotion","auraOff"}) do
    W.FadeIn(pane)
    enter(b)
    Z.db[field] = true
    M.advance(.01)
    check(idle(pane) and idle(b) and pane:GetAlpha()==1,"settings stop active transitions")
    leave(b)
    W.FadeIn(pane)
    enter(b)
    check(idle(b) and idle(pane) and b.bg:IsShown(),"motion setting respected")
    leave(b)
    check(idle(b) and not b.bg:IsShown(),"instant hover exit")
    Z.db[field] = false
end
check(#M.frames==frames,"all transitions reuse existing widgets")

assert(loadfile("Zuber/Aura.lua"))("Zuber",Z)
Z.db.auraOff = true
check(not Z.PlayAura() and #M.frames==frames,"disabled effect builds nothing")
Z.db.auraOff, Z.db.reducedMotion = false,true
check(Z.PlayAura() and #M.frames==frames+3,"quiet pulse needs only a frame and two textures")
M.advance(.6)
check(Z.aura:GetAlpha()>0 and Z.aura.gate:GetWidth()==UIParent:GetWidth(),"quiet pulse stays still")
M.advance(2)
check(idle(Z.aura) and not Z.aura:IsVisible(),"quiet pulse fully idle")
Z.db.reducedMotion = false
check(Z.PlayAura() and #M.frames==frames+27,"full pulse creates its sparks once")
local spark = Z.aura.regions[3]
local width = spark:GetWidth()
M.advance(.5)
check(spark:IsVisible() and Z.aura.gate:GetWidth()>UIParent:GetWidth(),"expanding portal")
Z.StopAura()
Z.db.reducedMotion = true
Z.PlayAura()
check(not spark:IsVisible() and Z.aura.gate:GetWidth()==UIParent:GetWidth(),"quiet replay resets expansion")
Z.StopAura()
Z.db.reducedMotion = false
UIParent:SetSize(960,540)
Z.PlayAura()
check(spark:IsVisible() and spark:GetWidth()==width*.5 and #M.frames==frames+27,"reuse and scale sparks")
M.advance(3)
check(idle(Z.aura) and not Z.aura:IsVisible(),"animation complete")
print(("Passed %d motion checks under %s"):format(checks,_VERSION))
