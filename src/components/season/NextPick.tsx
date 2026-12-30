import { Check } from "lucide-react"

import { Arena, Badge, Ball, Block } from "@/components/season/Parts"
import { roundsOf, slab, type Run, type SeasonTournament } from "@/components/season/season"
import { TEXT } from "@/components/season/texts"

/**
 * The tournament being played. When I must pick: the big card, its stadium and the time left. When I can only wait:
 * a low card that says who plays for me. `mainButton`: the look of the main action.
 */
export function NextPick({ t, run, mainButton, onPick, onOpen }: { t: SeasonTournament; run: Run; mainButton: string; onPick: () => void; onOpen: () => void }) {
  const mustPick = run.moment === "empty" || run.moment === "won"
  const title = { empty: TEXT.toDo, won: TEXT.toDo, picked: TEXT.yourPick, live: TEXT.live, out: TEXT.over(t.name) }[run.moment]
  return (
    <Block title={title} over>
      {/* The key: another moment is another card, which arrives. */}
      <div key={run.moment} className="animate-arrive">
        {mustPick ? <ToPick t={t} run={run} mainButton={mainButton} onPick={onPick} onOpen={onOpen} /> : <Waiting t={t} run={run} onPick={onPick} onOpen={onOpen} />}
      </div>
    </Block>
  )
}

type CardProps = { t: SeasonTournament; run: Run; onPick: () => void; onOpen: () => void }

function ToPick({ t, run, mainButton, onPick, onOpen }: CardProps & { mainButton: string }) {
  const [big, small] = run.left ?? ["", ""]
  return (
    <div className="glass p-4 pt-[126px] short:pt-[98px] lg:min-h-[300px] lg:p-6" style={slab(t.court)}>
      <button className="cover" onClick={onOpen} aria-label={t.name} />
      <Arena t={t} state="full" big width={300} className="absolute -top-[40px] left-1/2 w-[240px] -translate-x-1/2 short:w-[190px] lg:hidden" />
      <Arena t={t} state="full" big width={370} className="absolute top-1/2 -right-3 hidden -translate-y-[52%] lg:block" />
      <div className="pointer-events-none relative lg:w-[330px]">
        {run.moment === "won" && run.player && (
          <p className="type-text mb-3 flex items-center gap-2">
            <Check className="size-4 shrink-0" strokeWidth={3} aria-hidden="true" />
            {TEXT.won(run.player, run.stake)}
          </p>
        )}
        <h3 className="type-title">{t.name}</h3>
        <p className="type-text mt-1.5 flex flex-wrap items-center gap-2">
          <Badge category={t.category} />
          {TEXT.round(run.round, roundsOf(t))}
        </p>
        <p className="mt-3 flex flex-wrap items-baseline gap-x-2.5 pb-1.5 whitespace-nowrap lg:mt-6">
          <span className="type-count -ml-0.5 max-[380px]:text-[min(4.5rem,25vw)]">{big}</span>
          <span className="type-title normal-case">
            {small} {TEXT.left}
          </span>
        </p>
        <button className={`${mainButton} pointer-events-auto mt-3 w-full lg:mt-5`} onClick={onPick}>
          {TEXT.pick}
        </button>
        <p className="type-text mt-2.5 -mb-1 text-center lg:text-left">{TEXT.noPick}</p>
      </div>
    </div>
  )
}

function Waiting({ t, run, onPick, onOpen }: CardProps) {
  const { moment, player = "" } = run
  const out = moment === "out"
  return (
    <div className="glass press p-4 lg:flex lg:items-center lg:gap-8 lg:p-6" style={slab(t.court)}>
      <button className="cover" onClick={onOpen} aria-label={t.name} />
      <Arena t={t} state={out ? "out" : moment === "live" ? "full" : "day"} width={132} className="absolute -top-4 right-1 w-[132px] max-[380px]:-top-5 max-[380px]:w-[104px] lg:hidden" />
      <div className="pointer-events-none flex gap-4 lg:gap-6">
        <p className="type-name w-11 shrink-0 self-center text-center lg:text-4xl">{TEXT.shortRound(run.round, roundsOf(t))}</p>
        <div className="min-w-0">
          <div className="flex flex-wrap items-center gap-x-2.5 gap-y-2 max-lg:pr-[96px]">
            <h3 className="type-name">{t.name}</h3>
            <Badge category={t.category} short className="lg:hidden" />
            <Badge category={t.category} className="max-lg:hidden" />
          </div>
          <p className="type-text mt-1.5 flex items-center gap-2">
            {moment === "live" && <Ball />}
            {out ? TEXT.lost(player) : player}
          </p>
          <p className="type-text">
            {out ? TEXT.outWith(run.points) : moment === "live" ? TEXT.playing(run.stake) : TEXT.leftToChange((run.left ?? []).join(" "))}
          </p>
        </div>
      </div>
      {moment === "picked" && (
        <button className="btn-glass relative mt-4 w-full lg:mt-0 lg:ml-auto lg:w-auto" onClick={onPick}>
          {TEXT.change}
        </button>
      )}
      <Arena t={t} state={out ? "out" : moment === "live" ? "full" : "day"} width={178} className={`relative -my-14 hidden lg:block ${moment === "picked" ? "" : "ml-auto"}`} />
    </div>
  )
}
