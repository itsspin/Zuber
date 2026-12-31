"""Rebuild the original Zuber UI glyphs and portal mark with Python and Pillow."""

from math import cos, pi, sin, tau
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, ImageOps


ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "Zuber" / "Art"
AA = 8
SIZE = 64
S = AA * SIZE / 24


def point(x, y):
    return round(x * S), round(y * S)


def arc(x, y, radius, start=0, end=360):
    n = max(2, round(abs(end - start) / 4))
    for i in range(n + 1):
        a = (start + (end - start) * i / n) * pi / 180
        yield x + radius * cos(a), y + radius * sin(a)


def bezier(a, b, c, d):
    for i in range(25):
        t, u = i / 24, 1 - i / 24
        yield tuple(u**3*w + 3*u*u*t*x + 3*u*t*t*y + t**3*z for w, x, y, z in zip(a, b, c, d))


class Glyph:
    def __init__(self):
        self.mask = Image.new("L", (SIZE * AA, SIZE * AA))
        self.draw = ImageDraw.Draw(self.mask)

    def line(self, *points, width=2, fill=False):
        coords = [point(x, y) for x, y in points]
        if fill:
            self.draw.polygon(coords, 255)
        thickness = round(width * S)
        r = thickness // 2
        self.draw.line(coords, 255, thickness)
        for x, y in coords:
            self.draw.ellipse((x - r, y - r, x + r, y + r), 255)

    def ring(self, x, y, radius, width=2):
        r = radius + width / 2
        self.draw.ellipse((*point(x - r, y - r), *point(x + r, y + r)), outline=255, width=round(width * S))

    def render(self):
        # Keep RGB white even under zero alpha for smooth vertex-color tinting.
        texture = Image.new("RGBA", (SIZE, SIZE), "white")
        texture.putalpha(self.mask.resize(texture.size, Image.Resampling.LANCZOS))
        return texture


def glyphs():
    g = Glyph()
    g.line(*arc(12, 10, 7.5, 180, 360),
           *bezier((19.5, 10), (19.5, 14.6), (15.1, 19.2), (12, 21.6)),
           *bezier((12, 21.6), (8.9, 19.2), (4.5, 14.6), (4.5, 10)))
    g.ring(12, 10, 2.7, 1.9)
    yield "Pin", g.render()

    g = Glyph()
    g.ring(12, 12, 9.25)
    g.ring(12, 12.65, 2.5)
    g.line((2.9, 10.2), (7, 10.2), (9.75, 11.6))
    g.line((21.1, 10.2), (17, 10.2), (14.25, 11.6))
    g.line((12, 15.2), (12, 21.1), width=2.5)
    yield "Wheel", g.render()

    star = []
    for i in range(10):
        a, r = i * pi / 5 - pi / 2, 10 if i % 2 == 0 else 5.1
        star.append((12 + r * cos(a), 12.7 + r * sin(a)))
    for filled in (False, True):
        g = Glyph()
        g.line(*star, star[0], width=1.85, fill=filled)
        yield "StarFill" if filled else "Star", g.render()

    g = Glyph()
    g.ring(10.25, 10.25, 7.35)
    g.line((15.6, 15.6), (21, 21), width=2.4)
    yield "Search", g.render()

    g = Glyph()
    g.line((4.45, 4.45), (19.55, 19.55), width=2.35)
    g.line((4.45, 19.55), (19.55, 4.45), width=2.35)
    yield "X", g.render()

    g = Glyph()
    gear = []
    for i in range(8):
        for angle, radius in [(-12, 7.45), (-8, 9.55), (8, 9.55), (12, 7.45)]:
            a = (45*i + angle) * pi / 180
            gear.append((12 + radius * cos(a), 12 + radius * sin(a)))
    g.line(*gear, gear[0], width=1.8)
    g.ring(12, 12, 3.25, 1.9)
    yield "Cog", g.render()

    for name, direction in (("Next", 1), ("Prev", -1)):
        g = Glyph()
        g.line((12 - 4*direction, 4), (12 + 4*direction, 12), (12 - 4*direction, 20), width=2.35)
        yield name, g.render()

    g = Glyph()
    g.line(*arc(12, 12, 8.75, 192, 336))
    g.line((20.4, 3.4), (20.4, 8.8), (15, 8.8))
    g.line(*arc(12, 12, 8.75, 12, 156))
    g.line((3.6, 20.6), (3.6, 15.2), (9, 15.2))
    yield "Refresh", g.render()

    g = Glyph()
    g.line((7, 3), (7, 21))
    g.line((2.8, 7.2), (7, 3), (11.2, 7.2))
    g.line((17, 3), (17, 21))
    g.line((12.8, 16.8), (17, 21), (21.2, 16.8))
    yield "Sort", g.render()

    g = Glyph()
    g.line((3, 12.6), (9.2, 18.7), (21, 5.9), width=2.35)
    yield "Check", g.render()

    g = Glyph()
    g.line(*arc(6, 6.5, 3.5, 180, 270), *arc(18, 6.5, 3.5, 270, 360),
           *arc(18, 14.5, 3.5, 0, 90), (10, 18), (4.1, 21.5), (4.55, 17.7),
           *arc(6, 14.5, 3.5, 115, 180), (2.5, 6.5))
    yield "Message", g.render()

    g = Glyph()
    g.ring(12, 12, 9.3)
    g.line((12, 6.6), (12, 12), (15.9, 14.2))
    yield "Clock", g.render()

    g = Glyph()
    g.ring(9, 7.6, 4)
    g.line((2.4, 20.3), *arc(6.7, 19.2, 4.3, 180, 270),
           *arc(11.3, 19.2, 4.3, 270, 360), (15.6, 20.3))
    g.line(*arc(15.4, 7.6, 4, -75, 75))
    g.line(*arc(17.3, 19.2, 4.3, -81, 0), (21.6, 20.3))
    yield "Users", g.render()

    g = Glyph()
    g.line((3, 12), (21, 12), width=2.25)
    yield "Minus", g.render()
    g.line((12, 3), (12, 21), width=2.25)
    yield "Plus", g.render()

    g = Glyph()
    for i in range(4):
        x = 3.9 + i * 5.4
        g.line((x, 16 - 4*i), (x, 19.8), width=3.15)
    yield "Signal", g.render()

    g = Glyph()
    g.line((3, 12), (21, 12))
    g.line((14, 5), (21, 12), (14, 19))
    yield "Arrow", g.render()

    g = Glyph()
    g.ring(12, 12, 9.3)
    g.line((7.7, 12.3), (10.75, 15.4), (16.5, 9.05))
    yield "TickCircle", g.render()


def portal():
    # All measurements below use a 128-unit artboard.
    n = 128 * AA
    size = (n, n)
    mask = lambda: Image.new("L", size)
    gradient = Image.linear_gradient("L").resize(size)

    def xy(x, y):
        return round(AA*x), round(AA*y)

    def disc(r):
        alpha = mask()
        ImageDraw.Draw(alpha).ellipse((*xy(64-r, 64-r), *xy(64+r, 64+r)), 255)
        return alpha

    def bloom(alpha, color, blur=0, strength=1):
        if blur:
            alpha = alpha.filter(ImageFilter.GaussianBlur(blur * AA))
        if strength != 1:
            alpha = alpha.point(lambda px: px * strength)
        canvas.paste(color, mask=alpha)

    canvas = ImageOps.colorize(gradient, "#51899d", "#2a265c")
    bloom(ImageChops.invert(gradient), "#8cefe9", strength=.38)
    bloom(disc(61.3), ImageOps.colorize(gradient, "#183147", "#100e26"))
    bloom(disc(58.8), ImageOps.colorize(gradient, "#0d1a30", "#100e29"))

    # Tilt the ellipse, then vary the thickness over a full revolution.
    angle = .49
    def loop(a, pad):
        x, y = (35 + pad) * cos(a), (50 + pad) * sin(a)
        return xy(64 + x*cos(angle) - y*sin(angle), 64 + x*sin(angle) + y*cos(angle))

    def orbit(width):
        alpha = mask()
        draw = ImageDraw.Draw(alpha)
        for sign, value in ((1, 255), (-1, 0)):
            points = []
            for i in range(256):
                t = tau * i / 256
                points.append(loop(t, sign * width * (1 + .34 * sin(2*t + 1))))
            draw.polygon(points, value)
        return alpha

    ring = orbit(3.3)
    light = ImageOps.colorize(gradient, "#57ffe0", "#7774ff", blackpoint=36, whitepoint=195)
    bloom(ring, light, 13, 1.8)
    bloom(ring, light, 4, 1.25)
    bloom(ring, light)
    bloom(orbit(.8), "#e0fffc", strength=.32)

    glass = mask()
    ImageDraw.Draw(glass).polygon([xy(0, 0), xy(128, 0), xy(128, 26),
                                   *(xy(x, y) for x, y in bezier((128, 26), (90, 74), (42, 39), (0, 90)))], 255)
    bloom(ImageChops.multiply(glass, disc(60)), "#cdfffd", strength=.07)

    z = mask()
    ImageDraw.Draw(z).polygon([xy(*p) for p in [
        (43, 39), (96, 39), (90, 51), (54, 77), (87, 77),
        (80, 90), (27, 90), (33, 78), (69, 52), (36, 52),
    ]], 255)
    bloom(ImageChops.offset(z, 0, AA*2), "#020c24", 2.5, 1.7)
    bloom(z, ImageOps.colorize(gradient, "#ffffff", "#d4ecff", blackpoint=120, whitepoint=200))

    spark = mask()
    outline = []
    for i in range(4):
        a = i*pi/2
        for x, y in bezier((1, 0), (.2, .1), (.1, .2), (0, 1)):
            outline.append(xy(99 + 11*(x*cos(a) - y*sin(a)), 30 + 13*(x*sin(a) + y*cos(a))))
    ImageDraw.Draw(spark).polygon(outline, 255)
    bloom(spark, "#57ffe0", 3.8, 2)
    bloom(spark, "#f0fffe")
    canvas.putalpha(disc(63))
    return canvas.resize((128, 128), Image.Resampling.LANCZOS)


def preview(icons, mark):
    sheet = Image.new("RGB", (760, 610), "#091326")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default(size=15)

    def put(texture, x, y, size, tint=None):
        image = texture.resize((size, size), Image.Resampling.LANCZOS)
        sheet.paste(tint or image, (x - size//2, y - size//2), image.getchannel("A"))

    for x, size in zip((95, 255, 390, 500, 594, 676), (128, 80, 56, 40, 32, 20)):
        put(mark, x, 76, size)
    for i, (name, image) in enumerate(icons.items()):
        x, y = 76 + 152*(i % 5), 210 + 110*(i // 5)
        draw.rounded_rectangle((x-70, y-48, x+70, y+54), 15, "#111f35")
        put(image, x-20, y-9, 48, "#edf5ff")
        put(image, x+32, y-9, 20, "#57ffe0")
        draw.text((x, y+32), name, fill="#9ab2cc", font=font, anchor="mm")
    sheet.save(ROOT / "tools" / "icons-preview.png")


if __name__ == "__main__":
    ART.mkdir(parents=True, exist_ok=True)
    icons = dict(glyphs())
    mark = portal()
    for name, image in {**icons, "Mark": mark}.items():
        path = ART / (name + ".tga")
        image.save(path, format="TGA", compression=None)
        header = path.read_bytes()[:18]
        assert header[2] == 2 and header[16:18] == bytes((32, 8)), name
        with Image.open(path) as saved:
            assert saved.mode == "RGBA" and saved.tobytes() == image.tobytes(), name
    preview(icons, mark)
