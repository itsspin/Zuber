local _, Z = ...
local W, C = Z.ui, Z.ui.c
local unpack = unpack or table.unpack

-- Only draw on an existing world canvas. Nothing is added to the map chrome,
-- and opening, panning or zooming the map never requests network listings.
local map, api, canvas, picker, bound, modifiers
local pins, offers, ready, nextReady = {}, {}, {}, {}
local layout,points,projected,rects={},{},{},{}
local nextProjected,revision,deadline={}
local used, collected, overflow = 0, nil, false
local perPage, panelWidth = 3, 286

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
    if picker then
        if picker.pin then picker.pin.glow:Hide() end
        for _,row in ipairs(picker.rows) do
            if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
        end
        picker.pin=nil
        picker:Hide()
    end
end

local function leave(pin)
    if not picker or picker.pin~=pin then pin.glow:Hide() end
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
    for k in pairs(projected) do projected[k]=nil end
    collected=nil
    layout.host,layout.shift=nil,nil
    if modifiers then modifiers:UnregisterAllEvents() end
end

local function tooltip(pin)
    pin.glow:Show()
    if picker and picker.pin==pin then return end
    GameTooltip:SetOwner(pin,pin.vx>pin.vw*.6 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    GameTooltip:AddLine("Zuber   /   "..pin.count..(pin.count==1 and " summoner" or " summoners"),unpack(C.mint))
    for i=1,math.min(3,pin.n) do
        local spot=pin.spots[i]
        local fare=spot.open>0 and (spot.price==0 and "Free" or "from "..Z.Cost(spot.price))
            or spot.checking and "Checking" or "No openings"
        GameTooltip:AddLine(spot.dest.."    "..fare, unpack(C.white))
        if spot.open>0 then
            local detail=spot.open.." open   /   "..spot.total.." listed"
            if Z.doors[spot.dest] then detail=detail.."   /   "..(spot.doors>0 and spot.doors.." at door" or "Area only") end
            GameTooltip:AddLine(detail,unpack(C.muted))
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

-- Pins and picker buttons are pooled. A press belongs to the original
-- marker, even if a live update leaves the same cheapest destination.
local function capture(pin)
    return {pin=pin,host=pin.host,world=pin.world,x=pin.vx,y=pin.vy,n=pin.n,anchor=pin.anchor}
end

local function current(down,pin)
    return not down.cancelled and pin and pin==down.pin and pin:IsVisible()
        and pin.host==down.host and pin.world==down.world and pin.anchor==down.anchor
        and pin.n==down.n and pin.vx==down.x and pin.vy==down.y
end

local function cancelPress(self)
    if self.down then self.down.cancelled=true end
end

local function pressRow(row)
    if not picker.pin then return end
    local down=capture(picker.pin)
    down.place,down.price,down.detail=row.place,row.price,row.detail
    row.down=down
end

-- A destination opens the existing comparison screen. No booking, quote or
-- individual driver is ever selected by a marker.
local page
local function createPicker(level)
    local f=CreateFrame("Frame",nil,canvas)
    f:SetFrameLevel(level)
    f:EnableMouse(true)
    f.bg=W.Pic(f,"Sheet",0,0,panelWidth,180,nil,"BACKGROUND")
    W.Pic(f,"Mark",12,8,26,26)
    f.title=W.Text(f,"",45,6,144,30,13,C.white,true)
    f.prev=W.Button(f,186,7,28,28,"","Prev",function() page(f.pin,f.index-1) end,"Clear")
    f.next=W.Button(f,216,7,28,28,"","Next",function() page(f.pin,f.index+1) end,"Clear")
    W.Button(f,249,7,28,28,"","X",close,"Clear")
    f:SetScript("OnMouseWheel",function(self,delta)
        if self.pin and self.pin.n>perPage then page(self.pin,self.index+(delta>0 and -1 or 1)) end
    end)
    f.rows={}
    for i=1,perPage do
        local row=W.Button(f,9,42+(i-1)*51,panelWidth-18,47,"",nil,function(self)
            if not self:IsVisible() or not f.pin then return end
            if not self.down then pressRow(self) end
            local down=self.down
            self.down=nil
            W.MapTick(GetTime(),true)
            if current(down,f.pin) and self:IsVisible() and down.place==self.place
                and down.price==self.price and down.detail==self.detail then browse(self.place) end
        end,"Spot")
        row:HookScript("OnMouseDown",pressRow)
        row:HookScript("OnHide",cancelPress)
        row.image=W.Pic(row,"Town",7,6,51,35)
        row.name=W.Text(row,"",67,3,190,21,13,C.white,true)
        row.status=W.Text(row,"",67,24,107,18,11,C.soft)
        row.fare=W.Text(row,"",169,24,88,18,11,C.gold,true,"RIGHT")
        W.Tip(row)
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
    if f.pin and f.pin~=pin then f.pin.glow:Hide() end
    f.pin,f.index=pin,index
    pin.glow:Show()
    f:EnableMouseWheel(pages>1)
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
            if row.place~=spot.dest then
                row.place=spot.dest
                row.name:SetText(spot.dest)
                row.tip=row.name:GetStringWidth()>row.name:GetWidth()-5 and spot.dest or nil
                local theme=Z.ThemeFor(spot.dest)
                row.image:SetTexture(W.art..(theme and theme[1] or W.Scene(spot)))
                row.detail=nil
            end
            local detail=spot.open.."/"..spot.total.." open"
            if Z.doors[spot.dest] and spot.open>0 then
                detail=spot.doors>0 and spot.doors.."/"..spot.total.." at door" or "Area only"
            end
            if detail~=row.detail then
                row.detail=detail
                row.status:SetText(detail)
                row.status:SetTextColor(unpack(spot.doors>0 and C.mint or spot.open>0 and C.soft or C.muted))
            end
            local price=spot.open>0 and spot.price or spot.checking and "Checking" or "Busy"
            if price~=row.price then
                row.price=price
                row.fare:SetText(spot.open>0 and Z.Cost(price) or price)
                row.fare:SetTextColor(unpack(spot.open>0 and C.gold or C.muted))
            end
        end
    end
    local h=51+math.min(perPage,pin.n)*51
    local scale=math.min(1,(pin.vw-8)/panelWidth,(pin.vh-8)/h)
    local width=panelWidth*scale
    local x=pin.vx+23+width<=pin.vw-4 and 23 or -23-width
    x=math.max(4-pin.vx,math.min(x,pin.vw-width-4-pin.vx))
    local y=math.max(4,math.min(pin.vy-h*scale/2,pin.vh-h*scale-4))
    f:SetScale(pin:GetScale()*scale)
    f:SetFrameLevel(pin:GetFrameLevel()+3)
    f:SetSize(panelWidth,h)
    f.bg:SetHeight(h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT",pin,"CENTER",x/scale,(pin.vy-y)/scale)
    f:Show()
end

local function clicked(pin)
    if InCombatLockdown() or not pin:IsVisible() then return end
    local down=pin.down or capture(pin)
    pin.down=nil
    W.MapTick(GetTime(),true)
    if not current(down,pin) then return end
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
    b.glow=W.Pic(b,"Dot",-5,-5,34,34,C.mint,"BACKGROUND")
    b.glow:SetAlpha(.42)
    b.glow:Hide()
    W.Pic(b,"Dot",-2,-2,28,28,C.dark,"BORDER")
    b.rim=W.Pic(b,"Dot",0,0,24,24,C.mint)
    W.Pic(b,"Dot",2,2,20,20,C.dark,"OVERLAY")
    b.logo=W.Pic(b,"Mark",2,2,20,20,nil,"OVERLAY")
    -- Keep the Z visible even in dense towns. The compact count lives
    -- outside the button hit area to avoid stealing nearby map clicks.
    b.badge=W.Group(b,12,12,17,17)
    b.shade=W.Pic(b.badge,"Dot",-1,-1,19,19,C.dark,"BACKGROUND")
    b.chip=W.Pic(b.badge,"Dot",0,0,17,17,C.mint)
    b.label=W.Text(b.badge,"",-1,0,19,17,10,C.dark,true,"CENTER")
    b:SetScript("OnMouseDown",function(self) self.down=capture(self) end)
    b:SetScript("OnHide",cancelPress)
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
        s.doors,s.checking=0,false
    end
    pin.count,s.total=pin.count+1,s.total+1
    if ready[d] then
        s.open=s.open+1
        if d.door then
            s.doors=s.doors+1
            if s.doors==1 then s.price=d.price end
        end
    elseif Z.Available(d) then s.checking=true end
end

local function order(a,b)
    if ready[a]~=ready[b] then return ready[a] end
    if a.price~=b.price then return a.price<b.price end
    return a.key<b.key
end

-- New packets share a revision with the ride browser. A stationary map
-- needs no scan until a packet or an actual health deadline. Coalesce
-- bursts during pans, but always recheck a pending change before a click.
local function collect(t,force)
    local world=Z.World()
    if collected and t>=collected and t<deadline and world==layout.world
        and Z.myFaction==layout.faction and Z.db.freshOnly==layout.freshOnly
        and Z.me==layout.player and (revision==Z.listRevision or not force and t-collected<.95) then
        return false
    end
    local count,changed=0,false
    deadline=math.huge
    for _,d in pairs(Z.rows) do
        if d.key~=Z.me and d.faction==Z.myFaction and d.map and d.x and d.y and (d.x>0 or d.y>0)
            and d.state~="paused" and Z.Visible(d) then
            local health=Z.ListingHealth(d,t)
            if health~="stale" then
                deadline=math.min(deadline,d.expires)
                if d.seen+120>t then deadline=math.min(deadline,d.seen+120) end
                if health=="direct" then deadline=math.min(deadline,d.directAt+90)
                elseif health=="checking" then deadline=math.min(deadline,d.checkAt+8) end
                count=count+1
                nextReady[d]=Z.Available(d) and health~="checking"
                if ready[d]~=nextReady[d] then changed=true end
            end
        end
    end
    for d in pairs(ready) do ready[d]=nil end
    ready,nextReady=nextReady,ready
    collected,revision=t,Z.listRevision
    if layout.world~=world or layout.faction~=Z.myFaction then changed=true end
    layout.world,layout.faction,layout.freshOnly,layout.player=world,Z.myFaction,Z.db.freshOnly,Z.me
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
        local r=rects[d.map]
        if r==nil then
            local left,right,top,bottom=read(C_Map.GetMapRectOnMap,d.map,host)
            r=number(left) and number(right) and number(top) and number(bottom)
                and left<right and top<bottom and {left,top,right-left,bottom-top} or false
            rects[d.map]=r
        end
        if r then
            local u,v=r[1]+x*r[3],r[2]+y*r[4]
            if u>=0 and u<=1 and v>=0 and v<=1 then return u,v end
        end
    end
end

-- Keep the widest spread of real positions. Start at the lowest open fare
-- and add the most distant uncovered offer, up to the viewport budget. Each
-- offer belongs to its nearest marker even when the view is very crowded.
local function cluster(reproject,newHost)
    local vw,vh,zoom=layout.vw,layout.vh,layout.zoom
    local count=0
    if reproject then
        for id in pairs(rects) do rects[id]=nil end
    end
    for index,d in ipairs(offers) do
        -- Reordering by fare must not reproject hundreds of unchanged
        -- positions. Keep only the current set, indexed by driver.
        local pos=projected[d.key]
        if reproject then
            pos=pos or {}
            nextProjected[d.key]=pos
            if newHost or pos.map~=d.map or pos.x~=d.x or pos.y~=d.y or not (pos.u and pos.v) then
                local u,v=project(d,layout.host,layout.stitched)
                pos.u,pos.v=number(u) and u or nil,number(v) and v or nil
                pos.map,pos.x,pos.y=d.map,d.x,d.y
            end
        end
        local u,v=pos.u,pos.v
        if u and v then
            local x,y=u*layout.w*zoom,v*layout.h*zoom
            local px,py=layout.ox+x,layout.oy+y
            if px>=16 and px<=vw-20 and py>=16 and py<=vh-20 then
                count=count+1
                local p=points[count] or {}
                points[count]=p
                p.index,p.x,p.y,p.distance=index,x,y,math.huge
            end
        end
    end
    if reproject then
        for k in pairs(projected) do projected[k]=nil end
        projected,nextProjected=nextProjected,projected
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
        local farthest=42*42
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

local function draw(t,force)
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
        modifiers:SetScript("OnEvent",function(_,event,key)
            if event=="PLAYER_REGEN_DISABLED" then
                clear()
                modifiers:RegisterEvent("PLAYER_REGEN_ENABLED")
            elseif event=="PLAYER_REGEN_ENABLED" then
                modifiers:UnregisterEvent("PLAYER_REGEN_ENABLED")
                draw(GetTime())
            elseif key=="LSHIFT" or key=="RSHIFT" then draw(GetTime()) end
        end)
    end
    if not collected and not layout.shift then
        modifiers:RegisterEvent("MODIFIER_STATE_CHANGED")
        modifiers:RegisterEvent("PLAYER_REGEN_DISABLED")
    end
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
        and number(vw) and number(vh) and vw>=240 and vh>=172) then return clear() end
    -- Stitched canvases can extend past the underlying zone (u or v outside
    -- 0..1). Clip in viewport pixels instead. Counter-scale to keep pins small.
    local zoom=cs/vs
    local ox,oy=cx*zoom-vx,vy+vh-(cy+h)*zoom
    local stitched=api and read(api.IsStitched)
    local top=stitched and read(api.ArtTopLevel)
    local level=math.max(art:GetFrameLevel()+6,number(top) and top+2 or 0)
    local newHost=layout.host~=host or layout.api~=api or layout.stitched~=stitched
    local reproject=collect(t,force) or newHost
    if not reproject and not layout.shift and layout.zoom==zoom and layout.ox==ox and layout.oy==oy
        and layout.w==w and layout.h==h and layout.vw==vw and layout.vh==vh and layout.level==level then return end
    layout.host,layout.api,layout.stitched,layout.shift=host,api,stitched,nil
    layout.zoom,layout.ox,layout.oy,layout.level=zoom,ox,oy,level
    layout.w,layout.h,layout.vw,layout.vh=w,h,vw,vh
    cluster(reproject,newHost)
    for i=1,used do
        local pin=pins[i]
        local anchor=pin.spots[1].dest
        local expanded=picker and picker.pin==pin
        -- A changed offer must never put a different destination beneath an
        -- already hovered row. Prices and counts can still refresh in place.
        if expanded then
            local changed=pin.anchor~=anchor or pin.host~=host or pin.world~=layout.world or pin.n<2
            for j,row in ipairs(picker.rows) do
                local k=(picker.index-1)*perPage+j
                if row:IsShown() and (k>pin.n or row.place~=pin.spots[k].dest) then changed=true end
            end
            if changed then close() expanded=false end
        end
        pin.anchor,pin.host,pin.world=anchor,host,layout.world
        if pin:GetFrameLevel()~=level then pin:SetFrameLevel(level) end
        if pin.badge:GetFrameLevel()~=level+1 then pin.badge:SetFrameLevel(level+1) end
        if pin.zoom~=zoom then pin:SetScale(1/zoom) pin.zoom=zoom end
        if pin.left~=pin.x or pin.top~=pin.y then
            pin:ClearAllPoints()
            pin:SetPoint("CENTER",art,"TOPLEFT",pin.x,-pin.y)
            pin.left,pin.top=pin.x,pin.y
        end
        local tint=pin.open and C.mint or C.gold
        if pin.tint~=tint then
            pin.rim:SetVertexColor(unpack(tint))
            pin.glow:SetVertexColor(unpack(tint))
            pin.chip:SetVertexColor(unpack(tint))
            pin.tint=tint
        end
        if pin.total~=pin.count then
            pin.total=pin.count
            pin.badge:SetShown(pin.count>1)
            local wide=pin.count>99
            local width=wide and 24 or 17
            pin.badge:SetPoint("TOPLEFT",pin,"TOPLEFT",wide and 7 or 12,-12)
            pin.shade:SetWidth(width+2)
            pin.chip:SetWidth(width)
            pin.label:SetWidth(width+2)
            pin.label:SetText(pin.count==1 and "" or wide and "99+" or tostring(pin.count))
        end
        pin:Show()
        if expanded then page(pin,picker.index) end
        if GameTooltip:IsOwned(pin) and GameTooltip:IsShown() then tooltip(pin) end
    end
end

local function moved()
    if enabled() then draw(GetTime()) end
end

-- The regular canvas can report several zoom and pan changes per frame.
-- Follow its anchors immediately and wait a moment to regroup nearby pins.
local pending
local function afterZoom()
    pending=nil
    moved()
end

local function stockZoom()
    if not pending and enabled() and not (api and read(api.IsStitched)) then
        pending=true
        C_Timer.After(.12,afterZoom)
    end
end

local function browseAll()
    if not InCombatLockdown() then W.Show("find") end
end

local function bind()
    if api~=OpenMapAPI then
        api=OpenMapAPI
        if api then
            read(api.RegisterMenuToggle,"Zuber",{id="summons",label="Zuber summons",tab="show",
                icon=W.art.."Mark",get=enabled,set=W.SetMapPins,
                onRightClick=browseAll,rightClickTip="Open the Zuber ride browser"})
            read(api.RegisterCallback,W,"OpenMap_ViewChanged",moved)
            read(api.RegisterCallback,W,"OpenMap_StitchedChanged",moved)
            read(api.RegisterCallback,W,"OpenMap_Showing",moved)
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
        read(map.HookScript,map,"OnShow",function()
            W.InterruptGuide()
            moved()
        end)
        if type(map.OnMapChanged)=="function" then read(hooksecurefunc,map,"OnMapChanged",moved) end
        if type(map.OnCanvasScaleChanged)=="function" then read(hooksecurefunc,map,"OnCanvasScaleChanged",stockZoom) end
        if type(map.OnCanvasPanChanged)=="function" then read(hooksecurefunc,map,"OnCanvasPanChanged",stockZoom) end
    end
end

function W.MapTick(t,force)
    if not bound or api~=OpenMapAPI or map~=WorldMapFrame then bind() end
    if enabled() or collected or layout.shift then draw(t,force) end
end

function W.MapInit()
    W.MapTick(GetTime())
end

function W.SetMapPins(on)
    Z.db.mapPins=not not on
    W.MapInit()
    if W.guide and W.guide:IsShown() then W.RefreshGuide() end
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
