import { useCallback, useEffect, useMemo, useRef, useState } from "react"
import { Link, useLocation, useNavigate, useParams, useSearchParams } from "react-router-dom"
import { ChevronLeft } from "lucide-react"

import { AppShell, ChalkButton, ErrorBox, Loading, Note } from "@/components/court/AppShell"
import { cardOf, lookOf, surfaceKind } from "@/components/season/arenas"
import { Arena, Name } from "@/components/season/Parts"
import { crowdOf, seasonTournament, whenWords, type SeasonTournament } from "@/components/season/season"
import { Board } from "@/components/tournament/Board"
import { derive, load, type Data } from "@/components/tournament/data"
import { Draw } from "@/components/tournament/Draw"
import { MyPick } from "@/components/tournament/MyPick"
import { LiveDot } from "@/components/tournament/Parts"
import { Planner } from "@/components/tournament/Planner"
import { useAuth } from "@/lib/auth"
import { roundName, t } from "@/lib/i18n"
import { joinTournament } from "@/lib/join"
import { canJoin, formatDate, statusLabel } from "@/lib/supabase"
import { useThemeOverride } from "@/lib/theme"
import { cn } from "@/lib/utils"

const BIG_COURT = { hard: "ao", clay: "clay", grass: "wimbledon" } as const

/** Keyed by id: going from one tournament to another (back/forward) starts from a clean state. */
export default function TournamentPage() {
  const { id = "" } = useParams()
  return <TournamentView key={id} id={id} />
}

function TournamentView({ id }: { id: string }) {
  const { session } = useAuth()
  const uid = session?.user.id
  const [data, setData] = useState<Data | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [now, setNow] = useState(() => Date.now())
  const [joinError, setJoinError] = useState<string | null>(null)
  const [joining, setJoining] = useState(false)
  // "Remplir tous les tours" lives in the URL, so the phone's back button closes it.
  const [params, setParams] = useSearchParams()
  const planning = params.get("remplir") === "1"
  // The tab is in the URL too, so a link (or a refresh) lands on it.
  const tab = TAB_OF[params.get("onglet") ?? ""] ?? "pick"
  const setTab = (v: Tab) => setParams(v === "pick" ? {} : { onglet: TAB_PARAM[v] }, { replace: true })
  const navigate = useNavigate()
  const location = useLocation()

  const reload = useCallback(() => {
    setError(null)
    return load(id, uid)
      .then((d) => {
        setData(d)
        setNow(Date.now())
      })
      .catch((e: Error) => setError(e.message))
  }, [id, uid])

  useEffect(() => {
    reload()
  }, [reload])

  // Coarse clock so the current round flips when a lock passes.
  useEffect(() => {
    const timer = setInterval(() => setNow(Date.now()), 30_000)
    return () => clearInterval(timer)
  }, [])

  const d = useMemo(() => (data ? derive(data, uid, now) : null), [data, uid, now])

  // Flip exactly at the lock too, so the picker closes when the countdown hits zero (not up to 30 s later).
  const lockAt = d?.currentRound ? new Date(d.currentRound.locks_at).getTime() : null
  useEffect(() => {
    if (lockAt == null) return
    const ms = lockAt - Date.now() + 50
    if (ms > 2 ** 31 - 1) return // setTimeout overflow: the 30 s clock covers it
    const timer = setTimeout(() => setNow(Date.now()), Math.max(0, ms))
    return () => clearTimeout(timer)
  }, [lockAt])
  // Its own court; without one, the big court of its surface.
  useThemeOverride(data && (data.t.theme ?? BIG_COURT[surfaceKind(lookOf(data.t).court)]))

  // A lock just passed: refetch so others' picks of that round and eliminations show up.
  const lastRound = useRef<string | null | undefined>(undefined)
  useEffect(() => {
    if (!d) return
    const cur = d.currentRound?.id ?? null
    if (lastRound.current !== undefined && lastRound.current !== cur) reload()
    lastRound.current = cur
  }, [d, reload])

  async function join() {
    setJoining(true)
    setJoinError(null)
    const error = await joinTournament(data!.t)
    if (error) setJoinError(error)
    else await reload()
    setJoining(false)
  }

  if (!data || !d) {
    return (
      <AppShell>
        <BackLink className="mb-4" />
        {error ? <ErrorBox message={error} onRetry={reload} /> : <Loading />}
      </AppShell>
    )
  }

  const tn = data.t
  const tour = seasonTournament({ row: tn, me: d.myStatus ?? undefined, rounds: data.rounds }, now)

  const openPlanner = () => {
    setParams({ remplir: "1" })
    window.scrollTo(0, 0)
  }
  // Opened from the tab: go back to it. Landed straight on the planner URL: drop the param.
  const closePlanner = () => (location.key !== "default" ? navigate(-1) : setParams({}, { replace: true }))

  if (planning && d.myEntry && (d.myStatus?.alive ?? true)) {
    return (
      <AppShell wide>
        <Planner data={data} d={d} name={tour.name} onChanged={reload} onClose={closePlanner} />
      </AppShell>
    )
  }

  const joinable = canJoin(tn, data.rounds, now) && !d.myEntry
  const joinButton = (className: string) => (
    <>
      <ChalkButton onClick={join} disabled={joining} className={className}>
        {joining ? t("tournament.joining") : t("tournament.join")}
      </ChalkButton>
      {joinError && (
        <div className="corner-16 bg-(--page) text-left">
          <ErrorBox message={joinError} />
        </div>
      )}
    </>
  )
  return (
    <AppShell wide>
      {/* The cards in the colours of this tournament. */}
      <div className={cn("mx-auto max-w-[1120px]", tab === "draw" && "max-w-none")} style={cardOf(tn)}>
        <header className="relative">
          <BackLink className="absolute top-0 left-0" />
          <div className="flex flex-col items-center gap-x-12 lg:min-h-[190px] lg:flex-row lg:justify-center lg:px-16">
            <Arena t={tn} crowd={crowdOf(tour)} size={248} className="mt-1 max-[340px]:-mx-4 lg:hidden" />
            <Arena t={tn} crowd={crowdOf(tour)} size={290} className="hidden lg:block" />
            <div className="mt-3 flex w-full min-w-0 flex-col items-center gap-3 text-center lg:mt-0 lg:w-auto lg:max-w-[32rem] lg:items-start lg:text-left">
              <h1 className="w-full lg:w-[30rem]">
                <Name className="type-title [--size:2.875rem] lg:[--size:4rem]">{tour.name}</Name>
              </h1>
              <Status tour={tour} drawn={data.players.length > 0} begun={data.rounds.some(d.locked)} now={now} />
              {joinable && <div className="hidden flex-col items-start gap-3 lg:mt-1 lg:flex">{joinButton("px-7")}</div>}
            </div>
          </div>
        </header>

        <Tabs value={tab} onChange={setTab} />
        <div className="space-y-4">
          {joinable && tn.status === "live" && d.currentRound && <Note>{t("tournament.lateJoin", { round: roundName(d.currentRound.name) })}</Note>}
          {error && <ErrorBox message={error} onRetry={reload} />}
          {tab === "pick" && <MyPick data={data} d={d} onChanged={reload} onPlan={openPlanner} />}
          {tab === "board" && <Board data={data} d={d} uid={uid} now={now} />}
          {tab === "draw" && <Draw data={data} d={d} />}
        </div>
        {/* On a phone it floats over the page, at thumb height. */}
        {joinable && <div className="sticky bottom-[calc(var(--tabbar)+0.75rem)] z-20 mt-8 flex flex-col-reverse items-center gap-3 lg:hidden">{joinButton("min-h-[52px] px-7 shadow-[0_6px_20px_rgb(0_0_0/0.4)]")}</div>}
      </div>
    </AppShell>
  )
}

function BackLink({ className }: { className?: string }) {
  return (
    <Link to="/tournois" aria-label={t("tournament.back")} title={t("tournament.back")} className={cn("btn z-1 size-11 min-h-0 p-0", className)}>
      <ChevronLeft className="size-6" aria-hidden="true" />
    </Link>
  )
}

/** "Starts in 17 days · 17 January 2027", "On now · …", "Finished · …". */
function Status({ tour, drawn, begun, now }: { tour: SeasonTournament; drawn: boolean; begun: boolean; now: number }) {
  // The site sets a tournament live a little after its first round locks.
  const on = tour.status === "live" || (tour.status === "registration" && drawn && begun)
  const when = tour.status === "registration" && tour.start && whenWords(tour.start, now)
  const words = on ? t("tournaments.onNow") : when ? t("tournament.startsWhen", { when }) : statusLabel(tour.status, drawn)
  return (
    <p className="capsule max-w-full px-3.5 py-1.5 text-center text-[0.9375rem] whitespace-normal">
      {on && <LiveDot className="mr-0.5 size-2" />}
      <span>{[tour.mark !== words && tour.mark, words, formatDate(tour.start?.toISOString() ?? null)].filter(Boolean).join(" · ")}</span>
    </p>
  )
}

type Tab = "pick" | "board" | "draw"
const TAB_PARAM: Record<Tab, string> = { pick: "choix", board: "classement", draw: "tableau" }
const TAB_OF: Record<string, Tab> = { choix: "pick", classement: "board", tableau: "draw" }

function Tabs({ value, onChange }: { value: Tab; onChange: (v: Tab) => void }) {
  // The hint says whose it is (this game, or the real tournament).
  const tabs = [
    ["pick", t("tournament.tabPick"), t("tournament.tabPickHint")],
    ["board", t("tournament.tabBoard"), t("tournament.tabBoardHint")],
    ["draw", t("tournament.tabDraw"), t("tournament.tabDrawHint")],
  ] as const
  return (
    <div role="tablist" className="tabs mt-3 mb-4 justify-center px-1 max-[430px]:justify-start lg:mt-6 lg:mb-6 lg:gap-x-8">
      {tabs.map(([key, label, hint]) => (
        <button key={key} role="tab" aria-selected={value === key} onClick={() => onChange(key)} title={hint} className="tab max-[350px]:text-[1rem]">
          {label}
        </button>
      ))}
    </div>
  )
}
