import type { CSSProperties } from "react"

import type { Crowd } from "@/components/season/arena"
import { lookOf, surfaceKind } from "@/components/season/arenas"
import { COURTS, courtOf, placeOf, type Court } from "@/components/season/places"
import { locale, roundName, t as text } from "@/lib/i18n"
import { CATEGORIES, categoryOf, multiplier, roundNames, roundsOfDraw, type Category } from "@/lib/scoring"
import { canJoin, STATUS_LABEL, type EntryStatus, type LastPick, type Round, type Tournament } from "@/lib/supabase"

/** A tournament, ready to show. */
export type SeasonTournament = {
  id: string
  /** The official one, without the year of its season: "Internazionali BNL d'Italia". It also finds its stadium (arenas.ts). */
  name: string
  /** Where it is, short enough for a tile of the calendar: "Rome". */
  place: string
  theme: string | null
  category: Category
  court: Court
  /** What it is played on: the same, but for the clay of July. The colour of its card. */
  ground: Court
  status: Tournament["status"]
  /** None: date to come. */
  start?: Date
  /** "Test" or "Draft": only the admins see it, and it does not count. */
  mark?: string
  joined: boolean
  /** I can join it now. */
  joinable: boolean
  /** Where I stand in it: "Joined", "Out · Quarter-finals". */
  state: string
  out: boolean
  won: boolean
  /** How many of us play it. */
  entries: number
  /** What it gave me so far. */
  points?: number
}

/** What the site knows about a tournament and me. */
export type Facts = {
  row: Tournament
  entries?: number
  me?: EntryStatus
  last?: LastPick
  points?: number
  /** Its rounds that were not locked when the page loaded, in order. */
  rounds: Round[]
}

export function seasonTournament({ row, entries = 0, me, last, points, rounds }: Facts, now: number): SeasonTournament {
  const theme = row.theme ?? null
  const start = row.starts_at ? new Date(row.starts_at) : undefined
  const name = start && row.name.endsWith(` ${start.getFullYear()}`) ? row.name.slice(0, -5) : row.name
  const joinable = !me && canJoin(row, rounds, now)
  const category = categoryOf(row.category).id
  const court = courtOf(theme, start)
  const kind = surfaceKind(lookOf({ name, theme, category }).court)
  return {
    id: row.id,
    name,
    place: placeOf(name, row.test ? null : theme),
    theme,
    category,
    court,
    ground: kind !== "hard" ? kind : court === "clay" || court === "grass" ? "summer" : court,
    status: row.status,
    start,
    mark: row.test ? text("tournaments.test") : row.status === "draft" ? STATUS_LABEL.draft : undefined,
    joined: !!me,
    joinable,
    state: me ? myState(row, me, last) : joinable && row.status === "live" ? text("tournaments.lateJoinOpen") : text("tournaments.notJoined"),
    out: !!me && !me.alive,
    // Still in after the final (migration 0017).
    won: !!me?.alive && row.status === "finished",
    entries,
    points,
  }
}

function myState(row: Tournament, me: EntryStatus, last?: LastPick) {
  if (row.status === "registration") return text("tournaments.stateJoined")
  if (me.alive) return row.status === "finished" ? text("tournaments.stateWinner") : text("tournaments.stateAlive")
  if (me.eliminated_round && last?.roundIdx !== me.eliminated_round) return text("tournaments.noPickAtLock")
  const round = roundNames(roundsOfDraw(row.draw_size))[(me.eliminated_round ?? 0) - 1]
  return [text("tournaments.stateOut"), round && roundName(round)].filter(Boolean).join(" · ")
}

/* ---------- dates ---------- */

const format = (date: Date, options: Intl.DateTimeFormatOptions) => date.toLocaleDateString(locale(), options)
/** "4 January". */
export const dayAndMonth = (date: Date) => format(date, { day: "numeric", month: "long" })
/** "Monday 4 January", with a capital in every language. */
export const wholeDay = (date: Date) => format(date, { weekday: "long", day: "numeric", month: "long" }).replace(/^./, (letter) => letter.toUpperCase())
/** "4 Jan". */
export const shortDate = (date: Date) => format(date, { day: "numeric", month: "short" })
/** "Jan", in French "janv". */
export const shortMonth = (date: Date) => format(date, { month: "short" }).replace(".", "")
/** "tomorrow", "in 4 days", "in 5 months". Nothing once the day is over. */
export function whenWords(date: Date, now: number) {
  const midnight = (day: Date) => Date.UTC(day.getFullYear(), day.getMonth(), day.getDate())
  const days = Math.round((midnight(date) - midnight(new Date(now))) / (24 * 3600e3))
  if (days < 0) return
  const words = new Intl.RelativeTimeFormat(locale(), { numeric: "auto" })
  if (days < 21) return words.format(days, "day")
  return days < 60 ? words.format(Math.round(days / 7), "week") : words.format(Math.round(days / 30.4), "month")
}
const keyOf = (date: Date) => `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}`

/* ---------- one tournament ---------- */

export const pathOf = (t: SeasonTournament) => `/tournois/${t.id}`
export const isSlam = (t: SeasonTournament) => t.category === "grand_slam"
export const isMasters = (t: SeasonTournament) => t.category === "masters1000"
/** Being played, by me or not. */
export const isOn = (t: SeasonTournament) => t.status === "live"
export const isOver = (t: SeasonTournament) => t.status === "finished"
/** Now, or in the next 7 days. */
export const isThisWeek = (t: SeasonTournament, now: number) =>
  isOn(t) || (t.status === "registration" && !!t.start && t.start.getTime() - now < 7 * 24 * 3600e3)

/** "12 players". Nothing before the first one. */
export const entriesText = (t: SeasonTournament) => t.entries > 0 && text("tournament.entries", { count: t.entries })
export const pointsText = (count: number) => text("tournaments.points", { count })

/** All about it in one sentence, for a screen reader. */
export const spoken = (t: SeasonTournament) =>
  [
    t.name,
    categoryOf(t.category).label,
    t.mark,
    t.start ? dayAndMonth(t.start) : text("common.dateTbd"),
    isOn(t) && text("tournaments.onNow"),
    t.state,
    entriesText(t),
    t.points !== undefined && pointsText(t.points),
  ]
    .filter(Boolean)
    .join(", ")

/** The mood of its stadium: at night, with everyone, while it is played; else by day. */
export const crowdOf = (t: SeasonTournament): Crowd => (isOn(t) ? "full" : "day")

/**
 * The season to show: the one of this year, or the next one as soon as this one is over. A past year never comes back, even if one
 * of its tournaments was left open. Nothing to come: the last one.
 */
export function currentSeason(all: SeasonTournament[], now: number) {
  const today = new Date(now).getFullYear()
  const yearOf = (list: SeasonTournament[]) => list.flatMap((t) => t.start?.getFullYear() ?? [])
  const open = yearOf(all.filter((t) => !isOver(t))).filter((year) => year >= today)
  if (open.length) return Math.min(...open)
  const years = yearOf(all)
  return years.length ? Math.max(...years) : today
}

/* ---------- months ---------- */

export type Month = {
  /** "2027-05". After all the others: no date yet. */
  key: string
  name: string
  short: string
  list: SeasonTournament[]
  court: Court
}

export const monthKey = (now: number) => keyOf(new Date(now))

/**
 * The months, in order, then what has no date. A tournament is in the month where it starts; the one being played is in this
 * month, and so is the one that is late to start.
 */
export function monthsOf(all: SeasonTournament[], now: number): Month[] {
  const today = monthKey(now)
  const groups = new Map<string, SeasonTournament[]>()
  for (const t of all) {
    const start = t.start && keyOf(t.start)
    const key = isOn(t) || (start && start < today && t.status !== "finished") ? today : (start ?? "no date")
    groups.set(key, [...(groups.get(key) ?? []), t])
  }
  return [...groups.keys()].sort().map((key) => {
    const list = groups.get(key)!
    const first = new Date(`${key}-01T12:00`)
    const dated = !isNaN(first.getTime())
    return { key, list, court: mainCourt(list), name: dated ? format(first, { month: "long" }) : text("common.dateTbd"), short: dated ? shortMonth(first) : "–" }
  })
}

/** The court that weighs most in the points of a month. */
function mainCourt(list: SeasonTournament[]): Court {
  const weight = (court: Court) => list.reduce((sum, t) => sum + (t.ground === court ? multiplier(t.category) : 0), 0)
  return COURTS.reduce((best, court) => (weight(court) > weight(best) ? court : best))
}

/** How many of each category, only those there are. */
export const countCategories = (list: SeasonTournament[]) =>
  CATEGORIES.map(({ id }) => ({ id, count: list.filter((t) => t.category === id).length })).filter((c) => c.count)

/** What I have in it: my points, else how many I joined. */
export function mineIn(list: SeasonTournament[]) {
  const scored = list.flatMap((t) => t.points ?? [])
  const joined = list.filter((t) => t.joined).length
  if (scored.length) return pointsText(scored.reduce((a, b) => a + b, 0))
  return joined ? text("tournaments.joinedCount", { count: joined }) : ""
}

/* ---------- looks ---------- */

/** The flat colour of its court, for its card (index.css). */
export const cardOf = ({ ground }: Pick<SeasonTournament, "ground">) => ({ "--tone": `var(--court-${ground})` }) as CSSProperties

/** The colour of a court, bright enough for a thin line. */
export const bright = (court: Court) => `color-mix(in oklab, var(--court-${court}) 70%, white)`

/** How wide a word is with type-label, in px at the normal text size; never less than it is. Chinese signs are square. */
export const widthOf = (word: string) => [...word].reduce((sum, sign) => sum + (sign > "\u2e80" ? 17.5 : 9.4), 0)
