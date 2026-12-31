import type { Data, Derived } from "@/components/tournament/data"
import { Steps } from "@/components/tournament/Parts"
import { t } from "@/lib/i18n"

/** My run in one small line: each round so far, then the ones still to come. Once a round has locked. */
export function Recap({ data, d, className }: { data: Data; d: Derived; className?: string }) {
  if (!d.myEntry || !data.rounds.some(d.locked)) return null
  const steps = new Map(d.trail(d.myEntry.id).filter((s) => d.locked(s.round)).map((s) => [s.round.id, s]))
  const out = d.myStatus?.eliminated_round != null
  return (
    <Steps
      label={t("tournament.myPath")}
      className={className}
      steps={data.rounds.map((round) => steps.get(round.id) ?? { round, state: out ? null : "open", player: out ? undefined : d.playerById.get(d.myPicks.get(round.id) ?? "") })}
    />
  )
}
