"""Draw the original glass tiles and enamel badges used in ride selection."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ART = Path("Zuber/Art")


def surface(name, w, h, radius, tex, palette, shine=False):
    y,x=np.mgrid[0:tex[1],0:tex[0]].astype(np.float32)
    x,y=(x+.5)*w/tex[0],(y+.5)*h/tex[1]
    a,b=abs(x-w*.5)-(w*.5-radius),abs(y-h*.5)-(h*.5-radius)
    dist=radius-np.minimum(0,np.maximum(a,b))-np.hypot(a.clip(min=0),b.clip(min=0))
    u,v=x/w,y/h
    def rgb(code):
        return np.array(tuple(bytes.fromhex(code)),dtype=np.float32)
    def mix(c,d,t):
        return c+(d-c)*np.clip(t,0,1)[...,None]
    def glow(t):
        return np.exp(-(t*t))
    top,base,accent,rim=map(rgb,palette.split())
    body=mix(top,base,v*.7+u*.28)
    if shine:
        body=mix(body,accent,.25*glow((v-.21)/.4)+.18*glow((u-.25)/.4))
        body+=glow((dist-2.4)/1.6)[...,None]*(1-v[...,None])*23
        body*=1-.11*glow((dist-1.3)/1.3)[...,None]*v[...,None]
    else:
        body=mix(body,accent,.23*glow((u-.1)/.62)*glow(v/.48))
        body=mix(body,accent,.10*glow((u-1)/.4)*glow((v-1)/.24))
        body+=glow((v+.05+.1*u-.18*u*u)/.068)[...,None]*12
    edge=mix(rim,accent,v+.25*u)
    edge*=1-(.46*v[...,None] if not shine else .19*v[...,None])
    light=glow((u-.19)/.16)*glow(v/.16)
    edge+=light[...,None]*62
    body=mix(edge,body,dist-.7)
    alpha=np.clip(dist*1.75+.35,0,1)*(255 if shine else 248)
    Image.fromarray(np.dstack((np.clip(body,0,255),alpha)).astype('uint8')).save(ART/(name+'.tga'))


def badge(name,theme,kind):
    mid,light,ink,gold=('#'+n for n in theme.split())
    im=Image.new('RGBA',(384,384))
    d=ImageDraw.Draw(im)
    def coords(points):
        return tuple(round(z*4) for point in points for z in point)
    def line(*points,col=light,width=1.5):
        d.line(coords(points),fill=col,width=round(width*4),joint='curve')
    def poly(col,*points):
        d.polygon(coords(points),fill=col)
    def ellipse(x,y,w,h,col,stroke=None,width=1):
        d.ellipse(coords([(x-w,y-h),(x+w,y+h)]),fill=col,outline=stroke,width=round(width*4))
    def star(x,y,r):
        poly(light,(x,y-r),(x+r*.2,y-r*.2),(x+r*.72,y),(x+r*.2,y+r*.2),(x,y+r),(x-r*.2,y+r*.2),(x-r*.7,y),(x-r*.2,y-r*.2))
    ellipse(48,49,42,42,ink+'ae',mid)
    ellipse(48,49,37,37,ink,mid+'c8')
    for i in range(30):
        t=i/30
        ellipse(48,48,33-i,33-i,'#'+bytes(int(a+(b-a)*(.15+.47*t)) for a,b in zip(bytes.fromhex(ink[1:]),bytes.fromhex(mid[1:]))).hex())
    d.arc((35,34,347,349),198,291,light,7)
    d.arc((35,34,347,349),13,79,mid,6)
    if kind==0:
        poly(mid,(21,40),(34,26),(62,26),(75,40),(48,71))
        poly(gold,(21,40),(34,26),(38,40))
        poly(light,(34,26),(62,26),(48,40))
        poly(gold,(38,40),(58,40),(48,71))
        poly(light,(38,40),(48,71),(21,40))
        poly(mid,(26,42),(39,42),(46,65))
        line((21,40),(75,40),(48,71),(21,40))
        line((34,27),(39,40),(48,70),(58,40),(62,27))
    elif kind==1:
        poly(mid,(27,26),(69,26),(51,48),(69,71),(27,71),(45,48))
        poly(ink,(30,27),(66,27),(49,47),(49,51),(65,68),(31,68),(47,51),(47,47))
        poly(gold,(35,35),(61,35),(48,47))
        poly(light,(34,66),(48,56),(62,66))
        line((30,27),(46,48),(29,69))
        line((66,27),(50,48),(67,69))
        line((27,25),(69,25),width=4)
        line((27,71),(69,71),width=4)
        line((48,46),(48,58),col=gold)
    else:
        for x,y in [(40,58),(40,50),(40,42)]:
            ellipse(x,y,21,8,mid,light)
        ellipse(54,46,21,22,mid,light,2)
        ellipse(54,46,16,17,gold,ink)
        poly(ink,(54,32),(62,46),(54,60),(46,46))
        poly(light,(54,35),(54,56),(49,46))
    star(78,20,10)
    star(15,69,6)
    im.resize((128,128),Image.Resampling.LANCZOS).save(ART/(name+'.tga'))


if __name__=='__main__':
    # Shared background for the compact ride tracker, stop card and trade panel.
    surface("RallyPanel",284,330,19,(256,256),"1e3354 121d36 475693 8297c7")
    surface("Opal",150,40,14,(256,64),"46ecc8 31bedf b9ffeb e3fff8",True)
    surface("Frosted",752,60,14,(1024,128),"182c42 141d36 334878 50688b")
    for name,colors,idx in (("Jewel","3edbc8 e4fff6 103e51 9afff4",0),
                              ("Tempo","bc90ff fbf2ff 352455 dfbeff",1),
                              ("Coin","fab558 fff6be 533247 ffd678",2)):
        badge(name,colors,idx)
        surface(name+"Glass",242,313,20,(256,512),"1c304b 141e36 "+colors.split()[0]+" "+colors.split()[3])
