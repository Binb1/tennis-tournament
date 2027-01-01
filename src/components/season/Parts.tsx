import { useCallback, type CSSProperties, type ReactNode } from "react"

import { arena, type Crowd } from "@/components/season/arena"
import { flatOf, in3D, type Place } from "@/components/season/arenas"
import type { SeasonTournament } from "@/components/season/season"
import { MiniCourt } from "@/components/court/SurfacePicker"
import type { Court } from "@/components/season/places"
import { CategoryBadge } from "@/components/court/PointsStake"
import { t as text } from "@/lib/i18n"
import { categoryOf, type Category } from "@/lib/scoring"
import { cn, lessMotion } from "@/lib/utils"

/** Drawn once for each size and crowd. */
const drawings = new Map<string, ReturnType<typeof arena> & { src: string }>()
function drawing(t: Place, crowd: Crowd, size: number, turn: number) {
  const key = JSON.stringify([t.name, crowd, size, turn])
  let picture = drawings.get(key)
  if (!picture) {
    const drawn = arena(t, { crowd, size: { w: size, h: size * 0.8 }, turn })
    drawings.set(key, (picture = { ...drawn, src: `data:image/svg+xml,${drawn.svg.replace(/[%#<>"]/g, encodeURIComponent)}` }))
  }
  return picture
}

/** The picture for each mood. */
const PICTURE_OF: Record<Crowd, string> = { full: "night", day: "day" }

/** Those the crowd needs to move (stands.ts): everyone sitting, everyone standing, and who sits where. */
function crowdFiles(t: Place, crowd: Crowd, leans: boolean, large: boolean) {
  const flat = flatOf(t)
  if (flat) return leans ? [`${flat}-row`, `${flat}-row-up`, `${flat}-row-map`] : [`${flat}-large`, `${flat}-up`, `${flat}-map`]
  const [look, size] = [`${t.theme}-${PICTURE_OF[crowd]}`, large ? 1400 : 480]
  return [`${look}-${size}`, `${look}-up-${size}`, `${t.theme}-map-${size}`]
}

type ArenaProps = {
  t: Place
  crowd?: Crowd
  /** About how wide it is, in px, on a phone and on a computer: for the right file. */
  px: [number, number]
  /** Seen from above, one in a list leans to the right, a big one a little to the left, as in the app. */
  leans?: boolean
  /** Its crowd moves a little. Not where it is tiny, nor once it is over. In 3D only at night: by day nobody stands yet. */
  alive?: boolean
  /** Its width. The height follows. */
  className: string
}

/** The stadium of a tournament, lying on its card like an object: its picture, or its drawing (then the shadow goes over the box). */
export function Arena({ t, crowd = "day", px: [phone, computer], leans = false, alive = false, className }: ArenaProps) {
  const box = cn("pointer-events-none relative block shrink-0 select-none", className)
  const real = in3D(t)
  const flat = flatOf(t)
  if (real || flat) {
    const file = (width: number) => `/stadiums/${t.theme}-${PICTURE_OF[crowd]}-${width}.webp`
    const files = real
      ? { sizes: `(min-width: 1024px) ${computer}px, ${phone}px`, srcSet: `${file(480)} 480w, ${file(1400)} 1400w`, src: file(480) }
      : { src: `/stadiums/${flat}-${leans ? "row" : "large"}.webp` } // the same by day and at night
    return (
      <span className={box}>
        <img
          loading="lazy"
          {...files}
          width={1400}
          height={1120}
          alt=""
          draggable={false}
          className="h-auto w-full"
        />
        {alive && (flat || crowd === "full") && <People key={t.name} files={crowdFiles(t, crowd, leans, phone > 200).join(" ")} />}
      </span>
    )
  }
  const { src, width, height, pad } = drawing(t, crowd, computer, leans ? 108 : 82)
  // A little air round it, as in the pictures.
  return (
    <span className={box} style={{ aspectRatio: width / height }}>
      <img src={src} alt="" draggable={false} className="absolute top-1/2 left-1/2 max-w-none -translate-1/2" style={{ width: `${90 * (1 + (2 * pad) / width)}%` }} />
    </span>
  )
}

/** The crowd that moves, over the picture. It waits for the rest of the page, and until the stadium is on the screen. */
function People({ files }: { files: string }) {
  const start = useCallback(
    (canvas: HTMLCanvasElement) => {
      let stop: (() => void) | undefined
      let timer = 0
      const seen = new IntersectionObserver(([entry]) => {
        if (!entry.isIntersecting || lessMotion()) return
        seen.disconnect()
        timer = window.setTimeout(async () => {
          const { liven } = await import("@/components/season/stands")
          if (timer) stop = liven(canvas, files.split(" ").map((file) => `/stadiums/${file}.webp`))
        }, 1000)
      })
      seen.observe(canvas)
      return () => {
        seen.disconnect()
        clearTimeout(timer)
        timer = 0
        stop?.()
      }
    },
    [files],
  )
  return <canvas ref={start} aria-hidden="true" className="absolute inset-0 size-full" />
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

/** The site's category badge, at the size of this page. */
export function Badge({ category, short = false, className }: { category: Category; short?: boolean; className?: string }) {
  return <CategoryBadge category={category} short={short && category !== "grand_slam"} className={cn("text-[min(0.875rem,5vw)]", className)} />
}

/** A tournament that only the admins see: "Test". */
export const Mark = ({ t, className }: { t: SeasonTournament; className?: string }) =>
  t.mark && <span className={cn("capsule", className)}>{t.mark}</span>

/** How many tournaments of a category, in words: "6 ATP 250", "1 Grand Slam". */
export function LevelCount({ category, count }: { category: Category; count: number }) {
    return (
    <span className={cn("type-text rounded-[7px] px-2", category === "grand_slam" ? "bg-slam text-ink" : "bg-black/25")}>
      {count} {categoryOf(category).label}
    </span>
  )
}

/** The mark of a month: a tiny court of the colour it is mostly played on. */
export const MonthCourt = ({ court, className }: { court: Court; className?: string }) => (
  <MiniCourt tiny court={`var(--court-${court})`} outer={`color-mix(in oklab, var(--court-${court}) 68%, black)`} className={className} />
)

/** The dot of what is being played: the ring round it breathes. */
export function Dot({ className }: { className?: string }) {
  return <span aria-hidden="true" className={cn("before:animate-breathe relative m-1 block size-2.5 shrink-0 rounded-full bg-ball before:absolute before:-inset-1 before:rounded-full before:bg-ball/50", className)} />
}

/** "On now": the one solid yellow mark of the page, beside the main action. Too low and too small for a button. */
export function OnNow({ className }: { className?: string }) {
  return (
    <span className={cn("flex h-[1.375rem] w-fit shrink-0 items-center gap-1.5 rounded-full bg-ball pr-2.5 pl-2 font-sans text-[0.875rem] leading-none font-semibold whitespace-nowrap text-ink", className)}>
      <span aria-hidden="true" className="animate-breathe size-[7px] rounded-full bg-ink" />
      {text("tournaments.onNow")}
    </span>
  )
}

/** Today, on the line of the season. */
export function Ball({ className }: { className?: string }) {
  return <span aria-hidden="true" className={cn("block size-4 shrink-0 rounded-full border-2 border-ink bg-ball", className)} />
}

/** One view out of a few, as buttons right beside a title: the chosen one is white. */
export function Choice<T extends string | number>({ label, value, onChange, options }: { label: string; value: T; onChange: (value: T) => void; options: { value: T; name: ReactNode }[] }) {
  return (
    <div role="radiogroup" aria-label={label} className="mr-auto flex gap-1.5">
      {options.map((option) => (
        <button key={option.value} type="button" role="radio" aria-checked={option.value === value} onClick={() => onChange(option.value)} className="press flex min-h-11 items-center gap-2 corner-10 bg-white/16 px-3.5 font-sans text-base font-semibold text-white aria-checked:bg-chalk aria-checked:text-ink">
          {option.name}
        </button>
      ))}
    </div>
  )
}

/** A block of the page, with its heading. `aside`: at the right of it. `over`: a stadium stands over the edge of its card, which needs room. */
export function Block({ title, aside, over = false, children }: { title: string; aside?: ReactNode; over?: boolean; children: ReactNode }) {
  return (
    <section className="mb-7 lg:mb-10">
      <div className={cn("flex flex-wrap items-center justify-between gap-x-5 gap-y-2", over ? "mb-14 lg:mb-6" : "mb-3")}>
        <h2 className="type-head">{title}</h2>
        {aside}
      </div>
      {children}
    </section>
  )
}
