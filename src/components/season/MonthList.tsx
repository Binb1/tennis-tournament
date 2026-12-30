import { ChevronDown } from "lucide-react"
import type { MouseEvent, ReactNode } from "react"
import { flushSync } from "react-dom"
import { Link } from "react-router-dom"

import { ErrorBox } from "@/components/court/AppShell"
import { SMALL } from "@/components/season/arena"
import { JoinButton, type Joining } from "@/components/season/Join"
import { Arena, Badge, LevelCount, Mark, Name, OnNow } from "@/components/season/Parts"
import { countCategories, countOf, crowdOf, isOn, isSlam, mineIn, monthKey, monthsOf, pathOf, pointsText, shortMonth, slab, spoken, type Month, type SeasonTournament } from "@/components/season/season"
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
  const fold = (month: Month) => ({ open: opened === month.key, onToggle: (e: MouseEvent) => toggle(e, month.key) })
  const lines = (month: Month) => (
    <ul className="@container divide-y divide-chalk/15 border-t border-chalk/15 has-[>[data-on]:first-child]:border-transparent">
      {month.list.map((t) => (
        <Line key={t.id} t={t} joining={joining} />
      ))}
    </ul>
  )

  return (
    <div className="[overflow-anchor:none]">
      {current && (
        <section className="glass corner-22 px-3 pt-5 pb-1.5 min-[375px]:px-4 lg:px-6" style={slab(current.court)}>
          <div className="flex flex-wrap items-baseline gap-x-3 pb-3">
            <h3 className="type-title">{current.name}</h3>
            <MonthFacts month={current} />
          </div>
          {lines(current)}
        </section>
      )}
      <ol className="mt-4 space-y-3 empty:hidden">
        {ahead.map((month) => (
          <li key={month.key} className={cn("glass corner-22", !fold(month).open && "press")} style={slab(month.court)}>
            <Fold {...fold(month)} className="px-4 pt-3 pb-3.5 lg:px-6 [&>svg]:top-4" inside={<div className="px-3 pb-1.5 min-[375px]:px-4 lg:px-6">{lines(month)}</div>}>
              <span className="flex flex-wrap items-baseline gap-x-3 pr-7">
                <span className="type-name">{month.name}</span>
                <MonthFacts month={month} />
              </span>
              <span className="mt-2.5 flex flex-wrap gap-1.5">
                {countCategories(month.list).map((c) => (
                  <LevelCount key={c.id} category={c.id} count={c.count} />
                ))}
              </span>
            </Fold>
          </li>
        ))}
      </ol>
      {past.length > 0 && (
        <>
          <h3 className={cn("type-text mb-2.5", current && "mt-8")}>{text("tournaments.alreadyPlayed")}</h3>
          <ol className="tile glass-off corner-22 divide-y divide-chalk/15">
            {past.map((month) => (
              <li key={month.key}>
                <Fold {...fold(month)} className="px-4 py-3 lg:px-6" inside={<div className="px-3 pb-1.5 min-[375px]:px-4 lg:px-6">{lines(month)}</div>}>
                  <span className="type-text flex flex-wrap justify-between gap-x-3 pr-7">
                    <span className="block first-letter:uppercase">{month.name}</span>
                    <span>{mineIn(month.list)}</span>
                  </span>
                </Fold>
              </li>
            ))}
          </ol>
        </>
      )}
    </div>
  )
}

/** "7 tournaments", then what I have in it. */
const MonthFacts = ({ month: { list } }: { month: Month }) => (
  <>
    <span className="type-text">{text("season.tournaments", { count: countOf(list) })}</span>
    <span className="type-text ml-auto">{mineIn(list)}</span>
  </>
)

/** A row that opens: what it says, a chevron, and what is `inside`. */
function Fold({ open, onToggle, className, inside, children }: { open: boolean; onToggle: (e: MouseEvent) => void; className: string; inside: ReactNode; children: ReactNode }) {
  return (
    <>
      <button className={cn("corner-22 relative block w-full text-left", className)} aria-expanded={open} onClick={onToggle}>
        {children}
        <ChevronDown className={cn("absolute top-3 right-4 size-5 transition-transform lg:right-6", open && "rotate-180")} strokeWidth={2.5} aria-hidden="true" />
      </button>
      {open && <div className="animate-arrive">{inside}</div>}
    </>
  )
}

/**
 * The day, the official name (over it, "On now"), its level and where I stand in it. At the right its stadium, before it the
 * button to join (with very large text there is no room for the stadium, as in the app). Every line has the same height; only
 * a Grand Slam has more, for a bigger stadium, on a phone above its name.
 */
function Line({ t, joining }: { t: SeasonTournament; joining: Joining }) {
  const slam = isSlam(t)
  const masters = t.category === "masters1000"
  const on = isOn(t)
  const crowd = crowdOf(t)
  const scored = t.status === "finished" && t.points !== undefined
  const join = (className: string) => t.joinable && <JoinButton t={t} joining={joining} className={cn("relative", className)} />
  return (
    <li data-on={on || undefined} className={cn("has-[+[data-on]]:border-transparent", on && "border-transparent")}>
      <div className={cn("press relative flex min-h-[116px] items-center gap-x-2.5 py-2 lg:gap-x-4", slam && "max-lg:pt-[178px] max-lg:pb-3.5 lg:min-h-[140px]")}>
        {/* What is on now is lit: a lighter ground, and an even rim of ball yellow. */}
        <Link className={cn("cover corner-16 -mx-2", on && "rim-ball inset-y-[3px] bg-chalk/9 before:rim lg:-mx-3.5")} to={pathOf(t)} aria-label={spoken(t)} />
        {slam && <Arena t={t} crowd={crowd} size={210} className="absolute top-3 left-1/2 -translate-x-1/2 lg:hidden" />}
        <p className="pointer-events-none relative w-9 shrink-0 text-center lg:w-10">
          <span className="type-name block [--size:2rem]">{t.start?.getDate() ?? "–"}</span>
          <span className="block font-sans text-[0.8125rem] leading-4 font-semibold uppercase [font-stretch:88%]">{t.start && shortMonth(t.start)}</span>
        </p>
        <div className="pointer-events-none relative min-w-0 flex-1">
          {on && <OnNow className="mb-1" />}
          <Name className={cn("type-name", !slam && "max-lg:[--size:1.375rem]")}>{t.name}</Name>
          <p className="type-text mt-1.5 flex flex-wrap items-center gap-x-2 gap-y-2.5">
            {/* Short on a phone, the long one sooner than the others: to leave room for what follows. */}
            <Badge category={t.category} className={masters ? "max-[479px]:hidden" : "max-[359px]:hidden"} />
            <Badge category={t.category} short className={masters ? "min-[480px]:hidden" : "min-[360px]:hidden"} />
            <Mark t={t} />
            {/* A phone has room for one word, or for the points once it is over. */}
            {(!t.joinable || on) && <span className="max-lg:hidden">{[t.state, scored && pointsText(t.points!)].filter(Boolean).join(" · ")}</span>}
            {!t.joinable && <span className="lg:hidden">{scored ? pointsText(t.points!) : t.out ? text("tournaments.stateOut") : t.state}</span>}
            {/* As low as the badge, as easy to tap as the others. */}
            {join("pointer-events-auto -my-1 min-h-7 px-3 py-0 after:absolute after:-inset-2 lg:hidden")}
          </p>
        </div>
        {join("mr-4 max-lg:hidden")}
        <span className={cn("relative h-20 w-[78px] shrink-0 min-[360px]:w-[104px] @max-[14rem]:hidden", slam && "max-lg:hidden lg:w-[142px]")}>
          <Arena t={t} crowd={crowd} size={slam ? { w: 142, h: 112 } : SMALL} leans className="absolute top-1/2 right-0 origin-right -translate-y-1/2 max-[359px]:scale-75" />
        </span>
      </div>
      {joining.failed?.id === t.id && <div className="pb-3"><ErrorBox message={joining.failed.message} /></div>}
    </li>
  )
}
