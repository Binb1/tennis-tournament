import type { ReactNode } from "react"

import { Ball, Block } from "@/components/season/Parts"
import { COURTS, type Court } from "@/components/season/places"
import { bright, isOver, isSlam, monthKey, pointsText, shortMonth, type SeasonTournament } from "@/components/season/season"
import { t as text } from "@/lib/i18n"
import { rankOrdinal } from "@/lib/season"
import { cn } from "@/lib/utils"

/** `rank`: none before the season. `rival`: number 1; or the next one, when I am number 1. */
export type Standing = { points: number; rank?: number; players: number; rival?: { name: string; points: number } }

/** Too short a season for a line, with less. */
const LEAST = 5

/** `years`: the choice of the season, when there are several. Without `me`: my points could not be loaded. */
export function MySeason({ all, year, now, me, years }: { all: SeasonTournament[]; year: number; now: number; me?: Standing; years: ReactNode }) {
  const list = all.filter((t) => t.start)
  const played = list.filter(isOver).length
  if (!years && list.length < (me ? 1 : LEAST)) return null
  const progress = played ? text("tournaments.seasonPlayed", { count: played, total: list.length }) : list.length ? text("tournaments.toPlay", { count: list.length }) : ""
  return (
    <Block title={text("tournaments.yourSeason")} aside={years}>
      <div className="card @container p-4 lg:px-6">
        {me && (
          <div className="mb-1 flex flex-wrap items-baseline justify-between gap-x-3">
            <p className="type-name @max-[17rem]:[--size:1.375rem]">{pointsText(me.points)}</p>
            {!me.rank && <p className="type-text ml-auto">{text("tournament.entries", { count: me.players })}</p>}
            {me.rank && (
              <p className="ml-auto flex flex-wrap items-baseline justify-end gap-x-1.5">
                <span className="type-name @max-[17rem]:[--size:1.375rem]">{rankOrdinal(me.rank)}</span>{" "}
                <span className="type-text">{text("season.outOf", { count: me.players })}</span>
              </p>
            )}
          </div>
        )}
        <div className="type-text flex flex-wrap items-baseline justify-between gap-x-3">
          <p>{progress}</p>
          {me?.rank && me.rival && <p className="ml-auto text-right">{gapText(me.points - me.rival.points, me.rival.name)}</p>}
        </div>
        {list.length >= LEAST && <SeasonLine list={list} now={now} label={`${text("season.title", { year })}, ${progress}`} />}
      </div>
    </Block>
  )
}

const gapText = (gap: number, name: string) =>
  gap ? text(gap < 0 ? "tournaments.behind" : "tournaments.ahead", { count: Math.abs(gap), name }) : text("tournaments.level", { name })

/**
 * The whole season on one line, by date: thick and solid up to the ball, which is today; then thin and pale, the line to come.
 * Its colours are the courts of each part of the year, its gold marks the start of the Grand Slams.
 */
function SeasonLine({ list, now, label }: { list: SeasonTournament[]; now: number; label: string }) {
  const starts = list.map((t) => t.start!.getTime())
  const first = Math.min(...starts)
  // The day a tournament ends is not known: the last one lasts a week.
  const last = Math.max(...starts) + 7 * 24 * 3600e3
  /** Where a moment is on the line, in %. */
  const at = (ms: number) => Math.min(100, Math.max(0, ((ms - first) / (last - first)) * 100))
  const today = at(now)

  // Each part of the year goes from its first tournament to the first one of the next part.
  const parts = COURTS.flatMap((court) => {
    const days = list.filter((t) => t.court === court).map((t) => t.start!.getTime())
    return days.length ? [{ court, from: at(Math.min(...days)) }] : []
  }).sort((a, b) => a.from - b.from)
  // A hair of nothing between two parts.
  const line = (color: (court: Court) => string) =>
    `linear-gradient(90deg, ${parts.map(({ court, from }, i) => `${color(court)} ${from}% calc(${parts[i + 1]?.from ?? 102}% - 2px), transparent 0 ${parts[i + 1]?.from ?? 102}%`).join(", ")})`

  const months: { date: Date; middle: number }[] = []
  for (let date = new Date(new Date(first).setDate(1)); date.getTime() < last; date = new Date(date.getFullYear(), date.getMonth() + 1, 1)) {
    months.push({ date, middle: (at(date.getTime()) + at(new Date(date.getFullYear(), date.getMonth() + 1, 1).getTime())) / 2 })
  }

  return (
    <>
      <div role="img" aria-label={label} className="relative mt-4 h-6">
        <span className="absolute inset-x-0 top-[10px] h-1 opacity-85" style={{ background: line((court) => `oklch(from var(--court-${court}) 0.8 calc(c * 0.72) h)`), clipPath: `inset(0 0 0 ${today}% round 2px)` }} />
        <span className="absolute inset-x-0 top-[7px] h-2.5" style={{ background: line(bright), clipPath: `inset(0 ${100 - today}% 0 0 round 5px)` }} />
        {list.filter(isSlam).map((t) => (
          <span key={t.id} className="absolute top-[3px] h-[18px] w-1 -translate-x-1/2 rounded-full bg-slam shadow-[0_0_0_1.5px_var(--tone)]" style={{ left: `${at(t.start!.getTime())}%` }} />
        ))}
        <span className="absolute top-0 -translate-x-1/2" style={{ left: `${today}%` }}>
          <Ball className="size-6" />
        </span>
      </div>
      {/* One letter each on a phone; in Chinese, the number of the month. */}
      <p aria-hidden="true" className="type-text relative mt-1 h-5">
        {months.map(({ date, middle }) => {
          const name = shortMonth(date)
          const letter = /^(\d+|.)/.exec(name)![0]
          return (
            <span key={middle} className={cn("absolute -translate-x-1/2 whitespace-nowrap", monthKey(date.getTime()) === monthKey(now) ? "font-bold" : "opacity-75")} style={{ left: `${middle}%` }}>
              <span className="uppercase">{letter}</span>
              <span className="@max-md:hidden">{name.slice(letter.length)}</span>
            </span>
          )
        })}
      </p>
    </>
  )
}
