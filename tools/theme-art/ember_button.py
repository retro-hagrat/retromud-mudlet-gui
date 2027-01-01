#!/usr/bin/env python3
"""Draw the sosel button, tab and tabActive pictures in code: a quiet dark-basalt frame, empty, with a small cluster of jungle trees on the top edge.

Usage (from the repo root):  python3 tools/theme-art/ember_button.py [--out-dir DIR]
Writes src/resources/themes/sosel/{button,tab,tabActive}.png, each 240x48 with 12 px nine-slice edges. No API call.
The top and bottom edges tile every 216 px, so a normal button shows a single cluster and the rest of the edge is bare basalt.
The bottom edge and the sides carry nothing. The slices must match NINE in src/scripts/theme/logic.lua (12 on every side).
"""
import argparse, os, sys
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from generate import OUT, derive_tabs, load_palettes, worst_contrast  # noqa: E402

W, H, S = 240, 48, 12
REPEAT = W - 2 * S                       # 216
DARK, GOLD = (14, 9, 8), (122, 86, 52)
BASALT = [(36, 22, 18), (32, 19, 16), (32, 19, 16), (32, 19, 16), (30, 18, 15), (30, 18, 15), (28, 17, 14), (28, 17, 14)]  # 8 rows, outer to inner
CANOPY, LIGHT, TRUNK = (58, 98, 50), (98, 146, 72), (96, 64, 40)
# three small jungle trees with broad canopies, bottoms on the same line (8 rows): 'g' leaves, 'l' sunlit leaves, 't' trunk
TREES = [
    (0, ["...lllll...", ".lgggggggl.", "ggggggggggg", ".ggggggggg.", ".....tt....", ".....tt....", ".....tt....", ".....tt...."]),
    (14, [".....", ".....", ".....", "..lll..", ".ggggg.", "ggggggg", "...t...", "...t..."]),
    (24, ["...lll...", ".lggggggl.", "gggggggggg", "..gggggg..", "....tt....", "....tt....", "....tt....", "....tt...."]),
]
TREES_X = 120                            # where the cluster starts along the 216 px repeat


def build(pal):
    img = Image.new("RGB", (W, H), pal["surfaceAlt"]); px = img.load()
    for y in range(H):
        for x in range(W):
            dx, dy = max(S - x, 0, x - (W - S - 1)), max(S - y, 0, y - (H - S - 1))
            t = max(dx, dy)                   # 0 = flat centre; 1..12 = rings going out
            if t == 0: continue
            px[x, y] = DARK if t in (1, 12) else pal["border"] if t == 2 else GOLD if t == 11 else BASALT[10 - t]
    for dx0, rows in TREES:                   # the trees, in the top band rows 0..7 (y = 2..9)
        for r, row in enumerate(rows):
            for c, ch in enumerate(row):
                if ch != ".":
                    px[S + (TREES_X + dx0 + c) % REPEAT, 2 + r] = {"g": CANOPY, "l": LIGHT, "t": TRUNK}[ch]
    return img


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--out-dir", help="write here instead of the theme folder")
    a = ap.parse_args()
    pal = load_palettes()["sosel"]
    btn = build(pal)
    tab, active = derive_tabs(btn, pal)
    d = a.out_dir or os.path.join(OUT, "sosel")
    os.makedirs(d, exist_ok=True)
    for name, im in (("button", btn), ("tab", tab), ("tabActive", active)):
        im.save(os.path.join(d, name + ".png"))
    print(f"wrote button, tab, tabActive to {d}; colours {len(set(btn.getdata()))}, worst text contrast {worst_contrast(btn, 'button', pal):.1f}")


if __name__ == "__main__":
    main()
