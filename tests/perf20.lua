-- Browser work scales with changed offers, not the number of keystrokes.
-- Count expensive calls on a full local board rather than imposing a
-- machine-dependent frame-rate requirement.
local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)
local W=Z.ui
local checks=0
local function check(ok,why) assert(ok,why) checks=checks+1 end
local function ad(name,place,price,ttl)
    local fields={place,"1458","400","450",tostring(price),"","open","3","8","A"}
    fields[29]="F"
    local key=Z.Key(name)
    assert(Z.Advert("D",fields,name,key,ttl or 660))
    return Z.rows[key]
end
local function close(d)
    Z.Advert("X",{},d.addr,d.key)
end
for i=1,512 do
    ad("Cloud "..i,i%3==0 and "Stormwind" or "Undercity",6000+i)
end
Z.db.sort=1
W.Show("find")
W.Draw()
local baseline,match=Z.List,Z.Match
local lists,matches,textures,writes=0,0,0,0
function Z.List(...)
    lists=lists+1
    return baseline(...)
end
function Z.Match(...)
    matches=matches+1
    return match(...)
end
for _,b in ipairs(W.rows) do
    for _,t in ipairs({b.scene,b.star.icon}) do
        local set=t.SetTexture
        function t:SetTexture(...)
            textures=textures+1
            return set(self,...)
        end
    end
    for _,s in ipairs({b.state,b.age}) do
        local set=s.SetText
        function s:SetText(...)
            writes=writes+1
            return set(self,...)
        end
    end
end
local function verify(query,offset)
    local list=baseline(query,W.saved,W.ready,true,W.spot)
    for i,b in ipairs(W.rows) do
        assert(b.d==list[(offset or 0)+i],"cached order differed at "..query.." / "..i)
    end
end
local frames,sent=#M.frames,#M.sent
local start=os.clock()
local letters="Undercity"
for i=1,10 do
    for j=1,#letters do W.search:SetText(letters:sub(1,j),true) end
    W.search:SetText("",true)
end
local time=(os.clock()-start)*1000
for _,q in ipairs({"cloud","cloud 32","cloud 329","cloud","no match","  UC  ",""}) do
    W.search:SetText(q,true)
    verify(q)
end
W.next:Click()
verify("",5)
W.prev:Click()
verify("")
check(lists==0,"typing, backspace and paging reuse the sorted order")
check(#M.frames==frames and #M.sent==sent,"typing never sends or allocates widgets")
local row=W.rows[1]
W.search:SetText("uc",true)
local before=matches
textures,writes=0,0
for i=1,20 do W.Clock() end
check(matches==before and lists==0,"stable match and list stay idle")
check(textures==0 and writes==0,"no rewriting unchanged labels or artwork")
for i=1,5 do W.Draw() end
check(textures==0,"same scenes and favorite icons survive repaints")
local old=row.d
local star=row.star
star:GetScript("OnMouseDown")(star)
close(old)
W.search:SetText("undercity",true)
check(row.d~=old and lists==1,"an edit consumes pending changes before the next tick")
star:Click()
check(not next(Z.char.stars),"a changed row cannot redirect a favorite")
star:Click()
local chosen=row.d
W.filters.saved:Click()
check(row.d==chosen and not W.rows[2].d,"saved filter invalidates the board")
star:Click()
check(not row.d,"removing a favorite removes its cached row")
W.filters.saved:Click()
W.filters.sort:Click()
verify("undercity")
W.filters.popular:Click()
W.search:SetText("",true)
verify("")
W.search:SetText("cloud 2",true)
verify("cloud 2")
W.window:Hide()
close(row.d)
W.Show("find")
verify("cloud 2")

-- Move only this test's UI clock. The periodic expiry sweep and network
-- handlers must not be needed for a deadline reached between two messages.
local sole=ad("Copper Leaf","Everlook",10000)
W.search:SetText("Everlook",true)
check(W.match.d==sole and row.d==sole,"new exact offer")
sole.checkAt=M.now
Z.Changed()
W.Draw()
check(row.state:GetText()=="Checking","probe starts")
M.now=M.now+8
W.Clock()
check(not W.match.d and row.state:GetText()=="Recheck","unanswered probe expires")
sole=ad("Copper Leaf","Everlook",10000)
sole.directAt=M.now
W.Draw()
check(row.state:GetText()=="Replied","fresh reply")
M.now=M.now+90
W.Clock()
check(W.match.d==sole and row.state:GetText()=="Open","direct status expires")
Z.db.freshOnly=true
W.Draw()
M.now=M.now+30
W.Clock()
check(not row.d and not W.match.d,"age threshold removes an old offer")
sole=ad("Copper Leaf","Everlook",10000,5)
W.Draw()
M.now=M.now+5
W.Clock()
check(not row.d and not W.match.d,"TTL expires before the sweep")
print(("Passed %d browser checks. 512 offers, 100 edits in %.2f ms, zero list rebuilds between updates.")
    :format(checks,time))
