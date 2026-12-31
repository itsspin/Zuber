"""Draw original textures for the compact Zuber window and its destination cards."""
import math
import random
from PIL import Image, ImageDraw
import numpy as np
from choice_art import surface, ART


def sky():
    rng = random.Random(260)
    y, x = np.mgrid[0:512, 0:512].astype(np.float32)
    x, y = (x+.5)/512, (y+.5)/512
    def halo(dx, dy):
        return np.exp(-(dx*dx+dy*dy))[...,None]
    body = np.array([10.,19.,36.]) + halo((x-.1)/.65,(y-.5)/.64)*[4,13,18]
    body += halo((x-.96)/.51,(y-.02)/.32)*[32,25,74]
    body += halo((x-.05)/.5,(y-.91)/.37)*[16,11,40]
    v = y - .20 + .08*np.sin(x*5-2) - .064*np.sin(x*8+.9) + .03*np.sin(x*12+1.5)
    strength = (.92 + .04*np.cos(x*385)+.04*np.cos(x*761))*np.clip((x-.24)*2,0,1)
    body += halo((x-.72)/.38,v/.065)*strength[...,None]*[12,82,97]
    body += halo((x-.72)/.30,v/.006)*[31,94,111]
    body += halo((x-.65)/.22,(v+.03)/.055)*[21,17,34]
    a, b = abs(x-.5)*400-178, abs(y-.5)*504-230
    dist = 22 - np.minimum(0,np.maximum(a,b)) - np.hypot(a.clip(min=0),b.clip(min=0))
    rim = np.array([59.,91.,117.])+halo((x-.31)/.25,y/.35)*[61,86,67]
    body = rim + np.clip((dist-.4)*1.35,0,1)[...,None]*(body-rim)
    alpha = np.clip(dist*1.6+.3,0,1)*254
    pixels = np.dstack((body,alpha)).clip(0,255).astype('uint8')
    im=Image.fromarray(pixels)
    draw=ImageDraw.Draw(im,"RGBA")
    for _ in range(118):
        px,py=rng.randrange(20,496),rng.randrange(7,161)
        c=rng.randint(87,190)
        draw.point((px,py),fill=(c,c+22,c+37,255))
    for px,py in [(393,97),(281,62),(365,82),(446,107),(437,60),(459,82)]:
        r=rng.randint(2,4)
        draw.polygon([(px,py-r),(px+1,py-1),(px+r,py),(px+1,py+1),(px,py+r),
                      (px-1,py+1),(px-r,py),(px-1,py-1)],fill=(182,249,247,255))
    im.save(ART/"ExpressSky.tga")


if __name__=="__main__":
    sky()
    surface("ExpressRow",364,73,15,(512,128),"1e354c 151e38 34547a 577192")
    surface("ExpressGlass",364,168,18,(512,256),"1c3553 1a1e39 35948b 79d4e3")
