-- A construction error must surface once without leaving a half-built
-- board that future slash commands, timers or network events can display.
local M=dofile("tests/Client.lua")
ZuberDB={setupDone=true}
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
local slash=SlashCmdList.ZUBER
W.BuildTrips=function() error("simulated trip construction failure") end
local ok,err=pcall(slash,"")
assert(not ok and err:find("simulated trip construction failure",1,true))
assert(W.window and not Z.IsOpen())
local frames=#M.frames
local notice
Z.Notify=function(s) notice=s end
Z.Toggle()
assert(notice and notice:find("/reload",1,true))
for _,cmd in ipairs({"","clickers","compare","alert uc","party","rally","passport","scan uc","match uc","uc"}) do
    notice=nil
    slash(cmd)
    assert(notice and notice:find("/reload",1,true) and not Z.net.scan)
end
slash("status")
assert(not notice:find("/reload",1,true))
Z.Changed()
M.advance(5)
assert(not Z.IsOpen() and not W.rows[1]:IsVisible() and not W.clickers and #M.frames==frames)
print("Passed failed window construction, repeat open, Clickers and timed refresh.")
