# /// script
# dependencies = ["pillow"]
# ///
"""Makes the stadium pictures of the site, in public/stadiums/, from the big ones of tools/stadiums-3d.

    uv run tools/stadiums.py <folder of the big pictures>             all of them
    uv run tools/stadiums.py <folder of the big pictures> rome paris  only these

Then add the theme to PICTURES in src/components/season/arenas.ts.

For each theme: night, full of people (it is on now); day, full; for both also "up", the same people
standing. And "map", which says who sits where: the crowd that moves needs them (stands.ts).
"""
import sys
from pathlib import Path
from PIL import Image

# The big pictures of the Grand Slams have the name of the stadium; the others have the name of the theme.
STADIUMS = {"ao": "laver", "clay": "chatrier", "wimbledon": "centre", "usopen": "ashe"}
THEMES = [*STADIUMS, "indianwells", "miami", "montecarlo", "madrid", "rome", "canada", "cincinnati", "shanghai", "paris"]
PICTURES = {"night": "live-full", "day": "day-full", "night-up": "live-up", "day-up": "day-up"}
WIDTHS = {480: 82, 1400: 88}  # and their quality: the big one is more than twice as wide as on a computer

source, out = Path(sys.argv[1]), Path(__file__).parent.parent / "public/stadiums"
out.mkdir(exist_ok=True)


def opened(theme, name):
    return Image.open(source / f"{STADIUMS.get(theme, theme)}-{name}.png").convert("RGBA")


def around(theme):
    """What is not empty in its pictures, with a little air: the same cut for all of them, so that they stay in line."""
    left, top, right, bottom = opened(theme, "live-full").getchannel("A").point(lambda a: 255 * (a > 12)).getbbox()
    return left - 16, top - 16, right + 16, bottom + 16


def made(theme, name, width, how=Image.Resampling.LANCZOS):
    """All 5 wide for 4 high, the whole stadium in the middle, as large as it can be: the page knows the size of all of them."""
    picture = opened(theme, name).crop(around(theme))
    height = width * 4 // 5
    scale = min(width / picture.width, height / picture.height)
    picture = picture.resize((round(picture.width * scale), round(picture.height * scale)), how)
    canvas = Image.new("RGBA", (width, height))
    canvas.paste(picture, ((width - picture.width) // 2, (height - picture.height) // 2))
    return canvas


for theme in sys.argv[2:] or THEMES:
    missing = [f for f in (*PICTURES.values(), "map") if not (source / f"{STADIUMS.get(theme, theme)}-{f}.png").exists()]
    if missing:
        print(theme, "still needs", *missing)
        continue
    for name, file in PICTURES.items():
        for width, quality in WIDTHS.items():
            made(theme, file, width).save(out / f"{theme}-{name}-{width}.webp", quality=quality - 10 * name.endswith("up"), use_sharp_yuv=True, method=6)
    for width in WIDTHS:
        # Its colours are numbers: no mixing, no loss.
        made(theme, "map", width, Image.Resampling.NEAREST).save(out / f"{theme}-map-{width}.webp", lossless=True, exact=True, method=6)
    print(theme, sum(f.stat().st_size for f in out.glob(f"{theme}-*")) // 1024, "KB")
