import { ChevronDown } from "lucide-react"
import { useEffect, useRef, useState, type ReactNode } from "react"

import type { Crowd } from "@/components/season/arena"
import { Arena, Badge, Dot, OnNow } from "@/components/season/Parts"
import { bright, slab, crowdOf, datesOf, isOn, isSlam, monthsOf, sumPoints, type Run, type SeasonTournament } from "@/components/season/season"
import { stateOf, TEXT } from "@/components/season/texts"
import { categoryOf, type Category } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** How wide a tile wants to be: bigger tournaments get more of their line. */
const GROW: Record<Category, number> = { atp250: 3, atp500: 4, masters1000: 6, grand_slam: 8 }

/** The least width of a tile, in px at the normal text size: its name is on one line, beside its stadium and its mark. */
const leastOf = (t: SeasonTournament, mark: number) => Math.max(isSlam(t) ? 130 : 66, t.place.length * 9.4 + 26) + (isSlam(t) ? 98 : 0) + mark
type Least = (t: SeasonTournament) => number

/** Between two tiles. */
const GAP = 6

/** Cuts a month in as few lines as it needs, as even as they can be. `room`: the width of a line. */
function linesOf(list: SeasonTournament[], room: number, least: Least) {
  const cut = (most: number) => {
    const lines: SeasonTournament[][] = [[]]
    let used = 0
    for (const t of list) {
      if (used && used + least(t) > most) {
        lines.push([])
        used = 0
      }
      lines[lines.length - 1].push(t)
      used += least(t) + GAP
    }
    return lines
  }
  const fewest = cut(room)
  // Narrower lines, as long as there are not more of them.
  let best = fewest
  for (let most = room; most > room / 2; most -= 12) {
    const lines = cut(most)
    if (lines.length > fewest.length) break
    best = lines
  }
  return best
}

/** The width of each tile of a line, in whole pixels: its least, and its part of what is left. */
function widthsOf(line: SeasonTournament[], room: number, least: Least) {
  const taken = line.reduce((sum, t) => sum + least(t) + GAP, -GAP)
  // A line with little on it ends early, rather than stretch its tiles.
  const early = taken < room * 0.4 && !line.some(isSlam) ? 6 : 0
  const share = (room - taken) / line.reduce((sum, t) => sum + GROW[t.category], early)
  let end = 0
  return line.map((t) => {
    const start = Math.round(end)
    end += least(t) + share * GROW[t.category]
    return Math.round(end) - start
  })
}

/**
 * The whole year on one wall, one row per month. Full colour: I play. Clear glass: I do not. This month stands out, the
 * past ones step back; on a phone they are folded in one line.
 */
export function Calendar({ all, today, run, pastOpen, onPast, onOpen }: { all: SeasonTournament[]; today: string; run?: Run; pastOpen: boolean; onPast: (open: boolean) => void; onOpen: (id: string) => void }) {
  const months = monthsOf(all, today)
  const thisMonth = today.slice(0, 7)
  // Once the season is over, nothing steps back any more.
  const past = months[months.length - 1].key < thisMonth ? [] : months.filter((m) => m.key < thisMonth)
  const wall = useRef<HTMLDivElement>(null)
  // The room for a line, and how much bigger than normal the reader wants the text.
  const [{ room, zoom }, setSize] = useState({ room: 300, zoom: 1 })
  // What is on now has its pill, or on a phone only its dot.
  const pill = room > 440 * zoom
  const mark = pill ? <OnNow /> : <Dot />
  const least: Least = (t) => Math.min(room, Math.round(leastOf(t, !isOn(t, today) ? 0 : pill ? 88 : 26) * zoom))
  useEffect(() => {
    const observer = new ResizeObserver(([entry]) => setSize({ room: Math.floor(entry.contentRect.width), zoom: parseFloat(getComputedStyle(document.documentElement).fontSize) / 16 }))
    observer.observe(wall.current!)
    return () => observer.disconnect()
  }, [])
  return (
    <div className="animate-arrive space-y-2.5 lg:space-y-3">
      <p className="type-text flex flex-wrap items-center gap-x-5 gap-y-1 pb-1">
        <Key>{TEXT.youPlay}</Key>
        <Key off>{TEXT.youDoNot}</Key>
        {all.some((t) => isOn(t, today)) && (pill ? mark : (
          <span className="flex items-center gap-2">
            {mark}
            {TEXT.onNow}
          </span>
        ))}
      </p>
      {past.length > 0 && (
        <button className="tile glass-off flex min-h-11 w-full flex-wrap items-center justify-between rounded-[13px] pr-3 pl-4 md:hidden" aria-expanded={pastOpen} onClick={() => onPast(!pastOpen)}>
          <span className="type-text">{TEXT.fromTo(past[0].name, past[past.length - 1].name)}</span>
          <span className="type-text flex items-center gap-2">
            {TEXT.points(sumPoints(past.flatMap((m) => m.list)))}
            <ChevronDown className={cn("size-5 transition-transform", pastOpen && "rotate-180")} strokeWidth={2.5} aria-hidden="true" />
          </span>
        </button>
      )}
      {months.map((month, i) => {
        const when = past.includes(month) ? "past" : month.key === thisMonth ? "now" : "ahead"
        return (
          <section
            key={month.key}
            className={cn("flex gap-2 lg:gap-4", when === "past" && !pastOpen && "max-md:hidden", when === "now" && "py-2")}
            aria-label={`${month.name}, ${TEXT.tournaments(month.list.length)}`}
          >
            <p className="w-11 shrink-0 pt-2.5 lg:w-12 lg:pt-3" aria-hidden="true">
              <span className={cn("block", when === "now" ? "type-name" : "type-label")}>{month.name.slice(0, 3)}</span>
              <span className="type-text block">{month.list.length}</span>
              <span className="mt-1.5 block h-1 w-5 rounded-full" style={{ backgroundColor: bright(month.court) }} />
            </p>
            <div ref={i === months.length - 1 ? wall : undefined} className="grid min-w-0 flex-1 grid-cols-1 gap-1.5">
              {linesOf(month.list, room, least).map((line) => {
                const widths = widthsOf(line, room, least)
                return (
                  <div key={line[0].id} className="flex gap-1.5">
                    {line.map((t, i) => (
                      <Tile key={t.id} t={t} width={widths[i]} mark={isOn(t, today) && mark} crowd={crowdOf(t, today, run)} when={when} label={[t.name, categoryOf(t.category).label, datesOf(t), isOn(t, today) && TEXT.onNow, stateOf(t, today, run)].filter(Boolean).join(", ")} onOpen={onOpen} />
                    ))}
                  </div>
                )
              })}
            </div>
          </section>
        )
      })}
    </div>
  )
}

const Key = ({ off = false, children }: { off?: boolean; children: string }) => (
  <span className="flex items-center gap-2">
    <span className={cn("tile size-4 rounded-[5px]", off && "glass-off")} style={off ? undefined : slab("clay")} />
    {children}
  </span>
)

/** `mark`: it is on now. */
function Tile({ t, width, mark, crowd, when, label, onOpen }: { t: SeasonTournament; width: number; mark: ReactNode; crowd: Crowd; when: "past" | "now" | "ahead"; label: string; onOpen: (id: string) => void }) {
  const mine = t.joined || t.points !== undefined
  return (
    <button
      data-id={t.id}
      aria-label={label}
      onClick={() => onOpen(t.id)}
      className={cn(
        "tile press flex min-h-[58px] flex-wrap items-center justify-between gap-x-2 rounded-[13px] px-2.5 py-1.5 text-left lg:min-h-[66px] lg:px-3",
        !mine && "glass-off",
        !mine && when === "now" && "[--rim-share:55%] [--rim-top:55%] [--slab-share:18%]",
        mine && when === "past" && "shadow-none [--rim-share:30%] [--rim-top:45%] [--slab-share:72%]",
        mark && "rim-ball",
      )}
      style={{ ...(mine && slab(t.court)), width }}
    >
      {/* On more lines only with very large text, or without the site's narrow font. */}
      <span className="min-w-0 wrap-anywhere">
        <span className="type-label block">{t.place}</span>
        <Badge category={t.category} short quiet={when === "past"} className="mt-1 py-0.5" />
      </span>
      {mark}
      {isSlam(t) && <Arena t={t} crowd={crowd === "full" ? "full" : "day"} length={92} className={cn("-my-3 -mr-1 max-[340px]:-ml-7 max-[340px]:origin-right max-[340px]:scale-75", when === "past" && "opacity-60")} />}
    </button>
  )
}
