import { roundsOf, type Run, type SeasonTournament } from "@/components/season/season"

/** Every word of the season page. In English for now; it moves to src/locales/tournaments.ts as it is. */

const count = (n: number, one: string, many: string) => `${n} ${n === 1 ? one : many}`
const ordinal = (n: number) => `${n}${["th", "st", "nd", "rd"][n % 100 > 10 && n % 100 < 14 ? 0 : n % 10] ?? "th"}`

export const TEXT = {
  title: "Tournaments",
  toDo: "To do",
  yourPick: "Your pick",
  live: "Live",
  over: (name: string) => `${name} is over for you`,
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
  upTo: (points: number) => `Up to ${points} points a win`,

  points: (n: number) => count(n, "point", "points"),
  rank: (rank: number) => ordinal(rank),
  ofPlayers: (n: number) => `of ${count(n, "player", "players")}`,
  /** `n`: my points less those of the other. */
  gap: (n: number, name: string) => (n === 0 ? `Level with ${name}` : `${count(Math.abs(n), "point", "points")} ${n < 0 ? "behind" : "ahead of"} ${name}`),
  playedOf: (n: number, all: number) => `${n} of ${all}`,
  playedWhat: "tournaments",
  played: "played",
  seasonSpoken: (first: string, last: string, n: number, all: number) => `The season, from ${first} to ${last}: ${n} of ${all} tournaments played`,

  tournaments: (n: number) => count(n, "tournament", "tournaments"),
  alreadyPlayed: "Already played",
  fromTo: (first: string, last: string) => (first === last ? first : `${first} to ${last}`),
  joinedCount: (n: number) => `${n} joined`,
  now: "Now",
  onNow: "On now",
  from: (day: string) => `From ${day}`,
  outIn: (round: number, rounds: number) => `Out in ${["the final", "the semis", "the quarters"][rounds - round] ?? `round ${round}`}`,
  last: "Last one standing",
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
  youWereLast: "You were the last one standing",
  bonus: "Bonus if you are the last one left",
  stepWon: "won",
  roundIn: (round: string, name: string) => `${round} in ${name}`,
  alreadyPicked: "Already picked",
  plays: (name: string) => `plays ${name}`,
}

/** How a tournament ended for me. */
export const resultOf = (t: SeasonTournament) => (t.outIn ? TEXT.outIn(t.outIn, roundsOf(t)) : TEXT.last)

/** Where I stand in a tournament. `run`: the one I play. */
export function stateOf(t: SeasonTournament, today: string, run?: Run) {
  if (t.id === run?.id) return run.moment === "out" ? TEXT.outIn(run.round, roundsOf(t)) : TEXT.joined
  if (t.points !== undefined) return resultOf(t)
  if (t.end < today) return TEXT.skipped
  return t.joined ? TEXT.joined : TEXT.notJoined
}
