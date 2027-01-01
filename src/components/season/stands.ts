import { lessMotion } from "@/lib/utils"

/**
 * The crowd of a stadium picture claps, now and then, as after a point: most clap, some stand up for a second. Only the people who
 * move are drawn, on a canvas over the picture: with no WebGL, or without a file, the picture stays as it is.
 *
 * Three pictures of tools/stadiums.py are mixed: everyone sitting, everyone standing, and the map: red and green say who sits
 * there, blue that it is a seat.
 */
const VERTEX = `attribute vec2 at; varying vec2 uv; void main() { uv = vec2(at.x * .5 + .5, .5 - at.y * .5); gl_Position = vec4(at, 0., 1.); }`
const FRAGMENT = `precision highp float; varying vec2 uv;
uniform sampler2D sitting, standing, map; uniform float clap, seed;
float luck(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bump(float a, float b, float c, float d, float x) { return smoothstep(a, b, x) * (1. - smoothstep(c, d, x)); }
void main() {
  vec3 seat = texture2D(map, uv).rgb;
  if (seat.b < .1) discard;
  float who = luck(vec2(seat.r, floor(seat.g * 64.))), mood = luck(vec2(who, seed)), time = clap - who * .7;
  float hands = step(mood, .75) * bump(0., .2, 1.8, 2.4, time), up = step(.86, mood) * bump(0., .25, 1.1, 1.5, time);
  vec2 at = uv + vec2(0., .0008 * hands * abs(sin(clap * 11. + who * 6.28)));
  vec3 color = mix(texture2D(sitting, at).rgb, texture2D(standing, at - vec2(0., (1. - up) * .002)).rgb, up);
  float seen = max(hands, up);
  gl_FragColor = vec4(color * seen, seen);
}`
const [WIDTH, HEIGHT] = [1200, 960]
/** How long they clap, in seconds. */
const CLAP = 3.2

type Painter = { gl: WebGLRenderingContext; set: (name: string, value: number) => void }

/** One for the whole site: a browser allows only a few. */
let shared: Painter | null | undefined
function painter() {
  if (shared === undefined) shared = newPainter()
  return shared
}
function newPainter(): Painter | null {
  const canvas = Object.assign(document.createElement("canvas"), { width: WIDTH, height: HEIGHT })
  const gl = canvas.getContext("webgl", { antialias: false, depth: false })
  if (!gl) return null
  canvas.addEventListener("webglcontextlost", () => (shared = undefined))
  const program = gl.createProgram()
  for (const [kind, source] of [[gl.VERTEX_SHADER, VERTEX], [gl.FRAGMENT_SHADER, FRAGMENT]] as const) {
    const shader = gl.createShader(kind)!
    gl.shaderSource(shader, source)
    gl.compileShader(shader)
    gl.attachShader(program, shader)
  }
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) return null
  gl.useProgram(program)
  // One triangle, larger than the picture.
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer())
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW)
  const at = gl.getAttribLocation(program, "at")
  gl.enableVertexAttribArray(at)
  gl.vertexAttribPointer(at, 2, gl.FLOAT, false, 0, 0)
  ;["sitting", "standing", "map"].forEach((name, i) => gl.uniform1i(gl.getUniformLocation(program, name), i))
  return { gl, set: (name, value) => gl.uniform1f(gl.getUniformLocation(program, name), value) }
}

async function picture(url: string) {
  const file = await fetch(url)
  if (!file.ok) throw new Error(`${url}: ${file.status}`)
  return createImageBitmap(await file.blob(), { colorSpaceConversion: "none" })
}

function texture({ gl }: Painter, image: ImageBitmap, filter: number) {
  const made = gl.createTexture()
  gl.bindTexture(gl.TEXTURE_2D, made)
  gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE)
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, image)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, filter)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, filter)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE)
  image.close()
  return made
}

/** `canvas`: over the night picture of the stadium of this theme, in the same box. Answers how to stop. */
export function applaud(canvas: HTMLCanvasElement, theme: string) {
  const view = canvas.getContext("2d")
  const paint = painter()
  let textures: WebGLTexture[] = []
  let frame = 0
  let timer = 0
  let stopped = false

  const wait = () => (timer = window.setTimeout(start, 7000 + 4000 * Math.random()))
  function start() {
    const { top, bottom } = canvas.getBoundingClientRect()
    if (document.hidden || bottom < 0 || top > innerHeight || lessMotion()) return wait()
    // As many pixels as on the screen, never more than the picture has.
    canvas.width = Math.min(WIDTH, Math.round(canvas.clientWidth * devicePixelRatio))
    canvas.height = Math.round((canvas.width * HEIGHT) / WIDTH)
    view!.imageSmoothingQuality = "high"
    const began = performance.now()
    const seed = Math.ceil(99 * Math.random())
    const draw = () => {
      const { gl, set } = paint!
      const time = (performance.now() - began) / 1000
      view!.clearRect(0, 0, canvas.width, canvas.height)
      if (gl.isContextLost()) return
      if (time > CLAP) return wait()
      textures.forEach((one, i) => {
        gl.activeTexture(gl.TEXTURE0 + i)
        gl.bindTexture(gl.TEXTURE_2D, one)
      })
      set("clap", time)
      set("seed", seed)
      gl.clear(gl.COLOR_BUFFER_BIT)
      gl.drawArrays(gl.TRIANGLES, 0, 3)
      view!.drawImage(gl.canvas, 0, 0, canvas.width, canvas.height)
      frame = requestAnimationFrame(draw)
    }
    draw()
  }

  if (view && paint) {
    Promise.all(["night-1200", "up", "map"].map((name) => picture(`/stadiums/${theme}-${name}.webp`)))
      .then((images) => {
        if (stopped) return images.forEach((image) => image.close())
        textures = images.map((image, i) => texture(paint, image, i === 2 ? paint.gl.NEAREST : paint.gl.LINEAR))
        start()
      })
      .catch(() => {}) // the picture stays
  }
  return () => {
    stopped = true
    cancelAnimationFrame(frame)
    clearTimeout(timer)
    textures.forEach((one) => paint!.gl.deleteTexture(one))
  }
}
