"""The flat stadiums of the ATP 500 and ATP 250, in ios/TennisDraft/Tournaments/Stadiums, from the pictures <key>-<large|up|map|row>.webp
of a folder (its README says what they are). The key is the word of the tournament in `Arena.known`, with dashes. Their places are in
metres (ArenaFlats.swift), from one same point of the stadium: the middle of the large picture, found again in the row.
Run: uv run --with numpy --with pillow ios/scripts/flats.py <folder> [<key> ...]; without a key, all of them."""
import pathlib, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
from pictures import APP, SHARP, save, save_crowd, small, small_map

SOURCE = pathlib.Path(sys.argv[1])
# Their width, the pixels of a metre in the source, and their turn in degrees.
LARGE, ROW = (1400, 35, 82), (640, 17.5, 108)


def reduced(key):
    """The four files, each reduced once from its source. Answers the weight."""
    large, row = (small(SOURCE / f"{key}-{name}.webp", width) for name, (width, *_) in dict(large=LARGE, row=ROW).items())
    ups = {f"{key}-up": small(SOURCE / f"{key}-up.webp", LARGE[0])}
    return save(large, f"{key}-large", **SHARP) + save(row, f"{key}-row", **SHARP) + save_crowd(small_map(SOURCE / f"{key}-map.webp", LARGE[0]), ups, key)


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
