import { Check } from "lucide-react"

import type { Choice } from "@/components/season/season"
import { TEXT } from "@/components/season/texts"

/** The players of a round. One tap picks. The ones I had before stay in sight, but cannot be picked again. */
export function PlayerPicker({ round, choices, used, current, onPick }: { round: string; choices: Choice[]; used: string[]; current?: string; onPick: (player: string) => void }) {
  return (
    <>
      <div className="pr-12">
        <h2 id="sheet-title" className="type-title">{round}</h2>
        <p className="type-text mt-1.5">{TEXT.onlyOnce}</p>
      </div>
      <ul className="mt-4 divide-y divide-chalk/15 overflow-hidden rounded-2xl bg-ink/35">
        {choices.map(({ name, plays }) => (
          <li key={name}>
            <button className="flex min-h-14 w-full items-center justify-between gap-3 px-4 py-2 text-left hover:bg-chalk/10 active:bg-chalk/20" aria-current={name === current || undefined} onClick={() => onPick(name)}>
              <span className="type-label shrink-0">{name}</span>
              <span className="type-text flex items-center gap-1.5 text-right leading-tight">
                {name === current ? (
                  <>
                    <Check className="size-4" strokeWidth={3} aria-hidden="true" />
                    {TEXT.yourPick}
                  </>
                ) : (
                  TEXT.plays(plays)
                )}
              </span>
            </button>
          </li>
        ))}
        {used.map((name, i) => (
          <li key={name} className="flex min-h-14 items-center justify-between gap-3 px-4 py-2 text-chalk/75">
            <span className="type-label shrink-0">{name}</span>
            <span className="type-text">{TEXT.used(i + 1)}</span>
          </li>
        ))}
      </ul>
    </>
  )
}
