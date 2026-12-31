"""Render the 2.6 fare chart and driver alerts from synthetic local quotes."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def scenes():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    lua = LuaRuntime()
    lua.execute("""
        M=dofile("tests/Client.lua")
        Z=M.load()
        W=Z.ui
        M.login()
        M.advance(15)
        local function ad(id,dest,price,busy,line)
            local f={dest,"1428","510","521",tostring(price),"",busy and "busy" or "open","3","6","A"}
            f[13],f[29]=tostring(line or 0),"F"
            local name="Driver "..id
            assert(Z.Advert("D",f,name,Z.Key(name),660))
        end
        local function calls(dest,n)
            for i=1,n do
                local name="Caller "..dest.." "..i
                assert(Z.ReceiveCall("CALL~1~A~F~"..dest,name,Z.Key(name)))
            end
        end
        local clock=date("*t",M.serverStart)
        local midnight=M.serverStart-clock.hour*3600-clock.min*60-clock.sec
        local shifts={2,9,15,19}
        local extra={-3500,-1500,1500,2500}
        for day,price in ipairs({12500,11000,15500,0,10500,14500,12000,17200,16100,14200,12400,13200,14700,18600}) do
            if price>0 then
                for j,hour in ipairs(shifts) do
                    M.serverStart=midnight-(14-day)*86400+hour*3600
                    for i=1,5 do ad(i,"BRD entrance",price+extra[j]+(i-3)*500,true,i%2) end
                    Z.ObserveFares(Z.Markets())
                end
            end
        end
        calls("Blackrock Depths",4)
        calls("Gadgetzan",2)
        calls("Orgrimmar",3)
        calls("Ironforge",1)
        calls("Undercity",3)
        calls("Booty Bay",2)
        ad(6,"Undercity",9500,true,1)
        ad(7,"Orgrimmar",8500,false,1)
        ad(8,"Gadgetzan",11000,false,1)
        ad(9,"Booty Bay",10500)
        ad(10,"Ironforge",7500)
        W.OpenScout()
        W.market.top.track:Click()
        W.market.alert:Click()
        assert(Z.OpportunityEnabled())
        M.advance(.4)
    """)
    render(lua.globals().M, out / "Opportunity-26.png", scale=1.5)
    lua.execute("W.market.top.trend:Click() M.advance(.4) W.Draw()")
    render(lua.globals().M, out / "Trends-26.png", scale=1.5)
    lua.execute("W.market.trend.back:Click() W.market.demand:Click() M.advance(.4) W.Draw()")
    render(lua.globals().M, out / "Demand-26.png", scale=1.5)
    lua.execute("W.Show('drive') W.setup.dest:SetText('Blackrock Depths') W.setup.door:Click() M.advance(.4) W.Draw()")
    render(lua.globals().M, out / "Pricing-26.png", scale=1.5)
    lua.execute("""
        local f={"BRD entrance","1428","510","521","29000","","open","3","6","A"}
        f[13],f[29]="0","F"
        assert(Z.Advert("D",f,"Violet Sky","violet sky",660))
        W.Review(Z.rows["violet sky"])
        M.advance(.4)
        W.Draw()
        assert(W.trip.location:GetText():find("Above usual"))
    """)
    render(lua.globals().M, out / "FareHint-26.png", scale=1.5)


if __name__ == "__main__":
    scenes()
