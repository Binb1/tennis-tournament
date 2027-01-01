import { bowl, levels, WALL, type Seat } from "@/components/court/bowl"
import { STADIUMS } from "@/components/court/stadiums"
import { luckOf, paintGround, paintMarks } from "@/components/home/ground"
import { BACK, LENGTH, type Plan } from "@/components/home/plan"
import { surfaceOf } from "@/components/home/surface"
import { GROUNDS, surfaceKind } from "@/components/season/arenas"
import { mix } from "@/components/season/surface"
import type { ThemeId } from "@/lib/theme"

/**
 * The stadium of the home page, painted once: thousands of people in the colours of the tournament, brighter near the court, and
 * soft shadows. What moves are more pictures, put over it: each of `risen` has a few of the same people, standing.
 */

type Ctx = CanvasRenderingContext2D
const WHITE = "#ffffff"
const DARK = "#0b0d1a"

/** Who is there, by share. */
function crowdOf(theme: ThemeId): [number, string][] {
  const { seats, shirts } = STADIUMS[theme].colors
  const { court } = GROUNDS[theme]
  const clay = surfaceKind(theme) === "clay"
  return [
    [0.26, clay ? mix(court, "#d9a66b", 0.55) : mix(court, WHITE, 0.06)],
    [0.18, mix(seats, clay ? "#e0b98a" : court, 0.5)],
    [0.14, "#fbf6ea"],
    [0.12, mix(seats, "#f4e3cf", 0.6)],
    [0.1, shirts[0]],
    [0.06, shirts[1]],
    [0.06, shirts[2]],
    [0.08, "#1d1a2b"],
  ]
}

/** Steps of light on the people: one fill for each colour in each light. */
const STEPS = 8
/** How many of the people are in one picture of those who stand. */
const SHARE = 0.05

/** `dpr`: pixels in one px. */
export function paint(still: Ctx, risen: Ctx[], plan: Plan, theme: ThemeId, dpr: number) {
  const { stand, unit, width, height } = plan
  const { outline, seats } = bowl(stand)
  const tiers = levels(stand.tiers)
  const ground = GROUNDS[theme]
  const colors = STADIUMS[theme].colors
  const px = 1 / unit

  for (const ctx of [still, ...risen]) ctx.setTransform(unit * dpr, 0, 0, unit * dpr, (width / 2) * dpr, (height / 2) * dpr)
  const fill = (d: string, color: string) => {
    still.fillStyle = color
    still.fill(new Path2D(d), "evenodd")
  }
  const stroke = (d: string, color: string, thick: number) => {
    still.strokeStyle = color
    still.lineWidth = thick * px
    still.stroke(new Path2D(d))
  }
  /** Only the blurred shadow of all but a shape, in px: what makes it is outside, at the left (Safari has no blur filter). */
  const large = Math.max(width, height) // it is as wide as 1.5 of these, and goes 2 away: nothing of it is ever seen
  const shadowIn = (d: string, alpha: number, dx: number, dy: number, blur: number) => {
    const away = 2 * large * dpr
    const half = 0.75 * large * px
    still.save()
    still.shadowColor = `rgb(0 0 0 / ${alpha})`
    still.shadowBlur = blur * dpr
    still.shadowOffsetX = dx * dpr + away
    still.shadowOffsetY = dy * dpr
    still.translate((-away / dpr) * px, 0)
    fill(`M${-half} ${-half}H${half}V${half}H${-half}Z${d}`, "#000")
    still.restore()
  }

  /* ---------- the stands, and the shadow at the foot of each upper tier ---------- */

  const floor = mix(colors.seats, DARK, 0.62)
  fill("M-9999-9999H9999V9999H-9999Z", floor)
  tiers.slice(1).forEach((tier) => {
    still.save()
    still.clip(new Path2D(outline(tier.first - 9)))
    shadowIn(outline(tier.first - 9), 0.7, 3, 5, 12)
    still.restore()
  })

  /* ---------- the crowd ---------- */

  const wear = crowdOf(theme)
  const luck = luckOf(23)
  const reach = plan.upright ? 60 : 130
  const lightOn = ({ x, y, o }: Seat) => {
    // Never the same everywhere, or it is only noise; and the stands at the bottom and at the right face the sun.
    const cloud = 0.05 * Math.sin(x / 61 + 1) * Math.sin(y / 47) + 0.05 * Math.sin((x + y) / 29)
    const sun = (0.13 * (x * 0.55 + y * 0.83)) / Math.hypot(x, y)
    return 0.12 + 0.7 * Math.exp((-o * unit) / reach) + sun + cloud
  }
  const groups = wear.map(() => Array.from({ length: STEPS + 1 }, (): Seat[] => []))
  for (const one of seats) {
    // Only those in the window.
    if (Math.abs(one.x) * unit > width / 2 + 4 || Math.abs(one.y) * unit > height / 2 + 4) continue
    let chance = luck()
    const kind = Math.max(0, wear.findIndex(([share]) => (chance -= share) < 0))
    const light = Math.min(1, Math.max(0, lightOn(one) + luck(-0.13, 0.13)))
    groups[kind][Math.round(light * STEPS)].push({ ...one, x: one.x + luck(-1.9, 1.9), y: one.y + luck(-1.9, 1.9), r: luck(3.7, 4.9) })
  }
  const people = (ctx: Ctx, some: Seat[], color: string, dx = 0, dy = 0) => {
    ctx.fillStyle = color
    ctx.beginPath()
    for (const { x, y, r } of some) {
      ctx.moveTo(x + dx + r, y + dy)
      ctx.arc(x + dx, y + dy, r, 0, 2 * Math.PI)
    }
    ctx.fill()
  }
  const unlit = mix(colors.seats, "#000000", 0.5)
  for (const some of groups.flat()) people(still, some, unlit, 1, 1.5)
  groups.forEach((steps, kind) => {
    const [, color] = wear[kind]
    steps.forEach((some, step) => people(still, some, mix(unlit, color, step / STEPS)))
  })
  // Who stands is a little larger, nearer to us, with a shadow, and keeps the same colours.
  risen.forEach((ctx, i) => {
    const these = (some: Seat[]) => some.filter((one) => one.luck >= i * SHARE && one.luck < (i + 1) * SHARE).map((one) => ({ ...one, r: one.r * 1.2 }))
    for (const some of groups.flat()) people(ctx, these(some), mix(unlit, "#000000", 0.35), 1.6, 2.8)
    groups.forEach((steps, kind) => steps.forEach((some, step) => people(ctx, these(some), mix(unlit, wear[kind][1], (step * 0.88) / STEPS), 0, -1.2)))
  })
  // The thin wall in front of the upper tiers, over the people.
  tiers.slice(1).forEach((tier) => stroke(outline(tier.first - 7), mix("#a9b6cf", colors.seats, 0.45), 1.8))

  /* ---------- the floor, along x, in px then in metres ---------- */

  const wall = outline(WALL + 2 * px)
  fill(wall, ground.wall)
  stroke(wall, mix(ground.wall, WHITE, 0.5), 1.2)
  still.clip(new Path2D(outline(0)))
  const metre = plan.long / LENGTH
  const kind = surfaceKind(theme)
  const surface = surfaceOf(still.canvas.width, still.canvas.height, metre * dpr, plan.upright, kind, ground)
  if (surface) {
    still.save()
    still.resetTransform()
    still.drawImage(surface.canvas, 0, 0)
    still.restore()
    surface.free()
  }
  still.save()
  still.scale(px * metre, px * metre)
  if (plan.upright) still.rotate(Math.PI / 2)
  if (!surface) paintGround(still, kind, ground, plan.wide / 2 / metre, 22)
  paintMarks(still, kind, ground.court)
  still.restore()
  shadowIn(outline(0), 0.42, 7, 11, 22)
  still.scale(px, px)
  if (plan.upright) still.rotate(Math.PI / 2)
  paintLines(still, plan)
}

/** The lines and the net. On a phone the words are across the service boxes: the line between them is left out. */
function paintLines(ctx: Ctx, { long, wide, singles, upright }: Plan) {
  const [x, y, side] = [long / 2, wide / 2, singles / 2]
  const box = x - long * BACK
  ctx.strokeStyle = WHITE
  ctx.lineWidth = 2.2
  ctx.strokeRect(-x, -y, long, wide)
  ctx.stroke(new Path2D(`M${-x} ${-side}H${x}M${-x} ${side}H${x}M${-box} ${-side}V${side}M${box} ${-side}V${side}M${-x} 0h6M${x} 0h-6${upright ? "" : `M${-box} 0H${box}`}`))
  const post = y + (upright ? 7 : 14)
  ctx.lineWidth = 4
  ctx.stroke(new Path2D(`M0 ${-post}V${post}`))
}
