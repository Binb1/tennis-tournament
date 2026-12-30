import { Check } from "lucide-react"

import { SMALL } from "@/components/season/arena"
import { Arena, Badge, Block, Dot, Name } from "@/components/season/Parts"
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
    <Block title={title} over={mustPick}>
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
    <div className="glass corner-22 p-4 pt-[105px] short:pt-[80px] lg:min-h-[300px] lg:p-6" style={slab(t.court)}>
      <button className="cover" onClick={onOpen} aria-label={t.name} />
      <Arena t={t} crowd="full" size={224} className="absolute -top-[58px] left-1/2 origin-top -translate-x-1/2 short:scale-80 lg:hidden" />
      <Arena t={t} crowd="full" size={350} className="absolute top-1/2 -right-4 hidden -translate-y-1/2 lg:block" />
      <div className="pointer-events-none relative lg:w-[330px]">
        {run.moment === "won" && run.player && (
          <p className="type-text mb-3 flex items-center gap-2">
            <Check className="size-4 shrink-0" strokeWidth={3} aria-hidden="true" />
            {TEXT.won(run.player, run.stake)}
          </p>
        )}
        <h3><Name className="type-title max-lg:[--size:2.125rem] short:[--size:1.75rem]">{t.name}</Name></h3>
        <p className="type-text mt-1.5 flex flex-wrap items-center gap-2">
          <Badge category={t.category} />
          {TEXT.round(run.round, roundsOf(t))}
        </p>
        <p className="mt-2.5 flex flex-wrap items-baseline gap-x-2.5 pb-0.5 whitespace-nowrap lg:pb-1.5 lg:mt-6">
          <span className="type-count -ml-0.5 max-[380px]:text-[min(4.5rem,25vw)]">{big}</span>
          <span className="type-title normal-case">
            {small} {TEXT.left}
          </span>
        </p>
        <button className={`${mainButton} pointer-events-auto mt-2.5 w-full lg:mt-5`} onClick={onPick}>
          {TEXT.pick}
        </button>
        <p className="type-text mt-1 -mb-1.5 lg:-mb-1 lg:mt-2.5 text-center lg:text-left">{TEXT.noPick}</p>
      </div>
    </div>
  )
}

function Waiting({ t, run, onPick, onOpen }: CardProps) {
  const { moment, player = "" } = run
  const out = moment === "out"
  return (
    <div className="glass corner-22 press p-4 lg:flex lg:items-center lg:gap-8 lg:p-6" style={slab(t.court)}>
      <button className="cover" onClick={onOpen} aria-label={t.name} />
      <Arena t={t} crowd={out ? "out" : "full"} size={SMALL} leans className="absolute top-3.5 right-4 origin-top-right max-[359px]:scale-75 lg:hidden" />
      <div className="pointer-events-none relative flex flex-1 gap-4 lg:gap-6">
        <p className="type-name w-11 shrink-0 self-center text-center lg:text-4xl">{TEXT.shortRound(run.round, roundsOf(t))}</p>
        <div className="min-w-0 flex-1">
          {/* Beside the stadium. */}
          <div className="max-[359px]:pr-[86px] min-[360px]:max-lg:pr-[112px]">
            <h3><Name className="type-name">{t.name}</Name></h3>
            <Badge category={t.category} className="mt-1.5" />
          </div>
          <p className="type-text mt-1.5 flex items-center gap-2">
            {moment === "live" && <Dot />}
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
      <Arena t={t} crowd={out ? "out" : "full"} size={{ w: 130, h: 100 }} leans className={`hidden lg:block ${moment === "picked" ? "" : "ml-auto"}`} />
    </div>
  )
}
