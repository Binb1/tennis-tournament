import { useState } from "react"

import { ChalkButton, TintButton } from "@/components/court/AppShell"
import { openRoundsOf, shortName, type Data, type Derived } from "@/components/tournament/data"
import { MyBracket } from "@/components/tournament/MyBracket"
import { Bar, Message } from "@/components/tournament/Parts"
import { PlayerPicker } from "@/components/tournament/Picker"
import { flagEmoji } from "@/lib/flags"
import { roundName, t } from "@/lib/i18n"
import type { Round } from "@/lib/supabase"
import { cn, smooth } from "@/lib/utils"

/** One button per open round: its pick, or "à choisir". */
function RoundGrid({ rounds, d, selected, onSelect }: { rounds: Round[]; d: Derived; selected: string; onSelect: (id: string) => void }) {
  return (
    <div className="grid grid-cols-2 gap-2 min-[380px]:grid-cols-3 min-[520px]:max-lg:grid-cols-4">
      {rounds.map((r) => {
        const p = d.playerById.get(d.myPicks.get(r.id) ?? "")
        return (
          <button
            key={r.id}
            onClick={() => onSelect(r.id)}
            aria-pressed={r.id === selected}
            className="corner-16 min-w-0 bg-black/25 px-3 py-2 text-left hover:bg-black/35 aria-pressed:bg-black/45 aria-pressed:inset-ring-[1.5px] aria-pressed:inset-ring-white"
          >
            <span className="block text-[0.9375rem] leading-tight font-semibold">{roundName(r.name)}</span>
            <span className={cn("block truncate text-[0.8125rem] text-chalk-dim", p && d.lostRound.has(p.id) && "line-through")}>
              {p ? `${flagEmoji(p.country) ?? ""} ${shortName(p.name)}` : t("tournament.chipOpen")}
            </span>
          </button>
        )
      })}
    </div>
  )
}

/**
 * "Remplir tous les tours": one round per step (pick, then Suivant), the rounds already filled excluded from the next
 * steps. On desktop the draw sits next to it, filled with my path as I pick.
 */
export function Planner({ data, d, name, onChanged, onClose }: { data: Data; d: Derived; name: string; onChanged: () => Promise<void>; onClose: () => void }) {
  const openRounds = openRoundsOf(data, d)
  const [roundId, setRoundId] = useState(() => (openRounds.find((r) => !d.myPicks.has(r.id)) ?? openRounds[0])?.id)
  const step = Math.max(0, openRounds.findIndex((r) => r.id === roundId))
  const round = openRounds[step]
  const filled = openRounds.filter((r) => d.myPicks.has(r.id)).length

  const go = (i: number) => {
    setRoundId(openRounds[i].id)
    window.scrollTo({ top: 0, behavior: smooth() })
  }

  return (
    <div className="lg:grid lg:grid-cols-[minmax(0,440px)_minmax(0,1fr)] lg:items-start lg:gap-8">
      <div className="space-y-5">
        <div className="flex items-start justify-between gap-3">
          <div className="min-w-0">
            <p className="micro-label mb-1.5">{name}</p>
            <h1 className="type-title text-balance">{t("tournament.fillMine")}</h1>
          </div>
          <TintButton onClick={onClose} className="btn-sm shrink-0">
            {t("tournament.close")}
          </TintButton>
        </div>

        {!round ? (
          <Message>{t("tournament.noOpenRound")}</Message>
        ) : (
          <>
            <div>
              <div className="flex items-baseline justify-between gap-3 text-[0.9375rem] font-semibold tabular-nums">
                <span>{t("tournament.stepOf", { step: step + 1, total: openRounds.length })}</span>
                <span>{t("tournament.filled", { count: filled, total: openRounds.length })}</span>
              </div>
              <Bar share={filled / openRounds.length} className="mt-2" />
            </div>

            <RoundGrid rounds={openRounds} d={d} selected={round.id} onSelect={setRoundId} />

            <PlayerPicker key={round.id} data={data} d={d} round={round} onChanged={onChanged} />

            {/* Step nav, always at hand under the long player list. */}
            <div className="sticky bottom-[calc(var(--tabbar)+0.75rem)] z-10 flex gap-3 rounded-full bg-(--page)/85 p-1.5 backdrop-blur-lg">
              <TintButton onClick={() => go(step - 1)} disabled={step === 0} className="flex-1 px-3 whitespace-nowrap">
                {t("tournament.prev")}
              </TintButton>
              <ChalkButton onClick={step < openRounds.length - 1 ? () => go(step + 1) : onClose} className="flex-1 px-3 whitespace-nowrap">
                {t(step < openRounds.length - 1 ? "tournament.next" : "tournament.finish")}
              </ChalkButton>
            </div>
          </>
        )}
      </div>

      {/* Desktop: the whole draw with my path, next to the steps. */}
      <aside className="hidden lg:sticky lg:top-4 lg:block">
        <MyBracket data={data} d={d} round={round} boxClassName="max-h-[calc(100svh-11rem)]" />
      </aside>
    </div>
  )
}
