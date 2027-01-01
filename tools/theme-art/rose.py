#!/usr/bin/env python3
"""Draw the compass rose pictures in code, one set per theme, in the colours of src/scripts/theme/presets.lua.

Usage (from the repo root):  python3 tools/theme-art/rose.py [--theme wood]
Writes src/resources/rose/<theme>/plate.png (ring, eight dim points, dim up and down arrows) and lit_<direction>.png (one
point or arrow, bright, on a clear background). The GUI shows a lit picture on top of the plate for each exit of the room.
Needs only Pillow, no API key. Drawn at 96 px and scaled 2x with no smoothing, so it stays pixel art.
"""
import argparse, math, os, re
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
PRESETS = os.path.join(ROOT, "src", "scripts", "theme", "presets.lua")
OUT = os.path.join(ROOT, "src", "resources", "rose")
N, C, SCALE = 96, 48, 2
# direction -> angle in degrees clockwise from north, long tip (cardinal) or short tip, half width of the base
DIRS = {
    "north": (0, 42, 7), "east": (90, 42, 7), "south": (180, 42, 7), "west": (270, 42, 7),
    "northeast": (45, 30, 5), "southeast": (135, 30, 5), "southwest": (225, 30, 5), "northwest": (315, 30, 5),
}


def load_palettes():
    text = open(PRESETS).read()
    out = {}
    for m in re.finditer(r'name = "(\w+)".*?colors = \{(.*?)\n        \},', text, re.S):
        cols = {k: tuple(int(x) for x in v.split(",")) for k, v in
                re.findall(r"^\s+(\w+) = \{ (\d+, \d+, \d+) \},", m.group(2), re.M)}
        out[m.group(1)] = cols
    return out


def mix(a, b, t):
    return tuple(int(round(a[i] * (1 - t) + b[i] * t)) for i in range(3))


def pt(angle, r):
    a = math.radians(angle)
    return (C + r * math.sin(a), C - r * math.cos(a))


def halves(key):
    """The two triangles of a point: the tip, the centre, and the base corner on each side."""
    angle, tip, half = DIRS[key]
    t, b = pt(angle, tip), pt(angle, 9)
    left, right = pt(angle - 90, half), pt(angle + 90, half)
    base_l, base_r = (b[0] + left[0] - C, b[1] + left[1] - C), (b[0] + right[0] - C, b[1] + right[1] - C)
    return [t, (C, C), base_l], [t, (C, C), base_r]


def draw_point(d, key, light, dark, edge):
    l, r = halves(key)
    d.polygon(l, fill=dark)
    d.polygon(r, fill=light)
    d.line([l[0], l[2], (C, C), r[2], r[0], l[0]], fill=edge, width=1)


def arrow(d, key, fill, edge):
    """Up or down marker in a free corner outside the ring: up top left, down bottom left."""
    y = 4 if key == "up" else 91
    s = 1 if key == "up" else -1
    d.polygon([(10, y), (17, y + 8 * s), (3, y + 8 * s)], fill=fill, outline=edge)
    d.rectangle([8, min(y + 8 * s, y + 13 * s), 12, max(y + 8 * s, y + 13 * s)], fill=fill, outline=edge)


def plate(p):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ring, dim, edge = mix(p["border"], p["text"], 0.3), mix(p["surfaceAlt"], p["border"], 0.8), mix(p["border"], p["text"], 0.4)
    d.ellipse([C - 45, C - 45, C + 45, C + 45], outline=ring, width=2)
    d.ellipse([C - 37, C - 37, C + 37, C + 37], outline=mix(p["surface"], ring, 0.5), width=1)
    for i in range(32):  # small ticks between the two rings
        a = i * 360 / 32
        d.line([pt(a, 38), pt(a, 44)], fill=mix(p["surface"], ring, 0.7 if i % 4 == 0 else 0.4), width=1)
    for key in DIRS:
        draw_point(d, key, mix(dim, p["text"], 0.12), dim, edge)
    for key in ("up", "down"):
        arrow(d, key, dim, edge)
    d.polygon([pt(0, 47), pt(-5, 40), pt(5, 40)], fill=p["accent"])  # a mark on the ring at north
    d.ellipse([C - 5, C - 5, C + 5, C + 5], fill=p["accent"], outline=edge)
    d.ellipse([C - 2, C - 2, C + 2, C + 2], fill=p["surface"])
    return img


def lit(p, key):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if key in ("up", "down"):
        arrow(d, key, mix(p["accent"], (255, 255, 255), 0.35), mix(p["accent"], p["text"], 0.6))
        return img
    bright = mix(p["accent"], (255, 255, 255), 0.35)
    draw_point(d, key, bright, p["accent"], mix(p["accent"], p["text"], 0.6))
    d.ellipse([C - 5, C - 5, C + 5, C + 5], fill=p["accent"], outline=mix(p["accent"], p["text"], 0.6))
    d.ellipse([C - 2, C - 2, C + 2, C + 2], fill=p["surface"])
    return img


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.resize((N * SCALE, N * SCALE), Image.NEAREST).save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--theme")
    ap.add_argument("--out", default=OUT)
    a = ap.parse_args()
    pals = load_palettes()
    for name, p in pals.items():
        if a.theme and name != a.theme:
            continue
        save(plate(p), os.path.join(a.out, name, "plate.png"))
        for key in list(DIRS) + ["up", "down"]:
            save(lit(p, key), os.path.join(a.out, name, "lit_%s.png" % key))
        print("wrote", name)


if __name__ == "__main__":
    main()
