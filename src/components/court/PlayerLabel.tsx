import { flagEmoji } from "@/lib/flags"
import { locale, t } from "@/lib/i18n"
import type { Match, Player } from "@/lib/supabase"
import { cn } from "@/lib/utils"

/** Emoji flag, or the raw code in small caps when unknown. */
export function Flag({ code, className }: { code?: string | null; className?: string }) {
  if (!code) return null
  const emoji = flagEmoji(code)
  return emoji ? (
    <span role="img" aria-label={code} title={code} className={cn("shrink-0 leading-none", className)}>
      {emoji}
    </span>
  ) : (
    <span title={code} className={cn("shrink-0 text-[12px] font-bold tracking-[0.06em] text-chalk/75 lowercase [font-variant:small-caps]", className)}>
      {code}
    </span>
  )
}

/** Flag + name + small world ranking. The name truncates. */
export function PlayerName({ p, className, rank = true }: { p?: Player | null; className?: string; rank?: boolean }) {
  if (!p) return <span className={cn("min-w-0 truncate text-chalk/70 italic", className)}>{t("match.tbd")}</span>
  return (
    <span className={cn("flex min-w-0 items-center gap-1.5", className)}>
      <Flag code={p.country} />
      <span className="min-w-0 truncate">{p.name}</span>
      {rank && p.ranking && <span className="shrink-0 text-[0.875rem] font-medium no-underline tabular-nums">#{p.ranking}</span>}
    </span>
  )
}

/** "mer. 30 sept. 14:00" in local time, or without the weekday; date only when the API gave no time (UTC midnight). */
export function formatMatchTime(iso: string | null, weekday = true) {
  if (!iso) return null
  const d = new Date(iso)
  const day = d.toLocaleDateString(locale(), { weekday: weekday ? "short" : undefined, day: "numeric", month: "short" })
  if (d.getUTCHours() === 0 && d.getUTCMinutes() === 0) return day
  return `${day} ${d.toLocaleTimeString(locale(), { hour: "2-digit", minute: "2-digit" })}`
}

/**
 * One line about a player's match in a round: opponent and time, or the result.
 * "vs Flavio Cobolli (#18) · mer. 30 sept. 14:00", "bat X · 6-4 6-3", "battu par X · 6-4 6-3".
 */
export function MatchLine({
  m,
  pid,
  playerById,
  className,
  wrap = false,
}: {
  m?: Match
  pid: string
  playerById: Map<string, Player>
  className?: string
  /** Show the whole line instead of truncating it. */
  wrap?: boolean
}) {
  if (!m) return null
  const oppId = m.player1_id === pid ? m.player2_id : m.player1_id
  const opp = oppId ? playerById.get(oppId) : undefined
  const oppLabel = opp ? `${opp.name}${opp.ranking ? ` (#${opp.ranking})` : ""}` : t("match.tbd")
  let parts: (string | null)[]
  if (m.status === "done" && m.winner_id) {
    parts = [t(m.winner_id === pid ? "match.beat" : "match.beatenBy", { opp: oppLabel }), m.score]
  } else {
    const live = m.status === "live"
    parts = [live ? t("match.live") : null, t("match.vs", { opp: oppLabel }), formatMatchTime(m.scheduled_at), live ? m.score : null]
  }
  const text = parts.filter(Boolean).join(" · ")
  return <span className={cn("block text-[0.875rem] font-normal no-underline", !wrap && "truncate", className)}>{text}</span>
}
