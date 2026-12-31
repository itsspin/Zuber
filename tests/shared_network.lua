-- Synthetic Wyft 1.0.3 compatibility fixture. Its public protocol reports
-- 2.9.31, which is not a unique client identifier. No other addon is loaded.
local M=dofile("tests/Client.lua")
M.faction,M.realm="Horde","CAMWOW US1 Realm 1 PvE"
local Z=M.load()
M.login()
M.advance(15)
local first,second="WuberRideH","WuberLiftH"
assert(M.channels[first] and M.channels[second] and M.channels.ZuberH)
assert(Z.World()=="F" and not next(M.sent))
Z.ui.Show("find")

local driver="Bramble Lantern"
local function deliver(body,channel)
    local id=channel and assert(M.channels[channel])
    M.event("CHAT_MSG_ADDON","WUBER",body,channel and "CHANNEL" or "WHISPER",driver,nil,nil,id,channel)
end

local queried=false
for _,p in ipairs(M.sent) do
    if p.prefix=="WUBER" and p.distribution=="CHANNEL" and p.target==M.channels[first] then
        local kind,f=Z.Decode(p.text)
        assert(kind=="Q" and f[7]=="Zuber-"..Z.VERSION and f[8]:match("^%w%w%w%w$") and f[9]=="F7001")
        queried=true
    end
end
assert(queried,"the shared query must still run with a native channel available")

-- Encode this fixture independently of the addon's encoder. The wire code
-- for Undercity must survive a round trip through the human-readable quote.
local function offer(sequence,price,claim)
    local f={"#01","1458","474","523",price,"Lantern Travel","open","3","2","H",
        "2.9.31","","0","","CAMWOW US1 Realm 1 PvE","1"}
    for i=17,35 do f[i]="" end
    f[21],f[26],f[27],f[28]="24",sequence,"1","1"
    f[29],f[32]=claim:sub(1,1),claim
    f[35]="P1002bISatin Pebble@#01"
    return "D~1~"..table.concat(f,"~")
end

local reply=offer("6200010","12500","F7001")
deliver(reply)
M.advance(.3)
local d=assert(Z.rows["bramble lantern"])
assert(d.dest=="Undercity" and d.wire=="#01" and d.world=="F" and d.sameServer)
assert(d.price==12500 and d.queue==1 and d.avg==24 and d.directAt and not d.native)
assert(Z.net.directAds==1 and Z.Visible(d) and Z.Available(d))

deliver(reply,first)
deliver(offer("6200009","9900","F7001"),second)
assert(Z.rows[d.key]==d and Z.net.publicAds==0,"duplicate and older copies must not rewrite the quote")
local update=offer("6200011","13000","F7001")
deliver(update,second)
deliver(update,first)
M.advance(.3)
local current=Z.rows[d.key]
assert(Z.net.publicAds==1 and current.price==13000 and not current.native)
assert(select(2,Z.List())==1 and Z.ui.rows[1].d==current and not Z.ui.rows[2].d)
assert(not Z.rows["satin pebble"] and not Z.ride and #M.chat==0)

Z.ui.rows[1].book:Click()
Z.ui.trip.book:Click()
local trip=assert(Z.ride)
local requests=0
for _,p in ipairs(M.sent) do
    local kind,f=Z.Decode(p.text)
    if kind=="R" then
        requests=requests+1
        assert(p.prefix=="WUBER" and p.distribution=="WHISPER" and p.target==driver)
        assert(f[1]==trip.id and f[2]=="#01" and f[3]=="13000")
    end
end
assert(requests==1,"book a single seat using the shared protocol")
local accepted="A~1~"..trip.id.."~13000~12"
deliver(accepted,first)
assert(trip.state=="requesting","a public message cannot accept a private booking")
deliver(accepted)
assert(trip.state=="accepted" and trip.price==13000 and trip.eta==12)
print("Passed shared 2.9.31 discovery, first-hand updates, deduplication, private booking and acceptance.")
