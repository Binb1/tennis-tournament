/**
 * What a court is made of, seen from above, as in the iPhone app (CourtSurface.swift): plain acrylic, powdery clay just swept,
 * or mown and worn grass. Pieces of SVG in metres from the centre of the court, out to the wall. Always the same.
 */

export type Surface = "hard" | "clay" | "grass"

/** `share` (0 to 1) of the way from one #rrggbb colour to another. */
export function mix(a: string, b: string, share: number) {
  const channels = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16))
  return "#" + channels(a).map((c, i) => Math.round(c + (channels(b)[i] - c) * share).toString(16).padStart(2, "0")).join("")
}

/** From the centre of the court to its lines. */
const HALF = { w: 5.485, h: 11.885 }

const n = (value: number) => String(Math.round(value * 100) / 100)

/** `metre`: its size in px. `lit`: a colour in the light of the moment. */
export function surfaceOf(kind: Surface, { court, surround }: { court: string; surround: string }, metre: number, lit: (color: string) => string) {
  const small = metre < 3
  let seed = 7
  const luck = (from = 0, to = 1) => from + (to - from) * ((seed = (seed * 16807) % 2147483647) / 2147483647)
  /** Around a middle, seldom far from it. */
  const bell = (middle: number, spread: number) => middle + (luck() + luck() + luck() + luck() - 2) * 1.73 * spread
  const both = <T>(draw: (end: 1 | -1) => T) => [draw(-1), draw(1)]
  const inside = `M${-HALF.w} ${-HALF.h}h${2 * HALF.w}v${2 * HALF.h}h${-2 * HALF.w}z`
  const all = "M-10-21h20v42h-20z"
  const fill = (d: string, color: string, opacity = 1) => `<path d="${d}" fill="${lit(color)}"${opacity < 1 ? ` opacity="${opacity}"` : ""}/>`
  /** A soft patch of an ink. */
  const soft = (id: string, color: string) =>
    `<radialGradient id="${id}"><stop stop-color="${lit(color)}"/><stop offset=".35" stop-color="${lit(color)}" stop-opacity=".75"/><stop offset=".7" stop-color="${lit(color)}" stop-opacity=".3"/><stop offset="1" stop-color="${lit(color)}" stop-opacity="0"/></radialGradient>`
  const blob = (x: number, y: number, w: number, h: number, id: string, opacity: number) =>
    `<ellipse cx="${n(x)}" cy="${n(y)}" rx="${n(w)}" ry="${n(h)}" fill="url(#${id})" opacity="${n(opacity)}"/>`

  if (kind === "hard") return fill(all, surround) + fill(inside, court)

  if (kind === "clay") {
    // One matter up to the wall, brick dust; the court is only a little drier.
    const ground = mix(court, "#c78052", 0.28)
    const [dry, damp] = [mix(ground, "#f2c48c", 0.62), mix(ground, "#6b240d", 0.55)]
    const patches = Array.from({ length: 14 }, (_, i) => blob(luck(-9, 9), luck(-18, 18), luck(3, 6), luck(5, 9), i % 2 ? "dry" : "damp", 0.1))
    // The passes of the net, side by side: broad, and only just seen.
    const passes = small ? [] : Array.from({ length: 13 }, (_, i) => `<path d="M${n(-8.1 + 1.35 * i + bell(0, 0.1))}-17v34" stroke="${lit(i % 2 ? damp : dry)}" stroke-width="1.1" opacity="${n(luck(0.08, 0.17))}"/>`)
    const ends = both((end) => {
      // Where they have run, the dust is a little drier.
      const dust = Array.from({ length: 5 }, () => blob(bell(0, 2.4), end * (HALF.h + bell(1.2, 0.5)), luck(2.6, 4.2), luck(1.2, 1.9), "dry", 0.1)).join("")
      if (small) return dust
      // A few short slides behind the baseline.
      const slides = Array.from({ length: 16 }, (_, i) => `M${n((i / 2 - 4) * 1.15 + bell(0, 0.3))} ${n(end * (HALF.h + luck(0.5, 1.9)))}q${n(luck(0.2, 0.5))} ${n(bell(0, 0.08))} ${n(luck(0.5, 1.2))} ${n(bell(0, 0.08))}`).join("")
      return dust + `<path d="${slides}" fill="none" stroke="${lit(dry)}" stroke-width="${n(Math.max(0.06, 0.4 / metre))}" stroke-linecap="round" opacity=".3"/>`
    })
    return `<defs>${soft("dry", dry)}${soft("damp", damp)}<filter id="sweep" x="-10%" width="120%"><feGaussianBlur stdDeviation=".3 0"/></filter></defs>`
      + fill(all, mix(ground, damp, 0.2)) + fill(inside, ground) + patches.join("") + `<g filter="url(#sweep)">${passes.join("")}</g>` + ends.join("")
  }

  // Mown in stripes, one in each alley and six between them; worn to dry earth along the baselines.
  const wide = (2 * HALF.w) / 8
  const stripes = (first: number) => Array.from({ length: 7 }, (_, i) => `M${n((2 * i + first) * wide)}-21h${n(wide)}v42h${n(-wide)}z`).join("")
  const [straw, earth] = ["#a89e66", "#998559"]
  const worn = both((end) => {
    const clumps = Array.from({ length: small ? 26 : 60 }, () => blob(bell(0, 2), end * (HALF.h + bell(0.3, 0.5)), 0.75, 0.5, luck() < 0.4 ? "straw" : "earth", 0.42)).join("")
    if (small) return clumps
    const tufts = Array.from({ length: 260 }, (_, i) => `M${n(bell(0, 2.1))} ${n(end * (HALF.h + (i % 9 ? bell(0.3, 0.55) : bell(-2.4, 1.4))))}v.12`).join("")
    return clumps + `<path d="${tufts}" fill="none" stroke="${lit(earth)}" stroke-width="${n(Math.max(0.06, 0.4 / metre))}" stroke-linecap="round" opacity=".55"/>`
  })
  return `<defs>${soft("straw", straw)}${soft("earth", earth)}</defs>` + fill(all, surround) + fill(inside, court) + fill(stripes(-6), "#dbff8c", 0.13) + fill(stripes(-7), "#000000", 0.13) + worn.join("")
}
