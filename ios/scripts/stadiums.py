"""The 3D stadiums of the Grand Slams and the Masters 1000, in ios/TennisDraft/Tournaments/Stadiums, from the large pictures of a folder
(its README says what they are): <stadium>-<live|day>-<full|up>.png, at night and by day, sitting and standing, and <stadium>-map.png.
They all have the same frame. What the eye sees of a stadium, and its middle, are measured in the pictures (ArenaPhotos.swift).
Run: uv run --with numpy --with pillow --with scipy ios/scripts/stadiums.py <folder>"""
import pathlib, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from scipy import ndimage
from pictures import APP, SHARP, save, save_crowd, small, small_map

# The stadium of each court of `Theme.ID`.
STADIUMS = dict(
    clay="chatrier", usopen="ashe", ao="laver", wimbledon="centre", indianwells="indianwells", miami="miami", montecarlo="montecarlo",
    madrid="madrid", rome="rome", canada="canada", cincinnati="cincinnati", shanghai="shanghai", paris="paris",
)
WIDTH = 1600
SOURCE = pathlib.Path(sys.argv[1])


def reduced(theme, name):
    """Writes the five files. Answers their weight, and the measures."""
    looks = {look: small(SOURCE / f"{name}-{look}-full.png", WIDTH) for look in ("live", "day")}
    ups = {f"{theme}-{look}-up": small(SOURCE / f"{name}-{look}-up.png", WIDTH) for look in looks}
    weight = save_crowd(small_map(SOURCE / f"{name}-map.png", WIDTH), ups, theme) + sum(save(picture, f"{theme}-{look}", **SHARP) for look, picture in looks.items())
    return weight, measured(theme, looks["day"])


def measured(theme, picture):
    """What the eye sees, without the soft shadow, is 1 wide. Its middle is halfway up its walls and roofs: a spire or a floodlight does not count."""
    solid = np.asarray(picture)[..., 3] > 200
    ys, xs = np.where(solid)
    walls, _ = np.where(ndimage.binary_opening(solid, np.ones((40, 40))))
    left, top, wide, high = xs.min(), ys.min(), np.ptp(xs) + 1, np.ptp(ys) + 1
    middle = (walls.min() + walls.max() + 1) / 2 - top
    frame = f"CGRect(x: {-left / wide - 0.5:.4f}, y: {(-top - high / 2) / wide:.4f}, width: {picture.width / wide:.4f}, height: {picture.height / wide:.4f})"
    return f"        .{theme}: ArenaPhoto(height: {high / wide:.3f}, middle: {middle / wide:.3f}, picture: {frame}),"


with ThreadPoolExecutor(6) as threads:
    weights, rows = zip(*threads.map(reduced, STADIUMS.keys(), STADIUMS.values()))
(APP / "Cards/ArenaPhotos.swift").write_text("""import Foundation

// Written by ios/scripts/stadiums.py: do not edit.
extension ArenaPhoto {
    nonisolated static let all: [Theme.ID: ArenaPhoto] = [
""" + "\n".join(rows) + "\n    ]\n}\n")
print(len(rows), "stadiums,", sum(weights) // 1024, "KB")
