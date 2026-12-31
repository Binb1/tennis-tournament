import { seasonTournament, whenWords, type Facts, type SeasonTournament } from "@/components/season/season"
import { roundPoints, roundsOfDraw } from "@/lib/scoring"
import type { Round } from "@/lib/supabase"

/** A tournament that waits for me, or where I wait. */
export type Play = {
  t: SeasonTournament
  /**
   * `join`: sign-ups are open and the draw is out. `next`: nothing to do yet, it comes next. `pick`: I must pick. `live`: the round of my player is on. `picked`: my player waits for his match.
   * `won`: he went through, the next round is not open yet. `waiting`: nothing to say but that I am still in.
   */
  moment: "join" | "next" | "pick" | "live" | "picked" | "won" | "waiting" | "out"
  /** The round to pick, or of my pick. */
  round?: { idx: number; name: string }
  player?: string
  /** Time left to pick, or to change, in ms. */
  left: number
  /** Points of the round. */
  stake: number
  /** My player won his last round: who, for how much, and the key of that moment. */
  win?: { player: string; points: number; id: string }
}

/** Picks are open during registration (round 1 only) and live. */
const pickable = ({ row, rounds }: Facts, now: number): Round | undefined => {
  const open = rounds.find((r) => Date.parse(r.locks_at) > now)
  return open && (row.status === "live" || open.idx === 1) ? open : undefined
}

function playOf(facts: Facts & { drawn: boolean }, now: number): Play | undefined {
  const { row, me, last, drawn } = facts
  if (row.status !== "live" && row.status !== "registration") return
  const t = seasonTournament(facts, now)
  const pointsOf = (idx: number) => roundPoints(row.category, idx, roundsOfDraw(row.draw_size))
  if (!me) return row.status === "registration" && drawn ? { t, moment: "join", left: 0, stake: 0 } : undefined

  const open = pickable(facts, now)
  // The round of my last pick is locked: his match is on, or over.
  const locked = last && (!open || last.roundIdx < open.idx) ? last : undefined
  const mine = last && { round: { idx: last.roundIdx, name: last.roundName }, player: last.player, stake: pointsOf(last.roundIdx) }
  const base = { t, left: 0, stake: 0 }
  if (!me.alive) return row.status === "live" ? { ...base, ...(last?.roundIdx === me.eliminated_round && mine), moment: "out" } : undefined

  const win = locked?.result === "won" ? { player: locked.player, points: pointsOf(locked.roundIdx), id: `won:card:${me.entry_id}:${locked.roundId}` } : undefined
  if (open && drawn) {
    const player = last?.picked[open.id]
    const next = { t, round: open, player, left: Date.parse(open.locks_at) - now, stake: pointsOf(open.idx), win }
    if (!player) return { ...next, moment: "pick" }
    if (!locked || locked.result) return { ...next, moment: "picked" }
  }
  if (locked && !locked.result) return { ...base, ...mine, moment: "live" }
  if (row.status === "live") return { ...base, round: win && mine?.round, win, moment: win ? "won" : "waiting" }
}

/**
 * What to do now, as in the app: the picks to make, soonest lock first. With none, the tournaments I play, the ones I am out
 * of, then the ones to join, else the one that comes next.
 */
export function playsOf(all: (Facts & { drawn: boolean })[], now: number): Play[] {
  const plays = all.flatMap((facts) => playOf(facts, now) ?? [])
  const picks = plays.filter((p) => p.moment === "pick").sort((a, b) => a.left - b.left)
  if (picks.length) return picks
  const of = (test: (p: Play) => boolean) => plays.filter(test)
  const out = of((p) => p.moment === "out")
  const playing = of((p) => p.moment !== "out" && p.moment !== "join")
  const toJoin = of((p) => p.moment === "join")
  return [...playing, ...out, ...(toJoin.length ? toJoin : nextOf(all, plays, now))]
}

/** What comes next: my next tournament, else the next one. Nothing when it is there already, with my pick. */
function nextOf(all: Facts[], plays: Play[], now: number): Play[] {
  const coming = all
    .filter(({ row }) => row.status === "registration" && !row.test && row.starts_at && whenWords(new Date(row.starts_at), now))
    .sort((a, b) => a.row.starts_at!.localeCompare(b.row.starts_at!) || a.row.name.localeCompare(b.row.name))
  const next = coming.find((facts) => facts.me) ?? coming[0]
  return !next || plays.some((p) => p.t.id === next.row.id) ? [] : [{ t: seasonTournament(next, now), moment: "next", left: 0, stake: 0 }]
}
