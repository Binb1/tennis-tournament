import type { SeasonTournament } from "@/components/season/season"

/** Every word of the season page. In English for now; it moves to src/locales/tournaments.ts as it is. */

const count = (n: number, one: string, many: string) => `${n} ${n === 1 ? one : many}`
const ordinal = (n: number) => `${n}${["th", "st", "nd", "rd"][n % 100 > 10 && n % 100 < 14 ? 0 : n % 10] ?? "th"}`

export const TEXT = {
  title: "Tournaments",
  toDo: "To do",
  live: "Live",
  thisWeek: "This week",
  season: "Your season",
  year: "The year",
  list: "List",
  calendar: "Calendar",

  round: (round: number, rounds: number) => ["Final", "Semi-finals", "Quarter-finals"][rounds - round] ?? `Round ${round}`,
  shortRound: (round: number, rounds: number) => ["F", "SF", "QF"][rounds - round] ?? `R${round}`,
  left: "left",
  noPick: "No pick means you are out",
  pick: "Pick a player",
  change: "Change player",
  leftToChange: (left: string) => `${left} left to change`,
  playing: (stake: number) => `Playing now, +${stake} points if he wins`,
  won: (player: string, stake: number) => `${player} won, +${stake} points`,
  lost: (player: string) => `${player} lost`,
  outWith: (points: number) => `You are out with ${points} points`,

  none: "None",
  worth: (times: number) => `Points ×${times}`,

  points: (n: number) => count(n, "point", "points"),
  rank: (rank: number, players: number) => `${ordinal(rank)} of ${players}`,
  behind: (n: number, name: string) => `${n} behind ${name}`,
  ahead: "Number 1",

  tournaments: (n: number) => count(n, "tournament", "tournaments"),
  joinedCount: (n: number) => `${n} joined`,
  now: "Now",
  playingNow: "Playing now",
  joined: "Joined",
  skipped: "Skipped",
  notJoined: "Not joined",
  join: "Join",
  joinName: (name: string) => `Join ${name}`,
  leave: "Leave this tournament",
  youLeft: (name: string) => `You left ${name}`,
  undo: "Undo",

  youPlay: "You play",
  youDoNot: "You do not play",

  close: "Close",
  pointsPerRound: "Points per round",
  lastStanding: "Last one standing",
  steps: ["Quarter", "Semi", "Final"],
  stepWon: "won",
  onlyOnce: "Each player only once",
  yourPick: "Your pick",
  plays: (name: string) => `plays ${name}`,
  used: (round: number) => `Picked in round ${round}`,
}

/** For screen readers: where I stand in a tournament. */
export function stateOf(t: SeasonTournament, today: string, now: boolean) {
  if (now) return TEXT.playingNow
  if (t.points !== undefined) return `${t.result ?? ""}, ${TEXT.points(t.points)}`
  if (t.end < today) return TEXT.skipped
  return t.joined ? TEXT.joined : TEXT.notJoined
}
