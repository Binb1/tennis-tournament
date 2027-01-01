import { mix, type Surface } from "@/components/season/surface"

/**
 * The floor of the home page's stadium, painted once on a canvas: a real surface seen from above, flat and even. The words are
 * on it, so it is never lighter than the colour of the court (white words on that one have a contrast of 5).
 */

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
  const luck = luckOf(7)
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
    // A few slides behind the baselines.
    ctx.strokeStyle = dry
    ctx.lineCap = "round"
    ctx.lineWidth = 0.055
    ctx.globalAlpha = 0.3
    ctx.beginPath()
    for (const end of [-1, 1]) {
      for (let i = 0; i < 14; i++) {
        const [x, y] = [end * (LONG + luck(0.4, 1.7)), (i / 7 - 1) * wide * 0.8 + luck(-0.3, 0.3)]
        ctx.moveTo(x, y)
        ctx.quadraticCurveTo(x + luck(-0.15, 0.15), y + 0.35, x + luck(-0.12, 0.12), y + luck(0.5, 1))
      }
    }
    ctx.stroke()
    ctx.globalAlpha = 1
    return sprinkle(ctx, 0.045)
  }

  // Mown in stripes across the court.
  const stripe = LONG / 9
  for (let i = -20; i < 20; i += 2) box("rgb(0 0 0 / 0.13)", i * stripe, -far, stripe, 2 * far)
  sprinkle(ctx, 0.05, 5)
}
