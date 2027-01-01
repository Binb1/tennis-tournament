import { Check } from "lucide-react"
import { useState, type CSSProperties } from "react"
import { Link } from "react-router-dom"

import { AppShell, Box } from "@/components/court/AppShell"
import { Ball } from "@/components/motion/Ball"
import { Trophy, type Metal } from "@/components/motion/Trophy"
import { HowToTitle } from "@/components/rules/HowToTitle"
import { useAuth } from "@/lib/auth"
import { t, type MsgKey } from "@/lib/i18n"
import { bonusPoints, CATEGORIES, multiplier, roundWeight, type Category } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** Round names counted back from the final (index = rounds left after it). Keys only: t() runs at render. */
const FROM_END: MsgKey[] = ["points.end0", "points.end1", "points.end2", "points.end3", "points.end4", "points.end5", "points.end6"]
/** Typical draw per category: 28/32 for 250 and 500, 96/128 for Masters and Slams. */
const ROUNDS: Record<Category, number> = { atp250: 5, atp500: 5, masters1000: 7, grand_slam: 7 }
/** The most a round can give: the final of a Grand Slam. */
const TOP = roundWeight(0) * multiplier("grand_slam")
/** The cup of each category: its metal and its height. */
const CUP: Record<Category, [Metal, string]> = {
  atp250: ["bronze", "h-12 lg:h-14"],
  atp500: ["silver", "h-14 lg:h-18"],
  masters1000: ["gold", "h-17 lg:h-21"],
  grand_slam: ["gold", "h-21 lg:h-27"],
}
/** Going far against playing a lot: how many times, and the points of each. */
const COMPARE = [
  { key: "points.compareMany", count: 10, each: roundWeight(ROUNDS.atp250 - 1) * multiplier("atp250") },
  { key: "points.compareOne", count: 1, each: roundWeight(1) * multiplier("grand_slam") },
] as const

/** Scoring as one machine: the tournament, how far I go, the two bonuses, and the points they give. Public like the rules. */
export default function Points() {
  const { session } = useAuth()
  const [cat, setCat] = useState<Category>("grand_slam")
  const [won, setWon] = useState(5)
  const [champion, setChampion] = useState(false)
  const count = ROUNDS[cat]
  const all = won === count
  const nameOf = (i: number) => t(FROM_END[count - 1 - i])
  const steps = Array.from({ length: count }, (_, i) => roundWeight(count - 1 - i) * multiplier(cat))
  const bonus = bonusPoints(cat)
  const total = steps.slice(0, won).reduce((a, b) => a + b, 0) + (all ? bonus : 0) + (champion ? bonus : 0)

  function choose(next: Category) {
    setCat(next)
    // As far from the title as before.
    setWon(Math.max(0, won + ROUNDS[next] - count))
  }

  return (
    <AppShell bare={!session} wide="page">
      <HowToTitle />
      <div className="card p-4 lg:p-8" style={{ "--tone": "var(--court-australia)" } as CSSProperties}>
        <h2 className="type-head">{t("game.which")}</h2>
        <div role="radiogroup" aria-label={t("game.which")} className="mt-3 grid grid-cols-4 gap-1.5 lg:gap-3">
          {CATEGORIES.map(({ id, label, mult }) => (
            <button
              key={id}
              role="radio"
              aria-checked={id === cat}
              onClick={() => choose(id)}
              className="press corner-16 flex min-w-0 flex-col items-center justify-end bg-black/15 px-1 pt-4 pb-3 aria-checked:bg-white aria-checked:text-ink"
            >
              <Trophy metal={CUP[id][0]} level={id} className={CUP[id][1]} />
              <span className="mt-2.5 text-center text-[13px] leading-tight font-semibold lg:text-base">{label}</span>
              <span className="type-name mt-1">×{mult}</span>
            </button>
          ))}
        </div>

        <div className="mt-8 flex flex-wrap items-baseline justify-between gap-x-6">
          <h2 className="type-head">{t("game.howFar")}</h2>
          <p className="type-text">{all ? t("game.allWon") : t("game.outAt", { round: nameOf(won) })}</p>
        </div>
        <div className="mt-3 flex h-56 items-end gap-1 lg:gap-2">
          {steps.map((points, i) => {
            const on = i < won
            return (
              <button
                key={i}
                aria-pressed={on}
                aria-label={t("game.winRound", { round: nameOf(i), count: points })}
                // The last one I won: one less.
                onClick={() => setWon(i + 1 === won ? i : i + 1)}
                className="group flex h-full min-w-0 flex-1 flex-col justify-end"
              >
                {i === won - 1 && <Ball key={`${cat}${i}`} className="mo-drop mb-1.5 w-5 self-center" />}
                <span className={cn("mb-1 text-center font-num text-lg leading-none tabular-nums lg:text-2xl", !on && "opacity-60")}>{on ? `+${points}` : points}</span>
                <span
                  className={cn("block w-full rounded-[6px] transition-[height] duration-500 motion-reduce:transition-none", on ? "bg-white" : "bg-white/20 group-hover:bg-white/35")}
                  style={{ height: `${Math.max(5, (points / TOP) * 62)}%` }}
                />
                <span className={cn("mt-2 truncate text-center text-[12px] font-medium [font-stretch:75%] lg:text-[15px] lg:[font-stretch:100%]", on && "font-bold")}>{nameOf(i)}</span>
              </button>
            )
          })}
        </div>

        <div className="mt-7 grid gap-3 lg:grid-cols-[1fr_1fr_auto] lg:items-stretch lg:gap-4">
          <Extra on={all} onClick={() => setWon(all ? count - 1 : count)} title={t("game.youWin")} line={t("game.winBonus")} points={bonus} />
          <Extra on={champion} onClick={() => setChampion(!champion)} title={t("game.called")} line={t("game.calledLine")} points={bonus} />
          <p role="status" className="flex items-baseline justify-center gap-2 max-lg:pt-3 lg:min-w-56 lg:justify-end">
            <span className="type-count tabular-nums">{total}</span>
            <span className="type-title">{t("points.pts")}</span>
          </p>
        </div>
      </div>

      <h2 className="type-head mt-12 mb-3">{t("game.farTitle")}</h2>
      <Box className="p-4 lg:p-6">
        {COMPARE.map(({ key, count, each }) => (
          <div key={key} className="grid items-center gap-x-5 gap-y-1.5 py-3 lg:grid-cols-[16rem_minmax(0,1fr)_5rem]">
            <span className="font-semibold">{t(key, { count })}</span>
            <span aria-hidden="true" className="flex gap-1" style={{ width: `${((count * each) / COMPARE[1].each) * 100}%` }}>
              {Array.from({ length: count }, (_, i) => <span key={i} className="h-7 flex-1 rounded-[5px] bg-white/85" />)}
            </span>
            <span className="type-name tabular-nums lg:text-right">
              {count * each} {t("points.pts")}
            </span>
          </div>
        ))}
        <p className="type-text mt-2 border-t border-white/12 pt-4 text-chalk/85">{t("points.step4Note")}</p>
      </Box>

      <p className="mt-6 flex flex-wrap gap-x-6">
        <Link to="/regles" className="text-action">
          {t("points.rules")}
        </Link>
        <Link to={session ? "/saison/classement" : "/connexion"} className="text-action">
          {session ? t("points.seasonRanking") : t("points.loginToPlay")}
        </Link>
      </p>
    </AppShell>
  )
}

/** A bonus to switch on or off. */
function Extra({ on, onClick, title, line, points }: { on: boolean; onClick: () => void; title: string; line: string; points: number }) {
  return (
    <button aria-pressed={on} onClick={onClick} className="press corner-16 flex min-h-18 items-center gap-3 bg-black/15 px-4 py-3 text-left aria-pressed:bg-white aria-pressed:text-ink">
      <span className="grid size-7 shrink-0 place-items-center rounded-full border-2 border-current">{on && <Check className="size-4" strokeWidth={3.5} aria-hidden="true" />}</span>
      <span className="min-w-0 flex-1">
        <span className="block font-semibold">{title}</span>
        <span className="type-text block">{line}</span>
      </span>
      <span className="type-name tabular-nums">+{points}</span>
    </button>
  )
}
