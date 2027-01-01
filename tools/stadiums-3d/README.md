# The 13 stadiums in 3D

The Grand Slams and the Masters 1000, drawn with Blender. This folder is all it takes to draw them again. The flat ones of the
other tournaments come from `tools/flat.py`.

## Draw

Python 3.13 with `pip install bpy==5.3.1 numpy pillow`. Say where it is with `PYTHON=...` if it is not `python3`.

    ./one.sh centre live-full          # one picture: 3 to 5 minutes on a Mac
    ./all.sh day-full                  # the same picture of all 13: about an hour
    ./all.sh live-full rome miami      # of some
    WIDE=640 ./one.sh rome live-full 16                                # a quick small test
    PART="560 420 480 300" ./one.sh rome live-full 128 work/test.png   # only a piece (x y w h, for a picture 1600 wide)

Then, from the top of the repo, the pictures of the site: `uv run tools/stadiums.py tools/stadiums-3d/masters`

The big pictures go in `masters/`, which is not in git (more than 500 MB). 3200 wide, transparent, and the five of a stadium have
exactly the same frame:

- `live-full`: by night. `live-up`: the same, everyone standing.
- `day-full`, `day-up`: the same two by day.
- `map`: who sits where. Red = when they stand up, green = the angle round the court, blue = 255 where people are.

Names: centre (Wimbledon), chatrier (Roland-Garros), laver (Australian Open), ashe (US Open), indianwells, miami, montecarlo, madrid, rome, canada, cincinnati, shanghai, paris.

## Files

- A folder for each stadium: its building, seats, camera and light, with the tools it was made with. They differ a little from one to the other: leave them together.
- `hd.py`: runs the script of a stadium and puts better parts in place of the old ones: seams on the roofs, soft marks on the walls, lit rooms, the net, the shine of the court.
- `hdcourt.py`: paints the courts (grass, clay, hard): grain, mowing, sweeping, slides, wear, lines.
- `hdcrowd.py`: the people, and the word in the stand. `GAIN` and `NEAR` are the light on the clothes, `ARMS` how many raise their arms.
- `BigShoulders.ttf`: the font of the words in the stands; its licence is next to it.
