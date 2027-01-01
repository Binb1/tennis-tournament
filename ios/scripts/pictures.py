"""What stadiums.py and flats.py share: the reduced pictures of a stadium, in ios/TennisDraft/Tournaments/Stadiums."""
import pathlib
from PIL import Image, ImageFilter

APP = pathlib.Path(__file__).parents[1] / "TennisDraft/Tournaments"
SHARP = dict(quality=92, alpha_quality=100, use_sharp_yuv=True)


def small(source, width, mode="RGBA", how=Image.Resampling.LANCZOS):
    picture = Image.open(source)
    return picture.convert(mode).resize((width, round(width * picture.height / picture.width)), how)


def save(picture, name, **how):
    """Answers the weight."""
    file = APP / "Stadiums" / f"{name}.webp"
    picture.save(file, method=6, **how)
    return file.stat().st_size


def save_crowd(map, ups, name):
    """Who sits where, as `<name>-map`, and everyone standing, each picture under its own name. They show for two seconds only: they weigh
    less than the others, and there is nothing where nobody is, but for a margin around each one. Answers the weight."""
    people = map.getchannel("B").point(lambda blue: 255 * (blue > 25)).filter(ImageFilter.MaxFilter(13))
    return save(map, f"{name}-map", lossless=True, quality=100, exact=True) + sum(
        save(Image.composite(up, Image.new("RGBA", up.size), people), up_name, **SHARP | dict(quality=60)) for up_name, up in ups.items()
    )


def small_map(source, width):
    """Its colours are numbers: never mixed, never lost."""
    return small(source, width, "RGB", Image.Resampling.NEAREST)
