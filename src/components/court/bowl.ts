import type { Side, Stand, Tier } from "@/components/court/stadiums"

/**
 * Turns the shape of a stadium (stadiums.ts) into paths and seats. Same units, origin at the centre of the pit.
 *
 * The pit is a ring of walls: four sides, and between them round or faceted corners. A place in the stands is given by
 * its wall, `d` along it (0 in its middle) and `o` outwards from the pit. The seats come from a fixed seed: same crowd
 * at every visit.
 */

type Point = [number, number]

type Wall = {
  side: Side
  at: (d: number, o: number) => Point
  /** Half its length, `o` away from the pit: neighbours meet there. */
  half: (o: number) => number
  round: boolean
}

/** `o`: how far from the pit. `person`: 0 to 6, index in the crowd's colours (see PEOPLE). `ux`/`uy`: away from the centre. `turn`: 0 to 1 around the bowl. */
export type Seat = { x: number; y: number; o: number; r: number; person: number; ux: number; uy: number; turn: number; luck: number }

/** Share of each kind of people: cream, ink, the three shirts of the tournament, pale grey, yellow. */
const PEOPLE = [0.5, 0.13, 0.12, 0.08, 0.06, 0.07, 0.04]

export const ROW = 8.8
const SEAT = 7.4
export const DOT = 6.3
export const STAIR = 7
export const RIM = 18
/** Thickness of the courtside wall, then the first row. */
export const WALL = 9
const FIRST_ROW = WALL + 4

const SIDES: [Side, Side][] = [["t", "tr"], ["r", "br"], ["b", "bl"], ["l", "tl"]]

/** The same stadium for phones: a third of the rows, thin walkways. */
export function lighter({ pit, tiers }: Stand): Stand {
  const walk = tiers.length > 2 ? 9 : 14
  return {
    pit,
    tiers: tiers.map((tier, i) => ({
      ...tier,
      rows: Math.max(2, Math.round(tier.rows / 3)),
      walk: i ? walk : 0,
      sides: tier.upright ?? tier.sides,
      ends: (tier.ends ?? 0) / 2,
    })),
  }
}

/** Each tier with the distances from the pit where it starts (its walkway), has its first row, and ends. */
export function levels(tiers: Tier[]) {
  let at = FIRST_ROW
  return tiers.map((tier) => {
    const walkway = at
    const first = at + (tier.walk ?? 0)
    at = first + tier.rows * ROW + 3
    return { ...tier, walkway, first, end: at }
  })
}
type Level = ReturnType<typeof levels>[number]

/** Depth of the stands on one side, rim included. */
export function depth(tiers: Tier[], side: Side) {
  return Math.max(...levels(tiers).map((l) => (!l.sides || l.sides.includes(side) ? l.end : 0))) + RIM
}

function wallsOf({ w, h, corner, facets }: Stand["pit"]): Wall[] {
  const turn = facets === "round" ? 0 : Math.PI / 2 / (facets + 1) // angle between two walls
  const k = Math.tan(turn / 2)
  /** A straight wall: the middle of its foot, the angle it faces, half its length at the pit. */
  const straight = (side: Side, x: number, y: number, angle: number, half: number): Wall => {
    const [nx, ny] = [Math.cos(angle), Math.sin(angle)]
    return { side, at: (d, o) => [x + nx * o - ny * d, y + ny * o + nx * d], half: (o) => half + k * o, round: false }
  }
  return SIDES.flatMap(([side, next], i) => {
    const facing = ((i - 1) * Math.PI) / 2
    const [nx, ny] = [Math.round(Math.cos(facing)), Math.round(Math.sin(facing))]
    const walls = [straight(side, (nx * w) / 2, (ny * h) / 2, facing, (nx ? h : w) / 2 - corner + corner * k)]
    // Centre of the corner that follows, clockwise.
    const cx = (nx - ny) * (w / 2 - corner)
    const cy = (ny + nx) * (h / 2 - corner)
    const middle = facing + Math.PI / 4
    if (facets === "round") {
      walls.push({
        side: next,
        at: (d, o) => [cx + (corner + o) * Math.cos(middle + d / (corner + o)), cy + (corner + o) * Math.sin(middle + d / (corner + o))],
        half: (o) => ((corner + o) * Math.PI) / 4,
        round: true,
      })
    } else {
      for (let f = 1; f <= facets; f++) {
        const angle = facing + f * turn
        walls.push(straight(next, cx + corner * Math.cos(angle), cy + corner * Math.sin(angle), angle, corner * k))
      }
    }
    return walls
  })
}

/** A wall in a tier: where its rows start and end. A stand that stops has flat ends, whatever the row. */
type Stretch = { wall: Wall; start: (o: number) => number; end: (o: number) => number }
/** Stands that touch, clockwise. `closed`: all around. */
type Run = { stretches: Stretch[]; closed: boolean }

/** `grow` makes the flat ends longer, to draw the rim. */
function runsOf(walls: Wall[], { sides, apart, ends = 0 }: Tier, grow = 0): Run[] {
  const has = walls.map((w) => !sides || sides.includes(w.side))
  const closed = !apart && has.every(Boolean)
  const n = walls.length
  const runs: Run[] = []
  // Start on a wall whose neighbour before is missing, so no run is cut in two.
  const shift = closed || apart ? 0 : has.findIndex((h, i) => h && !has[(i + n - 1) % n])
  for (let j = 0; j < n; j++) {
    const i = (j + shift) % n
    if (!has[i]) continue
    const wall = walls[i]
    const opens = apart || (!closed && !has[(i + n - 1) % n])
    const stops = apart || (!closed && !has[(i + 1) % n])
    const flat = wall.half(0) + ends + grow
    if (opens || !runs.length) runs.push({ stretches: [], closed })
    runs[runs.length - 1].stretches.push({
      wall,
      start: (o) => -(opens ? flat : wall.half(o)),
      end: (o) => (stops ? flat : wall.half(o)),
    })
  }
  return runs
}

const num = (n: number) => n.toFixed(1)
const path = (points: Point[]) => `M${points.map(([x, y]) => `${num(x)} ${num(y)}`).join("L")}`

/** The line of a run, `o` away from the pit. */
function line({ stretches }: Run, o: number) {
  return stretches.flatMap(({ wall, start, end }) => {
    const [a, b] = [start(o), end(o)]
    const steps = wall.round ? 24 : 1
    return Array.from({ length: steps + 1 }, (_, i) => wall.at(a + ((b - a) * i) / steps, o))
  })
}

/** The area of a run between two distances from the pit (to fill with the evenodd rule). */
function area(run: Run, from: number, to: number) {
  return run.closed ? `${path(line(run, to))}Z${path(line(run, from))}Z` : `${path([...line(run, to), ...line(run, from).reverse()])}Z`
}

export function bowl({ pit, tiers }: Stand) {
  const walls = wallsOf(pit)
  const whole = runsOf(walls, { rows: 0, aisle: 0 })[0]
  const random = seeded(4)
  const seats: Seat[] = []
  const bounds = { left: 0, right: 0, top: 0, bottom: 0 }
  /** The points of its outer edge. */
  const edge: Point[] = []

  const drawn = levels(tiers).map((level, i) => {
    const { walkway, first, end } = level
    const runs = runsOf(walls, level)
    const from = i ? first - 3 : first - 4 // the seats' floor starts just before the first row
    const areas = (a: number, b: number, grow = 0) => (grow ? runsOf(walls, level, grow) : runs).map((run) => area(run, a - grow, b + grow)).join("")
    for (const [x, y] of runsOf(walls, level, RIM).flatMap((run) => line(run, end + RIM))) {
      edge.push([x, y])
      bounds.left = Math.min(bounds.left, x)
      bounds.right = Math.max(bounds.right, x)
      bounds.top = Math.min(bounds.top, y)
      bounds.bottom = Math.max(bounds.bottom, y)
    }
    let stairs = ""
    let doors = ""
    for (const run of runs) {
      run.stretches.forEach((stretch, s) => {
        const blocks = blocksOf(stretch, level)
        for (let b = 0; b < blocks.count; b++) {
          const { wall } = stretch
          if (run.closed || s + b > 0) stairs += path([wall.at(blocks.stair(b, from + 1), from + 1), wall.at(blocks.stair(b, end), end)])
          const middle = (o: number) => (blocks.stair(b, o) + blocks.stair(b + 1, o)) / 2
          const door = i > 0 && (level.walk ?? 0) >= 14 && blocks.stair(b + 1, first) - blocks.stair(b, first) > 38
          // Square to the wall: on a straight one, the middle of the block at the first row.
          const doorAt = (o: number) => middle(wall.round ? o : first)
          if (door) doors += path([wall.at(doorAt(first - 9), first - 9), wall.at(doorAt(first + ROW * 1.4), first + ROW * 1.4)])
          sit(level, wall, (o) => blocks.stair(b, o), (o) => blocks.stair(b + 1, o), (o, row) => (door && row < 2 ? doorAt(o) : null))
        }
      })
    }
    return { floor: areas(walkway - 6, end), seats: areas(from, end), ribs: areas(walkway, end, RIM / 2), stairs, doors }
  })

  /** Fills one block. `left`/`right`: its two stairs; `door`: the middle of the door on that row, if any. */
  function sit({ first, rows }: Level, wall: Wall, left: (o: number) => number, right: (o: number) => number, door: (o: number, row: number) => number | null) {
    // A slanted stair takes more of the row.
    const half = (stair: (o: number) => number) => (STAIR / 2) * (wall.round ? 1 : Math.hypot(1, stair(1) - stair(0))) + 0.75
    for (let row = 0; row < rows; row++) {
      const o = first + (row + 0.5) * ROW
      const a = left(o) + half(left) + DOT * 0.45
      const room = right(o) - half(right) - DOT * 0.45 - a
      if (room < -1) continue
      const count = Math.floor(room / SEAT + 0.35) + 1
      for (let i = 0; i < count; i++) {
        const d = count > 1 ? a + (i * room) / (count - 1) : a + room / 2
        const gap = door(o, row)
        if (gap != null && Math.abs(d - gap) < 9) continue
        if (random() < 0.012) continue // an empty seat
        const p = wall.at(d, o)
        const x = p[0] + random() * 1.1 - 0.55
        const y = p[1] + random() * 1.1 - 0.55
        const far = Math.hypot(x, y)
        seats.push({
          x,
          y,
          o,
          r: (DOT / 2) * [0.92, 1, 1.06][Math.floor(random() * 3)],
          person: pick(random()),
          ux: x / far,
          uy: y / far,
          turn: turnAt(x, y),
          luck: random(),
        })
      }
    }
  }

  return { bounds, edge, tiers: drawn, seats, boards: walls.map(boardsOf).join(""), outline: (o: number) => `${path(line(whole, o))}Z` }
}

/** The advertising boards of a wall: dashes that never go over a corner. */
function boardsOf({ at, half }: Wall) {
  const o = WALL / 2
  const count = Math.round((2 * half(o)) / 46)
  const step = (2 * half(o)) / count
  return Array.from({ length: count }, (_, i) => {
    const middle = (i + 0.5) * step - half(o)
    return path([at(middle - 9, o), at(middle, o), at(middle + 9, o)])
  }).join("")
}

/** Cuts a stretch in blocks: `stair(i, o)` is where the i-th stair is, `o` away from the pit. */
function blocksOf({ wall, start, end }: Stretch, { aisle, corner, first, end: last }: Level) {
  const middle = (first + last) / 2
  const wanted = Math.round((end(middle) - start(middle)) / aisle)
  const count = wall.round ? (corner ?? Math.max(2, wanted)) : Math.max(1, wanted)
  const stair = (i: number, o: number) => {
    if (i === 0) return start(o)
    if (i === count) return end(o)
    // Stairs go straight up from the pit: they fan out in a round corner, and stay square to a straight wall.
    const from = wall.round ? o : first
    return start(from) + ((end(from) - start(from)) * i) / count
  }
  return { count, stair }
}

/** Where a point is around the bowl, 0 to 1 clockwise from the right. Flattened, so the wave goes round at an even speed. */
export function turnAt(x: number, y: number) {
  return (Math.atan2(y / 0.78, x) / (2 * Math.PI) + 1) % 1
}

function pick(luck: number) {
  let sum = 0
  return Math.max(0, PEOPLE.findIndex((share) => luck < (sum += share)))
}

/** Small seeded random generator (mulberry32). */
function seeded(seed: number) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}
