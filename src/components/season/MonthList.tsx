import { ChevronDown } from "lucide-react"
import type { MouseEvent } from "react"
import { flushSync } from "react-dom"

import { Arena, Badge, BadgeCount, Ball } from "@/components/season/Parts"
import { slab, countCategories, dayOf, isPast, isSlam, monthsOf, shortMonth, sumPoints, type Month, type Run, type SeasonTournament } from "@/components/season/season"
import { stateOf, TEXT } from "@/components/season/texts"
import { cn } from "@/lib/utils"

type Props = {
  all: SeasonTournament[]
  today: string
  /** The tournament being played. */
  run?: Run
  /** The month that is open, "2027-05". */
  month: string | null
  onMonth: (month: string | null) => void
  onOpen: (id: string) => void
  onJoin: (id: string) => void
}

/** The year, month by month. A month always says what it holds; one at a time is open, its tournaments under it. */
export function MonthList(props: Props) {
  const thisMonth = props.today.slice(0, 7)
  // The month above closes: the one under the finger must not move.
  function toggle(e: MouseEvent, key: string) {
    const row = e.currentTarget
    const before = row.getBoundingClientRect().top
    flushSync(() => props.onMonth(props.month === key ? null : key))
    scrollBy({ top: row.getBoundingClientRect().top - before, behavior: "instant" })
  }
  return (
    <ol className="space-y-3 [overflow-anchor:none]">
      {monthsOf(props.all).map((month) => (
        <li key={month.key}>
          <MonthRow month={month} current={month.key === thisMonth} open={props.month === month.key} onToggle={(e) => toggle(e, month.key)} />
          {props.month === month.key && <Tournaments list={month.list} {...props} />}
        </li>
      ))}
    </ol>
  )
}

function MonthRow({ month, current, open, onToggle }: { month: Month; current: boolean; open: boolean; onToggle: (e: MouseEvent) => void }) {
  const { list, court, name } = month
  const played = list.some((t) => t.points !== undefined)
  const joined = list.filter((t) => t.joined).length
  return (
    // Open, it is the title of what is under it, on the court itself.
    <button
      className={cn("press relative block w-full rounded-[22px] px-4 py-3.5 text-left whitespace-nowrap lg:flex lg:items-center lg:gap-6 lg:px-6", open ? "pt-7 lg:pt-8" : "glass")}
      style={slab(court)}
      aria-expanded={open}
      onClick={onToggle}
    >
      <span className="flex flex-wrap items-center gap-x-2 pr-7 lg:contents">
        <span className="type-name flex items-center gap-2 lg:w-40">
          {name}
          {current && <Ball />}
        </span>
        <span className="type-text max-[374px]:hidden lg:w-32">{TEXT.tournaments(list.length)}</span>
        <span className="type-text ml-auto lg:order-1">{played ? TEXT.points(sumPoints(list)) : joined > 0 && TEXT.joinedCount(joined)}</span>
        <ChevronDown className={cn("absolute top-4 right-3 size-5 transition-transform lg:static lg:order-2 lg:-mr-1", open && "top-[30px] rotate-180")} strokeWidth={2.5} aria-hidden="true" />
      </span>
      <span className="mt-2.5 flex flex-wrap items-center gap-1.5 lg:mt-0">
        <span className="type-text mr-1 min-[375px]:hidden">{TEXT.tournaments(list.length)}</span>
        {countCategories(list).map((c) => (
          <BadgeCount key={c.id} category={c.id} count={c.count} />
        ))}
      </span>
    </button>
  )
}

/** One under the other on a phone; two by two on a computer, where a Grand Slam takes the whole width. */
function Tournaments({ list, ...props }: Props & { list: SeasonTournament[] }) {
  return (
    <ul className="animate-arrive mt-4 mb-10 grid grid-cols-1 gap-x-4 gap-y-5 lg:grid-cols-2">
      {list.map((t) => (
        <TournamentCard key={t.id} t={t} {...props} />
      ))}
    </ul>
  )
}

/** The day, the name, one line; then the one thing to know: my points, the stadium that waits for me, or Join. */
function TournamentCard({ t, today, run, onOpen, onJoin }: Omit<Props, "all"> & { t: SeasonTournament }) {
  const slam = isSlam(t)
  const past = isPast(t, today)
  const played = past && t.points !== undefined
  const state = stateOf(t, today, run)
  const mine = t.id === run?.id ? run : undefined
  return (
    <li
      className={cn("glass press flex flex-wrap items-center gap-x-2.5 gap-y-3 p-4 min-[375px]:gap-x-3 min-[400px]:gap-x-4 lg:px-6", slam && "mt-8 items-end pt-[164px] lg:col-span-2 lg:mt-6 lg:min-h-[168px] lg:items-center lg:p-6", past && !played && "glass-off")}
      style={past && !played ? undefined : slab(t.court)}
    >
      <button className="cover" onClick={() => onOpen(t.id)} aria-label={[t.name, state, played && TEXT.points(t.points!)].filter(Boolean).join(", ")} />
      {slam && <Arena t={t} big width={270} className="absolute -top-[36px] left-1/2 -translate-x-1/2 lg:hidden" />}
      <p className="w-10 shrink-0 text-center lg:w-11">
        <span className="type-name block">{dayOf(t.start)}</span>
        <span className="type-label block">{shortMonth(t.start)}</span>
      </p>
      <div className="pointer-events-none flex-1 basis-24">
        <div className="flex items-center gap-2">
          <h3 className={slam ? "type-title" : "type-name"}>{t.name}</h3>
          {mine && mine.moment !== "out" && <Ball />}
        </div>
        <p className="type-text mt-1.5 flex flex-wrap items-center gap-x-2 gap-y-1">
          <Badge category={t.category} short />
          {state !== TEXT.notJoined && state}
        </p>
      </div>
      {played ? (
        <p className="ml-auto shrink-0 text-right">
          <span className="type-name block">+{t.points}</span>
          <span className="type-text">{TEXT.points(t.points!).split(" ")[1]}</span>
        </p>
      ) : past ? null : t.joined ? (
        !slam && <Arena t={t} state={mine?.moment === "out" ? "out" : "day"} width={112} className="-my-7 -mr-2 ml-auto max-[374px]:-my-3 max-[374px]:w-20" />
      ) : (
        <button className="btn-glass relative ml-auto shrink-0" onClick={() => onJoin(t.id)} aria-label={TEXT.joinName(t.name)}>
          {TEXT.join}
        </button>
      )}
      {slam && <Arena t={t} big width={290} className="-my-16 hidden lg:block" />}
    </li>
  )
}
