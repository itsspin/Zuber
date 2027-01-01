local _,Z=...
local W=Z.ui
local C,text,button,pic=W.c,W.Text,W.Button,W.Pic
local unpack=unpack or table.unpack
local names={"Classic","Catching a ride","Next stop","Why walk?","Express"}
local example={dest="Undercity"}
local panel

function W.ShowShoutCopy(line)
    local f=W.shoutCopy
    if not f then
        f=CreateFrame("Frame",nil,UIParent)
        W.shoutCopy=f
        f:SetFrameStrata("DIALOG")
        f:SetPoint("TOP",UIParent,"TOP",0,-8)
        f:SetSize(444,106)
        pic(f,"Surface",0,0,444,106,nil,"BACKGROUND")
        text(f,"Copy the /say line",18,7,370,24,15,C.mint,true)
        text(f,"Select and copy, then paste in WoW chat and press Enter.",18,30,408,19,12,C.soft)
        f.close=button(f,398,7,32,32,"","X",function() f:Hide() end,"Clear")
        f.input=W.Input(f,14,52,416,"",255)
        f.input:SetScript("OnEscapePressed",function() f:Hide() end)
        f.input:SetScript("OnEnterPressed",function() f:Hide() end)
        f.input:HookScript("OnEditFocusGained",function(self) self:HighlightText() end)
    end
    f:SetScale(math.min(W.ReadingScale(),(UIParent:GetWidth()-16)/444,1.1))
    f.input:SetText(line)
    f:Show()
    f.input:HighlightText()
end

local function reviewBar(t)
    local bar=W.Group(t,52,418,696,54)
    t.shoutPreview=bar
    pic(bar,"SpotActive",0,0,696,54,nil,"BACKGROUND")
    pic(bar,"Message",14,18,18,18,C.mint)
    text(bar,"/say",40,6,44,42,13,C.mint,true)
    bar.line=text(bar,"",88,5,482,44,13,C.white)
    bar.line:SetWordWrap(true)
    bar.line:SetNonSpaceWrap(true)
    bar.skip=button(bar,580,10,102,34,"Skip",nil,function()
        if not bar.token or bar.token.quote~=W.quote or not bar:IsVisible() then return end
        bar.token.skip=not bar.token.skip
        W.Draw()
    end)
    W.Tip(bar.skip,"Skip the public message for this request only. Your whisper settings stay the same.")
    bar:Hide()
    return bar
end

local function move(t,field,y)
    field:ClearAllPoints()
    field:SetPoint("TOPLEFT",t,"TOPLEFT",54,-y)
end

function W.DrawRequestShoutout(t,quote)
    local active=not not (quote and Z.ShoutoutMode()=="request")
    local bar=t.shoutPreview or (active and reviewBar(t))
    t.book.shout=nil
    if not bar then return end
    if active~=bar:IsShown() then
        move(t,t.detail,active and 291 or 301)
        move(t,t.location,active and 315 or 333)
        move(t,t.info,active and 340 or 372)
        move(t,t.safety,active and 390 or 429)
        bar:SetShown(active)
    end
    if not active then return end
    local token=Z.RequestShoutout(quote,bar.token)
    bar.token=token
    local blocked=Z.ShoutoutBlock()
    bar.skip:SetShown(not blocked)
    bar.skip.label:SetText(token.skip and "Include" or "Skip")
    local note=blocked or token.skip and "Skipped for this ride"
    bar.line:SetTextColor(unpack(note and C.muted or C.white))
    local value=note or token.line
    if bar.line:GetText()~=value then
        bar.line:SetFont(W.art.."Vera.ttf",13,"")
        bar.line:SetText(value)
        if bar.line.IsTruncated and bar.line:IsTruncated() then
            bar.line:SetFont(W.art.."Vera.ttf",11,"")
        end
    end
    if not note then
        t.book.shout=token
        return token
    end
end

local function settings()
    local p=panel
    local slot=Z.db.shoutoutSlot
    local fixed=names[slot]
    local mode=Z.ShoutoutMode()
    p.activeMode=mode
    W.Paint(p.off,mode=="off")
    W.Paint(p.manual,mode=="manual")
    W.Paint(p.request,mode=="request")
    p.description:SetText(mode=="request" and "Send request also tries /say. Skip it on any ride."
        or mode=="manual" and "Click Say nearby, then press Enter in chat to send."
        or "Choose Manual or On request to enable /say for this character.")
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
    text(p,"Shoutouts",27,79,174,40,28,C.white,true)
    p.back=button(p,204,83,84,34,"Back","Prev",function() W.Show("settings") end)
    local function option(key,x,width,caption,tip)
        p[key]=button(p,x,83,width,34,caption,nil,function()
            Z.SetShoutoutMode(key)
            settings()
            W.Draw()
        end)
        W.Tip(p[key],tip)
    end
    option("off",298,56,"Off","Disable nearby messages for this character.")
    option("manual",359,83,"Manual","Use Say nearby at summon time, then Enter to send your draft. Esc cancels.")
    option("request",447,111,"On request","Post the preview to nearby players when you click Send request. You can skip any ride.")
    p.description=text(p,"",28,121,540,26,14,C.soft)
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
    local mode=Z.ShoutoutMode()
    if panel.activeMode~=mode then settings() end
    local reason=mode=="off" and "Off on this character" or Z.ShoutoutBlock()
    panel.cooldown:SetText(reason or "Ready   /   One every 15 minutes")
    panel.cooldown:SetTextColor(unpack(reason and C.gold or C.mint))
    return next(panel.drafts) and "Gold dots mark unsaved edits. Save each message before reloading."
        or "Modes apply to this character. Saved lines and the 15-minute cooldown are shared."
end
