import { bowl, levels, WALL, type Seat } from "@/components/court/bowl"
import { STADIUMS } from "@/components/court/stadiums"
import { luckOf, paintGround } from "@/components/home/ground"
import { BACK, LENGTH, type Plan } from "@/components/home/plan"
import { GROUNDS, surfaceKind } from "@/components/season/arenas"
import { mix } from "@/components/season/surface"
import type { ThemeId } from "@/lib/theme"

/**
 * The stadium of the home page, painted once, in the evening: flat shapes, the court bright and the stands in darker tones of
 * its colour. What moves are more pictures of the same people, put over it: `cheer`, everyone in lighter colours with their
 * phones up, and `sparks`, a few phones.
 */

type Ctx = CanvasRenderingContext2D
const WHITE = "#ffffff"
const PHONE = "#fff6dc"

/** `dpr`: pixels in one px. */
export function paint(still: Ctx, cheer: Ctx, sparks: Ctx[], plan: Plan, theme: ThemeId, dpr: number) {
  const { stand, unit, width, height } = plan
  const { outline, seats } = bowl(stand)
  const tiers = levels(stand.tiers)
  const ground = GROUNDS[theme]
  const dark = mix(ground.court, "#04050c", 0.78)

  for (const ctx of [still, cheer, ...sparks]) ctx.setTransform(unit * dpr, 0, 0, unit * dpr, (width / 2) * dpr, (height / 2) * dpr)
  const fill = (d: string, color: string) => {
    still.fillStyle = color
    still.fill(new Path2D(d))
  }

  /* ---------- the stands, from the outside in: a flat step of tone from one tier to the next ---------- */

  const seat = mix(mix(STADIUMS[theme].colors.seats, theme === "usopen" ? ground.court : ground.surround, 0.25), dark, 0.55)
  const tones = tiers.map((_, i) => mix(seat, dark, 0.3 * i))
  for (let i = tiers.length - 1; i >= 0; i--) fill(outline(tiers[i].end), tones[i])

  /* ---------- the crowd: by share, close tones of the stands, then a few light ones ---------- */

  const light = mix(ground.court, PHONE, 0.62)
  const wear: [number, string, number][] = [
    [0.38, ground.court, 0.08],
    [0.34, ground.court, 0.2],
    [0.18, light, 0.13],
    [0.08, light, 0.23],
    [0.02, light, 0.4],
  ]
  const luck = luckOf(23)
  const groups = tiers.map(() => wear.map((): Seat[] => []))
  for (const one of seats) {
    // Only those in the window.
    if (Math.abs(one.x) * unit > width / 2 + 4 || Math.abs(one.y) * unit > height / 2 + 4) continue
    let chance = luck()
    const kind = Math.max(0, wear.findIndex(([share]) => (chance -= share) < 0))
    groups[tiers.findIndex((tier) => one.o < tier.end)][kind].push({ ...one, x: one.x + luck(-1.5, 1.5), y: one.y + luck(-1.5, 1.5) })
  }
  const people = (ctx: Ctx, some: Seat[], color: string, size = 1.27) => {
    ctx.fillStyle = color
    ctx.beginPath()
    for (const { x, y, r } of some) {
      ctx.moveTo(x + r * size, y)
      ctx.arc(x, y, r * size, 0, 2 * Math.PI)
    }
    ctx.fill()
  }
  groups.forEach((kinds, i) =>
    kinds.forEach((some, kind) => {
      const [, to, share] = wear[kind]
      const color = mix(tones[i], to, share)
      const phones = (ctx: Ctx, from: number, count: number) => people(ctx, some.filter((one) => one.luck >= from && one.luck < from + count), PHONE, 0.9)
      people(still, some, color)
      phones(still, 0.3, 0.004)
      people(cheer, some, mix(color, ground.court, 0.5))
      phones(cheer, 0, 0.3)
      sparks.forEach((ctx, k) => phones(ctx, 0.31 + k * 0.01, 0.005))
    }),
  )

  /* ---------- the floor, along x, in px then in metres ---------- */

  fill(outline(WALL + 2 / unit), ground.wall)
  still.clip(new Path2D(outline(0)))
  still.scale(1 / unit, 1 / unit)
  if (plan.upright) still.rotate(Math.PI / 2)
  still.save()
  const metre = plan.long / LENGTH
  still.scale(metre, metre)
  paintGround(still, surfaceKind(theme), { court: ground.court, surround: mix(ground.surround, dark, 0.35) }, plan.wide / 2 / metre, 22)
  still.restore()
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
