"""The flat stadiums of the ATP 500 and ATP 250, in ios/TennisDraft/Tournaments/Stadiums, from the pictures <key>-<large|up|map|row>.webp
of a folder (its README says what they are). The key is the word of the tournament in `Arena.known`, with dashes. Their places are in
metres (ArenaFlats.swift), from one same point of the stadium: the middle of the large picture, found again in the row.
Run: uv run --with numpy --with pillow ios/scripts/flats.py <folder> [<key> ...]; without a key, all of them."""
import pathlib, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageFilter

SOURCE = pathlib.Path(sys.argv[1])
APP = pathlib.Path(__file__).parents[1] / "TennisDraft/Tournaments"
# Their width, the pixels of a metre in the source, and their turn in degrees.
LARGE, ROW = (1400, 35, 82), (640, 17.5, 108)


def reduced(key):
    """The four files, each reduced once from its source. The standing people show for two seconds only: they weigh less than the others,
    and there is nothing where nobody is, but for a margin around each one. Answers the weight."""
    def small(name, width, how=Image.Resampling.LANCZOS):
        picture = Image.open(SOURCE / f"{key}-{name}.webp")
        return picture.convert("RGB" if name == "map" else "RGBA").resize((width, round(width * picture.height / picture.width)), how)

    def save(picture, name, **how):
        file = APP / "Stadiums" / f"{key}-{name}.webp"
        picture.save(file, method=6, **how)
        return file.stat().st_size

    sharp = dict(quality=92, alpha_quality=100, use_sharp_yuv=True)
    map = small("map", LARGE[0], Image.Resampling.NEAREST)  # its colours are numbers
    people = map.getchannel("B").point(lambda blue: 255 * (blue > 25)).filter(ImageFilter.MaxFilter(13))
    up = small("up", LARGE[0])
    up = Image.composite(up, Image.new("RGBA", up.size), people)
    return sum((
        save(small("large", LARGE[0]), "large", **sharp), save(small("row", ROW[0]), "row", **sharp),
        save(up, "up", **sharp | dict(quality=60)), save(map, "map", lossless=True, quality=100, exact=True),
    ))


def measured(key, name, metre):
    """In metres: the size of the picture, the box of what the eye sees without the soft shadow, and its centre of gravity, which turns with it."""
    alpha = np.asarray(Image.open(SOURCE / f"{key}-{name}.webp").convert("RGBA"))[..., 3]
    ys, xs = np.where(alpha > 200)
    box = np.array([[xs.min(), ys.min()], [xs.max() + 1, ys.max() + 1]])
    return np.array(alpha.shape[::-1]) / metre, box / metre, np.array([xs.mean() + 0.5, ys.mean() + 0.5]) / metre


def rect(corner, size):
    return "CGRect(x: {:.2f}, y: {:.2f}, width: {:.2f}, height: {:.2f})".format(*corner, *size)


keys, rows = sys.argv[2:] or sorted(file.name.removesuffix("-large.webp") for file in SOURCE.glob("*-large.webp")), []
with ThreadPoolExecutor() as threads:
    weight = sum(threads.map(reduced, keys))
for key in keys:
    size, box, gravity = measured(key, "large", LARGE[1])
    middle = box.mean(0)
    turn = np.radians(ROW[2] - LARGE[2])
    row, seen, row_gravity = measured(key, "row", ROW[1])
    row_middle = row_gravity + np.array([[np.cos(turn), -np.sin(turn)], [np.sin(turn), np.cos(turn)]]) @ (middle - gravity)
    half = (box[1] - box[0]) / 2
    rows.append(f"""        "{key}": ArenaFlat(key: "{key}", half: CGSize(width: {half[0]:.2f}, height: {half[1]:.2f}), large: {rect(-middle, size)},
            row: {rect(-row_middle, row)}, seen: {rect(seen[0] - row_middle, seen[1] - seen[0])}),""")
(APP / "Cards/ArenaFlats.swift").write_text("""import Foundation

// Written by ios/scripts/flats.py: do not edit.
extension ArenaFlat {
    nonisolated static let all: [String: ArenaFlat] = [
""" + "\n".join(rows) + "\n    ]\n}\n")
print(len(rows), "stadiums,", weight // 1024, "KB")
