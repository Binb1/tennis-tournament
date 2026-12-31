import { locale, roundName, t, type MsgKey } from "@/lib/i18n"
import { roundPoints } from "@/lib/scoring"
import {
  fetchAll,
  supabase,
  withdrawnOf,
  type ChampionPick,
  type EntryStatus,
  type Match,
  type Pick,
  type Waiver,
  type Player,
  type PlayerResult,
  type Round,
  type Tournament,
} from "@/lib/supabase"

/** What the page of a tournament knows: what it reads, and all that follows from it. */

export type EntryRow = {
  id: string
  user_id: string | null
  profiles: { username: string; deleted_at: string | null; x_handle?: string | null; instagram_handle?: string | null } | null
}
export type Data = {
  t: Tournament
  rounds: Round[]
  players: Player[]
  results: PlayerResult[]
  entries: EntryRow[]
  statuses: EntryStatus[]
  picks: Pick[]
  waivers: Waiver[]
  matches: Match[]
  champions: ChampionPick[]
  /** My season points in this tournament so far (0 when not joined). */
  myPoints: number
}
export type ChipState = "won" | "lost" | "pending" | "missing" | "waived" | "open"
export type TrailStep = { round: Round; state: ChipState; player?: Player }

export async function load(id: string, uid: string | undefined): Promise<Data> {
  const { data: tour, error } = await supabase.from("tournaments").select("*").eq("id", id).maybeSingle()
  if (error) throw new Error(error.message)
  if (!tour) throw new Error(t("tournament.notFound"))
  const r = await supabase.from("rounds").select("*").eq("tournament_id", id).order("idx")
  if (r.error) throw new Error(r.error.message)
  const rounds = r.data as Round[]
  const roundIds = rounds.map((x) => x.id)
  const [players, results, entries, statuses, picks, waivers, matches, champions, myPoints] = await Promise.all([
    fetchAll<Player>((a, b) => supabase.from("players").select("id, name, seed, country, ranking").eq("tournament_id", id).order("name").range(a, b)),
    fetchAll<PlayerResult>((a, b) =>
      supabase.from("player_results").select("player_id, round_id, result").in("round_id", roundIds).order("player_id").order("round_id").range(a, b),
    ),
    fetchAll<EntryRow>((a, b) =>
      supabase.from("entries").select("id, user_id, profiles(username, deleted_at, x_handle, instagram_handle)").eq("tournament_id", id).order("joined_at").order("id").range(a, b),
    ),
    fetchAll<EntryStatus>((a, b) => supabase.from("entry_status").select("*").eq("tournament_id", id).order("entry_id").range(a, b)),
    fetchAll<Pick>((a, b) =>
      supabase.from("picks").select("entry_id, round_id, player_id").in("round_id", roundIds).order("entry_id").order("round_id").range(a, b),
    ),
    fetchAll<Waiver>((a, b) => supabase.from("pick_waivers").select("entry_id, round_id").in("round_id", roundIds).order("entry_id").order("round_id").range(a, b)),
    fetchAll<Match>((a, b) => supabase.from("matches").select("*").eq("tournament_id", id).order("id").range(a, b)),
    fetchAll<ChampionPick>((a, b) =>
      supabase.from("champion_picks").select("entry_id, player_id, entries!inner(tournament_id)").eq("entries.tournament_id", id).order("entry_id").range(a, b),
    ),
    // My season points here so far (season_entry_points: counts from the last reset; no row = nothing counted yet).
    uid
      ? supabase.from("season_entry_points").select("points").eq("tournament_id", id).eq("user_id", uid).maybeSingle()
      : Promise.resolve({ data: null, error: null }),
  ])
  if (myPoints.error) throw new Error(myPoints.error.message)
  return {
    t: tour as Tournament,
    rounds,
    players,
    results,
    entries,
    statuses,
    picks,
    waivers,
    matches,
    champions,
    myPoints: (myPoints.data as { points: number } | null)?.points ?? 0,
  }
}

/* ------------------------------------------------------------------ */
/* Derived state: everything is computed from picks + results.         */

export function derive(data: Data, uid: string | undefined, now: number) {
  const result = new Map(data.results.map((r) => [`${r.player_id}:${r.round_id}`, r.result]))
  const playerById = new Map(data.players.map((p) => [p.id, p]))
  const roundByIdx = new Map(data.rounds.map((r) => [r.idx, r]))
  const statusByEntry = new Map(data.statuses.map((s) => [s.entry_id, s]))
  const idxOf = new Map(data.rounds.map((r) => [r.id, r.idx]))

  const lostRound = new Map<string, number>()
  for (const r of data.results) {
    const idx = idxOf.get(r.round_id)
    if (r.result === "lost" && idx && idx < (lostRound.get(r.player_id) ?? Infinity)) lostRound.set(r.player_id, idx)
  }
  // Withdrawn: lost at 0, as in entry_status.
  for (const id of withdrawnOf(data.players.map((p) => p.id), data.matches)) if (!lostRound.has(id)) lostRound.set(id, 0)

  const picksByEntry = new Map<string, Map<string, string>>()
  for (const p of data.picks) {
    if (!picksByEntry.has(p.entry_id)) picksByEntry.set(p.entry_id, new Map())
    picksByEntry.get(p.entry_id)!.set(p.round_id, p.player_id)
  }

  /** Result of a pick: a player who already lost in an earlier round never plays this one, so the pick is lost. */
  const pickResult = (pid: string, r: Round): "won" | "lost" | undefined =>
    result.get(`${pid}:${r.id}`) ?? ((lostRound.get(pid) ?? Infinity) < r.idx ? "lost" : undefined)

  const locked = (r: Round) => new Date(r.locks_at).getTime() <= now
  const waived = new Set(data.waivers.map((w) => `${w.entry_id}:${w.round_id}`))
  /** A locked round without a pick: "repêché" when the admin waived it, else out. */
  const noPick = (entryId: string, r: Round): ChipState => (waived.has(`${entryId}:${r.id}`) ? "waived" : "missing")
  const currentRound = data.rounds.find((r) => !locked(r)) ?? null

  function trail(entryId: string): TrailStep[] {
    const picks = picksByEntry.get(entryId)
    const out = statusByEntry.get(entryId)?.eliminated_round ?? Infinity
    return data.rounds
      .filter((r) => r.idx <= out && (locked(r) || r.id === currentRound?.id))
      .map((round): TrailStep => {
        const pid = picks?.get(round.id)
        const player = pid ? playerById.get(pid) : undefined
        if (!pid) return { round, state: locked(round) ? noPick(entryId, round) : "open" }
        const res = pickResult(pid, round)
        return { round, player, state: res === "won" ? "won" : res === "lost" ? "lost" : "pending" }
      })
  }

  const livePicks = data.picks.filter((p) => {
    const out = statusByEntry.get(p.entry_id)?.eliminated_round
    return out == null || (idxOf.get(p.round_id) ?? 0) <= out
  })

  const myEntry = data.entries.find((e) => e.user_id && e.user_id === uid) ?? null
  const myStatus = myEntry ? statusByEntry.get(myEntry.id) ?? null : null
  const myPicks = myEntry ? picksByEntry.get(myEntry.id) ?? new Map<string, string>() : new Map<string, string>()

  // A player's match in a round: "<round id>:<player id>" -> match.
  const matchOf = new Map<string, Match>()
  for (const m of data.matches) {
    if (m.player1_id) matchOf.set(`${m.round_id}:${m.player1_id}`, m)
    if (m.player2_id) matchOf.set(`${m.round_id}:${m.player2_id}`, m)
  }

  // Each player's first bracket slot (round idx, position). Slot p of round k feeds slot ceil(p/2) of round k+1.
  const slotOf = new Map<string, { k: number; p: number }>()
  for (const m of data.matches) {
    const k = idxOf.get(m.round_id)
    if (!k || !m.position) continue
    for (const pid of [m.player1_id, m.player2_id]) {
      if (pid && k < (slotOf.get(pid)?.k ?? Infinity)) slotOf.set(pid, { k, p: m.position })
    }
  }
  // Byes: the draw lists them as a done match scored "bye", the other side empty. A player with a bye in a round, or
  // whose first real match is in a later round, has nothing to win there (make_pick refuses him, migration 0016).
  const byes = new Set<string>()
  const firstMatch = new Map<string, number>()
  for (const m of data.matches) {
    const k = idxOf.get(m.round_id)
    if (!k) continue
    const bye = m.score?.toLowerCase() === "bye"
    for (const pid of [m.player1_id, m.player2_id]) {
      if (!pid) continue
      if (bye) byes.add(`${m.round_id}:${pid}`)
      else if (k < (firstMatch.get(pid) ?? Infinity)) firstMatch.set(pid, k)
    }
  }
  const exempt = (pid: string, r: Round) => byes.has(`${r.id}:${pid}`) || (firstMatch.get(pid) ?? 0) > r.idx
  const lastIdx = Math.max(0, ...data.rounds.map((r) => r.idx))
  /** Season points for winning a round (lib/scoring.ts). */
  const pointsOf = (r: Round) => roundPoints(data.t.category, r.idx, lastIdx)

  // Champion prediction: open until round 1 locks; the title goes to the winner of the last round.
  const firstRound = roundByIdx.get(1)
  const championOpen =
    (data.t.status === "registration" || data.t.status === "live") && !!firstRound && !locked(firstRound)
  const finalRound = roundByIdx.get(lastIdx)
  const champion = finalRound ? data.results.find((r) => r.round_id === finalRound.id && r.result === "won")?.player_id : undefined
  const championOf = new Map(data.champions.map((c) => [c.entry_id, c.player_id]))
  /** Result of a prediction: right once the final is won, wrong as soon as the player loses. */
  const championResult = (pid: string): "won" | "lost" | undefined =>
    champion ? (champion === pid ? "won" : "lost") : lostRound.has(pid) ? "lost" : undefined
  /** Round idx in which two players would face each other, or null when unknown. */
  const meetRound = (a: string, b: string) => {
    const sa = slotOf.get(a)
    const sb = slotOf.get(b)
    if (!sa || !sb) return null
    for (let k = Math.max(sa.k, sb.k); k <= lastIdx; k++) {
      if (Math.ceil(sa.p / 2 ** (k - sa.k)) === Math.ceil(sb.p / 2 ** (k - sb.k))) return k
    }
    return null
  }

  /** My path in the bracket: a player picked for round k wins each of his slots up to k. "<round id>:<pos>" -> player. */
  const myPath = new Map<string, string>()
  for (const [rid, pid] of myPicks) {
    const sp = slotOf.get(pid)
    const k = idxOf.get(rid)
    if (!sp || !k) continue
    for (let j = sp.k; j <= k; j++) {
      const r = roundByIdx.get(j)
      if (r) myPath.set(`${r.id}:${Math.ceil(sp.p / 2 ** (j - sp.k))}`, pid)
    }
  }

  return { result, playerById, picksByEntry, livePicks, exempt, meetRound, myPath, roundByIdx, statusByEntry, lostRound, pickResult, currentRound, locked, noPick, trail, myEntry, myStatus, myPicks, matchOf, pointsOf, championOpen, championOf, championResult }
}
export type Derived = ReturnType<typeof derive>

/** Rounds still open, when picks are: registration and live, every round not locked yet. */
export const openRoundsOf = (data: Data, d: Derived) =>
  data.t.status === "live" || data.t.status === "registration" ? data.rounds.filter((r) => !d.locked(r)) : []

/**
 * Where a bracket starts: the first round not fully played (the rounds before it are history, in "Mon parcours" and the
 * list view). A finished tournament starts at the quarter-finals.
 */
export function inPlayFrom(data: Data) {
  const i = data.rounds.findIndex((r) => {
    const ms = data.matches.filter((m) => m.round_id === r.id)
    return ms.length === 0 || ms.some((m) => m.status !== "done")
  })
  return i >= 0 ? Math.min(i, data.rounds.length - 1) : Math.max(0, data.rounds.length - 3)
}

/* ------------------------------------------------------------------ */
/* Words                                                               */

/** A round by its number: "Round 3". */
export const roundAt = (d: Derived, idx: number) => {
  const name = d.roundByIdx.get(idx)?.name
  return name ? roundName(name) : t("tournament.roundN", { n: idx })
}

export const CHIP_LABEL: Record<ChipState, MsgKey> = {
  won: "shell.resultWon",
  lost: "shell.resultLost",
  pending: "tournament.chipPending",
  missing: "tournament.chipMissing",
  waived: "tournament.chipWaived",
  open: "tournament.chipOpen",
}

/** 1 -> "1er" / "1st" / "1.º": the ordinal suffix from the language's ordinal plural rules. */
const ORDINAL: Record<Intl.LDMLPluralRule, MsgKey> = {
  zero: "tournament.ordOther",
  one: "tournament.ordOne",
  two: "tournament.ordTwo",
  few: "tournament.ordFew",
  many: "tournament.ordOther",
  other: "tournament.ordOther",
}
export const ordinal = (n: number) => `${n}${t(ORDINAL[new Intl.PluralRules(locale(), { type: "ordinal" }).select(n)])}`

/** "Carlos Alcaraz" -> "Alcaraz". */
export const shortName = (name: string) => name.trim().split(/\s+/).pop() ?? name
