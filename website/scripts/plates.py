"""Cut the site's plates from the app's own camera.

The home page hangs real screens of the app as prints (dec-site-plates). They
are not redrawn: each is a crop of a golden the app's widget tests render
(`app/test/shots/golden/*-pixel-{light,dark}-100.png`, 1236 x 2745, drawn by
the real widgets with sample data). A sheet is cut from its top edge, its
rounded corners squared off so it hangs as a sheet of paper, without the grey
scrim of the page behind it.

    python3 website/scripts/plates.py        # from the repository root

Writes `website/public/assets/plates/<name>-{light,dark}.webp`. Run it again
whenever the goldens change, and look at every plate before committing: a
crop that was right for one golden can cut a row in half in the next.
Needs Pillow (`pip install pillow`).
"""

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
GOLDEN = ROOT / "app/test/shots/golden"
OUT = ROOT / "website/public/assets/plates"

# The app's sheet colour in each theme (crates/core/src/design/paper.rs).
SHEET = {"light": (255, 255, 255), "dark": (37, 35, 31)}

# name: (golden, top, bottom, is_sheet, width). top and bottom are rows of
# the 2745-row golden; bottom None trims to the last row with anything on it.
PLATES = {
    "today": ("day-pastel", 120, None, False, 720),
    "found": ("review-document", 612, None, True, 760),
    "ask": ("plus-day", 945, None, True, 760),
    "evening": ("look-back", 888, None, True, 760),
    "path": ("path-due", 200, 2036, False, 760),
    "privacy": ("settings-privacy", 180, 2370, False, 760),
    # For work and the investor note (stage two, 10 Dec 2026).
    "workday": ("work-day-pastel", 120, 1860, False, 720),
    "roadmaps": ("roadmaps", 150, 1320, False, 720),
    "todo": ("things-to-do", 150, 2060, False, 720),
    "review": ("review-answer", 520, 2640, False, 720),
}


def last_row_with_ink(im, ground):
    """The last row holding anything but the ground colour, plus a margin."""
    w, h = im.size
    px = im.load()
    for y in range(h - 1, 0, -1):
        for x in range(0, w, 3):
            if sum(abs(a - b) for a, b in zip(px[x, y], ground)) > 24:
                return min(h, y + 90)
    return h


def square_corners(im, colour, size=96):
    """Paint the sheet's rounded top corners in its own colour."""
    w, _ = im.size
    for box in ((0, 0, size, size), (w - size, 0, w, size)):
        im.paste(colour, box)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (golden, top, bottom, is_sheet, width) in PLATES.items():
        for theme in ("light", "dark"):
            src = Image.open(GOLDEN / f"{golden}-pixel-{theme}-100.png").convert("RGB")
            w, h = src.size
            cut = src.crop((0, top, w, bottom or h))
            if is_sheet:
                square_corners(cut, SHEET[theme])
                if bottom is None:
                    cut = cut.crop((0, 0, w, last_row_with_ink(cut, SHEET[theme])))
            height = round(cut.height * width / w)
            cut = cut.resize((width, height), Image.LANCZOS)
            path = OUT / f"{name}-{theme}.webp"
            cut.save(path, "WEBP", quality=82, method=6)
            print(f"{path.relative_to(ROOT)}  {width}x{height}  {path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
