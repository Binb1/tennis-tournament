import { Badge, Dot, Name, OnNow } from "@/components/season/Parts"
import { datesOf, isOn, isPast, ladder, roundsOf, type Run, type SeasonTournament } from "@/components/season/season"
import { resultOf, TEXT } from "@/components/season/texts"
import { bonusPoints } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** Inside the sheet of a tournament: where I stand, what each round gives, and what I can do. `run`: when I am in it. */
export function TournamentDetails({ t, run, today, left, mainButton, onPick, onJoin }: {
  t: SeasonTournament
  run?: Run
  today: string
  /** I just left it: Undo takes the place of Join for a moment. */
  left: boolean
  mainButton: string
  onPick: () => void
  onJoin: (joined: boolean) => void
}) {
  const past = isPast(t, today)
  const facts: [string, string] | undefined = run
    ? run.moment === "out" ? [TEXT.points(run.points), TEXT.outIn(run.round, roundsOf(t))]
      : run.moment === "live" ? [run.player ?? "", TEXT.playing(run.stake)]
      : run.moment === "picked" ? [run.player ?? "", TEXT.leftToChange((run.left ?? []).join(" "))]
      : [`${(run.left ?? []).join(" ")} ${TEXT.left}`, TEXT.round(run.round, roundsOf(t))]
    : t.points !== undefined ? [TEXT.points(t.points), t.outIn ? resultOf(t) : TEXT.youWereLast]
    : past ? [TEXT.skipped, ""] : undefined
  return (
    <>
      <div className="pt-[148px] text-center">
        <h2 id="sheet-title" tabIndex={-1} className="outline-none"><Name className="type-title">{t.name}</Name></h2>
        <p className="type-text mt-2 flex flex-wrap items-center justify-center gap-2">
          <Badge category={t.category} />
          {datesOf(t)}
          {isOn(t, today) && <OnNow />}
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
        <p className="type-text mt-4 flex items-baseline justify-between gap-3 border-t border-chalk/20 pt-3">
          {TEXT.bonus}
          <span className="type-label">+{bonusPoints(t.category)}</span>
        </p>
      </section>
      {run && (run.moment === "empty" || run.moment === "won") && (
        <button className={cn(mainButton, "mt-5 w-full")} onClick={onPick}>{TEXT.pick}</button>
      )}
      {run?.moment === "picked" && <button className="btn-glass mt-5 w-full" onClick={onPick}>{TEXT.change}</button>}
      {!run && !past && left && <YouLeft t={t} className="mt-5 bg-ink/35" onUndo={() => onJoin(true)} />}
      {!run && !past && !left && (
        <button className={cn(t.joined ? "btn-glass" : mainButton, "mt-5 w-full")} onClick={() => onJoin(!t.joined)}>
          {t.joined ? TEXT.leave : TEXT.join}
        </button>
      )}
    </>
  )
}

/** What I just did, and the way back. */
export function YouLeft({ t, className, onUndo }: { t: SeasonTournament; className?: string; onUndo: () => void }) {
  return (
    <div role="status" className={cn("flex min-h-[52px] flex-wrap items-center justify-between gap-3 rounded-[26px] py-1 pr-1 pl-5", className)}>
      <span className="type-text">{TEXT.youLeft(t.name)}</span>
      <button className="btn-glass ml-auto" onClick={onUndo}>{TEXT.undo}</button>
    </div>
  )
}

/** One step per round, as high as its points. Solid: won. The dot: the round I am in. */
function Steps({ t, run }: { t: SeasonTournament; run?: Run }) {
  const rounds = ladder(t)
  const top = Math.max(...rounds)
  return (
    <ol className="mt-3 grid grid-cols-[repeat(auto-fit,minmax(1.75rem,1fr))] items-end gap-x-1 gap-y-4 text-center">
      {rounds.map((points, i) => {
        // A tournament that is over: my points went up these steps, one after the other.
        const upTo = rounds.slice(0, i + 1).reduce((sum, p) => sum + p, 0)
        const won = run ? i + 1 < run.round : (t.points ?? 0) >= upTo
        const here = run && run.moment !== "out" && i + 1 === run.round
        return (
          <li key={i}>
            {here && <Dot className="mx-auto mb-2" />}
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
