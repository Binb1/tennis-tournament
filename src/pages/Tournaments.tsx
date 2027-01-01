import { useState } from "react"

import { AppShell, ErrorBox, Loading, PageTitle } from "@/components/court/AppShell"
import { Calendar } from "@/components/season/Calendar"
import { Lines, ThisWeek } from "@/components/season/Lines"
import { MonthList } from "@/components/season/MonthList"
import { MySeason, type Standing } from "@/components/season/MySeason"
import { playsOf, weekOf } from "@/components/season/plays"
import { currentSeason, isOn, type SeasonTournament } from "@/components/season/season"
import { ToDo } from "@/components/season/ToDo"
import { stopsOf, useTour } from "@/components/season/tour"
import { Year } from "@/components/season/Year"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { isPreSeason, rankSeason, type SeasonRow } from "@/lib/season"
import { displayName } from "@/lib/supabase"
import { useNow } from "@/lib/time"

/** My points and my place in a season, and the player to beat: number 1, or the next one when it is me. */
function standingOf(ranking: SeasonRow[], season: number, uid: string): Standing {
  const ranked = rankSeason(ranking.filter((r) => r.season === season))
  const me = ranked.find((r) => r.user_id === uid)
  const rival = ranked.find((r) => r.user_id !== uid)
  return {
    points: me?.points ?? 0,
    rank: isPreSeason(ranking, season) ? undefined : me?.rank,
    players: ranked.length,
    rival: rival && { name: displayName(rival), points: rival.points },
  }
}

/** What to do now, this week, my season, then the whole year as a list or as a calendar. */
export default function Tournaments() {
  const uid = useAuth().session!.user.id
  const now = useNow(30_000)
  const { data, error, retry, joining } = useTour(uid, now)
  // What I unfolded in the year stays so when I change view: a month of the list, the past of the calendar.
  const [month, setMonth] = useState<string | null>(null)
  const [past, setPast] = useState(false)

  return (
    <AppShell wide>
      <div className="mx-auto max-w-[1040px]">
        <PageTitle>{t("tournaments.title")}</PageTitle>
        {error && (
          <ErrorBox message={error} onRetry={retry} />
        )}
        {!data && !error && <Loading />}
        {data && content(data)}
      </div>
    </AppShell>
  )

  function content({ calendar, me }: NonNullable<typeof data>) {
    const { rows, ranking } = calendar
    if (!rows.length) return <p className="py-8 text-center text-chalk/85">{t("tournaments.empty")}</p>
    const every = stopsOf(calendar, me, now)
    // One season only: the past ones are in my season and my profile. What has no date yet goes with it, and what is on always shows.
    const year = currentSeason(every.flatMap((s) => (s.t.mark ? [] : s.t)), now)
    const inSeason = (x: SeasonTournament) => !x.start || x.start.getFullYear() === year
    const stops = every.filter((s) => inSeason(s.t) || isOn(s.t))
    // Tests and drafts, only there for the admins, never count as the others: they have their own lines, last.
    const all = stops.flatMap((s) => (s.t.mark ? [] : s.t))
    const tests = stops.flatMap((s) => (s.t.mark ? s.t : []))
    const facts = stops.filter((s) => !s.row.test)
    const week = weekOf(facts, now)
    const plays = playsOf(facts, now)
    const shownAbove = new Set([...week, ...plays].map((p) => p.t.id))

    const shown = all.filter(inSeason)

    return (
      <>
        <ToDo week={week} plays={plays} now={now} joining={joining} />
        <ThisWeek all={all.filter((x) => !shownAbove.has(x.id))} now={now} />
        <MySeason all={shown} year={year} now={now} me={ranking && standingOf(ranking, year, uid)} />
        {shown.length > 0 && (
          <Year>
            {(view) =>
              view === "list" ? (
                <MonthList all={shown} now={now} month={month} onMonth={setMonth} joining={joining} />
              ) : (
                <Calendar all={shown} now={now} pastOpen={past} onPast={setPast} />
              )
            }
          </Year>
        )}
        <Lines title={t("tournaments.tests")} list={tests} />
      </>
    )
  }
}
