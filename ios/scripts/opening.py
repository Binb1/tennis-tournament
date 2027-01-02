"""The stadiums of the opening and of the welcome screen, in ios/TennisDraft/Tournaments/Stadiums: a flat one for each Grand Slam, its
court upright, as wide as the largest iPhone. From the same folder as flats.py.
Run: uv run --with pillow ios/scripts/opening.py <folder>"""
import pathlib, sys
from PIL import Image
from pictures import SHARP, save, save_crowd

SOURCE = pathlib.Path(sys.argv[1])
STADIUMS = dict(ao="mexicano", clay="bmw", wimbledon="libema", usopen="hong-kong")
# The pixels of the whole picture, the share of it that the stadium takes (the rest is its shadow), and the turn that puts the court upright.
WIDTH, SHARE, TURN = 1320, 0.95, 82

for court, key in STADIUMS.items():
    def upright(name, mode, how):
        return Image.open(SOURCE / f"{key}-{name}.webp").convert(mode).rotate(TURN, how, expand=True)

    large = upright("large", "RGBA", Image.Resampling.BICUBIC)
    left, top, right, bottom = large.getchannel("A").point(lambda alpha: 255 * (alpha > 200)).getbbox()
    air = (right - left) * (1 / SHARE - 1) / 2
    box = (left - air, top - air, right + air, bottom + air)
    size = WIDTH, round(WIDTH * (box[3] - box[1]) / (box[2] - box[0]))

    def small(picture, how):
        return picture.crop(tuple(round(side) for side in box)).resize(size, how)

    weight = save(small(large, Image.Resampling.LANCZOS), f"opening-{court}", **SHARP)
    map = small(upright("map", "RGB", Image.Resampling.NEAREST), Image.Resampling.NEAREST)
    weight += save_crowd(map, {f"opening-{court}-up": small(upright("up", "RGBA", Image.Resampling.BICUBIC), Image.Resampling.LANCZOS)}, f"opening-{court}")
    print(court, key, size, f"{weight / 1e6:.1f} MB")
