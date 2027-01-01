-- Real guide controls, simulated clients. Only a final explicit click opens a
-- live page. Trying a role must leave offers, invitations and messages alone.
local M,Z,W,g
local function login(class)
    if M then
        M.event("PLAYER_LOGOUT")
        for _,f in ipairs(M.frames) do
            if f.name and _G[f.name]==f then _G[f.name]=nil end
        end
    end
    ZuberDB,ZuberCharacter=nil,nil
    M=dofile("tests/Client.lua")
    M.class=class
    Z=M.load()
    W=Z.ui
    M.login()
    M.advance(3)
    g=W.guide
    assert(g:IsVisible() and g.role=="ride" and g.tabs.ride.active and g.index==1)
    assert(not W.window and not Z.ride and not Z.drive.active and Z.ShoutoutMode()=="off")
    Z.StartClickers=function() error("setup posted a listing") end
    Z.StartDrive=function() error("setup went live") end
end

local function silent(sent)
    assert(#M.sent==sent and #M.invites==0 and #M.chat==0)
    assert(not Z.drive.active and not Z.ride and not Z.ClickerPay.Helping())
end

login("MAGE")
local sent=#M.sent
assert(not g.tabs.drive and not g.pages.drive)
g.large:Click()
assert(g.large.active and Z.db.largeText and g:GetScale()>1 and not W.window)
UIParent:SetSize(544,374)
M.event("DISPLAY_SIZE_CHANGED")
assert(g:GetWidth()*g:GetScale()<=528 and g:GetHeight()*g:GetScale()<=358)
UIParent:SetSize(1920,1080)
SlashCmdList.ZUBER("text")
assert(not g.large.active and not Z.db.largeText and g:GetScale()==1)
g.next:Click()
g.tabs.help:Click()
assert(g.role=="help" and g.index==1 and g.tabs.help.active and not g.tabs.ride.active)
assert(g.rows[1].realm:IsVisible() and g.rows[2].id=="plates")
g.next:Click()
assert(g.value:GetText()=="9s 50c" and g.body:GetText():find("tips"))
for i=1,2 do
    local row=g.rows[i]
    assert(row.fact:IsVisible() and not row.realm:IsVisible() and not row.pick:IsVisible())
end
assert(not g.rows[3]:IsVisible())
silent(sent)
M.combat=true
M.event("PLAYER_REGEN_DISABLED")
assert(not g:IsShown() and not Z.db.setupDone)
M.combat=false
M.advance(4)
assert(g:IsVisible() and g.role=="help" and g.index==2 and not W.window)
g.next:Click()
assert(g.next.label:GetText()=="Open Clickers")
sent=#M.sent
g.next:Click()
assert(Z.IsOpen() and W.view=="clickers" and W.clickers.volunteer.active)
silent(sent)

login("WARLOCK")
sent=#M.sent
local frames=#M.frames
for i=1,32 do
    for _,role in ipairs({"drive","help","ride"}) do
        g.tabs[role]:Click()
        assert(g.role==role and g.index==1 and g.tabs[role].active)
        g.next:Click()
        g.next:Click()
        assert(g.rows[3]:IsVisible()==(role=="ride"))
        assert(Z.ShoutoutMode()=="off")
        g.back:Click()
        g.next:Click()
    end
end
M.advance(.4)
assert(#M.frames==frames and not W.window and not g.content:GetScript("OnUpdate"))
assert(not g.progress:GetScript("OnUpdate") and g.progress.value==1)
assert(Z.char.autoInvite and Z.char.requireCrew~=false)
silent(sent)
g.tabs.drive:Click()
assert(g.rows[2].id=="invite")
g.rows[2].pick:Click()
assert(not Z.char.autoInvite)
g.next:Click()
assert(g.rows[1].id=="crew" and g.rows[2].fact:IsVisible())
g.rows[1].pick:Click()
assert(Z.char.requireCrew==false and g.rows[1].pick.label:GetText():find("On"))
g.back:Click()
assert(g.rows[2].pick.label:GetText()=="Manual invites")
g.next:Click()
g.rows[1].pick:Click()
assert(Z.char.requireCrew)
g.next:Click()
assert(g.next.label:GetText()=="Open Drive")
g.next:Click()
assert(W.view=="drive" and W.setup:IsVisible() and not g:IsVisible())
silent(sent)

-- Replaying from Settings always returns there. A previous trip to the
-- Recruit tab does not turn a prospective helper into a recruiter.
W.Show("settings")
W.options.guide:Click()
assert(g.role=="ride" and g.index==1 and not Z.char.autoInvite)
g.tabs.drive:Click()
g.next:Click()
g.next:Click()
assert(g.next.label:GetText()=="Done")
g.next:Click()
assert(W.view=="settings" and Z.IsOpen())
W.OpenDriverCrew()
assert(W.clickers.recruit.active)
W.OpenGuide()
g.tabs.help:Click()
g.next:Click()
g.next:Click()
g.next:Click()
assert(W.view=="clickers" and W.clickers.volunteer.active)
silent(sent)

-- A live recruitment post takes precedence over the sample role.
local recruiting=Z.Recruiting
Z.Recruiting=function() return true end
W.OpenGuide()
g.tabs.help:Click()
g.next:Click()
g.next:Click()
assert(g.next.label:GetText()=="Back to crew")
g.next:Click()
assert(W.view=="clickers" and W.clickers.recruit.active)
silent(sent)
Z.Recruiting=recruiting

W.OpenGuide()
g.tabs.drive:Click()
g.skip:Click()
assert(not g:IsVisible() and not Z.IsOpen())
Z.drive.active=true
W.OpenGuide()
g.tabs.drive:Click()
assert(not g.rows[1].realm.value:IsEnabled() and not g.rows[2].pick:IsEnabled())
g.rows[2].pick:Click()
g.next:Click()
assert(not g.rows[1].pick:IsEnabled())
g.rows[1].pick:Click()
assert(not Z.char.autoInvite and Z.char.requireCrew)
g.skip:Click()
print("Passed role-aware setup, private previews, clicker and driver routing, text size, replay and interruption.")
