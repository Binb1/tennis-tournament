import type { CSSProperties } from "react"

import { Badge, Block } from "@/components/season/Parts"
import { isThisWeek, type SeasonTournament } from "@/components/season/season"
import { TEXT } from "@/components/season/texts"
import { CATEGORIES, roundPoints } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** The four categories, always the four: what is on this week, and what each one is worth. With very large text, one under the other. */
export function ThisWeek({ all, today, onOpen }: { all: SeasonTournament[]; today: string; onOpen: (id: string) => void }) {
  const week = all.filter((t) => isThisWeek(t, today))
  return (
    <Block title={TEXT.thisWeek}>
      <ul className="grid grid-cols-[repeat(auto-fit,minmax(min(100%,max(8.5rem,40%)),1fr))] gap-3 lg:grid-cols-[repeat(auto-fit,minmax(12rem,1fr))]">
        {CATEGORIES.map(({ id, color }) => {
          const list = week.filter((t) => t.category === id)
          return (
            <li
              key={id}
              className={cn("glass flex min-h-[104px] flex-col items-start p-3 [--rim-share:55%] [--slab-share:72%] lg:px-6", !list.length && "shadow-none [--rim-share:24%] [--rim-top:40%] [--slab-share:18%]")}
              style={{ "--rim": color, "--slab": list.length ? `oklch(from ${color} 0.37 calc(c * 0.75) h)` : undefined } as CSSProperties}
            >
              <Badge category={id} className={cn("mb-3", !list.length && "bg-[color-mix(in_srgb,var(--rim)_45%,var(--color-ink))]! text-chalk")} />
              {list.length === 1 && <button className="cover" onClick={() => onOpen(list[0].id)} aria-label={list[0].name} />}
              {list.map((t, _, { length }) =>
                length === 1 ? (
                  <p key={t.id} className="type-name">{t.name}</p>
                ) : (
                  <button key={t.id} className="type-name min-h-11 min-w-11 text-left underline-offset-4 hover:underline" onClick={() => onOpen(t.id)}>
                    {t.name}
                  </button>
                ),
              )}
              {!list.length && <p className="type-name opacity-70">{TEXT.none}</p>}
              {/* The final gives the most. */}
              <p className="type-text mt-1 text-balance max-lg:[font-stretch:88%]">{TEXT.upTo(roundPoints(id, 1, 1))}</p>
            </li>
          )
        })}
      </ul>
    </Block>
  )
}
