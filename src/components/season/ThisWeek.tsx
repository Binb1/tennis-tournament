import type { CSSProperties } from "react"

import { Badge, Block, Name, OnNow } from "@/components/season/Parts"
import { dayOf, isOn, isThisWeek, shortMonth, type SeasonTournament } from "@/components/season/season"
import { TEXT } from "@/components/season/texts"
import { CATEGORIES, roundPoints } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** The four categories, always the four: what is on this week, and what each one is worth. With very large text, one under the other. */
export function ThisWeek({ all, today, onOpen }: { all: SeasonTournament[]; today: string; onOpen: (id: string) => void }) {
  const week = all.filter((t) => isThisWeek(t, today))
  const when = (t: SeasonTournament) => (isOn(t, today) ? TEXT.onNow : TEXT.from(`${dayOf(t.start)} ${shortMonth(t.start)}`))
  const one = (t: SeasonTournament) => (
    <>
      <Name className="type-name [--size:1.5rem]">{t.name}</Name>
      {isOn(t, today) ? <OnNow className="mt-1 lg:mt-1.5" /> : <span className="type-text mt-1 block lg:mt-1.5">{when(t)}</span>}
    </>
  )
  return (
    <Block title={TEXT.thisWeek}>
      <ul className="grid grid-cols-[repeat(auto-fit,minmax(min(100%,max(8.5rem,40%)),1fr))] gap-3 lg:grid-cols-[repeat(auto-fit,minmax(10rem,1fr))]">
        {CATEGORIES.map(({ id, color }) => {
          const list = week.filter((t) => t.category === id)
          const on = list.some((t) => isOn(t, today))
          return (
            <li
              key={id}
              className={cn("flex min-h-[104px] flex-col items-start p-3", list.length ? "glass [--rim-share:55%] [--slab-share:72%]" : "tile glass-off rounded-[22px]", on && "rim-ball")}
              style={list.length ? ({ ...(!on && { "--rim": color }), "--slab": `oklch(from ${color} 0.37 calc(c * 0.75) h)` } as CSSProperties) : undefined}
            >
              <Badge category={id} quiet={!list.length} className="mb-2 lg:mb-3" />
              {list.length === 1 && <button className="cover" onClick={() => onOpen(list[0].id)} aria-label={`${list[0].name}, ${when(list[0])}`} />}
              {list.map((t, _, { length }) =>
                length === 1 ? (
                  <div key={t.id} className="w-full">{one(t)}</div>
                ) : (
                  <button key={t.id} className="min-h-11 w-full text-left [&+button]:mt-3 underline-offset-4 hover:underline" onClick={() => onOpen(t.id)}>
                    {one(t)}
                  </button>
                ),
              )}
              {!list.length && <p className="type-name opacity-70">{TEXT.none}</p>}
              {/* The final gives the most. */}
              <p className="type-text mt-auto lg:pt-1 text-balance [font-stretch:88%]">{TEXT.upTo(roundPoints(id, 1, 1))}</p>
            </li>
          )
        })}
      </ul>
    </Block>
  )
}
