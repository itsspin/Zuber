local M=dofile("tests/Client.lua")
local Z=M.load("Zuber")
M.login()
local city,other="Undercity","Blackrock Mountain"
local body="CALL~1~A~F~"..city
assert(not Z.CallReady(city),"wait for faction channels")
M.advance(15)
assert(Z.CallReady(city) and #M.sent==0)
for _,place in ipairs(Z.Places) do assert(Z.CallReady(place),place) end
for _,place in ipairs({"","uc","Undercit","undercity","Undercity ","Private search","Stormwind~Secret"}) do
    assert(not Z.CallDrivers(place))
end
M.group={"Player One"}
assert(not Z.CallDrivers(city))
M.group={}
Z.drive.active=true
assert(not Z.CallDrivers(city))
Z.drive.active=false
Z.ride={}
assert(not Z.CallDrivers(city))
Z.ride=nil
Z.autoWorld=""
assert(not Z.CallDrivers(city) and #M.sent==0)
Z.autoWorld="F"
M.sendResult=1
assert(not Z.CallDrivers(city) and Z.CallReady(city),"no cooldown for failed send")
M.sendResult=nil
assert(Z.CallDrivers(city))
local call=M.sent[#M.sent]
assert(call.prefix=="ZUBER" and call.text==body and call.distribution=="CHANNEL")
local _,channel=GetChannelName(call.target)
assert(channel and channel~="WuberNet" and #M.sent==2)
assert(not Z.CallDrivers(other) and #M.sent==2 and not next(Z.Calls()) and not Z.ride)

local function receive(name,packet,route,dist,prefix)
    local ch=route or channel
    M.event("CHAT_MSG_ADDON",prefix or "ZUBER",packet,dist or "CHANNEL",name,nil,nil,M.channels[ch],ch)
end
for _,packet in ipairs({"","CALL~1","CALL~1~A~F~uc","CALL~1~H~F~Undercity","CALL~1~A~B~Undercity",
    "CALL~2~A~F~Undercity",body.." ",body.."~200",body.."\n",body..string.rep(".",1000)}) do
    receive("Sky Blue",packet)
end
receive("Sky Blue",body,"Guild")
receive("Sky Blue",body,"WuberNet")
receive("Sky Blue",body,nil,"WHISPER")
receive("Sky Blue",body,nil,nil,"WUBER")
receive(M.player,body)
Z.char.blocks["ash sky"]={}
receive("Ash Sky",body)
assert(not next(Z.Calls()),"reject wrong sources, wrong realms, free text and self")
Z.dirty=false
receive("Sky Blue",body)
local first=Z.Calls()
assert(first[city]==1 and Z.Calls()==first and not Z.dirty)
M.advance(5)
receive("Sky Blue",body)
receive("Sky-Blue","CALL~1~A~F~"..other)
assert(Z.Calls()==first and not first[other],"one call per normalized sender")
receive("Red Leaf",body)
assert(Z.Calls()[city]==2 and Z.Calls()~=first and first[city]==1)
M.advance(294)
assert(not Z.CallReady(city) and Z.Calls()[city]==2)
M.advance(1)
assert(Z.CallReady(city) and Z.Calls()[city]==1,"duplicates never extend lifetime")
M.advance(5)
assert(not next(Z.Calls()) and #M.chat==0 and #M.sent==2,"expiry without any replies or retries")
receive("Red Leaf",body)
assert(Z.Calls()[city]==1)
Z.char.world=8
assert(not next(Z.Calls()),"realm changes clear interest")
Z.char.world=1
assert(not next(Z.Calls()))

-- Hit the cap, recycle the entire ring, and wrap the tail while partially full.
for i=1,500 do receive("Viewer"..i,body) end
M.advance(1)
for i=501,540 do receive("Viewer"..i,body) end
assert(Z.Calls()[city]==512)
M.advance(299)
assert(Z.Calls()[city]==12)
for i=1,501 do receive("Viewer"..i,body) end
assert(Z.Calls()[city]==512)
M.advance(1)
assert(Z.Calls()[city]==500)
M.advance(299)
assert(not next(Z.Calls()) and #M.sent==2 and #M.chat==0)
receive("Summer Sky",body)
assert(Z.Calls()[city]==1)
Z.RecordFare({state="arrived",name="Summer Sky",key="summer sky",price=10000,dest=city})
assert(Z.ResolveFare(Z.char.fares[1],"block"))
assert(not next(Z.Calls()),"a blocked rider disappears from interest immediately")
receive("Summer Sky",body)
assert(not next(Z.Calls()))
print("Passed opt-in driver calls, realm and faction scope, cooldown, duplicate suppression and bounded expiry.")
