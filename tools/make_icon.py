#!/usr/bin/env python3
"""Draws Rotapet's launcher icon from the egg sprite (lib/sprites.dart) — pixel-perfect.

The icon is designed on a 54x54 art grid (= the 108 dp adaptive-icon canvas, 1 art px =
2 dp), so every density is an integer scale (2/3/4/6/8 px per art px), nearest neighbour.

Writes:
  android/app/src/main/res/mipmap-*/ic_launcher_{background,foreground}.png  (adaptive)
  android/app/src/main/res/mipmap-*/ic_launcher.png                          (legacy)
  android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml
  docs/icon.png                                                               (preview)

    python3 tools/make_icon.py      (needs Pillow)
"""

import math
import re
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"
GRID = 54  # 108 dp
DENSITIES = {"mdpi": 2, "hdpi": 3, "xhdpi": 4, "xxhdpi": 6, "xxxhdpi": 8}
LEGACY = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def palette():
    src = (ROOT / "lib/pixel.dart").read_text(encoding="utf8")
    return {
        name: ((v >> 16) & 255, (v >> 8) & 255, v & 255, (v >> 24) & 255)
        for name, v in ((m.group(1), int(m.group(2), 16))
                        for m in re.finditer(r"static const (\w+) = Color\(0x([0-9A-Fa-f]{8})\)", src))
    }


def egg_rows():
    src = (ROOT / "lib/sprites.dart").read_text(encoding="utf8")
    block = re.search(r"const _egg = \[(.*?)\];", src, re.S).group(1)
    rows = re.findall(r"'([^']*)'", block)
    rows = [r for r in rows if set(r) != {"."}]  # trim empty rows
    left = min(min(i for i, ch in enumerate(r) if ch != ".") for r in rows if set(r) != {"."})
    right = max(max(i for i, ch in enumerate(r) if ch != ".") for r in rows if set(r) != {"."})
    return [r[left:right + 1] for r in rows]


def background(P):
    img = Image.new("RGBA", (GRID, GRID))
    px = img.load()
    # night sky: navy at the top -> purple at the bottom, with a pixel dither between bands
    for y in range(GRID):
        t = y / (GRID - 1)
        for x in range(GRID):
            dither = ((x + y) % 2) * 0.12
            px[x, y] = P["purple"] if t + dither > 0.62 else P["navy"] if t + dither > 0.28 else P["ink"]
    # stars (fixed pattern)
    for (x, y, c) in [(12, 13, "white"), (40, 11, "yellow"), (16, 40, "cyan"), (41, 39, "white"),
                      (27, 9, "white"), (9, 27, "pink"), (45, 25, "cyan"), (33, 45, "yellow")]:
        px[x, y] = P[c]
    # rainbow ring at r ≈ 16-17.6 art px (32-35 dp): just inside the 36 dp circle that even
    # the roundest launcher mask keeps visible
    rainbow = ["pink", "orange", "yellow", "lime", "cyan", "sky", "magenta"]
    cx = cy = (GRID - 1) / 2
    for y in range(GRID):
        for x in range(GRID):
            d = math.hypot(x - cx, y - cy)
            if 16.0 <= d < 17.6:
                a = (math.atan2(y - cy, x - cx) + math.pi) / (2 * math.pi)
                px[x, y] = P[rainbow[int(a * len(rainbow) * 2) % len(rainbow)]]
            elif 15.2 <= d < 16.0:
                px[x, y] = P["ink"]
            elif d < 15.2 and (x * 7 + y * 13) % 23 == 0:
                px[x, y] = P["slate"]  # faint dust inside the ring
    return img


def foreground(P):
    img = Image.new("RGBA", (GRID, GRID), (0, 0, 0, 0))
    px = img.load()
    rows = egg_rows()
    colors = {"o": P["ink"], "a": P["white"], "b": P["silver"], "c": P["pink"]}
    h, w = len(rows), len(rows[0])
    s = 2  # sprite scale inside the icon
    ox, oy = (GRID - w * s) // 2, (GRID - h * s) // 2
    # soft pixel shadow under the egg
    for x in range(ox + 5, ox + w * s - 5):
        px[x, oy + h * s] = (0, 0, 0, 110)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in colors:
                for dy in range(s):
                    for dx in range(s):
                        px[ox + x * s + dx, oy + y * s + dy] = colors[ch]
    # highlight on the shell
    for (x, y) in [(ox + 6, oy + 6), (ox + 7, oy + 6), (ox + 6, oy + 7)]:
        px[x, y] = (255, 255, 255, 255)
    # 4-point sparkles
    for (x, y, c) in [(ox + w * s + 1, oy + 2, "yellow"), (ox - 2, oy + h * s - 7, "cyan")]:
        px[x, y] = P["white"]
        for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
            px[x + dx, y + dy] = P[c]
    return img


def scaled(img, k):
    return img.resize((img.width * k, img.height * k), Image.NEAREST)


def main():
    P = palette()
    bg, fg = background(P), foreground(P)
    full = Image.alpha_composite(bg, fg)
    # legacy icon: the visible 72 dp (36 art px) centre, rounded corners cut in pixels
    crop = full.crop((9, 9, 45, 45))
    mask = Image.new("L", crop.size, 255)
    for (x, y) in [(0, 0), (1, 0), (0, 1)]:
        for (mx, my) in [(x, y), (35 - x, y), (x, 35 - y), (35 - x, 35 - y)]:
            mask.putpixel((mx, my), 0)
    crop.putalpha(mask)

    for name, k in DENSITIES.items():
        d = RES / f"mipmap-{name}"
        d.mkdir(parents=True, exist_ok=True)
        scaled(bg, k).save(d / "ic_launcher_background.png")
        scaled(fg, k).save(d / "ic_launcher_foreground.png")
        size = LEGACY[name]
        crop.resize((size, size), Image.NEAREST).save(d / "ic_launcher.png")

    any_dpi = RES / "mipmap-anydpi-v26"
    any_dpi.mkdir(parents=True, exist_ok=True)
    (any_dpi / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<!-- Generated by tools/make_icon.py -->\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '</adaptive-icon>\n',
        encoding="utf8",
    )
    (ROOT / "docs").mkdir(exist_ok=True)
    scaled(full, 8).save(ROOT / "docs/icon.png")
    print("icon written:", ", ".join(DENSITIES), "+ mipmap-anydpi-v26 + docs/icon.png")


if __name__ == "__main__":
    main()
