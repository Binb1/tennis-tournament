import { Check, X } from "lucide-react"
import { Link } from "react-router-dom"

import { ErrorBox } from "@/components/court/AppShell"
import { Flag } from "@/components/court/PlayerLabel"
import { JoinButton, type Joining } from "@/components/season/Join"
import { Arena, Badge, Ball, Name, OnNow } from "@/components/season/Parts"
import { playOf } from "@/components/season/plays"
import { cardOf, crowdOf, dayAndMonth, isOn, pathOf } from "@/components/season/season"
import type { Step, Stop } from "@/components/season/tour"
import { roundName, roundShort, t as text } from "@/lib/i18n"
import { bonusPoints, maxPoints, roundsOfDraw } from "@/lib/scoring"
import { formatLeft } from "@/lib/time"
import { cn } from "@/lib/utils"

/** The chosen stop of my season: its stadium, my run there round after round, and what there is to do. */
export function StopCard({ stop, now, joining }: { stop: Stop; now: number; joining: Joining }) {
  const { t, run, row } = stop
  const current = playOf(stop, now)
  const play = current?.moment === "pick" && current
  const bonus = bonusPoints(t.category)
  return (
    <article key={t.id} className="card animate-arrive p-4 lg:p-5" style={cardOf(t)}>
      <Arena t={t} crowd={crowdOf(t)} px={[300, 340]} alive={isOn(t)} className="mx-auto -mt-16 mb-1 w-[74%] lg:-mt-22 lg:w-[76%]" />
      <h2>
        <Link to={pathOf(t)}>
          <Name className="type-title [--size:2rem]">{t.name}</Name>
        </Link>
      </h2>
      <p className="type-text mt-2 flex flex-wrap items-center gap-2">
        <Badge category={t.category} />
        {isOn(t) ? <OnNow /> : t.start && dayAndMonth(t.start)}
      </p>
      {run ? (
        <>
          <ol className="type-text mt-3 border-t border-white/20 pt-1.5">
            {run.steps.map((step) => (
              <Round key={step.idx} step={step} />
            ))}
            {run.won && <Bonus label={text("points.lastStandingTitle")} points={bonus} />}
            {run.champion && <Bonus label={text("points.championTitle")} points={bonus} />}
          </ol>
          <div className="mt-2 flex items-end justify-between gap-3 border-t border-white/20 pt-3">
            <p className="type-text font-semibold">{t.state}</p>
            <p className="type-title leading-none! whitespace-nowrap tabular-nums">
              {run.points}
              <span className="ml-1.5 font-sans text-[0.9375rem] font-medium normal-case">{text("season.pts")}</span>
            </p>
          </div>
        </>
      ) : (
        <p className="type-text mt-3 border-t border-white/20 pt-3">
          {t.state}
          {t.status === "registration" && <span className="text-chalk/85"> · {text("tour.worth", { count: maxPoints(t.category, roundsOfDraw(row.draw_size)) })}</span>}
        </p>
      )}
      {play && (
        <>
          <Link to={pathOf(t)} className="btn btn-chalk mt-4 w-full">
            {text("tournaments.pickPlayer")}
          </Link>
          <p className="type-text mt-2 text-center">
            {text("tournaments.leftToPick", { left: formatLeft(play.left, false) })} · {roundName(play.round!.name)}
          </p>
        </>
      )}
      {t.joinable && <JoinButton t={t} joining={joining} className="btn btn-chalk mt-4 w-full" />}
      {joining.failed?.id === t.id && <div className="mt-3"><ErrorBox message={joining.failed.message} /></div>}
    </article>
  )
}

function Round({ step: { round, player, country, result, points } }: { step: Step }) {
  return (
    <li className="flex min-h-8 items-center gap-2.5">
      <span className="w-9 shrink-0 font-semibold">
        <span aria-hidden="true">{roundShort(round)}</span>
        <span className="sr-only">{roundName(round)}</span>
      </span>
      <Flag code={country} />
      <span className={cn("min-w-0 flex-1 truncate font-semibold", player && result === "lost" && "line-through decoration-white/70")}>{player ?? text("tour.noPick")}</span>
      {result === "won" && <Check className="size-4 shrink-0" strokeWidth={3} aria-label={text("shell.resultWon")} />}
      {result === "lost" && <X className="size-4 shrink-0" strokeWidth={3} aria-label={text("shell.resultLost")} />}
      {result ? <span className="w-8 shrink-0 text-right tabular-nums">{points > 0 && `+${points}`}</span> : <span className="shrink-0 text-chalk/85">{text("tour.onCourt")}</span>}
    </li>
  )
}

const Bonus = ({ label, points }: { label: string; points: number }) => (
  <li className="flex min-h-8 items-center gap-2.5">
    <span className="grid w-9 shrink-0 place-items-center">
      <Ball />
    </span>
    <span className="flex-1 font-semibold">{label}</span>
    <span className="w-8 text-right tabular-nums">+{points}</span>
  </li>
)
