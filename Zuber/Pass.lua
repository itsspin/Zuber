local _, Z = ...
local W, C = Z.ui, Z.ui.c
local text, pic, button = W.Text, W.Pic, W.Button
local unpack = unpack or table.unpack
local thresholds = {[0]=0, 3, 10, 25}
local accent = {[0]=C.mint, {1,.71,.47}, {.77,.88,1}, C.gold}
local panel, page, first = nil, 1, nil
local pageSize = 3

local function rider()
    local pass = Z.db.pass
    local count = pass and pass.count or 0
    return count, Z.Tier(count), pass and pass.history
end

function W.DrawPassButton()
    local _, level = rider()
    local b = W.passButton
    b.label:SetText(level == 0 and "Zuber Pass" or Z.tiers[level].." Pass")
    W.Paint(b, W.view == "pass", accent[level])
end

function W.PassPage(delta)
    if panel.showAlbum then return W.PassportPage(delta) end
    page = math.max(1, page+delta)
    W.Draw()
end

function W.ShowPass()
    local returning=panel and panel.showAlbum
    if panel then panel.showAlbum=nil end
    W.Show("pass")
    if returning then W.FadeIn(panel.body) end
end

local function historyRow(i)
    local row = W.Group(panel.body,24,376+62*(i-1),752,56)
    pic(row,"Surface",0,0,752,56,nil,"BACKGROUND")
    row.scene = pic(row,"Grove",10,7,61,42)
    row.dest = text(row,"",86,5,280,24,15,C.white,true)
    row.driver = text(row,"",86,28,280,21,13,C.muted)
    row.date = text(row,"",365,5,122,46,13,C.soft)
    row.price = text(row,"",483,5,111,46,14,C.gold,true,"RIGHT")
    row.stars = {}
    for j=1,5 do row.stars[j] = pic(row,"StarFill",620+(j-1)*22,18,19,19,C.gold) end
    row.unrated = text(row,"Unrated",617,5,116,46,13,C.muted,false,"CENTER")
    return row
end

function W.BuildPass(root)
    W.passButton = button(root,570,16,116,34,"Zuber Pass","StarFill",W.ShowPass)
    W.Tip(W.passButton,"Your stamps, rider tier, reviews and recent trips")
    panel = W.Group(root,0,0,800,616)
    W.pass = panel
    panel:HookScript("OnHide",function() panel.showAlbum=nil end)
    local body = W.Group(panel,0,0,800,616)
    panel.body = body
    panel.passport = button(body,303,83,147,34,"Passport","Pin",W.ShowPassport)
    W.Tip(panel.passport,"Collect travel stamps, discover titles and preview summon auras.")
    text(body,"Zuber Pass",27,79,262,40,28,C.white,true)
    text(body,"Bronze at 3 rides   /   Silver at 10   /   Gold at 25",28,123,449,30,14,C.soft)
    pic(body,"PassCard",24,180,752,140,nil,"BACKGROUND")
    panel.medal = pic(body,"Pass0",42,196,108,108)
    panel.tier = text(body,"",168,196,180,32,21,C.white,true)
    panel.total = text(body,"",168,231,319,23,14,C.soft)
    panel.meter=W.Meter(body,168,264,319,8)
    panel.fill=panel.meter.ink
    panel.progress = text(body,"",168,277,319,27,13,C.soft)
    panel.title = text(body,"",533,193,234,27,14,C.soft,true,"CENTER")
    panel.driverLabel = text(body,"Driver",552,224,82,26,14,C.soft)
    panel.riderLabel = text(body,"Rider",552,250,82,26,14,C.soft)
    panel.average = text(body,"",628,224,119,26,14,C.gold,true,"RIGHT")
    panel.asRider = text(body,"",628,250,119,26,14,C.mint,true,"RIGHT")
    panel.riderStars = W.ScoreBar(body,587,227,22,26)
    panel.received = text(body,"",540,279,220,24,12,C.muted,false,"CENTER")
    text(body,"Recent rides",26,333,205,31,17,C.white,true)
    text(body,"Stars you gave",171,333,162,31,13,C.muted)
    panel.prev = button(body,629,333,32,32,"","Prev",function() W.PassPage(-1) end,"Icon")
    panel.next = button(body,743,333,32,32,"","Next",function() W.PassPage(1) end,"Icon")
    panel.pages = text(body,"",661,333,82,32,13,C.soft,true,"CENTER")
    panel.empty = W.Group(body,24,376,752,180)
    pic(panel.empty,"Pin",358,23,36,36,C.mint)
    text(panel.empty,"No completed rides yet",0,69,752,29,17,C.white,true,"CENTER")
    text(panel.empty,"Your trips and the stars you give your drivers will appear here.",0,104,752,28,14,C.muted,false,"CENTER")
    panel.rows = {}
    for i=1,pageSize do panel.rows[i] = historyRow(i) end
end

local function showTrip(row, trip)
    local valid = type(trip)=="table" and type(trip.dest)=="string" and type(trip.name)=="string"
        and type(trip.price)=="number" and type(trip.at)=="number"
    row:SetShown(valid)
    if not valid or (row.trip==trip and row.given==trip.stars) then return end
    row.trip, row.given = trip, trip.stars
    local theme = Z.ThemeFor(trip.dest)
    row.scene:SetTexture(W.art..(theme and theme[1] or W.Scene(trip)))
    row.dest:SetText(trip.dest)
    row.driver:SetText(trip.name)
    row.date:SetText(date("%b %d",trip.at)..(trip.manual and "   Manual" or ""))
    row.price:SetText(Z.Cost(trip.price))
    local rated = type(trip.stars)=="number" and trip.stars>=1 and trip.stars<=5
    row.unrated:SetShown(not rated)
    for j, star in ipairs(row.stars) do
        star:SetShown(rated)
        if rated then star:SetVertexColor(unpack(j<=trip.stars and C.gold or C.dim)) end
    end
end

function W.DrawPass()
    panel.body:SetShown(not panel.showAlbum)
    if panel.album then panel.album:SetShown(not not panel.showAlbum) end
    if panel.showAlbum then return W.DrawPassport() end
    local n, level, history = rider()
    panel.tier:SetText(Z.tiers[level])
    panel.tier:SetTextColor(unpack(accent[level]))
    panel.medal:SetTexture(W.art.."Pass"..level)
    local title = W.PassportTitle()
    panel.total:SetText(n..(n==1 and " lifetime ride" or " lifetime rides")..(title and ("   /   "..title) or ""))
    local base, goal = thresholds[level], thresholds[level+1]
    local progress = goal and (n-base)/(goal-base) or 1
    W.Fill(panel.meter,progress,accent[level])
    local remaining = goal and goal-n
    panel.progress:SetText(goal and (remaining..(remaining==1 and " ride to " or " rides to ")..Z.tiers[level+1]) or "Highest tier reached")
    local driver=Z.Public(select(2,UnitClass("player")))=="WARLOCK"
    local avg,total=Z.Received("driver")
    local riderScore,nr=Z.Received("rider")
    panel.title:SetText(driver and "Ratings received" or "Your rider rating")
    panel.driverLabel:SetShown(driver)
    panel.riderLabel:SetShown(driver)
    panel.average:SetShown(driver)
    panel.riderStars:SetShown(not driver)
    if driver then
        panel.average:SetText(avg and Z.ScoreText(avg).." / 5" or "No reviews")
        W.At(panel.asRider,panel.body,628,250,119,26)
        panel.asRider:SetJustifyH("RIGHT")
    else
        total=0
        W.PaintScore(panel.riderStars,riderScore)
        W.At(panel.asRider,panel.body,540,252,220,26)
        panel.asRider:SetJustifyH("CENTER")
    end
    panel.asRider:SetText(riderScore and Z.ScoreText(riderScore).." / 5" or (driver and "No reviews" or "No reviews yet"))
    local number=total+nr
    panel.received:SetText(number>0 and (number..(number==1 and " review" or " reviews").." on this character")
        or (driver and "On this character" or "Drivers can rate you after a ride"))
    local size = history and #history or 0
    if history and first ~= history[1] then first, page = history[1], 1 end
    local pages = math.max(1,math.ceil(size/pageSize))
    page = math.min(page,pages)
    panel.prev:SetShown(pages>1)
    panel.next:SetShown(pages>1)
    panel.pages:SetShown(pages>1)
    panel.pages:SetText(page.."  /  "..pages)
    W.Enable(panel.prev,page>1)
    W.Enable(panel.next,page<pages)
    panel.empty:SetShown(size==0)
    for i, row in ipairs(panel.rows) do showTrip(row,history and history[(page-1)*pageSize+i]) end
    return "Lifetime rides include all characters. Ratings are per character."
end
