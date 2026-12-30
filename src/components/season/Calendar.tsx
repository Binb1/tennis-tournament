import { useEffect, useRef, useState } from "react"

import { Arena, Badge, Ball } from "@/components/season/Parts"
import { bright, slab, datesOf, isSlam, monthsOf, type Run, type SeasonTournament } from "@/components/season/season"
import { stateOf, TEXT } from "@/components/season/texts"
import { categoryOf, type Category } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** How wide a tile wants to be: bigger tournaments get more of their line. */
const GROW: Record<Category, number> = { atp250: 3, atp500: 4, masters1000: 6, grand_slam: 8 }

/** The least width of a tile, in px at the normal text size: its name is on one line, beside its stadium or the ball. */
const leastOf = (t: SeasonTournament, now: boolean) => Math.max(isSlam(t) ? 112 : 62, t.name.length * 9 + 22) + (isSlam(t) ? 78 : 0) + (now ? 28 : 0)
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

/** The whole year on one wall, one row per month. Full colour: I play. Clear glass: I do not. */
export function Calendar({ all, today, run, onOpen }: { all: SeasonTournament[]; today: string; run?: Run; onOpen: (id: string) => void }) {
  const nowId = run && run.moment !== "out" ? run.id : undefined
  const wall = useRef<HTMLDivElement>(null)
  // The room for a line, and how much bigger than normal the reader wants the text.
  const [{ room, zoom }, setSize] = useState({ room: 300, zoom: 1 })
  const least: Least = (t) => Math.min(room, Math.round(leastOf(t, t.id === nowId) * zoom))
  useEffect(() => {
    const observer = new ResizeObserver(([entry]) => setSize({ room: Math.floor(entry.contentRect.width), zoom: parseFloat(getComputedStyle(document.documentElement).fontSize) / 16 }))
    observer.observe(wall.current!)
    return () => observer.disconnect()
  }, [])
  return (
    <div className="animate-arrive space-y-2.5 lg:space-y-3">
      <p className="type-text flex flex-wrap items-center gap-x-5 gap-y-1 pb-1 lg:pl-6">
        <Key>{TEXT.youPlay}</Key>
        <Key off>{TEXT.youDoNot}</Key>
        {nowId && (
          <span className="flex items-center gap-2">
            <Ball />
            {TEXT.now}
          </span>
        )}
      </p>
      {monthsOf(all).map((month, i) => (
        <section key={month.key} className="flex gap-2 lg:gap-5 lg:pl-6" aria-label={`${month.name}, ${TEXT.tournaments(month.list.length)}`}>
          <p className="w-9 shrink-0 pt-2.5 lg:w-12 lg:pt-3" aria-hidden="true">
            <span className="type-label block">{month.name.slice(0, 3)}</span>
            <span className="type-text block">{month.list.length}</span>
            <span className="mt-1.5 block h-1 w-5 rounded-full" style={{ backgroundColor: bright(month.court) }} />
          </p>
          <div ref={i ? undefined : wall} className="grid min-w-0 flex-1 grid-cols-1 gap-1.5">
            {linesOf(month.list, room, least).map((line) => {
              const widths = widthsOf(line, room, least)
              return (
                <div key={line[0].id} className="flex gap-1.5">
                  {line.map((t, i) => (
                    <Tile key={t.id} t={t} width={widths[i]} now={t.id === nowId} label={`${t.name}, ${categoryOf(t.category).label}, ${datesOf(t)}, ${stateOf(t, today, run)}`} onOpen={onOpen} />
                  ))}
                </div>
              )
            })}
          </div>
        </section>
      ))}
    </div>
  )
}

const Key = ({ off = false, children }: { off?: boolean; children: string }) => (
  <span className="flex items-center gap-2">
    <span className={cn("tile size-4 rounded-[5px]", off && "glass-off")} style={off ? undefined : slab("clay")} />
    {children}
  </span>
)

function Tile({ t, width, now, label, onOpen }: { t: SeasonTournament; width: number; now: boolean; label: string; onOpen: (id: string) => void }) {
  const mine = t.joined || t.points !== undefined
  return (
    <button
      data-id={t.id}
      aria-label={label}
      onClick={() => onOpen(t.id)}
      className={cn(
        "tile press flex min-h-[58px] flex-wrap items-center justify-between gap-x-2 rounded-[13px] px-2.5 py-1.5 text-left lg:min-h-[66px] lg:px-3",
        !mine && "glass-off",
        now && "tile-now",
      )}
      style={{ ...(mine && slab(t.court)), width }}
    >
      {/* On more lines only with very large text, or without the site's narrow font. */}
      <span className="min-w-0 wrap-anywhere">
        <span className="type-label block">{t.name}</span>
        <Badge category={t.category} short className="mt-1 py-0.5" />
      </span>
      {now && <Ball className="size-5 shrink-0" />}
      {isSlam(t) && <Arena t={t} big width={84} className="-my-3 -mr-1 shrink-0" />}
    </button>
  )
}
