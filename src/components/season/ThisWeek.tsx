import type { CSSProperties } from "react"
import { Link } from "react-router-dom"

import { Badge, Block, Name, OnNow } from "@/components/season/Parts"
import { isOn, isThisWeek, pathOf, shortDate, spoken, type SeasonTournament } from "@/components/season/season"
import { t as text } from "@/lib/i18n"
import { CATEGORIES, roundPoints } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** The four categories, always the four: what is on this week, and what each one is worth. With very large text, one under the other. Nothing this week: no block. */
export function ThisWeek({ all, now }: { all: SeasonTournament[]; now: number }) {
  const week = all.filter((t) => isThisWeek(t, now))
  if (!week.length) return null
  const one = (t: SeasonTournament) => (
    <>
      <Name className="type-name [--size:1.5rem]">{t.name}</Name>
      {isOn(t) ? <OnNow className="mt-1 lg:mt-1.5" /> : t.start && <span className="type-text mt-1 block lg:mt-1.5">{text("tournaments.from", { date: shortDate(t.start) })}</span>}
    </>
  )
  return (
    <Block title={text("tournaments.thisWeek")}>
      <ul className="grid grid-cols-[repeat(auto-fit,minmax(min(100%,max(8.5rem,40%)),1fr))] gap-3 lg:grid-cols-[repeat(auto-fit,minmax(10rem,1fr))]">
        {CATEGORIES.map(({ id, color }) => {
          const list = week.filter((t) => t.category === id)
          const on = list.some(isOn)
          return (
            <li
              key={id}
              className={cn("corner-22 flex min-h-[104px] flex-col items-start p-3", list.length ? "glass [--slab-share:72%]" : "tile glass-off", on && "rim-ball")}
              style={list.length ? ({ ...(!on && { "--rim": color }), "--slab": `oklch(from ${color} 0.37 calc(c * 0.75) h)` } as CSSProperties) : undefined}
            >
              <Badge category={id} quiet={!list.length} className="mb-2 lg:mb-3" />
              {list.length === 1 && <Link className="cover" to={pathOf(list[0])} aria-label={spoken(list[0])} />}
              {list.map((t, _, { length }) =>
                length === 1 ? (
                  <div key={t.id} className="pointer-events-none w-full">{one(t)}</div>
                ) : (
                  <Link key={t.id} className="block min-h-11 w-full underline-offset-4 hover:underline [&+a]:mt-3" to={pathOf(t)}>
                    {one(t)}
                  </Link>
                ),
              )}
              {!list.length && <p className="type-name opacity-70">{text("tournaments.weekNone")}</p>}
              {/* The final gives the most. */}
              <p className="type-text mt-auto lg:pt-1 text-balance [font-stretch:88%]">{text("tournaments.upTo", { count: roundPoints(id, 1, 1) })}</p>
            </li>
          )
        })}
      </ul>
    </Block>
  )
}
