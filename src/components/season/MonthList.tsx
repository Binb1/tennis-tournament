import { ChevronDown } from "lucide-react"
import type { MouseEvent } from "react"
import { flushSync } from "react-dom"
import { Link } from "react-router-dom"

import { ErrorBox } from "@/components/court/AppShell"
import { SMALL } from "@/components/season/arena"
import { JoinButton, type Joining } from "@/components/season/Join"
import { Arena, Badge, LevelCount, Mark, Name, OnNow } from "@/components/season/Parts"
import { cardOf, countCategories, countOf, crowdOf, isOn, isSlam, mineIn, monthKey, monthsOf, pathOf, pointsText, shortMonth, spoken, whenWords, type Month, type SeasonTournament } from "@/components/season/season"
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

/** The year from where we are: this month, open; then the months to come; then the past ones, quiet. */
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
  const cards = (month: Month) => (
    <ul className="grid gap-3 lg:grid-cols-2">
      {month.list.map((t) => (
        <Card key={t.id} t={t} now={now} joining={joining} />
      ))}
    </ul>
  )
  /** Months closed, one flat band each, in the colour of the court most of it is played on. `quiet`: only a hint of it. */
  const folded = (list: Month[], quiet = false) => (
    <ol className="corner-22 grid gap-0.5 overflow-clip">
      {list.map((month) => {
        const open = opened === month.key
        const court = `var(--court-${month.court})`
        return (
          <li key={month.key} className="bg-(--tone)">
            <button
              className="flex min-h-14 w-full items-center gap-x-3 px-4 py-3 text-left lg:px-6"
              style={{ backgroundColor: quiet ? `color-mix(in oklab, ${court} 38%, var(--tone))` : court }}
              aria-expanded={open}
              onClick={(e) => toggle(e, month.key)}
            >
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
            {open && <div className="animate-arrive p-3 lg:p-6">{cards(month)}</div>}
          </li>
        )
      })}
    </ol>
  )

  return (
    <div className="space-y-6 [overflow-anchor:none]">
      {current && (
        <section>
          <div className="mb-3 flex flex-wrap items-baseline gap-x-3">
            <h3 className="type-title">{current.name}</h3>
            <span className="type-text">{text("season.tournaments", { count: countOf(current.list) })}</span>
            <span className="type-text ml-auto">{mineIn(current.list)}</span>
          </div>
          {cards(current)}
        </section>
      )}
      {ahead.length > 0 && folded(ahead)}
      {past.length > 0 && (
        <section>
          <h3 className="type-head mb-2.5">{text("tournaments.alreadyPlayed")}</h3>
          {folded(past, true)}
        </section>
      )}
    </div>
  )
}

/**
 * A tournament, on the colour of its court: the day, the official name (over it, "On now"), its level and where I stand in it; at
 * the right its stadium (with very large text there is no room for it, as in the app). A Grand Slam has a big stadium, over the
 * edge of its card. What is over, or where I am out, has its lights down.
 */
function Card({ t, now, joining }: { t: SeasonTournament; now: number; joining: Joining }) {
  const slam = isSlam(t)
  const on = isOn(t)
  const crowd = crowdOf(t)
  const when = t.start && !on && t.status !== "finished" ? whenWords(t.start, now) : undefined
  const state = t.joined || t.status === "finished" ? t.state : undefined
  const facts = t.joinable && on ? "" : [state, t.status === "finished" && t.points !== undefined && pointsText(t.points), when].filter(Boolean).join(" · ") || t.state
  return (
    <li className={cn("@container", slam && "mt-9 lg:col-span-2 lg:my-4")}>
      <div
        className={cn("card press flex min-h-[104px] items-center gap-x-3 px-3 py-3 lg:px-4", slam && "max-lg:pt-[172px] lg:min-h-[148px] lg:px-6", crowd === "out" && "card-out", on && "rim-ball")}
        style={cardOf(t)}
      >
        <Link className="cover" to={pathOf(t)} aria-label={spoken(t)} />
        {slam && <Arena t={t} crowd={crowd} size={236} className="absolute -top-9 left-1/2 -translate-x-1/2 lg:hidden" />}
        <p className="pointer-events-none relative w-11 shrink-0 text-center">
          <span className="type-name block [--size:2rem]">{t.start?.getDate() ?? "–"}</span>
          <span className="block text-[0.875rem] leading-4 font-semibold uppercase">{t.start && shortMonth(t.start)}</span>
        </p>
        <div className="pointer-events-none relative min-w-0 flex-1">
          {on && <OnNow className="mb-1.5" />}
          <Name className={cn("type-name", slam ? "[--size:2.125rem] lg:[--size:2.5rem]" : "[--size:1.5rem]")}>{t.name}</Name>
          <p className="type-text mt-1.5 flex flex-wrap items-center gap-x-2 gap-y-1.5">
            <Badge category={t.category} short />
            <Mark t={t} />
            <span className="first-letter:uppercase">{facts}</span>
            {t.joinable && <JoinButton t={t} joining={joining} className="capsule pointer-events-auto after:absolute after:-inset-2.5" />}
          </p>
        </div>
        <span className={cn("pointer-events-none relative h-20 w-[78px] shrink-0 min-[360px]:w-[104px] @max-[14rem]:hidden", slam && "max-lg:hidden lg:w-[260px]")}>
          <Arena t={t} crowd={crowd} size={slam ? { w: 260, h: 184 } : SMALL} leans className="absolute top-1/2 right-0 origin-right -translate-y-1/2 max-[359px]:scale-75" />
        </span>
      </div>
      {joining.failed?.id === t.id && <div className="mt-2"><ErrorBox message={joining.failed.message} /></div>}
    </li>
  )
}
