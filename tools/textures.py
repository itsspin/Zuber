"""Draw original, power-of-two game textures. Run from the repository root."""
from pathlib import Path
from math import sin, cos, pi
import random
import numpy as np
from PIL import Image, ImageDraw

ART = Path("Zuber/Art")
ART.mkdir(parents=True, exist_ok=True)


def rgb(color):
    return np.array(list(bytes.fromhex(color)), dtype=np.float32)


def mix(a, b, t):
    return a + (b-a)*np.clip(t, 0, 1)[..., None]


def grid(w, h, width, height):
    y, x = np.mgrid[:height, :width].astype(np.float32)
    return (x+.5)*w/width, (y+.5)*h/height


def glass(x, y, w, h, r, colors, edge, opacity, fill=None):
    # Distance to a rounded box, in UI units, for the rim and coverage.
    a = np.abs(x-w/2) - (w/2-r)
    b = np.abs(y-h/2) - (h/2-r)
    d = r - np.minimum(np.maximum(a, b), 0) - np.hypot(np.maximum(a, 0), np.maximum(b, 0))
    if fill is None:
        fill = mix(rgb(colors[0]), rgb(colors[1]), y/h)
        if len(colors) > 2:
            fill = mix(fill, rgb(colors[2]), (x/w)**1.5 * .82)
    rim = mix(rgb(edge[0]), rgb(edge[1]), np.minimum(y/(h*.85), 1)**.6)
    body = mix(rim, fill, d-.35)
    alpha = np.clip(d+.45, 0, 1) * opacity
    return Image.fromarray(np.dstack((np.clip(body, 0, 255), alpha)).astype("uint8"))


def save(im, name):
    im.save(ART / (name+".tga"), compression=None)


for name, dims, tex, r, start, end, across, border, bottom, opacity in [
    ("Surface",(752,62),(1024,128),14,"1F3049","18263D","1B283F","425677","283D58",241),
    ("Hover",(752,62),(1024,128),14,"244458","1C3346","273453","6FCFC3","39777C",251),
    ("Spot",(244,58),(512,128),16,"263E59","182B47","252445","5C7E9F","374360",247),
    ("SpotActive",(244,58),(512,128),16,"27576D","164156","23355D","83E8DA","3D8F9D",255),
    ("Sheet",(752,344),(1024,512),18,"192A42","111B30","1D2844","405979","263B54",235),
    ("Primary",(110,34),(256,64),13,"84F9DB","43DFC4","5DDCEB","DDFFFA","4BD5D7",255),
    ("Pressed",(108,34),(256,64),13,"23565F","163F4B","1E495D","579D9B","2C6C77",255),
    ("Button",(110,34),(256,64),13,"253650","182941","1A2C47","485E7E","2B405A",245),
    ("Icon",(34,34),(64,64),17,"2B3B58","1E2E48","223651","50637D","37475F",180),
    ("Tray",(216,40),(256,64),20,"091529","111F34","0A172B","2E4461","324864",240),
    ("Field",(398,42),(512,64),19,"0B182E","112137","0E1C36","516880","405A78",241),
    ("Focus",(398,42),(512,64),19,"0E1E36","102039","0C1930","7DFDE4","52ABAB",255),
    ("Tiny",(44,22),(64,32),11,"27445B","19364A","1D394A","375870","26495A",235),
    ("Dot",(10,10),(32,32),5,"FFFFFF","FFFFFF","FFFFFF","FFFFFF","FFFFFF",255),
]:
    save(glass(*grid(*dims,*tex),*dims,r,(start,end,across),(border,bottom),opacity),name)


def glow(x, y, cx, cy, rx, ry):
    return np.exp(-((x-cx)/rx)**2-((y-cy)/ry)**2)


def landscape(seed, colors, mode, hero=False):
    rng = random.Random(seed)
    w, h, scale = (800, 190, 3) if hero else (96,72,4)
    width, height = w*scale, h*scale
    x,y = grid(w,h,width,height)
    sky, rim, far, mid, dark, shine = [rgb(c) for c in colors.split()]
    fill = mix(sky, rim, (y/h)**1.6 * 1.95)
    cx, cy = (617,106) if hero else (rng.randint(26,68),27)
    if hero:
        fill += glow(x,y,530,123,144,58)[...,None]*rgb("315368")
        for j, color in enumerate(("31568C", "317D83","503585")):
            center = 88 + 19*sin(j*2) + 21*np.sin(x*.016 + j*.74) - x*.04
            beam = (.62+.18*np.sin(x*.14)+.08*np.cos(x*.39)+.075*np.sin(x*2))
            fill += (beam * np.exp(-((y-center)/21)**2) * glow(x,y,600,70,206,83))[...,None]*rgb(color)
    else:
        fill += glow(x,y,cx,cy,23,25)[...,None]*shine*.5
    img = Image.fromarray(np.clip(fill, 0, 255).astype("uint8"))
    pen = ImageDraw.Draw(img,"RGBA")
    def pts(coords): return [(round(xx*scale),round(yy*scale)) for xx,yy in coords]
    def poly(coords,c): pen.polygon(pts(coords),fill=c)
    def line(coords,c,t=.6): pen.line(pts(coords),fill=c,width=max(1,round(t*scale)),joint="curve")
    def circle(a,b,r,c):
        pen.ellipse(pts([(a-r,b-r),(a+r,b+r)]),fill=c)
    def col(c): return tuple(np.clip(c,0,255).astype(int))
    def star(a,b,r):
        circle(a,b,r*.42,(238,252,255,220))
        if r>1:
            line([(a-r*1.8,b),(a+r*1.8,b)], (182,252,255,195),.4)
            line([(a,b-r*2.5),(a,b+r*2.5)], (182,252,255,210),.4)
    for i in range(330 if hero else 24):
        star(rng.random()*w,rng.random()*.68*h, .26+rng.random()**6*1.1)
    if not hero:
        circle(cx,cy, 11 if mode=="dune" else 8, col(shine))

    def pine(px,py,sz,c):
        line([(px,py),(px,py-sz)], c,sz*.032)
        for j in range(7):
            k = (j+1)/8
            r = sz*(.06+k*.14)*rng.uniform(.76,1.3)
            yy = py-sz+sz*.89*k
            poly([(px,yy-sz*.15),(px-r,yy+sz*.1),(px,yy+sz*.05),(px+r,yy+sz*.12)],c)

    def tower(tx,ty,sz,c):
        a=sz*.146
        roof = ty-sz*.64
        poly([(tx-a,ty),(tx-a,roof),(tx+a,roof),(tx+a,ty)],c)
        poly([(tx-a*1.47,roof),(tx,ty-sz),(tx+a*1.47,roof)],c)
        line([(tx,ty-sz),(tx,ty-sz*1.09)],c,sz*.04)
        poly([(tx,ty-sz*1.09),(tx+sz*.21,ty-sz*1.03),(tx,ty-sz*.99)],c)
        for i in [-1,1]:
            line([(tx+i*a*.43,roof+sz*.11),(tx+i*a*.43,roof+sz*.19)],col(shine),sz*.041)

    for j,paint in enumerate([far, mid, dark]):
        phase = rng.random()*10
        base = h*(.54 + .15*j)
        ridge=[]
        for a in range(0,w+1):
            b = base+h*(.067*sin(a*10/h+phase) + .037*sin(a*24/h+phase*7)
                        + .022*sin(a*49/h+phase*3) + rng.uniform(-.012,.012))
            if hero: b += max(0,1-abs(a-617)/100)*20
            ridge.append((a,b))
        poly(ridge+[(w,h),(0,h)],col(paint))
        if j == 0:
            for a,b in ridge[::3]:
                poly([(a,b),(a+3,ridge[min(a+3,w)][1]),(a-6,b+rng.uniform(3,15))],col(rim)+(36,))
        if j == 1:
            if hero:
                for tx,sz in [(491,17),(500,31),(508,24),(514,18),(518,15)]:
                    tower(tx,ridge[tx][1]+4,sz,col(mid))
            if mode=="town":
                for tx,sz in [(19,21),(28,34),(38,26),(48,38),(60,27),(73,19)]:
                    tower(tx,57,sz,col(mid))
            if mode=="dune":
                for tx,sz in [(27,28),(49,20),(74,14)]:
                    poly([(tx-sz,48),(tx,48-sz),(tx+sz,48)],col(mid))
                    poly([(tx+sz*.32,48),(tx,48-sz),(tx+sz,48)],col(dark*.78))
            if mode in ("ruins","fire"):
                for tx,sz in [(13,29),(28,39),(66,37),(84,26)]:
                    poly([(tx-5,55),(tx-2,55-sz),(tx+4,49-sz),(tx+5,55)],col(mid*.76))
                    line([(tx+1,55-sz),(tx+2,64-sz)],col(shine),1)
        if j>0 and mode not in ("dune","fire"):
            for a,b in ridge[::(3 if hero else 5)]:
                sz=rng.uniform(.02,.16)*h
                if hero and abs(a-617)<75: sz*=.3
                if j==2 and (a>w*.904 or a<w*.076): sz*=2.8
                pine(a,b+sz*.1,sz,col(paint))

    if hero or mode=="ruins":
        r=39 if hero else 15
        cy=110 if hero else 38
        if not hero: cx=48
        # Broken stone lintel around a luminous portal.
        def arc(a,rad): return cx+r*rad*cos(a),cy+r*rad*sin(a)
        for i in range(18):
            a=i*pi/9
            height=1.22 + (.09 if i%3==1 else rng.random()*.05)
            poly([arc(a,1.01),arc(a,height),arc(a+.32,height),arc(a+.32,1.01)],col(dark))
            line([arc(a,height),arc(a+.32,height)],col(rim*.91),1)
            line([arc(a+.16,1.07),arc(a+.16,1.18)],col(shine),1.1)
        circle(cx,cy,r,col(dark))
        radius = np.hypot(x-cx,y-cy)/r
        angle = np.arctan2(y-cy,x-cx)
        power = .43*np.exp(-((radius-.92)/.28)**2) + .21*np.exp(-radius**2/1.9)
        power += np.exp(-((radius-.99)/.029)**2)
        power += np.where(radius < 1, .13*(1+np.sin(radius*27-3*angle))**2*radius,0)
        power += .56*glow(x,y,cx,cy+r*.79,.6*r,.68*r)
        body = np.asarray(img).astype(np.float32) + power[...,None]*rgb("45FDE5")
        img=Image.fromarray(np.clip(body,0,255).astype("uint8"))
        pen=ImageDraw.Draw(img,"RGBA")
        for j in range(10):
            a=rng.random()*6.28
            line([arc(a+i*.035,.97-i*.0045) for i in range(rng.randint(20,87))], (207,255,255,177),.62)
        for j in range(70):
            star(*arc(rng.random()*6.28,rng.uniform(.3,1.67)),rng.random()*1.45)
        for side in [-1,1]:
            bx=cx+side*r*1.24
            poly([(bx-r*.27,cy+r*1.22),(bx-r*.12,cy+.22*r),(bx,cy-.13*r),
                  (bx+r*.16,cy+r*.19),(bx+r*.3,cy+r*1.24)], col(dark))
            line([(bx,cy+.16*r),(bx,cy+.47*r)],col(shine),1.4)
        for j in range(9):
            yy=cy+r*(.89+.105*j)
            ww=r*(.83+.19*j)
            poly([(cx-ww,yy),(cx+ww,yy),(cx+ww,yy+6),(cx-ww,yy+6)],col(dark))
            line([(cx-ww,yy),(cx+ww,yy)],col(shine*(1-j*.1)),.8)

    if hero:
        body=np.array(img).astype(np.float32)
        cover = np.maximum.reduce([1-(x-220)/345,1-(y-33)/67,(y-141)/47, (x-736)/100])
        return Image.fromarray(mix(body,rgb("101B31"),cover).astype("uint8"))
    return img


sky=landscape(120, "142443 7768A9 535799 23396B 0D1B37 80FFF7", "gate", True)
x,y=grid(800,616,1024,1024)
fill=mix(rgb("101B31"),rgb("0A1324"),y/616)
fill+=glow(x,y,10,258,340,410)[...,None]*rgb("03101A")
fill+=glow(x,y,783,445,207,372)[...,None]*rgb("0C081C")
hh=round(1024*190/616)
fill[:hh]=mix(fill[:hh], np.asarray(sky.resize((1024,hh),Image.Resampling.LANCZOS)), (190-y[:hh])/38)
fill+=np.random.default_rng(47).normal(0,.74,x.shape)[...,None]
save(glass(x,y,800,616,23,None,("65869C","354969"),248,fill),"Night")
for i,(name,palette) in enumerate([
    ("Town","2A326D FFC080 C27069 74394F 261B3A FFF3A2"),
    ("Frost","2C477C C5F7FF 70A5D4 386094 122647 E9FEFF"),
    ("Grove","11454B C6F594 60B690 167169 0A3246 FAFFD5"),
    ("Ruins","362375 E890FB 9858BC 56258D 1D123D FFAEFF"),
    ("Fire","531239 FF9940 DC4923 831433 310E26 FFF070"),
    ("Dune","723854 FFE18B EBA75B AC4533 492040 FFF7B1"),
    ("Sea","1E2D78 86EDE6 5582C7 204782 101D4C F5FBF1"),
]):
    scene = landscape(5+i,palette,name.lower())
    save(glass(*grid(64,44,128,128),64,44,10,None,("A5C5D8","42566E"),255,
               np.array(scene.resize((128,128),Image.Resampling.LANCZOS),dtype=np.float32)), name)
