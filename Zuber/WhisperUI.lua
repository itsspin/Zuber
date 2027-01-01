local _,Z=...
local W=Z.ui
local C,text,button,pic=W.c,W.Text,W.Button,W.Pic
local panel
local groups={
    {"AUTOMATIC","request","thanks"},
    {"RIDE DRAFTS","ask","door","invite","queue","retry"},
    {"DRIVER & CREW","rider","clicker","warlock"},
}
local example={name="Hazel Shade",dest="Undercity",price=15000}
local entrance={name="Hazel Shade",dest="Blackrock Depths",door=true,price=15000}
local function preview()
    local p=panel
    local id=p.current
    local value=p.input:GetText()
    local clean,why=Z.CheckWhisper(id,value)
    local dirty=value~=Z.WhisperText(id)
    p.drafts[id]=dirty and value or nil
    p.items[id].dot:SetShown(dirty)
    W.Enable(p.save,clean and dirty)
    W.Enable(p.undo,dirty)
    W.Enable(p.reset,value~=Z.whisperTemplates[id][3])
    p.preview:SetTextColor(unpack(clean and C.white or C.red))
    p.preview:SetText(clean and Z.WhisperLine(id,id=="door" and entrance or example,nil,clean) or why)
    p.state:SetText(not clean and "Check message" or dirty and "Unsaved" or "Saved")
    p.state:SetTextColor(unpack(dirty and C.gold or C.mint))
end

local function delivery()
    local p=panel
    local id=p.current
    local auto=id=="request" or id=="thanks"
    p.toggle:SetShown(auto)
    p.manual:SetShown(not auto)
    if auto then
        local on=Z.AutoWhisper(id)
        p.toggle.label:SetText(on and "Auto on" or "Auto off")
        W.Paint(p.toggle,on)
    end
end

local function selectMessage(id)
    local p=panel
    p.input:ClearFocus()
    if p.current then W.Paint(p.items[p.current],false) end
    p.current=id
    W.Paint(p.items[id],true)
    local info=Z.whisperTemplates[id]
    p.title:SetText(info[1])
    p.hint:SetText(info[2])
    for key,b in pairs(p.fields) do b:SetShown(Z.WhisperToken(id,key)) end
    delivery()
    p.input:SetText(p.drafts[id] or Z.WhisperText(id))
    if p.input.SetCursorPosition then p.input:SetCursorPosition(0) end
    preview()
end

local function save()
    local p=panel
    local ok,why=Z.SaveWhisper(p.current,p.input:GetText())
    if not ok then return W.Alert(why) end
    p.drafts[p.current]=nil
    selectMessage(p.current)
    W.Alert("Message saved for this account.")
end

local function insert(self)
    local edit=panel.input
    edit:SetFocus()
    edit:Insert(self.label:GetText())
end

function W.BuildWhispers(root)
    local p=W.Group(root,0,0,800,616)
    p:Hide()
    p.items,p.fields,p.drafts={},{},{}
    panel,W.whispers=p,p
    text(p,"Whispers",27,79,187,40,28,C.white,true)
    p.back=button(p,211,83,114,34,"Back","Prev",function() W.Show("settings") end)
    text(p,"Zuber adds the [Zuber] tag. Previews stay private.",28,121,512,26,14,C.soft)
    pic(p,"Sheet",24,157,211,408,nil,"BACKGROUND")
    local y=164
    for _,group in ipairs(groups) do
        text(p,group[1],44,y,177,22,11,C.muted,true)
        y=y+23
        for i=2,#group do
            local id=group[i]
            local b=button(p,33,y,193,30,Z.whisperTemplates[id][1],nil,function() selectMessage(id) end,"Clear",13)
            b.dot=pic(b,"Dot",173,12,6,6,C.gold)
            b.dot:Hide()
            p.items[id]=b
            y=y+31
        end
        y=y+4
    end
    pic(p,"Sheet",246,157,530,408,nil,"BACKGROUND")
    p.title=text(p,"",268,171,309,32,20,C.white,true)
    p.hint=text(p,"",268,204,486,24,13,C.soft)
    p.manual=text(p,"Draft only",604,173,148,30,13,C.lilac,true,"RIGHT")
    p.toggle=button(p,623,171,130,32,"Auto on","Message",function()
        Z.ToggleAutoWhisper(p.current)
        delivery()
    end)
    W.Tip(p.toggle,"Turn automatic sending on or off for this message. This takes effect immediately.")
    p.input=W.Input(p,266,237,490,"Write a message",240)
    p.input:HookScript("OnTextChanged",preview)
    p.input:SetScript("OnEnterPressed",save)
    text(p,"Insert",270,286,60,32,13,C.muted)
    for i,key in ipairs({"name","stop","fare"}) do
        local b=button(p,328+(i-1)*93,287,86,31,"{"..key.."}",nil,insert)
        p.fields[key]=b
        W.Tip(b,key=="name" and "The recipient's first name." or key=="stop" and
            "The destination or entrance. Custom stops use a neutral description." or "The fare for this ride, before tips.")
    end
    p.state=text(p,"",611,286,139,32,12,C.mint,true,"RIGHT")
    pic(p,"Surface",266,334,490,148,nil,"BACKGROUND")
    pic(p,"Message",285,352,17,17,C.mint)
    text(p,"PREVIEW",311,347,120,26,12,C.mint,true)
    text(p,"To Hazel Shade",492,347,243,26,13,C.muted,false,"RIGHT")
    p.preview=text(p,"",285,382,450,89,14,C.white)
    p.preview:SetWordWrap(true)
    p.preview:SetJustifyV("TOP")
    p.reset=button(p,266,503,124,39,"Default","Refresh",function()
        p.input:SetText(Z.whisperTemplates[p.current][3])
    end)
    W.Tip(p.reset,"Load the original wording. Save the message to apply it.")
    p.undo=button(p,400,503,103,39,"Undo",nil,function()
        p.drafts[p.current]=nil
        selectMessage(p.current)
    end)
    W.Tip(p.undo,"Discard edits to this message and restore the saved wording.")
    p.save=button(p,576,503,180,39,"Save message","Check",save,"Primary",13)
    p:HookScript("OnHide",function() p.input:ClearFocus() end)
    selectMessage("request")
end

function W.DrawWhispers()
    -- The normal window clock must never replace a draft or move the cursor.
    delivery()
    return next(panel.drafts) and "Gold dots mark unsaved edits. Save each message before reloading."
        or "Automatic messages send once. Drafts open in chat for you to review and send."
end
