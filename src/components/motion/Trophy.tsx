import type { Category } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** Metals, in four flat tones, from light to dark. */
const METALS = {
  gold: ["#ffe394", "#efbb45", "#c98d2c", "#94601c"],
  silver: ["#f6f8fa", "#d0d6dd", "#a0aab6", "#717c8a"],
  bronze: ["#f3bb90", "#d48b58", "#a96239", "#7a4023"],
} as const
export type Metal = keyof typeof METALS

/**
 * The cup of each level, grander each time. It stands on a tennis ball (`ball`: its height and its radius), whose seam is engraved
 * on the cup too. Each stands on 0 0 and is drawn by its right half only, `body` from the base to the top.
 */
const CUPS = {
  atp250: {
    width: 84,
    height: 78,
    ball: [-21, 12.5],
    handle: "M23 -66C34 -72 43 -64 38 -53C34 -44 26 -42 15 -38C23 -44 30 -49 32 -56C34 -63 29 -64 23 -59Z",
    seam: "M25 -69C9 -61 8 -45 17 -35L20.5 -38C13 -46 14 -59 27 -66Z",
    body: "M0 0H17V-5H13C9 -6.5 7 -8 7 -12V-30H8C19 -33 24 -43 25 -55L27 -71H30V-76H0Z",
  },
  atp500: {
    width: 102,
    height: 104,
    ball: [-28, 14.5],
    handle: "M25 -88C38 -97 52 -86 46 -70C41 -58 29 -54 17 -49C27 -57 36 -63 39 -73C41.5 -83 34 -86 26 -79Z",
    seam: "M29 -92C9 -81 8 -59 19 -45L23 -48.5C14 -60 15 -78 30 -88Z",
    body: "M0 0H20V-6H16C11 -8 8 -10 8 -15V-40H10C21 -45 26 -56 27.5 -72L30 -93H33V-99H0Z",
  },
  masters1000: {
    width: 128,
    height: 130,
    ball: [-35, 16.5],
    handle: "M29 -113C47 -124 65 -110 57 -89C51 -73 36 -67 20 -60C34 -71 44 -79 48 -91C52 -106 42 -111 31 -102Z",
    seam: "M35 -117C10 -103 9 -75 23 -55L27.5 -59C16 -76 17 -99 36 -112Z",
    body: "M0 0H25V-7H20V-11H17C12 -13 9 -15 9 -20V-49H11C25 -55 31 -68 33 -88L36 -118H39V-125H0Z",
  },
  grand_slam: {
    width: 144,
    height: 180,
    ball: [-41, 18.5],
    handle: "M32 -128C53 -142 75 -125 66 -100C59 -82 42 -74 23 -66C39 -79 51 -88 56 -103C61 -121 48 -127 35 -116Z",
    seam: "M39 -130C11 -115 10 -84 25 -62L30 -66C18 -84 19 -111 40 -125Z",
    body: "M0 0H32V-9H26V-14H21C14 -17 11 -19 11 -24V-56H12C28 -62 35 -77 37 -98L40 -131H43V-138H35C33 -151 20 -157 7 -160V-163H4C9 -166 9 -172 0 -177Z",
  },
} satisfies Record<Category, object>

/** The cup of a level. Size it with a height. */
export function Trophy({ metal, level, className }: { metal: Metal; level: Category; className?: string }) {
  const [light, mid, dark, deep] = METALS[metal]
  const { width, height, ball, handle, seam, body } = CUPS[level]
  return (
    <svg viewBox={`${-width / 2} ${-height} ${width} ${height}`} aria-hidden="true" className={cn("block w-auto shrink-0", className)}>
      <path d={handle} fill={mid} transform="scale(-1 1)" />
      <path d={handle} fill={dark} />
      {/* Flat facets that follow the outline. The light comes from the left. */}
      <path d={body} fill={mid} transform="scale(-1 1)" />
      <path d={body} fill={light} transform="scale(-0.8 1)" />
      <path d={body} fill={mid} transform="scale(-0.42 1)" />
      <path d={body} fill={dark} />
      <path d={body} fill={mid} transform="scale(0.28 1)" />
      <path d={seam} fill={dark} transform="scale(-1 1)" />
      <path d={seam} fill={deep} />
      <g transform={`translate(0 ${ball[0]}) scale(${ball[1] / 20})`}>
        <circle r="20" fill="var(--color-ball)" />
        <path d="M-14 -15.5Q-2 0 -14 15.5M14 -15.5Q2 0 14 15.5" fill="none" stroke="#fff" strokeWidth="3" transform="rotate(32)" />
        <path d="M16.6 -11A20 20 0 1 1 -11 16.6A23 23 0 0 0 16.6 -11Z" fill="rgb(70 60 0 / 0.2)" />
      </g>
    </svg>
  )
}
