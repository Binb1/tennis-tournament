import type { CSSProperties } from "react"

import { Badge, Block } from "@/components/season/Parts"
import { isThisWeek, type SeasonTournament } from "@/components/season/season"
import { TEXT } from "@/components/season/texts"
import { CATEGORIES } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** The four categories, always the four: what is on this week, and what each one is worth. */
export function ThisWeek({ all, today, onOpen }: { all: SeasonTournament[]; today: string; onOpen: (id: string) => void }) {
  const week = all.filter((t) => isThisWeek(t, today))
  return (
    <Block title={TEXT.thisWeek}>
      <ul className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        {CATEGORIES.map(({ id, mult, color }) => {
          const list = week.filter((t) => t.category === id)
          return (
            <li
              key={id}
              className={cn("glass glass-clear flex min-h-[124px] flex-col items-start p-3.5 [--rim-share:62%]", !list.length && "shadow-none [--rim-share:30%] [--slab-share:20%]")}
              style={{ "--rim": color, "--slab": `color-mix(in srgb, ${color} 14%, var(--color-ink))` } as CSSProperties}
            >
              <Badge category={id} />
              <div className="mt-auto pt-2">
                {list.map((t) => (
                  <button key={t.id} className="type-name flex min-h-11 min-w-11 items-center text-left underline-offset-4 hover:underline" onClick={() => onOpen(t.id)}>
                    {t.name}
                  </button>
                ))}
                {!list.length && <p className="type-name flex min-h-11 items-center opacity-70">{TEXT.none}</p>}
                <p className="type-text -mt-1.5">{TEXT.worth(mult)}</p>
              </div>
            </li>
          )
        })}
      </ul>
    </Block>
  )
}
