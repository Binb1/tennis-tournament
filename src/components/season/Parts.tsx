import type { CSSProperties, ReactNode } from "react"

import { arena, type Crowd, type Size } from "@/components/season/arena"
import type { SeasonTournament } from "@/components/season/season"
import { CategoryBadge } from "@/components/court/PointsStake"
import { t as text } from "@/lib/i18n"
import { categoryOf, type Category } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** Drawn once for each size and crowd. */
const drawings = new Map<string, ReturnType<typeof arena> & { src: string }>()
function drawing(t: SeasonTournament, crowd: Crowd, size: Size, turn: number) {
  const key = JSON.stringify([t.name, crowd, size, turn])
  let picture = drawings.get(key)
  if (!picture) {
    const drawn = arena(t, { crowd, size, turn })
    drawings.set(key, (picture = { ...drawn, src: `data:image/svg+xml,${drawn.svg.replace(/[%#<>"]/g, encodeURIComponent)}` }))
  }
  return picture
}

/**
 * The stadium of a tournament, lying on its card like an object. `size`: in px, from end to end, or the
 * box it fits in. As in the app, the big ones lean a little to the left; the ones of a list (`leans`) lean to the right, all
 * the same way. Its box is what the eye sees of the stadium: the shadow goes over it.
 */
export function Arena({ t, crowd = "day", size, leans = false, className }: { t: SeasonTournament; crowd?: Crowd; size: Size; leans?: boolean; className?: string }) {
  const { src, width, height, pad } = drawing(t, crowd, size, leans ? 108 : 82)
  return (
    <span className={cn("pointer-events-none block shrink-0", className)} style={{ width, height }}>
      <img src={src} width={width + 2 * pad} height={height + 2 * pad} alt="" draggable={false} className="max-w-none select-none" style={{ margin: -pad }} />
    </span>
  )
}

/**
 * The official name of a tournament. It can be long: then it takes two lines, and gets smaller rather than a third one or a
 * cut word. Give it a size with type-name or type-title.
 */
export function Name({ children: name, className }: { children: string; className: string }) {
  // One hyphen joins two words that are read as one: "Monte-Carlo" never breaks there.
  const whole = name.split("-").length === 2
  // The best place to cut it in two decides how big it can be. A capital is at most 0.54 em wide, one with another. Its lines are
  // whole pixels high, for the sharp rims of the cards under it.
  const parts = name.split(whole ? /(?<= )/ : /(?<=[ -])/)
  const longest = Math.min(...parts.map((_, i) => Math.max(parts.slice(0, i).join("").trimEnd().length, parts.slice(i).join("").length)))
  return (
    <span className="@container block">
      <span className={cn("block text-balance", className)} style={{ "--fit": `max(13px, ${(100 / longest / 0.54).toFixed(1)}cqi)`, lineHeight: "round(1em, 1px)" } as CSSProperties}>
        {whole ? name.split(/( )/).map((word, i) => (word.includes("-") ? <span key={i} className="whitespace-nowrap">{word}</span> : word)) : name}
      </span>
    </span>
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

/** A tournament that only the admins see: "Test". */
export const Mark = ({ t, className }: { t: SeasonTournament; className?: string }) =>
  t.mark && <span className={cn("type-text rounded-[7px] px-2 shadow-[inset_0_0_0_1px_rgb(255_255_255/0.4)] [font-stretch:88%]", className)}>{t.mark}</span>

/** How many tournaments of a category, in words: "6 ATP 250", "1 Grand Slam". */
export function LevelCount({ category, count }: { category: Category; count: number }) {
  const { label, color } = categoryOf(category)
  return (
    <span className="type-text rounded-[7px] px-2 text-ink [font-stretch:88%]" style={{ backgroundColor: color }}>
      {count} {label}
    </span>
  )
}

/** The dot of what is being played: the ring round it breathes. */
export function Dot({ className }: { className?: string }) {
  return <span aria-hidden="true" className={cn("before:animate-breathe relative m-1 block size-2.5 shrink-0 rounded-full bg-ball before:absolute before:-inset-1 before:rounded-full before:bg-ball/50", className)} />
}

/** "On now": the one solid yellow mark of the page, beside the main action. Too low and too small for a button. */
export function OnNow({ className }: { className?: string }) {
  return (
    <span className={cn("flex h-[1.375rem] w-fit shrink-0 items-center gap-1.5 rounded-full bg-ball pr-2.5 pl-2 font-sans text-[0.8125rem] leading-none font-semibold whitespace-nowrap text-ink", className)}>
      <span aria-hidden="true" className="animate-breathe size-[7px] rounded-full bg-ink" />
      {text("tournaments.onNow")}
    </span>
  )
}

/** Today, on the line of the season. */
export function Ball({ className }: { className?: string }) {
  return <span aria-hidden="true" className={cn("block size-4 shrink-0 rounded-full border-2 border-ink bg-ball", className)} />
}

/** A block of the page, with its heading. `aside`: at the right of it. `over`: a stadium stands over the edge of its card, which needs room. */
export function Block({ title, aside, over = false, children }: { title: string; aside?: ReactNode; over?: boolean; children: ReactNode }) {
  return (
    <section className="mb-5 lg:mb-9">
      <div className={cn("flex flex-wrap items-center justify-between gap-x-3 gap-y-2", over ? "mb-10 lg:mb-6" : "mb-2.5")}>
        <h2 className="type-head">{title}</h2>
        {aside}
      </div>
      {children}
    </section>
  )
}
