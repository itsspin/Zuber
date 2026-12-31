"""Generate Zuber's summoning textures. Use --preview FILE for an offline mock."""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "Zuber" / "Art"


def mesh(w, h):
    y, x = np.mgrid[:h, :w].astype(np.float32)
    return (x+.5)*2/w - 1, (y+.5)*2/h - 1


def edge(x, y):
    return np.cbrt(abs(x)**3 + abs(y)**3), np.arctan2(y, x)


def bell(d):
    return np.exp(-d*d)


def smooth(v):
    s = np.clip(v, 0, 1)
    return s*s*(3-2*s)


def write(name, rgb, alpha):
    rgba = np.dstack((rgb, alpha))
    im = Image.fromarray(np.round(np.clip(rgba*255, 0, 255)).astype("uint8"))
    im.save(ART / ("Aura" + name + ".tga"), compression=None)


def veil():
    """A cool shadow behind the additive filaments keeps them legible over snow."""
    r, a = edge(*mesh(256, 128))
    navy = np.array([.045, .065, .21])
    violet = np.array([.24, .12, .57])
    sky = np.array([.025, .35, .45])
    wave = a*4+7*r+np.sin(a*7-2*r)
    rgb = navy + (violet-navy) * (.45+.4*np.sin(wave))[..., None]
    rgb += sky * (.5+.5*np.cos(a*6-8*r))[..., None]
    write("Veil", rgb, .65*smooth((r-.56)/.54))


def gate():
    """Paint curved, interwoven ribbons of energy on a superelliptic path."""
    r, a = edge(*mesh(1024, 512))
    cold = np.array([.11, 1.00, .63], dtype=np.float32)
    blue = np.array([.18, .45, .97], dtype=np.float32)
    purple = np.array([.65, .21, .90], dtype=np.float32)
    light = np.zeros((*r.shape, 3), dtype=np.float32)

    def emit(power, color):
        light[:] += color * power[..., None]

    # Counterflowing bands with bright, thin folds, fading into mist.
    phase = 1.3*np.sin(3*a) + .55*np.sin(11*a) + .18*np.sin(17*a+1)
    rays = (.5 + .2*np.sin(77*a+phase) + .1*np.cos(312*a+24*r)
            + .17*np.sin(103*a+phase*4) + .1*np.cos(465*a))
    emit((.12+.31*rays)*bell((r-1.09)/.21), blue)
    emit(.34*bell((r-1.1)/.15)*(.6 + .4*np.sin(7*a+phase)), purple)
    for j, color in enumerate((purple, cold, blue, cold, purple)):
        q = (3+j)*a + j*2.4 + phase*.55
        strand = (.89 + .024*j + .069*np.sin(q) + .015*np.cos(13*a-j+phase)
                  + .033*np.cos(2*a+1.2))
        weight = (.44+.56*np.cos(3*a+3*j+.7*phase)**2)*(.5+.5*np.sin(2*a+j+.7)**2)
        d = r - strand
        width = .019+.03*np.sin(q-1.2)**2
        emit(weight*(.52*bell(d/width) + .18*bell(d/.109)), color)
        emit(weight*(.79*bell(d/.0038) + .25*bell(d/.012)), color)
        for i in range(1, 5):
            offset = i*(.005 + .008*np.cos(q+.5*i)**2)
            emit(.34*weight*bell((d+offset)/.0029), color)

    # Fine calibration marks, inset diamonds and soft glints along the inner rim.
    radius = r - .826
    arcs = smooth((np.cos(4*a+.7)+.95)*.83)
    marks = abs((a*64/np.pi + .5) % 1 - .5)
    notch = abs((a*8/np.pi + .5) % 1 - .5)
    emit(.48*arcs*bell((radius-.014)/.0023), cold)
    emit(.67*arcs*bell(radius/.009)*bell(marks/.058), blue)
    emit(.68*bell((abs(radius)+notch*.37-.028)/.0031), cold)
    emit(.88*bell(radius/.007)*bell(notch/.018), np.ones(3))
    emit(.32*bell(radius/.061)*bell(notch/.09), cold)

    # Short-lived stardust belongs to the same pulse, with no flicker or repeats.
    rng = np.random.default_rng(2320)
    for _ in range(780):
        x, y = rng.integers(0, [1024,512])
        if r[y,x] < .68:
            continue
        y0, y1, x0, x1 = max(0,y-4), y+5, max(0,x-4), x+5
        yy, xx = np.mgrid[y0:min(y1,512), x0:min(x1,1024)]
        rr = np.hypot(xx-x, yy-y)
        light[y0:y1,x0:x1] += (.85*bell(rr/.68)+.21*bell(rr/2.15))[...,None] * rng.uniform(.35,1)

    light = 1-np.exp(-light)
    light[:,:,2] *= .83-.14*np.sin(3*a + phase)
    light[:,:,1] *= 1+.12*np.sin(3*a + phase)
    alpha = smooth((r-.59)/.16)
    write("Gate", light, alpha)


def spark():
    x, y = mesh(64, 64)
    r = np.hypot(x,y)
    flare = (bell(y/.033)*bell(x/.45) + bell(x/.032)*bell(y/.62))
    glow = 1.7*bell(r/.092)+.57*bell(r/.19)+.23*bell(r/.54)+.84*flare
    write("Spark", np.ones((*r.shape, 3)), np.minimum(glow,1)*smooth((1-r)*4))


def preview(path):
    """Composite the actual Lua frame tree at the pulse crest over a neutral sky."""
    from lupa.lua51 import LuaRuntime

    rt = LuaRuntime(unpack_returned_tuples=True)
    m = rt.execute("""
        local m = dofile('tests/Client.lua')
        local z = {db={}}
        assert(loadfile('Zuber/Aura.lua'))('Zuber', z)
        UIParent:SetSize(1280,720)
        assert(z.PreviewAura())
        m.advance(.49)
        return m
    """)
    x, y = mesh(1280, 720)
    canvas = np.array([.035, .049, .096]) + bell(np.hypot(x,y-.5)*1.12)[...,None] * [.12, .19, .29]
    for i in range(1, len(m.frames)+1):
        t = m.frames[i]
        if t.kind != "Texture" or not t.IsVisible(t):
            continue
        left, bottom, width, height = t.GetRect(t)
        u, v = round(left), round(720-bottom-height)
        w, h = round(width), round(height)
        texture = ART / (t.path.split("\\")[-1] + ".tga")
        with Image.open(texture) as im:
            image = np.array(im.resize((w,h), Image.Resampling.BILINEAR))/255
        layer = image[max(0,-v):min(h,720-v), max(0,-u):min(w,1280-u)]
        if layer.size == 0:
            continue
        screen = canvas[max(0,v):v+h, max(0,u):u+w]
        alpha = layer[:,:,3:4] * t.parent.alpha
        if t.blendMode != "ADD":
            screen *= 1-alpha
        screen += layer[:,:,:3] * [t.color[j] for j in (1,2,3)] * alpha
    Image.fromarray(np.clip(canvas*255,0,255).astype("uint8")).save(path)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview", type=Path)
    args = parser.parse_args()
    ART.mkdir(parents=True, exist_ok=True)
    veil()
    gate()
    spark()
    if args.preview:
        preview(args.preview)
