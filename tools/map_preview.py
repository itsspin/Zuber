"""Render the in-game map pins and picker over an offline schematic."""
from pathlib import Path

from lupa.lua51 import LuaRuntime
from render import render


def preview():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    lua = LuaRuntime()
    lua.execute("""
        M=dofile("tests/Client.lua")
        Z=M.load("Zuber")
        W=Z.ui
        M.login()
        M.advance(15)
        local C=W.c
        -- The renderer captures the named root. These labels, contours and
        -- roads stand in for map art and never ship with the game addon.
        local root=CreateFrame("Frame","ZuberWindow",UIParent)
        root:SetSize(720,430)
        W.Pic(root,"Sheet",0,0,720,430,nil,"BACKGROUND")
        W.Pic(root,"Pin",22,16,24,24,C.mint)
        W.Text(root,"Feralas",54,14,180,29,20,C.white,true)
        W.Text(root,"Map preview    /    Example listings",300,14,396,29,12,C.muted,false,"RIGHT")
        local map=W.Group(root,0,56,720,316)
        WorldMapFrame=map
        function map:GetMapID() return 1444 end
        local canvas=W.Group(map,0,0,720,316)
        function map:GetCanvas() return canvas end
        local layer=W.At(map:CreateTexture(nil,"BACKGROUND"),map,0,0,720,316)
        layer:SetColorTexture(.044,.16,.20,1)
        local function point(x,y,size,c,alpha)
            if x>0 and y>0 and x<720-size and y<316-size then
                W.Pic(map,"Dot",x,y,size,size,c):SetAlpha(alpha)
            end
        end
        for ring=1,21 do
            local radius=ring*19
            local steps=math.ceil(radius*1.4)
            for step=1,steps do
                local a=step/steps*math.pi*2
                local r=radius*(1+.096*math.cos(4*a+ring/4)+.072*math.sin(7*a))
                point(155+1.6*r*math.cos(a),142+.81*r*math.sin(a),1.5,C.mint,.22)
            end
        end
        for i=0,77 do
            local x=i*10
            point(x,155+42*math.sin((x+8)/69)+32*math.cos(x/105),3.5,C.gold,.57)
        end
        W.Text(map,"Feathermoon",32,236,145,18,12,C.soft,true,"CENTER")
        W.Text(map,"Dire Maul",160,102,72,20,12,C.soft,true,"RIGHT")
        W.Text(map,"Camp Mojache",546,128,155,20,12,C.soft,true,"CENTER")
        W.Text(root,"Click a pin to compare drivers",24,385,340,26,12,C.mint,true)
        W.Text(root,"Hold Shift to hide pins",374,385,320,26,12,C.soft,false,"RIGHT")
        local function ad(driver,place,x,y,price,state)
            local f={place,"1444",tostring(x),tostring(y),tostring(price),"",state or "open","3","8","A"}
            f[29]="F"
            assert(Z.Advert("D",f,driver,Z.Key(driver),240))
        end
        ad("Golden Plum","Dire Maul East",364,440,6500)
        ad("Summer Rain","Dire Maul East",365,443,7750)
        ad("Salt Lake","Dire Maul West",370,440,12500)
        ad("Light Ember","Dire Maul North",359,432,10000)
        ad("Pepper Mint","Dire Maul North",365,425,9700,"busy")
        ad("Cloud Sage","Feathermoon",146,668,18000)
        ad("Gold Leaf","Camp Mojache",866,541,12000,"busy")
        W.SetMapPins(true)
        canvas.children[1]:Click()
        M.advance(.3)
    """)
    render(lua.globals().M, out / "WorldMap.png")


if __name__ == "__main__":
    preview()
