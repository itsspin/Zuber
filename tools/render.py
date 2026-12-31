"""Render the visible ZuberWindow of a tests/Client.lua instance with Pillow.

Pass the Mock Lua table from a lupa.lua51 runtime to render(). The caller loads
the addon, supplies any sample events and chooses the view before rendering.
"""
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ART = Path(__file__).resolve().parents[1] / "Zuber" / "Art"
STRATA = ("BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN",
          "FULLSCREEN_DIALOG", "TOOLTIP")
LAYERS = ("BACKGROUND", "BORDER", "ARTWORK", "OVERLAY", "HIGHLIGHT")
RESAMPLE = Image.Resampling.LANCZOS


def _items(table):
    return tuple(table[i] for i in range(1, len(table) + 1))


def _asset(path):
    return ART / path.replace("\\", "/").rsplit("/", 1)[-1]


@lru_cache(maxsize=48)
def _texture(path):
    with Image.open(_asset(path).with_suffix(".tga")) as image:
        return image.convert("RGBA")


@lru_cache(maxsize=48)
def _font(path, size):
    font = _asset(path)
    if not font.is_file():
        font = ART / "Vera.ttf"
    return ImageFont.truetype(str(font), size)


def _rgba(color, alpha):
    r, g, b, a = _items(color)
    return tuple(max(0, min(255, round(v * 255))) for v in (r, g, b, a * alpha))


def _paint_texture(canvas, w, box, alpha):
    x, y, width, height = box
    if width <= 0 or height <= 0:
        return
    color = _rgba(w.color, alpha)
    if not w.path:
        image = Image.new("RGBA", (width, height), color)
    else:
        image = _texture(w.path)
        left, right, top, bottom = _items(w.coords)
        if (left, right, top, bottom) != (0, 1, 0, 1):
            image = image.crop((round(min(left, right) * image.width),
                                round(min(top, bottom) * image.height),
                                round(max(left, right) * image.width),
                                round(max(top, bottom) * image.height)))
            if right < left:
                image = image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            if bottom < top:
                image = image.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
        image = image.resize((width, height), RESAMPLE)
        if color != (255, 255, 255, 255):
            image = image.point([round(i * v / 255) for v in color for i in range(256)])
    canvas.alpha_composite(image, (x, y))


def _paint_text(canvas, w, box, alpha, zoom):
    text = w.text
    if not text:
        return
    x, y, width, height = box
    font = _font(w.fontPath, max(1, round(w.fontSize * zoom)))
    if w.textInsets:
        left, right, top, bottom = (round(v * zoom) for v in _items(w.textInsets))
        x, y = x + left, y + top
        width, height = width - left - right, height - top - bottom
    align = "LEFT" if w.kind == "EditBox" else w.justifyH
    lines = text.split("\n")
    if w.wrap and width:
        wrapped = []
        for line in lines:
            current = ""
            for word in line.split():
                longer = (current + " " + word).strip()
                if current and font.getlength(longer) > width:
                    wrapped.append(current)
                    current = word
                else:
                    current = longer
            wrapped.append(current)
        lines = wrapped[:w.maxLines or None]
    ascent, descent = font.getmetrics()
    line_height = ascent + descent + round((w.spacing or 0) * zoom)
    natural_height = line_height * len(lines)
    point = w.points[1].point if len(w.points) else "CENTER"
    if not width:
        width = round(max(font.getlength(line) for line in lines))
        x -= 0 if "LEFT" in point else width if "RIGHT" in point else width // 2
    if not height:
        height = natural_height
        y -= 0 if "TOP" in point else height if "BOTTOM" in point else height // 2
    if width <= 0 or height <= 0:
        return
    top = {"TOP": 0, "BOTTOM": height-natural_height}.get(w.justifyV, (height-natural_height)//2)
    hpos, anchor = {"LEFT": (0, "ls"), "RIGHT": (width, "rs")}.get(align, (width//2, "ms"))
    # The vertical line box includes the font's ascenders and descenders. Permit
    # slight vertical overhang for labels whose explicit height is the em size.
    pad = round(zoom * 2)
    surface = Image.new("RGBA", (width, height + 2*pad))
    draw = ImageDraw.Draw(surface)
    for i, line in enumerate(lines):
        if w.kind != "EditBox" and font.getlength(line) > width + 1:
            while line and font.getlength(line + "...") > width:
                line = line[:-1]
            line += "..."
        baseline = pad + top + ascent + i * line_height
        if w.shadowOffset and w.shadowColor:
            dx, dy = _items(w.shadowOffset)
            draw.text((hpos+round(dx*zoom), baseline-round(dy*zoom)), line,
                      font=font, anchor=anchor, fill=_rgba(w.shadowColor, alpha))
        draw.text((hpos, baseline), line, font=font, anchor=anchor, fill=_rgba(w.textColor, alpha))
    canvas.alpha_composite(surface, (x, y-pad))


def render(M, out_path, scale=1.5, root_name="ZuberWindow"):
    """Save and return the visible window as an RGB image with a 16-unit margin."""
    frames = _items(M.frames)
    root = next((w for w in frames if w.name == root_name), None)
    if root is None or not root.IsVisible(root):
        raise ValueError(f"Open {root_name} before rendering")
    x0, y0, width, height = root.GetRect(root)
    margin, zoom = 16, scale * 2
    size = (round((width+2*margin)*scale), round((height+2*margin)*scale))
    canvas = Image.new("RGBA", (size[0]*2, size[1]*2), "#060C15")
    draws = []
    for index, w in enumerate(frames):
        if w.kind not in ("Texture", "FontString", "EditBox") or not w.IsVisible(w):
            continue
        parent, alpha = w, 1
        while parent is not None:
            alpha *= parent.alpha
            if parent.name == root_name:
                break
            parent = parent.parent
        if parent is None or not alpha:
            continue
        frame = w.parent if w.region else w
        layer = w.layer if w.region else "OVERLAY"
        key = (STRATA.index(frame.strata), frame.level, LAYERS.index(layer), w.sublevel, index)
        draws.append((key, w, alpha))
    for _, w, alpha in sorted(draws):
        x, y, wide, high = w.GetRect(w)
        # Lua anchors measure up from the bottom. Pillow measures down from the top.
        left, top = x - x0 + margin, y0 + height - y - high + margin
        x, y = round(left * zoom), round(top * zoom)
        box = (x, y, round((left+wide)*zoom)-x, round((top+high)*zoom)-y)
        if w.kind == "Texture":
            _paint_texture(canvas, w, box, alpha)
        else:
            _paint_text(canvas, w, box, alpha, zoom)
    result = canvas.convert("RGB").resize(size, RESAMPLE)
    result.save(out_path, format="PNG")
    return result
