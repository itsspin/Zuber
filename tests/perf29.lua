-- An unrelated crowd should never require personal rating lookups. A busy
-- channel should only schedule fast redraws for views that need live ads.
local M=dofile("tests/Client.lua")
M.class="MAGE"
ZuberDB={setupDone=true,reducedMotion=true}
local plates={}
C_NamePlate={GetNamePlateForUnit=function(unit) return plates[unit] end}
function UnitIsPlayer() return true end
function UnitCanAttack() return false end
local Z=M.load()
local W=Z.ui
M.login()
M.advance(15)
W.Show("find")
W.window:Hide()
local score,reads=Z.Score,0
Z.Score=function(...) reads=reads+1 return score(...) end
for i=1,40 do
    local unit="nameplate"..i
    M[unit]="Vale "..string.char(65+math.floor(i/26),97+i%26)
    local plate=CreateFrame("Frame",nil,UIParent)
    plate:SetPoint("CENTER",UIParent,"CENTER",0,0)
    plate:SetSize(110,26)
    plates[unit]=plate
    M.event("NAME_PLATE_UNIT_ADDED",unit)
end
for i=1,100 do W.UpdateBadges() end
assert(reads==0,"unrelated nameplates asked for ratings")
Z.Score=score
local function ad(name,price)
    local f={"Undercity",1458,511,610,price,"","open",3,4,"A",Z.VERSION}
    f[29],f[32],f[40]="F","F7001","Z1:487:43"
    M.event("CHAT_MSG_ADDON","ZUBER",Z.Encode("D",unpack(f,1,40)),"WHISPER",name)
end
local function above(addr)
    M.nameplate1=addr
    M.event("NAME_PLATE_UNIT_ADDED","nameplate1")
    for _,v in ipairs(M.frames) do
        if v.kind=="Frame" and v:IsVisible() and v.points[1] and v.points[1].relative==plates.nameplate1 then
            return v
        end
    end
end
local name="Hazel Shade-CAMWOW7001"
ad(name,9500)
local d=assert(Z.rows[Z.Key(name)])
assert(not above("Hazel Shade-CAMWOW7002"),"badge leaked across realms")
assert(above(name),"matching driver badge missing")
assert(Z.Request(d))
W.Show("trip")
M.advance(1)
local after,quick=C_Timer.After,0
C_Timer.After=function(delay,...)
    if delay==.12 then quick=quick+1 end
    return after(delay,...)
end
for i=1,100 do
    ad("Rain Oak",7500+i)
    if i%5==0 then M.advance(.16) end
end
assert(Z.ride and W.view=="trip" and quick==0,"unrelated ads redrew an active ride")
W.Show("find")
for i=1,10 do ad("Rain Oak",8500+i) end
assert(quick==1,"board should combine ads into one redraw")
M.advance(.16)
ad("Rain Oak",8750)
assert(quick==2 and Z.rows["rain oak"].price==8750,"board did not keep up with new ads")
C_Timer.After=after
print("Passed 4,000 idle nameplate checks with zero score reads, realm guard and 100 ads with no fast ride redraws.")
