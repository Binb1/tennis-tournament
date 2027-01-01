import type { Person } from "@/components/home/painting"
import { rgb } from "@/components/home/surface"

/**
 * The crowd of the home page comes alive, on a canvas over its picture. Here and there people stand up for a while; now and then
 * a part of the stands jumps up, as after a great point; and cameras flash, most of them in those moments. Each one keeps their
 * own colours: only the flashes are white.
 */
const PEOPLE = `precision highp float;
attribute vec4 seat; attribute vec3 ink; uniform vec2 size; uniform float time, dpr; uniform vec4 moments[3];
varying vec3 color; varying float seen, radius, half_;
float luck(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bump(float a, float b, float c, float d, float x) { return smoothstep(a, b, x) * (1. - smoothstep(c, d, x)); }
void main() {
  float who = seat.w, lasts = 5. + 4. * who, turns = time / lasts + who * 17.;
  float up = step(luck(vec2(who, floor(turns))), .32) * bump(0., .25, 1.7, 2.1, fract(turns) * lasts), jump = 0.;
  for (int i = 0; i < 3; i++) {
    // Where it starts, when, and how far it goes. It spreads, each one a little late.
    vec4 m = moments[i];
    float far = distance(seat.xy, m.xy), t = time - m.z - far / 1100. - luck(vec2(who, 7.)) * .4, stay = 1.5 + 1.1 * luck(vec2(who, 3.));
    float here = step(luck(vec2(who, m.z)), .85 * (1. - smoothstep(.45, 1., far / m.w))) * bump(0., .16, stay, stay + .5, t);
    up = max(up, here);
    jump = max(jump, here * abs(sin(t * (7. + 2. * who))));
  }
  radius = seat.z * (1. + .3 * up + .12 * jump);
  half_ = radius + 3.5;
  seen = up;
  color = ink * (1. + .22 * up);
  vec2 at = seat.xy - vec2(0., seat.z * (.5 * up + 1.1 * jump));
  // Those who sit are in the picture.
  gl_Position = up < .01 ? vec4(2., 2., 0., 1.) : vec4(at / size * vec2(2., -2.), 0., 1.);
  gl_PointSize = 2. * half_ * dpr;
}`
const PERSON = `precision highp float; varying vec3 color; varying float seen, radius, half_; uniform float dpr;
float disc(vec2 p, float r) { return clamp((r - length(p)) * dpr + .5, 0., 1.); }
void main() {
  vec2 p = (gl_PointCoord - .5) * 2. * half_;
  float body = disc(p, radius), shade = .55 * (1. - smoothstep(radius * .5, radius + 2., length(p - vec2(.8, 2.))));
  gl_FragColor = vec4(color * body, body + shade * (1. - body)) * seen;
}`
const FLASHES = `precision highp float; attribute vec4 flash; uniform vec2 size; uniform float time, dpr; varying float light;
void main() {
  // At once, then it dies in a third of a second.
  float t = time - flash.z;
  light = t < 0. || t > .5 ? 0. : smoothstep(0., .02, t) * exp(-t * 9.);
  gl_Position = light < .01 ? vec4(2., 2., 0., 1.) : vec4(flash.xy / size * vec2(2., -2.), 0., 1.);
  gl_PointSize = 72. * flash.w * dpr;
}`
const FLASH = `precision highp float; varying float light;
void main() {
  vec2 p = (gl_PointCoord - .5) * 2.;
  float far = length(p), edge = 1. - smoothstep(.6, 1., far);
  float ray = exp(-abs(p.y) * 60.) * exp(-abs(p.x) * 5.) + .6 * exp(-abs(p.x) * 60.) * exp(-abs(p.y) * 6.);
  float glow = exp(-far * far * 220.) * 2. + exp(-far * 7.) * .6 + ray * .8;
  gl_FragColor = vec4(vec3(.94, .97, 1.), 1.) * min(1., glow * light * edge);
}`

/** At most so many flashes at the same time. */
const MOST = 160
/** Seconds from one moment to the next, at least and at most, and between two flashes in a calm time. */
const REST = [4.5, 7.5]
const CALM = 0.16

/** `people`: in px from the middle. Answers how to stop, or nothing without WebGL: then the picture stays still. */
export function enliven(canvas: HTMLCanvasElement, people: Person[], { width, height }: { width: number; height: number }, dpr: number) {
  const gl = canvas.getContext("webgl", { antialias: false, depth: false })
  if (!gl || !people.length) return
  const made = (vertex: string, fragment: string) => {
    const program = gl.createProgram()
    for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]] as const) {
      const shader = gl.createShader(type)!
      gl.shaderSource(shader, source)
      gl.compileShader(shader)
      gl.attachShader(program, shader)
    }
    gl.linkProgram(program)
    gl.useProgram(program)
    gl.uniform2f(gl.getUniformLocation(program, "size"), width, height)
    gl.uniform1f(gl.getUniformLocation(program, "dpr"), dpr)
    return program
  }
  const [crowd, lights] = [made(PEOPLE, PERSON), made(FLASHES, FLASH)]
  /** Numbers for each point, and how to read them: [name, how many] one after the other. */
  const points = (program: WebGLProgram, numbers: Float32Array, parts: [string, number][]) => {
    const buffer = gl.createBuffer()
    gl.bindBuffer(gl.ARRAY_BUFFER, buffer)
    gl.bufferData(gl.ARRAY_BUFFER, numbers, gl.DYNAMIC_DRAW)
    const stride = 4 * parts.reduce((sum, [, n]) => sum + n, 0)
    return () => {
      gl.useProgram(program)
      gl.bindBuffer(gl.ARRAY_BUFFER, buffer)
      let from = 0
      for (const [name, n] of parts) {
        const at = gl.getAttribLocation(program, name)
        gl.enableVertexAttribArray(at)
        gl.vertexAttribPointer(at, n, gl.FLOAT, false, stride, from)
        from += 4 * n
      }
    }
  }
  const useCrowd = points(crowd, new Float32Array(people.flatMap(({ x, y, r, luck, color }) => [x, y, r, luck, ...rgb(color)])), [["seat", 4], ["ink", 3]])
  const sparks = new Float32Array(4 * MOST).fill(-9)
  const useLights = points(lights, sparks, [["flash", 4]])
  gl.viewport(0, 0, canvas.width, canvas.height)
  gl.enable(gl.BLEND)

  const any = (from: number, to: number) => from + (to - from) * Math.random()
  const someone = () => people[Math.floor(Math.random() * people.length)]
  const moments = new Float32Array(12).fill(-99)
  let [turn, next] = [0, 0]
  const flash = (at: Person, when: number) => {
    sparks.set([at.x + any(-2, 2), at.y - at.r, when, any(0.7, 1.5)], 4 * next)
    next = (next + 1) % MOST
  }
  /** A part of the stands jumps up; `reach`: how far, in px. */
  function moment(x: number, y: number, reach: number, when: number, cameras: number) {
    moments.set([x, y, when, reach], 4 * turn)
    turn = (turn + 1) % 3
    for (let i = 0, tries = 0; i < cameras && tries < 4000; tries++) {
      const at = someone()
      const far = Math.hypot(at.x - x, at.y - y)
      if (far > reach) continue
      flash(at, when + far / 1100 + any(0.1, 2.2))
      i++
    }
  }

  const began = performance.now()
  const large = Math.hypot(width, height)
  const small = Math.min(width, height)
  // As the page opens: all of them, from the court to the last row.
  moment(0, 0, large * 0.75, 0.5, 110)
  let [calm, again] = [3, 5.5]
  let frame = requestAnimationFrame(function draw(now) {
    frame = requestAnimationFrame(draw)
    const time = (now - began) / 1000
    if (time > calm) {
      flash(someone(), time)
      calm = time + any(0.3, 1.7) * CALM
    }
    if (time > again) {
      const at = someone()
      moment(at.x, at.y, small * any(0.3, 0.5), time, 40)
      again = time + any(REST[0], REST[1])
    }
    gl.clear(gl.COLOR_BUFFER_BIT)
    useCrowd()
    gl.uniform1f(gl.getUniformLocation(crowd, "time"), time)
    gl.uniform4fv(gl.getUniformLocation(crowd, "moments"), moments)
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA)
    gl.drawArrays(gl.POINTS, 0, people.length)
    useLights()
    gl.bufferData(gl.ARRAY_BUFFER, sparks, gl.DYNAMIC_DRAW)
    gl.uniform1f(gl.getUniformLocation(lights, "time"), time)
    gl.drawArrays(gl.POINTS, 0, MOST)
  })
  return {
    /** Where the stands are tapped, in px from the middle. */
    cheer: (x: number, y: number) => moment(x, y, small * 0.4, (performance.now() - began) / 1000, 40),
    stop: () => cancelAnimationFrame(frame),
  }
}
