#!/usr/bin/env python3
"""Checks every sprite in lib/sprites.dart has rows of equal width (16 for characters).

Optional: `--preview out.png` renders all characters side by side (needs Pillow).
"""
import re
import sys
from pathlib import Path

SRC = Path(__file__).resolve().parent.parent / "lib" / "sprites.dart"
BLOCK = re.compile(r"const (\w+) = \[(.*?)\];", re.S)
ROW = re.compile(r"'([^']*)'")

PALETTE = {  # approximate, for the preview only
    "o": (26, 28, 44), "k": (26, 28, 44), "w": (244, 244, 244), "s": (255, 205, 117),
}
BODY = {
    "_egg": ((244, 244, 244), (148, 176, 194), (255, 119, 168)),
    "_pixi": ((255, 205, 117), (239, 125, 87), (255, 119, 168)),
    "_bloop": ((167, 240, 112), (56, 183, 100), (255, 119, 168)),
    "_nova": ((115, 239, 247), (65, 166, 246), (255, 119, 168)),
    "_smog": ((148, 176, 194), (86, 108, 134), (93, 39, 93)),
    "_cometa": ((255, 205, 117), (239, 125, 87), (193, 63, 184)),
    "_orbi": ((65, 166, 246), (59, 93, 201), (255, 119, 168)),
    "_glitch": ((193, 63, 184), (93, 39, 93), (115, 239, 247)),
    "_mochi": ((255, 119, 168), (193, 63, 184), (177, 62, 83)),
    "_slimo": ((167, 240, 112), (37, 113, 121), (37, 113, 121)),
    "_roca": ((148, 176, 194), (86, 108, 134), (26, 28, 44)),
    "_nebula": ((93, 39, 93), (41, 54, 111), (255, 119, 168)),
}


def main() -> int:
    sprites = {m.group(1): ROW.findall(m.group(2)) for m in BLOCK.finditer(SRC.read_text())}
    ok = True
    for name, rows in sprites.items():
        if not rows or name == "kIconLabels":
            continue
        widths = {len(r) for r in rows}
        expected = 16 if name in BODY else None
        if len(widths) != 1 or (expected and (widths != {expected} or len(rows) != expected)):
            ok = False
            print(f"BAD  {name}: widths={sorted(widths)} rows={len(rows)}")
    print("all sprites OK" if ok else "fix the sprites above")

    if "--preview" in sys.argv:
        from PIL import Image
        out = sys.argv[sys.argv.index("--preview") + 1]
        scale, names = 8, [n for n in BODY if n in sprites]
        img = Image.new("RGB", (len(names) * 18 * scale, 18 * scale), (51, 60, 87))
        for i, n in enumerate(names):
            a, b, c = BODY[n]
            pal = {**PALETTE, "a": a, "b": b, "c": c}
            for y, row in enumerate(sprites[n]):
                for x, ch in enumerate(row):
                    if ch in pal:
                        for dy in range(scale):
                            for dx in range(scale):
                                img.putpixel(((i * 18 + 1 + x) * scale + dx, (1 + y) * scale + dy), pal[ch])
        img.save(out)
        print("preview:", out)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
