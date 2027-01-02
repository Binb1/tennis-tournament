// What a notification says. The sentences are in the app's String Catalog (ios/TennisDraft/Localizable.xcstrings), so the
// phone shows them in the app's language. Only pushes of the kind "pick" go to an app from before migration 0026: the others have keys it lacks.
import type { Device } from "./apns.ts"

/** A row of claim_notifications() (migration 0026): one round of one tournament. */
export type Notice = {
  kind: "join" | "draw" | "pick" | "result"
  round_id: string
  tournament_id: string
  tournament_name: string
  round_name: string
  locks_at: string
  late_join: boolean
  player_name: string | null
  outcome: "through" | "out" | "title" | null
  to_pick: boolean
  points: number | null
}

/** Rounds are stored in French: as they are in French, else the app's own names (roundName in Tournament.swift). */
function round(name: string, language: string) {
  const nth = /^(\d+)\s*(?:er|e|ème)\s+tour$/i.exec(name.trim())?.[1]
  const key = nth ? "round.nth" : ({ "8es de finale": "round.r16", quarts: "round.qf", demies: "round.sf", finale: "round.final" } as Record<string, string>)[name.trim().toLowerCase()]
  if (!key || language.toLowerCase().startsWith("fr")) return { subtitle: name }
  return { "subtitle-loc-key": key, ...(nth ? { "subtitle-loc-args": [nth] } : {}) }
}

/** What `write` gives in the phone's language, or in English when that is not a language. */
function inLanguage(language: string, write: (language: string) => string) {
  try {
    return write(language)
  } catch {
    return write("en")
  }
}

/** "14:30" or "2:30 PM", as this phone writes it. */
const time = (at: Date, { language, time_zone }: Device) =>
  inLanguage(language, (l) => at.toLocaleTimeString(l, { hour: "numeric", minute: "2-digit", timeZone: time_zone }))

const name = (n: Notice) => n.tournament_name.replace(/\s+20\d\d$/, "")

/** "Brisbane International and Hong Kong Tennis Open". */
const names = (notices: Notice[], { language }: Device) =>
  inLanguage(language, (l) => new Intl.ListFormat(l).format(notices.map(name)))

/** The title and the sentence for one notice per tournament, the first lock first. */
function alert(notices: Notice[], device: Device, now: Date) {
  const n = notices[0]
  const day = (d: Date) => d.toLocaleDateString("en", { timeZone: device.time_zone })
  const lock = new Date(n.locks_at)
  const when = day(lock) === day(now) ? "today" : "tomorrow"
  const about = { title: name(n), ...round(n.round_name, device.language) }

  switch (n.kind) {
    case "pick":
      return { ...about, "loc-key": `reminder.${when}`, "loc-args": [time(lock, device)] }
    case "join": {
      // With late sign-ups on, one can still join after the first round locks.
      const late = notices.some((x) => x.late_join) ? "Late" : ""
      return { "title-loc-key": "push.joinTitle", "loc-key": `push.${when}${late}`, "loc-args": [names(notices, device), time(lock, device)] }
    }
    case "draw":
      return { "title-loc-key": "push.drawTitle", "loc-key": "push.draw", "loc-args": [names(notices, device)] }
    case "result": {
      if (notices.length > 1) {
        const out = notices.filter((x) => x.outcome === "out")
        const still = notices.filter((x) => x.outcome !== "out")
        const key = !out.length ? "push.still" : !still.length ? "push.outOf" : "push.stillAndOut"
        return { "title-loc-key": "push.results", "loc-key": key, "loc-args": [still, out].filter((l) => l.length).map((l) => names(l, device)) }
      }
      const points = n.points ? [String(n.points)] : []
      const key = n.outcome === "out" ? (points.length ? "push.outPoints" : "push.out")
        : n.outcome === "title" && points.length ? "push.won"
        : n.to_pick ? "push.throughPick" : "push.through"
      return { ...about, "loc-key": key, "loc-args": [n.player_name, ...(n.outcome === "through" ? [] : points)] }
    }
  }
}

/** One message for these notices, all of one kind. A tap opens the tournament, or the Tournaments tab when there are several. */
export function payload(notices: Notice[], device: Device, now = new Date()) {
  const byLock = [...notices].sort((a, b) => Date.parse(a.locks_at) - Date.parse(b.locks_at))
  // Two rounds of one tournament over the same night: the last one says it all.
  const each = [...new Map(byLock.map((n) => [n.tournament_id, n])).values()]
  return {
    aps: { alert: alert(each, device, now), sound: "default" },
    kind: each[0].kind,
    ...(each.length === 1 ? { tournament_id: each[0].tournament_id } : {}),
  }
}
