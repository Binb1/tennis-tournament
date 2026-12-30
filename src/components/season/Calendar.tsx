import { useEffect, useRef, useState } from "react"

import { Arena, Badge, Ball } from "@/components/season/Parts"
import { slab, datesOf, isSlam, monthsOf, type SeasonTournament } from "@/components/season/season"
import { stateOf, TEXT } from "@/components/season/texts"
import type { Category } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** How wide a tile wants to be: bigger tournaments get more of their line. */
const GROW: Record<Category, number> = { atp250: 3, atp500: 4, masters1000: 6, grand_slam: 8 }

/** The least width of a tile, in px: its name is always whole. */
const least = (t: SeasonTournament) => (isSlam(t) ? Math.max(112, t.name.length * 9 + 20) + 78 : Math.max(62, t.name.length * 9 + 22))

/** Cuts a month in as few lines as it needs, as even as they can be. `room`: the width of a line. */
function linesOf(list: SeasonTournament[], room: number) {
  const cut = (most: number) => {
    const lines: SeasonTournament[][] = [[]]
    let used = 0
    for (const t of list) {
      if (used && used + least(t) > most) {
        lines.push([])
        used = 0
      }
      lines[lines.length - 1].push(t)
      used += least(t) + 8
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

/** The whole year on one wall, one row per month. Full colour: I play. Clear glass: I do not. */
export function Calendar({ all, today, nowId, onOpen }: { all: SeasonTournament[]; today: string; nowId?: string; onOpen: (id: string) => void }) {
  const wall = useRef<HTMLDivElement>(null)
  const [room, setRoom] = useState(300)
  useEffect(() => {
    const observer = new ResizeObserver(([entry]) => setRoom(entry.contentRect.width))
    observer.observe(wall.current!)
    return () => observer.disconnect()
  }, [])
  return (
    <div className="animate-arrive space-y-2.5 lg:space-y-3">
      <p className="type-text flex flex-wrap items-center gap-x-5 gap-y-1 pb-1">
        <Key>{TEXT.youPlay}</Key>
        <Key clear>{TEXT.youDoNot}</Key>
        {nowId && (
          <span className="flex items-center gap-2">
            <Ball />
            {TEXT.now}
          </span>
        )}
      </p>
      {monthsOf(all).map((month, i) => (
        <section key={month.key} className="flex gap-2 lg:gap-5" aria-label={`${month.name}, ${TEXT.tournaments(month.list.length)}`}>
          <p className="w-9 shrink-0 pt-2.5 lg:w-12 lg:pt-3" aria-hidden="true">
            <span className="type-label block">{month.name.slice(0, 3)}</span>
            <span className="type-text block">{month.list.length}</span>
          </p>
          <div ref={i ? undefined : wall} className="grid min-w-0 flex-1 grid-cols-1 gap-1.5 lg:gap-2">
            {linesOf(month.list, room).map((line) => (
              <div key={line[0].id} className="flex gap-1.5 lg:gap-2">
                {line.map((t) => (
                  <Tile key={t.id} t={t} now={t.id === nowId} label={`${t.name}, ${datesOf(t)}, ${stateOf(t, today, t.id === nowId)}`} onOpen={onOpen} />
                ))}
                {/* A line with little on it ends early, rather than stretch its tiles. */}
                {!line.some(isSlam) && line.reduce((sum, t) => sum + least(t), 0) < room * 0.4 && <span style={{ flexGrow: 6 }} />}
              </div>
            ))}
          </div>
        </section>
      ))}
    </div>
  )
}

const Key = ({ clear = false, children }: { clear?: boolean; children: string }) => (
  <span className="flex items-center gap-2">
    <span className={cn("tile size-4 rounded-[5px]", clear && "tile-clear")} style={slab("clay")} />
    {children}
  </span>
)

function Tile({ t, now, label, onOpen }: { t: SeasonTournament; now: boolean; label: string; onOpen: (id: string) => void }) {
  const mine = t.joined || t.points !== undefined
  return (
    <button
      data-id={t.id}
      aria-label={label}
      onClick={() => onOpen(t.id)}
      className={cn(
        "tile press flex min-w-0 min-h-[58px] items-center justify-between gap-2 rounded-[13px] px-2.5 text-left whitespace-nowrap lg:min-h-[66px] lg:px-3.5",
        !mine && "tile-clear",
        now && "tile-now",
      )}
      style={{ ...slab(t.court), flex: `${GROW[t.category]} 1 auto` }}
    >
      {/* Cut only without the site's narrow font: a line never leaves the screen. */}
      <span className="min-w-0">
        <span className="type-label block truncate">{t.name}</span>
        <Badge category={t.category} short className="mt-1 py-0.5" />
      </span>
      {now && <Ball className="size-5 shrink-0" />}
      {isSlam(t) && <Arena t={t} big width={84} className="-my-3 -mr-1 shrink-0" />}
    </button>
  )
}
