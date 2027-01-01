"""The flat stadiums of the ATP 500 and ATP 250, in ios/TennisDraft/Tournaments/Stadiums, from the pictures <key>-<large|up|map|row>.webp
of a folder (its README says what they are). The key is the word of the tournament in `Arena.known`, with dashes. Their places are in
metres (ArenaFlats.swift), from one same point of the stadium: the middle of the large picture, found again in the row.
Run: uv run --with numpy --with pillow ios/scripts/flats.py <folder> [<key> ...]; without a key, all of them."""
import pathlib, sys
import numpy as np
from PIL import Image

SOURCE = pathlib.Path(sys.argv[1])
APP = pathlib.Path(__file__).parents[1] / "TennisDraft/Tournaments"
# Their width, the pixels of a metre in the source, and their turn in degrees.
LARGE, ROW = (1400, 35, 82), (640, 17.5, 108)


def reduced(key, name, width):
    picture = Image.open(SOURCE / f"{key}-{name}.webp").convert("RGBA")
    size = width, round(width * picture.height / picture.width)
    file = APP / "Stadiums" / f"{key}-{name}.webp"
    if name == "map":  # its colours are numbers
        picture.resize(size, Image.Resampling.NEAREST).save(file, lossless=True, exact=True, method=6)
    else:
        picture.resize(size, Image.Resampling.LANCZOS).save(file, quality=92, alpha_quality=100, method=6, use_sharp_yuv=True)
    return file.stat().st_size


def measured(key, name, metre):
    """In metres: the size of the picture, the box of what the eye sees without the soft shadow, and its centre of gravity, which turns with it."""
    alpha = np.asarray(Image.open(SOURCE / f"{key}-{name}.webp").convert("RGBA"))[..., 3]
    ys, xs = np.where(alpha > 200)
    box = np.array([[xs.min(), ys.min()], [xs.max() + 1, ys.max() + 1]])
    return np.array(alpha.shape[::-1]) / metre, box / metre, np.array([xs.mean() + 0.5, ys.mean() + 0.5]) / metre


def rect(corner, size):
    return "CGRect(x: {:.2f}, y: {:.2f}, width: {:.2f}, height: {:.2f})".format(*corner, *size)


rows, weight = [], 0
for key in sys.argv[2:] or sorted(file.name.removesuffix("-large.webp") for file in SOURCE.glob("*-large.webp")):
    weight += sum(reduced(key, name, LARGE[0]) for name in ("large", "up", "map")) + reduced(key, "row", ROW[0])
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
