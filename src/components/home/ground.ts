import { mix, type Surface } from "@/components/season/surface"

/** The floor of the home page's stadium: a plain one, where the real surface (surface.ts) cannot be made, and the marks of play. */

type Ctx = CanvasRenderingContext2D
type Colors = { court: string; surround: string }

/** From the net to the baseline, in metres. */
const LONG = 11.885

/** Small seeded random generator: always the same picture. */
export function luckOf(seed: number) {
  return (from = 0, to = 1) => from + (to - from) * ((seed = (seed * 16807) % 2147483647) / 2147483647)
}

export function canvasOf(width: number, height: number) {
  const canvas = Object.assign(document.createElement("canvas"), { width: Math.ceil(width), height: Math.ceil(height) })
  return [canvas, canvas.getContext("2d")!] as const
}

/** Covers what is clipped with fine light and dark points. `long`: blades of grass rather than sand. */
function sprinkle(ctx: Ctx, strength: number, long = 1) {
  const size = 256
  const [canvas, tile] = canvasOf(size, size)
  const image = tile.createImageData(size, size)
  const luck = luckOf(11)
  const raw = Float32Array.from({ length: size * size }, () => luck(-1, 1))
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      let value = 0
      for (let i = 0; i < long; i++) value += raw[((y + i) % size) * size + x] + 0.5 * raw[((y + i) % size) * size + ((x + 1) % size)]
      const at = (y * size + x) * 4
      image.data.fill(value > 0 ? 255 : 0, at, at + 3)
      image.data[at + 3] = (Math.abs(value) / Math.sqrt(long)) * strength * 255
    }
  }
  tile.putImageData(image, 0, 0)
  ctx.save()
  ctx.resetTransform()
  ctx.fillStyle = ctx.createPattern(canvas, "repeat")!
  ctx.fillRect(0, 0, ctx.canvas.width, ctx.canvas.height)
  ctx.restore()
}

/** In metres from the centre of the court, along x. `wide`: half its width; `far`: how far to paint. */
export function paintGround(ctx: Ctx, kind: Surface, { court, surround }: Colors, wide: number, far: number) {
  const box = (color: string, x: number, y: number, w: number, h: number) => {
    ctx.fillStyle = color
    ctx.fillRect(x, y, w, h)
  }
  box(kind === "clay" ? mix(court, surround, 0.75) : surround, -far, -far, 2 * far, 2 * far)
  box(mix(court, "#000000", 0.03), -LONG, -wide, 2 * LONG, 2 * wide)

  if (kind === "hard") return sprinkle(ctx, 0.02)

  if (kind === "clay") {
    const [dry, damp] = [mix(court, "#f0b48a", 0.45), mix(court, "#000000", 0.45)]
    // The passes of the net they drag over it, side by side: even, and only just seen.
    for (let y = -far, i = 0; y < far; y += 0.62, i++) {
      ctx.globalAlpha = i % 2 ? 0.045 : 0.02
      box(i % 2 ? damp : dry, -far, y, 2 * far, 0.62)
    }
    ctx.globalAlpha = 1
    return sprinkle(ctx, 0.045)
  }

  // Mown in stripes across the court.
  const stripe = LONG / 9
  for (let i = -20; i < 20; i += 2) box("rgb(0 0 0 / 0.13)", i * stripe, -far, stripe, 2 * far)
  sprinkle(ctx, 0.05, 5)
}

/** What balls and shoes leave, in metres from the centre of the court: most of it around the baselines. Grass keeps none. */
export function paintMarks(ctx: Ctx, kind: Surface, court: string) {
  if (kind === "grass") return
  const luck = luckOf(7)
  const bell = (middle: number, spread: number) => middle + (luck() + luck() + luck() + luck() - 2) * 1.73 * spread
  const strew = (n: number, [x, deep]: [number, number], wide: number, long: [number, number], thick: [number, number], turn: number, color: string, force: number) => {
    ctx.strokeStyle = color
    for (let i = 0; i < n; i++) {
      const [end, angle, half] = [luck() < 0.5 ? -1 : 1, bell(0, turn), luck(...long) / 2]
      const [cx, cy, dx, dy] = [end * bell(x, deep), bell(0, wide), Math.cos(angle) * half, Math.sin(angle) * half]
      ctx.globalAlpha = force * luck(0.35, 1)
      ctx.lineWidth = luck(...thick)
      ctx.beginPath()
      ctx.moveTo(cx - dx, cy - dy)
      ctx.lineTo(cx + dx, cy + dy)
      ctx.stroke()
    }
  }
  const dark = mix(court, "#000000", 0.55)
  ctx.save()
  ctx.lineCap = "round"
  if (kind === "hard") {
    strew(50, [5.6, 1.3], 2.3, [0.1, 0.24], [0.06, 0.09], 0.25, "#e0f2d6", 0.13)
    strew(70, [10.6, 1], 2.5, [0.1, 0.24], [0.06, 0.09], 0.25, "#e0f2d6", 0.17)
    strew(80, [12.7, 0.7], 2.3, [0.2, 0.6], [0.025, 0.05], 1.2, dark, 0.2)
  } else {
    strew(160, [12.5, 0.6], 2.8, [0.3, 0.95], [0.03, 0.08], 0.26, "#e6ad82", 0.2)
    strew(110, [12.3, 0.7], 2.8, [0.2, 0.7], [0.025, 0.055], 0.45, dark, 0.2)
    strew(60, [8, 2.4], 2.6, [0.1, 0.22], [0.05, 0.08], 0.3, dark, 0.22)
  }
  ctx.restore()
}
