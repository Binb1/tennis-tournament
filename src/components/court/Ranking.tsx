import type { CSSProperties, ReactNode } from "react"

import { ME_ROW } from "@/components/court/AppShell"
import { t } from "@/lib/i18n"
import { rankOrdinal, type Ranked } from "@/lib/season"
import { cn } from "@/lib/utils"

/** A big number over what it counts. `chars`: the longest number beside it, so that they all have the same size. */
export function Figure({ value, label, chars, size }: { value: ReactNode; label: ReactNode; chars: number; size: string }) {
  return (
    <div className="@container min-w-0 flex-1 text-center">
      <span
        className="type-title block leading-[0.9]! whitespace-nowrap tabular-nums"
        style={{ "--size": size, "--fit": `${(100 / chars / 0.54).toFixed(1)}cqi` } as CSSProperties}
      >
        {value}
      </span>
      <span className="mt-1 block text-chalk/85">{label}</span>
    </div>
  )
}

/** My place in a ranking and my points, side by side: the top of the season, of a league and of the profile. */
export function MyFigures({ me, players, pointsNote }: { me: Ranked; players: number; pointsNote?: string }) {
  const rank = rankOrdinal(me.rank)
  const chars = Math.max(3, rank.length, String(me.points).length)
  return (
    <div className="type-text flex gap-4">
      <Figure size="5.75rem" chars={chars} value={rank} label={[t("season.outOf", { count: players }), me.tied && t("season.tied")].filter(Boolean).join(" · ")} />
      <Figure size="5.75rem" chars={chars} value={me.points} label={[t("season.points"), pointsNote].filter(Boolean).join(" · ")} />
    </div>
  )
}

/**
 * A row of a ranking: the place, the name with a quiet line under it, the points; `children` at its end. Before the season
 * there is no place and no points yet. `climb`: the row slides up from that many places below.
 */
export function RankRow({
  rank,
  digits = 2,
  name,
  detail,
  points,
  mine,
  climb = 0,
  children,
}: {
  rank?: number | string
  digits?: number
  name: string
  detail?: string
  points?: number
  mine: boolean
  climb?: number
  children?: ReactNode
}) {
  return (
    <li
      id={mine ? ME_ROW : undefined}
      className={cn("flex min-h-[4.25rem] scroll-mt-24 items-center gap-4 px-4 py-3 lg:px-6", mine && "row-mine", climb > 0 && "px-climb relative z-10")}
      style={climb > 0 ? ({ "--from": `${Math.min(climb, 6) * 68}px` } as CSSProperties) : undefined}
    >
      {rank !== undefined && (
        <span className="type-name shrink-0 tabular-nums" style={{ minWidth: `${digits * 0.52}em` }}>
          {rank}
        </span>
      )}
      <div className="min-w-0 flex-1">
        <p className="text-[1.0625rem] leading-snug font-semibold [overflow-wrap:anywhere]">
          {name}
          {mine && ` ${t("season.me")}`}
        </p>
        {detail && <p className="type-text text-chalk/85">{detail}</p>}
      </div>
      {points !== undefined && (
        <span className="type-text shrink-0 tabular-nums text-chalk/85">
          <span className="text-[1.0625rem] font-semibold text-white">{points}</span> {t("season.pts")}
        </span>
      )}
      {children}
    </li>
  )
}
