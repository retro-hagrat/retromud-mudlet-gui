#!/usr/bin/env python3
"""Clean the Raji button art: remove the wind streaks, the sparkles and any other drawing in the ring.

Usage (from the repo root):  python3 tools/theme-art/raji_clean.py
The button is a nine-slice picture: 12 px frame, the edges tile. The gold border (2 px) and the inner frame
(from 10 px in) stay. The ring between them is painted flat. Writes button.png, tab.png and tabActive.png (they are the same
picture). No API call. Needs only Pillow.
"""
import os
from collections import Counter
from PIL import Image

DIR = os.path.join(os.path.dirname(__file__), "..", "..", "src", "resources", "themes", "raji")
RING = (2, 10)  # rows and columns 2 to 9 from each edge: between the gold border and the inner frame

def clean(img):
    img = img.convert("RGB")
    px, w, h = img.load(), img.width, img.height
    ring = [(x, y) for y in range(h) for x in range(w)
            if min(x, y, w - 1 - x, h - 1 - y) in range(*RING)]
    bg = Counter(px[x, y] for x, y in ring).most_common(1)[0][0]
    for x, y in ring:
        px[x, y] = bg
    return img


def main():
    img = clean(Image.open(os.path.join(DIR, "button.png")))
    for name in ("button", "tab", "tabActive"):
        img.save(os.path.join(DIR, name + ".png"))
        print("wrote", name)


if __name__ == "__main__":
    main()
