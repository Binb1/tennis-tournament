import { Link } from "react-router-dom"

import { Badge, Block, Mark, Name, OnNow } from "@/components/season/Parts"
import { isOn, isThisWeek, pathOf, pointsText, shortDate, spoken, type SeasonTournament } from "@/components/season/season"
import { t as text } from "@/lib/i18n"
import { roundPoints } from "@/lib/scoring"

/** What else is on this week: first what is being played, then by date; last, the tests that I play. */
export function ThisWeek({ all, tests, now }: { all: SeasonTournament[]; tests: SeasonTournament[]; now: number }) {
  const week = all.filter((t) => isThisWeek(t, now)).sort((a, b) => Number(isOn(b)) - Number(isOn(a)))
  return <Lines title={text("tournaments.thisWeek")} list={[...week, ...tests.filter((t) => isOn(t) && t.joined)]} />
}

/** Tournaments on one short line each: where I stand in it, or what it can give. None: no block. */
export function Lines({ title, list }: { title: string; list: SeasonTournament[] }) {
  if (!list.length) return null
  return (
    <Block title={title}>
      <ul className="card hairlines overflow-clip">
        {list.map((t) => (
          <li key={t.id}>
            <Link
              to={pathOf(t)}
              aria-label={spoken(t)}
              className="grid min-h-14 grid-cols-[minmax(3.25rem,auto)_minmax(0,1fr)_auto] items-center gap-x-3 px-4 py-2 hover:bg-white/5 lg:grid-cols-[7.75rem_minmax(0,1fr)_auto_5.5rem] lg:gap-x-5 lg:px-6"
            >
              <Badge category={t.category} short className="row-span-2 w-fit lg:hidden" />
              <Badge category={t.category} className="w-fit max-lg:hidden" />
              <Name className="type-name [--size:1.25rem] lg:[--size:1.375rem]">{t.name}</Name>
              <span className="type-text text-chalk/85 max-lg:order-1 max-lg:col-span-2 max-lg:col-start-2">
                {/* The final gives the most. */}
                {t.joined ? [t.state, t.points !== undefined && pointsText(t.points)].filter(Boolean).join(" · ") : text("tournaments.upTo", { count: roundPoints(t.category, 1, 1) })}
              </span>
              <span className="type-text justify-self-end">{t.mark ? <Mark t={t} /> : isOn(t) ? <OnNow /> : t.start && shortDate(t.start)}</span>
            </Link>
          </li>
        ))}
      </ul>
    </Block>
  )
}
