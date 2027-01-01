import { isOn, seasonTournament, type Facts, type SeasonTournament } from "@/components/season/season"
import { roundPoints, roundsOfDraw } from "@/lib/scoring"
import type { Round } from "@/lib/supabase"

/** A tournament that waits for me, or where I wait. */
export type Play = {
  t: SeasonTournament
  /**
   * `join`: sign-ups are open and the draw is out. `next`: no draw yet, it comes next. `pick`: I must pick. `live`: the round of my player is on. `picked`: my player waits for his match.
   * `won`: he went through, the next round is not open yet. `waiting`: nothing to say but that I am still in.
   */
  moment: "join" | "next" | "pick" | "live" | "picked" | "won" | "waiting"
  /** The round to pick, or of my pick. */
  round?: { idx: number; name: string }
  player?: string
  /** Known for the player of my last pick. */
  country?: string | null
  /** Time left to pick, or to change, in ms. */
  left: number
  /** Points of the round. */
  stake: number
  /** My player won his last round: who, for how much, and the key of that moment. */
  win?: { player: string; points: number }
}

/** Picks are open during registration (round 1 only) and live. */
const pickable = ({ row, rounds }: Facts, now: number): Round | undefined => {
  const open = rounds.find((r) => Date.parse(r.locks_at) > now)
  return open && (row.status === "live" || open.idx === 1) ? open : undefined
}

export function playOf(facts: Facts & { drawn: boolean }, now: number): Play | undefined {
  const { row, me, last, drawn } = facts
  if (row.status !== "live" && row.status !== "registration") return
  const t = seasonTournament(facts, now)
  const pointsOf = (idx: number) => roundPoints(row.category, idx, roundsOfDraw(row.draw_size))
  if (me && !me.alive) return
  if (!me) return t.joinable && (drawn || row.status === "live") ? { t, moment: "join", left: 0, stake: 0 } : undefined

  const open = pickable(facts, now)
  // The round of my last pick is locked: his match is on, or over.
  const locked = last && (!open || last.roundIdx < open.idx) ? last : undefined
  const mine = last && { round: { idx: last.roundIdx, name: last.roundName }, player: last.player, country: last.country, stake: pointsOf(last.roundIdx) }
  const base = { t, left: 0, stake: 0 }

  const win = locked?.result === "won" ? { player: locked.player, points: pointsOf(locked.roundIdx) } : undefined
  if (open && drawn) {
    const player = last?.picked[open.id]
    const next = { t, round: open, player, country: last?.roundId === open.id ? last.country : undefined, left: Date.parse(open.locks_at) - now, stake: pointsOf(open.idx), win }
    if (!player) return { ...next, moment: "pick" }
    if (!locked || locked.result) return { ...next, moment: "picked" }
  }
  if (locked && !locked.result) return { ...base, ...mine, moment: "live" }
  if (row.status === "live") return { ...base, round: win && mine?.round, win, moment: win ? "won" : "waiting" }
}

const DAY = 24 * 3600e3
/** How long before its first tournament a week shows up: long enough to sign up, whatever day I come by. */
const AHEAD = 7 * DAY

/** The number of the week of a day. A week of tennis goes from Sunday to Saturday: some tournaments start the day before the others. */
function weekNumber(ms: number) {
  const day = new Date(ms)
  return Math.floor((Date.UTC(day.getFullYear(), day.getMonth(), day.getDate()) / DAY + 4) / 7)
}

/** `ahead`: 0 is this week, 1 the next one. */
export type Week = { ahead: number; plays: Play[] }

/**
 * Everything I play or can join, week by week: this one, then each one that starts soon, whole. With nothing to pick and nothing
 * soon, the next week there is, however far. In a week the picks to make come first, soonest lock first.
 */
export function weeksOf(all: (Facts & { drawn: boolean })[], now: number): Week[] {
  const today = weekNumber(now)
  const weeks = new Map<number, Play[]>()
  for (const facts of all) {
    const play = playOf(facts, now) ?? comingOf(facts, now)
    if (!play) continue
    const { start } = play.t
    const ahead = isOn(play.t) || !start ? 0 : Math.max(0, weekNumber(start.getTime()) - today)
    weeks.set(ahead, [...(weeks.get(ahead) ?? []), play])
  }
  const list = [...weeks].map(([ahead, plays]) => ({ ahead, plays })).sort((a, b) => a.ahead - b.ahead)
  const picks = (week: Week) => week.plays.some((p) => p.moment === "pick")
  const soon = (week: Week) => !week.ahead || picks(week) || week.plays.some((p) => p.t.start!.getTime() - now < AHEAD)
  const coming = (week: Week) => week.plays.some((p) => !isOn(p.t))
  const next = list.some(picks) || list.some((week) => soon(week) && coming(week)) ? undefined : list.find(coming)
  return list
    .filter((week) => soon(week) || week === next)
    .map((week) => ({ ...week, plays: week.plays.sort((a, b) => Number(b.moment === "pick") - Number(a.moment === "pick") || (a.left || Infinity) - (b.left || Infinity) || 0) }))
}

/** Nothing to do in it yet but to join: its draw is not out. */
function comingOf(facts: Facts, now: number): Play | undefined {
  const { row, me } = facts
  if (row.status !== "registration" || !row.starts_at || (me && !me.alive)) return
  return { t: seasonTournament(facts, now), moment: "next", left: 0, stake: 0 }
}
