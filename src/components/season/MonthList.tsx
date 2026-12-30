import { ChevronDown } from "lucide-react"
import { useState } from "react"

import { Arena, Badge, BadgeCount, Ball } from "@/components/season/Parts"
import { slab, countCategories, dayOf, isPast, isSlam, monthsOf, shortMonth, sumPoints, type Month, type SeasonTournament } from "@/components/season/season"
import { stateOf, TEXT } from "@/components/season/texts"
import { cn } from "@/lib/utils"

type Props = {
  all: SeasonTournament[]
  today: string
  /** The tournament where I am still in. */
  nowId?: string
  onOpen: (id: string) => void
  onJoin: (id: string) => void
}

/** The year, month by month. A month always says what it holds; open, its tournaments come under it. */
export function MonthList(props: Props) {
  const thisMonth = props.today.slice(0, 7)
  const [open, setOpen] = useState(() => new Set([thisMonth]))
  const toggle = (key: string) =>
    setOpen((before) => {
      const next = new Set(before)
      if (!next.delete(key)) next.add(key)
      return next
    })
  return (
    <ol className="space-y-3">
      {monthsOf(props.all).map((month) => (
        <li key={month.key}>
          <MonthRow month={month} current={month.key === thisMonth} open={open.has(month.key)} onToggle={() => toggle(month.key)} />
          {open.has(month.key) && <Tournaments list={month.list} {...props} />}
        </li>
      ))}
    </ol>
  )
}

function MonthRow({ month, current, open, onToggle }: { month: Month; current: boolean; open: boolean; onToggle: () => void }) {
  const { list, court, name } = month
  const played = list.some((t) => t.points !== undefined)
  const joined = list.filter((t) => t.joined).length
  return (
    // Open, it is the title of what is under it, on the court itself.
    <button
      className={cn("press block w-full rounded-[22px] px-4 py-3.5 text-left whitespace-nowrap lg:flex lg:items-center lg:gap-6 lg:px-6", open ? "relative pt-7 lg:pt-8" : "glass")}
      style={slab(court)}
      aria-expanded={open}
      onClick={onToggle}
    >
      <span className="flex items-center gap-x-2 lg:contents">
        <span className="type-name flex items-center gap-2 lg:w-40">
          {name}
          {current && <Ball />}
        </span>
        <span className="type-text max-[374px]:hidden lg:w-32">{TEXT.tournaments(list.length)}</span>
        <span className={cn("type-text ml-auto lg:order-1", !played && !joined && "text-chalk/80")}>{played ? TEXT.points(sumPoints(list)) : TEXT.joinedCount(joined)}</span>
        <ChevronDown className={cn("-mr-1 size-5 shrink-0 transition-transform lg:order-2", open && "rotate-180")} strokeWidth={2.5} aria-hidden="true" />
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

/** One under the other on a phone; two by two on a computer, where a Grand Slam, or one left alone, takes the whole width. */
function Tournaments({ list, ...props }: Props & { list: SeasonTournament[] }) {
  const alone = list.filter((t) => !isSlam(t)).length % 2 ? list.find((t) => !isSlam(t)) : undefined
  return (
    <ul className="animate-arrive mt-4 mb-10 grid gap-x-4 gap-y-5 lg:grid-cols-2">
      {list.map((t) => (
        <TournamentCard key={t.id} t={t} wide={isSlam(t) || t === alone} {...props} />
      ))}
    </ul>
  )
}

/** The day, the name, one line; then the one thing to know: my points, the stadium that waits for me, or Join. */
function TournamentCard({ t, wide, today, nowId, onOpen, onJoin }: Omit<Props, "all"> & { t: SeasonTournament; wide: boolean }) {
  const slam = isSlam(t)
  const past = isPast(t, today)
  const played = past && t.points !== undefined
  const line = t.id === nowId ? TEXT.playingNow : played ? t.result : past ? TEXT.skipped : t.joined ? TEXT.joined : ""
  return (
    <li
      className={cn("glass press flex items-center gap-4 p-4", wide && "lg:col-span-2", slam && "mt-10 items-end pt-[164px] lg:mt-6 lg:min-h-[168px] lg:items-center lg:p-8", past && !played && "[--slab-share:45%]")}
      style={slab(t.court)}
    >
      <button className="cover" onClick={() => onOpen(t.id)} aria-label={`${t.name}, ${stateOf(t, today, t.id === nowId)}`} />
      {slam && <Arena t={t} big width={270} className="absolute -top-9 left-1/2 -translate-x-1/2 lg:hidden" />}
      <p className="w-11 shrink-0 text-center">
        <span className="type-name block">{dayOf(t.start)}</span>
        <span className="type-label block">{shortMonth(t.start)}</span>
      </p>
      <div className="pointer-events-none min-w-0 flex-1">
        <div className="flex items-center gap-2">
          <h3 className={slam ? "type-title" : "type-name"}>{t.name}</h3>
          {t.id === nowId && <Ball />}
        </div>
        <p className="type-text mt-1.5 flex flex-wrap items-center gap-x-2 gap-y-1">
          <Badge category={t.category} short />
          {line}
        </p>
      </div>
      {played ? (
        <p className="shrink-0 text-right">
          <span className="type-name block">+{t.points}</span>
          <span className="type-text">{TEXT.points(t.points!).split(" ")[1]}</span>
        </p>
      ) : past ? null : t.joined ? (
        !slam && <Arena t={t} width={112} className="-my-7 -mr-2" />
      ) : (
        <button className="btn-glass relative shrink-0" onClick={() => onJoin(t.id)} aria-label={TEXT.joinName(t.name)}>
          {TEXT.join}
        </button>
      )}
      {slam && <Arena t={t} big width={290} className="-my-16 hidden lg:block" />}
    </li>
  )
}
