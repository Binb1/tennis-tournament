import { cn } from "@/lib/utils"
import "@/components/motion/motion.css"

/** Metals, in two flat tones. */
const METALS = {
  gold: ["#ecbd4f", "#b9852a"],
  silver: ["#d5dae0", "#98a2ae"],
  bronze: ["#d08a58", "#985732"],
} as const
export type Metal = keyof typeof METALS

/** The cup of each level, a grander one each time. Straight lines and round corners, as the lines of a court in the logo. */
const SHAPES = {
  bowl: { body: "M4 16H36A16 16 0 0 1 4 16Z", handles: "" },
  goblet: { body: "M11 5H29V23A9 9 0 0 1 11 23Z", handles: "" },
  cup: { body: "M10 4H30V22A10 10 0 0 1 10 22Z", handles: "M10 9.5H4.5V16A10 10 0 0 0 12 25M30 9.5H35.5V16A10 10 0 0 1 28 25" },
  grand: { body: "M10 14H30V22A10 10 0 0 1 10 22Z", handles: "M10 15.5H2.5V18A10 10 0 0 0 12 27.5M30 15.5H37.5V18A10 10 0 0 1 28 27.5" },
} as const
export type Shape = keyof typeof SHAPES

/** A flat cup. Size it with a width. */
export function Trophy({ metal, shape = "cup", className }: { metal: Metal; shape?: Shape; className?: string }) {
  const [tone, shade] = METALS[metal]
  const { body, handles } = SHAPES[shape]
  return (
    <svg viewBox="0 0 40 44" aria-hidden="true" fill={tone} className={cn("block shrink-0", className)}>
      <path d={`${handles}M20 30V39`} fill="none" stroke={shade} strokeWidth="3" />
      <path d={`${body}M10 39H30V43H10Z`} />
      {shape === "grand" && (
        <>
          <path d="M10 12A10 7 0 0 1 30 12Z" fill={shade} />
          <circle cx="20" cy="3" r="2.6" />
        </>
      )}
    </svg>
  )
}
