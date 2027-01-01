import { useEffect, useState } from "react"
import { Link } from "react-router-dom"

import { AppShell, Empty, ErrorBox, Loading, SearchInput, TextTabs } from "@/components/court/AppShell"
import { LeagueScope, useLeagueScope } from "@/components/court/LeagueScope"
import { Figure, MyFigures, playerPath, RankRow } from "@/components/court/Ranking"
import { ClimbArrow, Podium } from "@/components/motion/Animations"
import { widthOf } from "@/components/season/season"
import { SeasonTitle } from "@/components/season/SeasonTitle"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { fetchLastReset, fetchSeasons, isPreSeason, rankSeason, seasonsOf, type Seasons, type SeasonRow } from "@/lib/season"
import { readSeen, writeSeen } from "@/lib/seen"
import { displayName, formatDate } from "@/lib/supabase"
import { formatLeft, useNow } from "@/lib/time"

/** How many rows the list shows at most: all of them only in a search. */
const MANY = 100

/** Every player's points of the year: the best ones, then me and those around me. Each leads to the season of that player. */
export default function Ranking() {
  const { session } = useAuth()
  const uid = session?.user.id
  const [rows, setRows] = useState<SeasonRow[] | null>(null)
  const [latest, setLatest] = useState<Seasons["latest"]>(null)
  const [resetAt, setResetAt] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [reload, setReload] = useState(0)
  const [chosen, setChosen] = useState<number | null>(null)
  const [q, setQ] = useState("")
  const [more, setMore] = useState(false)
  const scope = useLeagueScope()
  // My rank per season at my previous visit, read once: a climb since then gets the arrow.
  const [prevRanks] = useState<Record<string, number>>(() => {
    try {
      return JSON.parse(readSeen("season-ranks") ?? "{}")
    } catch {
      return {}
    }
  })

  useEffect(() => {
    let active = true
    Promise.all([fetchSeasons(), fetchLastReset()])
      .then(([{ rows: r, latest: l }, at]) => {
        if (!active) return
        setRows(r)
        setLatest(l)
        setResetAt(at)
      })
      .catch((e: Error) => active && setError(e.message))
    return () => {
      active = false
    }
  }, [reload])

  const seasons = rows ? seasonsOf(rows) : []
  const season = chosen ?? seasons[0] ?? new Date().getFullYear()
  const members = scope.members
  const ranked = rankSeason((rows ?? []).filter((r) => r.season === season && (!members || members.has(r.user_id))))
  const me = ranked.find((r) => r.user_id === uid)
  // Before the first tournament everyone signed up is listed at 0: no ranks or climb yet, but the time left.
  const preSeason = isPreSeason(rows ?? [], season)
  // The climb arrow compares overall ranks only: a league rank is another ladder.
  const climb = me && !members && !preSeason && prevRanks[season] > me.rank ? prevRanks[season] - me.rank : 0
  const myRank = members || preSeason ? undefined : me?.rank
  useEffect(() => {
    if (myRank == null) return
    let saved: Record<string, number> = {}
    try {
      saved = JSON.parse(readSeen("season-ranks") ?? "{}")
    } catch {
      // start over
    }
    writeSeen("season-ranks", JSON.stringify({ ...saved, [season]: myRank }))
  }, [season, myRank])
  const needle = q.trim().toLowerCase()
  const found = needle ? ranked.filter((r) => displayName(r).toLowerCase().includes(needle)) : ranked
  const at = me ? ranked.indexOf(me) : -1
  // Before the season there is no place: nothing to show around me.
  const short = !needle && !more && !preSeason && ranked.length > 20
  const groups = !short ? [found.slice(0, MANY)] : at < 13 ? [ranked.slice(0, 15)] : [ranked.slice(0, 10), ranked.slice(at - 2, at + 3)]
  const now = useNow(30_000)
  const opensAt = rows && preSeason && latest?.season === season && ranked.length > 0 ? latest.opensAt : null
  const left = opensAt && Date.parse(opensAt) > now ? formatLeft(Date.parse(opensAt) - now, false) : null
  const figures = !!me && !preSeason
  const detailOf = (r: SeasonRow) =>
    preSeason
      ? undefined
      : [
          t("season.roundsWon", { count: r.rounds_won }),
          t("season.tournaments", { count: r.tournaments_played }),
          r.tournaments_won > 0 && t("season.titles", { count: r.tournaments_won }),
        ]
          .filter((part) => part !== false)
          // On a narrow screen the line breaks after a dot, never inside "7 tournaments".
          .map((part) => part.replace(/ /g, "\u00a0"))
          .join("\u00a0· ")

  return (
    <AppShell wide="page">
      <div className="lg:grid lg:grid-cols-[23.5rem_minmax(0,1fr)] lg:items-start lg:gap-12">
        <div className="mb-6 lg:sticky lg:top-8">
          <SeasonTitle year={season} eyebrow={scope.league?.name} />
          {error && <ErrorBox message={error} onRetry={() => setReload((n) => n + 1)} />}
          {!rows && !error && <Loading />}

          {figures && (
            <div className="py-4 lg:pt-6">
              <MyFigures me={me} players={ranked.length} />
              {climb > 0 && (
                <p className="capsule mx-auto mt-3 flex">
                  <ClimbArrow />+{climb}
                </p>
              )}
            </div>
          )}
          {left && (
            <div className="type-text flex py-4 lg:pt-2">
              <Figure size="5rem" chars={widthOf(left) / widthOf("0")} value={left} label={t("season.startsOn", { year: season, date: formatDate(opensAt) })} />
            </div>
          )}

          {rows && (
            <>
              <div className="flex flex-wrap items-center justify-between gap-x-5">
                {seasons.length > 1 && (
                  <TextTabs label={t("tournaments.season")} value={String(season)} onChange={(s) => setChosen(Number(s))} options={seasons.map((s) => [String(s), String(s)])} />
                )}
                {/* Small beside the years. */}
                <LeagueScope scope={scope} className="min-h-11 max-w-[62%] text-[15px]" />
              </div>
              <div className="type-text mt-3 space-y-2 text-chalk/85">
                {preSeason && ranked.length > 0 && <p className="text-white">{t("tournament.entries", { count: ranked.length })}</p>}
                {opensAt && !left && <p>{t("season.startsOn", { year: season, date: formatDate(opensAt) })}</p>}
                {resetAt && new Date(resetAt).getFullYear() === season && <p>{t("season.resetNote", { date: formatDate(resetAt) })}</p>}
                <p className="max-lg:hidden">{t("season.intro")}</p>
              </div>
              <div className="mt-5 grid grid-cols-2 gap-3">
                <Link to="/regles" className="btn px-3">
                  {t("game.title")}
                </Link>
                <Link to="/points" className="btn px-3">
                  {t("game.tabPoints")}
                </Link>
              </div>
            </>
          )}
        </div>

        {rows && (
          <div className="min-w-0">
            {ranked.length >= 3 && !preSeason && (
              <Podium
                className="mx-auto mb-6 max-w-[30rem]"
                names={ranked.slice(0, 3).map(displayName)}
                ranks={ranked.slice(0, 3).map((r) => r.rank)}
              />
            )}
            {ranked.length === 0 ? (
              <Empty>
                {t("season.noPoints")}{" "}
                <Link to="/tournois" className="text-action">
                  {t("season.seeTournaments")}
                </Link>
              </Empty>
            ) : (
              <div className="mb-6">
                <SearchInput value={q} onChange={setQ} placeholder={t("tour.findPlayer")} />
              </div>
            )}
            {ranked.length > 0 && !found.length && <Empty>{t("season.noneFound")}</Empty>}
            {groups.map(
              (rows, i) =>
                rows.length > 0 && (
                  <ol key={i} className="card hairlines mt-4 overflow-clip first-of-type:mt-0">
                    {rows.map((r) => (
                      <RankRow
                        key={r.user_id}
                        rank={preSeason ? undefined : r.rank}
                        digits={String(groups.at(-1)!.at(-1)!.rank).length}
                        name={displayName(r)}
                        detail={detailOf(r)}
                        points={preSeason ? undefined : r.points}
                        mine={r.user_id === uid}
                        to={playerPath(r.user_id, uid, r.deleted_at)}
                        climb={r.user_id === uid && !needle ? climb : 0}
                      />
                    ))}
                  </ol>
                ),
            )}
            {(short || more) && !needle && (
              <button className="text-action mt-2" onClick={() => setMore(!more)}>
                {more ? t("tour.topAndMe") : t("tour.morePlayers")}
              </button>
            )}
          </div>
        )}
      </div>
    </AppShell>
  )
}
