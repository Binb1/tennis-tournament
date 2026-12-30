import { Check } from "lucide-react"

import type { Choice } from "@/components/season/season"
import { TEXT } from "@/components/season/texts"

/** The players of a round: one tap picks. Then the ones I had before, one per round, who cannot be picked again. */
export function PlayerPicker({ round, name, choices, used, current, onPick }: { round: string; name: string; choices: Choice[]; used: string[]; current?: string; onPick: (player: string) => void }) {
  return (
    <>
      <div className="pr-12">
        <h2 id="sheet-title" tabIndex={-1} className="type-title outline-none">{TEXT.pick}</h2>
        <p className="type-text mt-1.5">{TEXT.roundIn(round, name)}</p>
      </div>
      <ul className="mt-4 divide-y divide-chalk/15 overflow-hidden rounded-2xl bg-ink/35">
        {choices.map(({ name, plays }) => (
          <li key={name}>
            <button className="flex min-h-14 w-full flex-wrap items-center justify-between gap-x-3 gap-y-1 px-4 py-2 text-left hover:bg-chalk/10 active:bg-chalk/20" aria-current={name === current || undefined} onClick={() => onPick(name)}>
              <span className="type-label">{name}</span>
              <span className="type-text flex items-center gap-1.5">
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
      </ul>
      {used.length > 0 && (
        <>
          <h3 className="type-head mt-6 px-4">{TEXT.alreadyPicked}</h3>
          <ul className="mt-1.5 px-4 text-chalk/75">
            {used.map((name, i) => (
              <li key={name} className="type-text flex justify-between gap-3 py-1.5">
                {name}
                <span>{TEXT.round(i + 1, Infinity)}</span>
              </li>
            ))}
          </ul>
        </>
      )}
    </>
  )
}
