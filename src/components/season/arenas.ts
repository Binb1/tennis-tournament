import type { CSSProperties } from "react"

import { STADIUMS, type Side, type Tier } from "@/components/court/stadiums"
import type { Surface } from "@/components/season/surface"
import type { Category } from "@/lib/scoring"
import type { ThemeId } from "@/lib/theme"

/**
 * The stadium of every tournament: its colours, the shape of its floor, its stands and its roof. This is the table of the
 * iPhone app (Arena.swift, Theme.swift), with the same rule to read it: the app and the site show the same stadium. Change
 * both together. The shapes are ours, not surveys. Upright: `t` is the far end of the court.
 */

/** What a stadium is made for. The name is the official one: it finds the stadium. */
export type Place = { name: string; theme?: string | null; category: Category }

export type Look = {
  court: Ground
  /** Inside the stands. `height` and `corner` as measured on the wide stadium of the site (stadiums.ts). */
  pit: { height: number; corner: number; facets: number | "round" }
  /** From the court up. */
  tiers: Tier[]
  roof?: "ring" | "sides"
}

/** Those with a theme have their own colours; the others share seven, by surface. */
type Ground = ThemeId | "clayOpen" | "grassOpen" | "hardTeal" | "hardGreen" | "hardNavy" | "hardViolet" | "hardSlate"

/** `card`: its wash on a card, from the darkest to the lightest; see index.css. */
export const GROUNDS: Record<Ground, { court: string; surround: string; wall: string; card: [string, string] }> = {
  clay: { court: "#bf4a22", surround: "#a43c19", wall: "#0f4a38", card: ["#862d1c", "#924b1d"] },
  usopen: { court: "#1d57ad", surround: "#2c6b3c", wall: "#123f2a", card: ["#104c89", "#485b9a"] },
  ao: { court: "#0072b8", surround: "#04528c", wall: "#0c5a50", card: ["#004f79", "#3a5f94"] },
  wimbledon: { court: "#3b7a2b", surround: "#2c6322", wall: "#4a2c7d", card: ["#1d5622", "#436731"] },
  indianwells: { court: "#2f62b0", surround: "#55409a", wall: "#1f5a44", card: ["#1a4c83", "#4a5b95"] },
  miami: { court: "#1a66ad", surround: "#0e666e", wall: "#0b4a50", card: ["#034e80", "#425d93"] },
  montecarlo: { court: "#bb4f27", surround: "#a24120", wall: "#1b4785", card: ["#82311d", "#8e4d22"] },
  madrid: { court: "#bd4824", surround: "#a33b1b", wall: "#8a1f52", card: ["#862d1e", "#924a20"] },
  rome: { court: "#b3532b", surround: "#9a4520", wall: "#1f5a40", card: ["#7e3520", "#894f27"] },
  canada: { court: "#2a5cb0", surround: "#1d3f80", wall: "#a31f34", card: ["#184b87", "#4b5a98"] },
  cincinnati: { court: "#2560b0", surround: "#316a3b", wall: "#1d5230", card: ["#124c85", "#485b97"] },
  shanghai: { court: "#6d47ba", surround: "#4a2c8c", wall: "#1f6050", card: ["#4f3c92", "#734d97"] },
  paris: { court: "#33528f", surround: "#1d2740", wall: "#3b4f80", card: ["#2c4c78", "#525b89"] },
  clayOpen: { court: "#b24a26", surround: "#8f381b", wall: "#24406b", card: ["#813221", "#8d4d26"] },
  grassOpen: { court: "#447a34", surround: "#2f6127", wall: "#14463a", card: ["#255526", "#466636"] },
  hardTeal: { court: "#1c6ca3", surround: "#0d6361", wall: "#0b3f45", card: ["#065075", "#3f5f8b"] },
  hardGreen: { court: "#2160a8", surround: "#27693f", wall: "#143f2c", card: ["#114d80", "#465d93"] },
  hardNavy: { court: "#3560b4", surround: "#23306b", wall: "#7d2340", card: ["#1f4b87", "#4e5a97"] },
  hardViolet: { court: "#5f52b5", surround: "#3b3180", wall: "#1d5a63", card: ["#43428c", "#685295"] },
  hardSlate: { court: "#3f6685", surround: "#283c50", wall: "#8a4a22", card: ["#2e4f64", "#4c5f78"] },
}

const CLAY: Ground[] = ["clay", "montecarlo", "madrid", "rome", "clayOpen"]
/** What it is made of. */
export const surfaceKind = (ground: Ground): Surface => (CLAY.includes(ground) ? "clay" : ground === "wimbledon" || ground === "grassOpen" ? "grass" : "hard")

/** What the crowd wears beside cream, ink and grey. Without a theme: as in the big tournament of the same surface. */
export const shirtsOf = (ground: Ground) => STADIUMS[ground in STADIUMS ? (ground as ThemeId) : ground === "clayOpen" ? "clay" : ground === "grassOpen" ? "wimbledon" : "ao"].colors.shirts

/* ---------- the shapes many share ---------- */

const square: Look["pit"] = { height: 390, corner: 0, facets: 0 }
const cut: Look["pit"] = { height: 390, corner: 60, facets: 1 }
const octagon: Look["pit"] = { height: 400, corner: 190, facets: 1 }
const twelve: Look["pit"] = { height: 390, corner: 165, facets: 2 }
const soft: Look["pit"] = { height: 390, corner: 50, facets: "round" }
const round: Look["pit"] = { height: 390, corner: 105, facets: "round" }
const oval: Look["pit"] = { height: 390, corner: 195, facets: "round" }

const ends: Side[] = ["t", "b"]
const long: Side[] = ["l", "r"]
/** Open at the near end; at the far end. */
const horseshoe: Side[] = ["bl", "l", "tl", "t", "tr", "r", "br"]
const cup: Side[] = ["tl", "l", "bl", "b", "br", "r", "tr"]

/** The Grand Slams and the Masters 1000, by theme. */
const THEMED: Record<ThemeId, Look> = {
  clay: { court: "clay", pit: { height: 380, corner: 84, facets: "round" }, tiers: [{ rows: 4, aisle: 92, corner: 3 }, { rows: 5, aisle: 92, corner: 3 }], roof: "sides" },
  usopen: { court: "usopen", pit: { height: 390, corner: 120, facets: 1 }, tiers: [{ rows: 3, aisle: 70 }, { rows: 3, aisle: 84 }, { rows: 4, aisle: 100 }] },
  ao: { court: "ao", pit: oval, tiers: [{ rows: 5, aisle: 76 }, { rows: 4, aisle: 100 }], roof: "ring" },
  wimbledon: { court: "wimbledon", pit: twelve, tiers: [{ rows: 3, aisle: 70 }, { rows: 6, aisle: 84 }], roof: "ring" },
  indianwells: { court: "indianwells", pit: { height: 400, corner: 200, facets: 1 }, tiers: [{ rows: 3, aisle: 52 }, { rows: 5, aisle: 88 }] },
  miami: { court: "miami", pit: { height: 390, corner: 1, facets: "round" }, tiers: [{ rows: 2, aisle: 76, corner: 1 }, { rows: 3, aisle: 92, corner: 3 }, { rows: 3, aisle: 92, corner: 4 }], roof: "sides" },
  montecarlo: { court: "montecarlo", pit: square, tiers: [{ rows: 3, aisle: 80 }, { rows: 2, aisle: 80 }, { rows: 2, aisle: 92, sides: ["t", "r", "l"] }] },
  madrid: { court: "madrid", pit: { height: 400, corner: 0, facets: 0 }, tiers: [{ rows: 4, aisle: 62 }, { rows: 4, aisle: 62 }], roof: "ring" },
  rome: { court: "rome", pit: cut, tiers: [{ rows: 9, aisle: 84 }] },
  canada: { court: "canada", pit: { height: 430, corner: 210, facets: 3 }, tiers: [{ rows: 6, aisle: 74 }, { rows: 2, aisle: 200, apart: true, ends: -4 }] },
  cincinnati: { court: "cincinnati", pit: { height: 390, corner: 70, facets: "round" }, tiers: [{ rows: 3, aisle: 70 }, { rows: 3, aisle: 80 }, { rows: 2, aisle: 92, sides: long, ends: 35 }] },
  shanghai: { court: "shanghai", pit: { height: 466, corner: 233, facets: "round" }, tiers: [{ rows: 3, aisle: 64 }, { rows: 2, aisle: 78 }, { rows: 3, aisle: 92 }], roof: "ring" },
  paris: { court: "paris", pit: { height: 390, corner: 150, facets: "round" }, tiers: [{ rows: 3, aisle: 84 }, { rows: 5, aisle: 84, sides: horseshoe }] },
}

/** The ATP 500 and the ATP 250, by a word of their name. The first one found counts. */
const KNOWN: Record<string, Look> = {
  // Hard courts, in the open.
  "brisbane": { court: "hardTeal", pit: octagon, tiers: [{ rows: 4, aisle: 70 }], roof: "ring" },
  "hong kong": { court: "hardGreen", pit: round, tiers: [{ rows: 3, aisle: 60 }, { rows: 2, aisle: 80, sides: long }] },
  "asb classic": { court: "hardNavy", pit: square, tiers: [{ rows: 4, aisle: 90, apart: true, ends: 4 }] },
  "adelaide": { court: "hardSlate", pit: oval, tiers: [{ rows: 5, aisle: 64 }], roof: "sides" },
  "delray": { court: "hardGreen", pit: square, tiers: [{ rows: 4, aisle: 60, sides: horseshoe, ends: 6 }] },
  "qatar": { court: "hardViolet", pit: twelve, tiers: [{ rows: 3, aisle: 70 }, { rows: 3, aisle: 90 }] },
  "mexicano": { court: "hardTeal", pit: soft, tiers: [{ rows: 3, aisle: 60 }, { rows: 4, aisle: 100 }], roof: "sides" },
  "dubai": { court: "hardGreen", pit: oval, tiers: [{ rows: 3, aisle: 56 }, { rows: 3, aisle: 80 }] },
  "los cabos": { court: "hardTeal", pit: cut, tiers: [{ rows: 4, aisle: 90, sides: cup, ends: 6 }] },
  "dc open": { court: "hardNavy", pit: octagon, tiers: [{ rows: 3, aisle: 70 }, { rows: 3, aisle: 80, sides: horseshoe }] },
  "winston": { court: "hardGreen", pit: soft, tiers: [{ rows: 3, aisle: 90 }, { rows: 2, aisle: 90, sides: ends, ends: 10 }] },
  "chengdu": { court: "hardViolet", pit: round, tiers: [{ rows: 5, aisle: 60 }], roof: "ring" },
  "hangzhou": { court: "hardTeal", pit: oval, tiers: [{ rows: 3, aisle: 120, apart: true, ends: 0 }] },
  "china open": { court: "hardViolet", pit: oval, tiers: [{ rows: 4, aisle: 60 }, { rows: 3, aisle: 90 }], roof: "ring" },
  "japan": { court: "hardGreen", pit: square, tiers: [{ rows: 3, aisle: 70 }, { rows: 4, aisle: 70 }], roof: "sides" },
  // Hard courts, in a hall.
  "occitanie": { court: "hardSlate", pit: soft, tiers: [{ rows: 4, aisle: 80 }, { rows: 1, aisle: 80 }], roof: "ring" },
  "abn amro": { court: "hardNavy", pit: round, tiers: [{ rows: 3, aisle: 70 }, { rows: 4, aisle: 90 }], roof: "ring" },
  "dallas": { court: "hardNavy", pit: twelve, tiers: [{ rows: 3, aisle: 80 }, { rows: 3, aisle: 80 }], roof: "sides" },
  "almaty": { court: "hardTeal", pit: twelve, tiers: [{ rows: 5, aisle: 84 }], roof: "ring" },
  "auvergne": { court: "hardViolet", pit: cut, tiers: [{ rows: 3, aisle: 70 }, { rows: 2, aisle: 90, sides: long }] },
  "stockholm": { court: "hardGreen", pit: square, tiers: [{ rows: 5, aisle: 100, sides: long, ends: 8 }], roof: "sides" },
  "basel": { court: "hardNavy", pit: oval, tiers: [{ rows: 3, aisle: 80 }, { rows: 3, aisle: 80 }], roof: "ring" },
  "erste bank": { court: "hardSlate", pit: soft, tiers: [{ rows: 2, aisle: 80 }, { rows: 5, aisle: 100 }], roof: "ring" },
  "european open": { court: "hardTeal", pit: round, tiers: [{ rows: 3, aisle: 90 }, { rows: 2, aisle: 90, sides: horseshoe }] },
  // Clay.
  "argentina": { court: "clayOpen", pit: cut, tiers: [{ rows: 5, aisle: 70 }] },
  "rio open": { court: "clayOpen", pit: octagon, tiers: [{ rows: 3, aisle: 70 }, { rows: 3, aisle: 84 }] },
  "chile": { court: "clayOpen", pit: soft, tiers: [{ rows: 4, aisle: 76, sides: horseshoe, ends: 6 }] },
  "clay court": { court: "clayOpen", pit: twelve, tiers: [{ rows: 4, aisle: 70 }], roof: "sides" },
  "hassan": { court: "clayOpen", pit: square, tiers: [{ rows: 3, aisle: 60 }, { rows: 2, aisle: 60, sides: long }] },
  "tiriac": { court: "clayOpen", pit: round, tiers: [{ rows: 4, aisle: 100, apart: true, ends: 0 }] },
  "barcelona": { court: "clayOpen", pit: square, tiers: [{ rows: 3, aisle: 70 }, { rows: 4, aisle: 84, sides: horseshoe }] },
  "bmw": { court: "clayOpen", pit: soft, tiers: [{ rows: 3, aisle: 60 }, { rows: 3, aisle: 90 }], roof: "sides" },
  "geneva": { court: "clayOpen", pit: octagon, tiers: [{ rows: 3, aisle: 70, sides: cup, ends: 6 }] },
  "hamburg": { court: "clayOpen", pit: round, tiers: [{ rows: 3, aisle: 70 }, { rows: 4, aisle: 90 }], roof: "ring" },
  "nordea": { court: "clayOpen", pit: oval, tiers: [{ rows: 4, aisle: 60, sides: horseshoe, ends: 0 }] },
  "umag": { court: "clayOpen", pit: twelve, tiers: [{ rows: 5, aisle: 84 }] },
  "gstaad": { court: "clayOpen", pit: square, tiers: [{ rows: 5, aisle: 80, apart: true, ends: 4 }] },
  "estoril": { court: "clayOpen", pit: soft, tiers: [{ rows: 3, aisle: 80 }, { rows: 2, aisle: 80, sides: ends, ends: 14 }] },
  "kitzb": { court: "clayOpen", pit: octagon, tiers: [{ rows: 4, aisle: 90, sides: horseshoe, ends: 0 }] },
  // Grass.
  "libema": { court: "grassOpen", pit: soft, tiers: [{ rows: 3, aisle: 80, sides: cup, ends: 6 }] },
  "boss open": { court: "grassOpen", pit: octagon, tiers: [{ rows: 4, aisle: 74 }] },
  "queen": { court: "grassOpen", pit: square, tiers: [{ rows: 3, aisle: 70 }, { rows: 4, aisle: 100, apart: true, ends: 8 }] },
  "terra wortmann": { court: "grassOpen", pit: round, tiers: [{ rows: 3, aisle: 70 }, { rows: 3, aisle: 84 }], roof: "ring" },
  "eastbourne": { court: "grassOpen", pit: square, tiers: [{ rows: 4, aisle: 70, sides: horseshoe, ends: 6 }] },
  "mallorca": { court: "grassOpen", pit: twelve, tiers: [{ rows: 4, aisle: 90, apart: true, ends: 0 }] },
}

/* ---------- which one ---------- */

export function lookOf({ name, theme, category }: Place): Look {
  const words = name.toLowerCase()
  const key = Object.keys(KNOWN).find((k) => words.includes(k))
  return THEMED[theme as ThemeId] ?? (key ? KNOWN[key] : other(words, category))
}

/** Not in the table: a hard court, and stands that depend only on its name, without the year. */
function other(name: string, category: Category): Look {
  let luck = new TextEncoder().encode(name.replace(/\s+20\d\d$/, "")).reduce((sum, byte) => (sum * 31 + byte) % 99_991, 7)
  function pick<T>(options: T[]): T {
    const one = options[luck % options.length]
    luck = Math.floor(luck / options.length) + 17
    return one
  }
  // The order counts: each choice uses up some of the luck.
  const court = pick<Ground>(["hardTeal", "hardGreen", "hardNavy", "hardViolet", "hardSlate"])
  const pit = pick([square, octagon, twelve, soft, round, oval])
  const tiers = category === "atp250" ? [{ rows: pick([3, 4, 5]), aisle: pick([58, 76, 96]) }] : [{ rows: pick([2, 3]), aisle: 74 }, { rows: pick([3, 4]), aisle: 90 }]
  return { court, pit, tiers, roof: pick<Look["roof"]>([undefined, "ring", "sides"]) }
}

/** The colours of the card of a tournament (index.css, card). */
export function cardOf(place: Place) {
  const [dark, light] = GROUNDS[lookOf(place).court].card
  return { "--card-dark": dark, "--card-light": light } as CSSProperties
}
