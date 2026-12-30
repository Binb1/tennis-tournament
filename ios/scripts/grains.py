"""The grains of the clay and of the grass, in ios/TennisDraft/Assets.xcassets/Background-grain-*.imageset.
Grey tiles that repeat without a seam, laid over a colour with the overlay blend: their middle grey leaves it as it is.
Run: uv run --with numpy --with pillow ios/scripts/grains.py"""
import pathlib, sys
import numpy as np
from PIL import Image

SIZE = 576  # 192 points at 3x
OUT = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(__file__).parents[1] / "TennisDraft/Assets.xcassets"
luck = np.random.default_rng(11)
near = np.minimum(np.arange(SIZE), SIZE - np.arange(SIZE)) * np.where(np.arange(SIZE) < SIZE / 2, 1, -1)
X, Y = np.meshgrid(near, near)


def through(shape, grain):
    """The grain seen through a shape, around the edges of the tile."""
    return np.fft.ifft2(np.fft.fft2(grain) * np.fft.fft2(shape / shape.sum())).real


def noise(shape):
    """0 on average, 1 of deviation."""
    seen = through(shape, luck.standard_normal((SIZE, SIZE)))
    return (seen - seen.mean()) / seen.std()


def dot(size):
    return np.exp(-(X**2 + Y**2) / (2 * size**2))


def save(name, grain, strength):
    # As light and as strong everywhere: nothing the eye could find again in the next tile.
    grain = grain - through(dot(7), grain)
    grain = np.clip(grain / np.sqrt(through(dot(14), grain**2)), -2.3, 2.3)
    grain = np.clip(0.5 + grain / grain.std() * strength, 0, 1)
    # 16 greys are enough under a colour, and half the weight.
    levels = np.clip(np.round(grain * 15 + luck.uniform(-0.35, 0.35, grain.shape)), 0, 15) * 17
    image = Image.fromarray(levels.astype("uint8")).quantize(16, dither=Image.Dither.NONE)
    image.save(OUT / f"Background-grain-{name}.imageset" / "grain.png", optimize=True, bits=4)


# The grain of the hard courts has a deviation of 0.16; these are coarser, and look as strong with less.

# Crushed brick: grains of two sizes, thicker in some places than in others, and a few fine specks.
heaps = 1 + 0.28 * noise(dot(4))
coarse = noise(dot(0.95)) + 0.3 * noise(dot(1.5))
specks = np.maximum(noise(dot(0.6)) - 2.2, 0)
save("clay", coarse * np.clip(heaps, 0.4, 1.8) + 0.75 * noise(dot(0.4)) + 2 * specks, 0.125)


# Short blades: small strokes that lean one way, some more, some less.
def blade(lean, long, thick):
    along, across = X * np.sin(lean) + Y * np.cos(lean), X * np.cos(lean) - Y * np.sin(lean)
    return np.exp(-(along**2) / (2 * long**2) - across**2 / (2 * thick**2))


leans = np.radians([-40, -20, -6, 6, 16, 26, 40, 58])
often = [0.45, 0.65, 0.85, 1, 1, 0.85, 0.65, 0.45]
blades = sum(o * noise(blade(-a, l, 0.5)) for a, o, l in zip(leans, often, [1.6, 2, 2.4, 2.1, 2.6, 2.2, 2, 1.6]))
save("grass", blades / blades.std() + 0.7 * noise(dot(0.42)), 0.13)
