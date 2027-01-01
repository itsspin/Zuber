local _,Z=...
local W=Z.ui
local C,text,button,pic=W.c,W.Text,W.Button,W.Pic
local unpack=unpack or table.unpack
local names={"Classic","Catching a ride","Next stop","Why walk?","Express"}
local example={dest="Undercity"}
local panel

local function settings()
    local p=panel
    local slot=Z.db.shoutoutSlot
    local fixed=names[slot]
    p.toggle.label:SetText("Shoutouts "..W.SettingLabel("shoutouts"):lower())
    W.Paint(p.toggle,Z.db.shoutouts)
    W.Paint(p.shuffle,not fixed)
    W.Paint(p.only,slot==p.current)
    p.only.label:SetText(slot==p.current and "Only this line" or "Use this line")
    p.mode:SetText(fixed and "Using "..fixed or "Shuffle all five")
    for i,b in ipairs(p.items) do b.favorite:SetShown(slot==i) end
end

local function preview()
    local p=panel
    local i=p.current
    local value=p.input:GetText()
    local clean,why=Z.CheckShoutout(value)
    local dirty=value~=Z.ShoutoutText(i)
    p.drafts[i]=dirty and value or nil
    p.items[i].dot:SetShown(dirty)
    p.state:SetText(not clean and "Check message" or dirty and "Unsaved" or "Saved")
    p.state:SetTextColor(unpack(dirty and C.gold or C.mint))
    p.preview:SetTextColor(unpack(clean and C.white or C.red))
    p.preview:SetText(clean and Z.ShoutoutLine(clean,example) or why)
    W.Enable(p.save,clean and dirty)
    W.Enable(p.undo,dirty)
    W.Enable(p.reset,value~=Z.shoutoutDefaults[i])
    W.Enable(p.only,not dirty)
end

local function selectLine(i)
    local p=panel
    p.input:ClearFocus()
    if p.current then W.Paint(p.items[p.current],false) end
    p.current=i
    W.Paint(p.items[i],true)
    p.title:SetText(names[i])
    p.input:SetText(p.drafts[i] or Z.ShoutoutText(i))
    p.input:SetCursorPosition(0)
    preview()
    settings()
end

local function save()
    local p=panel
    local ok,why=Z.SaveShoutout(p.current,p.input:GetText())
    if not ok then return W.Alert(why) end
    p.drafts[p.current]=nil
    selectLine(p.current)
    W.Alert("Shoutout saved for this account.")
end

local function choose(slot)
    Z.db.shoutoutSlot=slot
    W.CloseShoutout()
    settings()
end

function W.BuildShoutouts(root)
    local p=W.Group(root,0,0,800,616)
    p:Hide()
    panel,W.shoutouts=p,p
    p.items,p.drafts={},{}
    text(p,"Shoutouts",27,79,185,40,28,C.white,true)
    p.back=button(p,216,83,105,34,"Back","Prev",function() W.Show("settings") end)
    p.toggle=button(p,332,83,178,34,"Shoutouts off","Message",function()
        W.ChangeSetting("shoutouts")
        settings()
        W.Draw()
    end)
    W.Tip(p.toggle,"Offer a /say button during your next matching summon. Only a click posts to nearby players.")
    text(p,"Only Say nearby posts a message. Your summon stays open.",28,121,520,26,14,C.soft)
    pic(p,"Sheet",24,157,211,408,nil,"BACKGROUND")
    text(p,"YOUR LINES",43,173,167,24,12,C.muted,true)
    for i,name in ipairs(names) do
        local b=button(p,34,206+42*(i-1),191,38,name,nil,function() selectLine(i) end,"Clear",13)
        b.dot=pic(b,"Dot",174,16,6,6,C.gold)
        b.favorite=pic(b,"StarFill",9,12,14,14,C.gold)
        b.dot:Hide()
        p.items[i]=b
    end
    p.mode=text(p,"",33,419,193,25,12,C.mint,true,"CENTER")
    p.shuffle=button(p,42,453,175,37,"Shuffle","Sort",function() choose(nil) end)
    W.Tip(p.shuffle,"Pick a random saved line on each summon. Avoid repeating the previous line.")
    p.only=button(p,42,500,175,37,"Use this line","Star",function() choose(p.current) end)
    W.Tip(p.only,"Always show the selected line. Save any edits first.")

    pic(p,"Sheet",246,157,530,408,nil,"BACKGROUND")
    p.title=text(p,"",268,173,318,32,20,C.white,true)
    p.state=text(p,"",601,173,149,32,12,C.mint,true,"RIGHT")
    text(p,"Edit your message",269,206,440,22,13,C.soft)
    p.input=W.Input(p,266,234,490,"Write your shoutout",150)
    p.input:HookScript("OnTextChanged",preview)
    p.input:SetScript("OnEnterPressed",save)
    p.insert=button(p,268,285,125,33,"Add {stop}","Pin",function()
        p.input:SetFocus()
        p.input:Insert("{stop}")
    end)
    W.Tip(p.insert,"Use your booked destination or confirmed entrance. Unknown locations appear as a mystery stop.")
    p.cooldown=text(p,"",401,285,348,33,12,C.muted,false,"RIGHT")
    pic(p,"Surface",266,333,490,149,nil,"BACKGROUND")
    pic(p,"StampBlight",284,349,60,41)
    text(p,"Private preview",358,347,220,24,14,C.white,true)
    text(p,"Undercity",358,369,218,23,13,C.soft)
    text(p,"/say",622,351,109,32,14,C.mint,true,"RIGHT")
    p.preview=text(p,"",285,398,450,69,15,C.white)
    p.preview:SetWordWrap(true)
    p.preview:SetNonSpaceWrap(true)
    p.reset=button(p,266,503,124,39,"Default","Refresh",function()
        p.input:SetText(Z.shoutoutDefaults[p.current])
    end)
    W.Tip(p.reset,"Restore the original text for this line. Save to apply it.")
    p.undo=button(p,400,503,103,39,"Undo",nil,function()
        p.drafts[p.current]=nil
        selectLine(p.current)
    end)
    p.save=button(p,576,503,180,39,"Save message","Check",save,"Primary",13)
    p:HookScript("OnHide",function() p.input:ClearFocus() end)
    p:HookScript("OnShow",settings)
    selectLine(names[Z.db.shoutoutSlot] and Z.db.shoutoutSlot or 1)
end

function W.DrawShoutouts()
    local left=Z.ShoutoutCooldown()
    panel.cooldown:SetText(left>0 and ("Available in "..math.ceil(left/60).." min") or "One shoutout every 15 minutes")
    return next(panel.drafts) and "Gold dots mark unsaved edits. Save each message before reloading."
        or "Accept normally to skip the shoutout. Unavailable in combat and instances."
end
