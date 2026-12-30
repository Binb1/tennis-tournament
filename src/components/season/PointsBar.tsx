import { Ball, Block } from "@/components/season/Parts"
import { bright, COURTS, sumPoints, type SeasonTournament, type Standing } from "@/components/season/season"
import { TEXT } from "@/components/season/texts"

/** My points against number 1: my part in the colours of the courts that gave them, the ball is me, the net is number 1. */
export function PointsBar({ all, me }: { all: SeasonTournament[]; me: Standing }) {
  const parts = COURTS.map((court) => ({ court, points: sumPoints(all.filter((t) => t.court === court)) })).filter((p) => p.points)
  const behind = me.first.points - me.points
  // The way ends before the net: level with number 1, the ball does not touch it.
  const place = `calc((100% - 18px) * ${Math.min(1, me.points / me.first.points)})`
  return (
    <Block title={TEXT.season}>
      <div className="glass glass-clear p-4 lg:px-6">
        <div className="flex flex-wrap items-baseline justify-between gap-x-3">
          <p className="type-name">{TEXT.points(me.points)}</p>
          <p className="flex flex-wrap items-baseline gap-x-1.5">
            <span className="type-name">{TEXT.rank(me.rank)}</span> <span className="type-text">{TEXT.ofPlayers(me.players)}</span>
          </p>
        </div>
        <div aria-hidden="true" className="relative mt-3 h-6">
          <span className="absolute inset-x-0 inset-y-[7px] rounded-full bg-ink/45" />
          <span className="absolute inset-y-[7px] left-0 flex gap-0.5 overflow-hidden rounded-l-full transition-[width] duration-700 ease-serve motion-reduce:transition-none" style={{ width: place }}>
            {parts.map(({ court, points }) => (
              <span key={court} className="basis-0" style={{ flexGrow: points, backgroundColor: bright(court) }} />
            ))}
          </span>
          <span className="absolute top-0 -translate-x-1/2 transition-[left] duration-700 ease-serve motion-reduce:transition-none" style={{ left: place }}>
            <Ball className="size-6" />
          </span>
          <span className="absolute inset-y-0 right-0 w-[3px] rounded-full bg-chalk" />
        </div>
        <p className="type-text mt-2 text-right">{behind > 0 ? TEXT.behind(behind, me.first.name) : TEXT.ahead}</p>
      </div>
    </Block>
  )
}
