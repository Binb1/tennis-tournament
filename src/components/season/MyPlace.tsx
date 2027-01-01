import { Link } from "react-router-dom"

import { whenWords } from "@/components/season/season"
import type { Stop } from "@/components/season/tour"
import { t } from "@/lib/i18n"
import { rankOrdinal, type Ranked } from "@/lib/season"
import { displayName } from "@/lib/supabase"
import { cn } from "@/lib/utils"

/** My place in the season, between the one before and the one after me; then what I did to get there. */
export function MyPlace({ ranked, me }: { ranked: Ranked[]; me: Ranked }) {
  const i = ranked.indexOf(me)
  const next = ranked.slice(0, i).findLast((r) => r.points > me.points)
  // The one to catch, whoever has as many points as me just before, me, and the one after.
  const around = [...new Set([next, ranked[i - 1], me, ranked[i + 1]])].filter((r) => r !== undefined)
  const cells = [
    [t("profile.played"), me.tournaments_played],
    [t("profile.roundsWon"), me.rounds_won],
    [t("profile.won"), me.tournaments_won],
  ] as const
  return (
    <div className="card type-text overflow-hidden">
      <div className="flex items-end justify-between gap-3 px-4 pt-4">
        <p className="type-title leading-[0.85]! [--size:3.5rem]">{rankOrdinal(me.rank)}</p>
        <p className="text-right leading-tight text-chalk/85">{t("season.outOf", { count: ranked.length })}</p>
      </div>
      <ol className="mt-4 border-y border-white/12">
        {around.map((r) => {
          const row = (
            <>
              <span className="w-7">{r.rank}</span>
              <span className="min-w-0 flex-1 truncate">{r === me ? t("tour.you") : displayName(r)}</span>
              <span>
                {r.points} {t("season.pts")}
              </span>
            </>
          )
          const look = "flex min-h-10 items-center gap-3 px-4 tabular-nums"
          return (
            <li key={r.user_id}>
              {r.deleted_at ? (
                <div className={cn(look, "text-chalk/85")}>{row}</div>
              ) : (
                <Link to={r === me ? "/saison/classement" : `/joueurs/${r.user_id}`} className={cn(look, r === me ? "bg-white font-bold text-ink" : "text-chalk/85 hover:bg-white/8")}>
                  {row}
                </Link>
              )}
            </li>
          )
        })}
      </ol>
      <p className="px-4 pt-3 font-bold [overflow-wrap:anywhere]">{next ? t("tour.toCatch", { count: next.points - me.points, name: displayName(next) }) : t("tour.leader")}</p>
      <dl className="mt-3 border-t border-white/12 px-4 pt-2.5 pb-3">
        {cells.map(([label, value]) => (
          <div key={label} className="flex items-baseline justify-between gap-3 py-0.5">
            <dt className="text-chalk/85">{label}</dt>
            <dd className="font-num text-[1.25rem] leading-tight tabular-nums">{value}</dd>
          </div>
        ))}
      </dl>
    </div>
  )
}

/** Before my first match: no place and no points yet. */
export function FirstServe({ mine, now }: { mine: Stop[]; now: number }) {
  const start = mine.find((s) => s.t.status === "registration")?.t.start
  const when = start && whenWords(start, now)
  return (
    <div className="card p-4">
      {when && (
        <div className="mb-3 border-b border-white/12 pb-3">
          <p className="type-text text-chalk/85">{t("tour.firstMatch")}</p>
          <p className="type-title mt-1">{when}</p>
        </div>
      )}
      <p className="type-text text-chalk/85">{mine.length ? t("tour.joined", { count: mine.length }) : t("tour.noneJoined")}</p>
    </div>
  )
}
