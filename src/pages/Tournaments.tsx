import { useCallback, useEffect, useState } from "react"

import { AppShell, ErrorBox, Loading, PageTitle } from "@/components/court/AppShell"
import { Calendar } from "@/components/season/Calendar"
import { Lines, ThisWeek } from "@/components/season/Lines"
import { MonthList } from "@/components/season/MonthList"
import { MySeason, type Standing } from "@/components/season/MySeason"
import { Choice } from "@/components/season/Parts"
import { playsOf } from "@/components/season/plays"
import { isOver, seasonTournament, type SeasonTournament } from "@/components/season/season"
import { ToDo } from "@/components/season/ToDo"
import { Year } from "@/components/season/Year"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { joinTournament } from "@/lib/join"
import { fetchSeasons, isPreSeason, rankSeason, type EntryPoints, type SeasonRow } from "@/lib/season"
import { displayName, fetchLastPicks, hasDraw, supabase, type EntryStatus, type LastPick, type Round, type WithDraw } from "@/lib/supabase"
import { useNow } from "@/lib/time"

/** With how many of us play it. */
type Row = WithDraw & { entries: { count: number }[] }

type Data = {
  rows: Row[]
  /** Where I stand, by tournament. */
  mine: Record<string, EntryStatus>
  /** Every round not locked yet, in order. */
  rounds: Round[]
  /** By entry. */
  lastPicks: Record<string, LastPick>
  points: Record<string, number>
  /** The ranking of every season. None when it could not be loaded: the page does without. */
  ranking?: SeasonRow[]
}

async function fetchMine(uid: string) {
  const { data, error } = await supabase.from("entry_status").select("*").eq("user_id", uid)
  if (error) throw new Error(error.message)
  return data as EntryStatus[]
}

async function load(uid: string): Promise<Data> {
  const mine = fetchMine(uid)
  const [rows, rounds, points, seasons, entries, lastPicks] = await Promise.all([
    supabase.from("tournaments").select("*, players(count), entries(count)").order("starts_at").order("name"),
    supabase.from("rounds").select("*").gt("locks_at", new Date().toISOString()).order("idx"),
    supabase.from("season_entry_points").select("entry_id, points").eq("user_id", uid),
    fetchSeasons().catch(() => undefined),
    mine,
    mine.then(fetchLastPicks),
  ])
  const error = rows.error ?? rounds.error
  if (error) throw new Error(error.message)
  return {
    rows: rows.data as Row[],
    mine: Object.fromEntries(entries.map((s) => [s.tournament_id, s])),
    rounds: rounds.data as Round[],
    lastPicks,
    points: Object.fromEntries(((points.data ?? []) as EntryPoints[]).map((x) => [x.entry_id, x.points])),
    ranking: seasons?.rows,
  }
}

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
  const [data, setData] = useState<Data | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [joining, setJoining] = useState<{ busy?: string; failed?: { id: string; message: string } }>({})
  const [chosenYear, setChosenYear] = useState<number | null>(null)
  // What I unfolded in the year stays so when I change view: a month of the list, the past of the calendar.
  const [month, setMonth] = useState<string | null>(null)
  const [past, setPast] = useState(false)

  const refresh = useCallback(() => load(uid).then(setData, (err: Error) => setError(err.message)), [uid])
  useEffect(() => void refresh(), [refresh])
  // Again when a round locks: it changes where I stand.
  const locked = data?.rounds.find((r) => Date.parse(r.locks_at) <= now)?.id
  useEffect(() => {
    if (locked) void refresh()
  }, [refresh, locked])

  async function join(tour: SeasonTournament) {
    // The button goes away with the news: the focus goes to its card, or to the first one.
    const card = document.activeElement?.closest("li")
    setJoining({ busy: tour.id })
    try {
      const failed = await joinTournament(data!.rows.find((x) => x.id === tour.id)!)
      if (failed) return setJoining({ failed: { id: tour.id, message: failed } })
      // Who just joined is in, with no pick: nothing to ask the site.
      const me: EntryStatus = { entry_id: "", tournament_id: tour.id, user_id: uid, alive: true, eliminated_round: null, rounds_survived: 0 }
      setData((d) => d && { ...d, mine: { ...d.mine, [tour.id]: me }, rows: d.rows.map((x) => (x.id === tour.id ? { ...x, entries: [{ count: (x.entries[0]?.count ?? 0) + 1 }] } : x)) })
      setJoining({})
      requestAnimationFrame(() => (card?.isConnected ? card : document.querySelector("main"))?.querySelector<HTMLElement>("li a, a")?.focus({ preventScroll: true }))
    } catch (err) {
      setJoining({ failed: { id: tour.id, message: (err as Error).message } })
    }
  }

  return (
    <AppShell wide>
      <div className="mx-auto max-w-[1040px]">
        <PageTitle>{t("tournaments.title")}</PageTitle>
        {error && (
          <ErrorBox
            message={error}
            onRetry={() => {
              setError(null)
              void refresh()
            }}
          />
        )}
        {!data && !error && <Loading />}
        {data && content(data)}
      </div>
    </AppShell>
  )

  function content({ rows, mine, rounds, lastPicks, points, ranking }: Data) {
    if (!rows.length) return <p className="py-8 text-center text-chalk/85">{t("tournaments.empty")}</p>
    const facts = rows.map((row) => {
      const me = mine[row.id]
      return { row, entries: row.entries[0]?.count, me, last: me && lastPicks[me.entry_id], points: me && points[me.entry_id], rounds: rounds.filter((r) => r.tournament_id === row.id), drawn: hasDraw(row) }
    })
    const everything = facts.map((f) => seasonTournament(f, now))
    // Tests and drafts, only there for the admins, never count as the others: they have their own lines, last.
    const all = everything.filter((x) => !x.mark)
    const tests = everything.filter((x) => x.mark)
    const plays = playsOf(facts.filter((f) => !f.row.test), now)

    // The calendar holds several seasons: one at a time, by default the one still being played (its earliest
    // tournament not finished yet), so the new season shows up once the last one is over. Nothing to come: the last one.
    const years = [...new Set(all.flatMap((x) => x.start?.getFullYear() ?? []))].sort((a, b) => a - b)
    const upcoming = all.flatMap((x) => (x.start && !isOver(x) ? x.start.getFullYear() : []))
    const defaultYear = upcoming.length ? Math.min(...upcoming) : (years[years.length - 1] ?? new Date().getFullYear())
    const year = chosenYear ?? defaultYear
    // Undated tournaments stay with the default season.
    const shown = all.filter((x) => (x.start ? x.start.getFullYear() === year : year === defaultYear))

    const chips = years.length > 1 && (
      <Choice label={t("tournaments.season")} value={year} onChange={setChosenYear} options={years.map((y) => ({ value: y, name: y }))} />
    )
    return (
      <>
        <ToDo plays={plays} now={now} joining={{ ...joining, join }} />
        <ThisWeek all={all.filter((x) => !plays.some((p) => p.t.id === x.id))} now={now} />
        <MySeason all={shown} year={year} now={now} me={ranking && standingOf(ranking, year, uid)} years={chips} />
        {shown.length > 0 && (
          <Year>
            {(view) =>
              view === "list" ? (
                <MonthList all={shown} now={now} month={month} onMonth={setMonth} joining={{ ...joining, join }} />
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
