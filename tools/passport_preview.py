"""Render the real Pass and album, plus a color key of the Lua aura over a neutral sky."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from lupa.lua51 import LuaRuntime

from aura import ART, bell, mesh
from render import render


def swatch(rt, dest):
    # Capture the actual gate and particle positions near the opening pulse crest.
    a = rt.execute("Z.StopAura(); assert(Z.PreviewAura(...)); M.advance(.49); return Z.aura",dest)
    width,height = 960,540
    x,y = mesh(width,height)
    canvas = np.array([.035,.049,.096])+bell(np.hypot(x,y-.5)*1.12)[...,None]*[.12,.19,.29]
    for i in range(1,len(a.regions)+1):
        t = a.regions[i]
        if not t.IsVisible(t):
            continue
        left,bottom,w,h = t.GetRect(t)
        u,v = round(left), round(height-bottom-h)
        w,h = round(w), round(h)
        file = ART / (t.path.split("\\")[-1]+".tga")
        with Image.open(file) as im:
            pixels = np.array(im.resize((w,h),Image.Resampling.BILINEAR))/255
        layer = pixels[max(0,-v):min(h,height-v),max(0,-u):min(w,width-u)]
        if not layer.size:
            continue
        screen = canvas[max(0,v):v+h,max(0,u):u+w]
        alpha = layer[:,:,3:4]*a.alpha
        if t.blendMode!="ADD":
            screen *= 1-alpha
        screen += layer[:,:,:3]*[t.color[j] for j in (1,2,3)]*alpha
    return Image.fromarray(np.clip(canvas*255,0,255).astype("uint8"))


def preview():
    out = Path("Preview")
    out.mkdir(exist_ok=True)
    rt = LuaRuntime(unpack_returned_tuples=True)
    rt.execute("""
        M=dofile("tests/Client.lua")
        Z=M.load()
        W=Z.ui
        M.login()
        M.advance(15)
        for i,dest in ipairs({"Dire Maul","Undercity","Blackrock Mountain"}) do
            local receipt={dest=dest,at=GetServerTime()-(4-i)*86400,price=17500,name="Aspen",stars=5}
            table.insert(Z.db.pass.history,1,receipt)
            Z.StampRide(receipt)
            Z.db.pass.count=i
        end
        W.ShowPassport()
        M.advance(.3)
    """)
    m = rt.globals().M
    render(m,out/"Passport.png")
    rt.execute("W.pass.album.back:Click(); M.advance(.3)")
    render(m,out/"Passport-Pass.png")
    rt.execute("W.window:Hide(); UIParent:SetSize(960,540)")
    colors = Image.new("RGB",(1296,4*368-8),"#070d1a")
    ink = ImageDraw.Draw(colors)
    font = ImageFont.truetype(str(ART/"VeraBd.ttf"),22)
    for i,dest in enumerate(("Blackrock Mountain","Undercity","Dire Maul","Ironforge",
                            "Stormwind","Gadgetzan","Booty Bay","Scarlet Monastery")):
        frame = swatch(rt,dest)
        x,y = (i%2)*656,(i//2)*368
        colors.paste(frame.resize((640,360),Image.Resampling.LANCZOS),(x,y))
        ink.text((x+320,y+180),dest,font=font,fill="#e6f2ff",anchor="mm")
    colors.save(out/"Passport-Auras.png")


if __name__=="__main__":
    preview()
