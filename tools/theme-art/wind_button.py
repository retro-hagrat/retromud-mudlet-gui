#!/usr/bin/env python3
"""Draw the raji button, tab and tabActive pictures in code: a calm twilight-sky frame with a few drifting wind streaks.

Usage (from the repo root):  python3 tools/theme-art/wind_button.py [--out-dir DIR]
Writes src/resources/themes/raji/{button,tab,tabActive}.png, each 120x48 with 12 px nine-slice edges. No API call.
The generated sun-and-arch frame repeated one big circle every 24 px along the top edge and looked busy. The top and
bottom edges here repeat every 96 px (four times longer) and carry only two thin gusts, a curl and three stars.
The slices must match NINE in src/scripts/theme/logic.lua (12 on every side).
"""
import argparse, math, os, sys
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from generate import OUT, derive_tabs, load_palettes, worst_contrast  # noqa: E402

W, H, S = 120, 48, 12          # picture size and nine-slice edge
REPEAT = W - 2 * S             # 96: the top and bottom edges tile at this width
DARK, GOLD = (18, 16, 38), (150, 118, 60)
SKY = [(40, 36, 78), (34, 30, 68), (34, 30, 68), (34, 30, 68), (32, 29, 62), (32, 29, 62), (30, 28, 58), (30, 28, 58)]  # 8 sky rows, outer to inner
GUST_TAIL, GUST_HEAD = (84, 76, 140), (200, 196, 236)   # lavender, dim to bright
AIR_TAIL, AIR_HEAD = (50, 110, 120), (110, 214, 190)    # turquoise, dim to bright
STAR = (224, 218, 246)
STEPS = 4                                               # colour steps along a streak, to keep the palette small


def lerp(a, b, t):
    t = round(t * (STEPS - 1)) / (STEPS - 1)
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def band(pal):
    """The top band's sky rows: (x mod REPEAT, row 0..7) -> colour or None. Everything a wind streak paints is listed here."""
    dots = {}
    def streak(x0, x1, row0, amp, tail, head):
        for x in range(x0, x1 + 1):
            t = (x - x0) / (x1 - x0)
            dots[x % REPEAT, round(row0 + amp * math.sin(2 * math.pi * t))] = lerp(tail, head, t)
    streak(6, 60, 3.0, 1.5, GUST_TAIL, GUST_HEAD)          # a long gust that rises and falls once
    for p in [(61, 4), (62, 4), (63, 3), (64, 3), (65, 4), (65, 5), (64, 6), (63, 6)]:  # it curls at the head
        dots[p] = GUST_HEAD
    streak(52, 90, 5.6, 0.9, AIR_TAIL, AIR_HEAD)           # a lower, cooler one that starts under the curl
    for x in range(12, 21): dots[x, 6] = lerp(GUST_TAIL, GUST_HEAD, 0.2)   # a short wisp on its own
    for p in [(30, 1), (77, 2), (92, 1)]: dots[p] = STAR
    return dots


def build(pal):
    fill = pal["surfaceAlt"]
    img = Image.new("RGB", (W, H), fill); px = img.load()
    dots = band(pal)
    for y in range(H):
        for x in range(W):
            dx, dy = max(S - x, 0, x - (W - S - 1)), max(S - y, 0, y - (H - S - 1))
            t = max(dx, dy)                       # 0 = the flat centre; 1..12 = rings going out
            if t == 0: continue
            if t == 1: c = DARK
            elif t == 2: c = pal["border"]
            elif t == 11: c = GOLD
            elif t == 12: c = DARK
            else: c = SKY[10 - t]                 # t 10..3 -> rows 0..7 going in
            if dy >= dx and S <= x < W - S:       # top or bottom edge: the streaks, the bottom one shifted half a repeat
                up = y < S
                row = 10 - t if True else 0
                key = ((x - S + (0 if up else REPEAT // 2)) % REPEAT, row if up else 7 - row)
                if 3 <= t <= 10 and key in dots: c = dots[key]
            elif dx > dy and S <= y < H - S and 3 <= t <= 10:   # left or right edge: one faint vertical wisp and a star
                col, v = (x if x < S else W - 1 - x) - 2, (y - S) % (H - 2 * S)
                if col == 3 and 4 <= v <= 13: c = lerp(GUST_TAIL, GUST_HEAD, (v - 4) / 9 * 0.5)
                if col == 5 and v == 19: c = STAR
            px[x, y] = c
    return img


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--out-dir", help="write here instead of the theme folder")
    a = ap.parse_args()
    pal = load_palettes()["raji"]
    btn = build(pal)
    tab, active = derive_tabs(btn, pal)
    d = a.out_dir or os.path.join(OUT, "raji")
    os.makedirs(d, exist_ok=True)
    for name, im in (("button", btn), ("tab", tab), ("tabActive", active)):
        im.save(os.path.join(d, name + ".png"))
    print(f"wrote button, tab, tabActive to {d}; colours {len(set(btn.getdata()))}, worst text contrast {worst_contrast(btn, 'button', pal):.1f}")


if __name__ == "__main__":
    main()
