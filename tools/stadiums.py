# /// script
# dependencies = ["pillow"]
# ///
"""Makes the stadium pictures of the site, in public/stadiums/, from the big ones that come out of the 3D work.

    uv run tools/stadiums.py <folder of the big pictures>             all of them
    uv run tools/stadiums.py <folder of the big pictures> rome paris  only these

Then add the theme to PICTURES in src/components/season/arenas.ts.

For each theme: night, full of people (it is on now); day, full; day, empty (it is over). At night also "up", the same people
standing, and "map", which says who sits where: the crowd that claps needs them (stands.ts).
"""
import sys
from pathlib import Path
from PIL import Image

# The big pictures of the Grand Slams have the name of the stadium; the others have the name of the theme.
STADIUMS = {"ao": "laver", "clay": "chatrier", "wimbledon": "centre", "usopen": "ashe"}
THEMES = [*STADIUMS, "indianwells", "miami", "montecarlo", "madrid", "rome", "canada", "cincinnati", "shanghai", "paris"]
PICTURES = {"night": "live-full", "day": "day-full", "empty": "day-empty"}
WIDTHS = {480: 78, 1200: 76}  # and their quality

source, out = Path(sys.argv[1]), Path(__file__).parent.parent / "public/stadiums"
out.mkdir(exist_ok=True)


def big(theme, name):
    """All on the same canvas, 5 wide for 4 high, the stadium in the middle: the page knows the size of all of them."""
    picture = Image.open(source / f"{STADIUMS.get(theme, theme)}-{name}.webp").convert("RGBA")
    canvas = Image.new("RGBA", (1600, 1280))
    canvas.paste(picture, (0, (1280 - picture.height) // 2))
    return canvas


def small(picture, width, how=Image.Resampling.LANCZOS):
    return picture.resize((width, width * 4 // 5), how)


for theme in sys.argv[2:] or THEMES:
    if not (source / f"{STADIUMS.get(theme, theme)}-map.webp").exists():
        print(theme, "has no pictures yet")
        continue
    for name, file in PICTURES.items():
        for width, quality in WIDTHS.items():
            small(big(theme, file), width).save(out / f"{theme}-{name}-{width}.webp", quality=quality, method=6)
    small(big(theme, "live-up"), 1200).save(out / f"{theme}-up.webp", quality=WIDTHS[1200], method=6)
    # Its colours are numbers: no mixing, no loss.
    small(big(theme, "map"), 1200, Image.Resampling.NEAREST).save(out / f"{theme}-map.webp", lossless=True, exact=True, method=6)
    print(theme, sum(f.stat().st_size for f in out.glob(f"{theme}-*")) // 1024, "KB")
