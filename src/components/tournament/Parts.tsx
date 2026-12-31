import { useLayoutEffect, useRef, type CSSProperties, type MouseEvent, type ReactNode } from "react"
import { Check, Minus, X } from "lucide-react"

import { Box } from "@/components/court/AppShell"
import { BallBoyRun } from "@/components/pixel/Animations"
import { CHIP_LABEL, shortName, type ChipState } from "@/components/tournament/data"
import { flagEmoji } from "@/lib/flags"
import { locale, roundName, roundShort, t } from "@/lib/i18n"
import type { Player, Round } from "@/lib/supabase"
import { formatLeft, useNow } from "@/lib/time"
import { cn } from "@/lib/utils"

/** The pieces of the page of a tournament, as in the iPhone app (CourtCard.swift). */

/** A part of the page, with its heading. */
export function Part({ title, aside, className, children }: { title: string; aside?: ReactNode; className?: string; children: ReactNode }) {
  return (
    <section className={className}>
      <div className="mb-2 flex min-h-11 flex-wrap items-center justify-between gap-x-4 px-1">
        <h2 className="type-head">{title}</h2>
        {aside}
      </div>
      {children}
    </section>
  )
}

/** A card with only a sentence. */
export const Message = ({ children }: { children: ReactNode }) => <Box className="p-4 text-[1.0625rem] lg:px-6">{children}</Box>

/** A few words in big letters, then a line about them. */
export function Statement({ title, children }: { title: string; children: ReactNode }) {
  return (
    <div>
      <p className="type-title text-balance [--size:2.125rem] lg:[--size:2.75rem]">{title}</p>
      <p className="mt-1.5 text-[0.9375rem] text-pretty">{children}</p>
    </div>
  )
}

/**
 * A card that is my half of a court, seen from above: the two service boxes, then the back of the court. Its lines are the
 * grid of the card, with the same strip of shade all round. `beside`: under the baseline, what is beside the court.
 */
export function HalfCourt({ left, right, beside, children }: { left: ReactNode; right: ReactNode; beside?: ReactNode; children: ReactNode }) {
  return (
    <div className="card overflow-clip p-3 before:z-1">
      {/* The shade is the shadow of the court, cut by the card. */}
      <div className="corner-10 relative border-[1.67px] border-white/80 shadow-[0_0_0_100vmax_rgb(0_0_0/0.3)]">
        <div className="grid grid-cols-2 border-b-[1.67px] border-white/80">
          <div className="min-w-0 border-r-[1.67px] border-white/80 py-3 pr-2 pl-3 min-[360px]:pl-4 lg:px-6 lg:py-4">{left}</div>
          <div className="min-w-0 py-3 pr-2 pl-3 min-[360px]:pl-4 lg:px-6 lg:py-4">{right}</div>
        </div>
        <div className="relative px-3 py-3 min-[360px]:px-4 lg:px-6 lg:py-5">{children}</div>
        {/* The mark of the baseline. */}
        <span aria-hidden="true" className="absolute bottom-0 left-1/2 h-3 w-[1.67px] -translate-x-1/2 bg-white/80" />
      </div>
      {beside && <div className="relative px-3 pt-3 min-[360px]:px-4 lg:px-6 lg:pt-4 lg:pb-1">{beside}</div>}
    </div>
  )
}

/** Big letters on one line, smaller when they are long. A capital is at most 0.54 em wide, one with another. */
export function BigWord({ children, className }: { children: string; className?: string }) {
  return (
    <span className="@container block">
      <span className={cn("type-title block whitespace-nowrap", className)} style={{ "--fit": `${(100 / children.length / 0.54).toFixed(1)}cqi` } as CSSProperties}>
        {children}
      </span>
    </span>
  )
}

/** A player's flag on a disc of glass; a "?" until he is known. */
export function FlagDisc({ player, className }: { player?: Player; className?: string }) {
  return (
    <span aria-hidden="true" className={cn("inline-flex size-[38px] shrink-0 items-center justify-center rounded-full bg-white/12 text-[19px] leading-none font-semibold inset-ring inset-ring-white/25", className)}>
      {player ? (flagEmoji(player.country) ?? player.name[0]) : "?"}
    </span>
  )
}

/** In play: a white dot that breathes. */
export function LiveDot({ className }: { className?: string }) {
  return <span aria-hidden="true" className={cn("animate-breathe inline-block size-2.5 shrink-0 rounded-full bg-white", className)} />
}

/** "42min 13s" in two: the first part to write big. */
const inTwo = (left: string) => /^(<?\d+(?:\s?\D+?(?=\s?\d))?)\s?(.*)$/.exec(left)?.slice(1) ?? [left, ""]

/**
 * When a round locks: the day, and the time left in big figures (live seconds in the last hour, with the ball boy).
 * `points`: for winning it, when they are not said beside. `planned`: a later round follows the order of play, its lock is only
 * an estimate until then. `toDo`: I have no pick yet, the time is yellow.
 */
export function LockLine({ round, points, planned = false, toDo = false }: { round: Round; points?: number; planned?: boolean; toDo?: boolean }) {
  const now = useNow(1000)
  const left = new Date(round.locks_at).getTime() - now
  const [big, small] = inTwo(formatLeft(left))
  const day = new Date(round.locks_at).toLocaleString(locale(), { weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" })
  return (
    <div>
      <div className="flex items-center justify-between gap-3">
        <div className="min-w-0">
          <p className="font-semibold">{t(planned ? "tournament.lockPlanned" : "tournament.locksIn")}</p>
          <p className="text-[0.8125rem] leading-snug text-pretty">
            {day}
            {planned && t("tournament.plannedNote")}
            {points != null && ` · +${t("stake.pts", { n: points })}`}
          </p>
        </div>
        <p role="timer" className={cn("shrink-0 font-display whitespace-nowrap normal-case tabular-nums", toDo && "text-ball")}>
          <span className="text-[min(3rem,13vw)] leading-none">{big}</span>
          {small && <span className="ml-1.5 text-[min(1.5rem,6.5vw)] leading-none">{small}</span>}
        </p>
      </div>
      {!planned && left > 0 && left < 3_600_000 && <BallBoyRun className="-mb-2" />}
    </div>
  )
}

/** A share of a whole: a thin bar. */
export function Bar({ share, dim = false, className }: { share: number; dim?: boolean; className?: string }) {
  return (
    <span aria-hidden="true" className={cn("block h-[5px] overflow-clip rounded-full bg-white/15", className)}>
      <span className={cn("block h-full rounded-full transition-[width]", dim ? "bg-white/45" : "bg-white/90")} style={{ width: `${share * 100}%` }} />
    </span>
  )
}

/**
 * Something to choose, over the page: from the bottom on a phone, in the middle on a computer. `busy`: a save is running,
 * the window waits for its answer.
 */
export function Sheet({ title, busy, onClose, children }: { title: string; busy: boolean; onClose: () => void; children: ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null)
  const pressedOutside = useRef(false)
  const close = () => !busy && onClose()
  // On the page around the window, not on an empty part of it.
  const outside = (e: MouseEvent<HTMLDialogElement>) => {
    const box = e.currentTarget.getBoundingClientRect()
    return e.target === e.currentTarget && (e.clientX < box.left || e.clientX > box.right || e.clientY < box.top || e.clientY > box.bottom)
  }
  // Before it leaves the page, so that the focus goes back to the button that opened it.
  useLayoutEffect(() => {
    const dialog = ref.current!
    dialog.showModal()
    return () => dialog.close()
  }, [])
  return (
    <dialog
      ref={ref}
      aria-label={title}
      onCancel={(e) => {
        e.preventDefault()
        close()
      }}
      // The browser may close it all the same (Escape twice).
      onClose={() => {
        if (!ref.current || ref.current.open) return
        if (busy) ref.current.showModal()
        else onClose()
      }}
      // Both ends of the press: text selected up to the outside keeps the window.
      onPointerDown={(e) => (pressedOutside.current = outside(e))}
      onClick={(e) => pressedOutside.current && outside(e) && close()}
      className="m-0 mt-auto h-[calc(100dvh-2.5rem)] max-h-none w-full max-w-none overflow-y-auto overscroll-contain rounded-t-[28px] bg-(--page) bg-linear-115 from-(--page) to-(--page-light) text-chalk backdrop:bg-black/60 open:animate-arrive md:m-auto md:h-[min(48rem,calc(100dvh-4rem))] md:w-[42rem] md:rounded-[28px]"
    >
      <div className="sticky top-0 z-20 flex items-center gap-3 bg-(--page) px-4 py-3 md:px-6">
        <button onClick={close} disabled={busy} aria-label={t("tournament.close")} className="btn size-11 min-h-0 shrink-0 p-0">
          <X className="size-5" aria-hidden="true" />
        </button>
        <h2 className="type-name min-w-0 flex-1">{title}</h2>
      </div>
      <div className="px-4 pt-2 pb-8 md:px-6">{children}</div>
    </dialog>
  )
}

const STEP_ICON = { won: Check, lost: X, pending: LiveDot, missing: Minus, waived: Check, open: null } as const

/**
 * A run in one line of small capsules: each round won, lost, in play or missed, then the ones still to come. `named`: with
 * the players.
 */
export function Steps({ steps, named = false, label, className }: { steps: { round: Round; state: ChipState | null; player?: Player }[]; named?: boolean; label?: string; className?: string }) {
  return (
    <ol aria-label={label} className={cn("flex flex-wrap", named ? "gap-1.5" : "gap-x-2 gap-y-1 min-[430px]:gap-x-3", className)}>
      {steps.map(({ round, state, player }) => {
        const Icon = state && STEP_ICON[state]
        const words = [player?.name, state && (state !== "open" || !player) && t(CHIP_LABEL[state])].filter(Boolean).join(" · ") || "–"
        return (
          <li key={round.id} title={`${roundName(round.name)} · ${words}`} className={cn(named ? "capsule min-h-7 px-2.5 py-1" : "inline-flex items-center gap-1 text-[0.8125rem] font-semibold", state === "lost" || state === "missing" ? "text-chalk-dim" : !state && "font-medium text-chalk-dim")}>
            {roundShort(round.name)}
            {named && player && (
              <span className="font-medium">
                {flagEmoji(player.country)} <span className={cn(state === "lost" && "line-through")}>{shortName(player.name)}</span>
              </span>
            )}
            {named && !player && state && <span className="font-medium">{t(CHIP_LABEL[state])}</span>}
            {Icon && <Icon aria-hidden="true" className={state === "pending" ? "size-2" : "size-3.5"} strokeWidth={3} />}
            <span className="sr-only">{words}</span>
          </li>
        )
      })}
    </ol>
  )
}
