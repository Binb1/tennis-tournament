import { FIRST_ROW, levels, ROW } from "@/components/court/bowl"
import type { Stand } from "@/components/court/stadiums"

/** How large the court of the home page is in its window, and the stands around it, up to the edges. In px, but for the stand. */

/** Real court proportions (m). */
export const LENGTH = 23.77
const DOUBLES = 10.97
const SINGLES = 8.23
const SERVICE_FROM_NET = 6.4
/** Baseline to service line, as a share of the length. */
export const BACK = (LENGTH / 2 - SERVICE_FROM_NET) / LENGTH

/** The court the floors of stadiums.ts are made for, in their units. */
const MADE_FOR = { w: 502, h: (502 * DOUBLES) / LENGTH }
/** The shortest courts the words fit on: in a smaller window, the page scrolls. */
const SHORTEST = { wide: 600, upright: 460 }
/** From the wall to the first row. */
const FOOT = 8
/** Between two tiers, in units of the stand. */
const STEP = 12

export type Plan = ReturnType<typeof planOf>

/**
 * `upright`: the court is, for phones. `long`, `wide` and `singles`: the sizes of the court. `unit`: px in one unit of the
 * stand. `least`: how high it has to be for the words.
 */
export function planOf({ pit, tiers }: Stand, window: { width: number; height: number }, upright: boolean) {
  const ratio = DOUBLES / LENGTH
  const floor = upright ? uprightFloor(pit, ratio) : wideFloor(pit, ratio)
  const share = upright ? { w: 0.8, h: 0.925 } : { w: 0.845, h: 0.78 }
  const shortest = SHORTEST[upright ? "upright" : "wide"]
  const long = Math.max(shortest, Math.min((window.width * share.w) / floor.w, (window.height * share.h) / floor.h))
  const least = shortest * floor.h + 40
  const { width, height } = { width: window.width, height: Math.max(window.height, least) }

  // Somebody takes 2.3 or 2.6 px, a little more in a large window.
  const unit = Math.max(upright ? 2.3 : 2.6, width / 420) / ROW
  const [w, h, corner] = [floor.w, floor.h, floor.corner].map((size) => (size * long) / unit)
  /** From the units of stadiums.ts, where the people are larger, to ours. */
  const finer = (upright ? 0.55 : long / 880) / unit
  const stand = {
    pit: { ...pit, w, h, corner },
    tiers: tiers.map(({ rows, aisle, corner }, i) => ({
      rows: Math.round((rows + Math.min(tiers[i + 1]?.walk ?? 0, 18) / ROW) * finer),
      walk: i ? STEP : FOOT / unit - FIRST_ROW,
      aisle: aisle * finer,
      corner,
    })),
  }
  // All around, and up to the corners of the window.
  const reach = Math.hypot(width / unit / 2 - w / 2 + corner, height / unit / 2 - h / 2 + corner) - corner
  const top = stand.tiers[stand.tiers.length - 1]
  top.rows += Math.max(0, Math.ceil((reach - levels(stand.tiers)[tiers.length - 1].end) / ROW))

  return { upright, width, height, least, unit, stand, long, wide: long * ratio, singles: (long * SINGLES) / LENGTH }
}

/** What is inside the stands, for a court 1 long. It is as round as the real one, with enough room for the corners of the court. */
function wideFloor(pit: Stand["pit"], ratio: number) {
  const side = Math.max(0.03, ((pit.h - MADE_FOR.h) / 2) * 0.00068)
  const h = ratio + 2 * side
  const corner = (pit.corner * h) / pit.h
  return { w: 1 + 2 * Math.max(((pit.w - MADE_FOR.w) / 2) * 0.00114, room(corner, side, 0.018)), h, corner }
}
function uprightFloor(pit: Stand["pit"], ratio: number) {
  const side = 0.028
  const w = ratio + 2 * side
  const corner = Math.min(0.11, (0.5 * pit.corner * w) / pit.h)
  return { w, h: 1 + 2 * Math.max(0.034, room(corner, side, 0.008)), corner }
}
/** Past the baselines, so that the corner of the court stays `free` of the wall when it is `side` away from it. */
const room = (corner: number, side: number, free: number) => corner - Math.sqrt(Math.max(0, (corner - free) ** 2 - (corner - side) ** 2))
