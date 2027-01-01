import type { ReactNode } from "react"
import { Link } from "react-router-dom"
import { ChevronDown } from "lucide-react"

import { Box } from "@/components/court/AppShell"
import { roundName, t } from "@/lib/i18n"
import { bonusPoints, categoryOf, maxPoints, roundPoints, type Category } from "@/lib/scoring"
import type { Round } from "@/lib/supabase"
import { cn } from "@/lib/utils"

/** The level of a tournament: "ATP 500", or the short form ("500") when `short`. All in one quiet style but the Grand Slams, in gold. */
export function CategoryBadge({ category, short = false, className }: { category: Category; short?: boolean; className?: string }) {
  const c = categoryOf(category)
  return (
    <span
      className={cn(
        "inline-flex items-center rounded-[7px] px-2 py-1 text-[0.875rem] leading-none font-bold tracking-[0.02em] whitespace-nowrap uppercase",
        category === "grand_slam" ? "bg-slam text-ink" : "bg-black/30 text-white",
        className,
      )}
    >
      {short ? c.short : c.label}
    </span>
  )
}

/** Tournament page: what's at stake, with the breakdown per round and the bonuses on tap. */
/** `scored`: my season points here so far, shown once I play (undefined: not shown). `about`: a quiet last line. */
export function StakeCard({ category, rounds, scored, about }: { category: Category; rounds: Round[]; scored?: number; about?: ReactNode }) {
  const lastIdx = Math.max(0, ...rounds.map((r) => r.idx))
  const bonus = bonusPoints(category)
  const most = t("stake.upTo", { max: maxPoints(category, rounds.length) })
  const lines = [
    ...rounds.map((r) => ({ label: t("stake.roundWon", { round: roundName(r.name) }), pts: roundPoints(category, r.idx, lastIdx) })),
    { label: t("stake.lastStanding"), pts: bonus },
    { label: t("stake.goodChampion"), pts: bonus },
  ]

  return (
    <Box>
      <details className="group">
        <summary className="flex min-h-16 cursor-pointer list-none items-center gap-3 rounded-[inherit] px-4 py-3 lg:px-6 [&::-webkit-details-marker]:hidden">
          <span className="min-w-0 flex-1">
            <span className="block text-[1.0625rem] font-semibold">{categoryOf(category).label}</span>
            <span className="block text-[0.9375rem] text-chalk-dim">
              {scored != null && `${t("stake.scored")} ${t("stake.pts", { n: scored })} · `}
              {most}
            </span>
          </span>
          <ChevronDown aria-hidden="true" className="size-5 shrink-0 transition-transform group-open:rotate-180" />
        </summary>
        <div className="border-t border-white/15 px-4 pb-4 lg:px-6">
          <ul className="hairlines">
            {lines.map((l) => (
              <li key={l.label} className="flex justify-between gap-3 py-2.5 text-[0.9375rem]">
                <span>{l.label}</span>
                <span className="font-semibold tabular-nums">+{l.pts}</span>
              </li>
            ))}
          </ul>
          <p className="mt-2 text-[0.875rem] text-pretty text-chalk-dim">
            {t("stake.atStake", { mult: categoryOf(category).mult })}. {t("stake.explain")}
          </p>
          <Link to="/points" className="text-action">
            {t("stake.scaleLink")}
          </Link>
          {about && <p className="text-[0.875rem] text-chalk-dim">{about}</p>}
        </div>
      </details>
    </Box>
  )
}
