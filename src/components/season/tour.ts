import { useCallback, useEffect, useState } from "react"

import type { Joining } from "@/components/season/Join"
import { pointOf, type Point } from "@/components/season/places"
import { seasonTournament, type Facts, type SeasonTournament } from "@/components/season/season"
import { joinTournament } from "@/lib/join"
import { roundNames, roundPoints, roundsOfDraw } from "@/lib/scoring"
import { fetchLastReset, fetchSeasons, type EntryPoints, type SeasonRow } from "@/lib/season"
import { fetchAll, fetchLastPicks, hasDraw, supabase, type EntryStatus, type LastPick, type Round, type WithDraw } from "@/lib/supabase"

/** The tour and someone in it: what the pages Tournaments, Season, Profile and Player are made of. */

/** With how many of us play it. */
type Row = WithDraw & { entries: { count: number }[] }

export type Calendar = {
  rows: Row[]
  /** Every round not locked yet, in order. */
  rounds: Round[]
  /** The ranking of every season. None when it could not be loaded: the pages do without. */
  ranking?: SeasonRow[]
  /** The rounds locked before it gave no points. */
  resetAt: number
}

/** A round someone played. Without a player: nobody picked in time. */
export type Step = { idx: number; round: string; player?: string; country?: string | null; result: "won" | "lost" | null; points: number }

type PickRow = {
  entry_id: string
  round_id: string
  players: { name: string; country: string | null; player_results: { round_id: string; result: Step["result"] }[] } | null
  rounds: { idx: number; name: string; locks_at: string } | null
}

export type Person = {
  uid: string
  /** Where they stand, by tournament. */
  entries: Record<string, EntryStatus>
  /** By entry, like the two others. */
  picks: Record<string, PickRow[]>
  points: Record<string, EntryPoints>
  /** Mine only: with the picks made in advance, which nobody else sees. */
  lastPicks: Record<string, LastPick>
}

/** What someone did in a tournament. */
export type Run = { steps: Step[]; points: number; roundsWon: number; won: boolean; champion: boolean }

/** A tournament of the year, as someone plays it. */
export type Stop = Facts & { drawn: boolean; t: SeasonTournament; at?: Point; run?: Run }

export async function fetchCalendar(): Promise<Calendar> {
  const [rows, rounds, seasons, reset] = await Promise.all([
    supabase.from("tournaments").select("*, players(count), entries(count)").order("starts_at").order("name"),
    supabase.from("rounds").select("*").gt("locks_at", new Date().toISOString()).order("idx"),
    fetchSeasons().catch(() => undefined),
    fetchLastReset(),
  ])
  const error = rows.error ?? rounds.error
  if (error) throw new Error(error.message)
  return { rows: rows.data as Row[], rounds: rounds.data as Round[], ranking: seasons?.rows, resetAt: reset ? Date.parse(reset) : 0 }
}

export async function fetchPerson(uid: string, mine: boolean): Promise<Person> {
  const status = async () => {
    const { data, error } = await supabase.from("entry_status").select("*").eq("user_id", uid)
    if (error) throw new Error(error.message)
    return data as EntryStatus[]
  }
  const entries = status()
  const [list, lastPicks, points, picks] = await Promise.all([
    entries,
    mine ? entries.then(fetchLastPicks) : {},
    supabase.from("season_entry_points").select("*").eq("user_id", uid),
    fetchAll<PickRow>((a, b) =>
      supabase
        .from("picks")
        .select("entry_id, round_id, entries!inner(user_id), players(name, country, player_results(round_id, result)), rounds(idx, name, locks_at)")
        .eq("entries.user_id", uid)
        .order("entry_id")
        .order("round_id")
        .range(a, b),
    ),
  ])
  if (points.error) throw new Error(points.error.message)
  const byEntry: Person["picks"] = {}
  for (const pick of picks) (byEntry[pick.entry_id] ??= []).push(pick)
  return {
    uid,
    entries: Object.fromEntries(list.map((s) => [s.tournament_id, s])),
    picks: byEntry,
    points: Object.fromEntries((points.data as EntryPoints[]).map((x) => [x.entry_id, x])),
    lastPicks,
  }
}

/** The rounds someone played in a tournament, as far as they are locked: the same rules as entry_status (migration 0018). */
function stepsOf(row: Row, me: EntryStatus, picks: PickRow[], now: number, resetAt: number): Step[] {
  const count = roundsOfDraw(row.draw_size)
  const out = me.eliminated_round
  const steps = picks.flatMap(({ round_id, players, rounds }): Step[] => {
    const lock = rounds ? Date.parse(rounds.locks_at) : Infinity
    if (!rounds || lock > now || (out !== null && rounds.idx > out)) return []
    const result = rounds.idx === out ? "lost" : (players?.player_results.find((r) => r.round_id === round_id)?.result ?? null)
    return [{ idx: rounds.idx, round: rounds.name, player: players?.name, country: players?.country, result, points: result === "won" && lock > resetAt ? roundPoints(row.category, rounds.idx, count) : 0 }]
  })
  if (out !== null && !steps.some((s) => s.idx === out)) steps.push({ idx: out, round: roundNames(count)[out - 1] ?? "", result: "lost", points: 0 })
  return steps.sort((a, b) => a.idx - b.idx)
}

/** Every tournament as this person plays it, in order. */
export function stopsOf({ rows, rounds, resetAt }: Calendar, person: Person, now: number): Stop[] {
  return rows.map((row) => {
    const me = person.entries[row.id]
    const score = me && person.points[me.entry_id]
    const facts: Facts = { row, entries: row.entries[0]?.count, me, last: me && person.lastPicks[me.entry_id], points: score?.points, rounds: rounds.filter((r) => r.tournament_id === row.id) }
    const t = seasonTournament(facts, now)
    const steps = me && (row.status === "live" || row.status === "finished") ? stepsOf(row, me, person.picks[me.entry_id] ?? [], now, resetAt) : undefined
    return {
      ...facts,
      drawn: hasDraw(row),
      t,
      at: pointOf(t.name, row.test ? null : t.theme),
      run: steps && { steps, points: score?.points ?? 0, roundsWon: score?.rounds_won ?? 0, won: t.won, champion: !!score?.champion_correct },
    }
  })
}

/** The tour and me. It loads again when a round locks, as that changes where I stand. `joining`: to sign up from the page. */
export function useTour(uid: string, now: number) {
  const [data, setData] = useState<{ calendar: Calendar; me: Person } | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [state, setState] = useState<Omit<Joining, "join">>({})

  const refresh = useCallback(
    () => Promise.all([fetchCalendar(), fetchPerson(uid, true)]).then(([calendar, me]) => setData({ calendar, me }), (err: Error) => setError(err.message)),
    [uid],
  )
  useEffect(() => void refresh(), [refresh])
  const locked = data?.calendar.rounds.find((r) => Date.parse(r.locks_at) <= now)?.id
  useEffect(() => {
    if (locked) void refresh()
  }, [refresh, locked])

  async function join(tour: SeasonTournament) {
    // The button goes away with the news: the focus goes to its card, or to the first one.
    const card = document.activeElement?.closest("li, .card")
    setState({ busy: tour.id })
    try {
      const failed = await joinTournament(data!.calendar.rows.find((x) => x.id === tour.id)!)
      if (failed) return setState({ failed: { id: tour.id, message: failed } })
      // Who just joined is in, with no pick: nothing to ask the site.
      const entry: EntryStatus = { entry_id: "", tournament_id: tour.id, user_id: uid, alive: true, eliminated_round: null, rounds_survived: 0 }
      setData(
        (d) =>
          d && {
            me: { ...d.me, entries: { ...d.me.entries, [tour.id]: entry } },
            calendar: { ...d.calendar, rows: d.calendar.rows.map((x) => (x.id === tour.id ? { ...x, entries: [{ count: (x.entries[0]?.count ?? 0) + 1 }] } : x)) },
          },
      )
      setState({})
      requestAnimationFrame(() => (card?.isConnected ? card : document.querySelector("main"))?.querySelector<HTMLElement>("a, button")?.focus({ preventScroll: true }))
    } catch (err) {
      setState({ failed: { id: tour.id, message: (err as Error).message } })
    }
  }

  const retry = () => {
    setError(null)
    void refresh()
  }
  return { data, error, retry, joining: { ...state, join } satisfies Joining }
}
