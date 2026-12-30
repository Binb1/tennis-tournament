/**
 * A tennis stadium seen from above, as an SVG string. It is drawn straight: turn it with CSS. Flat colours only, and
 * always the same people in the same seats.
 *
 * Lengths are in stadium units: the court is 620 long, a row of seats is 8.8 deep. The pit is the floor inside the
 * stands. A place in the stands is a wall of the pit, `d` along it (0 in its middle) and `o` outwards from it.
 */

/** `day`: a few people. `full`: the crowd is in. `out`: lights down. */
export type Crowd = "day" | "full" | "out"

/** From the court up: rows, width of a block of seats, and the sides that have it (none: all around). */
type Tier = [rows: number, aisle: number, sides?: string]

type Look = {
  court: string
  /** Around the lines. Default: the court, a little darker. */
  floor?: string
  wall?: string
  /** Half its length and half its width. */
  pit: [number, number]
  corner: number
  /** Straight walls in each corner. None: a round corner. */
  facets?: number
  tiers: Tier[]
  roof?: "ring" | "sides"
  /** Two more colours in the crowd. */
  shirts?: [string, string]
}

type Point = [number, number]
type Wall = { side: string; bend?: boolean; at: (d: number, o: number) => Point; half: (o: number) => number }

const CREAM = "#fbf6ea"
const CLAY = "#c4552d"
const GRASS = "#4b8a3a"
const GREEN_WALL = "#1d5140"

/** The Grand Slams and the Masters 1000, by theme (lib/theme.ts). */
const KNOWN: Record<string, Look> = {
  // A cut square, one single steep tier.
  rome: { court: CLAY, wall: "#245645", pit: [337, 160], corner: 44, facets: 1, tiers: [[9, 86]], shirts: ["#3f6b55", "#e0b09a"] },
  // Round corners, two even tiers, a roof on each long side.
  clay: { court: CLAY, wall: GREEN_WALL, pit: [335, 160], corner: 58, tiers: [[4, 92], [5, 92]], roof: "sides", shirts: ["#3d6b58", "#e9a58a"] },
  // Twelve sides under a roof that goes all around, purple walls.
  wimbledon: { court: GRASS, wall: "#54397f", pit: [345, 160], corner: 98, facets: 2, tiers: [[3, 70], [6, 84]], roof: "ring", shirts: ["#7d62a8", "#b8a2d8"] },
  // A big octagon, three tiers, green around the court.
  usopen: { court: "#3a68ad", wall: "#35593a", floor: "#4f7d47", pit: [343, 162], corner: 84, facets: 1, tiers: [[3, 70], [3, 84], [4, 100]], shirts: ["#6f9a6c", "#9fbbd8"] },
  // An oval under a roof that goes all around.
  ao: { court: "#2c86c9", wall: "#1f6a5c", pit: [404, 162], corner: 162, tiers: [[4, 76], [4, 100]], roof: "ring", shirts: ["#4f9180", "#8dc0ea"] },
  // An octagon, violet around the court.
  indianwells: { court: "#4673bd", wall: "#2a6a50", floor: "#63509f", pit: [343, 166], corner: 92, facets: 1, tiers: [[3, 52], [5, 88]], shirts: ["#7d6bb8", "#a9c0e8"] },
  // A square bowl, a roof on each long side.
  miami: { court: "#3f7cc0", wall: "#1b5f66", floor: "#23707a", pit: [337, 162], corner: 8, tiers: [[2, 76], [3, 92], [3, 92]], roof: "sides", shirts: ["#4f9aa0", "#9cc0e6"] },
  // Square and open to the sea: one tier less on one side.
  montecarlo: { court: CLAY, wall: "#224671", pit: [335, 160], corner: 0, facets: 0, tiers: [[3, 80], [3, 80], [3, 92, "ltr"]], shirts: ["#4a6d97", "#e9a58a"] },
  // A square box, many narrow blocks, a roof that goes all around, wine red walls.
  madrid: { court: CLAY, wall: "#7c2c50", pit: [337, 162], corner: 0, facets: 0, tiers: [[4, 62], [4, 62]], roof: "ring", shirts: ["#94506d", "#e9a58a"] },
  // A deep, almost round bowl.
  canada: { court: "#3f6fba", wall: "#a02a3c", floor: "#2b4c86", pit: [358, 170], corner: 120, facets: 3, tiers: [[5, 74], [3, 120]], shirts: ["#c25563", "#a9c0e8"] },
  // Two tiers, and a third one on the long sides only.
  cincinnati: { court: "#3b6db3", wall: "#2f6a3f", floor: "#3f7a49", pit: [337, 162], corner: 50, tiers: [[3, 70], [5, 80]], roof: "sides", shirts: ["#5e9a68", "#a9c0e8"] },
  // Very round, three thin tiers, a wide roof.
  shanghai: { court: "#7d5cc6", wall: "#2f6c57", floor: "#573c97", pit: [366, 162], corner: 112, tiers: [[3, 64], [2, 78], [4, 92]], roof: "ring", shirts: ["#4d8571", "#b9a6e6"] },
  // In a dark hall, open at one end.
  paris: { court: "#4a68a6", wall: "#3b4f80", floor: "#28324d", pit: [345, 160], corner: 90, tiers: [[3, 84], [5, 84]], shirts: ["#6b7ea8", "#b5bccb"] },
}

const PITS: Pick<Look, "pit" | "corner" | "facets">[] = [
  { pit: [335, 160], corner: 0, facets: 0 },
  { pit: [337, 162], corner: 60, facets: 1 },
  { pit: [335, 160], corner: 40 },
  { pit: [345, 160], corner: 98, facets: 2 },
  { pit: [350, 162], corner: 120 },
]
const ROOFS: Look["roof"][] = [undefined, "ring", undefined, "sides"]

/** The others are smaller and follow a rule: the same tournament always gets the same stadium. */
function other(id: string, court: string): Look {
  let luck = 7
  for (const letter of id) luck = (luck * 31 + letter.charCodeAt(0)) % 99991
  const pit = PITS[luck % PITS.length]
  return { court, ...pit, tiers: luck % 3 ? [[4, 76]] : [[2, 70], [3, 88]], roof: ROOFS[(luck >> 3) % ROOFS.length] }
}

/** `width`: in px. Lines and seats are drawn for that size, so give the size it is shown at. `court`: for those we do not know. */
export function arena(id: string, { state = "day", width = 320, court = "#4c7f86" }: { state?: Crowd; width?: number; court?: string } = {}) {
  const look = KNOWN[id] ?? other(id, court)
  const [LONG, WIDE] = look.pit
  const small = width < 180 // fewer and bigger people, or they turn into noise
  const ROW = 8.8, SEAT = small ? 13.6 : 7.4, DOT = small ? 11 : 6.3, STAIR = 7, RIM = 15, WALL = 9, HEIGHT = 17
  const REACH = 216 // half the length of a side roof

  /* ---------- colours ---------- */

  const rgb = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16))
  const hex = (channels: number[]) => "#" + channels.map((c) => Math.round(c).toString(16).padStart(2, "0")).join("")
  const mix = (a: string, b: string, share: number) => hex(rgb(a).map((c, i) => c + (rgb(b)[i] - c) * share))
  /** Lights down: a third of the colour goes, then a good part of the light. */
  const dim = (color: string) => {
    const [r, g, b] = rgb(color), grey = 0.3 * r + 0.59 * g + 0.11 * b
    return mix(mix(color, hex([grey, grey, grey]), 0.36), "#14131c", 0.42)
  }
  const paint = state === "out" ? dim : (color: string) => color
  const NIGHT = "#0c0a14"
  const dark = (share: number) => mix(look.court, NIGHT, share)
  // With the lights down, the concrete does not shine.
  const light = (share: number) => mix(look.court, CREAM, state === "out" ? share * 0.6 : share)

  /* ---------- the walls of the pit ---------- */

  const { corner, facets } = look
  const round = facets === undefined
  const turn = round ? 0 : Math.PI / 2 / ((facets ?? 0) + 1)
  const k = Math.tan(turn / 2)
  const flat = (side: string, x: number, y: number, angle: number, half: number): Wall => {
    const nx = Math.cos(angle), ny = Math.sin(angle)
    return { side, at: (d, o) => [x + nx * o - ny * d, y + ny * o + nx * d], half: (o) => half + k * o }
  }
  const walls = ["t", "r", "b", "l"].flatMap((side, i) => {
    const facing = ((i - 1) * Math.PI) / 2
    const nx = Math.round(Math.cos(facing)), ny = Math.round(Math.sin(facing))
    const cx = (nx - ny) * (LONG - corner), cy = (ny + nx) * (WIDE - corner)
    const ring: Wall[] = [flat(side, nx * LONG, ny * WIDE, facing, (nx ? WIDE : LONG) - corner + corner * k)]
    if (round) {
      const middle = facing + Math.PI / 4
      ring.push({
        side: side + "corner",
        bend: true,
        at: (d, o) => [cx + (corner + o) * Math.cos(middle + d / (corner + o)), cy + (corner + o) * Math.sin(middle + d / (corner + o))],
        half: (o) => ((corner + o) * Math.PI) / 4,
      })
    } else {
      for (let f = 1; f <= (facets ?? 0); f++) {
        const angle = facing + f * turn
        ring.push(flat(side + "corner", cx + corner * Math.cos(angle), cy + corner * Math.sin(angle), angle, corner * k))
      }
    }
    return ring
  })

  /* ---------- paths ---------- */

  const n = (value: number) => String(Math.round(value * 10) / 10)
  const point = ([x, y]: Point) => `${n(x)} ${n(y)}`
  /** Along a wall, from `a` to `b`, `o` away from the pit. */
  const along = (wall: Wall, a: number, b: number, o: number) => {
    const r = n(corner + o)
    return wall.bend ? `A${r} ${r} 0 0 ${b > a ? 1 : 0} ${point(wall.at(b, o))}` : `L${point(wall.at(b, o))}`
  }
  const piece = (wall: Wall, a: number, b: number, o: number) => `M${point(wall.at(a, o))}${along(wall, a, b, o)}`
  /** Once around the pit. */
  const outline = (o: number): string => `M${point(walls[0].at(-walls[0].half(o), o))}${walls.map((w) => along(w, -w.half(o), w.half(o), o)).join("")}Z`
  const ringOf = (from: number, to: number) => outline(to) + outline(from)

  const draw = (d: string, fill: string, more = "") => (d ? `<path d="${d}" fill="${paint(fill)}"${more}/>` : "")
  const line = (d: string, color: string, size: number, more = "") => (d ? `<path d="${d}" fill="none" stroke="${paint(color)}" stroke-width="${n(size)}"${more}/>` : "")

  /* ---------- the stands ---------- */

  let from = WALL + 3
  const tiers = look.tiers.map(([rows, aisle, sides], i) => {
    const walk = i ? (look.tiers.length > 2 ? 10 : 15) : 0
    const tier = { rows, aisle, sides, walk, start: from, first: from + walk, end: from + walk + rows * ROW + 3 }
    from = tier.end
    return tier
  })
  /** The end of the stands on one side. */
  const endOf = (side: string) => Math.max(...tiers.map((tier) => (!tier.sides || tier.sides.includes(side) ? tier.end : 0)))
  /** The area of a tier between two distances. A tier with a side missing stops square, at the end of the pit. */
  const area = (tier: { sides?: string }, a: number, b: number) => {
    if (!tier.sides) return ringOf(a, b)
    const x = (o: number) => LONG + o, y = (o: number) => -WIDE - o, foot = WIDE
    return `M${point([-x(b), foot])}V${n(y(b))}H${n(x(b))}V${n(foot)}H${n(x(a))}V${n(y(a))}H${n(-x(a))}V${n(foot)}Z`
  }

  let seed = 7
  for (const letter of id) seed = (seed * 31 + letter.charCodeAt(0)) | 0
  const random = () => {
    seed = (seed + 0x6d2b79f5) | 0
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }

  // The crowd: everybody in one colour first, then some of them again in another one.
  const [shirt, shirt2] = [look.shirts?.[0] || dark(0.3), look.shirts?.[1] || light(0.35)]
  const everybody = light(0.42)
  const people: [string, number][] = state === "full"
    ? [[light(0.68), 0.24], [light(0.2), 0.17], [dark(0.4), 0.12], [shirt, 0.06], [shirt2, 0.07]]
    : state === "day" ? [[light(0.72), 0.035], [light(0.4), 0.03]] : []
  const dots = people.map(() => "")
  const parts = tiers.map((tier) => {
    let seats = "", stairs = "", doors = ""
    for (const wall of walls) {
      if (tier.sides && !tier.sides.includes(wall.side)) continue
      const { first, end, rows, aisle } = tier
      const stops = tier.sides && wall.side !== "t"
      // On the open side, the stands stop at the end of the pit.
      const a = (o: number) => (stops && wall.side !== "r" ? -WIDE : -wall.half(o))
      const b = (o: number) => (stops && wall.side !== "l" ? WIDE : wall.half(o))
      const middle = (first + end) / 2
      const blocks = Math.max(wall.bend ? 2 : 1, Math.round((b(middle) - a(middle)) / aisle))
      const stair = (i: number, o: number) => {
        if (i === 0) return a(o)
        if (i === blocks) return b(o)
        const at = wall.bend ? o : first // they fan out in a round corner, and stay square to a straight wall
        return a(at) + ((b(at) - a(at)) * i) / blocks
      }
      for (let i = 0; i < blocks; i++) {
        const none = i === 0 && tier.sides && wall.side === "l"
        if (!none) stairs += `M${point(wall.at(stair(i, first - 2), first - 2))}L${point(wall.at(stair(i, end), end))}`
        const wide = stair(i + 1, first) - stair(i, first)
        const door = tier.walk > 14 && wide > 40
        const doorAt = (o: number) => { const at = wall.bend ? o : first; return (stair(i, at) + stair(i + 1, at)) / 2 }
        if (door) doors += `M${point(wall.at(doorAt(first - 8), first - 8))}L${point(wall.at(doorAt(first + 12), first + 12))}`
        const lines = small ? Math.max(1, Math.round(rows / 2)) : rows
        for (let row = 0; row < lines; row++) {
          const o = first + ((row + 0.5) * ROW * rows) / lines
          const left = stair(i, o) + STAIR * 0.95, right = stair(i + 1, o) - STAIR * 0.95
          const count = Math.floor((right - left) / SEAT)
          if (count < 1) continue
          const start = (left + right - count * SEAT) / 2
          seats += piece(wall, start, start + count * SEAT + 0.2, o)
          for (let s = 0; s <= count && people.length; s++) {
            const d = start + s * SEAT, place = wall.at(d, o), luck = random()
            if (covered(place, o) || (door && o < first + 2 * ROW && Math.abs(d - doorAt(o)) < 10)) continue
            let sum = 0
            const kind = people.findIndex(([, share]) => luck < (sum += share))
            if (kind >= 0) dots[kind] += `M${point(place)}h0`
          }
        }
      }
    }
    return { ...tier, seats, stairs, doors }
  })

  /* ---------- the roof ---------- */

  function roofEdges() {
    const top = tiers[tiers.length - 1]
    return [top.end - 3 - (top.rows > 4 ? 3 : 2) * ROW, top.end + RIM * 0.62]
  }
  /** Under the roof, nobody shows. */
  function covered([x, y]: Point, o: number) {
    if (!look.roof || o < roofEdges()[0]) return false
    return look.roof === "ring" || (Math.abs(x) < REACH && Math.abs(y) > WIDE)
  }
  function roof() {
    if (!look.roof) return ""
    const [a, b] = roofEdges(), fall = 9
    const top = light(0.68), rib = light(0.46), edge = light(0.86)
    if (look.roof === "ring") {
      let ribs = ""
      for (const wall of walls) {
        const count = Math.max(1, Math.round((2 * wall.half(a)) / 34))
        for (let i = 0; i < count; i++) {
          const d = (o: number) => { const at = wall.bend || i === 0 ? o : a; return wall.half(at) * ((2 * i) / count - 1) }
          ribs += `M${point(wall.at(d(a), a))}L${point(wall.at(d(b), b))}`
        }
      }
      return draw(outline(b) + shift(outline(a), fall), dark(0.72), ' fill-rule="evenodd"')
        + draw(ringOf(a, b), top, ' fill-rule="evenodd"') + line(ribs, rib, thin) + line(outline(a), edge, thin * 1.4)
    }
    // Two flat roofs, on the long sides. The shade of the lower one falls outside.
    return [-1, 1].map((s) => {
      const y = s < 0 ? -WIDE - b : WIDE + a, box = (y: number) => `M${-REACH} ${n(y)}h${2 * REACH}v${n(b - a)}h${-2 * REACH}z`
      let ribs = ""
      for (let x = -REACH + 36; x < REACH; x += 36) ribs += `M${x} ${n(y)}v${n(b - a)}`
      return (s < 0 ? draw(box(y + fall), dark(0.72)) : "") + draw(box(y), top) + line(ribs, rib, thin)
    }).join("")
  }

  /** The same path, lower. Works on our own paths only: every point is absolute. */
  function shift(d: string, by: number) {
    return d.replace(/([ML]|A\S+ \S+ 0 0 \d )(\S+?) (-?[\d.]+)/g, (_, start: string, x: string, y: string) => `${start}${x} ${n(Number(y) + by)}`)
  }

  /* ---------- the size of the drawing ---------- */

  const top = WIDE + endOf("t") + RIM, bottom = WIDE + endOf("b") + RIM, side = LONG + endOf("l") + RIM
  const w = 2 * side + 2, h = top + bottom + HEIGHT + 2
  /** One pixel, in units. */
  const px = w / width
  const thin = Math.max(2, 0.7 * px)

  /* ---------- the court: 23.77 x 10.97 m ---------- */

  function floor() {
    const M = 620 / 23.77
    const X = 310, Y = 5.485 * M, single = 4.115 * M, box = 6.4 * M
    const size = Math.max(3.4, (0.85 + width / 520) * px)
    const lines = `M${-X} ${n(-Y)}H${X}V${n(Y)}H${-X}ZM${-X} ${n(-single)}H${X}M${-X} ${n(single)}H${X}M${n(-box)} ${n(-single)}V${n(single)}M${n(box)} ${n(-single)}V${n(single)}M${n(-box)} 0H${n(box)}`
      + (small ? "" : `M${-X} 0h9M${X} 0h-9`)
    const post = Y + 9, net = `M0 ${n(-post)}V${n(post)}`
    const ground = look.floor || dark(0.13)
    // The shade of the stands, the floor in the sun, then the wall, which hides where that one goes too low.
    return draw(outline(0), mix(ground, NIGHT, 0.36)) + draw(shift(outline(0), 8), ground)
      + draw(ringOf(0, WALL), look.wall || dark(0.55), ' fill-rule="evenodd"') + line(outline(WALL + 1), light(0.8), 2.5)
      + draw(`M${-X} ${n(-Y)}H${X}V${n(Y)}H${-X}Z`, light(0.07))
      + line(lines, CREAM, size)
      + line(`M${n(size * 1.5)} ${n(-post + 4)}V${n(post + 4)}`, dark(0.42), size * 1.7)
      + line(net, CREAM, size * 1.6)
  }

  /* ---------- everything, from the ground up ---------- */

  const join = ` stroke-linejoin="${round ? "round" : "miter"}"`
  const solid = tiers.map((tier) => (tier.sides ? area(tier, tier.start - 6, tier.end) : outline(tier.end))).join("")
  const building = (color: string, grow: number, more = "") => `<path d="${solid}" fill="${paint(color)}" stroke="${paint(color)}" stroke-width="${n(2 * grow)}"${join}${more}/>`

  const stands = parts.map((tier, i) => {
    const up = 0.07 * i
    const seats = dark(0.5 - up)
    return draw(area(tier, tier.start - 6, tier.end), light(0.12), ' fill-rule="evenodd"')
      + draw(area(tier, tier.first - 2, tier.end), seats, ' fill-rule="evenodd"')
      + (state === "full"
        ? line(tier.seats, everybody, DOT, ` stroke-linecap="round" stroke-dasharray=".1 ${n(SEAT - 0.1)}"`)
        : line(tier.seats, dark(0.34 - up), small ? 7 : 5.4, small ? "" : ' stroke-dasharray="5.9 1.5"'))
      + line(tier.stairs, light(0.12), STAIR)
      + (small ? "" : line(tier.doors, dark(0.74), 11))
  }).reverse().join("") // each tier hides the edge of the one above it
  const crowd = people.map(([color], i) => line(dots[i], color, DOT + 0.2, ' stroke-linecap="round"')).join("")

  return `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${Math.round((width * h) / w)}" viewBox="${n(-w / 2)} ${n(-top - 1)} ${n(w)} ${n(h)}" aria-hidden="true">`
    + building(dark(0.62), RIM, ` transform="translate(0 ${HEIGHT})"`)
    + building(light(0.8), RIM) + building(light(0.52), RIM - thin * 1.3)
    + stands + crowd + floor() + roof()
    + "</svg>"
}
