import { lessMotion } from "@/lib/utils"

/**
 * The crowd of a stadium picture is never quite still: here and there, some people stand up for a while. Only the people who move are drawn, on a canvas over the picture: with no WebGL, or without a file,
 * the picture stays as it is.
 *
 * Three pictures (tools/stadiums.py, tools/flat.py) are mixed: everyone sitting, everyone standing, and the map: red and green say
 * who sits there, blue that it is a seat.
 */
const VERTEX = `attribute vec2 at; varying vec2 uv; void main() { uv = vec2(at.x * .5 + .5, .5 - at.y * .5); gl_Position = vec4(at, 0., 1.); }`
const FRAGMENT = `precision highp float; varying vec2 uv;
uniform sampler2D sitting, standing, map; uniform float time;
float luck(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bump(float a, float b, float c, float d, float x) { return smoothstep(a, b, x) * (1. - smoothstep(c, d, x)); }
void main() {
  vec3 seat = texture2D(map, uv).rgb;
  if (seat.b < .1) discard;
  float who = luck(vec2(seat.r, floor(seat.g * 64.)));
  // Each one has a turn of 5 to 9 seconds, and stands in two out of five.
  float turns = time / (5. + 4. * who) + who * 17., turn = fract(turns) * (5. + 4. * who);
  float up = step(luck(vec2(who, floor(turns))), .4) * bump(0., .3, 1.7, 2.1, turn);
  gl_FragColor = vec4(mix(texture2D(sitting, uv).rgb, texture2D(standing, uv - vec2(0., (1. - up) * .002)).rgb, up) * up, up);
}`
/** Pictures in a second: enough for people, and light for the battery. */
const RATE = 30

type Painter = { gl: WebGLRenderingContext; set: (name: string, value: number) => void }

/** One for the whole site: a browser allows only a few. */
let shared: Painter | null | undefined
function painter() {
  if (shared === undefined) shared = newPainter()
  return shared
}
function newPainter(): Painter | null {
  const canvas = document.createElement("canvas")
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

/** `canvas`: over the picture of the stadium, in the same box. `files`: sitting, standing, map. Answers how to stop. */
export function liven(canvas: HTMLCanvasElement, files: string[]) {
  const view = canvas.getContext("2d")
  const paint = painter()
  let textures: WebGLTexture[] = []
  let size = { width: 0, height: 0 }
  let timer = 0
  let stopped = false
  const began = performance.now()

  function draw() {
    const { gl, set } = paint!
    if (gl.isContextLost()) return view!.clearRect(0, 0, canvas.width, canvas.height)
    const { top, bottom } = canvas.getBoundingClientRect()
    const seen = !document.hidden && bottom > 0 && top < innerHeight && !lessMotion()
    timer = window.setTimeout(() => requestAnimationFrame(() => stopped || draw()), seen ? 1000 / RATE - 8 : 1000)
    if (!seen) return
    // As many pixels as on the screen, never more than the picture has.
    const width = Math.min(size.width, Math.round(canvas.clientWidth * devicePixelRatio))
    const height = Math.round((width * size.height) / size.width)
    if (canvas.width !== width || canvas.height !== height) Object.assign(canvas, { width, height })
    // Shared by all the stadiums of the page.
    if (gl.canvas.width !== width || gl.canvas.height !== height) Object.assign(gl.canvas, { width, height })
    gl.viewport(0, 0, width, height)
    textures.forEach((one, i) => {
      gl.activeTexture(gl.TEXTURE0 + i)
      gl.bindTexture(gl.TEXTURE_2D, one)
    })
    set("time", (performance.now() - began) / 1000)
    gl.clear(gl.COLOR_BUFFER_BIT)
    gl.drawArrays(gl.TRIANGLES, 0, 3)
    view!.clearRect(0, 0, width, height)
    view!.drawImage(gl.canvas, 0, 0)
  }

  if (view && paint) {
    Promise.all(files.map(picture))
      .then((images) => {
        if (stopped) return images.forEach((image) => image.close())
        size = { width: images[0].width, height: images[0].height }
        textures = images.map((image, i) => texture(paint, image, i === 2 ? paint.gl.NEAREST : paint.gl.LINEAR))
        draw()
      })
      .catch(() => {}) // the picture stays
  }
  return () => {
    stopped = true
    clearTimeout(timer)
    textures.forEach((one) => paint!.gl.deleteTexture(one))
  }
}
