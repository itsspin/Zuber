"""Original destination postcards and monochrome summon halo. All art is procedural."""
from math import sin, pi
from random import Random
import numpy as np
from PIL import Image, ImageDraw, ImageColor
from aura import ART, mesh, edge, bell, smooth, write

# Sky, horizon, sun, reflected light, distant and near silhouettes, rim.
PALETTES = {
    "Fire": "351435 f14621 fff4ab ff991a a31e32 581538 220f2b ffac66",
    "Blight": "121c35 75c659 e2ff9f 9df27a 206453 113d40 07182b c7ff84",
    "Grove": "063846 53eac2 f2ffd2 c1f896 168694 0a576b 042038 6affcb",
    "Frost": "173282 9adbff ffffff d9ffff 6c90db 345aa6 142661 bcedff",
    "Town": "382361 ff7583 fff1d2 ffd594 ab4e78 62386a 2c193f ffd9aa",
    "Dune": "592475 ffaf44 fffbd1 ffea91 d96734 8f3043 431e43 ffe58f",
    "Sea": "14378a 56e4ef fffab0 b2faff 167ca8 0e5497 0e2252 7eeaff",
    "Ruins": "260f4b b553f1 f5dfff fea5ef 7327b3 3c1975 190e3a e9bfff",
    "Bastion": "5b1947 ff964c fffdb5 ffd464 c84d36 853443 34132d ffbc76",
    "Crown": "101960 69cbf8 fffbc6 ffd88d 6278b6 344790 10184c 97ddff",
    "Mesa": "4a306e ffcd81 fff0c0 ff9d61 e86c5e a14754 392346 ffd997",
    "Moon": "170f4b 9c83f7 e9fffc 65faf2 6150b8 253879 111935 c8adff",
}
S = 3
W, H = 320, 200
Y, X = np.mgrid[0:H:1/S, 0:W:1/S].astype("float32")
white = "#fffde4"


def postcard(name, seed):
    rand = Random(seed)
    pick = rand.uniform
    sky, hazy, light, glow, far, mid, dark, foil = ["#"+s for s in PALETTES[name].split()]
    mx, my = {"Fire":(160,81), "Grove":(205,68), "Ruins":(160,99),
              "Dune":(202,78), "Frost":(113,63)}.get(name, (222,69))

    def gradient(a, b, t):
        a = np.array(ImageColor.getrgb(a)) if isinstance(a,str) else a
        return a + (np.array(ImageColor.getrgb(b))-a)*t[...,None]

    r = np.hypot(X-mx,Y-my)
    field = gradient(sky, hazy, np.minimum(Y/122,1)**.8)
    field = gradient(field, glow, .63*bell(r/85)+.22*bell(r/45))
    im = Image.fromarray(np.uint8(field))
    d = ImageDraw.Draw(im, "RGBA")

    def poly(color,*points):
        d.polygon([(round(x*S),round(y*S)) for x,y in points],color)

    def oval(c,x,y,w,h):
        d.ellipse(((x-w)*S,(y-h)*S,(x+w)*S,(y+h)*S),c)

    def box(c,x,y,w,h):
        d.rectangle((x*S,y*S,(x+w)*S,(y+h)*S),c)

    def star(c,x,y,s):
        poly(c,(x-s,y),(x-s*.2,y-.2*s),(x,y-1.6*s),(x+s*.2,y-.2*s),
             (x+s,y),(x+s*.2,y+.2*s),(x,y+1.6*s),(x-s*.2,y+.2*s))

    def ridge(c,y,rough=14,step=18):
        points=[(i,y+pick(-rough,rough)+sin(i*.046)*rough*.65) for i in range(-5,350,step)]
        poly(c,*points,(340,H),(0,H))

    def tower(x,y,w,height,c,roof):
        top=y-height
        box(c,x-w,top,2*w,height)
        poly(roof,(x-w*1.5,top+1),(x,top-3*w),(x+w*1.5,top+1))
        poly(c,(x,top-4*w),(x+w*.2,top-1.5*w),(x-w*.2,top-1.5*w))
        poly(glow+"50",(x-w,top),(x-w*.55,top),(x-w*.55,y),(x-w,y))
        box(c,x-w-2,top+1,w*2+4,2)
        for h in range(6,int(height)-4,13):
            if pick(0,1)>.25:
                box(light,x-1.6,top+h,3,7)
                oval(glow+"40",x,top+h+4,4,6)

    def pine(x,y,h,c):
        for j in range(3):
            spread=h*(.14+.05*j)
            poly(c,(x-spread,y-h*(.54-.25*j)),(x,y-h*(1-.23*j)),(x+spread,y-h*(.54-.25*j)))

    def water(y,c,color):
        box(c,0,y,320,H-y)
        for i in range(100):
            x=pick(0,320)
            dy=pick(1,200-y)
            box(color+("b0" if abs(x-mx)<pick(6,63) else "42"),x,y+dy,pick(3,36),pick(.25,1.8))

    for i in range(55):
        star(white,pick(0,W),pick(4,85),pick(.4,1.4) if i>6 else pick(1.6,3.1))
    if name!="Ruins":
        radius = 36 if name in ("Dune","Blight","Fire") else 24
        oval(light,mx,my,radius,radius)
        oval(white+"68",mx,my,radius-3,radius-3)
    for i in range(13):
        x,y=pick(0,320),pick(55,110)
        oval(glow+"53",x,y,pick(16,74),pick(.4,2.1))
    ridge(far,116,31,25)

    if name=="Bastion":
        # Timber gate, slanted palisades and two horns against the sunset.
        for x in range(4,326,23):
            poly(mid,(x-18,170),(x,79+pick(0,35)),(x+15,168))
        box(dark,20,130,275,58)
        poly(glow,(118,183),(125,121),(159,94),(195,121),(209,183))
        poly(mid,(124,189),(135,128),(159,113),(184,128),(195,189))
        for x in (94,226):
            poly(dark,(x-31,170),(x-19,67),(x+19,67),(x+31,170))
            poly(mid,(x-12,147),(x-11,68),(x+1,68),(x+5,147))
            poly(dark,(x-38,79),(x,37),(x+38,79))
            box(glow,x-18,89,35,6)
            for side in (-1,1):
                poly(light,(x+side*23,77),(x+side*37,68),(x+side*46,35),(x+side*44,70),(x+side*30,86))
        poly(dark,(106,105),(161,60),(215,105),(192,112),(161,83),(128,112))
        star(light,161,79,10)
        poly(glow,(152,144),(166,144),(224,193),(99,193))
    elif name=="Crown":
        water(133,mid,glow)
        for x in range(13,320,18):
            tower(x,139,7,pick(19,47),mid,dark)
        for x,h in ((65,39),(129,73),(165,52),(255,40)):
            tower(x,146,12,h,light,mid)
            box(dark,x-9,145-h,18,h+1)
            box(glow,x-2,152-h,4,h-10)
        for x in range(9,320,32):
            box(dark,x,126,15,39)
            oval(dark,x+7,138,15,8)
        box(dark,8,119,305,14)
        box(light,8,119,305,3)
        for x in (84,199):
            tower(x,162,14,71,dark,mid)
            poly(light,(x,33),(x+26,40),(x,47))
            box(foil,x,33,2,19)
            box(glow,x-4,100,8,20)
    elif name=="Mesa":
        # A line of elevated mesas, rope bridges and cliff-top tents.
        for x,y,w in ((20,90,45),(126,70,35),(258,102,52)):
            poly(mid,(x-w,y),(x+w,y),(x+w-17,162),(x+w+10,199),(x-w,199),(x-w+13,143))
            poly(dark,(x-w,y+10),(x+w*.2,y+10),(x+w*.15,201),(x-w,201))
            box(light,x-w,y,w*2,4)
            for k in (-20,3,19):
                poly(dark,(x+k-14,y),(x+k,y-pick(22,52)),(x+k+13,y))
            box(glow,x-2,y-12,4,11)
        for x1,y1,x2,y2 in ((55,90,96,70),(152,70,208,102)):
            for i in range(1,6):
                x=x1+(x2-x1)*i/6
                y=y1+(y2-y1)*i/6+9*sin(pi*i/6)
                box(dark,x-5,y,11,4)
                box(dark,x,y-10,2,11)
    elif name=="Moon":
        water(136,dark,glow)
        for x in (34,66,266,287):
            poly(dark,(x-18,166),(x+3,11),(x+16,28),(x+9,135),(x+35,169))
            for _ in range(11):
                oval(mid,x+pick(-50,39),pick(0,57),pick(18,49),pick(7,18))
                oval(dark,x+pick(-48,38),pick(0,39),pick(20,51),pick(9,21))
        for x in (103,134,178,210):
            box(mid,x-5,97,10,47)
            box(glow,x-4,99,4,40)
        for c,y in ((mid,96),(light,90)):
            poly(c,(75,y-13),(94,y-5),(158,y-29),(219,y-5),(240,y-13),(222,y+6),(90,y+6))
        oval(light,158,49,18,18)
        oval(mid,158,43,15,15)
        star(white,158,39,6)
        for i in range(3):
            box(mid,91-8*i,139+i*7,132+i*16,7)
            box(glow,91-8*i,139+i*7,132+i*16,2)
    elif name=="Fire":
        ridge(mid,128)
        poly(dark,(0,155),(73,104),(87,105),(130,62),(176,62),(231,117),(248,116),(320,173),(320,200),(0,200))
        for scale,c in [(1,glow),(.45,light)]:
            for x,dx in [(135,-68),(147,-16),(163,8),(174,51)]:
                poly(c,(x,62),(x+scale*12,62),(x+dx*.4+scale*7,86),(x+dx*.6+scale*11,95),
                     (x+dx,134),(x+dx*.6,95),(x+dx*.4,86))
        for i in range(45):
            x=pick(117,186)
            y=pick(28,71)
            poly(glow,(x,y),(x+(x-154)*.15,y-7),(x+3,y+1))
        poly(mid,(0,200),(0,75),(52,121),(61,112),(128,148),(158,137),(188,157),(265,111),(280,115),(320,76),(320,200))
        poly(glow,(123,132),(187,132),(150,147),(230,159),(139,176),(257,200),(69,200),(168,158),(132,146))
        poly(light,(160,133),(143,145),(183,157),(128,177),(212,158),(149,145),(173,133))
    elif name in ("Town","Blight"):
        for i in range(13):
            tower(pick(0,315),149,pick(4,9),pick(24,52),far,mid)
        for x,y in [(45,77),(254,86),(208,61),(100,80),(136,101),(170,69)]:
            tower(x,157,10,y,mid,dark)
        box(mid,60,109,137,52)
        for x in range(9,329,28):
            tower(x,166,10,pick(29,50),dark,dark)
        tower(134,161,12,75,dark,mid)
        oval(glow,134,103,6,6)
        star(white,134,103,6)
        water(154,mid,glow)
        if name=="Blight":
            for x in [64,267]:
                poly(dark,(x-21,191),(x-3,77),(x+27,194))
                poly(dark,(x-6,144),(x-42,91),(x-42,67),(x-36,86),(x+9,122))
                poly(dark,(x,123),(x+31,79),(x+9,126))
    elif name=="Frost":
        for x,y,w,c in [(73,65,70,"#6087cd"),(209,29,100,mid),(157,56,75,"#28468a"),(251,84,70,mid)]:
            poly(c,(x-w,160),(x,y),(x+w,160))
            poly(glow,(x,y),(x-w*.5,(y+160)*.5),(x-w*.13,y+32),(x-w*.12,y+48),
                 (x+w*.05,y+18),(x+w*.27,y+35),(x+w*.16,y+17))
        ridge(mid,140)
        for x in range(0,330,7):
            pine(x,164,pick(21,68)*(1-.7*bell((x-135)/45)),dark)
        poly(glow,(0,168),(105,149),(161,146),(320,165),(320,200),(0,200))
        poly(far,(320,156),(153,151),(206,157),(81,172),(228,162),(167,188),(320,200))
    elif name=="Grove":
        for x in range(0,330,13):
            pine(x,145,pick(31,64),mid)
        water(136,mid,glow)
        for x in [48,110,276,298]:
            poly(dark,(x-20,172),(x-6,24),(x+7,38),(x+12,149),(x+46,172))
            poly(dark,(x,100),(x+36,29),(x+10,97))
            for i in range(12):
                oval(mid,x+pick(-43,43),pick(0,55),pick(12,34),pick(8,16))
                oval(dark,x+pick(-53,53),pick(0,37),pick(16,43),pick(8,22))
        for x in [166,187,220]:
            oval(glow,x,pick(156,182),10,2)
    elif name=="Dune":
        for x,y,w in [(104,79,71),(154,57,91),(238,90,60)]:
            poly(far,(x-w,153),(x,y),(x+w,153))
            poly(mid,(x-w,153),(x,y),(x-w*.22,153))
            poly(glow,(x-w*.14,y+(153-y)*.14),(x,y),(x+w*.14,y+(153-y)*.14))
        for x in [47,73,264]:
            poly(dark,(x-9,166),(x-7,80),(x,64),(x+7,80),(x+10,166))
            poly(glow,(x,69),(x+5,81),(x,122))
        for i,c in enumerate((glow,far,mid)):
            poly(c,*[(x,142+i*15+sin(i*1.31+x*.025)*11) for x in range(0,330,5)],(320,200),(0,200))
    elif name=="Sea":
        water(116,mid,glow)
        poly(dark,(0,145),(45,117),(87,123),(111,143),(154,151),(0,155))
        poly(light,(55,127),(62,65),(75,65),(83,127))
        box(dark,57,64,23,7)
        box(glow,61,50,15,14)
        poly(dark,(55,51),(69,38),(83,51))
        star(white,69,56,11)
        poly(light+"53",(77,52),(285,72),(275,86),(77,60))
        poly(dark,(157,142),(249,142),(230,155),(178,155))
        box(dark,203,69,3,78)
        poly(white,(159,135),(201,78),(201,135))
        poly(glow,(209,89),(244,136),(209,136))
        poly("#ef476e",(204,68),(204,82),(178,75))
    else:
        ridge(mid,136)
        for x in [50,91,229,270]:
            tower(x,153,11,83 if x in [91,229] else 58,mid,dark)
        oval(dark,160,112,57,77)
        for j,c in [(44,far),(40,light),(36,glow),(32,far),(26,mid),(21,dark)]:
            oval(c,160,111,j,j*1.4)
        for i in range(4):
            box(mid,100-i*13,142+i*11,120+i*26,11)
            box(glow,106-i*13,142+i*11,108+i*26,2)
        star(white,160,109,10)
        for y in [21,30,40]:
            star(glow,160,y,4)

    for x in range(-8,336,8):
        extent=abs(x-160)/160
        y=200-extent**3*47
        if name in ("Grove","Frost","Town","Ruins","Blight"):
            pine(x,y+21,extent**2*pick(36,102),dark)
        oval(dark,x,y,14,pick(9,18))
    for i in range(37):
        x,y=pick(12,308),pick(105,185)
        size=pick(.6,2.5)
        oval(glow+"42",x,y,size*2.6,size*2.6)
        star(light,x,y,size)

    mask = Image.new("L",im.size)
    ImageDraw.Draw(mask).rounded_rectangle((0,0,W*S-1,H*S-1),26*S,255)
    for gap,w,c in [(0,3,dark),(3,2,foil),(9,1,foil+"8d")]:
        d.rounded_rectangle((gap*S,gap*S,(W-gap)*S-1,(H-gap)*S-1),(26-gap)*S,outline=c,width=w*S)
    for x in [25,295]:
        star(foil,x,24,6)
    im.putalpha(mask)
    im.resize((256,128),Image.Resampling.LANCZOS).save(ART/f"Stamp{name}.tga",compression=None)


def halo():
    # A clear center and high-contrast curved filaments around the edges.
    r,a = edge(*mesh(512,256))
    wave = np.sin(5*a)+.3*np.sin(12*a+2)
    power = bell((r-1.07)/.19)*(.45+.19*np.sin(7*a+wave)+.07*np.sin(117*a))
    for i in range(5):
        q = (i+3)*a + i*3.7 + wave*.45
        d = r-(.87+.023*i+.043*np.sin(q)+.024*np.cos(3*a+wave))
        s = .24+.66*np.cos(q+1.1)**2
        power += s*(bell(d/.006)+.51*bell(d/.06)+.39*bell((d+.02)/.004))
    mark = np.abs((a*12/pi+.5)%1-.5)
    dist = abs(r-.82)+mark*.3
    power += bell((dist-.03)/.005)+1.7*bell(dist/.02)+.38*bell(dist/.067)
    power += .4*bell((r-.82)/.004)*smooth((mark-.08)*9)
    power += .5*bell((r-.79)/.013)*bell((mark*6-2)/.11)
    write("Halo",np.ones((*r.shape,3)),(1-np.exp(-power))*smooth((r-.65)/.12))


if __name__=="__main__":
    for index,theme in enumerate(PALETTES):
        postcard(theme,index+172)
    halo()
