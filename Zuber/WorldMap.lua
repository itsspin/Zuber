local _, Z = ...
local W, C = Z.ui, Z.ui.c
local unpack = unpack or table.unpack

-- Only draw on an existing world canvas. Nothing is added to the map chrome,
-- and opening, panning or zooming the map never requests network listings.
local map, api, canvas, picker, bound, modifiers
local pins, offers, ready, nextReady = {}, {}, {}, {}
local layout,points={},{}
local used, collected, overflow = 0, nil, false
local perPage, panelWidth = 3, 264

local function enabled()
    return Z.db and Z.db.mapPins == true
end

local function read(fn,...)
    if type(fn) ~= "function" then return end
    local ok,a,b,c,d = pcall(fn,...)
    if ok then return Z.Public(a),Z.Public(b),Z.Public(c),Z.Public(d) end
end

local function number(n)
    return type(n)=="number" and n==n and math.abs(n)<1e8
end

local function close()
    if picker then picker.pin=nil picker:Hide() end
end

local function leave(pin)
    pin.glow:Hide()
    if GameTooltip:IsOwned(pin) then GameTooltip:Hide() end
end

local function trim(n)
    for i=n+1,used do
        local pin=pins[i]
        if picker and picker.pin==pin then close() end
        leave(pin)
        pin:Hide()
    end
    used=n
end

local function clear()
    trim(0)
    for i=#offers,1,-1 do ready[offers[i]],offers[i]=nil,nil end
    collected=nil
    layout.host,layout.shift=nil,nil
    if modifiers then modifiers:UnregisterEvent("MODIFIER_STATE_CHANGED") end
end

local function tooltip(pin)
    pin.glow:Show()
    GameTooltip:SetOwner(pin,pin.vx>pin.vw*.6 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    GameTooltip:AddLine("Zuber   /   "..pin.count..(pin.count==1 and " summoner" or " summoners"),unpack(C.mint))
    for i=1,math.min(3,pin.n) do
        local spot=pin.spots[i]
        local fare=spot.open>0 and ("from "..Z.Cost(spot.price)) or "No openings"
        GameTooltip:AddLine(spot.dest.."    "..fare, unpack(C.white))
        if spot.open>0 then
            GameTooltip:AddLine(spot.open.." open   /   "..spot.total.." listed",unpack(C.muted))
        end
    end
    if pin.n>3 then GameTooltip:AddLine("+"..(pin.n-3).." more destinations",unpack(C.soft)) end
    if overflow then GameTooltip:AddLine("Zoom in to separate nearby stops.",unpack(C.muted)) end
    GameTooltip:AddLine(pin.n>1 and "Click to choose a destination" or "Click to compare drivers",unpack(C.gold))
    GameTooltip:AddLine("Hold Shift to hide summon pins",unpack(C.muted))
    GameTooltip:Show()
end

local function browse(place)
    close()
    if not InCombatLockdown() and enabled() then W.ShowOpening(place) end
end

-- A destination opens the existing comparison screen. No booking, quote or
-- individual driver is ever selected by a marker.
local page
local function createPicker(level)
    local f=CreateFrame("Frame",nil,canvas)
    f:SetFrameLevel(level)
    f:EnableMouse(true)
    f.bg=W.Pic(f,"Sheet",0,0,panelWidth,180,nil,"BACKGROUND")
    W.Pic(f,"Mark",10,8,24,24)
    f.title=W.Text(f,"",40,6,122,28,12,C.white,true)
    f.prev=W.Button(f,166,6,28,28,"","Prev",function() page(f.pin,f.index-1) end,"Clear")
    f.next=W.Button(f,195,6,28,28,"","Next",function() page(f.pin,f.index+1) end,"Clear")
    W.Button(f,228,6,28,28,"","X",close,"Clear")
    f.rows={}
    for i=1,perPage do
        local row=W.Button(f,9,39+(i-1)*47,panelWidth-18,43,"",nil,function(self) browse(self.place) end,"Spot")
        row.image=W.Pic(row,"Town",6,6,44,31)
        row.name=W.Text(row,"",58,3,180,20,12,C.white,true)
        row.status=W.Text(row,"",58,22,79,17,11,C.soft)
        row.fare=W.Text(row,"",140,22,96,17,11,C.gold,true,"RIGHT")
        f.rows[i]=row
    end
    return f
end

page=function(pin,index)
    if not pin or not pin:IsVisible() or InCombatLockdown() then return close() end
    picker=picker or createPicker(pin:GetFrameLevel()+3)
    local f=picker
    local pages=math.ceil(pin.n/perPage)
    index=math.max(1,math.min(index,pages))
    f.pin,f.index=pin,index
    f.prev:SetShown(pages>1)
    f.next:SetShown(pages>1)
    W.Enable(f.prev,index>1)
    W.Enable(f.next,index<pages)
    f.title:SetText(pages>1 and ("Stops    "..index.." / "..pages) or "Choose a stop")
    for i,row in ipairs(f.rows) do
        local offset=(index-1)*perPage+i
        local spot=offset<=pin.n and pin.spots[offset] or nil
        row:SetShown(spot~=nil)
        if spot then
            row.place=spot.dest
            row.name:SetText(spot.dest)
            row.image:SetTexture(W.art..W.Scene(spot))
            row.status:SetText(spot.open.."/"..spot.total.." open")
            row.fare:SetText(spot.open>0 and Z.Cost(spot.price) or "Busy")
        end
    end
    local h=46+math.min(perPage,pin.n)*47
    local x=pin.vx+19+panelWidth<=pin.vw and 19 or -19-panelWidth
    x=math.max(4-pin.vx,math.min(x,pin.vw-panelWidth-4-pin.vx))
    local y=math.max(4,math.min(pin.vy-h/2,pin.vh-h-4))
    f:SetScale(pin:GetScale())
    f:SetFrameLevel(pin:GetFrameLevel()+3)
    f:SetSize(panelWidth,h)
    f.bg:SetHeight(h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT",pin,"CENTER",x,pin.vy-y)
    f:Show()
end

local function clicked(pin)
    if InCombatLockdown() or not pin:IsVisible() then return end
    leave(pin)
    if pin.n==1 then return browse(pin.spots[1].dest) end
    if picker and picker.pin==pin then return close() end
    page(pin,1)
    W.FadeIn(picker)
end

local function createPin()
    local b=CreateFrame("Button",nil,canvas)
    b:SetSize(24,24)
    b.spots,b.byName={},{}
    b.glow=W.Pic(b,"Dot",-4,-4,32,32,C.white,"BACKGROUND")
    b.glow:SetAlpha(.46)
    b.glow:Hide()
    W.Pic(b,"Dot",-1,-1,26,26,C.dark,"BORDER")
    b.rim=W.Pic(b,"Dot",0,0,24,24,C.mint)
    W.Pic(b,"Dot",2,2,20,20,C.dark,"OVERLAY")
    b.logo=W.Pic(b,"Mark",2,2,20,20,nil,"OVERLAY")
    b.label=W.Text(b,"",-1,0,26,24,11,C.white,true,"CENTER")
    b:SetScript("OnEnter",tooltip)
    b:SetScript("OnLeave",leave)
    b:SetScript("OnClick",clicked)
    return b
end

-- Open offers arrive first, from lowest fare up. Reuse both the controls
-- and their summaries. A cluster with no confirmed opening gets a gold rim.
local function add(pin,d)
    if pin.count==0 then pin.open=ready[d] end
    local s=pin.byName[d.dest]
    if not s then
        pin.n=pin.n+1
        s=pin.spots[pin.n] or {}
        pin.spots[pin.n],pin.byName[d.dest]=s,s
        s.dest,s.category,s.price,s.total,s.open=d.dest,d.category,d.price,0,0
    end
    pin.count,s.total=pin.count+1,s.total+1
    if ready[d] then s.open=s.open+1 end
end

local function order(a,b)
    if ready[a]~=ready[b] then return ready[a] end
    if a.price~=b.price then return a.price<b.price end
    return a.key<b.key
end

-- A new advert replaces its row. Compare row identity and availability once
-- per second so idle views don't need another sort, projection or repaint.
local function collect(t)
    if collected and t-collected<.95 then return false end
    local count,changed=0,false
    for _,d in pairs(Z.rows) do
        if d.key~=Z.me and d.map and d.x and d.y and (d.x>0 or d.y>0)
            and d.state~="paused" and Z.Visible(d) then
            local health=Z.ListingHealth(d,t)
            if health~="stale" then
                count=count+1
                nextReady[d]=Z.Available(d) and health~="checking"
                if ready[d]~=nextReady[d] then changed=true end
            end
        end
    end
    for d in pairs(ready) do ready[d]=nil end
    ready,nextReady=nextReady,ready
    collected=t
    if not changed and count==#offers then return false end
    for i=#offers,1,-1 do offers[i]=nil end
    for d in pairs(ready) do offers[#offers+1]=d end
    table.sort(offers,order)
    return true
end

local function project(d,host,stitched)
    local x,y=d.x/1000,d.y/1000
    if d.map==host then return x,y end
    if stitched then
        local u,v=read(api.WorldFromMap,d.map,x,y)
        if number(u) and number(v) then return read(api.MapFromWorld,host,u,v) end
    elseif C_Map then
        local left,right,top,bottom=read(C_Map.GetMapRectOnMap,d.map,host)
        if number(left) and number(right) and number(top) and number(bottom) and left<right and top<bottom then
            local u,v=left+x*(right-left),top+y*(bottom-top)
            if u>=0 and u<=1 and v>=0 and v<=1 then return u,v end
        end
    end
end

-- Keep the widest spread of real positions. Start at the lowest open fare
-- and add the most distant uncovered offer, up to the viewport budget. Each
-- offer belongs to its nearest marker even when the view is very crowded.
local function cluster()
    local vw,vh,zoom=layout.vw,layout.vh,layout.zoom
    local count=0
    for index,d in ipairs(offers) do
        local u,v=project(d,layout.host,layout.stitched)
        if number(u) and number(v) then
            local x,y=u*layout.w*zoom,v*layout.h*zoom
            local px,py=layout.ox+x,layout.oy+y
            if px>=16 and px<=vw-16 and py>=16 and py<=vh-16 then
                count=count+1
                local p=points[count] or {}
                points[count]=p
                p.index,p.x,p.y,p.distance=index,x,y,math.huge
            end
        end
    end
    local limit=math.min(16,math.max(4,math.floor(vw*vh/30000)))
    local n,center=0,count>0 and points[1] or nil
    while center and n<limit do
        n=n+1
        local pin=pins[n] or createPin()
        pins[n]=pin
        for key in pairs(pin.byName) do pin.byName[key]=nil end
        pin.x,pin.y,pin.count,pin.n=center.x,center.y,0,0
        pin.vx,pin.vy,pin.vw,pin.vh=layout.ox+pin.x,layout.oy+pin.y,vw,vh
        local farthest=40*40
        center=nil
        for i=1,count do
            local p=points[i]
            local dx,dy=p.x-pin.x,p.y-pin.y
            local distance=dx*dx+dy*dy
            if distance<p.distance then p.distance,p.pin=distance,n end
            if p.distance>farthest then farthest,center=p.distance,p end
        end
    end
    overflow=center~=nil
    for i=1,count do
        local p=points[i]
        add(pins[p.pin],offers[p.index])
    end
    trim(n)
end

local function draw(t)
    if not enabled() or not map or InCombatLockdown() or read(map.IsForbidden,map)
        or not read(map.IsVisible,map) or (api and read(api.Showing)=="pad") then
        if collected or layout.shift then clear() end
        return
    end
    local host,art=read(map.GetMapID,map),read(map.GetCanvas,map)
    local view=map.ScrollContainer or map
    if not number(host) or not art or not read(art.IsVisible,art) then return clear() end
    if canvas~=art then
        clear()
        canvas,pins,picker=art,{},nil
    end
    if not modifiers then
        modifiers=CreateFrame("Frame")
        modifiers:SetScript("OnEvent",function(_,_,key)
            if key=="LSHIFT" or key=="RSHIFT" then draw(GetTime()) end
        end)
    end
    if not collected then modifiers:RegisterEvent("MODIFIER_STATE_CHANGED") end
    if IsShiftKeyDown() then
        trim(0)
        layout.shift=true
        return
    end
    local vs,cs=read(view.GetEffectiveScale,view),read(art.GetEffectiveScale,art)
    local cx,cy,w,h=read(art.GetRect,art)
    local vx,vy,vw,vh=read(view.GetRect,view)
    if not (number(vs) and number(cs) and vs>0 and cs>0 and number(cx) and number(cy)
        and number(w) and number(h) and w>0 and h>0 and number(vx) and number(vy)
        and number(vw) and number(vh) and vw>=panelWidth+8 and vh>=200) then return clear() end
    -- Stitched canvases can extend past the underlying zone (u or v outside
    -- 0..1). Clip in viewport pixels instead. Counter-scale to keep pins small.
    local zoom=cs/vs
    local ox,oy=cx*zoom-vx,vy+vh-(cy+h)*zoom
    local stitched=api and read(api.IsStitched)
    local top=stitched and read(api.ArtTopLevel)
    local level=math.max(art:GetFrameLevel()+6,number(top) and top+2 or 0)
    if not collect(t) and not layout.shift and layout.host==host and layout.api==api
        and layout.stitched==stitched and layout.zoom==zoom and layout.ox==ox and layout.oy==oy
        and layout.w==w and layout.h==h and layout.vw==vw and layout.vh==vh and layout.level==level then return end
    layout.host,layout.api,layout.stitched,layout.shift=host,api,stitched,nil
    layout.zoom,layout.ox,layout.oy,layout.level=zoom,ox,oy,level
    layout.w,layout.h,layout.vw,layout.vh=w,h,vw,vh
    cluster()
    for i=1,used do
        local pin=pins[i]
        local anchor=pin.spots[1].dest
        local expanded=picker and picker.pin==pin
        -- A changed offer must never put a different destination beneath an
        -- already hovered row. Prices and counts can still refresh in place.
        if expanded then
            local changed=pin.anchor~=anchor or pin.host~=host or pin.n<2
            for j,row in ipairs(picker.rows) do
                local k=(picker.index-1)*perPage+j
                if row:IsShown() and (k>pin.n or row.place~=pin.spots[k].dest) then changed=true end
            end
            if changed then close() expanded=false end
        end
        pin.anchor,pin.host=anchor,host
        pin:SetFrameLevel(level)
        pin:SetScale(1/zoom)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER",art,"TOPLEFT",pin.x,-pin.y)
        pin.rim:SetVertexColor(unpack(pin.open and C.mint or C.gold))
        pin.logo:SetShown(pin.count==1)
        pin.label:SetText(pin.count==1 and "" or pin.count>99 and "99+" or tostring(pin.count))
        pin:Show()
        if expanded then page(pin,picker.index) end
        if GameTooltip:IsOwned(pin) and GameTooltip:IsShown() then tooltip(pin) end
    end
end

local function moved()
    if enabled() then draw(GetTime()) end
end

local function bind()
    if api~=OpenMapAPI then
        api=OpenMapAPI
        if api then
            read(api.RegisterMenuToggle,"Zuber",{id="summons",label="Zuber summons",tab="show",
                icon=W.art.."Mark",get=enabled,set=W.SetMapPins})
            read(api.RegisterCallback,W,"OpenMap_ViewChanged",moved)
            read(api.RegisterCallback,W,"OpenMap_StitchedChanged",moved)
        end
    end
    if WorldMapFrame~=map then
        clear()
        map,bound=WorldMapFrame,nil
    end
    if map and not bound and enabled() and not InCombatLockdown() and not read(map.IsForbidden,map)
        and map.HookScript then
        bound=true
        read(map.HookScript,map,"OnHide",clear)
        read(map.HookScript,map,"OnShow",moved)
        if type(map.OnMapChanged)=="function" then read(hooksecurefunc,map,"OnMapChanged",moved) end
    end
end

function W.MapTick(t)
    if not bound or api~=OpenMapAPI or map~=WorldMapFrame then bind() end
    if enabled() or collected or layout.shift then draw(t) end
end

function W.MapInit()
    W.MapTick(GetTime())
end

function W.SetMapPins(on)
    Z.db.mapPins=not not on
    W.MapInit()
    if api then read(api.RefreshMenuToggles) end
    Z.Changed()
end

function W.MapCommand(cmd)
    cmd=cmd:gsub("%s+"," ")
    if cmd~="map" and cmd~="map on" and cmd~="map off" then return Z.Notify("Use /zuber map, map on or map off.") end
    W.SetMapPins(cmd~="map off")
    if cmd=="map" and not InCombatLockdown() and not (map and read(map.IsVisible,map)) then
        read(ToggleWorldMap)
        W.MapInit()
    end
    Z.Notify(enabled() and "Summon pins on. Press M to see recent listings with coordinates. Hold Shift to hide pins."
        or "Summon pins off.")
end
