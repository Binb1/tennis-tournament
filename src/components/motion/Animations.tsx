import type { CSSProperties } from "react"

import { Ball, BouncingBall } from "@/components/motion/Ball"
import { Trophy, type Metal } from "@/components/motion/Trophy"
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

/** Half of the net, seen from the side: the far one is behind the ball, the near one in front. Its strands bow with the ball (mo-strand). */
function Net({ near = false }: { near?: boolean }) {
  // From the far post (0) to the near one (1), and from the ground (0) to the tape (1).
  const x = (s: number) => 17 + 16 * s
  const ground = (s: number) => 27 + 16 * s
  const high = (s: number) => 15 + 4 * s
  const bow = (n: number) => 36 * n * (1 - n)
  return (
    <svg viewBox="0 0 56 44" className={near ? "z-1" : undefined}>
      {(near ? [2 / 3, 5 / 6] : [1 / 6, 1 / 3, 1 / 2]).map((s) => {
        return (
          <g key={s} transform={`translate(${x(s)} ${ground(s)})`} clipPath="inset(0 -9px)">
            <path className="mo-strand" d={`M0 0Q${bow(s)} ${-high(s) / 2} 0 ${-high(s)}`} />
          </g>
        )
      })}
      {[0.2, 0.47, 0.74].map((h) => (
        // Across the net: the same arc, laid along it. Half of it is hidden.
        <g key={h} transform={`matrix(1 0 1 ${1 + h / 4} 17 ${27 - 15 * h})`} clipPath={`inset(${near ? "8px" : 0} -9px ${near ? 0 : "8px"} -9px)`}>
          <path className="mo-strand" d={`M0 0Q${bow(h)} 8 0 16`} />
        </g>
      ))}
      <path d={near ? "M33 24V43L25 35" : "M17 12V27L25 35"} className="mo-edge" />
      <path d={near ? "M25 18L33.3 24.2" : "M25 18L16.7 11.8"} className="mo-tape" />
    </svg>
  )
}

/** A pick is played, once, in the place of a word (remount to replay). Won: the ball goes over the net and in. Lost: the net stops it. */
export function PickMoment({ result }: { result: "won" | "lost" }) {
  return (
    <span aria-hidden="true" className={cn("mo-play", result === "won" ? "mo-won" : "mo-lost")}>
      <Net />
      {result === "won" && <span className="mo-dust" />}
      <span className="mo-x">
        <span className="mo-shadow" />
        <span className="mo-y">
          <Ball />
        </span>
      </span>
      <Net near />
    </span>
  )
}

/** Where each ball goes: across, up, its size, how long it flies and when it leaves. */
const BURST = [
  [-20, 44, 8, 1.15, 0],
  [3, 64, 11, 1.4, 0.05],
  [24, 46, 7, 1.2, 0.12],
  [46, 78, 13, 1.5, 0.02],
  [70, 54, 9, 1.3, 0.1],
  [94, 66, 10, 1.4, 0.06],
  [122, 40, 7, 1.1, 0.14],
]

/** A few balls thrown up in the air from one point, once. */
export function BallBurst({ className }: { className?: string }) {
  return (
    <span aria-hidden="true" className={cn("mo-burst", className)}>
      {BURST.map(([x, up, size, time, wait]) => (
        <span key={x} style={{ "--x": `${x}px`, "--up": `${up}px`, "--size": `${size}px`, "--time": `${time}s`, "--wait": `${wait}s`, "--turn": `${x * 5}deg` } as CSSProperties}>
          <Ball />
        </span>
      ))}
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

const METAL: Record<number, Metal> = { 1: "gold", 2: "silver", 3: "bronze" }

/** The top 3 of the season: a cup on each step. `ranks`: with ties (1, 1, 3), the metal follows the rank. */
export function Podium({ names, ranks, className }: { names: string[]; ranks: number[]; className?: string }) {
  return (
    <div className={cn("mo-podium grid grid-cols-3 items-end gap-2", className)}>
      {[1, 0, 2].map((i) => (
        <div key={i} className="flex min-w-0 flex-col items-center" style={{ "--wait": `${0.24 - i * 0.12}s` } as CSSProperties}>
          <span className="type-text mb-1.5 w-full truncate text-center">{names[i]}</span>
          <Trophy metal={METAL[ranks[i]]} className={i ? "w-10" : "w-13"} />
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
