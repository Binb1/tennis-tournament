import { ChevronDown } from "lucide-react"
import type { MouseEvent } from "react"
import { flushSync } from "react-dom"
import { Link } from "react-router-dom"

import { ErrorBox } from "@/components/court/AppShell"
import { JoinButton, type Joining } from "@/components/season/Join"
import { Arena, Badge, LevelCount, MonthCourt, Name, OnNow } from "@/components/season/Parts"
import { cardOf, countCategories, crowdOf, entriesText, isMasters, isOn, isOver, isSlam, isThisWeek, mineIn, monthKey, monthsOf, pathOf, pointsText, shortMonth, spoken, whenWords, type Month, type SeasonTournament } from "@/components/season/season"
import { t as text } from "@/lib/i18n"
import { cn } from "@/lib/utils"

type Props = {
  all: SeasonTournament[]
  now: number
  /** The month I opened beside the current one, "2027-06". */
  month: string | null
  onMonth: (month: string | null) => void
  joining: Joining
}

/** The year from where we are: this month, open; then the months to come; then the past ones. */
export function MonthList({ all, now, month: opened, onMonth, joining }: Props) {
  const months = monthsOf(all, now)
  // With nothing this month, the next one that has tournaments. None once the season is over.
  const current = months.find((m) => m.key >= monthKey(now))
  const ahead = months.filter((m) => current && m.key > current.key)
  const past = months.filter((m) => !current || m.key < current.key)

  // The other open month closes: the one under the finger must not move.
  function toggle(e: MouseEvent, key: string) {
    const row = e.currentTarget
    const before = row.getBoundingClientRect().top
    flushSync(() => onMonth(opened === key ? null : key))
    scrollBy({ top: row.getBoundingClientRect().top - before, behavior: "instant" })
  }
  const cards = ({ list }: Month) => {
    const whole = wholeLines(list, now)
    return (
      <ul className="grid gap-3 lg:grid-cols-2">
        {list.map((t) => (
          <Card key={t.id} t={t} now={now} joining={joining} whole={whole.has(t)} />
        ))}
      </ul>
    )
  }
  /** Months closed, one line each, in the colour of the court most of it is played on; the past ones only have a mark of it. */
  const folded = (list: Month[], over = false) => (
    <ol className="grid gap-2">
      {list.map((month) => {
        const open = opened === month.key
        return (
          <li key={month.key}>
            <button
              className="card flex min-h-14 w-full items-center gap-x-3 px-4 py-3 text-left lg:px-6"
              style={over ? undefined : cardOf({ ground: month.court })}
              aria-expanded={open}
              onClick={(e) => toggle(e, month.key)}
            >
              {over && <MonthCourt court={month.court} className="max-lg:mt-1 max-lg:self-start" />}
              <span className="flex min-w-0 flex-1 flex-wrap items-center gap-x-3 gap-y-2">
                <span className="type-head first-letter:uppercase lg:w-36">{month.name}</span>
                <span className="flex flex-wrap gap-1.5 max-lg:order-1 max-lg:w-full">
                  {countCategories(month.list).map((c) => (
                    <LevelCount key={c.id} category={c.id} count={c.count} />
                  ))}
                </span>
                <span className="type-text ml-auto text-right">{mineIn(month.list)}</span>
              </span>
              <ChevronDown className={cn("size-5 shrink-0 transition-transform", open && "rotate-180")} aria-hidden="true" />
            </button>
            {open && <div className="animate-arrive py-3">{cards(month)}</div>}
          </li>
        )
      })}
    </ol>
  )

  return (
    <div className="space-y-7 lg:space-y-10 [overflow-anchor:none]">
      {current && (
        <section>
          <div className="mb-3 flex flex-wrap items-baseline gap-x-3">
            <h3 className="type-title">{current.name}</h3>
            <span className="type-text">{text("season.tournaments", { count: current.list.length })}</span>
            <span className="type-text ml-auto">{mineIn(current.list)}</span>
          </div>
          {cards(current)}
        </section>
      )}
      {ahead.length > 0 && folded(ahead)}
      {past.length > 0 && (
        <section>
          <h3 className="type-head mb-3">{text("tournaments.alreadyPlayed")}</h3>
          {folded(past, true)}
        </section>
      )}
    </div>
  )
}

/** The Grand Slams until they are over, and the Masters 1000 of the moment. */
const isBig = (t: SeasonTournament, now: number) => !isOver(t) && (isSlam(t) || (isMasters(t) && isThisWeek(t, now)))

/** On a computer there are two cards on a line. Alone on theirs: the big ones, and those with nothing left to put beside them. */
function wholeLines(list: SeasonTournament[], now: number) {
  const whole = new Set<SeasonTournament>()
  let alone: SeasonTournament | undefined
  for (const t of list) {
    if (isBig(t, now)) {
      whole.add(t)
      if (alone) whole.add(alone)
      alone = undefined
    } else alone = alone ? undefined : t
  }
  if (alone) whole.add(alone)
  return whole
}

/**
 * A tournament, on the colour of its court: the day, the official name (over it, "On now"), its level and where I stand in it; at
 * the right its stadium (with very large text there is no room for it, as in the app). A Grand Slam, or the Masters 1000 of the
 * moment, has a big stadium, over the edge of its card. What is over is a calm card, with no colour.
 */
function Card({ t, now, joining, whole }: { t: SeasonTournament; now: number; joining: Joining; whole: boolean }) {
  const slam = isSlam(t)
  const over = isOver(t)
  const masters = isMasters(t) && !over
  const big = isBig(t, now)
  const on = isOn(t)
  const crowd = crowdOf(t)
  const when = t.start && !on && !over ? whenWords(t.start, now) : undefined
  const state = t.joined || over ? t.state : undefined
  const facts = (t.joinable && on ? [entriesText(t)] : [state ?? (when ? "" : t.state), when, entriesText(t)]).filter(Boolean).join(" · ")
  return (
    <li className={cn("@container flex flex-col", big && "mt-14 lg:my-10 lg:last:mb-2", whole && "lg:col-span-2")}>
      <div
        className={cn("card press flex min-h-[104px] flex-1 items-center gap-x-3 px-3 py-3 lg:px-4", big && "max-lg:flex-wrap lg:px-6", on && "rim-ball")}
        style={over ? undefined : cardOf(t)}
      >
        <Link className="cover" to={pathOf(t)} aria-label={spoken(t)} />
        <p className="pointer-events-none relative w-11 shrink-0 text-center">
          <span className="type-name block [--size:2rem]">{t.start?.getDate() ?? "–"}</span>
          <span className="block text-[0.875rem] leading-4 font-semibold uppercase">{t.start && shortMonth(t.start)}</span>
        </p>
        <div className="pointer-events-none relative min-w-0 flex-1">
          {on && <OnNow className="mb-1.5" />}
          <Name className={cn("type-name", big ? "[--size:2.125rem] lg:[--size:2.5rem]" : "[--size:1.5rem]")}>{t.name}</Name>
          <p className="type-text mt-1.5 flex flex-wrap items-center gap-x-2 gap-y-1.5">
            <Badge category={t.category} short />
            {over && t.points !== undefined && <span className="font-bold">{pointsText(t.points)}</span>}
            <span className="first-letter:uppercase">{facts}</span>
            {t.joinable && <JoinButton t={t} joining={joining} className="capsule pointer-events-auto after:absolute after:-inset-2.5" />}
          </p>
        </div>
        {big ? (
          <span className="pointer-events-none max-lg:order-first max-lg:w-full">
            <Arena t={t} crowd={crowd} px={[360, 460]} alive={!over} className={cn("-mx-2 -mt-[4.5rem] -mb-1 md:mx-auto md:max-w-[520px] lg:-my-16", slam ? "lg:w-[460px]" : "lg:w-[400px]")} />
          </span>
        ) : (
          <Arena t={t} crowd={crowd} px={[160, 220]} leans alive={!over} className={cn("-my-4 -mr-1.5 lg:max-w-none @max-[14rem]:hidden", masters ? "w-[36vw] max-w-[180px] lg:-my-7 lg:w-[200px]" : "w-[30vw] max-w-[140px] lg:w-[150px]")} />
        )}
      </div>
      {joining.failed?.id === t.id && <div className="mt-2"><ErrorBox message={joining.failed.message} /></div>}
    </li>
  )
}
