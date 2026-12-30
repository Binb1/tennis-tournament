import { Badge, Ball } from "@/components/season/Parts"
import { datesOf, isPast, ladder, roundsOf, type Run, type SeasonTournament } from "@/components/season/season"
import { TEXT } from "@/components/season/texts"
import { bonusPoints } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** Inside the sheet of a tournament: where I stand, what each round gives, and what I can do. `run`: when I am in it. */
export function TournamentDetails({ t, run, today, mainButton, onPick, onJoin }: {
  t: SeasonTournament
  run?: Run
  today: string
  mainButton: string
  onPick: () => void
  onJoin: (joined: boolean) => void
}) {
  const past = isPast(t, today)
  const facts: [string, string] | undefined = run
    ? run.moment === "out" ? [TEXT.points(run.points), TEXT.lost(run.player ?? "")]
      : run.moment === "live" ? [run.player ?? "", TEXT.playing(run.stake)]
      : run.moment === "picked" ? [run.player ?? "", TEXT.leftToChange((run.left ?? []).join(" "))]
      : [`${(run.left ?? []).join(" ")} ${TEXT.left}`, TEXT.round(run.round, roundsOf(t))]
    : t.points !== undefined ? [TEXT.points(t.points), t.result ?? ""]
    : past ? [TEXT.skipped, ""] : undefined
  return (
    <>
      <div className="pt-[148px] text-center">
        <h2 id="sheet-title" className="type-title">{t.name}</h2>
        <p className="type-text mt-2 flex items-center justify-center gap-2">
          <Badge category={t.category} />
          {datesOf(t)}
        </p>
      </div>
      {facts && (
        <div className="mt-5 text-center">
          <p className="type-name">{facts[0]}</p>
          {facts[1] && <p className="type-text mt-1">{facts[1]}</p>}
        </div>
      )}
      <section className="mt-5 rounded-2xl bg-ink/35 p-4">
        <h3 className="type-text">{TEXT.pointsPerRound}</h3>
        <Steps t={t} run={run} />
        <p className="type-text mt-4 flex items-baseline justify-between border-t border-chalk/20 pt-3">
          {TEXT.lastStanding}
          <span className="type-label">+{bonusPoints(t.category)}</span>
        </p>
      </section>
      {run && (run.moment === "empty" || run.moment === "won") && (
        <button className={cn(mainButton, "mt-5 w-full")} onClick={onPick}>{TEXT.pick}</button>
      )}
      {run?.moment === "picked" && <button className="btn-glass mt-5 w-full" onClick={onPick}>{TEXT.change}</button>}
      {!run && !past && (
        <button className={cn(t.joined ? "btn-glass" : mainButton, "mt-5 w-full")} onClick={() => onJoin(!t.joined)}>
          {t.joined ? TEXT.leave : TEXT.join}
        </button>
      )}
    </>
  )
}

/** One step per round, as high as its points. Solid: won. The ball: the round I am in. */
function Steps({ t, run }: { t: SeasonTournament; run?: Run }) {
  const rounds = ladder(t)
  const top = Math.max(...rounds)
  return (
    <ol className="mt-3 flex items-end gap-1 text-center">
      {rounds.map((points, i) => {
        // A tournament that is over: my points went up these steps, one after the other.
        const upTo = rounds.slice(0, i + 1).reduce((sum, p) => sum + p, 0)
        const won = run ? i + 1 < run.round : (t.points ?? 0) >= upTo
        const here = run && run.moment !== "out" && i + 1 === run.round
        return (
          <li key={i} className="min-w-0 flex-1">
            {here && <Ball className="mx-auto mb-1" />}
            <span className="type-label block">+{points}</span>
            <span className={cn("my-1.5 block rounded-[5px]", won ? "bg-chalk" : "bg-chalk/25")} style={{ height: 6 + Math.round((points / top) * 58) }} />
            <span className="type-text block" aria-hidden="true">{TEXT.shortRound(i + 1, rounds.length)}</span>
            <span className="sr-only">
              {TEXT.round(i + 1, rounds.length)}
              {won && `, ${TEXT.stepWon}`}
              {here && `, ${TEXT.now}`}
            </span>
          </li>
        )
      })}
    </ol>
  )
}
