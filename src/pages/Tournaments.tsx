import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { ChevronDown, ChevronRight } from "lucide-react"

import { AppShell, Box, ChipButton, ErrorBox, Loading, Note, PageTitle, ResultTag, Tag } from "@/components/court/AppShell"
import { Flag } from "@/components/court/PlayerLabel"
import { CategoryBadge, StakeTag } from "@/components/court/PointsStake"
import { MiniCourt } from "@/components/court/SurfacePicker"
import { BallConfetti } from "@/components/pixel/Animations"
import { useAuth } from "@/lib/auth"
import { roundName, t, tr, type MsgKey } from "@/lib/i18n"
import { CATEGORIES, categoryOf, roundsOfDraw } from "@/lib/scoring"
import { Once } from "@/lib/seen"
import { isThemeId, themeLabel } from "@/lib/theme"
import {
  fetchLastPicks,
  fetchWinners,
  formatDate,
  groupByMonth,
  hasDraw,
  statusLabel,
  supabase,
  type EntryStatus,
  type LastPick,
  type Round,
  type Tournament,
  type WithDraw,
} from "@/lib/supabase"
import { formatLeft, useNow } from "@/lib/time"
import { cn } from "@/lib/utils"

type Row = WithDraw & { entries: { count: number }[] }

export default function Tournaments() {
  const { session } = useAuth()
  const [rows, setRows] = useState<Row[] | null>(null)
  const [mine, setMine] = useState<Record<string, EntryStatus>>({})
  const [winners, setWinners] = useState<Set<string>>(new Set())
  // Open round per tournament (first round not locked yet) and my latest pick per entry.
  const [openRound, setOpenRound] = useState<Record<string, Round>>({})
  const [lastPicks, setLastPicks] = useState<Record<string, LastPick>>({})
  const now = useNow(30_000)
  const [error, setError] = useState<string | null>(null)
  const [reload, setReload] = useState(0)
  const [chosenYear, setChosenYear] = useState<number | null>(null)

  useEffect(() => {
    let active = true
    setError(null)
    Promise.all([
      supabase.from("tournaments").select("*, entries(count), players(count)").order("starts_at", { ascending: false }),
      supabase.from("entry_status").select("*").eq("user_id", session!.user.id),
    ]).then(async ([t, e]) => {
      if (!active) return
      if (t.error || e.error) return setError((t.error ?? e.error)!.message)
      const rows = t.data as Row[]
      const mine = e.data as EntryStatus[]
      const finished = new Set(rows.filter((x) => x.status === "finished").map((x) => x.id))
      const playing = rows.filter((x) => x.status === "registration" || x.status === "live").map((x) => x.id)
      try {
        const [w, r, p] = await Promise.all([
          fetchWinners(mine.filter((s) => finished.has(s.tournament_id)).map((s) => s.tournament_id)),
          supabase.from("rounds").select("*").in("tournament_id", playing).gt("locks_at", new Date().toISOString()).order("idx"),
          fetchLastPicks(mine),
        ])
        if (r.error) throw new Error(r.error.message)
        if (!active) return
        setWinners(w)
        const open: Record<string, Round> = {}
        for (const round of r.data as Round[]) open[round.tournament_id] ??= round
        setOpenRound(open)
        setLastPicks(p)
      } catch (err) {
        if (active) setError((err as Error).message)
        return
      }
      setRows(rows)
      setMine(Object.fromEntries(mine.map((s) => [s.tournament_id, s])))
    })
    return () => {
      active = false
    }
  }, [session, reload])

  // The calendar holds several seasons: one at a time, by default the one still being played (its earliest
  // tournament not finished yet), so the new season shows up once the last one is over.
  const yearOf = (x: Tournament) => new Date(x.starts_at!).getFullYear()
  const dated = (rows ?? []).filter((x) => x.starts_at)
  const years = [...new Set(dated.map(yearOf))].sort((a, b) => a - b)
  const upcoming = dated.filter((x) => x.status !== "finished").map(yearOf)
  const defaultYear = upcoming.length ? Math.min(...upcoming) : new Date().getFullYear()
  const year = chosenYear ?? defaultYear
  // Undated tournaments stay with the default season.
  const shown = (rows ?? []).filter((x) => (x.starts_at ? yearOf(x) === year : year === defaultYear))

  return (
    <AppShell>
      <PageTitle>{t("tournaments.title")}</PageTitle>
      {error && <ErrorBox message={error} onRetry={() => setReload((n) => n + 1)} />}
      {!rows && !error && <Loading />}
      {years.length > 1 && (
        <div role="radiogroup" aria-label={t("tournaments.season")} className="mb-5 flex flex-wrap gap-2">
          {years.map((y) => (
            <ChipButton key={y} role="radio" aria-checked={y === year} onClick={() => setChosenYear(y)}>
              {y}
            </ChipButton>
          ))}
        </div>
      )}
      {rows && <SeasonLine year={year} rows={shown} />}
      {rows && <ThisWeek rows={rows} now={now} />}
      {rows && <ToDo rows={rows} mine={mine} openRound={openRound} lastPicks={lastPicks} now={now} />}
      {rows && rows.length === 0 && <p className="py-8 text-center text-chalk/85">{t("tournaments.empty")}</p>}
      {rows &&
        // One section per month, folded except the current one (another season: its first month), what's urgent is
        // in "This week" / "To do" above.
        groupByMonth(shown).map(({ key, title, current, list }, i, all) => (
          <details key={key} open={current || (i === 0 && !all.some((g) => g.current))} className="group mb-4">
            <summary className="mb-3 flex min-h-11 cursor-pointer list-none items-center gap-2 [&::-webkit-details-marker]:hidden">
              <h2 className="micro-label">
                {title} · {list.length}
              </h2>
              <ChevronDown className="size-4 transition-transform group-open:rotate-180" aria-hidden="true" />
            </summary>
            <div className="mb-4 space-y-3">
              {list.map((x) => (
                <TournamentCard
                  key={x.id}
                  tour={x}
                  me={mine[x.id]}
                  winners={winners}
                  round={openRound[x.id]}
                  last={mine[x.id] ? lastPicks[mine[x.id].entry_id] : undefined}
                  now={now}
                />
              ))}
            </div>
          </details>
        ))}
    </AppShell>
  )
}

/** Where each Grand Slam is played, by its style: a short name for the season line. */
const SLAM_CITY: Record<string, MsgKey> = {
  ao: "tournaments.slamAo",
  clay: "tournaments.slamRg",
  wimbledon: "tournaments.slamWimbledon",
  usopen: "tournaments.slamUsOpen",
}

/**
 * The season as a court line, one equal step per tournament in date order: played in cream, the ball where we are, a mark
 * in the middle of each Grand Slam's step, so the ball is past it once that Slam is over.
 */
function SeasonLine({ year, rows }: { year: number; rows: Row[] }) {
  const list = rows.filter((x) => !x.test && x.starts_at).sort((a, b) => a.starts_at!.localeCompare(b.starts_at!))
  const total = list.length
  // Too short a season for a line.
  if (total < 5) return null
  const played = list.filter((x) => x.status === "finished").length
  const label = t("tournaments.eyebrow", { year })
  const progress = t("tournaments.seasonPlayed", { count: played, total })
  const slams = list.flatMap((x, i) => (x.category === "grand_slam" ? [{ x, left: `${((i + 0.5) / total) * 100}%` }] : []))
  return (
    <section className="mb-8">
      <div className="mb-3 flex items-baseline justify-between gap-3">
        <h2 className="micro-label">{label}</h2>
        <span className="text-right text-xs font-bold">{progress}</span>
      </div>
      {/* The side margins are half a ball: at both ends of the season it sits on the tip of the line. */}
      <div className="relative mx-2.5">
        <div
          role="progressbar"
          aria-label={label}
          aria-valuemin={0}
          aria-valuemax={total}
          aria-valuenow={played}
          aria-valuetext={progress}
          className="relative h-5"
        >
          <span className="absolute -inset-x-2.5 top-2 h-1 bg-chalk/35" />
          {slams.map(({ x, left }) => (
            <span key={x.id} className="absolute inset-y-0.5 -ml-px w-0.5 bg-chalk" style={{ left }} />
          ))}
          <span className="season-played absolute inset-y-0 left-0" style={{ width: `${(played / total) * 100}%` }}>
            <span className="absolute top-2 right-0 -left-2.5 h-1 bg-chalk" />
            <span className="absolute top-0 -right-2.5 size-5 rounded-full border-2 border-ink bg-ball" />
          </span>
        </div>
        <ul className="relative mt-1 h-4 text-xs [font-stretch:85%]">
          {slams.map(({ x, left }) => (
            <li
              key={x.id}
              title={x.name}
              className="absolute -translate-x-1/2 whitespace-nowrap"
              style={{ left: `clamp(1.25rem, ${left}, calc(100% - 1.25rem))` }}
            >
              <span className="sr-only">{x.name}</span>
              <span aria-hidden="true">{SLAM_CITY[x.theme ?? ""] && t(SLAM_CITY[x.theme ?? ""])}</span>
            </li>
          ))}
        </ul>
      </div>
    </section>
  )
}

/**
 * The category ladder, lit up for what's played this week (live, or starting within 7 days): count and names per
 * category, the others stay in the background. Shows at a glance which categories are on and what each is worth.
 */
function ThisWeek({ rows, now }: { rows: Row[]; now: number }) {
  const week = rows.filter(
    (x) => !x.test && (x.status === "live" || (x.status === "registration" && !!x.starts_at && Date.parse(x.starts_at) - now < 7 * 24 * 3600 * 1000)),
  )
  if (!week.length) return null
  return (
    <section className="mb-8">
      <h2 className="micro-label mb-3">{t("tournaments.thisWeek")}</h2>
      <ul className="grid grid-cols-2 gap-1.5 min-[520px]:grid-cols-4">
        {CATEGORIES.map((c) => {
          const list = week.filter((x) => categoryOf(x.category).id === c.id)
          return (
            <li
              key={c.id}
              title={list.map((x) => x.name).join(", ") || undefined}
              className={cn("rounded-lg border-2 px-2.5 py-2 text-xs", list.length ? "border-chalk bg-ink/25 font-bold" : "border-transparent")}
            >
              {/* Badge alone on its line: "Masters 1000" / "Grand Slam" fill a quarter of the row. */}
              <span className="flex h-5 items-center">{list.length ? <CategoryBadge category={c.id} /> : c.label}</span>
              <span className="mt-1 flex items-baseline justify-between gap-2">
                <span className="min-w-0 truncate">
                  {list.length ? t("tournaments.weekCount", { count: list.length }) : t("tournaments.weekNone")}
                </span>
                <span className="shrink-0">×{c.mult}</span>
              </span>
            </li>
          )
        })}
      </ul>
    </section>
  )
}

/** Picks are open during registration (round 1 only) and live. */
const pickable = (t: Tournament, round?: Round) => (round && (t.status === "live" || round.idx === 1) ? round : undefined)

/**
 * What needs doing now, soonest lock first: rounds I still have to pick for.
 * With nothing to pick, the open tournaments I haven't joined.
 */
function ToDo({
  rows,
  mine,
  openRound,
  lastPicks,
  now,
}: {
  rows: Row[]
  mine: Record<string, EntryStatus>
  openRound: Record<string, Round>
  lastPicks: Record<string, LastPick>
  now: number
}) {
  const picks = rows
    .flatMap((tour) => {
      const me = mine[tour.id]
      const round = pickable(tour, openRound[tour.id])
      if (!me?.alive || !round || lastPicks[me.entry_id]?.picked.includes(round.id)) return []
      const ms = new Date(round.locks_at).getTime() - now
      return ms > 0 ? [{ tour, round, ms }] : []
    })
    .sort((a, b) => a.ms - b.ms)
  const joinable = picks.length ? [] : rows.filter((x) => x.status === "registration" && hasDraw(x) && !mine[x.id])
  if (!picks.length && !joinable.length) return null

  return (
    <section className="mb-8 overflow-clip rounded-lg bg-ink/85">
      <h2 className="micro-label px-4 pt-3">{picks.length ? t("tournaments.toDo") : t("tournaments.joinOpen")}</h2>
      <ul>
        {picks.map(({ tour, round, ms }) => (
          <li key={tour.id}>
            <Link to={`/tournois/${tour.id}`} className="flex min-h-11 items-center gap-3 px-4 py-2.5 hover:bg-chalk/10">
              <span className="min-w-0 flex-1">
                <span className="block font-bold">{t("tournaments.pickPlayer", { round: roundName(round.name) })}</span>
                <span className="block text-sm">
                  <Flag code={tour.country} className="mr-1" />
                  {tr("tournaments.locksIn", { name: tour.name, left: <span className="tabular-nums">{formatLeft(ms, false)}</span> })}
                </span>
              </span>
              <ChevronRight className="size-5 shrink-0" />
            </Link>
          </li>
        ))}
        {joinable.map((tour) => (
          <li key={tour.id}>
            <Link to={`/tournois/${tour.id}`} className="flex min-h-11 items-center gap-3 px-4 py-2.5 hover:bg-chalk/10">
              <span className="min-w-0 flex-1 font-bold">
                {tr("tournaments.join", {
                  name: (
                    <>
                      <Flag code={tour.country} className="mx-0.5" /> {tour.name}
                    </>
                  ),
                })}
              </span>
              <ChevronRight className="size-5 shrink-0" />
            </Link>
          </li>
        ))}
      </ul>
    </section>
  )
}

function TournamentCard({
  tour,
  me,
  winners,
  round,
  last,
  now,
}: {
  tour: Row
  me?: EntryStatus
  winners: Set<string>
  round?: Round
  last?: LastPick
  now: number
}) {
  const count = tour.entries[0]?.count ?? 0
  const open = pickable(tour, round)
  const ms = open ? new Date(open.locks_at).getTime() - now : 0
  return (
    <Link to={`/tournois/${tour.id}`} className="block">
      <Box className="relative flex items-center gap-3 px-4 py-4 transition-colors hover:bg-chalk/10">
        <div className="min-w-0 flex-1">
          {/* The tournament's own style, in the top corner. */}
          {isThemeId(tour.theme) && (
            <span title={t("tournaments.style", { name: themeLabel(tour.theme) })} className="absolute top-3 right-3">
              <MiniCourt id={tour.theme} small className="outline outline-1 outline-chalk/50" />
            </span>
          )}
          <div className={cn("flex flex-wrap items-center gap-2", isThemeId(tour.theme) && "pr-10")}>
            <Tag tone="neutral">{statusLabel(tour.status, hasDraw(tour))}</Tag>
            {tour.test && <Tag tone="alert">{t("tournaments.test")}</Tag>}
            {!tour.test && <StakeTag category={tour.category} rounds={roundsOfDraw(tour.draw_size)} />}
            {me && <MyState status={tour.status} me={me} winner={winners.has(me.entry_id)} />}
          </div>
          <h3 className="mt-2 font-display text-2xl leading-tight [overflow-wrap:anywhere]">
            <Flag code={tour.country} className="mr-2" />
            {tour.name}
          </h3>
          <p className="mt-1 text-sm text-chalk/85">
            {tour.tour} · {formatDate(tour.starts_at)} · {t("tournaments.joinedCount", { count })}
          </p>
          {open && ms > 0 && (
            <p className="mt-1 text-sm font-bold">
              {tr("tournaments.locksIn", { name: roundName(open.name), left: <span className="tabular-nums">{formatLeft(ms, false)}</span> })}
            </p>
          )}
          {!me && tour.status === "live" && tour.late_join && open && ms > 0 && (
            <p className="mt-1 text-sm">{t("tournaments.lateJoinOpen")}</p>
          )}
          {me && <MyPickLine me={me} last={last} open={open && ms > 0 ? open : undefined} live={tour.status === "live"} />}
        </div>
        <ChevronRight className="size-5 shrink-0 text-chalk/80" />
      </Box>
    </Link>
  )
}

/**
 * My pick on a card: the open round's pick (or a "no pick yet" alert), else my latest pick.
 * When I'm out without a pick in the fatal round, say so.
 */
export function MyPickLine({ me, last, open, live = false }: { me: EntryStatus; last?: LastPick; open?: Round; live?: boolean }) {
  if (me.alive && open && !last?.picked.includes(open.id)) {
    return (
      <Note todo role="status" className="mt-3 px-3 py-2">
        {t("tournaments.noPickYet", { round: roundName(open.name) })}
      </Note>
    )
  }
  if (!me.alive && last?.roundIdx !== me.eliminated_round) {
    return (
      <Note className="mt-3 flex flex-wrap items-center gap-x-2 gap-y-1 px-3 py-2">
        <span>{t("tournaments.noPickAtLock")}</span>
        <ResultTag result="lost" />
      </Note>
    )
  }
  if (!last) return null
  return (
    <Note className="mt-3 flex flex-wrap items-center gap-x-2 gap-y-1 px-3 py-2">
      <span className="text-chalk/90">{t("tournaments.yourPick", { round: roundName(last.roundName) })}</span>
      <strong className="inline-flex items-center gap-1.5 font-bold">
        <Flag code={last.country} />
        {last.player}
      </strong>
      <span className="relative inline-flex">
        <ResultTag result={last.result} />
        {/* A live win, first time it shows on this device. */}
        {live && last.result === "won" && (
          <Once id={`won:card:${me.entry_id}:${last.roundId}`}>
            <BallConfetti className="absolute -top-8 left-1/2 w-24 -translate-x-1/2" />
          </Once>
        )}
      </span>
    </Note>
  )
}

/** `winner`: see fetchWinners (alive after the final). */
export function MyState({ status, me, winner }: { status: Tournament["status"]; me: EntryStatus; winner: boolean }) {
  if (status === "registration") return <Tag tone="alive">{t("tournaments.stateJoined")}</Tag>
  if (status === "finished" && winner) return <Tag tone="win">{t("tournaments.stateWinner")}</Tag>
  if (!me.alive) return <Tag tone="out">{t("tournaments.stateOut")}</Tag>
  return <Tag tone="alive">{t("tournaments.stateAlive")}</Tag>
}
