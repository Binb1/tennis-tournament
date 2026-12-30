import { Ball, Block } from "@/components/season/Parts"
import { bright, COURTS, dayAndMonth, isPast, isSlam, monthOf, type Court, type SeasonTournament, type Standing } from "@/components/season/season"
import { TEXT } from "@/components/season/texts"
import { cn } from "@/lib/utils"

const DAY = 24 * 3600e3
const time = (iso: string) => Date.parse(`${iso}T00:00:00Z`)

/**
 * The whole season on one line, by date: thick and solid up to the ball, which is today; then thin and pale, the line to come.
 * Its colours are the courts of each part of the year, its gold marks the Grand Slams. Above it, my points and my rank.
 */
export function SeasonLine({ all, today, me }: { all: SeasonTournament[]; today: string; me: Standing }) {
  const first = all.reduce((min, t) => (t.start < min ? t.start : min), all[0].start)
  const last = all.reduce((max, t) => (t.end > max ? t.end : max), all[0].end)
  /** Where a day is on the line, in %. */
  const at = (ms: number) => Math.min(100, Math.max(0, ((ms - time(first)) / (time(last) + DAY - time(first))) * 100))
  const now = at(time(today) + DAY / 2)
  const played = all.filter((t) => isPast(t, today)).length

  // Each part of the year goes from its first tournament to the first one of the next part.
  const starts = COURTS.flatMap((court) => {
    const days = all.filter((t) => t.court === court).map((t) => t.start).sort()
    return days.length ? [{ court, from: at(time(days[0])) }] : []
  }).sort((a, b) => a.from - b.from)
  // A hair of nothing between two parts.
  const line = (color: (court: Court) => string) =>
    `linear-gradient(90deg, ${starts.map(({ court, from }, i) => `${color(court)} ${from}% calc(${starts[i + 1]?.from ?? 102}% - 2px), transparent 0 ${starts[i + 1]?.from ?? 102}%`).join(", ")})`

  const months = Array.from({ length: Number(last.slice(5, 7)) - Number(first.slice(5, 7)) + 1 }, (_, i) => {
    const year = Number(first.slice(0, 4))
    const month = Number(first.slice(5, 7)) + i
    const key = `${year}-${String(month).padStart(2, "0")}`
    return { key, name: monthOf(`${key}-01`), middle: (at(Date.UTC(year, month - 1)) + at(Date.UTC(year, month))) / 2 }
  })

  return (
    <Block title={TEXT.season}>
      <div className="glass glass-clear corner-22 @container p-4 lg:px-6">
        <div className="flex flex-wrap items-baseline justify-between gap-x-3">
          <p className="type-name @max-[17rem]:[--size:1.375rem]">{TEXT.points(me.points)}</p>
          {me.rank && (
            <p className="ml-auto flex flex-wrap items-baseline justify-end gap-x-1.5">
              <span className="type-name @max-[17rem]:[--size:1.375rem]">{TEXT.rank(me.rank)}</span> <span className="type-text [font-stretch:92%]">{TEXT.ofPlayers(me.players)}</span>
            </p>
          )}
        </div>
        <div className="type-text mt-1 flex flex-wrap items-baseline justify-between gap-x-3 [font-stretch:92%]">
          <p>
            {TEXT.playedOf(played, all.length)}
            <span className="@max-md:hidden"> {TEXT.playedWhat}</span> {TEXT.played}
          </p>
          {me.rank && me.rival && <p className="ml-auto text-right">{TEXT.gap(me.points - me.rival.points, me.rival.name)}</p>}
        </div>
        <div role="img" aria-label={TEXT.seasonSpoken(dayAndMonth(first), dayAndMonth(last), played, all.length)} className="relative mt-4 h-6">
          <span className="absolute inset-x-0 top-[10px] h-1 opacity-85" style={{ background: line((court) => `oklch(from var(--court-${court}) 0.8 calc(c * 0.72) h)`), clipPath: `inset(0 0 0 ${now}% round 2px)` }} />
          <span className="absolute inset-x-0 top-[7px] h-2.5" style={{ background: line(bright), clipPath: `inset(0 ${100 - now}% 0 0 round 5px)` }} />
          {all.filter(isSlam).map((t) => (
            <span
              key={t.id}
              className="absolute top-[3px] h-[18px] w-1 -translate-x-1/2 rounded-full bg-[#f6c945] shadow-[0_0_0_1.5px_rgb(20_24_48/0.65)]"
              style={{ left: `${at((time(t.start) + time(t.end) + DAY) / 2)}%` }}
            />
          ))}
          <span className="absolute top-0 -translate-x-1/2" style={{ left: `${now}%` }}>
            <Ball className="size-6" />
          </span>
        </div>
        {/* One letter each on a phone. */}
        <p aria-hidden="true" className="type-text relative mt-1 h-5">
          {months.map(({ key, name, middle }) => (
            <span key={key} className={cn("absolute -translate-x-1/2", key === today.slice(0, 7) ? "font-bold" : "opacity-75")} style={{ left: `${middle}%` }}>
              {name[0]}
              <span className="@max-md:hidden">{name.slice(1, 3)}</span>
            </span>
          ))}
        </p>
      </div>
    </Block>
  )
}
