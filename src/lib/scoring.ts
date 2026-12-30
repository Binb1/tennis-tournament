import { t } from "@/lib/i18n"
import { THEMES } from "@/lib/theme"

/**
 * Season points, mirror of migration 0014 (category_multiplier, round_weight, season_entry_points).
 * A round won = its weight (counted back from the final) x the tournament's multiplier.
 * Pool winner and right champion prediction: +10 x the multiplier each.
 */
export type Category = "atp250" | "atp500" | "masters1000" | "grand_slam"

/**
 * `color`: the category's code colour, same on every court style (light tones, ink text, so they stand out on clay,
 * hard court, grass and indoor alike). Gets warmer and richer up the ladder: 250 mint, 500 sky, 1000 lilac, Slam gold.
 * `label` / `short` are getters: read in the current language at call time.
 */
export const CATEGORIES: { id: Category; readonly label: string; readonly short: string; mult: number; color: string }[] = [
  { id: "atp250", get label() { return t("category.atp250") }, short: "250", mult: 2, color: "#a3e4c5" },
  { id: "atp500", get label() { return t("category.atp500") }, short: "500", mult: 3, color: "#9fd0f5" },
  { id: "masters1000", get label() { return t("category.masters1000") }, short: "1000", mult: 5, color: "#d2b8ff" },
  { id: "grand_slam", get label() { return t("category.grandSlam") }, get short() { return t("category.grandSlamShort") }, mult: 8, color: "#f6c945" },
]

export const BONUS = 10

/** Weight of a round by the rounds still to play after it: final, semis, quarters, 8es, 16es, then 1. */
const WEIGHTS = [10, 7, 5, 3, 2]
export const roundWeight = (left: number) => WEIGHTS[left] ?? 1

export const categoryOf = (c: Category | null | undefined) => CATEGORIES.find((x) => x.id === c) ?? CATEGORIES[0]
export const multiplier = (c: Category | null | undefined) => categoryOf(c).mult

/** Points for winning round `idx` of `lastIdx` (the final). */
export const roundPoints = (c: Category | null | undefined, idx: number, lastIdx: number) =>
  roundWeight(lastIdx - idx) * multiplier(c)

/** Pool winner bonus, and the same for a right champion prediction. */
export const bonusPoints = (c: Category | null | undefined) => BONUS * multiplier(c)

/** Rounds of a draw before its rounds exist (same count as the admin's round generator). */
export const roundsOfDraw = (drawSize: number) => Math.max(1, Math.round(Math.log2(drawSize)))

/**
 * The names of the rounds of a draw, as stored (in French, see roundName in lib/i18n.tsx). Early rounds are numbered from the
 * start, the last 4 are always 8es to Finale (32 draw: 1er tour, 8es, …).
 */
export const roundNames = (count: number) => [
  ...["1er tour", "2e tour", "3e tour"].slice(0, Math.max(0, count - 4)),
  ...["8es de finale", "Quarts", "Demies", "Finale"].slice(-count),
]

/** A perfect run: every round won, pool won, champion predicted. */
export const maxPoints = (c: Category, rounds: number) =>
  Array.from({ length: rounds }, (_, i) => roundWeight(i)).reduce((a, b) => a + b, 0) * multiplier(c) + 2 * bonusPoints(c)

/**
 * The ATP 500s, by city or event name: the 16 of the 2026 calendar (atptour.com/en/tournaments). Check it each season,
 * the list moves (Dallas joined in 2026).
 */
const ATP_500 =
  /dallas|rotterdam|abn amro|doha|qatar|\brio\b|dubai|acapulco|abierto mexicano|barcelona|munich|bmw open|hamburg|queen|hsbc championships|halle|terra wortmann|washington|dc open|beijing|china open|tokyo|japan open|vienna|wien|erste|basel|swiss indoors/i

/** Default category for a new tournament: from its style (Grand Chelem / Masters theme), then its name (500), else 250. */
export function suggestCategory(theme: string | null | undefined, name: string): Category {
  const group = THEMES.find((t) => t.id === theme)?.group
  if (group === "slam") return "grand_slam"
  if (group === "masters") return "masters1000"
  return ATP_500.test(name) ? "atp500" : "atp250"
}
