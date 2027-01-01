import type { Surface } from "@/components/season/surface"

/**
 * The floor of the home page's stadium as in the pictures of the other stadiums (tools/flat): its matter, where they play on it,
 * and the floodlights. Made once by a shader, in metres from the centre of the court. The words are on it: the court stays near
 * its own colour, and the light and the wear go around them.
 */
const VERTEX = `attribute vec2 at; void main() { gl_Position = vec4(at, 0., 1.); }`
const FRAGMENT = `precision highp float;
uniform vec2 size; uniform float metre, upright, kind, fine; uniform vec3 court, surround;
const vec2 HALF = vec2(11.885, 5.485);
float luck(vec2 p) { vec3 q = fract(vec3(p.xyx) * .1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z) * 2. - 1.; }
/** Soft noise around 0, 'wide' metres between two bumps; what is too fine for the screen is left out. */
float cloud(vec2 p, vec2 wide, float seed) {
  vec2 q = vec2(p.x * .8 - p.y * .6, p.x * .6 + p.y * .8);
  q = (wide.x == wide.y ? q : p) / wide + seed * vec2(37.3, 71.9) + 300.;
  vec2 i = floor(q), f = fract(q); f = f * f * (3. - 2. * f);
  float n = mix(mix(luck(i), luck(i + vec2(1, 0)), f.x), mix(luck(i + vec2(0, 1)), luck(i + vec2(1, 1)), f.x), f.y);
  return 1.5 * n * smoothstep(.25, 1.05, min(wide.x, wide.y) / fine);
}
float cloud(vec2 p, float wide, float seed) { return cloud(p, vec2(wide), seed); }
float sq(float x) { return x * x; }
float some(vec2 id, float seed) { return luck(id * 1.7 + seed * 13.1 + 500.) * .5 + .5; }

/** What balls and shoes leave: at most one mark in each square of 'cell' metres, where 'often' says so. 'size': half its length, at
    least and at most, and half its width. It is made of fine hairs along its way, strong where it begins, then it fades out. */
float marks(vec2 p, float cell, vec3 size, float turn, float bend, float often, float seed) {
  if (often < .01) return 0.;
  float most = 0.;
  vec2 mine = floor(p / cell);
  for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
    vec2 id = mine + vec2(i, j);
    if (some(id, seed) > often) continue;
    vec2 d = p - (id + .5 + .45 * vec2(luck(id + 40.5), luck(id + 91.5))) * cell;
    float a = luck(id + 130.5) * turn + (some(id, seed + 3.) < .5 ? 3.1416 : 0.);
    float half_ = mix(size.x, size.y, some(id, seed + 1.));
    float u = (d.x * cos(a) + d.y * sin(a)) / half_;
    float v = (d.y * cos(a) - d.x * sin(a)) / size.z + bend * luck(id + 170.5) * u * u;
    float hairs = .55 + .45 * luck(floor(vec2(v * 4., 0.)) + id * 3.) + .5 * cloud(p, .035, seed + 5.);
    most = max(most, exp(-sq(sq(u)) - sq(sq(v))) * mix(1., .25, smoothstep(-1., 1., u)) * clamp(hairs, 0., 1.) * (.45 + .55 * some(id, seed + 2.)));
  }
  return most;
}

vec3 acrylic(vec2 p, vec2 far, float play) {
  vec3 ink = mix(court, surround, step(0., max(far.x - HALF.x, far.y - HALF.y)));
  ink *= 1. + cloud(p, .026, 1.) * .06 + cloud(p, .045, 2.) * .03 + cloud(p, .4, 3.) * .016 + cloud(p, 1.2, 4.) * .024 + cloud(p, vec2(6., 3.), 5.) * .03;
  // Paler where the paint is worn, in fine scratches along the way they run.
  float worn = play * .15 * clamp(.6 + cloud(p, .7, 6.) * .3 + cloud(p, .16, 7.) * .3 + cloud(p, vec2(.03, .045), 8.) * .5, 0., 1.4);
  ink = mix(ink, vec3(.84, .92, .97), worn);
  // Shoes behind the baselines, balls in the boxes and deep.
  float deep = exp(-sq((far.x - 10.4) / 1.3) - sq(sq(p.y / 4.))), box = exp(-sq((far.x - 5.4) / 1.5) - sq(sq(p.y / 3.8)));
  ink = mix(ink, court * .28, marks(p, .5, vec3(.08, .24, .016), 1.5, 1.6, play * .5, 1.) * .38);
  ink = mix(ink, court * .28, marks(p + 7.3, .8, vec3(.14, .36, .012), 1.5, 3., play * .4, 2.) * .34);
  return mix(ink, vec3(.87, .95, .86), marks(p, .42, vec3(.045, .085, .03), .4, 0., max(deep, box) * .2, 3.) * .3);
}
vec3 clay(vec2 p, vec2 far, float play) {
  vec3 ink = mix(court, surround, clamp(max(far.x - HALF.x - 1., far.y - HALF.y - .5) / 5., 0., 1.));
  // The net they drag over it, by hand: never quite straight.
  float y = p.y + cloud(p, vec2(11., 7.), 1.) * .06;
  ink *= 1. + cloud(vec2(p.x, y), vec2(5., .06), 2.) * .022 + cloud(vec2(p.x, y), vec2(9., .11), 3.) * .03 + cloud(vec2(p.x, y), vec2(13., .3), 4.) * .03
    + clamp(sin(y / 1.9 * 3.1416) * 2., -1., 1.) * .018 + cloud(p, .026, 5.) * .06 + cloud(p, .05, 6.) * .03 + cloud(p, .6, 7.) * .018;
  ink = mix(ink, court * .6, max(0., cloud(p, vec2(5., 3.4), 9.) - .2) * .12);
  vec3 dry = vec3(.9, .66, .49);
  ink = mix(ink, dry, play * .36 * clamp(.6 + cloud(p, .45, 10.) * .45 + cloud(p, vec2(.22, .05), 11.) * .4 + cloud(p, .05, 12.) * .3, 0., 1.3));
  // Long slides, dry, with the damp clay they push at their end; the feet; and the balls.
  float deep = exp(-sq((far.x - 9.) / 2.6) - sq(sq(p.y / 4.))), slide = marks(p, .9, vec3(.3, .62, .07), .35, .5, play * .75, 1.);
  ink = mix(ink, dry, slide * .5);
  ink = mix(ink, court * .5, marks(p - vec2(0., .07), .9, vec3(.3, .62, .018), .35, .5, play * .75, 1.) * .35);
  ink = mix(ink, court * .5, marks(p + 3.1, .34, vec3(.07, .15, .045), 1.5, .4, play * .6, 2.) * .34);
  ink = mix(ink, dry, marks(p + 5.7, .34, vec3(.06, .14, .04), 1.5, .4, play * .5, 4.) * .36);
  return mix(ink, court * .55, marks(p, .46, vec3(.05, .09, .032), .4, 0., deep * .16, 3.) * .42);
}
vec3 grass(vec2 p, vec2 far, float play) {
  vec3 ink = mix(court, surround, clamp(max(far.x - HALF.x - 4., far.y - HALF.y - 3.) / 3., 0., 1.));
  float band = clamp(sin((p.y + cloud(p, vec2(4.8, 1.2), 1.) * .025) / (HALF.y / 4.) * 3.1416) * 7., -1., 1.);
  ink *= .98 + band * .12 + (cloud(p, vec2(.055, .024), 2.) * .11 + cloud(p, vec2(.09, .04), 3.) * .055 + cloud(p, .3, 4.) * .02) * (1. + .25 * band) + cloud(p, 1.7, 5.) * .03;
  float tufts = .66 + cloud(p, .1, 6.) * .2 + cloud(p, .28, 7.) * .26 + cloud(p, .9, 8.) * .24;
  vec3 dust = vec3(.72, .63, .41) * (1. + cloud(p, .04, 9.) * .08 + cloud(p, .13, 10.) * .05);
  return mix(ink, dust, smoothstep(.1, 1., play * 1.15 * tufts) * .8);
}

/** How much of a pixel a bar takes, from a to b. */
float bar(vec2 p, vec2 a, vec2 b, float wide) {
  vec2 d = max(a - p, p - b);
  return clamp(.5 - (max(d.x, d.y) - wide / 2.) / fine, 0., 1.);
}
/** Painted, or dusted by clay and grass: a little uneven, never broken. On a phone the words are on the line between the boxes. */
vec3 lines(vec2 p, vec2 far, vec3 ink) {
  float wide = max(.06, 2. * fine), line = max(bar(far, vec2(HALF.x, 0.), HALF, max(.1, 3. * fine)), bar(far, vec2(0., HALF.y), HALF, wide));
  line = max(line, max(bar(far, vec2(0., 4.115), vec2(HALF.x, 4.115), wide), bar(far, vec2(6.4, 0.), vec2(6.4, 4.115), wide)));
  line = max(line, bar(far, vec2(HALF.x - .2, 0.), vec2(HALF.x, 0.), wide));
  if (upright < .5) line = max(line, bar(far, vec2(0.), vec2(6.4, 0.), wide));
  float dust = kind < .5 ? .06 : kind < 1.5 ? .18 : .12;
  return mix(ink, vec3(.98, .98, .96), line * (1. - dust * clamp(.4 + cloud(p, .12, 20.) * .5 + cloud(p, .5, 21.) * .5, 0., 1.)));
}
/** From above: its white band, its posts, and a soft shadow on both sides, for the lights are on both. */
vec3 net(vec2 p, vec2 far, vec3 ink) {
  const float POST = 6.4;
  float side = p.x > 0. ? 1.1 : .6;
  ink *= 1. - (p.x > 0. ? .34 : .22) * pow(max(0., 1. - far.x / side), 1.6) * (1. - smoothstep(POST - .5, POST + .1, far.y));
  ink = mix(ink, vec3(.05, .07, .09), bar(far, vec2(0.), vec2(0., POST), max(.15, 5. * fine)) * .5);
  ink = mix(ink, vec3(.98, .98, .97), bar(far, vec2(0.), vec2(0., POST), max(.09, 3. * fine)));
  float post = length(far - vec2(0., POST));
  ink = mix(ink, vec3(.08, .11, .12), clamp(.5 - (post - .15) / fine, 0., 1.) * .8);
  return mix(ink, vec3(.92, .94, .95), clamp(.5 - (post - .1) / fine, 0., 1.));
}
void main() {
  vec2 p = (gl_FragCoord.xy - size / 2.) / metre;
  if (upright > .5) p = vec2(-p.y, p.x);
  vec2 far = abs(p);
  float play = exp(-sq((far.x - HALF.x - .35) / 1.1) - sq(sq(p.y / 3.6)));
  vec3 ink = kind < .5 ? acrylic(p, far, play) : kind < 1.5 ? clay(p, far, play) : grass(p, far, play);
  // Floodlights from both sides: a pool of light on the court, darker to the wall, and a satin shine on acrylic.
  ink *= (kind < .5 ? 1.06 : 1.02) - .36 * min(1., sq(p.x / 19.) + sq(p.y / 11.));
  float shine = 0.;
  for (int x = 0; x < 2; x++) for (int y = 0; y < 2; y++) shine += exp(-sq((far.x - (x == 0 ? 3.6 : 10.5)) / 2.9) - sq((p.y - (y == 0 ? 4.9 : -4.9)) / 1.7));
  ink = kind < .5 ? mix(ink, vec3(.93, .97, 1.), shine * (.1 + .02 * cloud(p, .1, 30.))) : ink * (1. + .07 * shine);
  ink = net(p, far, lines(p, far, ink));
  gl_FragColor = vec4(ink, 1.);
}`

const KINDS: Surface[] = ["hard", "clay", "grass"]
/** "#0072b8" in numbers from 0 to 1. */
export const rgb = (hex: string) => [1, 3, 5].map((at) => parseInt(hex.slice(at, at + 2), 16) / 255) as [number, number, number]

/** `metre`: pixels in one. Nothing without WebGL: the plain floor (ground.ts) is there for that. */
export function surfaceOf(width: number, height: number, metre: number, upright: boolean, kind: Surface, colors: { court: string; surround: string }) {
  const canvas = Object.assign(document.createElement("canvas"), { width, height })
  const gl = canvas.getContext("webgl", { antialias: false, depth: false, preserveDrawingBuffer: true })
  if (!gl) return
  const program = gl.createProgram()
  for (const [type, source] of [[gl.VERTEX_SHADER, VERTEX], [gl.FRAGMENT_SHADER, FRAGMENT]] as const) {
    const shader = gl.createShader(type)!
    gl.shaderSource(shader, source)
    gl.compileShader(shader)
    gl.attachShader(program, shader)
  }
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) return
  gl.useProgram(program)
  // One triangle, larger than the picture.
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer())
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW)
  gl.enableVertexAttribArray(0)
  gl.vertexAttribPointer(gl.getAttribLocation(program, "at"), 2, gl.FLOAT, false, 0, 0)
  const at = (name: string) => gl.getUniformLocation(program, name)
  gl.viewport(0, 0, width, height)
  gl.uniform2f(at("size"), width, height)
  for (const [name, value] of Object.entries({ metre, upright: +upright, kind: KINDS.indexOf(kind), fine: 1 / metre })) gl.uniform1f(at(name), value)
  gl.uniform3f(at("court"), ...rgb(colors.court))
  gl.uniform3f(at("surround"), ...rgb(colors.surround))
  gl.drawArrays(gl.TRIANGLES, 0, 3)
  return { canvas, free: () => gl.getExtension("WEBGL_lose_context")?.loseContext() }
}
