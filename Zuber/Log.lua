local _, Z = ...
local W,C=Z.ui,Z.ui.c
local text,pic,button=W.Text,W.Pic,W.Button
local unpack=unpack or table.unpack
local panel,list,detail
local page,filter,selected,hover,ask,asked=1,1
local titles={"Recent","To rate","Blocked"}

local function view(mode,entry)
    if mode then filter,page=mode,1 end
    selected,hover,ask=entry,nil,nil
    W.Draw()
    W.FadeIn(entry and detail or list)
end

function W.OpenLog()
    page,filter,selected,hover,ask=1,1,nil,nil,nil
    W.Show("log")
end

function W.LogPage(delta)
    if selected then return end
    page=math.max(1,page+delta)
    W.Draw()
end

local function resolve(e,action)
    if action~="undo" then
        if ask~=action or GetTime()-asked>6 then
            ask,asked=action,GetTime()
            W.Alert(action=="block" and "Confirm only if the rider left without paying the fare."
                or "Confirm only if you received the fare. This won't add to verified earnings.")
            return W.Draw()
        elseif GetTime()-asked<.4 then return end
    end
    ask=nil
    local ok,err=Z.ResolveFare(e,action)
    if not ok then W.Alert(err or "This entry has changed. Check the log.")
    else W.Alert(action=="block" and "Rider blocked. You can undo this in the Blocked tab."
        or action=="manual" and "Fare marked paid manually." or "Entry updated.") end
    W.Draw()
end

local function makeRow(i)
    local f=W.Group(list,24,226+(i-1)*68,752,62)
    pic(f,"Surface",0,0,752,62,nil,"BACKGROUND")
    f.scene=pic(f,"Grove",10,9,64,44)
    f.name=text(f,"",88,7,222,24,15,C.white,true)
    f.route=text(f,"",88,31,222,22,12,C.muted)
    f.price=text(f,"",317,7,139,24,14,C.gold,true)
    f.status=text(f,"",317,31,147,22,12,C.mint)
    f.stars={}
    for j=1,5 do f.stars[j]=pic(f,"StarFill",467+(j-1)*21,22,18,18,C.gold) end
    f.when=text(f,"",455,15,128,32,13,C.muted,false,"CENTER")
    f.open=button(f,591,14,144,34,"Rate rider",nil,function()
        if filter==3 then resolve(f.entry,"undo") else view(nil,f.entry) end
    end)
    return f
end

local function paint(n)
    for i,b in ipairs(detail.stars) do
        b.icon:SetTexture(W.art..(i<=n and "StarFill" or "Star"))
        W.Paint(b,false,i<=n and C.gold or C.muted)
    end
end

local function buildDetail()
    detail=W.Group(panel,24,183,752,375)
    panel.detail=detail
    pic(detail,"Sheet",0,0,752,375,nil,"BACKGROUND")
    detail.scene=pic(detail,"Grove",26,23,92,64)
    detail.name=text(detail,"",138,24,366,29,19,C.white,true)
    detail.route=text(detail,"",138,55,366,25,13,C.soft)
    detail.price=text(detail,"",509,24,215,29,18,C.gold,true,"RIGHT")
    detail.status=text(detail,"",509,55,215,25,13,C.mint,false,"RIGHT")
    detail.note=text(detail,"",27,99,698,26,14,C.soft,false,"CENTER")
    detail.paid=button(detail,207,137,151,35,"Mark paid",nil,function()
        resolve(selected,selected.status=="manual" and "undo" or "manual")
    end)
    detail.block=button(detail,371,137,173,35,"Unpaid & block",nil,function()
        resolve(selected,selected.status=="unpaid" and "undo" or "block")
    end)
    W.Tip(detail.block,"Blocks only this character's future requests to you. Tips are optional.")
    text(detail,"How was this rider?",0,186,752,28,16,C.white,true,"CENTER")
    detail.stars={}
    for i=1,5 do
        local n=i
        local b=button(detail,238+(n-1)*56,222,52,48,"","Star",function()
            if Z.RateRider(selected,n) then
                hover=nil
                W.Alert(selected.sent and "Rating sent to this rider." or "Rating saved on this character.")
                W.Draw()
            end
        end,"Clear")
        b.icon:ClearAllPoints()
        W.At(b.icon,b,9,7,34,34)
        b:HookScript("OnEnter",function() if selected and not selected.stars then hover=n paint(n) end end)
        b:HookScript("OnLeave",function() hover=nil paint(selected and selected.stars or 0) end)
        detail.stars[i]=b
    end
    detail.caption=text(detail,"",22,275,708,21,12,C.muted,false,"CENTER")
    detail.back=button(detail,26,309,127,39,"Ride log","Prev",function() view() end)
    detail.retry=button(detail,558,309,166,39,"Retry rating",nil,function()
        W.Alert(Z.SendRiderRating(selected) and "Rating sent to this rider." or "Rating still saved locally. Try again shortly.")
        W.Draw()
    end,"Primary",13)
end

function W.BuildLog(root)
    panel=W.Group(root,0,0,800,616)
    W.log=panel
    text(panel,"Ride log",27,79,230,40,28,C.white,true)
    panel.back=button(panel,274,83,160,34,"Back to Drive","Prev",function() W.Show("drive") end)
    panel.stats=text(panel,"",28,123,476,30,14,C.soft)
    list=W.Group(panel,0,0,800,616)
    panel.list=list
    list.filters={}
    for i,label in ipairs(titles) do
        local index=i
        list.filters[i]=button(list,24+(i-1)*139,182,128,34,label,nil,function() view(index) end)
    end
    list.prev=button(list,629,182,32,32,"","Prev",function() W.LogPage(-1) end,"Icon")
    list.next=button(list,743,182,32,32,"","Next",function() W.LogPage(1) end,"Icon")
    list.pages=text(list,"",661,182,82,32,13,C.soft,true,"CENTER")
    list.empty=W.Group(list,24,228,752,334)
    pic(list.empty,"Sheet",0,0,752,334,nil,"BACKGROUND")
    pic(list.empty,"Clock",351,89,50,50,C.mint)
    list.empty.title=text(list.empty,"",0,158,752,32,18,C.white,true,"CENTER")
    list.empty.note=text(list.empty,"",0,197,752,28,14,C.soft,false,"CENTER")
    list.rows={}
    for i=1,5 do list.rows[i]=makeRow(i) end
    buildDetail()
end

local function fare(f,e)
    local tip=e.amount and e.amount-e.price or 0
    local status=e.amount==0 and "Free ride" or e.amount and (tip>0 and ("Tip  +"..Z.Cost(tip)) or "Paid in full")
        or e.status=="manual" and "Paid manually" or e.status=="unpaid" and "Blocked" or "Unconfirmed"
    f.status:SetText(status)
    f.status:SetTextColor(unpack(e.amount and C.mint or e.status=="unpaid" and C.red
        or e.status=="manual" and C.lilac or C.gold))
    f.price:SetText(Z.Cost(e.amount or e.price))
    f.scene:SetTexture(W.art..W.Scene(e))
    f.name:SetText(e.name)
    f.route:SetText(e.dest)
end

local function drawDetail(e)
    fare(detail,e)
    local unresolved=not e.amount and e.status~="manual"
    local blocked=e.status=="unpaid"
    local waiting=ask and GetTime()-asked<=6
    detail.note:SetText(e.amount==0 and "Free ride. No payment needed." or e.amount and ("Trade confirmed. Agreed fare  "..Z.Cost(e.price)..". Tips are optional.")
        or e.status=="manual" and "You marked this fare paid. Verified earnings stay unchanged."
        or blocked and "Blocked on this character. You can undo this or mark a late payment."
        or "No confirmed payment. Check your gold and contact the rider before blocking.")
    detail.paid:SetShown(not e.amount)
    detail.paid.label:SetText(e.status=="manual" and "Undo paid" or waiting and ask=="manual" and "Confirm paid" or "Mark paid")
    detail.block:SetShown(unresolved)
    detail.block.label:SetText(blocked and "Unblock" or waiting and ask=="block" and "Confirm block" or "Unpaid & block")
    W.Paint(detail.block,false,blocked and C.mint or C.red)
    paint(e.stars or hover or 0)
    local age=GetServerTime()-e.at
    local direct=e.reviews and age>=0 and age<=900
    local retry=e.stars and not e.sent and direct
    detail.caption:SetText(e.sent and "Rating sent to the rider" or retry and "Saved here. Delivery failed. Retry to send the same rating."
        or e.stars and "Rating saved on this character"
        or direct and "Click a star to send your rating privately to this rider." or "Click a star to save a private rating on this character.")
    detail.retry:SetShown(not not retry)
    return "Scores below 3 out of 5 require manual acceptance next time."
end

function W.DrawLog()
    local c=Z.char
    local st=c.earnings
    panel.stats:SetText(st.count.." verified   /   "..(st.total>0 and Z.Cost(st.total) or "0g").." earned   /   "..(st.tips>0 and Z.Cost(st.tips) or "0g").." tips")
    list:SetShown(not selected)
    detail:SetShown(selected~=nil)
    if selected then return drawDetail(selected) end
    local items={}
    if filter==3 then
        for _,b in pairs(c.blocks) do items[#items+1]=b end
        table.sort(items,function(a,b) return a.serial>b.serial end)
    else
        for _,e in ipairs(c.fares) do
            if filter==1 or not e.stars then items[#items+1]=e end
        end
    end
    for i,b in ipairs(list.filters) do W.Paint(b,i==filter) end
    local pages=math.max(1,math.ceil(#items/5))
    page=math.min(pages,page)
    list.pages:SetText(page.."  /  "..pages)
    list.pages:SetShown(pages>1)
    list.prev:SetShown(pages>1)
    list.next:SetShown(pages>1)
    W.Enable(list.prev,page>1)
    W.Enable(list.next,page<pages)
    list.empty:SetShown(#items==0)
    list.empty.title:SetText(filter==3 and "No blocked riders" or filter==2 and "All caught up" or "No arrivals yet")
    list.empty.note:SetText(filter==3 and "Blocks are private and can be undone here." or "Your riders appear here after a trade or a finished arrival.")
    for i,f in ipairs(list.rows) do
        local e=items[(page-1)*5+i]
        f.entry=e
        f:SetShown(e~=nil)
        if e then
            fare(f,e)
            f.when:SetShown(not e.stars)
            f.when:SetText(date("%b %d",e.at))
            for j,star in ipairs(f.stars) do
                star:SetShown(e.stars~=nil)
                if e.stars then star:SetVertexColor(unpack(j<=e.stars and C.gold or C.dim)) end
            end
            f.open.label:SetText(filter==3 and "Unblock" or not e.status and "Review fare"
                or e.stars and "Details" or "Rate rider")
            W.Paint(f.open,false,not e.status and C.gold or C.mint)
        end
    end
    return filter==3 and "Only this character declines blocked riders. Unblock to allow new requests."
        or "Latest 40 arrivals. Earnings include tips from confirmed trades."
end
