import { ChevronDown } from "lucide-react"
import { useCallback, useState, type CSSProperties } from "react"
import { Link } from "react-router-dom"

import { Arena, Badge, Dot, Mark, OnNow } from "@/components/season/Parts"
import { bright, cardOf, countOf, crowdOf, isMasters, isOn, isSlam, mineIn, monthKey, monthsOf, pathOf, spoken, widthOf, type SeasonTournament } from "@/components/season/season"
import { t as text } from "@/lib/i18n"
import type { Category } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** How wide a tile wants to be: bigger tournaments get more of their line. */
const GROW: Record<Category, number> = { atp250: 3, atp500: 4, masters1000: 6, grand_slam: 8 }

/** The least width of a tile, in px at the normal text size: its name is on one line, beside its stadium and its mark. */
const leastOf = (t: SeasonTournament, wide: boolean) =>
  Math.max(isSlam(t) ? 130 : 66, widthOf(t.place) + 26, t.mark ? 116 : 0) + (isSlam(t) ? (wide ? 150 : 128) : wide && isMasters(t) ? 104 : 0) + (!isOn(t) ? 0 : wide ? 96 : 26)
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
 * The whole year on one wall, one row per month. In the colour of its court: I play. Only a shade: I do not. This month stands out, the
 * past ones step back; on a phone they are folded in one line.
 */
export function Calendar({ all, now, pastOpen, onPast }: { all: SeasonTournament[]; now: number; pastOpen: boolean; onPast: (open: boolean) => void }) {
  const months = monthsOf(all, now)
  const thisMonth = monthKey(now)
  // Once the season is over, nothing steps back any more.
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
        <Key>{text("tournaments.youPlay")}</Key>
        <Key off>{text("tournaments.youDoNot")}</Key>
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
        const when = past.includes(month) ? "past" : month.key === thisMonth ? "now" : "ahead"
        return (
          <section
            key={month.key}
            className={cn("flex gap-2 lg:gap-4", when === "past" && !pastOpen && "max-md:hidden", when === "now" && "py-2")}
            aria-label={`${month.name}, ${text("season.tournaments", { count: countOf(month.list) })}`}
          >
            <p className="w-11 shrink-0 pt-2.5 lg:w-12 lg:pt-3" aria-hidden="true">
              {/* As big as its column allows: "janv" is longer than "May". */}
              <span className={cn("block whitespace-nowrap", when === "now" ? "type-name" : "type-label")} style={{ "--fit": `${(2.75 * 17) / widthOf(month.short)}rem` } as CSSProperties}>
                {month.short}
              </span>
              <span className="type-text block">{countOf(month.list)}</span>
              <span className="mt-1.5 block h-1 w-5 rounded-full" style={{ backgroundColor: bright(month.court) }} />
            </p>
            <div ref={i === months.length - 1 ? measure : undefined} className="grid min-w-0 flex-1 grid-cols-1 gap-1.5">
              {linesOf(month.list, room, least).map((line) => {
                const widths = widthsOf(line, room, least)
                return (
                  <div key={line[0].id} className="flex gap-1.5">
                    {line.map((t, i) => (
                      <Tile key={t.id} t={t} width={widths[i]} wide={wide} when={when} />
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
    <span className={cn("tile size-4 corner-5", off && "card-off")} />
    {children}
  </span>
)

/** `wide`: there is room for more. */
function Tile({ t, width, wide, when }: { t: SeasonTournament; width: number; wide: boolean; when: "past" | "now" | "ahead" }) {
  const on = isOn(t)
  const stadium = isSlam(t) || (wide && isMasters(t))
  const mine = t.joined
  return (
    <Link
      to={pathOf(t)}
      aria-label={spoken(t)}
      className={cn(
        "tile press flex min-h-[58px] flex-wrap items-center justify-between gap-x-2 corner-13 px-2.5 py-1.5 lg:min-h-[66px] lg:px-3",
        !mine && "card-off",
        !mine && when === "now" && "[--edge:rgb(255_255_255/0.4)]",
        mine && when === "past" && "card-out",
        on && "rim-ball",
        stadium && "flex-nowrap",
      )}
      style={{ ...(mine && cardOf(t)), width }}
    >
      {/* On more lines only with very large text, or without the site's narrow font. A stadium takes the room that is left. */}
      <span className={cn("max-w-full min-w-0 wrap-anywhere", stadium && "shrink-0")}>
        <span className="type-label block">{t.place}</span>
        <Badge category={t.category} short className="mt-1 py-0.5" />
        <Mark t={t} className="ml-1.5" />
        {on && !wide && <Dot className="ml-2 inline-block align-[-3px]" />}
      </span>
      {on && wide && <OnNow />}
      {stadium && <Arena t={t} crowd={crowdOf(t)} px={[130, 150]} className={cn("-my-3 -mr-2 shrink", isSlam(t) ? "w-[130px] max-lg:-my-4 lg:w-[150px]" : "w-[100px]")} />}
    </Link>
  )
}
