// What a reminder says. The sentences are in the app's String Catalog (ios/TennisDraft/Localizable.xcstrings), so the
// phone shows them in the app's language.
import type { Device } from "./apns.ts"

export type Reminder = { tournament_id: string; tournament_name: string; round_name: string; locks_at: string }

/** Rounds are stored in French: as they are in French, else the app's own names (roundName in Tournament.swift). */
function round(name: string, language: string) {
  const nth = /^(\d+)\s*(?:er|e|ème)\s+tour$/i.exec(name.trim())?.[1]
  const key = nth ? "round.nth" : ({ "8es de finale": "round.r16", quarts: "round.qf", demies: "round.sf", finale: "round.final" } as Record<string, string>)[name.trim().toLowerCase()]
  if (!key || language.toLowerCase().startsWith("fr")) return { subtitle: name }
  return { "subtitle-loc-key": key, ...(nth ? { "subtitle-loc-args": [nth] } : {}) }
}

/** "14:30" or "2:30 PM", as this phone writes it. */
function time(at: Date, { language, time_zone }: Device) {
  const options = { hour: "numeric", minute: "2-digit", timeZone: time_zone } as const
  try {
    return at.toLocaleTimeString(language, options)
  } catch {
    return at.toLocaleTimeString("en", options) // not a language
  }
}

export function payload(r: Reminder, device: Device, now = new Date()) {
  const lock = new Date(r.locks_at)
  const day = (d: Date) => d.toLocaleDateString("en", { timeZone: device.time_zone })
  return {
    aps: {
      alert: {
        title: r.tournament_name.replace(/\s+20\d\d$/, ""),
        ...round(r.round_name, device.language),
        "loc-key": day(lock) === day(now) ? "reminder.today" : "reminder.tomorrow",
        "loc-args": [time(lock, device)],
      },
      sound: "default",
    },
    tournament_id: r.tournament_id,
  }
}
