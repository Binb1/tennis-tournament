import { Check, ChevronDown } from "lucide-react"
import { useCallback, useState, type CSSProperties } from "react"
import { Link } from "react-router-dom"

import { Arena, Badge, Dot, MonthCourt, OnNow } from "@/components/season/Parts"
import { cardOf, crowdOf, isMasters, isOn, isSlam, mineIn, monthKey, monthsOf, pathOf, spoken, widthOf, type SeasonTournament } from "@/components/season/season"
import { t as text } from "@/lib/i18n"
import type { Category } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** How wide a tile wants to be: bigger tournaments get more of their line. */
const GROW: Record<Category, number> = { atp250: 3, atp500: 4, masters1000: 6, grand_slam: 8 }

/** The least width of a tile, in px at the normal text size: its name is on one line, beside its stadium; under it its level, with a check when I play. */
const leastOf = (t: SeasonTournament, wide: boolean) =>
  Math.max((isSlam(t) ? 130 : 66) + (t.joined ? 24 : 0), widthOf(t.place) + 26) + (isSlam(t) ? (wide ? 150 : 128) : wide && isMasters(t) ? 104 : 0) + (!isOn(t) ? 0 : wide ? 96 : 26)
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
  const early = taken < room * 0.4 ? 6 : 0
  const share = (room - taken) / line.reduce((sum, t) => sum + GROW[t.category], early)
  let end = 0
  return line.map((t) => {
    const start = Math.round(end)
    end += least(t) + share * GROW[t.category]
    return Math.round(end) - start
  })
}

/**
 * The whole year on one wall, one row per month. Every tile has the colour of its court, those I play a white edge and a check.
 * On a phone the past months are folded in one line.
 */
export function Calendar({ all, now, pastOpen, onPast }: { all: SeasonTournament[]; now: number; pastOpen: boolean; onPast: (open: boolean) => void }) {
  const months = monthsOf(all, now)
  const thisMonth = monthKey(now)
  // Once the season is over, nothing is folded any more.
  const past = months.some((m) => m.key >= thisMonth) ? months.filter((m) => m.key < thisMonth) : []
  // The room for a line, and how much bigger than normal the reader wants the text.
  const [{ room, zoom }, setSize] = useState({ room: 300, zoom: 1 })
  // With room, what is on now has its pill, not only a dot beside its level, and a Masters 1000 its stadium.
  const wide = room > 440 * zoom
  const least: Least = (t) => Math.min(room, Math.round(leastOf(t, wide) * zoom))
  // On the last month: another season has another one.
  const measure = useCallback((wall: HTMLDivElement) => {
    const observer = new ResizeObserver(([entry]) => setSize({ room: Math.floor(entry.contentRect.width), zoom: parseFloat(getComputedStyle(document.documentElement).fontSize) / 16 }))
    observer.observe(wall)
    return () => observer.disconnect()
  }, [])
  return (
    <div className="animate-arrive space-y-2.5 lg:space-y-3">
      <p className="type-text flex flex-wrap items-center gap-x-5 gap-y-1 pb-1">
        <span className="flex items-center gap-2">
          <Mine />
          {text("tournaments.youPlay")}
        </span>
        {all.some(isOn) && (wide ? <OnNow /> : (
          <span className="flex items-center gap-2">
            <Dot />
            {text("tournaments.onNow")}
          </span>
        ))}
      </p>
      {past.length > 0 && (
        <button className="tile card-off flex min-h-11 w-full flex-wrap items-center justify-between corner-13 pr-3 pl-4 md:hidden" aria-expanded={pastOpen} onClick={() => onPast(!pastOpen)}>
          <span className="type-text first-letter:uppercase">{past.length > 1 ? text("tournaments.fromTo", { first: past[0].name, last: past[past.length - 1].name }) : past[0].name}</span>
          <span className="type-text flex items-center gap-2">
            {mineIn(past.flatMap((m) => m.list))}
            <ChevronDown className={cn("size-5 transition-transform", pastOpen && "rotate-180")} strokeWidth={2.5} aria-hidden="true" />
          </span>
        </button>
      )}
      {months.map((month, i) => {
        const current = month.key === thisMonth
        return (
          <section
            key={month.key}
            className={cn("flex gap-2 lg:gap-4", past.includes(month) && !pastOpen && "max-md:hidden", current && "py-2")}
            aria-label={`${month.name}, ${text("season.tournaments", { count: month.list.length })}`}
          >
            <p className="w-11 shrink-0 pt-2.5 lg:w-12 lg:pt-3" aria-hidden="true">
              {/* As big as its column allows: "janv" is longer than "May". */}
              <span className={cn("block whitespace-nowrap", current ? "type-name" : "type-label")} style={{ "--fit": `${(2.75 * 17) / widthOf(month.short)}rem` } as CSSProperties}>
                {month.short}
              </span>
              <span className="type-text block">{month.list.length}</span>
              <MonthCourt court={month.court} className="mt-1.5" />
            </p>
            <div ref={i === months.length - 1 ? measure : undefined} className="grid min-w-0 flex-1 grid-cols-1 gap-1.5">
              {linesOf(month.list, room, least).map((line) => {
                const widths = widthsOf(line, room, least)
                return (
                  <div key={line[0].id} className="flex gap-1.5">
                    {line.map((t, i) => (
                      <Tile key={t.id} t={t} width={widths[i]} wide={wide} />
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

/** I play it. */
const Mine = ({ className }: { className?: string }) => <Check className={cn("size-[18px]", className)} strokeWidth={3.5} aria-hidden="true" />

/** `wide`: there is room for more. */
function Tile({ t, width, wide }: { t: SeasonTournament; width: number; wide: boolean }) {
  const on = isOn(t)
  const stadium = isSlam(t) || (wide && isMasters(t))
  return (
    <Link
      to={pathOf(t)}
      aria-label={spoken(t)}
      className={cn(
        "tile press flex min-h-[58px] flex-wrap items-center justify-between gap-x-2 corner-13 px-2.5 py-1.5 lg:min-h-[66px] lg:px-3",
        on ? "rim-ball" : t.joined && "[--edge-width:1.5px] [--edge:#fff]",
        stadium && "flex-nowrap",
      )}
      style={{ ...cardOf(t), width }}
    >
      {/* On more lines only with very large text, or without the site's narrow font. A stadium takes the room that is left. */}
      <span className={cn("max-w-full min-w-0 wrap-anywhere", stadium && "shrink-0")}>
        <span className="type-label block">{t.place}</span>
        <Badge category={t.category} short className="mt-1 py-0.5" />
        {t.joined && <Mine className="ml-1.5 inline-block align-[-4px]" />}
        {on && !wide && <Dot className="ml-2 inline-block align-[-3px]" />}
      </span>
      {on && wide && <OnNow />}
      {stadium && <Arena t={t} crowd={crowdOf(t)} px={[130, 150]} className={cn("-my-3 -mr-2 shrink", isSlam(t) ? "w-[130px] max-lg:-my-4 lg:w-[150px]" : "w-[100px]")} />}
    </Link>
  )
}
