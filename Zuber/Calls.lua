local _,Z=...

-- A call is a single opt-in indication of interest. It carries no origin,
-- fare, free-form query or booking ID. The transport supplies the sender.
local lifetime,limit=300,512
local nextSend=0
local known={}
for _,name in ipairs(Z.Places) do known[name]=true end

function Z.CallReady(place)
    if not known[place] then return nil,"Choose a destination from the guide." end
    if Z.ride or Z.drive.active then return nil,"Finish your ride or shift first." end
    if Z.RideConflict() then return nil,Z.conflictMessage end
    if not IsInGroup or Z.Public(IsInGroup())~=false then return nil,"Call for drivers while ungrouped." end
    if (Z.myFaction~="A" and Z.myFaction~="H") or ((Z.net.factionReady or 0)<1 and Z.net.nativeReady<1) then
        return nil,"Waiting for your faction channel."
    end
    if not (Z.MarketWorld() or ""):match("^[A-J]$") then return nil,"Check your realm in Settings." end
    local remaining=math.ceil(nextSend-GetTime())
    if remaining>0 then
        return nil,string.format("Call again in %d:%02d.",math.floor(remaining/60),remaining%60)
    end
    return true
end

function Z.CallDrivers(place)
    local ok,why=Z.CallReady(place)
    if not ok then return nil,why end
    local sent,err=Z.SendCall("CALL~1~"..Z.myFaction.."~"..Z.MarketWorld().."~"..place)
    if not sent then return nil,err end
    nextSend=GetTime()+lifetime
    Z.Changed()
    return true
end

-- All entries have the same lifetime. A bounded queue keeps expiration
-- proportional to the number that actually expired, even on a busy channel.
local world,faction
local fifo,seen,head,size
local snapshot
local function prune(now,w,f)
    if w~=world or f~=faction or not fifo then
        world,faction=w,f
        fifo,seen,head,size,snapshot={},{},1,0,nil
    end
    while size>0 and fifo[head].expires<=now do
        seen[fifo[head].key]=nil
        fifo[head],head,size,snapshot=nil,head%limit+1,size-1,nil
    end
end

function Z.ReceiveCall(body,addr,key)
    if type(body)~="string" or #body>71 or not Z.char or not key or key==Z.me
        or Z.char.blocks[key] then return end
    local f,w,place=body:match("^CALL~1~([AH])~([A-J])~([^~]+)$")
    if not known[place] or f~=Z.myFaction or w~=Z.MarketWorld() then return end
    local now=GetTime()
    prune(now,w,f)
    -- Repeated broadcasts cannot move the call or extend its expiry.
    if seen[key] or size>=limit then return end
    fifo[(head+size-1)%limit+1]={key=key,place=place,expires=now+lifetime}
    seen[key],size,snapshot=true,size+1,nil
    Z.NoteDemand(place,w..f)
    if Z.IsOpen() and (Z.ui.view=="drive" or Z.ui.view=="market" or Z.ui.view=="demand") then Z.Changed() end
    return true
end

function Z.DropCall(key)
    if not seen or not seen[key] then return end
    -- Keep the slot until its original expiry to preserve the cooldown.
    for _,entry in pairs(fifo) do
        if entry.key==key then entry.place=nil snapshot=nil return end
    end
end

-- Shared read-only counts. A new snapshot is built only on demand.
function Z.Calls()
    prune(GetTime(),Z.MarketWorld(),Z.myFaction)
    if not snapshot then
        snapshot={}
        for _,entry in pairs(fifo) do
            local place=entry.place
            if place then snapshot[place]=(snapshot[place] or 0)+1 end
        end
    end
    return snapshot
end
