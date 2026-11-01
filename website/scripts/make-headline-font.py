"""The headline face, cut down for the first screen (1 Nov 2026).

Newsreader (OFL 1.1, no Reserved Font Name) is set light and large in every
headline on saekhi.com, and the biggest headline is what a slow phone waits
for. The packaged file carries every optical size from 6 to 72 and every
weight from 200 to 800: 129 KB. Headlines only need the display optical size
and the light-to-regular weights, so this keeps those and the characters the
site actually sets - Latin, its punctuation, the rupee sign.

    python3 scripts/make-headline-font.py     (needs fontTools and brotli)

Run it again only to change what is kept; the output is committed.
"""
from io import BytesIO
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "node_modules/@fontsource-variable/newsreader/files/newsreader-latin-opsz-normal.woff2"
OUT = ROOT / "src/fonts/newsreader-display.woff2"

font = TTFont(SRC)
# The display optical size, and the weights headlines are set in (360-460).
font = instancer.instantiateVariableFont(font, {"opsz": 60, "wght": (340, 460)})
# Read it back whole before subsetting: the instancer leaves tables loaded
# lazily, and the subsetter trips over them.
buf = BytesIO()
font.flavor = None
font.save(buf)
buf.seek(0)
font = TTFont(buf, lazy=False)

options = subset.Options()
options.flavor = "woff2"
options.layout_features = ["kern", "liga", "calt", "ccmp", "locl", "mark", "mkmk", "onum", "lnum", "tnum", "pnum"]
options.name_IDs = ["*"]
options.notdef_outline = True
sub = subset.Subsetter(options)
text = "".join(chr(c) for c in range(0x20, 0x7F)) + "".join(chr(c) for c in range(0xA0, 0x100))
text += "–—‘’“”•…₹→←·  "
sub.populate(text=text)
sub.subset(font)
font.flavor = "woff2"
font.save(OUT)
print(f"{OUT.relative_to(ROOT)}: {OUT.stat().st_size / 1024:.1f} KB")
