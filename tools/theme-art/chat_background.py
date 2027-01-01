#!/usr/bin/env python3
"""Make the chat panel background of a theme: one large painterly picture, shown once and centred (not tiled).

Usage (from the repo root):
  python3 tools/theme-art/chat_background.py --theme raji            # Runware call, writes src/resources/themes/raji/chat.png
  python3 tools/theme-art/chat_background.py --theme raji --dry-run  # print the prompt, no call
  python3 tools/theme-art/chat_background.py --theme raji --from-raw # redo the darkening from the saved download, no call
  python3 tools/theme-art/chat_background.py --selftest
The key: the environment variable RUNWARE_API_KEY, else the first line of ~/.config/retromud-gui/runware.key (must not be readable by
others: chmod 600). Never put the key in the repo or on a command line. Options: --size WxH (multiples of 64, default 1024x1536),
--dim 0..1 (how far the picture is pulled toward the theme's surface colour so text stays readable, default 0.55), --seed N.
Mudlet centres the picture and does not scale it (mode 2), so a panel larger than the picture shows the plain colour around it and a
smaller panel crops it evenly on every side. That is why the picture is made larger than any panel needs.
Needs Pillow. The raw download is kept in tmp/theme-art-raw/ (ignored by git).
"""
import argparse, io, os, stat, sys, uuid
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from generate import OUT, RAW, call_runware, download, load_palettes  # noqa: E402

KEYFILE = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "retromud-gui", "runware.key")
STYLE = ("painterly digital painting, soft visible brush strokes, rich atmospheric concept art, dreamy, calm, low contrast, "
         "dark and moody with a soft glow, tall vertical composition, no text, no letters")
STYLE_LIGHT = ("painterly digital painting, soft visible brush strokes, rich atmospheric concept art, dreamy, calm, low contrast, "
               "bright airy high-key light, pale and luminous, tall vertical composition, no text, no letters")  # for the one light theme
LIGHT = {"welstar"}
NEGATIVE = ("pixel art, 8-bit, text, letters, watermark, signature, frame, border, photo, photorealistic, harsh contrast, busy, cluttered, "
            "people, faces, characters, bright, cartoon")
SCENE = {
    "raji": "a twilight sky over an endless sea of clouds, a huge crescent moon and the first stars, soft gold light on the cloud edges, "
            "a faint brass djinn lamp far below with a slow curl of turquoise smoke rising through the clouds, deep indigo and violet "
            "with touches of turquoise and gold, Arabian Nights, air and wind",
    "welstar": "a sunlit white marble colonnade and a laurel arch, gold trim on the columns, royal blue banners, a soft blue sky beyond, "
               "warm morning light, white marble and gold and royal blue, calm and noble, paladin temple",
    "crypt": "the wall of a vast underground cavern seen from a ledge, rough jagged black rock in broken terraces, tall stalagmite pillars, thick veins of gold ore and pale glowing crystals in the rock, a faint orange magma glow and mist low in the picture, irregular and asymmetrical, no tunnel, no central opening, no sky, deep black and a little violet",
    "sosel": "a hot humid monsoon jungle of gigantic trees seen from among the branches, a colourful fortress with red and gold roofs and lanterns built in the trees, rope bridges, heavy warm rain clouds, dense green leaves, jade green and deep red and a little gold",
    "wysoom": "the deep ocean with shafts of light from the surface, coral silhouettes, a distant shark fin, deep sea blue and cyan, calm",
    "perdow": "a gloomy swamp of thorny vines and carnivorous plant silhouettes, a dim toxic green glow, a few crimson flower maws, near-black green",
}


# the party panel: a wide picture of the planet's capital city seen from the outerworld (the city is my pick, see the session notes)
CITY = {
    "raji": "a city of Arabian domes and slender minarets built on top of a huge slowly drifting asteroid, a few smaller rock islands nearby, blue lightning arcing in dark storm clouds around it, wind-torn banners, a gold sun glow behind the clouds, sea of clouds below",
    "welstar": "Keystone City, a city of white marble and gold in concentric rings around a great central tower, a domed hall of law on a broad stair, royal blue banners, laurel terraces on a sunlit limestone plateau, soft blue sky",
    "crypt": "Igneous City, a city built on the floor and walls of an immense underground cavern, rough black stone towers and terraces cut into the rock, warm lantern light in many windows, a glowing river of orange magma running beneath it, gold ore veins in the cavern walls, no sky, a dark cavern roof lost in shadow",
    "sosel": "Edon, a bright colourful city of fortresses and halls built among the branches of gigantic jungle trees, rope bridges and lantern-hung walkways, red and gold and jade green roofs in Asian style, silk banners, humid mist, monsoon clouds, the jungle floor far below in shadow",
    "wysoom": "Sauronan, a large circular city on the sea floor, ringed streets and round plazas arranged in concentric circles around a grand central hall, sprawling coral and shell and pale stone buildings, carved coral walls, glowing sea lanterns, shoals of fish, shafts of cyan light from the surface far above, seen from above and afar",
    "perdow": "Scarrowfell, a dark walled city built against the side of a jagged mountain range like monster's teeth, one single enormous gate in a tall curtain wall, towers and a sorcerer's keep rising up the mountain side, a few dim warm windows, wyrms circling the peaks, poison green mist and storm clouds, no sun",
}
# the compass panel: open country of the planet, a road or ridge running to a far horizon. Calm, low contrast: the rose and eight buttons sit on top.
PLANET = {
    "raji": "a sea of twilight clouds with a few floating rock islands and a thin stone bridge running away to a far glowing horizon, indigo and violet sky with gold cloud edges, turquoise wisps",
    "welstar": "gentle green laurel hills and a white marble road winding away to a far golden horizon, soft blue sky, a few white columns and cypress trees, warm morning light",
    "crypt": "inside a large dark cavern, a wide underground river of flowing glowing orange magma winding away into the distance, pits of yellow sulphur with pale yellow vapour rising around it, rough black rock banks, stalactites on the cavern roof, no sky, deep black with orange and sulphur yellow glow",
    "sosel": "a dense prehistoric jungle with giant ferns, cycads and huge tree trunks, a faint muddy path running into the green gloom, shafts of dim orange light from a far volcano glow, a huge dinosaur half hidden among the ferns in the middle distance, only its eye and the outline of its head and back visible, lurking, watching the path, dark jungle green and basalt black with touches of ember orange",
    "wysoom": "a calm sea floor plain of pale sand and coral, a winding path of shells leading to a far glowing reef, shafts of cyan light from above, deep sea blue",
    "perdow": "a dark bog track of black mud winding between twisted trees into poison green mist, a few glowing red flowers, near-black green, toxic green glow on the horizon",
}
KINDS = {"chat": (SCENE, "1024x1536", 0.55), "party": (CITY, "1792x768", 0.55), "compass": (PLANET, "1024x1024", 0.6)}
STARS = " Wide landscape seen from a little above, the path leading the eye to the horizon, the middle of the picture calm and uncluttered."
WIDE = " Wide landscape view of the whole city in its terrain, seen from far away outside it."


def prompt(theme, kind="chat"):
    body = KINDS[kind][0][theme] + {"party": WIDE, "compass": STARS}.get(kind, "")
    return f"{STYLE_LIGHT if theme in LIGHT else STYLE}. {body}"


def dim(img, surface, amount):
    """Pull the picture toward the theme's surface colour. Uniform, plus a little more in the middle third of the width where most text sits."""
    img = img.convert("RGB"); w, h = img.size
    flat = Image.new("RGB", img.size, tuple(surface))
    mask = Image.new("L", (w, 1))
    for x in range(w):
        t = abs(x / (w - 1) - 0.5) * 2                       # 0 in the middle, 1 at the sides
        mask.putpixel((x, 0), round(255 * min(1.0, amount + 0.12 * (1 - t))))
    return Image.composite(flat, img, mask.resize((w, h)))


def key():
    if os.environ.get("RUNWARE_API_KEY"): return os.environ["RUNWARE_API_KEY"]
    try:
        if os.stat(KEYFILE).st_mode & (stat.S_IRWXG | stat.S_IRWXO):
            sys.exit(f"{KEYFILE} is readable by others: run chmod 600 on it")
        return open(KEYFILE, encoding="utf-8").readline().strip() or sys.exit(f"{KEYFILE} is empty")
    except FileNotFoundError:
        sys.exit(f"No Runware key: set RUNWARE_API_KEY, or put the key on the first line of {KEYFILE} (chmod 600)")


def selftest():
    src = Image.new("RGB", (64, 96), (250, 250, 250))
    out = dim(src, (30, 28, 58), 0.55)
    assert out.size == src.size
    mid, side = out.getpixel((32, 48)), out.getpixel((0, 48))
    assert all(a < b for a, b in zip(mid, (250, 250, 250))) and sum(mid) < sum(side), "darker, most in the middle"
    assert dim(src, (30, 28, 58), 1.0).getpixel((0, 0)) == (30, 28, 58), "amount 1 = the flat colour"
    assert "pixel art" in NEGATIVE and set(SCENE) == set(CITY) == set(PLANET) == set(load_palettes()) - {"wood"}, "every planet has a scene"
    print("selftest ok")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--theme", default="raji"); ap.add_argument("--kind", default="chat", choices=list(KINDS)); ap.add_argument("--size")
    ap.add_argument("--dim", type=float); ap.add_argument("--seed", type=int)
    ap.add_argument("--dry-run", action="store_true"); ap.add_argument("--from-raw", action="store_true"); ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--out", help="write here instead of the theme folder")
    a = ap.parse_args()
    if a.selftest: return selftest()
    if a.theme not in SCENE: sys.exit(f"no scene for {a.theme!r} (known: {', '.join(SCENE)})")
    DIM = KINDS[a.kind][2] if a.dim is None else a.dim
    w, h = (int(x) for x in (a.size or KINDS[a.kind][1]).lower().split("x"))
    if w % 64 or h % 64 or not 0 <= DIM <= 1: sys.exit("--size needs multiples of 64 and --dim must be between 0 and 1")
    if a.dry_run: print(f"[{a.theme}] {w}x{h}\n  {prompt(a.theme, a.kind)}\n  negative: {NEGATIVE}"); return
    os.makedirs(RAW, exist_ok=True)
    raw = os.path.join(RAW, f"{a.theme}-{a.kind}.png")
    if not a.from_raw:
        task = {"taskType": "imageInference", "taskUUID": str(uuid.uuid4()), "positivePrompt": prompt(a.theme, a.kind), "negativePrompt": NEGATIVE,
                "model": os.environ.get("RUNWARE_MODEL", "runware:100@1"), "width": w, "height": h, "numberResults": 1, "outputFormat": "PNG",
                **({"seed": a.seed} if a.seed is not None else {})}
        open(raw, "wb").write(download(call_runware([task], key())[task["taskUUID"]]))
    img = dim(Image.open(raw), load_palettes()[a.theme]["surface"], DIM)
    d = a.out or os.path.join(OUT, a.theme); os.makedirs(d, exist_ok=True)
    path = os.path.join(d, f"{a.kind}.png"); img.save(path, optimize=True)
    print(f"wrote {path} {img.size[0]}x{img.size[1]} ({os.path.getsize(path) // 1024} KiB), dim {DIM}")


if __name__ == "__main__":
    main()
