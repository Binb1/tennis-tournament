import { ChevronDown } from "lucide-react"
import type { MouseEvent, ReactNode } from "react"
import { flushSync } from "react-dom"

import { SMALL } from "@/components/season/arena"
import { Arena, Badge, LevelCount, Name, OnNow } from "@/components/season/Parts"
import { crowdOf, slab, countCategories, dayOf, isOn, isSlam, monthsOf, shortMonth, sumPoints, type Month, type Run, type SeasonTournament } from "@/components/season/season"
import { stateOf, TEXT } from "@/components/season/texts"
import { cn } from "@/lib/utils"

type Props = {
  all: SeasonTournament[]
  today: string
  /** The tournament being played. */
  run?: Run
  /** The month I opened beside the current one, "2027-06". */
  month: string | null
  onMonth: (month: string | null) => void
  onOpen: (id: string) => void
  onJoin: (id: string) => void
}

/** The year from where we are: this month, open; then the months to come; then the past ones, quiet. */
export function MonthList({ all, today, month: opened, onMonth, ...line }: Props) {
  const months = monthsOf(all, today)
  // With nothing this month, the next one that has tournaments.
  const current = months.find((m) => m.key >= today.slice(0, 7))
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
  const lines = (month: Month) => <Lines list={month.list} today={today} {...line} />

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
      <ol className="mt-4 space-y-3">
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
          <h3 className="type-text mt-8 mb-2.5">{TEXT.alreadyPlayed}</h3>
          <ol className="tile glass-off corner-22 divide-y divide-chalk/15">
            {past.map((month) => (
              <li key={month.key}>
                <Fold {...fold(month)} className="px-4 py-3 lg:px-6" inside={<div className="px-3 pb-1.5 min-[375px]:px-4 lg:px-6">{lines(month)}</div>}>
                  <span className="type-text flex flex-wrap justify-between gap-x-3 pr-7">
                    {month.name}
                    <span>{TEXT.points(sumPoints(month.list))}</span>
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

/** "7 tournaments", then what I have in it: my points, or how many I joined. */
function MonthFacts({ month: { list } }: { month: Month }) {
  const joined = list.filter((t) => t.joined).length
  const played = list.some((t) => t.points !== undefined)
  return (
    <>
      <span className="type-text">{TEXT.tournaments(list.length)}</span>
      <span className="type-text ml-auto">{played ? TEXT.points(sumPoints(list)) : joined > 0 && TEXT.joinedCount(joined)}</span>
    </>
  )
}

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

/** The tournaments of a month, one per line. */
function Lines({ list, ...props }: { list: SeasonTournament[] } & Pick<Props, "today" | "run" | "onOpen" | "onJoin">) {
  return (
    <ul className="@container divide-y divide-chalk/15 border-t border-chalk/15 has-[>[data-on]:first-child]:border-transparent">
      {list.map((t) => (
        <Line key={t.id} t={t} {...props} />
      ))}
    </ul>
  )
}

/**
 * The day, the official name (over it, "On now"), its level and where I stand in it. At the right its stadium, before it the
 * button to join (with very large text there is no room for the stadium, as in the app). Every line has the same height; only
 * a Grand Slam has more, for a bigger stadium, on a phone above its name.
 */
function Line({ t, today, run, onOpen, onJoin }: { t: SeasonTournament } & Pick<Props, "today" | "run" | "onOpen" | "onJoin">) {
  const slam = isSlam(t)
  const state = stateOf(t, today, run)
  const on = isOn(t, today)
  const points = t.points !== undefined && t.id !== run?.id && TEXT.points(t.points)
  const crowd = crowdOf(t, today, run)
  const join = (className: string) =>
    state === TEXT.notJoined && (
      <button className={cn("btn-glass relative shrink-0", className)} onClick={() => onJoin(t.id)} aria-label={TEXT.joinName(t.name)}>
        {TEXT.join}
      </button>
    )
  return (
    <li data-on={on || undefined} className={cn("press relative flex min-h-[116px] items-center gap-x-2.5 py-2 lg:gap-x-4 has-[+[data-on]]:border-transparent", on && "border-transparent", slam && "max-lg:pt-[178px] max-lg:pb-3.5 lg:min-h-[140px]")}>
      {/* What is on now is lit: a lighter ground, and an even rim of ball yellow. */}
      <button className={cn("cover corner-16 -mx-2", on && "rim-ball inset-y-[3px] bg-chalk/9 before:rim lg:-mx-3.5")} onClick={() => onOpen(t.id)} aria-label={[t.name, on && TEXT.onNow, state, points].filter(Boolean).join(", ")} />
      {slam && <Arena t={t} crowd={crowd} size={210} className="absolute top-3 left-1/2 -translate-x-1/2 lg:hidden" />}
      <p className="pointer-events-none relative w-9 shrink-0 text-center lg:w-10">
        <span className="type-name block [--size:2rem]">{dayOf(t.start)}</span>
        <span className="block font-sans text-[0.8125rem] leading-4 font-semibold uppercase">{shortMonth(t.start)}</span>
      </p>
      <div className="pointer-events-none relative min-w-0 flex-1">
        {on && <OnNow className="mb-1" />}
        <Name className={cn("type-name", !slam && "max-lg:[--size:1.375rem]")}>{t.name}</Name>
        <p className="type-text mt-1.5 flex flex-wrap items-center gap-x-2 gap-y-2.5">
          {/* The longest one is short on a small phone, to leave room for the state. */}
          <Badge category={t.category} className={cn(t.category === "masters1000" && "max-[385px]:hidden")} />
          {t.category === "masters1000" && <Badge category={t.category} short className="min-[386px]:hidden" />}
          {state !== TEXT.notJoined && <span>{points || state}</span>}
          {/* As low as the badge, as easy to tap as the others. */}
          {join("pointer-events-auto -my-1 min-h-7 px-3.5 py-0 after:absolute after:-inset-2 lg:hidden")}
        </p>
      </div>
      {join("mr-4 max-lg:hidden")}
      <span className={cn("relative h-20 w-[78px] shrink-0 min-[360px]:w-[104px] @max-[14rem]:hidden", slam && "max-lg:hidden lg:w-[142px]")}>
        <Arena t={t} crowd={crowd} size={slam ? { w: 142, h: 112 } : SMALL} leans className="absolute top-1/2 right-0 origin-right -translate-y-1/2 max-[359px]:scale-75" />
      </span>
    </li>
  )
}
