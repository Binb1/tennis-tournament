import type { ThemeId } from "@/lib/theme"

/**
 * One stadium per tournament, seen from above: the shape of its stands and its colours.
 * Lengths are in stadium units: the court is 502 long, a row of seats is 8.8 deep. All the rows are parallel to the pit
 * (the floor inside the stands). bowl.ts turns this into a drawing.
 */

export type Side = "t" | "tr" | "r" | "br" | "b" | "bl" | "l" | "tl"

export type Tier = {
  rows: number
  /** Width of the walkway before this tier. */
  walk?: number
  /** Wanted width of a block of seats, between two stairs. */
  aisle: number
  /** Blocks in a round corner. Default: from `aisle`. */
  corner?: number
  /** Sides that have this tier. Default: all around. */
  sides?: Side[]
  /** One separate stand per wall, that do not meet. */
  apart?: boolean
  /** How far a stand goes past the side of the pit, where it stops. */
  ends?: number
  /** `sides` for the upright stadium of the phones, which has to be the same left and right. */
  upright?: Side[]
}

export type Stand = {
  /** `corner`: radius. `facets`: "round", or how many straight walls cut each corner (0: square, 1: octagon). */
  pit: { w: number; h: number; corner: number; facets: number | "round" }
  /** From the court up. */
  tiers: Tier[]
}

export type StadiumLook = Stand & {
  colors: {
    /** Rim, walkways and stairs. */
    concrete: string
    seats: string
    /** Courtside wall. */
    wall: string
    /** Around the court lines. The court itself is the theme's --color-clay. */
    surround: string
    /** Shirts in the crowd next to the cream, ink, grey and yellow ones: 12 %, 8 % and 6 % of the people. */
    shirts: [string, string, string]
  }
}

export const STADIUMS: Record<ThemeId, StadiumLook> = {
  /* Court Philippe-Chatrier: two even tiers, round corners. */
  clay: {
    pit: { w: 628, h: 380, corner: 84, facets: "round" },
    tiers: [
      { rows: 9, aisle: 92, corner: 3 },
      { rows: 9, walk: 22, aisle: 92, corner: 3 },
    ],
    colors: { concrete: "#d1a899", seats: "#863210", wall: "#0f4a38", surround: "#a43c19", shirts: ["#e78e6f", "#245645", "#dec3b6"] },
  },
  /* Arthur Ashe: a big octagon, three tiers. */
  usopen: {
    pit: { w: 628, h: 390, corner: 120, facets: 1 },
    tiers: [
      { rows: 4, aisle: 70 },
      { rows: 4, walk: 15, aisle: 84 },
      { rows: 9, walk: 15, aisle: 100 },
    ],
    colors: { concrete: "#cdcac5", seats: "#2c4063", wall: "#123f2a", surround: "#2c6b3c", shirts: ["#88a7cb", "#406c46", "#c7c9cb"] },
  },
  /* Rod Laver Arena: an oval. */
  ao: {
    pit: { w: 660, h: 390, corner: 195, facets: "round" },
    tiers: [
      { rows: 11, aisle: 76 },
      { rows: 6, walk: 26, aisle: 100 },
    ],
    colors: { concrete: "#a2a9b2", seats: "#07345b", wall: "#0c5a50", surround: "#04528c", shirts: ["#70aadd", "#337056", "#c3cad1"] },
  },
  /* Centre Court: twelve sides, a small tier under a big one. */
  wimbledon: {
    pit: { w: 628, h: 390, corner: 165, facets: 2 },
    tiers: [
      { rows: 6, aisle: 70 },
      { rows: 12, walk: 14, aisle: 84 },
    ],
    colors: { concrete: "#aab49c", seats: "#325523", wall: "#4a2c7d", surround: "#2c6322", shirts: ["#89ae7b", "#6b4d9e", "#b8a2d8"] },
  },
  /* An octagon with a wide walkway. */
  indianwells: {
    pit: { w: 600, h: 400, corner: 200, facets: 1 },
    tiers: [
      { rows: 5, aisle: 52 },
      { rows: 12, walk: 30, aisle: 88 },
    ],
    colors: { concrete: "#afa9b4", seats: "#403561", wall: "#1f5a44", surround: "#55409a", shirts: ["#86a6da", "#35604a", "#c6c9d0"] },
  },
  /* The court's own square bowl, inside the big round one of the football stadium. */
  miami: {
    pit: { w: 610, h: 390, corner: 1, facets: "round" },
    tiers: [
      { rows: 6, aisle: 76, corner: 1 },
      { rows: 6, walk: 34, aisle: 92, corner: 3 },
      { rows: 5, walk: 14, aisle: 92, corner: 4 },
    ],
    colors: { concrete: "#a4b3af", seats: "#115158", wall: "#0b4a50", surround: "#0e666e", shirts: ["#7aa9d8", "#337068", "#c4c9cf"] },
  },
  /* Square, a tier less on the sea side. */
  montecarlo: {
    pit: { w: 628, h: 390, corner: 0, facets: 0 },
    tiers: [
      { rows: 6, aisle: 80 },
      { rows: 6, walk: 14, aisle: 80 },
      { rows: 7, walk: 14, aisle: 92, sides: ["t", "r", "l"], ends: 0 },
    ],
    colors: { concrete: "#cda99a", seats: "#803717", wall: "#1b4785", surround: "#a24120", shirts: ["#df9273", "#224671", "#dcc4b7"] },
  },
  /* Square, many narrow blocks. */
  madrid: {
    pit: { w: 620, h: 400, corner: 0, facets: 0 },
    tiers: [
      { rows: 10, aisle: 62 },
      { rows: 8, walk: 16, aisle: 62 },
    ],
    colors: { concrete: "#d0a89a", seats: "#853317", wall: "#8a1f52", surround: "#a33b1b", shirts: ["#e68f73", "#7c2c50", "#dec4b7"] },
  },
  /* One single steep tier. */
  rome: {
    pit: { w: 628, h: 390, corner: 60, facets: 1 },
    tiers: [
      { rows: 20, aisle: 84 },
    ],
    colors: { concrete: "#cbaa9b", seats: "#7c3a1c", wall: "#1f5a40", surround: "#9a4520", shirts: ["#da9476", "#2d503d", "#dac5b7"] },
  },
  /* Toronto: a deep, almost round bowl, with a crown of separate stands on top. */
  canada: {
    pit: { w: 628, h: 430, corner: 210, facets: 3 },
    tiers: [
      { rows: 13, aisle: 74 },
      { rows: 6, walk: 24, aisle: 200, apart: true, ends: 8 },
    ],
    colors: { concrete: "#c9c4c6", seats: "#0d2141", wall: "#a31f34", surround: "#1d3f80", shirts: ["#82a7da", "#c23a4b", "#c6c9d0"] },
  },
  /* The top tier only on the two long sides. */
  cincinnati: {
    pit: { w: 628, h: 390, corner: 70, facets: "round" },
    tiers: [
      { rows: 6, aisle: 70 },
      { rows: 7, walk: 14, aisle: 80 },
      { rows: 7, walk: 14, aisle: 92, sides: ["t", "b"], ends: 70, upright: ["l", "r"] },
    ],
    colors: { concrete: "#a9b4a0", seats: "#2b5430", wall: "#1d5230", surround: "#316a3b", shirts: ["#84a7d6", "#3d7144", "#c6c9ce"] },
  },
  /* Almost round, three thin tiers. */
  shanghai: {
    pit: { w: 610, h: 466, corner: 233, facets: "round" },
    tiers: [
      { rows: 4, aisle: 64 },
      { rows: 5, walk: 14, aisle: 78 },
      { rows: 5, walk: 14, aisle: 92 },
    ],
    colors: { concrete: "#a7a1a9", seats: "#271847", wall: "#1f6050", surround: "#4a2c8c", shirts: ["#ad9ade", "#346c55", "#cec6d1"] },
  },
  /* Open at one end. */
  paris: {
    pit: { w: 628, h: 390, corner: 150, facets: "round" },
    tiers: [
      { rows: 7, aisle: 84 },
      { rows: 12, walk: 18, aisle: 84, sides: ["bl", "l", "tl", "t", "b"], upright: ["l", "tl", "t", "tr", "r"] },
    ],
    colors: { concrete: "#7c8498", seats: "#02040c", wall: "#3b4f80", surround: "#1d2740", shirts: ["#727f97", "#3c4d73", "#c4c2be"] },
  },
}
