import { Link } from "react-router-dom"

import { Badge, Block, Name, OnNow } from "@/components/season/Parts"
import { isOn, isThisWeek, pathOf, shortDate, spoken, type SeasonTournament } from "@/components/season/season"
import { t as text } from "@/lib/i18n"
import { roundPoints } from "@/lib/scoring"

/** What is on this week, one short line each: first what is being played, then by date. Nothing this week: no block. */
export function ThisWeek({ all, now }: { all: SeasonTournament[]; now: number }) {
  const week = all.filter((t) => isThisWeek(t, now)).sort((a, b) => Number(isOn(b)) - Number(isOn(a)))
  if (!week.length) return null
  return (
    <Block title={text("tournaments.thisWeek")}>
      <ul className="card hairlines overflow-clip">
        {week.map((t) => (
          <li key={t.id}>
            <Link
              to={pathOf(t)}
              aria-label={spoken(t)}
              className="grid min-h-12 grid-cols-[minmax(3.25rem,auto)_minmax(0,1fr)_auto] items-center gap-x-3 px-4 py-1.5 hover:bg-white/5 lg:min-h-12 lg:grid-cols-[7.75rem_minmax(0,1fr)_auto_11.5rem] lg:gap-x-5 lg:px-6"
            >
              <Badge category={t.category} short className="row-span-2 w-fit lg:hidden" />
              <Badge category={t.category} className="w-fit max-lg:hidden" />
              <Name className="type-name [--size:1.25rem] lg:[--size:1.375rem]">{t.name}</Name>
              {isOn(t) ? <OnNow /> : <span className="type-text">{t.start && shortDate(t.start)}</span>}
              {/* The final gives the most. */}
              <span className="type-text text-chalk/85 max-lg:col-span-2 max-lg:col-start-2 lg:text-right">{text("tournaments.upTo", { count: roundPoints(t.category, 1, 1) })}</span>
            </Link>
          </li>
        ))}
      </ul>
    </Block>
  )
}
