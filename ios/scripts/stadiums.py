"""The 3D stadiums of the Grand Slams and the Masters 1000, in ios/TennisDraft/Tournaments/Stadiums, from the large pictures
<stadium>-live-<empty|full|up>.webp of a folder. The full one is taken as it is, never compressed again; the wave is made from the other
two. Everything is measured in the pictures: what the eye sees of a stadium, its middle, and the centre of its court, around which the
wave goes (ArenaPhotos.swift).
Run: uv run --with numpy --with pillow --with scipy ios/scripts/stadiums.py <folder>"""
import pathlib, shutil, sys
import numpy as np
from PIL import Image
from scipy import ndimage

# The stadium of each court of `Theme.ID`.
STADIUMS = dict(
    clay="chatrier", usopen="ashe", ao="laver", wimbledon="centre", indianwells="indianwells", miami="miami", montecarlo="montecarlo",
    madrid="madrid", rome="rome", canada="canada", cincinnati="cincinnati", shanghai="shanghai", paris="paris",
)
WAVE = 1.6
SOURCE = pathlib.Path(sys.argv[1])
APP = pathlib.Path(__file__).parents[1] / "TennisDraft/Tournaments"
PICTURES = APP / "Stadiums"


def pixels(name):
    return np.asarray(Image.open(SOURCE / f"{name}.webp").convert("RGBA")).astype(int)


def seen(live):
    """What the eye sees, without the soft shadow: left, top, right, bottom."""
    ys, xs = np.where(live[..., 3] > 200)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def middle(live):
    """Halfway up its walls and roofs: a spire or a floodlight does not count."""
    ys, _ = np.where(ndimage.binary_opening(live[..., 3] > 200, np.ones((40, 40))))
    return (ys.min() + ys.max() + 1) / 2


def people(up, full):
    """The wave alone, in more light, else it hardly shows: nothing where it is the same as the other picture, so that no shadow is there twice."""
    moved = abs(up - full).max(-1) > 24
    crowd = ndimage.binary_closing(ndimage.binary_opening(ndimage.uniform_filter(moved.astype(float), 12) > 0.12, iterations=4), iterations=8)
    lit = np.minimum(up * [WAVE, WAVE, WAVE, 1], 255)
    lit[..., 3] *= ndimage.gaussian_filter(crowd.astype(float), 2)
    return Image.fromarray(lit.round().astype("uint8"), "RGBA")


def largest(mask):
    parts, count = ndimage.label(mask)
    return parts == 1 + np.argmax(ndimage.sum(mask, parts, range(1, count + 1)))


def court(full, empty):
    """The centre of the floor: what has people on three sides and none on it, then the same colours around, where a roof hides them."""
    crowd = ndimage.uniform_filter((abs(full - empty)[..., :3].max(-1) > 40).astype(float), 25) > 0.25
    after = lambda mask, axis: np.maximum.accumulate(mask, axis)
    solid = full[..., 3] > 250
    ring = after(crowd, 1) & after(crowd[:, ::-1], 1)[:, ::-1] & after(crowd, 0)
    floor = largest(ndimage.binary_opening(ring & ~crowd & solid, iterations=6))
    shade = (full[..., :3] // 20) @ (400, 20, 1)
    common = np.where(np.bincount(shade[floor]) > 0.004 * floor.sum())[0]
    alike = ndimage.uniform_filter((np.isin(shade, common) & solid).astype(float), 9) > 0.55
    parts, _ = ndimage.label(alike | floor)
    whole = parts == np.bincount(parts[floor]).argmax()
    y, x = ndimage.center_of_mass(largest(ndimage.binary_opening(whole, iterations=10)))
    return x, y


PICTURES.mkdir(exist_ok=True)
rows, weight = [], 0
for theme, name in STADIUMS.items():
    full = pixels(f"{name}-live-full")
    left, top, right, bottom = seen(full)
    x, y = court(full, pixels(f"{name}-live-empty"))
    wide, high = right - left, bottom - top
    shutil.copyfile(SOURCE / f"{name}-live-full.webp", PICTURES / f"{theme}-live.webp")
    people(pixels(f"{name}-live-up"), full).save(PICTURES / f"{theme}-wave.webp", quality=95, alpha_quality=100, method=6)
    weight += sum((PICTURES / f"{theme}-{file}.webp").stat().st_size for file in ("live", "wave"))
    frame = f"CGRect(x: {-left / wide:.4f}, y: {-top / wide:.4f}, width: {full.shape[1] / wide:.4f}, height: {full.shape[0] / wide:.4f})"
    rows.append(f"        .{theme}: ArenaPhoto(height: {high / wide:.3f}, middle: {(middle(full) - top) / wide:.3f}, court: CGPoint(x: {(x - left) / wide:.3f}, y: {(y - top) / wide:.3f}), picture: {frame}),")
(APP / "Cards/ArenaPhotos.swift").write_text(f"""import Foundation

// Written by ios/scripts/stadiums.py: do not edit.
extension ArenaPhoto {{
    nonisolated static let all: [Theme.ID: ArenaPhoto] = [
""" + "\n".join(rows) + "\n    ]\n}\n")
print(len(rows), "stadiums,", weight // 1024, "KB")
