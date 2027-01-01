local _,Z=...
-- These are visible chat messages only. Never substitute text in an addon
-- packet, take the recipient from a template, or send a crew draft for them.
local prefix="[Zuber] "
local templates={
    request={"Ride request","Sent after a successful booking.",
        "Hello! May I have a summon to {stop} for {fare}, please?"},
    thanks={"Thank you","Sent when you rate your driver.",
        "Thank you for the summon. Safe travels!"},
    ask={"Ask first","Ask about a ride before you book.",
        "Hello! Are you available for a summon to {stop} for {fare}?"},
    door={"Entrance","Check a drop-off at a specific entrance.",
        "Hello! Is your summon at the {stop}?"},
    invite={"Missing invite","Ask about an overdue group invite.",
        "Hi! I haven't seen an invite yet. Could you check, please?"},
    queue={"Queue check","Check in while waiting in the group.",
        "Hi! I'm in the group. Could you check my place in line?"},
    retry={"Retry ritual","Ask for another ritual if the prompt never came.",
        "Hi! I missed the prompt. Could you try the ritual again?"},
    rider={"To a rider","From your driver queue or Studio.",
        "Hi {name}! Are you ready for your summon to {stop}?"},
    clicker={"To a clicker","From Find clickers or your crew pay list.",
        "Hi {name}! Can we confirm our meeting spot and split?"},
    warlock={"To a Warlock","From Volunteer, My shift or your crew pay list.",
        "Hi {name}! Where should we meet and how is pay split?"},
}
Z.whisperTemplates=templates
Z.thankLine=prefix..templates.thanks[3]
local crew={clicker=true,warlock=true}

function Z.AutoWhisper(id)
    local only=Z.db.whisperOnly
    return not Z.db.whispersOff and (only~="request" and only~="thanks" or only==id)
end

function Z.ToggleAutoWhisper(id)
    local other=id=="request" and "thanks" or "request"
    local a,b=Z.AutoWhisper(id),Z.AutoWhisper(other)
    Z.db.whispersOff=a and not b or nil
    Z.db.whisperOnly=a and b and other or not a and not b and id or nil
end

function Z.WhisperToken(id,key)
    return key=="name" or not crew[id] and (key=="stop" or key=="fare")
end

-- Bound the expanded message in bytes, including the tag, even for a longer
-- name or destination than the preview. Reject edit-box markup and newlines.
local budget={name=40,stop=60,fare=14}
function Z.CheckWhisper(id,value)
    if not templates[id] or type(value)~="string" or #value>512 or value:find("[%c|]") then
        return nil,"Use one line of plain text without chat links or formatting."
    end
    value=Z.Trim(value:gsub("^%s*%[Zuber%]%s*",""))
    if value=="" then return nil,"Write a message or restore the default." end
    if value:sub(1,1)=="/" then return nil,"Enter just the message. Zuber chooses the recipient." end
    local size,invalid=#prefix,false
    local literal=value:gsub("{(%a+)}",function(key)
        if not Z.WhisperToken(id,key) then invalid=true else size=size+budget[key] end
        return ""
    end)
    if invalid or literal:find("[{}]") then return nil,"Use the fields shown below the message." end
    if size+#literal>210 then return nil,"Shorten the message to leave room for names and details." end
    return value
end

function Z.WhisperText(id)
    local saved=Z.db.whisperText
    return type(saved)=="table" and saved[id] and Z.CheckWhisper(id,saved[id]) or templates[id][3]
end

function Z.SaveWhisper(id,value)
    local clean,why=Z.CheckWhisper(id,value)
    if not clean then return nil,why end
    local db=Z.db
    if type(db.whisperText)~="table" then db.whisperText={} end
    db.whisperText[id]=clean~=templates[id][3] and clean or nil
    return true
end

-- Only local guide names may be echoed. Custom listings can contain arbitrary
-- text. Resolve fields on use so a lower agreed price reaches the receipt.
function Z.WhisperLine(id,d,price,preview)
    local body=preview and Z.CheckWhisper(id,preview) or Z.WhisperText(id)
    price=price or d.price
    if (id=="request" or id=="ask") and price==0 and body==templates[id][3] then
        body=body:gsub(" for {fare}","")
    end
    if not body:find("{",1,true) then return prefix..body end
    local line=body:gsub("{(%a+)}",function(key)
        if key=="name" then
            local name=Z.Public(d.name or d.addr)
            local first=type(name)=="string" and Z.Name(name):match("^([%a\128-\255']+)")
            return first and #first<=budget.name and first or "there"
        elseif key=="fare" then
            return Z.Cost(price or 0)
        end
        local place,_,category=Z.PlaceInfo(d.dest)
        if category=="Other" then return id=="rider" and "our spot" or "your spot" end
        if Z.doors[place] and (d.door or Z.AtDoor(place,d.dest)) then return Z.doors[place].label end
        return place
    end)
    return prefix..line
end

function Z.RequestLine(d,manual)
    return Z.WhisperLine(manual and "ask" or "request",d)
end
