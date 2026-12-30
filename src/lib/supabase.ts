import { createClient } from "@supabase/supabase-js"

import { locale, t } from "@/lib/i18n"
import type { Category } from "@/lib/scoring"

const url = import.meta.env.VITE_SUPABASE_URL || "https://placeholder.supabase.co"
const key = import.meta.env.VITE_SUPABASE_ANON_KEY || "missing-key"

export const supabase = createClient(url, key)

/* Row types (see supabase/migrations/0001_init.sql). */
export type TournamentStatus = "draft" | "registration" | "live" | "finished"

export type Profile = {
  id: string
  username: string
  is_admin: boolean
  deleted_at: string | null
  /** Public X (Twitter) handle, without "@" (migration 0006). */
  x_handle?: string | null
  /** Public Instagram handle, without "@" (migration 0006). */
  instagram_handle?: string | null
}

export type Tournament = {
  id: string
  name: string
  tour: "ATP" | "WTA"
  draw_size: number
  status: TournamentStatus
  starts_at: string | null
  external_id?: string | null
  /** Style (theme id) painted on this tournament's pages; null = the player's choice. */
  theme?: string | null
  /** Admin toggle: people can join while live (a round still open); missed rounds are waived. Migration 0009. */
  late_join: boolean
  /** Test tournament: only admins see it, no season points. Migration 0013. */
  test?: boolean
  /** 250 / 500 / Masters 1000 / Grand Chelem: weighs its season points (lib/scoring.ts). Migration 0014. */
  category: Category
  /** Host country, 3-letter code like players.country: the flag next to the name. Migration 0016. */
  country?: string | null
}

/** Joining: during registration, or while live with late sign-ups on and a round still open. */
export const canJoin = (t: Tournament, rounds: Round[], now: number) =>
  t.status === "registration" ||
  (t.status === "live" && t.late_join && rounds.some((r) => new Date(r.locks_at).getTime() > now))

export type Round = {
  id: string
  tournament_id: string
  idx: number
  name: string
  locks_at: string
  /** Lock set by the admin: the sync stops aligning it on the first scheduled match. Migration 0011. */
  locks_at_manual?: boolean
}
export type Player = {
  id: string
  name: string
  seed: number | null
  /** 3-letter country code as the API gives it (FRA, GER, SUI…), migration 0005. */
  country?: string | null
  /** World ranking, migration 0005. */
  ranking?: number | null
}
/** One bracket slot of a main round (migration 0005). Slot p of round k+1 is fed by slots 2p-1 and 2p of round k. */
export type Match = {
  id: string
  tournament_id: string
  round_id: string
  external_id: string
  player1_id: string | null
  player2_id: string | null
  winner_id: string | null
  scheduled_at: string | null
  /** Winner's score first: "6-4 3-6 7-6(5)", "w/o". */
  score: string | null
  status: "scheduled" | "live" | "done"
  position: number | null
}
export type PlayerResult = { player_id: string; round_id: string; result: "won" | "lost" | null }
export type Pick = { entry_id: string; round_id: string; player_id: string }
/** "Who wins the title?", open until round 1 locks (migration 0014). */
export type ChampionPick = { entry_id: string; player_id: string }
/** Admin "repêchage": a locked round without a pick that does not eliminate the entry. */
export type Waiver = { entry_id: string; round_id: string }
export type EntryStatus = {
  entry_id: string
  tournament_id: string
  user_id: string | null
  alive: boolean
  eliminated_round: number | null
  rounds_survived: number
}

/** Public name of a user: deleted accounts show as "utilisateur supprimé" (translated). */
export function displayName(p: { username: string; deleted_at: string | null } | null | undefined) {
  if (!p || p.deleted_at) return t("common.deletedUser")
  return p.username
}

export type Socials = { x_handle?: string | null; instagram_handle?: string | null }

/**
 * Normalise a social handle typed by a user: trims, strips a leading "@" and full profile URLs
 * (https://x.com/name, twitter.com/name, instagram.com/name/…). Returns null when empty.
 */
export function normaliseHandle(input: string): string | null {
  let h = input.trim()
  const url = h.match(/^(?:https?:\/\/)?(?:www\.|mobile\.|m\.)?(?:x|twitter|instagram)\.com\/(.*)$/i)
  if (url) h = url[1]
  h = h.split(/[/?#]/)[0].replace(/^@+/, "").trim()
  return h || null
}

export const HANDLE_RE = /^[A-Za-z0-9_.]{1,30}$/

export const xUrl = (h: string) => `https://x.com/${h}`
export const instagramUrl = (h: string) => `https://instagram.com/${h}`

/** Fetch every row of a query past the 1000-row API cap. */
export async function fetchAll<T>(
  query: (from: number, to: number) => PromiseLike<{ data: unknown; error: { message: string } | null }>,
): Promise<T[]> {
  const size = 1000
  const rows: T[] = []
  for (let from = 0; ; from += size) {
    const res = await query(from, from + size - 1)
    if (res.error) throw new Error(res.error.message)
    const data = res.data as T[] | null
    rows.push(...(data ?? []))
    if (!data || data.length < size) return rows
  }
}

/**
 * Withdrawn: once the draw of a tournament is out, a player in no match of it (replaced by a lucky loser) is out before
 * round 1, as in entry_status (migration 0018).
 */
export function withdrawnOf(playerIds: string[], matches: { player1_id: string | null; player2_id: string | null }[]): string[] {
  const inDraw = new Set(matches.flatMap((m) => [m.player1_id, m.player2_id]))
  return matches.length ? playerIds.filter((id) => !inDraw.has(id)) : []
}

/** Winning entry ids of finished tournaments: the entries still alive after the final (migration 0017). */
export async function fetchWinners(tournamentIds: string[]): Promise<Set<string>> {
  if (!tournamentIds.length) return new Set()
  const rows = await fetchAll<EntryStatus>((a, b) =>
    supabase.from("entry_status").select("*").in("tournament_id", tournamentIds).order("entry_id").range(a, b),
  )
  return new Set(rows.filter((r) => r.alive).map((r) => r.entry_id))
}

export type LastPick = {
  roundId: string
  roundIdx: number
  roundName: string
  player: string
  /** The player's 3-letter country code (his flag). */
  country: string | null
  result: "won" | "lost" | null
  /** The player of every round with a pick (by round id), queued ones included; not the queued ones already out: to pick again. */
  picked: Record<string, string>
}

/**
 * Latest pick of each entry, with the player's result in that round: the highest locked round (the result that
 * counts), else the next open round with a pick (queued picks for later rounds don't count). Picks queued after the
 * round an entry was eliminated in are ignored. Keyed by entry id.
 */
export async function fetchLastPicks(entries: EntryStatus[]): Promise<Record<string, LastPick>> {
  if (!entries.length) return {}
  const outAt = new Map(entries.map((e) => [e.entry_id, e.eliminated_round ?? Infinity]))
  type Row = Pick & { players: { name: string; country: string | null; tournament_id: string } | null; rounds: { idx: number; name: string; locks_at: string } | null }
  const p = await supabase
    .from("picks")
    .select("entry_id, round_id, player_id, players(name, country, tournament_id), rounds(idx, name, locks_at)")
    .in("entry_id", [...outAt.keys()])
  if (p.error) throw new Error(p.error.message)
  const now = Date.now()
  const locked = (x: Row) => !!x.rounds && Date.parse(x.rounds.locks_at) <= now
  const idx = (x: Row) => x.rounds?.idx ?? 0
  const better = (a: Row, b: Row) => (locked(a) !== locked(b) ? locked(a) : locked(a) ? idx(a) > idx(b) : idx(a) < idx(b))
  const last: Record<string, Row> = {}
  const all = (p.data as unknown as Row[]).filter((row) => idx(row) <= outAt.get(row.entry_id)!)
  for (const row of all) {
    const cur = last[row.entry_id]
    if (!cur || better(row, cur)) last[row.entry_id] = row
  }
  const rows = Object.values(last)
  if (!rows.length) return {}
  const queued = all.filter((x) => !locked(x))
  const draws = [...new Set(queued.map((x) => x.players?.tournament_id))]
  const [r, m] = await Promise.all([
    supabase
      .from("player_results")
      .select("player_id, round_id, result")
      .or(`round_id.in.(${rows.map((x) => x.round_id)}),result.eq.lost`)
      .in("player_id", [...rows, ...queued].map((x) => x.player_id)),
    draws.length ? fetchAll<Match>((a, b) => supabase.from("matches").select("*").in("tournament_id", draws).order("id").range(a, b)) : [],
  ])
  if (r.error) throw new Error(r.error.message)
  const results = r.data as PlayerResult[]
  const result = new Map(results.map((x) => [`${x.player_id}:${x.round_id}`, x.result]))
  // The same rule as `stale` on the page of the tournament.
  const lost = new Set(results.filter((x) => x.result === "lost").map((x) => x.player_id))
  for (const id of draws) {
    const players = queued.filter((x) => x.players?.tournament_id === id).map((x) => x.player_id)
    for (const player of withdrawnOf(players, m.filter((x) => x.tournament_id === id))) lost.add(player)
  }
  const picked: Record<string, Record<string, string>> = {}
  for (const x of all) if (locked(x) || !lost.has(x.player_id)) (picked[x.entry_id] ??= {})[x.round_id] = x.players?.name ?? "?"
  return Object.fromEntries(
    rows.map((x) => [
      x.entry_id,
      {
        roundId: x.round_id,
        roundIdx: x.rounds?.idx ?? 0,
        roundName: x.rounds?.name ?? "",
        player: x.players?.name ?? "?",
        country: x.players?.country ?? null,
        result: result.get(`${x.player_id}:${x.round_id}`) ?? null,
        picked: picked[x.entry_id] ?? {},
      },
    ]),
  )
}

/** Getters: each label is read in the current language. */
export const STATUS_LABEL: Readonly<Record<TournamentStatus, string>> = {
  get draft() {
    return t("common.statusDraft")
  },
  get registration() {
    return t("common.statusRegistration")
  },
  get live() {
    return t("common.statusLive")
  },
  get finished() {
    return t("common.statusFinished")
  },
}

/** A tournament row with its player count (`players(count)`), enough to know whether the draw is imported. */
export type WithDraw = Tournament & { players: { count: number }[] }

export const hasDraw = (t: WithDraw) => (t.players[0]?.count ?? 0) > 0

/**
 * Admin tournament list sections, by status. Registration only counts as open once the
 * draw is imported. Rows come latest first (starts_at desc); upcoming sections flip to soonest first.
 * `drafts`: admin only, drafts after the upcoming ones.
 */
export type TournamentGroup = "open" | "live" | "upcoming" | "drafts" | "finished"

export function groupTournaments<T extends WithDraw>(rows: T[], drafts = false): { key: TournamentGroup; title: string; list: T[] }[] {
  const groups: { key: TournamentGroup; title: string; match: (t: T) => boolean; latestFirst?: boolean }[] = [
    { key: "open", title: t("common.groupOpen"), match: (x) => x.status === "registration" && hasDraw(x) },
    { key: "live", title: t("common.groupLive"), match: (x) => x.status === "live" },
    { key: "upcoming", title: t("common.groupUpcoming"), match: (x) => x.status === "registration" && !hasDraw(x) },
    ...(drafts ? [{ key: "drafts" as const, title: t("common.groupDrafts"), match: (x: T) => x.status === "draft" }] : []),
    { key: "finished", title: t("common.groupFinished"), match: (x) => x.status === "finished", latestFirst: true },
  ]
  return groups
    .map((g) => {
      const list = rows.filter(g.match)
      return { key: g.key, title: g.title, list: g.latestFirst ? list : list.reverse() }
    })
    .filter((g) => g.list.length > 0)
}

/** Registration without an imported draw is shown as "upcoming", not "open". */
export const statusLabel = (status: TournamentStatus, hasDraw: boolean) =>
  status === "registration" && !hasDraw ? t("common.statusNoDraw") : STATUS_LABEL[status]

export function formatDate(iso: string | null, withTime = false) {
  if (!iso) return t("common.dateTbd")
  return new Date(iso).toLocaleString(locale(), {
    weekday: withTime ? "long" : undefined,
    day: "numeric",
    month: "long",
    year: withTime ? undefined : "numeric",
    hour: withTime ? "2-digit" : undefined,
    minute: withTime ? "2-digit" : undefined,
  })
}
