"""Draw Zuber's pass and four faceted enamel pins. Run from the project root."""
from math import cos, sin, pi
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


ART = Path("Zuber/Art")


def rgb(hex_value):
    return np.array(list(bytes.fromhex(hex_value)), dtype=np.float32)


def write(name, color, alpha, size=None):
    data = np.clip(np.dstack((color, alpha)), 0, 255).astype("uint8")
    im = Image.fromarray(data)
    if size:
        im = im.resize(size, Image.Resampling.LANCZOS)
    im.save(ART / (name + ".tga"))


def shape(width, height, radius, nx, ny):
    y, x = np.mgrid[:ny, :nx].astype(np.float32)
    x, y = (x+.5)*width/nx, (y+.5)*height/ny
    dx = np.maximum(abs(x-width/2)-width/2+radius, 0)
    dy = np.maximum(abs(y-height/2)-height/2+radius, 0)
    return x, y, radius-np.hypot(dx, dy)


def card():
    x, y, edge = shape(752, 140, 18, 1024, 256)
    surface = rgb("101F39") + (1-y/140)[..., None]*rgb("0E1430")
    surface += np.exp(-((x-72)/92)**2)[..., None]*rgb("062D24")
    surface += np.exp(-((x-723)/163)**2)[..., None]*rgb("25103B")
    for cx, cy, color in [(71, 68, "74FFF7"), (820, 139, "C097FF")]:
        dist = np.hypot(cx-x, cy-y)
        for r in [62, 71, 89, 109, 145, 158]:
            surface += np.exp(-((dist-r)/.68)**2)[..., None]*rgb(color)*.125
    # Fine arcs meet along the lower edge of the card.
    for n in range(16):
        curve = 139 + 14*np.sin(x/113+n*.1) - 21*np.exp(-((x-766)/45)**2) + n*1.67
        surface += np.exp(-((y-curve)/.53)**2)[..., None]*rgb("729FEB")*.21
    rng = np.random.default_rng(1197)
    for _ in range(60):
        ix = int(rng.choice([rng.integers(2, 185), rng.integers(800, 1023)]))
        iy = int(rng.integers(4, 252))
        surface[iy-1:iy+2, ix-1:ix+2] += rgb("C5E6F8") * rng.uniform(.1,.45)
    surface += np.exp(-((x-502)/.55)**2-((y-70)/47)**6)[..., None]*rgb("465577")
    surface += np.exp(-((edge-.5)/.6)**2)[..., None]*rgb("6592B6")*(1-y[..., None]/195)
    write("PassCard", surface, 249*np.clip(edge+.45,0,1))
    for suffix, col in [("Track", "0A152C"), ("Fill", "FFFFFF")]:
        x, y, e = shape(320, 8, 4, 512, 16)
        surface = rgb(col)*(1.0-y[...,None]*.022)
        write("Pass"+suffix, surface, 255*np.clip(e+.3,0,1))


def pin(level, metal, light, shade):
    # The medal is enamel on a beveled metal ring, with faceted compass points.
    n = 512
    y, x = np.mgrid[:n, :n].astype(np.float32)
    x, y = x*2/n-1, y*2/n-1
    a, r = np.arctan2(y,x), np.hypot(x,y)
    metal, light, shade = map(rgb, (metal,light,shade))
    reflection = (.65+.28*np.cos(a*3+2)+.2*np.cos(a*6+1))[...,None]
    sheen = metal*reflection + light*reflection**7*.26
    face = rgb("111D38")+metal*(.33*r[...,None]**2+.085)
    edge = np.clip(1-abs(r-.764)/.016,0,1)[...,None]
    face += edge*metal*.75
    face += ((np.cos(32*a)>.73)&(r>.63)&(r<.704))[...,None]*light*.51
    face += (r>.822)[...,None]*sheen*.94
    face += (abs(r-.885)<.009)[...,None]*light*.7
    face += np.exp(-r[...,None]**2/.17)*metal*.52
    img = Image.fromarray(np.clip(face,0,255).astype("uint8"))
    draw = ImageDraw.Draw(img)

    def point(rad, angle):
        return tuple(round(n/2*(1+rad*v)) for v in (cos(angle),sin(angle)))

    def tri(points, color):
        draw.polygon(points, tuple(np.clip(color,0,255).astype("uint8")))

    center = point(0,0)
    for i in range(8):
        phi = (i-2)*pi/4
        tip = point(.67 if i%2==0 else .44, phi)
        for sign in (-1,1):
            valley = point(.238,phi+sign*pi/8)
            bright = (1+cos(phi+sign*1.38+2.15))/2
            tri([center,tip,valley], light*.83+metal*.32 if bright>.5 else shade*.36+metal*.6)
    for i in range(8):
        p, q = point(.115,i*pi/4), point(.115,(i+1)*pi/4)
        tri([center,p,q],light if i<4 else metal)
    face = np.array(img,dtype=np.float32)
    for angle in [1.17,3.76,5.57]:
        dx, dy = x-.822*cos(angle), y-.822*sin(angle)
        face += light*np.exp(-(dx/.065)**2-(dy/.065)**2)[...,None]*.9
        face += light*np.exp(-(dx/.015)**2-(dy/.14)**2)[...,None]
        face += light*np.exp(-(dx/.1)**2-(dy/.014)**2)[...,None]
    write("Pass"+str(level),face,255*(r<.897), (128,128))


if __name__ == "__main__":
    card()
    pin(0, "4BF5D8","DEFFFE","225995")
    pin(1, "EE905D","FFDF9F","983833")
    pin(2, "A2C6F9","F2FAFF","576EBC")
    pin(3, "FFC449","FFFCAC","AE5814")
