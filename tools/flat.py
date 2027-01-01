# /// script
# dependencies = ["pillow"]
# ///
"""Makes the pictures of the ATP 500 and ATP 250 stadiums, seen from above, in public/stadiums/, from the big ones that were drawn.

    uv run tools/flat.py <folder> <folder> ...

In the folders, for each stadium: <key>-large.png and <key>-row.png, the key being its word in KNOWN (arenas.ts), with dashes.
Nothing else to do: it also writes the list of those that have pictures, flat.json. The others keep their drawing.
"""
import json
import sys
from pathlib import Path
from PIL import Image

root = Path(__file__).parent.parent
out = root / "public/stadiums"
known = (root / "src/components/season/arenas.ts").read_text()
# Twice the size they have on the page, and their quality (80: the faces in the crowd stay sharp).
WIDTHS = {"large": (1600, 80), "row": (640, 82)}
# How much of its picture a stadium fills at most: a square one is not bigger than a round one.
FILLED = 0.6


def made(file, width):
    """5 wide for 4 high, the stadium in the middle: the same box as the 3D ones (stadiums.py)."""
    picture = Image.open(file).convert("RGBA")
    picture = picture.crop(picture.getchannel("A").point(lambda a: 255 * (a > 12)).getbbox())
    height = width * 4 // 5
    solid = picture.getchannel("A").point(lambda a: 255 * (a > 200)).histogram()[255]
    scale = min(width / picture.width, height / picture.height, (FILLED * width * height / solid) ** 0.5)
    picture = picture.resize((round(picture.width * scale), round(picture.height * scale)), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (width, height))
    canvas.paste(picture, ((width - picture.width) // 2, (height - picture.height) // 2))
    return canvas


for large in sorted(file for folder in sys.argv[1:] for file in Path(folder).glob("*-large.png")):
    key = large.name.removesuffix("-large.png")
    files = {name: large.with_name(f"{key}-{name}.png") for name in WIDTHS}
    if not files["row"].exists():
        print(key, "has no row picture yet")
        continue
    if f'"{key.replace("-", " ")}": {{ court' not in known:
        print(key, "is not a word of KNOWN")
        continue
    for name, (width, quality) in WIDTHS.items():
        made(files[name], width).save(out / f"{key}-{name}.webp", quality=quality, method=6)
    print(key, *(f"{name} {(out / f'{key}-{name}.webp').stat().st_size // 1024} KB" for name in WIDTHS))

keys = sorted(file.name.removesuffix("-row.webp") for file in out.glob("*-row.webp"))
(root / "src/components/season/flat.json").write_text(json.dumps(keys, indent=2) + "\n")
print(len(keys), "have pictures")
