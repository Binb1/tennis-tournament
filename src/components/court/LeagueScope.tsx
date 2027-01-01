import { useEffect, useMemo, useState } from "react"
import { useSearchParams } from "react-router-dom"
import { ChevronDown } from "lucide-react"

import { t } from "@/lib/i18n"
import { fetchMyLeagues, memberIds, type League } from "@/lib/leagues"
import { readSeen, writeSeen } from "@/lib/seen"
import { cn } from "@/lib/utils"

/**
 * Which ranking to show: everyone, or one of my leagues. Starts from `?ligue=<id>` (a league page links there), else
 * the last choice on this device, so the season page and the leaderboards stay on the same league.
 * `members`: null = everyone. A league I left falls back to everyone.
 */
export function useLeagueScope() {
  const [params] = useSearchParams()
  const [leagues, setLeagues] = useState<League[]>([])
  const [chosen, setChosen] = useState<string | null>(() => params.get("ligue") ?? (readSeen("league-scope") || null))

  useEffect(() => {
    let active = true
    // No league switch is no loss: the rankings just show everyone.
    fetchMyLeagues()
      .then((l) => active && setLeagues(l))
      .catch(() => {})
    return () => {
      active = false
    }
  }, [])

  const league = leagues.find((l) => l.id === chosen) ?? null
  const choose = (id: string | null) => {
    setChosen(id)
    writeSeen("league-scope", id ?? "")
  }
  const members = useMemo(() => (league ? memberIds(league) : null), [league])
  return { leagues, league, members, choose }
}

/** "Everyone", or one of my leagues, in a quiet pill. Nothing when I'm in no league. */
export function LeagueScope({ scope, className }: { scope: ReturnType<typeof useLeagueScope>; className?: string }) {
  if (scope.leagues.length === 0) return null
  return (
    <span className={cn("btn w-fit max-w-full min-w-0 p-0 has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-chalk", className)}>
      <select
        aria-label={t("leagues.scopeLabel")}
        value={scope.league?.id ?? ""}
        onChange={(e) => scope.choose(e.target.value || null)}
        className="min-h-[inherit] w-full min-w-0 cursor-pointer appearance-none truncate rounded-[inherit] pr-7 pl-3 text-center text-[0.9375rem] min-[390px]:pr-9 min-[390px]:pl-4 min-[390px]:text-base outline-none *:text-ink"
      >
        <option value="">{t("leagues.scopeAll")}</option>
        {scope.leagues.map((l) => (
          <option key={l.id} value={l.id}>
            {l.name}
          </option>
        ))}
      </select>
      <ChevronDown aria-hidden="true" className="pointer-events-none absolute right-3 size-4" />
    </span>
  )
}
