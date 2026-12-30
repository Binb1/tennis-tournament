import type { CSSProperties } from "react"

import type { Crowd } from "@/components/season/arena"
import { CATEGORIES, multiplier, roundPoints, type Category } from "@/lib/scoring"
import type { ThemeId } from "@/lib/theme"

/** The parts of the season, in order: the colour of a tournament (index.css, --court-…). */
export const COURTS = ["australia", "sunshine", "clay", "grass", "summer", "asia", "indoor"] as const
export type Court = (typeof COURTS)[number]

export type SeasonTournament = {
  id: string
  /** The official one, without the year: "Internazionali BNL d'Italia". It also finds its stadium (arenas.ts). */
  name: string
  /** Where it is, short enough for a tile of the calendar: "Rome". */
  place: string
  /** Its own colours, for the Grand Slams and the Masters 1000. */
  theme?: ThemeId
  category: Category
  court: Court
  /** "2027-05-16". */
  start: string
  end: string
  /** Default: from its category. */
  rounds?: number
  joined: boolean
  /** Once played: my points, and the round where I went out (none: I was the last one standing). */
  points?: number
  outIn?: number
}

export type Moment = "empty" | "picked" | "live" | "won" | "out"

/** Where I am in the tournament being played. */
export type Run = {
  id: string
  /** `empty`: I must pick. `picked`: my player waits for his match. `won`: he went through, I must pick again. */
  moment: Moment
  /** The round to pick, or in play. From 1. */
  round: number
  player?: string
  /** Time left to pick, or to change: ["4 h", "59 min"], ["42", "min"]. The first part is written big. */
  left?: [string, string]
  points: number
  /** Points of his match. */
  stake: number
}

/** `rank`: none before I have points. `rival`: number 1; or the second one, when I am number 1. */
export type Standing = { points: number; rank?: number; players: number; rival?: { name: string; points: number } }

export type Choice = { name: string; plays: string }

/* ---------- dates ---------- */

const date = (iso: string) => new Date(`${iso}T12:00:00`)
const format = (iso: string, options: Intl.DateTimeFormatOptions) => date(iso).toLocaleDateString("en-GB", options)

export const dayOf = (iso: string) => String(date(iso).getDate())
export const monthOf = (iso: string) => format(iso, { month: "long" })
/** "4 January". */
export const dayAndMonth = (iso: string) => `${dayOf(iso)} ${monthOf(iso)}`
export const shortMonth = (iso: string) => format(iso, { month: "short" }).slice(0, 3)

/** "16–22 May", "23 May – 6 Jun": never cut over two lines. */
export function datesOf({ start, end }: SeasonTournament) {
  const same = start.slice(0, 7) === end.slice(0, 7)
  const text = same ? `${dayOf(start)}–${dayOf(end)} ${shortMonth(end)}` : `${dayOf(start)} ${shortMonth(start)} – ${dayOf(end)} ${shortMonth(end)}`
  return text.replaceAll(" ", "\u00a0").replace("–", "\u2060–\u2060")
}

/* ---------- one tournament ---------- */

export const isSlam = (t: SeasonTournament) => t.category === "grand_slam"
export const isPast = (t: SeasonTournament, today: string) => t.end < today
/** Being played, by me or not. */
export const isOn = (t: SeasonTournament, today: string) => t.start <= today && t.end >= today
/** Now, or in the next 7 days: the rule of the site's "This week". */
export const isThisWeek = (t: SeasonTournament, today: string) => !isPast(t, today) && date(t.start).getTime() - date(today).getTime() < 7 * 24 * 3600e3

const ROUNDS: Record<Category, number> = { atp250: 5, atp500: 5, masters1000: 7, grand_slam: 7 }
export const roundsOf = (t: SeasonTournament) => t.rounds ?? ROUNDS[t.category]
/** Points of each round, from the first one. */
export const ladder = (t: SeasonTournament) => Array.from({ length: roundsOf(t) }, (_, i) => roundPoints(t.category, i + 1, roundsOf(t)))

/** The mood of its stadium, as in the app: everyone is there while it is played or when I won it; the lights go down when I am out or when it is over. */
export function crowdOf(t: SeasonTournament, today: string, run?: Run): Crowd {
  if (t.id === run?.id && run.moment === "out") return "out"
  if (isOn(t, today)) return "full"
  if (!isPast(t, today)) return "day"
  return t.points !== undefined && !t.outIn ? "full" : "out"
}

/* ---------- months ---------- */

export type Month = { key: string; name: string; list: SeasonTournament[]; court: Court }

/** A tournament is in the month where it starts; while it is played, in this month, even if it started in the one before. */
export function monthsOf(all: SeasonTournament[], today: string): Month[] {
  const keyOf = (t: SeasonTournament) => (isOn(t, today) ? today : t.start).slice(0, 7)
  const keys = [...new Set(all.map(keyOf))].sort()
  return keys.map((key) => {
    const list = all.filter((t) => keyOf(t) === key)
    return { key, name: monthOf(`${key}-01`), list, court: mainCourt(list) }
  })
}

/** The court that weighs most in the points of a month. */
function mainCourt(list: SeasonTournament[]): Court {
  const weight = (court: Court) => list.reduce((sum, t) => sum + (t.court === court ? multiplier(t.category) : 0), 0)
  return COURTS.reduce((best, court) => (weight(court) > weight(best) ? court : best))
}

/** How many of each category, only those there are. */
export const countCategories = (list: SeasonTournament[]) =>
  CATEGORIES.map(({ id }) => ({ id, count: list.filter((t) => t.category === id).length })).filter((c) => c.count)

export const sumPoints = (list: SeasonTournament[]) => list.reduce((sum, t) => sum + (t.points ?? 0), 0)

/** The colour of a court, bright enough for a thin line. */
export const bright = (court: Court) => `color-mix(in oklab, var(--court-${court}) 70%, white)`

/** The colour of a glass slab: the court of a tournament. */
export const slab = (court: Court) => ({ "--slab": `var(--court-${court})` }) as CSSProperties
