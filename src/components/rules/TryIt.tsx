import { Check, RotateCcw } from "lucide-react"
import { useState, type CSSProperties } from "react"

import { Flag } from "@/components/court/PlayerLabel"
import { PickMoment } from "@/components/motion/Animations"
import { Ball } from "@/components/motion/Ball"
import { Trophy } from "@/components/motion/Trophy"
import { roundName, t } from "@/lib/i18n"
import { bonusPoints, roundNames, roundPoints } from "@/lib/scoring"
import { cn } from "@/lib/utils"

type Pro = { name: string; country: string; seed: number }
/** Made-up players, the best first. */
const PROS: Pro[] = [["Moreau", "FRA"], ["Silva", "BRA"], ["Keller", "GER"], ["Rossi", "ITA"], ["Novak", "CZE"], ["Larsson", "SWE"], ["Ortega", "ESP"], ["Walsh", "GBR"]].map(
  ([name, country], i) => ({ name, country, seed: i + 1 }),
)
const START: [Pro, Pro][] = [[PROS[0], PROS[7]], [PROS[3], PROS[4]], [PROS[2], PROS[5]], [PROS[1], PROS[6]]]
const ROUNDS = roundNames(3)
/** The points of each round, at an ATP 250. */
const WORTH = ROUNDS.map((_, i) => roundPoints("atp250", i + 1, 3))
const TITLE = bonusPoints("atp250")

/** A tournament of three rounds to play right here: made-up players, the real rules. */
export function TryIt() {
  const [matches, setMatches] = useState(START)
  const [picks, setPicks] = useState<Pro[]>([])
  const [chosen, setChosen] = useState<Pro | null>(null)
  /** The round is played: did my player win, and who goes on. */
  const [called, setCalled] = useState<{ won: boolean; winners: Pro[] } | null>(null)
  const round = called ? picks.length - 1 : picks.length
  const over = !!called && (!called.won || round === 2)
  const champion = over && called.won
  const points = WORTH.slice(0, called && !called.won ? round : picks.length).reduce((a, b) => a + b, 0) + (champion ? TITLE : 0)
  const used = (p: Pro) => picks.slice(0, called ? -1 : undefined).includes(p)

  function play() {
    if (!chosen) return
    // The first pick goes through. Then the better seed wins, and the final is open. There is always someone left to pick.
    const winners = matches.map(([a, b]) => {
      const better = a.seed < b.seed ? a : b
      const other = better === a ? b : a
      if (chosen === a || chosen === b) return round === 0 ? chosen : round === 1 ? (used(better) ? chosen : better) : Math.random() < 0.6 ? chosen : chosen === a ? b : a
      return round === 1 && used(better) && !used(other) ? other : better
    })
    setPicks([...picks, chosen])
    setCalled({ won: winners.includes(chosen), winners })
  }
  function next() {
    const { winners } = called!
    setMatches(Array.from({ length: winners.length / 2 }, (_, i) => [winners[2 * i], winners[2 * i + 1]]))
    setChosen(null)
    setCalled(null)
  }
  function again() {
    setMatches(START)
    setPicks([])
    setChosen(null)
    setCalled(null)
  }

  const news = !called
    ? chosen
      ? t("game.mustWin", { name: chosen.name })
      : t(round ? "game.pickNew" : "game.pickOne")
    : champion
      ? t("game.saidTitle", { count: TITLE })
      : t(called.won ? "game.saidWon" : "game.saidLost", { name: chosen!.name, count: points })

  return (
    <section aria-label={t("game.tryIt")} className="card p-4 lg:grid lg:grid-cols-[19rem_minmax(0,1fr)] lg:gap-10 lg:p-8" style={{ "--tone": "var(--court-australia)" } as CSSProperties}>
      <div className="flex flex-col">
        <p className="type-title hidden text-balance [--size:2.5rem] lg:block">{t("rules.tagline")}</p>
        <p className="type-text lg:mt-3">{t("game.tryIntro")}</p>
        {/* My way through the three rounds. */}
        <ol className="mt-5 flex gap-2 lg:mt-8 lg:flex-col lg:gap-0">
          {ROUNDS.map((name, i) => {
            const pick = picks[i]
            const lost = i === round && !!called && !called.won
            return (
              <li key={name} className={cn("min-w-0 flex-1 lg:flex lg:min-h-16 lg:items-center lg:gap-4", i > round && "opacity-55")}>
                <span className={cn("grid size-11 shrink-0 place-items-center rounded-full border-2 border-white text-xl max-lg:mx-auto", !pick && i !== round && "border-dashed")}>
                  {pick ? <Flag code={pick.country} /> : i === round && <Ball className="w-5" />}
                </span>
                <span className="type-text mt-1.5 block min-w-0 max-lg:text-center lg:mt-0">
                  <span className="block font-semibold max-lg:text-[13px]">{roundName(name)}</span>
                  <span className={cn("block truncate", lost && "line-through")}>{pick ? pick.name : i === round ? t("game.yourPick") : "\u00a0"}</span>
                </span>
                {pick && <span className="type-name ml-auto tabular-nums max-lg:hidden">{lost ? t("tournaments.stateOut") : `+${WORTH[i]}`}</span>}
              </li>
            )
          })}
        </ol>
      </div>

      <div className="mt-6 flex flex-col lg:mt-0">
        <div className="mb-3 flex items-baseline justify-between gap-3">
          <h2 className="type-head">{over ? t(champion ? "game.youWin" : "game.youAreOut") : roundName(ROUNDS[round])}</h2>
          <p className="type-name shrink-0 tabular-nums">
            {points} {t("points.pts")}
          </p>
        </div>
        <div className={cn("grid flex-1 content-start gap-2.5", matches.length > 1 && "sm:grid-cols-2")}>
          {matches.map((pair) => (
            <div key={pair[0].name} role="group" aria-label={t("game.against", { a: pair[0].name, b: pair[1].name })} className="corner-16 overflow-clip bg-black/25">
              {pair.map((p, i) => {
                const gone = used(p)
                const through = called?.winners.includes(p)
                return (
                  <button
                    key={p.name}
                    disabled={gone || !!called}
                    aria-pressed={chosen === p}
                    onClick={() => setChosen(p)}
                    className={cn(
                      "flex min-h-14 w-full items-center gap-3 px-4 text-left text-[1.0625rem] font-semibold",
                      i > 0 && "border-t border-white/15",
                      chosen === p ? "bg-white text-ink" : !gone && !called && "hover:bg-white/10",
                      called && !through && "opacity-55",
                    )}
                  >
                    <Flag code={p.country} className="text-xl" />
                    <span className={cn("flex-1", called && !through && "line-through")}>
                      {p.name} <span className="font-medium opacity-75">({p.seed})</span>
                    </span>
                    {gone ? <span className="text-[14px] font-medium">{t("game.used")}</span> : through && <Check className="size-5" strokeWidth={3} aria-label={t("shell.resultWon")} />}
                  </button>
                )
              })}
            </div>
          ))}
        </div>
        <div role="status" className="mt-4 flex min-h-[72px] items-center gap-4">
          {champion ? <Trophy metal="bronze" level="atp250" className="h-14" /> : called && <PickMoment key={round} result={called.won ? "won" : "lost"} />}
          <p className={cn("min-w-0 flex-1", called ? "font-semibold" : "text-chalk/90")}>{news}</p>
        </div>
        {over ? (
          <button className="btn w-full" onClick={again}>
            <RotateCcw className="size-5" aria-hidden="true" />
            {t("game.again")}
          </button>
        ) : called ? (
          <button className="btn btn-chalk w-full" onClick={next}>
            {t("game.nextRound")}
          </button>
        ) : (
          <button className="btn btn-chalk w-full" disabled={!chosen} onClick={play}>
            {t("game.play")}
          </button>
        )}
      </div>
    </section>
  )
}
