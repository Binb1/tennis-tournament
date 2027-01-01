import { useId } from "react"

import { cn } from "@/lib/utils"
import "@/components/motion/motion.css"

/** Metals, from the shade to the light. */
const METALS = {
  gold: ["#7a4a08", "#dba136", "#fff3c9"],
  silver: ["#565d69", "#b3bac5", "#ffffff"],
  bronze: ["#63301a", "#cd8350", "#ffe3c8"],
} as const
export type Metal = keyof typeof METALS

/** The cup of each level, a grander one each time: how high and wide its rim is, what goes from the rim to the stem, its handles. */
const SHAPES = {
  bowl: { rim: [16, 16], body: "M4 16C4.5 25 11 31 20 31S35.5 25 36 16", handles: "" },
  goblet: { rim: [10, 11], body: "M9 10C8.5 21 12 30 20 31C28 30 31.5 21 31 10", handles: "" },
  cup: { rim: [7, 10.5], body: "M9.5 7C9.5 19 12 29 20 31C28 29 30.5 19 30.5 7", handles: "M9.8 10.5C4.5 8.5 2.5 12 3.5 16C4.8 21 9 23.5 13 25" },
  grand: { rim: [12, 10.5], body: "M9.5 12C9.5 21 12 29.5 20 31C28 29.5 30.5 21 30.5 12", handles: "M9.6 14C3 9 1 13.5 2 17.5C3.2 22 8.5 25 13 26" },
} as const
export type Shape = keyof typeof SHAPES

/** A cup in the light. Size it with a width. */
export function Trophy({ metal, shape = "cup", className }: { metal: Metal; shape?: Shape; className?: string }) {
  const id = useId()
  const [dark, mid, light] = METALS[metal]
  const { rim: [y, r], body, handles } = SHAPES[shape]
  const round = `url(#${id})`
  return (
    <svg viewBox="0 0 40 44" aria-hidden="true" fill={round} className={cn("mo-trophy", className)}>
      <defs>
        {/* Round, under one lamp at the left: a bright band, the shade, then a little light back at the edge. */}
        <linearGradient id={id}>
          <stop offset="0" stopColor={dark} />
          <stop offset=".12" stopColor={mid} />
          <stop offset=".3" stopColor={light} />
          <stop offset=".48" stopColor={mid} />
          <stop offset=".86" stopColor={dark} />
          <stop offset="1" stopColor={mid} />
        </linearGradient>
        {/* The dark of the ground in its lower half. */}
        <linearGradient id={`${id}g`} x2="0" y2="1">
          <stop offset=".35" stopColor={dark} stopOpacity="0" />
          <stop offset=".8" stopColor={dark} stopOpacity=".75" />
          <stop offset="1" stopColor={dark} stopOpacity=".15" />
        </linearGradient>
        <clipPath id={`${id}c`}>
          <path d={body} />
        </clipPath>
      </defs>
      {handles &&
        ["", "translate(40) scale(-1 1)"].map((side) => (
          <g key={side} transform={side} fill="none" strokeLinecap="round">
            <path d={handles} stroke={dark} strokeWidth="2.6" />
            <path d={handles} stroke={mid} strokeWidth="1.7" />
            <path d={handles} stroke={light} strokeWidth=".6" />
          </g>
        ))}
      <path d="M18.7 30.5C18.9 35 17.5 36.7 13.5 38C11.5 38.7 11 39.5 11 40.5C11 43 29 43 29 40.5C29 39.5 28.5 38.7 26.5 38C22.5 36.7 21.1 35 21.3 30.5Z" />
      <ellipse cx="20" cy="40.2" rx="9" ry="2" fill={mid} opacity=".55" />
      <path d={body} />
      <path d={body} fill={`url(#${id}g)`} />
      {/* A light that passes over it. */}
      <g clipPath={`url(#${id}c)`}>
        <path className="mo-glint" d="M-9 0H-4L-10 34H-15Z" fill="#fff" />
      </g>
      {shape === "grand" && (
        <>
          <path d={`M${20 - r} ${y}C${20 - r} 7.5 15 7 18.5 5.5H21.5C25 7 ${20 + r} 7.5 ${20 + r} ${y}Z`} />
          <circle cx="20" cy="3.6" r="2.6" />
        </>
      )}
      {/* The rim: over the dark inside, or under the lid. */}
      <ellipse cx="20" cy={y} rx={r} ry={shape === "grand" ? 1.3 : r * 0.17} fill={shape === "grand" ? round : dark} stroke={light} strokeWidth=".7" />
    </svg>
  )
}
