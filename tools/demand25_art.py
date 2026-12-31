"""Generate the original, schematic atlas for the in-app demand panel.

All geography is drawn in panel units. Labels and interactive markers are
rendered by Lua so the background never encodes a particular market.
"""
from math import cos, pi, sin
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


def atlas():
    scale = 3
    size = (424 * scale, 397 * scale)
    rng = Random(271828)
    unit = lambda n: round(n * scale)
    xy = lambda points: [(unit(x), unit(y)) for x, y in points]
    y, x = np.mgrid[:size[1], :size[0]].astype("float32") / scale
    sea = np.exp(-((x-225)**2/26500 + (y-176)**2/27000))
    glow = np.exp(-((x-91)**2/13400 + (y-172)**2/29000))
    bands = 1.5 * np.sin(.124*y+np.sin(x*.04)) * np.sin(.153*x+.051*y)
    ocean = np.stack((12+4*sea, 25+22*sea+8*glow, 47+34*sea+5*glow), axis=-1)
    image = Image.fromarray((ocean+bands[..., None]).astype("uint8")).convert("RGBA")
    draw = ImageDraw.Draw(image, "RGBA")

    def line(points, color, width=1):
        draw.line(xy(points), color, width=max(1, unit(width)), joint="curve")

    def disk(cx, cy, radius, color):
        draw.ellipse(xy([(cx-radius, cy-radius), (cx+radius, cy+radius)]), fill=color)

    for k in range(-6, 7):
        line([(212+k*(39-.00018*(v-190)**2), v) for v in range(0, 400, 8)], "#173450", .5)
    for k in range(-5, 6):
        line([(v, 190+k*(39-.00013*(v-210)**2)) for v in range(0, 425, 8)], "#173450", .5)

    def coast(points):
        vertices = points+[points[0]]
        for _ in range(3):
            out = []
            for (ax, ay), (bx, by) in zip(vertices, vertices[1:]):
                jitter = rng.uniform(-.24, .24)
                out.extend([(ax, ay), ((ax+bx)/2+(by-ay)*jitter, (ay+by)/2+(ax-bx)*jitter)])
            vertices = out+[out[0]]
        return vertices

    def island(points, shades, shore):
        vertices = coast(points)
        mask = Image.new("L", size)
        ImageDraw.Draw(mask).polygon(xy(vertices), fill=255)
        glow = mask.filter(ImageFilter.GaussianBlur(14))
        image.paste(shore, (0, 0, *size), glow)
        for distance, value in ((5, "#356380"), (2.7, "#163c57"), (0, shades[0])):
            if distance:
                line(vertices, value, distance)
            else:
                draw.polygon(xy(vertices), fill=value)
        blur = np.array(mask.filter(ImageFilter.GaussianBlur(24)))
        for level, shade in zip((159, 191, 223, 244), shades[1:]):
            image.paste(shade, (0, 0, *size), Image.fromarray((blur>level).astype("uint8")*255))
        line(vertices, shore, .8)

    green = ("#1f7a82", "#246774", "#22596b", "#214961", "#1a3e57")
    violet = ("#6265a1", "#49568c", "#404b7d", "#34416d", "#28335a")
    island([(60,47),(91,38),(121,44),(131,64),(157,64),(151,86),(180,105),
            (152,127),(162,154),(183,174),(168,203),(147,194),(148,229),
            (164,241),(145,261),(153,309),(137,338),(98,345),(84,326),(55,332),
            (32,304),(51,280),(29,264),(54,239),(40,211),(57,184),(37,152),
            (43,128),(58,132),(46,108),(60,87),(45,73)], green, "#72cfcc")
    island([(257,49),(289,37),(322,44),(361,35),(386,56),(379,81),(391,92),
            (365,101),(350,107),(355,122),(381,121),(391,151),(370,181),(352,194),
            (368,218),(351,249),(377,269),(391,306),(368,329),(338,320),
            (304,346),(281,338),(296,304),(270,282),(258,262),(277,249),
            (255,223),(266,199),(304,187),(294,160),(302,141),(284,126),(298,104),
            (270,112),(257,95),(241,76)], violet, "#b2a5f5")
    island([(204,124),(221,116),(234,126),(225,149),(235,159),(214,170),
            (204,160),(212,146),(198,143)], green, "#87d5e6")
    for cx, cy, a in [(196,168,4),(236,119,5),(178,128,4),(27,67,8),(31,86,4),
                      (394,259,5),(257,311,6),(153,327,4),(182,319,3),(237,164,3)]:
        disk(cx, cy, a, "#456b8b")
        disk(cx, cy, a*.68, "#295177")

    def peak(cx, cy, height, lit, dark):
        draw.polygon(xy([(cx-height*.76,cy),(cx,cy-height),(cx+height*.84,cy)]),fill=dark)
        draw.polygon(xy([(cx-height*.76,cy),(cx,cy-height),(cx-height*.2,cy)]),fill=lit)
        draw.polygon(xy([(cx-.33*height,cy-.57*height),(cx,cy-height),(cx+.26*height,cy-.69*height),
                         (cx+.04*height,cy-.75*height),(cx-.18*height,cy-.58*height)]),fill="#9ab7d1")
    for cx, cy in [(122,85),(89,162),(82,245),(106,280),(325,136),(295,218),(343,245),(345,309)]:
        for i in range(5):
            peak(cx+(i-2)*8,cy+(i%2)*5,rng.uniform(9,17),
                 "#566594" if cx>212 else "#33747e","#162e51")
    for cx, cy in [(65,111),(136,145),(74,204),(59,264),(124,318),
                   (280,77),(348,94),(365,160),(324,208),(293,280),(309,320)]:
        for _ in range(10):
            tx,ty=cx+rng.uniform(-13,13),cy+rng.uniform(-9,8)
            h=rng.uniform(4,10)
            draw.polygon(xy([(tx-h*.34,ty),(tx,ty-h),(tx+h*.34,ty)]),fill="#162944")
            line([(tx,ty),(tx,ty+1.6)],"#162944",.8)
    for _ in range(165):
        tx,ty=rng.uniform(14,410),rng.uniform(28,345)
        disk(tx,ty,rng.uniform(.4,.9),rng.choice(("#395e82","#5682a3","#43678a")))
    for cx,cy in [(185,57),(232,189),(38,226),(399,202),(163,293),(252,350)]:
        line([(cx,cy-3),(cx,cy+3)],"#7aa7cb",.8)
        line([(cx-2.5,cy),(cx+2.5,cy)],"#7aa7cb",.8)
    # compass rose, deliberately separate from the destination markers
    cx,cy=211,246
    for radius in (27,31):
        draw.ellipse(xy([(cx-radius,cy-radius),(cx+radius,cy+radius)]),outline="#447194",width=2)
    for i in range(32):
        c,s=cos(i*pi/16),sin(i*pi/16)
        line([(cx+c*29,cy+s*29),(cx+c*32,cy+s*32)],"#6083a5",.6)
    for i in range(8):
        c,s=cos(i*pi/4),sin(i*pi/4)
        h=34 if i%2==0 else 16
        for side,ink in [(-1,"#305678"),(1,"#85a4c1")]:
            draw.polygon(xy([(cx,cy),(cx+c*h,cy+s*h),(cx-s*side*6,cy+c*side*6)]), fill=ink)
    disk(cx,cy,4,"#cfb984")
    disk(cx,cy,2,"#14243f")
    line([(14,354),(410,354)],"#365573",.8)
    frame=xy([(1,1),(423,396)])
    draw.rounded_rectangle(frame,radius=unit(17),outline="#3c607c",width=3)
    matte=Image.new("L",size)
    ImageDraw.Draw(matte).rounded_rectangle(frame,radius=unit(17),fill=255)
    image.putalpha(matte)
    path=Path(__file__).resolve().parents[1]/"Zuber"/"Art"/"DemandAtlas.tga"
    image.resize((512,512), Image.Resampling.LANCZOS).save(path,compression=None)


if __name__=="__main__":
    atlas()
