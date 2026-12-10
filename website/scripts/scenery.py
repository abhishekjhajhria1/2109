#!/usr/bin/env python3
"""Encode one painted scenery picture, after refusing it if it holds purple.

Called by scripts/scenery.mjs:  scenery.py <png> <out dir> <name> <WxH[,WxH...]>
The first size is written as <name>.avif and <name>.webp; any further size as
<name>-<width>.avif and .webp. Pillow only, like scripts/plates.py.

The site's first rule of colour is no purple, violet, indigo, lavender or
magenta. A painted sky can drift there without anyone choosing it, so this
counts the pixels whose hue is 250-335 degrees with real saturation and
brightness, and stops the run if they are more than half a percent.
"""
import sys
from pathlib import Path
from PIL import Image, ImageChops

src, out, name, sizes = sys.argv[1], Path(sys.argv[2]), sys.argv[3], sys.argv[4]
im = Image.open(src).convert("RGB")

h, s, v = im.convert("HSV").split()
lo, hi = round(250 / 360 * 255), round(335 / 360 * 255)
mask = ImageChops.multiply(
    ImageChops.multiply(h.point(lambda x: 255 if lo <= x <= hi else 0), s.point(lambda x: 255 if x > 51 else 0)),
    v.point(lambda x: 255 if x > 40 else 0),
)
share = mask.histogram()[255] / (im.width * im.height)
if share > 0.005:
    sys.exit(f"scenery: {name} is {share:.2%} purple; repaint it")

for i, wh in enumerate(sizes.split(",")):
    w, hh = (int(n) for n in wh.split("x"))
    pic = im if (w, hh) == im.size else im.resize((w, hh), Image.LANCZOS)
    stem = name if i == 0 else f"{name}-{w}"
    pic.save(out / f"{stem}.avif", quality=62, speed=4)
    pic.save(out / f"{stem}.webp", quality=80, method=6)
    kb = [(out / f"{stem}.{ext}").stat().st_size // 1024 for ext in ("avif", "webp")]
    print(f"scenery: {stem} {w}x{hh}  avif {kb[0]} KB  webp {kb[1]} KB  purple {share:.3%}")
