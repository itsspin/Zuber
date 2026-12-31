"""Build the glass rally header and the three crystal badge at addon texture sizes."""
from math import cos, pi, sin
from random import Random
from PIL import Image, ImageDraw
import numpy as np
from choice_art import ART, surface


def banner():
    width, height = 1024, 128
    y, x = np.mgrid[0:height, 0:width].astype(np.float32)
    u, v = (x+.5)/width, (y+.5)/height
    a, b = abs(u-.5)*752-357, abs(v-.5)*92-27
    dist = 19 - np.minimum(0, np.maximum(a, b)) - np.hypot(a.clip(min=0), b.clip(min=0))
    def glow(cx, cy, sx, sy):
        return np.exp(-((u-cx)/sx)**2-((v-cy)/sy)**2)[..., None]
    color = [17., 28., 55.] + glow(.1, 0, .29, .8)*[12, 42, 43] + glow(.91, 1, .55, .8)*[22, 10, 30]
    color += glow(.07, .5, .09, .65)*[5, 38, 33]
    for i in range(3):
        z = v-.65+.31*np.sin(2*pi*(2.1*u+i*.085))+u*.26
        alpha = np.clip(1.1*np.exp(-((u-.56)/.105)**2)+np.exp(-((u+.02)/.092)**2), 0, 1)
        color += ((np.exp(-(z/.16)**2)+np.exp(-(z/.02)**2))*alpha)[..., None]*[11, 33, 39]
    edge = [86., 86., 148.] + glow(.21, .04, .28, 1)*[30, 120, 79]
    color = edge+(color-edge)*np.clip((dist-.2)*1.7, 0, 1)[..., None]
    arr = np.dstack((color, np.clip(dist*2+.2, 0, 1)*255))
    pic = Image.fromarray(arr.clip(0, 255).astype('uint8'))
    d, rng = ImageDraw.Draw(pic), Random(27)
    for _ in range(75):
        x, y = rng.randrange(482, 627), rng.randrange(6, 124)
        b = rng.randrange(96, 217)
        d.point((x, y), fill=(b-47, b-13, b, 255))
    pic.save(ART/"RallyBand.tga")


def crest():
    s = 5
    img = Image.new("RGBA", (100*s, 100*s))
    d = ImageDraw.Draw(img)
    def xy(*pts):
        return [(round(s*x), round(s*y)) for x, y in pts]
    def star(x, y, radius):
        d.polygon(xy(*[(x+cos(i*pi/4)*radius*(.24 if i%2 else .78),
                       y+sin(i*pi/4)*radius*(.24 if i%2 else 1)) for i in range(8)]), "#ebfcff")
    d.ellipse(xy((6,6),(94,94)), "#101e37","#56adbf",s)
    d.ellipse(xy((11,11),(89,89)), "#142948","#1b5767",s)
    for i, ink in enumerate(("#cdb6ff","#83f4e0","#ffe09b")):
        start = i*120-88
        d.arc(xy((5,5),(95,95)), start, start+60, ink, 2*s)
        t = start*pi/180
        star(50+45*cos(t),50+45*sin(t),6)
    def crystal(cx, cy, w, h, top, left, right):
        apex, a, b, foot = (cx,cy-h),(cx-w,cy),(cx+w,cy),(cx,cy+h)
        d.polygon(xy(apex, a, foot, b),right)
        d.polygon(xy(apex, a, foot, (cx,cy)),left)
        d.polygon(xy(apex, a, (cx,cy)),top)
        d.polygon(xy(apex, b, (cx,cy)),left)
        d.line(xy(a,apex,b),fill="#fffafa",width=s)
    crystal(25,55,9,15,"#f3eaff","#c4a5ff","#7655ed")
    crystal(75,55,9,15,"#f3eaff","#c4a5ff","#7655ed")
    crystal(50,43,14,26,"#e1fff1","#6dfce1","#059bb7")
    for x,y,r in [(26,30,3.5),(71,26,3),(50,79,5)]:
        star(x,y,r)
    img.resize((128,128),Image.Resampling.LANCZOS).save(ART/"RallyCrest.tga")


if __name__=="__main__":
    crest()
    banner()
    surface("RallyPanel",284,330,19,(256,256),"1e3354 121d36 475693 8297c7")
