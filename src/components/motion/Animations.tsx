import type { CSSProperties } from "react"

import { Ball, BouncingBall } from "@/components/motion/Ball"
import { Trophy, type Metal, type Shape } from "@/components/motion/Trophy"
import { t } from "@/lib/i18n"
import { cn } from "@/lib/utils"
import "@/components/motion/motion.css"

/** Loading: a ball bouncing on a line of the court. */
export function Loader({ label = t("shell.loading") }: { label?: string }) {
  return (
    <div role="status" className="flex flex-col items-center gap-3 py-10">
      <span className="mo-loader">
        <BouncingBall />
      </span>
      <span className="micro-label">{label}</span>
    </div>
  )
}

/** A pick is played, once, in the place of a word (remount to replay): a line of the court from above. The ball leaves its mark on it, in, or past it, out. */
export function PickMoment({ result }: { result: "won" | "lost" }) {
  return (
    <span aria-hidden="true" className={cn("mo-call", result === "won" ? "mo-in" : "mo-out")}>
      <span className="mo-mark" />
      <span className="mo-way">
        <span className="mo-under" />
        <Ball />
      </span>
    </span>
  )
}

/** The last hour before a lock: a line as long as the hour. The ball bounces along it as before a serve, quicker in the last ten minutes. */
export function LastHour({ left, className }: { left: number; className?: string }) {
  return (
    <div aria-hidden="true" className={cn("mo-hour", left < 600_000 && "mo-hurry", className)} style={{ "--gone": 1 - left / 3_600_000 } as CSSProperties}>
      <BouncingBall />
    </div>
  )
}

/** Beside a rank that went up: an arrow that keeps rising. */
export function ClimbArrow() {
  return (
    <span aria-hidden="true" className="mo-up">
      <svg viewBox="0 0 12 12" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round">
        <path d="M6 10.8V1.4M1.8 5.5L6 1.3L10.2 5.5M6 26.8V17.4M1.8 21.5L6 17.3L10.2 21.5" />
      </svg>
    </span>
  )
}

/** As in a real final: the cup for the winner, a plate for the next ones. */
const PRIZE: Record<number, [Metal, Shape, string]> = { 1: ["gold", "urn", "h-24"], 2: ["silver", "plate", "h-14"], 3: ["bronze", "plate", "h-14"] }

function Prize({ rank }: { rank: number }) {
  const [metal, shape, height] = PRIZE[rank]
  return <Trophy metal={metal} shape={shape} className={height} />
}

/** The top 3 of the season: a trophy on each step. `ranks`: with ties (1, 1, 3), it follows the rank. */
export function Podium({ names, ranks, className }: { names: string[]; ranks: number[]; className?: string }) {
  return (
    <div className={cn("mo-podium grid grid-cols-3 items-end gap-2", className)}>
      {[1, 0, 2].map((i) => (
        <div key={i} className="flex min-w-0 flex-col items-center" style={{ "--wait": `${0.24 - i * 0.12}s` } as CSSProperties}>
          <span className="type-text mb-1.5 w-full truncate text-center">{names[i]}</span>
          <Prize rank={ranks[i]} />
          <div className="type-name flex w-full items-start justify-center rounded-t-xl bg-(--tone) pt-2.5 tabular-nums" style={{ height: [84, 60, 42][i] }}>
            {ranks[i]}
          </div>
        </div>
      ))}
    </div>
  )
}

/** Round after round up to the title: a ball goes through a draw. */
export function WonDraw() {
  const way = "M3 19H19Q23 19 23 15V17Q23 13 27 13H41Q45 13 45 17V22Q45 26 49 26H74"
  return (
    <span aria-hidden="true" className="mo-draw">
      <svg viewBox="0 0 84 52">
        <path d="M3 7H19Q23 7 23 11V13M3 33H19Q23 33 23 37V41Q23 45 19 45H3M23 39H41Q45 39 45 35V26" />
        <path d={way} pathLength="1" />
      </svg>
      <Ball />
    </span>
  )
}
