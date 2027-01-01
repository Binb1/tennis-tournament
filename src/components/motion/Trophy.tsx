import { cn } from "@/lib/utils"

/** Metals, in four flat tones, from light to dark. */
const METALS = {
  gold: ["#ffe394", "#efbb45", "#c98d2c", "#94601c"],
  silver: ["#f6f8fa", "#d0d6dd", "#a0aab6", "#717c8a"],
  bronze: ["#f3bb90", "#d48b58", "#a96239", "#7a4023"],
} as const
export type Metal = keyof typeof METALS

/**
 * Trophies of our own, as the kinds there are in tennis. Each stands on 0 0 and is drawn by its right half only: `body` from the
 * base to the top, `lines` engraved on it, and `handle`. The plate is made of circles.
 */
const SHAPES = {
  plate: { width: 78, height: 84, handle: "", lines: "", body: "M0 0H22V-7H0ZM0 -7H10V-16H0Z" },
  vase: {
    width: 64,
    height: 112,
    handle: "",
    lines: "M0 -72.5H27.3V-69H0ZM0 -94H11.1V-91H0Z",
    body: "M0 0H19V-6H15C10 -8 7.5 -10 7.5 -16C15 -25 28 -42 28 -63C28 -80 13 -84 11 -95C11 -100 15 -104 20 -106V-110H0Z",
  },
  bowl: {
    width: 126,
    height: 108,
    handle: "M37 -84C51 -98 67 -87 61 -69C56 -55 44 -51 28 -45C40 -54 50 -60 53 -71C55 -82 48 -85 40 -75Z",
    lines: "M0 -74H43V-70H0Z",
    body: "M0 0H30V-7H25V-11H21C14 -14 9 -18 9 -28C32 -33 43 -50 43 -76C43 -87 45 -94 51 -99V-105H0Z",
  },
  urn: {
    width: 108,
    height: 182,
    handle: "M12 -146C30 -172 58 -152 50 -122C46 -106 38 -98 27 -88C35 -102 41 -111 42.5 -124C45 -146 29 -153 17 -137Z",
    lines: "M0 -100H37.4V-96H0ZM0 -130H14V-126.5H0Z",
    body: "M0 0H30V-9H24V-14H20C12 -17 7 -21 7 -32H8C12 -34 12 -39 8 -41H6C17 -52 38 -68 38 -92C38 -112 18 -116 14 -130C13 -140 15 -146 22 -151V-156H17C16 -163 9 -166 3 -167C8 -170 7 -176 0 -180Z",
  },
} as const
export type Shape = keyof typeof SHAPES

/** Something round, cut in flat facets that follow its outline. The light comes from the left. */
function Facets({ d, tones: [light, mid, dark] }: { d: string; tones: readonly string[] }) {
  return [[-1, mid], [-0.8, light], [-0.42, mid], [1, dark], [0.28, mid]].map(([part, tone]) => <path key={part} d={d} fill={tone as string} transform={`scale(${part} 1)`} />)
}

/** A trophy. Size it with a height: at the same scale, `height` above tells how tall each one is. */
export function Trophy({ metal, shape, className }: { metal: Metal; shape: Shape; className?: string }) {
  const tones = METALS[metal]
  const [light, mid, dark, deep] = tones
  const { width, height, handle, lines, body } = SHAPES[shape]
  return (
    <svg viewBox={`${-width / 2} ${-height} ${width} ${height}`} aria-hidden="true" className={cn("block w-auto shrink-0", className)}>
      <path d={handle} fill={mid} transform="scale(-1 1)" />
      <path d={handle} fill={dark} />
      <Facets d={body} tones={tones} />
      <Facets d={lines} tones={[mid, dark, deep]} />
      {shape === "plate" && (
        // The rim, then a star engraved in the middle.
        <g transform="translate(0 -47)">
          <circle r="36" fill={mid} />
          <path d="M0 0L-35.3 6.9A36 36 0 0 1 6.9 -35.3Z" fill={light} />
          <path d="M0 0L29.8 -20.1A36 36 0 0 1 -20.1 29.8Z" fill={dark} />
          <circle r="25.5" fill={deep} />
          <circle r="23.5" fill={mid} />
          <path d="M0 0L-5 -12L0 -21ZM0 0L5 -12L14.8 -14.8ZM0 0L12 -5L21 -0ZM0 0L12 5L14.8 14.8ZM0 0L5 12L0 21ZM0 0L-5 12L-14.8 14.8ZM0 0L-12 5L-21 0ZM0 0L-12 -5L-14.8 -14.8Z" fill={light} />
          <path d="M0 0L5 -12L0 -21ZM0 0L12 -5L14.8 -14.8ZM0 0L12 5L21 -0ZM0 0L5 12L14.8 14.8ZM0 0L-5 12L0 21ZM0 0L-12 5L-14.8 14.8ZM0 0L-12 -5L-21 0ZM0 0L-5 -12L-14.8 -14.8Z" fill={dark} />
        </g>
      )}
    </svg>
  )
}
