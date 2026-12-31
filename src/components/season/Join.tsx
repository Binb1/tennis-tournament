import type { SeasonTournament } from "@/components/season/season"
import { t as text } from "@/lib/i18n"
import { cn } from "@/lib/utils"

/** Signing up from this page: the one on its way, and the last one that failed. */
export type Joining = { join: (t: SeasonTournament) => void; busy?: string; failed?: { id: string; message: string } }

/** Its look (btn, capsule) comes with `className`. */
export function JoinButton({ t, joining, className }: { t: SeasonTournament; joining: Joining; className?: string }) {
  const busy = joining.busy === t.id
  return (
    <button className={cn("shrink-0 aria-disabled:opacity-70", className)} aria-disabled={!!joining.busy} aria-label={busy ? undefined : text("tournaments.joinName", { name: t.name })} onClick={() => joining.busy || joining.join(t)}>
      {busy ? text("tournament.joining") : text("tournaments.join")}
    </button>
  )
}
