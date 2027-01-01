"""THE LOOK: every colour and every light, measured against the football pictures. Night = match night."""
import kit
from kit import paint, panel, sky, sun

kit.PITCH = 1


def mats(night, seat, under, band, glow):
    n = night
    paint("roof", "#eef1f4", .8, spec=.1)
    paint("steel", "#ffffff", .5, glow="#dfe8ff", power=.26 if n else 0)
    paint("seam", "#5d6780" if n else "#a7abb2", .8, spec=0)
    paint("under", "#5a606c", .9)
    paint("dark", "#15171d" if n else "#4a4b50", .9)
    paint("plinth", "#8d929b" if n else "#d9dce1", .8)
    paint("concrete", "#a9adb5" if n else "#d5d7db", .8)
    paint("mullion", "#9aa0ab" if n else "#e6e9ed", .5)
    paint("window", "#201c18" if n else "#465a73", .25, "#ffd49a", .66 if n else 0)
    paint("glass", "#3a3632" if n else "#43566e", .15)
    paint("poster", band, .6)
    paint("seat", seat, .7, spec=.2)
    paint("letters", "#f6f8fb", .6)
    paint("stair", "#a9adb5", .8)
    paint("step", under, .9, spec=.1)
    paint("wall", "#b9bdc6", .7)
    paint("band", band, .5, band, .55 if n else 0)
    paint("glowband", band, .5, glow, 1.7 if n else 0)
    paint("asphalt", "#3a3a42" if n else "#cfcfd2", .9)
    paint("plaza", "#4a4b57" if n else "#e2e0df", .9)
    paint("rim", "#848ca6" if n else "#f2f4f7", .6)
    paint("slab", "#2f3a4e" if n else "#c3cad6", .8)
    paint("pole", "#22252d", .6)
    paint("lamp", "#ffffff" if n else "#f0c860", .5, "#fff3dc" if n else "#ffd76a", 7 if n else .5)


def lights(night, pitch, high=29, part=1.):
    kit.BLOOM = dict(start=.85, tight=.16, wide=.06) if night else dict(start=1.2, tight=0, wide=0)
    if night:
        sky("#a3b4dc", "#7484b0", "#10131c", .60)
        sun(1.0, (.55, .70, 1), (-60, -75, 110), 12)
        panel(78000 * part, (1, 1, 1), (0, 0, high), pitch, 120)
        panel(9000 * part, (.85, .92, 1), (0, 0, high + 23), [v * 1.1 for v in pitch], 170)
    else:
        sky("#bdcfe6", "#e2e6eb", "#8d94a0", .56)
        sun(2.65, (1, .985, .95), (-60, -45, 110), 1.5)
