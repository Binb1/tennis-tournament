import { bowl, DOT, levels, RIM, ROW, STAIR, WALL } from "@/components/court/bowl"
import { GROUNDS, lookOf, shirtsOf, type Look, type Place } from "@/components/season/arenas"

/**
 * A stadium seen from above, as an SVG: the drawing of the iPhone app (ArenaPicture.swift), on the site's own bowl. Flat
 * colours, the sun at the top left, and always the same people in the same seats.
 *
 * It is upright in its own units (see bowl.ts), then turned: the shadows fall straight down the screen all the same.
 */

/** `day`: a quiet crowd. `full`: it is being played, everyone is in the light. `out`: lights down. */
export type Crowd = "day" | "full" | "out"

/** Pixels of a drawing at full size for one unit. The same for every stadium: with more rows, it is a bigger one. */
const SCALE = 0.86
/** The court at full size, and its size in its bowl: there is real ground around it. */
const COURT = { w: 212, h: 459.4, share: 0.7 }
/** Between the court and the wall, at full size. */
const GAP = 11
/** How far a side roof goes from the net, in heights of the pit. */
const SIDE_ROOF = 0.36

/** The shape for the bowl: the court keeps its size, its corners are as round as on the wide stadium of the site. */
export function standOf({ pit, tiers }: Look) {
  const w = COURT.w + 2 * GAP
  const corner = Math.min(80, (0.73 * pit.corner * w) / pit.height)
  // Enough room at both ends for the corners of the court.
  const end = Math.max(14, 3 + corner - Math.sqrt(Math.max(0, corner ** 2 - (corner - GAP) ** 2)))
  return {
    pit: { w: w / SCALE, h: (COURT.h + 2 * end) / SCALE, corner: corner / SCALE, facets: pit.facets },
    tiers: tiers.map((tier, i) => ({ ...tier, walk: i ? (tiers.length > 2 ? 9 : 14) : 0 })),
  }
}

/* ---------- colours ---------- */

const channels = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16))
const mix = (a: string, b: string, share: number) => "#" + channels(a).map((c, i) => Math.round(c + (channels(b)[i] - c) * share).toString(16).padStart(2, "0")).join("")

/** Always the same text for the same number, as short as it can be. */
const n = (value: number) => String(Math.round(value * 100) / 100)

export type Size = number | { w: number; h: number }
/** Every small stadium is as large as this box lets it be. */
export const SMALL = { w: 104, h: 80 }

/**
 * `size`: in px, from one end of the stadium to the other; or the box it fits in once turned, as wide or as high as it can be.
 * Lines and people are drawn for that size. `turn`: in degrees from upright. What the eye sees of the stadium is in the middle
 * of the picture (stands that are open on one side are not round their court); `pad` is the room around it, for its shadow.
 */
export function arena(place: Place, { crowd = "day", size, turn }: { crowd?: Crowd; size: Size; turn: number }) {
  const look = lookOf(place)
  const stand = standOf(look)
  const { edge, tiers, seats, outline } = bowl(stand)
  const heights = levels(stand.tiers)
  const [cos, sin] = [Math.cos((turn * Math.PI) / 180), Math.sin((turn * Math.PI) / 180)]
  // Its edge once turned, at full size.
  const across = edge.map(([x, y]) => (cos * x - sin * y) * SCALE)
  const down = edge.map(([x, y]) => (sin * x + cos * y) * SCALE)
  const seen = { left: Math.min(...across), right: Math.max(...across), top: Math.min(...down), bottom: Math.max(...down) }
  // 1 at full size. For a length, the last tier counts, even when it is only on some sides.
  const points = typeof size === "number"
    ? size / 2 / (248 + (heights.at(-1)!.end + RIM) * SCALE)
    : Math.min(size.w / (seen.right - seen.left), size.h / (seen.bottom - seen.top))
  const unit = SCALE * points // px in one unit
  const small = points < 0.2

  // With the lights down, everything loses its light.
  const lit = (hex: string) => (crowd === "out" ? mix(hex, "#000000", 0.44) : hex)
  const { court, surround, wall } = GROUNDS[look.court]
  const stands = look.court === "usopen" ? court : surround
  /** The stands, lighter or darker. */
  const tone = (by: number) => lit(mix(stands, by < 0 ? "#000000" : "#ffffff", Math.abs(by)))

  /** Moves by some px of the screen, whatever the turn. */
  const moved = (dx: number, dy: number) => ` transform="translate(${n((cos * dx + sin * dy) / unit)} ${n((cos * dy - sin * dx) / unit)})"`

  const even = ' fill-rule="evenodd"'
  const fill = (d: string, color: string, more = "") => `<path d="${d}" fill="${color}"${more}/>`
  const line = (d: string, color: string, width: number, more = "") => (d ? `<path d="${d}" fill="none" stroke="${color}" stroke-width="${n(width)}"${more}/>` : "")
  const dash = (...lengths: number[]) => ` stroke-dasharray="${lengths.join(" ")}"`
  const shape = (id: string, d: string) => `<clipPath id="${id}"><path id="${id}p" d="${d}" clip-rule="evenodd"/></clipPath>`
  const within = (id: string, inside: string) => `<g clip-path="url(#${id})">${inside}</g>`

  /* ---------- the building: its shadow, its outer wall, its rim ---------- */

  const building = (color: string, rim: number, more = "") => `<use href="#b" fill="${color}" stroke="${color}" stroke-width="${n(2 * rim)}"${more}/>`
  const tall = Math.max(2, 13 * points)
  let ground = building("#000", RIM, `${moved(tall * 0.35 + 5 * points + 1, tall + 16 * points + 1.5)} opacity=".5" filter="url(#s)"`)
  for (let step = tall; step > 0; step -= 1) ground += building(tone(-0.6), RIM, moved(step * 0.35, step))
  ground += small ? building(tone(0.42), RIM) : building(tone(0.62), RIM) + building(tone(0.42), RIM - 1.2 / points)

  /* ---------- the stands, from the top down ---------- */

  const rows = tiers
    .map((tier, i) => {
      const { first, rows, sides, apart } = heights[i]
      const up = 0.09 * i
      const lines = Array.from({ length: rows }, (_, row) => line(outline(first + (row + 0.5) * ROW), tone(-0.22 + up), 5.6, small ? "" : dash(6, 1.6))).join("")
      const whole = !sides && !apart
      return `<use href="#f${i}p" fill="${tone(0.32)}"${even}/>`
        + within(`f${i}`, `<use href="#s${i}p"${moved(4 * points, 9 * points)} opacity=".34"${even}/>`)
        + `<use href="#s${i}p" fill="${tone(-0.46 + up)}"${even}/>`
        + (whole ? lines : within(`s${i}`, lines))
        + line(tier.stairs, tone(0.3), STAIR)
        + (small ? "" : line(tier.stairs, tone(-0.12), STAIR, dash(1.4, 3) + ' stroke-dashoffset="-3"'))
    })
    .reverse()
    .join("") + (small ? "" : tiers.map((tier) => line(tier.doors, tone(-0.68), 11)).join(""))

  /* ---------- the roof: a light canopy over the last rows ---------- */

  const count = heights.reduce((sum, tier) => sum + tier.rows, 0)
  const last = heights.at(-1)!.first + (heights.at(-1)!.rows - 0.5) * ROW
  const [inner, outer] = [last - (count > 6 ? 2.4 : 0.7) * ROW, last + ROW + RIM * 0.7]
  const reach = stand.pit.h * SIDE_ROOF
  /** Its area, a little smaller by `less`; and the line in its middle. */
  const canopy = (less = 0) => {
    if (look.roof === "ring") return outline(outer - less) + outline(inner + less)
    const [x, w, h] = [stand.pit.w / 2 + inner + less, outer - inner - 2 * less, reach - less]
    return [x, -x - w].map((left) => `M${n(left)} ${n(-h)}h${n(w)}v${n(2 * h)}h${n(-w)}z`).join("")
  }
  const middle = (inner + outer) / 2
  const spine = look.roof === "ring" ? outline(middle) : [-1, 1].map((s) => `M${n(s * (stand.pit.w / 2 + middle))} ${n(-reach)}v${n(2 * reach)}`).join("")
  const shade = look.roof ? within("o", fill(canopy(), "#000", `${moved(3 * points, 9 * points)} opacity=".38"${even}`)) : ""
  const roof = look.roof
    ? fill(canopy(), tone(0.7), even) + line(spine, tone(0.46), outer - inner, dash(2.2, small ? 60 : 30)) + line(canopy(0.4 / points), tone(0.88), 0.8 / points)
    : ""

  /* ---------- the crowd: in a small picture fewer people, as large as they must be to be seen as people ---------- */

  const least = 0.55 / unit
  const apart = 1.5 / unit
  const near = new Map<string, [number, number][]>()
  /** Whether nobody is near. */
  function free(x: number, y: number) {
    if (apart <= 7) return true
    const [cx, cy] = [Math.floor(x / apart), Math.floor(y / apart)]
    for (let i = cx - 1; i <= cx + 1; i++) for (let j = cy - 1; j <= cy + 1; j++) if (near.get(`${i} ${j}`)?.some((p) => Math.hypot(p[0] - x, p[1] - y) < apart)) return false
    near.set(`${cx} ${cy}`, [...(near.get(`${cx} ${cy}`) ?? []), [x, y]])
    return true
  }
  const wear = ["#fbf6ea", "#1d1a2b", ...shirtsOf(look.court), "#dfe3ea", "#fbf6ea"]
  const people = wear.map(() => "")
  for (const { x, y, o, person } of seats) {
    // Under the roof, nobody shows.
    if (look.roof && o > inner && (look.roof === "ring" || Math.abs(y) < reach)) continue
    if (free(x, y)) people[person] += `M${small ? `${Math.round(x)} ${Math.round(y)}` : `${n(x)} ${n(y)}`}h0`
  }
  const [calm, large] = crowd === "full" ? [0.26, 1.12] : [0.42, 1]
  const everyone = people.map((d, i) => line(d, lit(mix(wear[i], stands, calm)), 2 * large * Math.max(DOT / 2, least), ' stroke-linecap="round"')).join("")

  /* ---------- the floor and the court ---------- */

  const [w, h] = [((COURT.w / 2) * COURT.share) / SCALE, ((COURT.h / 2) * COURT.share) / SCALE]
  const [side, service, post] = [0.75 * w, 0.539 * h, w + 9 / SCALE]
  const thin = (small ? 0.7 : points < 0.4 ? 1 : 1.9 * Math.max(1, points / 0.7)) / unit
  const box = `M${n(-w)} ${n(-h)}H${n(w)}V${n(h)}H${n(-w)}Z`
  const lines = `${box}M${n(-side)} ${n(-h)}V${n(h)}M${n(side)} ${n(-h)}V${n(h)}M${n(-side)} ${n(-service)}H${n(side)}M${n(-side)} ${n(service)}H${n(side)}M0 ${n(-service)}V${n(service)}`
  const net = `M${n(-post)} 0H${n(post)}`
  const floor = fill(outline(WALL + 2), lit("#ffffff"), ' opacity=".88"')
    + fill(outline(WALL), lit(wall))
    + `<use href="#pp" fill="${lit(mix(surround, "#000000", 0.12))}"/>`
    + fill(box, lit(mix(court, "#ffffff", 0.06)))
    // Everywhere but where the sun comes in.
    + within("p", fill(`M-999-999H999V999H-999Z${outline(0)}`, "#000", `${moved(9 * points, 17 * points)} opacity=".26"${even}`))
    + line(lines, lit("#fafafa"), thin)
    + line(net, "#000", 1.6 * thin, `${moved(2.5 * points, 7 * points)} opacity=".3"`)
    + line(net, lit("#ffffff"), 1.35 * thin)

  /* ---------- the picture ---------- */

  const pad = Math.ceil(12 + 40 * points)
  const [width, height] = [seen.right - seen.left, seen.bottom - seen.top].map((side) => side * points)
  const [W, H] = [width + 2 * pad, height + 2 * pad]
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${n(W)}" height="${n(H)}" viewBox="${n(seen.left * points - pad)} ${n(seen.top * points - pad)} ${n(W)} ${n(H)}"><defs>`
    + `<filter id="s" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="${n((10 * points + 1) / unit)}"/></filter>`
    + `<path id="b" d="${tiers.map((tier) => tier.floor).join("")}${outline(WALL + 2)}" stroke-linejoin="${look.pit.facets === "round" ? "round" : "miter"}"/>`
    + tiers.map((tier, i) => shape(`f${i}`, tier.floor) + shape(`s${i}`, tier.seats)).join("")
    + shape("p", outline(0)) + shape("o", outline(heights.at(-1)!.end + RIM))
    + `</defs><g transform="rotate(${turn}) scale(${unit.toFixed(4)})">${ground}${rows}${everyone}${shade}${floor}${roof}</g></svg>`
  return { svg, width, height, pad }
}
