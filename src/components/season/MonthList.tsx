import { ChevronDown } from "lucide-react"
import type { MouseEvent, ReactNode } from "react"
import { flushSync } from "react-dom"

import { Arena, Badge, Ball, LevelCount } from "@/components/season/Parts"
import { slab, countCategories, dayOf, isSlam, monthsOf, shortMonth, sumPoints, type Month, type Run, type SeasonTournament } from "@/components/season/season"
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
  const months = monthsOf(all)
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
        <section className="glass px-3 pt-5 pb-1.5 min-[375px]:px-4 lg:px-6 [--rim-share:70%] [--rim-top:100%]" style={slab(current.court)}>
          <div className="flex flex-wrap items-baseline gap-x-3 pb-3">
            <h3 className="type-title">{current.name}</h3>
            <MonthFacts month={current} />
          </div>
          {lines(current)}
        </section>
      )}
      <ol className="mt-4 space-y-3">
        {ahead.map((month) => (
          <li key={month.key} className={cn("glass", !fold(month).open && "press")} style={slab(month.court)}>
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
          <ol className="tile glass-off rounded-[22px] divide-y divide-chalk/15">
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
      <button className={cn("relative block w-full rounded-[22px] text-left", className)} aria-expanded={open} onClick={onToggle}>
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
    <ul className="divide-y divide-chalk/15 border-t border-chalk/15">
      {list.map((t) => (
        <Line key={t.id} t={t} {...props} />
      ))}
    </ul>
  )
}

/** The day, the name and its level; at the right, always at the same place, the one thing to know. A Grand Slam has its stadium. */
function Line({ t, today, run, onOpen, onJoin }: { t: SeasonTournament } & Pick<Props, "today" | "run" | "onOpen" | "onJoin">) {
  const slam = isSlam(t)
  const state = stateOf(t, today, run)
  const points = t.points !== undefined && t.id !== run?.id && TEXT.points(t.points)
  return (
    <li className={cn("press relative flex flex-wrap items-center gap-x-2.5 gap-y-2 py-3 min-[375px]:gap-x-3 lg:gap-x-4", slam && "pt-[188px] lg:min-h-[148px] lg:pt-3")}>
      <button className="cover -mx-2 rounded-xl" onClick={() => onOpen(t.id)} aria-label={[t.name, state, points].filter(Boolean).join(", ")} />
      {slam && <Arena t={t} big width={250} className="absolute top-3 left-1/2 -translate-x-1/2 lg:hidden" />}
      {/* Over the shadow of the stadium. */}
      <p className="pointer-events-none relative w-10 shrink-0 text-center">
        <span className="type-name block">{dayOf(t.start)}</span>
        <span className="type-label block">{shortMonth(t.start)}</span>
      </p>
      <div className={cn("pointer-events-none relative flex-1 basis-24", !slam && "lg:flex lg:items-center")}>
        <p className={cn("type-name", !slam && "lg:w-52")}>{t.name}</p>
        <Badge category={t.category} className={cn("mt-1.5", !slam && "lg:mt-0")} />
      </div>
      {slam && <Arena t={t} big width={210} className="-my-6 hidden lg:block" />}
      <div className="type-text ml-auto flex w-[4.75rem] shrink-0 items-center justify-center gap-1.5 text-center lg:w-24">
        {state === TEXT.notJoined ? (
          <button className="btn-glass relative" onClick={() => onJoin(t.id)} aria-label={TEXT.joinName(t.name)}>
            {TEXT.join}
          </button>
        ) : (
          <>
            {state === TEXT.onNow && <Ball />}
            {points || state}
          </>
        )}
      </div>
    </li>
  )
}
