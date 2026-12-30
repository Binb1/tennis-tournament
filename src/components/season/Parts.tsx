import type { CSSProperties, ReactNode } from "react"

import { arena, type Crowd } from "@/components/season/arena"
import type { Court, SeasonTournament } from "@/components/season/season"
import { CategoryBadge } from "@/components/court/PointsStake"
import { categoryOf, type Category } from "@/lib/scoring"
import { cn } from "@/lib/utils"

const SMALL_COURTS: Record<Court, string> = {
  australia: "#2f87c6",
  sunshine: "#5b7bd3",
  clay: "#c4552d",
  grass: "#4b8a3a",
  summer: "#3a68ad",
  asia: "#7d5cc6",
  indoor: "#5a6a93",
}

/** Drawn once for each size and crowd. */
const drawings = new Map<string, string>()
function drawing(t: SeasonTournament, state: Crowd, width: number) {
  const key = `${t.id} ${state} ${width}`
  let url = drawings.get(key)
  if (!url) drawings.set(key, (url = `data:image/svg+xml,${encodeURIComponent(arena(t.theme ?? t.id, { state, width, court: SMALL_COURTS[t.court] }))}`))
  return url
}

/**
 * The stadium of a tournament, lying on its card like an object: turned a little, with its shadow. The big ones lean
 * left, the small ones on the right of a card lean right, as in the app.
 */
export function Arena({ t, state = "day", width, big = false, className }: { t: SeasonTournament; state?: Crowd; width: number; big?: boolean; className?: string }) {
  return (
    <img
      src={drawing(t, state, width)}
      width={width}
      alt=""
      draggable={false}
      className={cn("pointer-events-none max-w-none select-none", big ? "-rotate-8 drop-shadow-[0_12px_12px_rgb(10_6_20/0.45)]" : "rotate-16 drop-shadow-[0_5px_5px_rgb(10_6_20/0.45)]", className)}
    />
  )
}

/** The site's category badge, at the size of this page. `quiet`: only its outline and its text keep the colour. */
export function Badge({ category, short = false, quiet = false, className }: { category: Category; short?: boolean; quiet?: boolean; className?: string }) {
  return (
    <span className="contents" style={{ "--level": categoryOf(category).color } as CSSProperties}>
      <CategoryBadge
        category={category}
        short={short && category !== "grand_slam"}
        className={cn(
          "rounded-[7px] py-[3px] font-sans text-[min(0.8125rem,5vw)] leading-none font-semibold tracking-[0.06em]",
          quiet && "bg-ink/35! text-(--level) shadow-[inset_0_0_0_1px_color-mix(in_srgb,var(--level)_55%,transparent)]",
          className,
        )}
      />
    </span>
  )
}

/** How many tournaments of a category, in words: "6 ATP 250", "1 Grand Slam". */
export function LevelCount({ category, count }: { category: Category; count: number }) {
  const { label, color } = categoryOf(category)
  return (
    <span className="type-text rounded-[7px] px-2 text-ink [font-stretch:88%]" style={{ backgroundColor: color }}>
      {count} {label}
    </span>
  )
}

export function Ball({ className }: { className?: string }) {
  return <span aria-hidden="true" className={cn("block size-4 shrink-0 rounded-full border-2 border-ink bg-ball", className)} />
}

/** A block of the page, with its heading. `over`: a stadium stands over the edge of its card, which needs room. */
export function Block({ title, over = false, children }: { title: string; over?: boolean; children: ReactNode }) {
  return (
    <section className="mb-5 lg:mb-9">
      <h2 className={cn("type-head", over ? "mb-10 lg:mb-6" : "mb-3")}>{title}</h2>
      {children}
    </section>
  )
}
