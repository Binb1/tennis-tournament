"""Draws the trial backgrounds of the app (`CourtArt.swift`): six grey pictures of light, from 0, the dark, to 1, the brightest
glint, and the tile of grain. Run it from the repo's root: uv run --with numpy --with pillow --with scipy ios/scripts/backgrounds.py
Lengths are the points of a 402 x 874 screen."""
import json, os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
W, H, S = 402, 874, 3
Y, X = np.mgrid[0:H*S, 0:W*S].astype(np.float32); X = (X+.5)/S; Y = (Y+.5)/S
def step(a, b, x): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def blob(cx, cy, rx, ry, deg=0):
    c, s = np.cos(np.radians(deg)), np.sin(np.radians(deg)); dx, dy = X-cx, Y-cy
    return np.exp(-((dx*c+dy*s)/rx)**2-((-dx*s+dy*c)/ry)**2)
def noise(u, v, seed=0):
    """Smooth noise read at any coordinates, about -1 to 1."""
    t = gaussian_filter(np.random.default_rng(seed).normal(size=(512, 512)), .8, mode='wrap'); t /= t.std()*2
    return map_coordinates(t, [v % 512, u % 512], order=1, mode='grid-wrap').astype(np.float32)
def cap(v):
    """White words: 7:1 where titles and small words are, 4.5:1 elsewhere, a real glint only where no word ever is."""
    free = step(318, 352, X)*(1-step(120, 235, Y))*step(44, 74, Y)
    calm = (1-step(255, 330, X)*(1-step(195, 235, Y)))*step(62, 94, Y)
    top = .8-.21*calm+.2*free*(1-calm)
    knee = top*.75
    return np.where(v < knee, v, knee+(top-knee)*(1-np.exp(-(v-knee)/(top-knee))))

def bowl():
    # Looking up from the floor of a stadium: its tiers go round, wider as they come near.
    a = np.radians(-14); cx, cy = 88, 560
    dx, dy = X-cx, Y-cy; u, w = dx*np.cos(a)+dy*np.sin(a), -dx*np.sin(a)+dy*np.cos(a)
    r = (np.abs(u/268)**2.5+np.abs(w/480)**2.5)**(1/2.5)*268
    ang = np.arctan2(-w/480, u/268)                       # 0 is right, 90 is up
    light = np.exp(-((ang-np.radians(50))/.55)**2)
    v = .2+.09*blob(150, 520, 240, 330)
    v = v-.15*np.exp(-np.maximum(268-r, 0)/22)*(r < 268)  # the shadow of the first tier on the floor
    edge, wide = 268., 34.
    for i in range(7):
        t = (r-edge)/wide; on = step(-.5, .5, (r-edge)*S)
        face = .05+(.1+.66*light)*np.exp(-np.maximum(t, 0)*1.9)*(1-.9*step(.72, 1, t))
        rim = np.exp(-(np.maximum(r-edge-.5, 0)/.8)**2)
        v = v*(1-on)+on*(face+rim*(.1+.7*light))
        edge += wide; wide *= 1.24
    return v

def hard():
    # The end of the afternoon on a hard court: the stand's shadow has reached the painted line.
    hor = -260; near = (Y-hor)/(H-hor)                       # 0 far, 1 near
    px, pz = (X-300)/near, 520/near
    grit = noise(px*2.6, pz*5, 1)*.55+noise(px*1.1, pz*2.2, 2)*.45+noise(X*2.2, Y*2.2, 5)*.35
    s = (X-402)*.62+(Y-236)*1.05                            # the edge of the shadow, softer as it goes away from the stand
    sun = step(1, -1, s/(1.2+np.maximum(402-X, 0)/70)+noise(X*.8, Y*.8, 6)*.25)
    pool = blob(420, 30, 300, 210)
    v = .185+.06*blob(330, 440, 260, 200)-.085*np.exp(-np.maximum(s, 0)/30)
    v = v*(1-sun)+sun*(.33+.36*pool)
    v = v+grit*(.03+.08*sun)
    c = (X-322)*.950-Y*.312; half = 7+14*(near-.23)     # the line comes towards us
    line = step(half+.5, half-.5, np.abs(c)+noise(X*1.7, Y*1.7, 3)*.3)
    paint = np.where(sun > .5, .98+.3*pool, .36-.12*step(150, 700, Y))
    v = v*(1-line)+line*(paint+grit*.06)
    return v

def clay():
    # The net dragged round the court: one broad turn over the straight sweeps, dust raised at its edge.
    cx, cy = -130, 490
    r = np.hypot(X-cx, (Y-cy)*.86); a = np.arctan2(Y-cy, X-cx)
    r += noise(a*14, r*.02, 4)*3
    def brush(q, along, seed):
        return noise(q*1.5+3, along, seed)*.5+noise(q*.45, along*.6, seed+1)*.6+noise(q*4, along*3, seed+2)*.35
    turn = brush(r, a*5+40, 10); side = np.clip(np.cos((a+np.radians(46))*1.25), 0, 1)
    q = X*.95-Y*.3; flat = brush(q, (Y+X*.3)*.01, 20)
    R0, R1 = 408, 548
    v = .2+flat*.028
    fade = 1-step(330, 680, Y)                              # the light does not reach the bottom of the page
    inside = step(-1, 1, r-R0)*step(1, -1, r-R1)*fade
    t = np.clip((r-R0)/(R1-R0), 0, 1)
    v = v*(1-inside)+inside*(.13+.62*side**2*(.3+.7*t)+turn*(.03+.17*side))
    grain = noise(X*2.4, Y*2.4, 30)
    for R, s in ((R1, 1), (R0, .55)):
        w = 2.4+noise(a*60, a*0, 31)*1.3
        v += fade*s*np.exp(-((r-R)/w)**2)*side*(.5+.35*grain)
        v -= fade*s*.13*np.exp(-np.maximum(r-R-3, 0)/9)*(r > R+3)*(1-inside*(R == R1))
    return v

def grass():
    # Mown bands: the nap leans towards the light, then away from it.
    vx, vy = 760, -470                                      # they meet far over the corner
    a = np.arctan2(Y-vy, vx-X); k = a/np.radians(9.6)+.02; dist = np.hypot(X-vx, Y-vy)
    rag = noise(k*150, dist*.11, 40)*.03+noise(k*420, dist*.2, 43)*.02
    n = np.floor(k+rag); f = k+rag-n; px = f*np.radians(9.6)*dist; last = (1-f)*np.radians(9.6)*dist
    nap = noise(k*170, dist*.13, 41)*.55+noise(k*330, dist*.3, 42)*.6
    rake = blob(410, 60, 290, 270, -25)
    on = .23+.55*rake*(.55+.45*(1-f))+nap*(.035+.17*rake)+.3*rake*np.exp(-f/.012)
    off = .13+.1*rake+nap*(.03+.05*rake)-.06*np.exp(-f/.09)
    lit = np.where(n % 2 == 0, 1, 0)
    lit = np.where(lit, np.minimum(step(-.5, .5, px), step(-.5, .5, last)), np.maximum(step(.5, -.5, px), step(.5, -.5, last)))
    return off+(on-off)*lit

def arc():
    # The flight of a ball in one long exposure: a bright edge, and the air it cut under it.
    v = .16+.09*blob(330, 380, 230, 330)
    for i in range(3):
        px, py = 262-i*2, 66+i*8
        top = py+(X-px)**2*np.where(X < px, .0036, .0082)      # it falls faster than it rose: topspin
        d = (Y-top)/np.sqrt(1+(np.gradient(top, axis=1)*S)**2)
        go = X-px+np.maximum(X-px, 0)*1.2                       # how far along the flight
        along = np.exp(-(np.minimum(go-90, 0)/(170-25*i))**2)
        if i == 0:
            body = 2+22*np.clip((go+260)/400, 0, 1.2)**2        # its trace grows as it comes to us
            v = np.where(d > 0, v+.55*along*np.exp(-np.maximum(d, 0)/body), v*(1-.5*along*np.exp(-np.maximum(-d, 0)/14)))
            v += (.1+1.1*along)*np.exp(-(d/(.6+.9*along))**2)
        else: v += .3*.6**i*along*np.exp(-(d/.7)**2)
    return v

def roof():
    # A roof of cloth, pulled tight in long folds from a mast over the corner.
    hx, hy = 470, -210
    r = np.hypot(X-hx, Y-hy); a = np.degrees(np.arctan2(X-hx, Y-hy))+11*np.sin((r-150)/300)
    w = 12.5; k = (a+1)/w; k = k+.12*np.sin(k*2.3); n = np.floor(k); t = k-n
    light = blob(370, 60, 230, 190, 30)+.12
    v = .07+(.13+.6*light)*t**1.7
    px = (1-t)*np.radians(w)*r
    v += (.1+.65*light)*np.exp(-(px/1.1)**2)
    v -= .05*np.exp(-t*np.radians(w)*r/12)
    return v

def grain():
    """Even and fine: noise without its large patches."""
    n = np.random.default_rng(5).normal(size=(256, 256))
    n = gaussian_filter(n, .55, mode='wrap')-gaussian_filter(n, 2.2, mode='wrap')
    return np.clip(.5+n/n.std()*.16, .16, .84)

def save(name, light, kind, **options):
    folder = f'ios/TennisDraft/Assets.xcassets/Background-{name}.imageset'
    os.makedirs(folder, exist_ok=True)
    Image.fromarray((light*255+.5).astype(np.uint8)).save(f'{folder}/{name}.{kind}', optimize=True, **options)
    with open(f'{folder}/Contents.json', 'w') as file:
        json.dump({'images': [{'filename': f'{name}.{kind}', 'idiom': 'universal'}], 'info': {'author': 'xcode', 'version': 1}}, file, indent=2)
    print(name, os.path.getsize(f'{folder}/{name}.{kind}')//1000, 'KB')

# The ones with a hard edge need the better quality: around it, a poor JPEG is lighter than it should be.
for name, draw, quality in [('m1', bowl, 92), ('m2', hard, 82), ('m3', clay, 82), ('m4', grass, 82), ('m5', arc, 92), ('m6', roof, 90)]:
    save(name, np.clip(cap(draw()), 0, 1), 'jpg', quality=quality)
save('grain', grain(), 'png')
