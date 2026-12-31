-- Role-specific receipts across native and compatibility traffic. All peers
-- and channels in this test are isolated in the offline Lua client.
local M=dofile("tests/Client.lua")
local Z=M.load()
M.login()
M.advance(15)
local c,W=Z.char,Z.ui
local peer="Lake Bloom"
local addr=peer.."-CAMWOWUS1Realm1PvE"
local other=peer.."-CAMWOWEU1Realm1PvP"
local key=Z.Key(peer)
local function receipt(role,id,who,stars,at)
    local r={id=id,addr=who,key=Z.Key(who),d={reviews=true}}
    if role=="driver" then
        r.completed,r.stars,r.entry=true,stars,{at=at}
        Z.CreditDriver(r)
    else
        r.receipt,r.review={at=at},stars
        Z.TrackReceipt(r)
    end
end
local function packet(prefix,who,body,channel)
    M.event("CHAT_MSG_ADDON",prefix,body,channel and "CHANNEL" or "WHISPER",who,
        nil,nil,channel and assert(M.channels[channel]),channel)
end
local function count(role)
    local _,n=Z.Received(role)
    return n
end

-- The same two players could have reversed roles since a recent trip.
-- A duplicate receipt reference after a reload must not enable a second vote.
receipt("driver","TwoWay",addr)
receipt("driver","TwoWay",peer)
receipt("rider","TwoWay",addr)
assert(#c.pendingRatings==2)
table.insert(c.pendingRatings,c.pendingRatings[1])
table.insert(c.pendingRatings,{role="rider",id="!",addr=peer,at=GetServerTime()})
Z.Init()
assert(#c.pendingRatings==2)
assert(not Z.LateReview("driver","TwoWay",addr,1.5))
assert(not Z.LateReview("driver","TwoWay",peer,0))
packet("ZUBER",other,"T~1~TwoWay~1")
packet("ZUBER",other,"T~1~TwoWay~2~driver")
packet("ZUBER",addr,"T~1~TwoWay~4~unknown")
packet("ZUBER",addr,"T~1~TwoWay~4~driver~extra")
packet("WUBER",addr,"T~1~TwoWay~1~driver")
assert(count("driver")==0 and count("rider")==0)
packet("ZUBER",peer,"T~1~TwoWay~5")
assert(count("driver")==0 and Z.Received("rider")==5)
packet("ZUBER",addr,"T~1~TwoWay~4~driver")
assert(Z.Received("driver")==4 and count("rider")==1 and #c.pendingRatings==0)
packet("WUBER",addr,"T~1~TwoWay~1")
packet("ZUBER",peer,"T~1~TwoWay~1")
Z.Init()
receipt("driver","TwoWay",peer,1)
receipt("rider","TwoWay",addr)
packet("ZUBER",addr,"T~1~TwoWay~1")
assert(#c.pendingRatings==0 and count("driver")==1 and count("rider")==1)
assert(Z.ShareScore("driver")=="Z1:400:1" and Z.ShareScore("rider")=="Z1:500:1")
assert(not Z.Score("driver",key) and not Z.Score("rider",key),"incoming reviews are not personal scores")

-- Same-name peers with conflicting realm suffixes require an exact match.
receipt("driver","Across",addr)
receipt("driver","Across",other)
packet("WUBER",peer,"T~1~Across~1")
assert(count("driver")==1 and #c.pendingRatings==2)
packet("WUBER",other,"T~1~Across~3")
packet("WUBER",peer,"T~1~Across~1")
assert(count("driver")==2 and #c.pendingRatings==1,"an ambiguous repeat cannot credit a second realm")
packet("ZUBER",addr,"T~1~Across~5~driver")
assert(count("driver")==3 and Z.Received("driver")==4)
receipt("rider","Orphan",addr,nil,GetServerTime()-901)
assert(#c.pendingRatings==0,"an old reconstructed receipt cannot restart the review window")

-- Keep the original score visible when the same listing arrives on both
-- networks. The latest genuine sequence should still refresh the hover card.
local function offer(prefix,channel,order,score)
    local f={"Ironforge",1455,410,525,12000,"","open",3,2,"A",Z.VERSION}
    f[26],f[29],f[32],f[40]=order,"F","F7001",score
    packet(prefix,addr,Z.Encode("D",unpack(f,1,40)),channel)
    M.advance(.2)
end
W.Show("find")
offer("ZUBER","ZuberA",5210010,"Z1:299:28")
local b=W.rows[1]
assert(b.d and b.d.key==key and b.d.reported==2.99 and Z.Risk("driver",key))
b:GetScript("OnEnter")(b)
offer("WUBER","WuberRideA",5210010,"Z1:299:28")
assert(select(2,Z.List())==1 and W.ratingCard:IsVisible())
assert(W.ratingCard.shared.value:GetText():find("2.99",1,true) and b.book.label:GetText()=="Low rating")
offer("WUBER","WuberRideA",5210011,"Z1:400:30")
offer("ZUBER","ZuberA",5210011,"Z1:400:30")
assert(select(2,Z.List())==1 and b.d.reported==4 and not Z.Risk("driver",key))
assert(W.ratingCard.shared.value:GetText():find("(30)",1,true))
assert(count("driver")==3 and count("rider")==1 and #M.chat==0 and #M.invites==0)
M.serverStart=M.serverStart+901
Z.Init()
assert(#c.creditedReviews==0 and #c.pendingRatings==0 and count("driver")==3)
print("Passed native role isolation, cross-network replay protection and stable listing ratings.")
