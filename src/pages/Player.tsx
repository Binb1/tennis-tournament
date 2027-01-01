import { ArrowLeft } from "lucide-react"
import { useEffect, useState } from "react"
import { Link, Navigate, useParams } from "react-router-dom"

import { AppShell, Box, CenteredTitle, Empty, ErrorBox, Loading, TextTabs } from "@/components/court/AppShell"
import { Figure } from "@/components/court/Ranking"
import { SocialLinks } from "@/components/court/Socials"
import { Block } from "@/components/season/Parts"
import { MostPicked, Numbers, placesOf, Stadiums, stillIn } from "@/components/season/Person"
import { bright, isOver, currentSeason } from "@/components/season/season"
import { fetchPerson, stopsOf, useTour, type Person, type Stop } from "@/components/season/tour"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { isPreSeason, rankOrdinal, rankSeason } from "@/lib/season"
import { displayName, supabase, type Profile } from "@/lib/supabase"
import { useNow } from "@/lib/time"
import { cn } from "@/lib/utils"

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i

/** Someone else's season, and how it compares with mine. */
export default function PlayerPage() {
  const { id = "" } = useParams()
  const uid = useAuth().session!.user.id
  return id === uid ? <Navigate to="/profil" replace /> : <Player key={id} id={id} uid={uid} />
}

/** `null`: there is no such player, or the account is deleted. */
type Them = { profile: Profile; person: Person } | null

async function fetchThem(id: string): Promise<Them> {
  if (!UUID.test(id)) return null
  const [{ data, error }, person] = await Promise.all([supabase.from("profiles").select("*").eq("id", id).maybeSingle(), fetchPerson(id, false)])
  if (error) throw new Error(error.message)
  const profile = data as Profile | null
  return profile && !profile.deleted_at ? { profile, person } : null
}

function Player({ id, uid }: { id: string; uid: string }) {
  const now = useNow(30_000)
  const { data, error, retry } = useTour(uid, now)
  const [them, setThem] = useState<Them | undefined>()
  const [failed, setFailed] = useState<string | null>(null)
  const [tries, setTries] = useState(0)
  const [chosen, setChosen] = useState<number | null>(null)
  useEffect(() => {
    let active = true
    fetchThem(id).then((x) => active && setThem(x), (err: Error) => active && setFailed(err.message))
    return () => void (active = false)
  }, [id, tries])

  const problem = error ?? failed
  const back = (
    <Link to="/saison/classement" className="text-action -mt-2">
      <ArrowLeft className="size-4" aria-hidden="true" />
      {t("profile.ranking")}
    </Link>
  )
  if (!data || !them)
    return (
      <AppShell wide="page">
        {back}
        {problem ? (
          <ErrorBox
            message={problem}
            onRetry={() => {
              setFailed(null)
              setTries((n) => n + 1)
              retry()
            }}
          />
        ) : them === null ? (
          <Empty>{t("player.notFound")}</Empty>
        ) : (
          <Loading />
        )}
      </AppShell>
    )

  const name = displayName(them.profile)
  const seasonOf = (person: Person) => stopsOf(data.calendar, person, now).filter((s) => !s.t.mark && s.t.start)
  const all = seasonOf(them.person)
  const current = currentSeason(all.map((s) => s.t), now)
  const yearOf = (s: Stop) => s.t.start!.getFullYear()
  const years = [...new Set([current, ...all.filter((s) => s.run).map(yearOf)])].sort((a, b) => b - a)
  const year = chosen ?? current
  const stops = all.filter((s) => yearOf(s) === year)
  const mine = seasonOf(data.me).filter((s) => yearOf(s) === year)
  const ranked = rankSeason((data.calendar.ranking ?? []).filter((r) => r.season === year))
  const rank = ranked.find((r) => r.user_id === id)
  const preSeason = isPreSeason(ranked, year)
  const live = stillIn(stops)
  return (
    <AppShell wide="page">
      {back}
      <CenteredTitle title={name}>
        <p>{rank && !preSeason ? t("player.rankOf", { rank: rankOrdinal(rank.rank) }) : t("player.ready")}</p>
        {live.length > 0 && <p>{t("player.stillIn", { places: placesOf(live) })}</p>}
        <div className="flex justify-center">
          <SocialLinks p={them.profile} />
        </div>
      </CenteredTitle>
      {years.length > 1 && <TextTabs label={t("tournaments.season")} value={String(year)} onChange={(y) => setChosen(Number(y))} options={years.map((y) => [String(y), String(y)])} className="-mt-4 mb-4" />}
      <div className="grid gap-x-8 lg:grid-cols-2">
        <div className="min-w-0">
          {rank && (
            <Block title={t("season.title", { year })}>
              <Numbers rank={rank} players={ranked.length} preSeason={preSeason} />
            </Block>
          )}
          <Versus key={year} mine={mine} theirs={stops} name={name} />
        </div>
        <div className="min-w-0">
          <Stadiums key={year} stops={stops} mine={false} />
          <MostPicked stops={stops} />
        </div>
      </div>
      <p className="type-text text-center text-chalk/85">{t("player.secret")}</p>
    </AppShell>
  )
}

/** How many tournaments the comparison shows before "Show all". */
const SHORT = 7

/** Me against them, where we both finished: a bar for each, from the middle. */
function Versus({ mine, theirs, name }: { mine: Stop[]; theirs: Stop[]; name: string }) {
  const [all, setAll] = useState(false)
  const both = mine.flatMap(({ t: tour, run }, i) => (run && theirs[i].run && isOver(tour) ? [{ tour, me: run.points, them: theirs[i].run!.points }] : [])).reverse()
  if (!both.length)
    return (
      <Block title={t("player.youTwo")}>
        <Empty>{t("player.neverBoth")}</Empty>
      </Block>
    )
  const ahead = both.filter((x) => x.me > x.them).length
  const behind = both.filter((x) => x.me < x.them).length
  const level = both.length - ahead - behind
  const top = Math.max(1, ...both.flatMap((x) => [x.me, x.them]))
  const bar = (points: number, color: string, left: boolean, better: boolean) => (
    <span className={cn("flex min-w-0 items-center gap-2", left && "flex-row-reverse")}>
      <span className={cn("h-3.5 shrink-0", left ? "rounded-l-[4px]" : "rounded-r-[4px]")} style={{ width: `max(3px, ${(points / top) * 72}%)`, background: color, opacity: better ? 1 : 0.5 }} />
      <span className={cn("type-text tabular-nums", better ? "font-bold" : "text-chalk/85")}>{points}</span>
    </span>
  )
  return (
    <Block title={t("player.youTwo")}>
      <Box className="p-4 lg:p-5">
        <div className="type-text flex items-start gap-3">
          <Figure size="4rem" chars={3} value={ahead} label={t("player.youBetter")} />
          <Figure size="4rem" chars={3} value={behind} label={<span className="[overflow-wrap:anywhere]">{t("player.theyBetter", { name })}</span>} />
        </div>
        <p className="type-text mt-3 text-center text-balance text-chalk/85">
          {t("player.pointsBoth", { count: both.length })}
          {level > 0 && ` · ${t("player.level", { count: level })}`}
        </p>
        <ul className="mt-3 space-y-0.5">
          {both.slice(0, all ? undefined : SHORT).map(({ tour, me, them }) => (
            <li key={tour.id} className="grid min-h-8 grid-cols-[1fr_7rem_1fr] items-center gap-2">
              {bar(me, bright(tour.ground), true, me >= them)}
              <span className="type-text truncate text-center font-semibold">{tour.place}</span>
              {bar(them, bright(tour.ground), false, them >= me)}
            </li>
          ))}
        </ul>
        {both.length > SHORT && (
          <p className="text-center">
            <button className="text-action" onClick={() => setAll(!all)}>
              {all ? t("tour.showLess") : t("tour.showAll", { count: both.length })}
            </button>
          </p>
        )}
      </Box>
    </Block>
  )
}
