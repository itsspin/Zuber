local _,Z=...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack

-- Use the local guide's real parent zone, never a partial text match.
-- A continent alone says nothing about the distance between two stops.
local guide={}
for _,name in ipairs(Z.Places) do
    local _,region,kind,search=Z.PlaceInfo(name)
    guide[name]={name=name,region=region,kind=kind,search=search}
end
Z.stopGuide=guide
local function area(stop)
    if stop.kind=="Zone" then return stop.name end
    local parent=guide[stop.region]
    if parent and parent.kind=="City" then return parent.region end
    return stop.region
end
local function related(stop)
    if stop.links then return stop.links end
    local region=area(stop)
    local links={}
    for name,other in pairs(guide) do
        if name~=stop.name and region~="" and region~="Kalimdor" and region~="Eastern Kingdoms"
            and region~="Forever" and area(other)==region then links[name]=true end
    end
    stop.links=links
    return links
end

-- Measure two recent reports only. Instance IDs must match and coordinates
-- must be readable. There is no safe way to infer a path or travel time.
local function project(d)
    if not d.map or not d.x or not d.y or d.x==0 and d.y==0 then return end
    local id,v=C_Map.GetWorldPosFromMapPos(d.map,CreateVector2D(d.x/1000,d.y/1000))
    if type(Z.Public(id))~="number" or id<0 or not Z.Public(v) then return end
    local x,y=v:GetXY()
    if type(Z.Public(x))=="number" and type(Z.Public(y))=="number" then return id,x,y end
end
local function distance(a,b)
    if not a or a.world=="" or a.world~=b.world or not C_Map or not C_Map.GetWorldPosFromMapPos or not CreateVector2D then return end
    local ok,i,x,y=pcall(project,a)
    if not ok or not i then return end
    local read,j,u,v=pcall(project,b)
    if not read or j~=i then return end
    local yards=math.sqrt((u-x)^2+(v-y)^2)
    if yards>=10 and yards<=12000 then return math.floor(yards/10+.5)*10 end
end
local function order(a,b)
    if (a.yards or math.huge)~=(b.yards or math.huge) then return (a.yards or math.huge)<(b.yards or math.huge) end
    if a.d.price~=b.d.price then return a.d.price<b.d.price end
    return a.d.dest<b.d.dest
end
function Z.Nearby(place,saved)
    local target=guide[place]
    if not target then return {} end
    local cap=Z.FareLimit({dest=place,door=Z.doors[place]~=nil})
    local offers=Z.GuideOffers(related(target),saved,cap)
    local out,ref={},nil
    local world=Z.World()
    if next(offers) and world~="" then
        for _,d in pairs(Z.rows) do
            if d.world==world and Z.ExactStop(d,place) and d.x and d.y and d.map and Z.Visible(d)
                and GetTime()-d.seen<120 and d.key~=Z.me
                and (not ref or d.seen>ref.seen or d.seen==ref.seen and d.key<ref.key) then ref=d end
        end
    end
    for _,s in pairs(offers) do
        s.yards=distance(ref,s.d)
        out[#out+1]=s
    end
    table.sort(out,order)
    return out,area(target)
end

local p,place,saved,origin,page
local function returnToStop()
    if origin=="express" then return W.OpenExpress(place,true) end
    if origin=="choices" then return W.Show("choices") end
    if origin=="find" then return W.Show("find") end
    W.ShowOpening(place,saved)
end
local function review(b)
    local d=b.pressed or b.d
    b.pressed=nil
    if Z.ride or Z.drive.active then return W.Show() end
    if d and b:IsVisible() and d==b.d and Z.QuoteValid(d,true) then
        for _,s in ipairs(Z.Nearby(place,saved)) do
            if s.d==d then
                W.Review(d,"Nearby drop-off",saved)
                return
            end
        end
    end
    W.Draw()
    W.Alert("The listing changed. Check the new drop-off and price.")
end
function W.OpenNearby(dest,onlySaved,from)
    if Z.ride or Z.drive.active then return W.Show() end
    if not guide[dest] then return W.OpenStops() end
    local board=Z.IsOpen() and W.view=="find" and W.scanPlace==dest
    place,saved,origin,page=dest,onlySaved,from or (board and "find"),1
    W.Show("nearby")
end
function W.NearbyTarget()
    if p and p:IsVisible() and W.view=="nearby" then return place end
end

function W.BuildNearby(root)
    p=W.Group(root,0,0,800,566)
    W.nearby=p
    p:Hide()
    p.back=button(p,25,79,98,36,"Back","Prev",returnToStop)
    text(p,"Nearby stops",141,74,346,43,27,C.white,true)
    p.heading=text(p,"",29,120,554,31,14,C.soft)
    p.prev=button(p,625,124,35,33,"","Prev",function() page=page-1 W.Draw() end,"Icon")
    p.next=button(p,739,124,35,33,"","Next",function() page=page+1 W.Draw() end,"Icon")
    p.page=text(p,"",659,123,81,34,13,C.white,true,"CENTER")
    p.rows={}
    for i=1,3 do
        local b=W.Group(p,25,171+104*(i-1),750,96)
        p.rows[i]=b
        pic(b,"Frosted",0,0,750,96,nil,"BACKGROUND")
        b.scene=pic(b,"StampTown",13,10,111,76)
        b.stop=text(b,"",142,10,357,26,17,C.white,true)
        b.detail=text(b,"",142,38,373,24,13,C.soft)
        b.distance=text(b,"",142,62,377,21,12,C.mint,true)
        b.price=text(b,"",490,14,103,29,17,C.gold,true,"RIGHT")
        b.count=text(b,"",496,47,97,25,12,C.muted,false,"RIGHT")
        b.go=button(b,610,26,124,43,"Review","Next",function() review(b) end,"Button",13)
        b.go:HookScript("OnMouseDown",function() b.pressed=b.d end)
        b.go:HookScript("OnHide",function() b.pressed=nil end)
        W.Tip(b.go,"Review the actual drop-off and quoted fare. You travel the rest of the way.")
    end
    p.empty=W.Group(p,25,171,750,304)
    pic(p.empty,"Sheet",0,0,750,304,nil,"BACKGROUND")
    p.image=pic(p.empty,"StampTown",311,42,128,88)
    text(p.empty,"No nearby openings",14,144,722,37,21,C.white,true,"CENTER")
    text(p.empty,"Try an alert for your original stop or explore other areas.",14,191,722,33,14,C.soft,false,"CENTER")
    p.watch=button(p,25,500,193,44,"Ride alert","Clock",function() W.OpenAlerts(place,"nearby",saved) end)
    W.Tip(p.watch)
    p.original=text(p,"",223,501,346,42,13,C.mint,true,"CENTER")
    button(p,576,500,199,44,"Explore","Search",function() W.OpenStops() end)
end
function W.DrawNearby()
    local list,region=Z.Nearby(place,saved)
    local pages=math.max(1,math.ceil(#list/3))
    page=math.max(1,math.min(page,pages))
    p.page:SetText(page.." / "..pages)
    p.page:SetShown(pages>1)
    p.prev:SetShown(pages>1)
    p.next:SetShown(pages>1)
    W.Enable(p.prev,page>1)
    W.Enable(p.next,page<pages)
    p.heading:SetText("Going to "..place.."   /   "..(saved and "Saved only" or "Other drop-offs"))
    p.original:SetText(place.."   /   Original stop")
    p.watch.tip="Watch the original stop, "..place.."."
    p.empty:SetShown(#list==0)
    if #list==0 then W.Landscape(p.image,Z.ThemeFor(place)[1]) end
    local measured=false
    for i,b in ipairs(p.rows) do
        local s=list[(page-1)*3+i]
        local d=s and s.d
        b:SetShown(d~=nil)
        if d then
            local theme=Z.ThemeFor(d.dest)
            W.Landscape(b.scene,theme[1])
            b.stop:SetText(d.door and Z.doors[d.dest].label or d.dest)
            b.stop:SetTextColor(unpack(theme[2]))
            b.detail:SetText(d.name.."   /   "..(d.queueKnown and d.queue.." ahead" or "Queue unknown"))
            b.distance:SetText(s.yards and ("~"..s.yards.." yd between reported spots") or (region.."   /   Distance unknown"))
            measured=measured or s.yards~=nil
            b.price:SetText(Z.Cost(d.price))
            b.count:SetText(s.n.." open")
            if not b.d or b.d.dest~=d.dest then W.FadeIn(b) end
        end
        b.d=d
    end
    return measured and "Straight-line distance only. Confirm the onward route with the driver."
        or "These drops are in the same area. Check the onward route before booking."
end
