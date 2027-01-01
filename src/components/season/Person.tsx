import { useState, type ReactNode } from "react"
import { Link } from "react-router-dom"

import { Box, Empty, TextTabs } from "@/components/court/AppShell"
import { Flag } from "@/components/court/PlayerLabel"
import { Figure, MyFigures } from "@/components/court/Ranking"
import { Arena, Block } from "@/components/season/Parts"
import { cardOf, crowdOf, isOn, pathOf, shortDate } from "@/components/season/season"
import type { Stop } from "@/components/season/tour"
import { locale, roundName, roundShort, t } from "@/lib/i18n"
import type { Ranked } from "@/lib/season"
import { cn } from "@/lib/utils"

/** What my profile and the page of another player share. */

/** How many stadiums show before "Show all". */
const MANY = 12

/** "Halle, Queen's and Mallorca": where someone is still in. */
export const placesOf = (stops: Stop[]) => new Intl.ListFormat(locale()).format(stops.map((s) => s.t.place))
/** Started, and not out. */
export const stillIn = (stops: Stop[]) => stops.filter((s) => s.run && s.me!.alive && isOn(s.t))

/** How far someone went: "QF", or "Winner". */
function reached({ run, t: tour }: Stop, long: boolean) {
  const last = run?.steps.at(-1)
  return tour.won ? t("tournaments.stateWinner") : last ? (long ? roundName(last.round) : roundShort(last.round)) : ""
}

/** Every stadium someone played in, as small cards in the colour of their court. Many fit on a screen, and the rest is one tap away. */
export function Stadiums({ stops, mine, wide = false }: { stops: Stop[]; mine: boolean; wide?: boolean }) {
  const played = stops.filter((s) => s.run).reverse()
  const ahead = stops.filter((s) => s.me && !s.run)
  const [view, setView] = useState<"played" | "ahead">(played.length || !mine ? "played" : "ahead")
  const [all, setAll] = useState(false)
  const list = view === "played" ? played : ahead
  const tabs: ["played" | "ahead", string][] = [
    ["played", t("player.played", { count: played.length })],
    ["ahead", t("player.coming", { count: ahead.length })],
  ]
  return (
    <Block
      title={t(mine ? "player.myStadiums" : "player.stadiums")}
      aside={
        mine ? (
          <TextTabs label={t("player.myStadiums")} value={view} onChange={(v) => (setView(v), setAll(false))} options={tabs} className="-my-2.5" />
        ) : (
          <p className="type-text text-chalk/85">{t("player.playedOf", { count: played.length, total: stops.length })}</p>
        )
      }
    >
      {!list.length && <Empty>{t(view === "played" ? "player.noStadium" : "player.noneAhead")}</Empty>}
      <ul className={cn("grid grid-cols-3 gap-2 sm:grid-cols-4 lg:gap-2.5", wide && "lg:grid-cols-6")}>
        {list.slice(0, all ? undefined : MANY).map((stop) => {
          const { t: tour, run, me } = stop
          const points = run && `${run.points} ${t("season.pts")}`
          return (
            <li key={tour.id} className="grid min-w-0">
              <Link
                to={pathOf(tour)}
                aria-label={[tour.name, tour.start && shortDate(tour.start), run && reached(stop, true), points].filter(Boolean).join(", ")}
                className={cn("tile press flex min-w-0 flex-col items-center px-2 pt-2 pb-2.5 text-center", isOn(tour) && me?.alive && "rim-ball")}
                style={cardOf(tour)}
              >
                <Arena t={tour} crowd={crowdOf(tour)} px={[100, 120]} leans className="w-full max-w-[120px]" />
                <span className="type-label mt-1.5 w-full truncate max-sm:text-[0.875rem]">{tour.place}</span>
                <span className="type-text mt-0.5 max-w-full truncate">
                  {!run ? (
                    tour.start ? shortDate(tour.start) : t("common.dateTbd")
                  ) : tour.won ? (
                    <span className="rounded-[7px] bg-white px-1.5 font-semibold text-ink">
                      {reached(stop, false)} · {run.points}
                    </span>
                  ) : (
                    [reached(stop, false), run.points].filter((x) => x !== "").join(" · ")
                  )}
                </span>
              </Link>
            </li>
          )
        })}
      </ul>
      {list.length > MANY && (
        <button className="text-action mt-2" onClick={() => setAll(!all)}>
          {all ? t("tour.showLess") : t("tour.showAll", { count: list.length })}
        </button>
      )}
    </Block>
  )
}

/** The players someone picks the most, and how often they won for them. */
export function MostPicked({ stops }: { stops: Stop[] }) {
  const count = new Map<string, { n: number; won: number; country?: string | null }>()
  for (const { player, country, result } of stops.flatMap((s) => s.run?.steps ?? [])) {
    if (!player || !result) continue
    const { n, won } = count.get(player) ?? { n: 0, won: 0 }
    count.set(player, { n: n + 1, won: won + Number(result === "won"), country })
  }
  const top = [...count].sort(([, a], [, b]) => b.n - a.n || b.won - a.won).slice(0, 4)
  // Everyone picked once says nothing.
  if (!top.length || top[0][1].n < 2) return null
  return (
    <Block title={t("player.mostPicked")}>
      <ul className="card hairlines">
        {top.map(([name, { n, won, country }]) => (
          <li key={name} className="flex min-h-13 items-center gap-3 px-4 py-2">
            <Flag code={country} className="text-xl" />
            <span className="min-w-0 flex-1 truncate text-[1.0625rem] font-semibold">{name}</span>
            <span className="flex gap-1 max-[430px]:hidden" aria-hidden="true">
              {Array.from({ length: Math.min(n, 12) }, (_, i) => <span key={i} className={cn("h-4 w-1.5 rounded-full", i < won ? "bg-white" : "bg-white/25")} />)}
            </span>
            <span className="type-text text-right whitespace-nowrap text-chalk/85 tabular-nums">{t("player.wonOf", { won, count: n })}</span>
          </li>
        ))}
      </ul>
    </Block>
  )
}

/** A season in numbers: the place and the points, then what they are made of. All at 0, and no place, before the season. `children`: more lines. */
export function Numbers({ rank: r, players, preSeason, children }: { rank: Ranked; players: number; preSeason: boolean; children?: ReactNode }) {
  const bonus = r.winner_bonus + r.champion_bonus
  const cells = [
    [t("profile.played"), r.tournaments_played, 0],
    [t("profile.roundsWon"), r.rounds_won, r.round_points],
    [t("profile.won"), r.tournaments_won, r.winner_bonus],
    [t("profile.champions"), r.champions_predicted, r.champion_bonus],
  ] as const
  return (
    <Box className="hairlines">
      <div className="px-4 pt-6 pb-5">
        <MyFigures me={r} players={players} preSeason={preSeason} pointsNote={bonus > 0 ? t("profile.bonus", { n: bonus }) : undefined} />
      </div>
      <div className="grid grid-cols-2 gap-x-1 gap-y-4 px-2 py-5 text-[0.875rem] leading-[1.125rem] font-medium min-[375px]:grid-cols-4 lg:px-3">
        {cells.map(([label, value, points]) => (
          <Figure
            key={label}
            size="2.875rem"
            chars={2}
            value={value}
            label={
              <>
                {label}
                {points > 0 && <span className="block font-semibold text-white">{t("profile.plusPts", { n: points })}</span>}
              </>
            }
          />
        ))}
      </div>
      {children}
    </Box>
  )
}
