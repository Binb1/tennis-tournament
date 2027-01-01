import { useEffect, useRef } from "react"

import { Ball } from "@/components/season/Parts"
import { bright, isOn, isOver, monthKey, pointsText, shortDate, shortMonth } from "@/components/season/season"
import type { Stop } from "@/components/season/tour"
import { t as text } from "@/lib/i18n"
import { cn, smooth } from "@/lib/utils"

/** How high the best tournament of the year stands, in px. */
const HEIGHT = 112

/** The year on one line, a place for each tournament in order: what it gave me as a bar in the colour of its court, and a dot for those to come. */
export function YearLine({ stops, now, chosen, onChoose }: { stops: Stop[]; now: number; chosen: Stop; onChoose: (id: string) => void }) {
  const scroller = useRef<HTMLDivElement>(null)
  const top = Math.max(60, ...stops.map((s) => s.run?.points ?? 0))
  const at = stops.indexOf(chosen)
  useEffect(() => {
    const el = scroller.current!
    el.scrollTo({ left: ((at + 0.5) / stops.length) * el.scrollWidth - el.clientWidth / 2, behavior: smooth() })
  }, [at, stops.length])
  const month = (s: Stop) => monthKey(s.t.start!.getTime())
  // Today: after the last one that began.
  const today = stops.filter((s) => s.t.status !== "registration").length
  const mine = stops.filter((s) => s.me)
  const counts = [
    ["tour.finished", mine.filter((s) => isOver(s.t)).length],
    ["tour.playing", mine.filter((s) => isOn(s.t) && s.me!.alive).length],
    ["tour.coming", mine.filter((s) => s.t.status === "registration").length],
  ] as const
  return (
    <section aria-label={text("tour.year")}>
      <div className="mb-3 flex flex-wrap items-baseline justify-between gap-x-5">
        <h2 className="type-head">{text("tour.year")}</h2>
        <p className="type-text text-chalk/85">{counts.flatMap(([key, count]) => (count ? text(key, { count }) : [])).join(" · ")}</p>
      </div>
      <div className="card overflow-hidden">
        <div ref={scroller} className="overflow-x-auto px-3 [scrollbar-color:rgb(255_255_255/0.3)_transparent] [scrollbar-width:thin] lg:px-5">
          <div className="relative flex h-[200px] items-stretch pt-4" style={{ minWidth: stops.length * 17 }}>
            {stops.map((stop, i) => {
              const { t, run, me } = stop
              const on = stop === chosen
              const opens = !i || month(stop) !== month(stops[i - 1])
              return (
                <div key={t.id} className={cn("relative min-w-0 flex-1 pb-11", opens && "border-l border-white/12", i === today && "z-10")}>
                  {i === today && <Ball className="absolute bottom-[34px] left-0 size-5 -translate-x-1/2" />}
                  {opens && (
                    <span className={cn("type-text absolute bottom-3 left-1.5 whitespace-nowrap capitalize", month(stop) === monthKey(now) ? "font-bold" : "text-chalk/85")}>
                      {shortMonth(t.start!)}
                    </span>
                  )}
                  <button
                    onClick={() => onChoose(t.id)}
                    aria-pressed={on}
                    aria-label={[t.place, shortDate(t.start!), run && pointsText(run.points)].filter(Boolean).join(", ")}
                    className="group flex h-full w-full flex-col items-center justify-end border-b border-white/25"
                  >
                    {run && (on || run.points >= 10) && <span className={cn("mb-1 font-num text-[0.9375rem] leading-none tabular-nums", !on && "opacity-85")}>{run.points}</span>}
                    {run ? (
                      <span
                        className={cn("w-[72%] max-w-4 rounded-t-[4px] group-hover:brightness-125", on && "outline-2 outline-offset-1 outline-white")}
                        style={{ height: Math.max(4, (run.points / top) * HEIGHT), background: run.won ? "#fff" : bright(t.ground) }}
                      />
                    ) : (
                      <span
                        className={cn(
                          "mb-[-5px] size-[9px] rounded-full",
                          me ? "border-2 border-white bg-(--tone)" : "scale-60 bg-white/40 group-hover:bg-white",
                          on && "scale-100 outline-2 outline-offset-2 outline-white",
                        )}
                      />
                    )}
                  </button>
                </div>
              )
            })}
          </div>
        </div>
      </div>
    </section>
  )
}
