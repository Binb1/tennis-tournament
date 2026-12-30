import { useCallback, useEffect, useLayoutEffect, useRef, useState } from "react"

import { AppShell, PageTitle } from "@/components/court/AppShell"
import { Calendar } from "@/components/season/Calendar"
import { CourtGround } from "@/components/season/CourtGround"
import { MonthList } from "@/components/season/MonthList"
import { NextPick } from "@/components/season/NextPick"
import { Arena } from "@/components/season/Parts"
import { PlayerPicker } from "@/components/season/PlayerPicker"
import { PointsBar } from "@/components/season/PointsBar"
import { roundsOf, slab, type Choice, type Run, type SeasonTournament, type Standing } from "@/components/season/season"
import { Sheet } from "@/components/season/Sheet"
import { TEXT } from "@/components/season/texts"
import { ThisWeek } from "@/components/season/ThisWeek"
import { TournamentDetails } from "@/components/season/TournamentDetails"
import { cn } from "@/lib/utils"

type View = "list" | "calendar"

type Props = {
  all: SeasonTournament[]
  /** "2027-05-12". */
  today: string
  run?: Run
  me: Standing
  /** The players of the round to pick, and the ones I had in the rounds before. */
  choices: Choice[]
  used: string[]
  onPick: (player: string) => void
  onJoin: (id: string, joined: boolean) => void
  /** The look of the main action: btn-ball, or the site's btn btn-chalk. */
  mainButton?: string
}

/** The Tournaments page: what to do now, this week, my season, then the whole year as a list or as a calendar. */
export function SeasonPage({ all, today, run, me, choices, used, onPick, onJoin, mainButton = "btn-ball" }: Props) {
  // What the sheet shows ("players", or a tournament) stays while it goes away.
  const [sheet, setSheet] = useState({ open: false, shows: "" })
  const [left, setLeft] = useState<SeasonTournament | null>(null)
  const open = (shows: string) => setSheet({ open: true, shows })
  const close = useCallback(() => setSheet((s) => ({ ...s, open: false })), [])

  const card = useRef<HTMLDivElement>(null)
  const playing = run && all.find((t) => t.id === run.id)
  const shown = all.find((t) => t.id === sheet.shows)
  const nowId = run && run.moment !== "out" ? run.id : undefined

  // After a pick, the button that opened the sheet is gone.
  useEffect(() => {
    if (!sheet.open && sheet.shows) keepFocus(card.current)
  }, [sheet])

  useEffect(() => {
    if (!left) return
    const timer = setTimeout(() => setLeft(null), 6000)
    return () => clearTimeout(timer)
  }, [left])

  function join(t: SeasonTournament, joined: boolean) {
    onJoin(t.id, joined)
    setLeft(joined ? null : t)
    keepFocus(document.activeElement?.closest("dialog, li"))
  }

  const message = left && (
    <div role="status" className={cn("glass flex items-center justify-between gap-3 py-1.5 pr-1.5 pl-5 [--slab:var(--color-ink)]", sheet.open ? "absolute! inset-x-4 bottom-20 z-3" : "animate-arrive fixed! inset-x-4 bottom-[calc(var(--tabbar)+0.75rem)] z-20 mx-auto max-w-md")}>
      <span className="type-text">{TEXT.youLeft(left.name)}</span>
      <button className="btn-glass" onClick={() => join(left, true)}>{TEXT.undo}</button>
    </div>
  )

  return (
    <AppShell wide>
      <div className="relative mx-auto max-w-[960px]">
        <CourtGround />
        <div className="relative">
          <PageTitle>{TEXT.title}</PageTitle>
          <div ref={card}>
            {run && playing && <NextPick t={playing} run={run} mainButton={mainButton} onPick={() => open("players")} onOpen={() => open(playing.id)} />}
          </div>
          <ThisWeek all={all} today={today} onOpen={open} />
          <PointsBar all={all} me={me} />
          <Year>
            {(view) =>
              view === "list" ? (
                <MonthList all={all} today={today} nowId={nowId} onOpen={open} onJoin={(id) => join(all.find((t) => t.id === id)!, true)} />
              ) : (
                <Calendar all={all} today={today} nowId={nowId} onOpen={open} />
              )
            }
          </Year>
        </div>
      </div>
      <Sheet
        open={sheet.open}
        onClose={close}
        className={shown ? "[--slab-share:90%]" : "[--slab-share:62%]"}
        style={shown && slab(shown.court)}
        object={shown && <Arena t={shown} state={run?.id === shown.id ? (run.moment === "out" ? "out" : "full") : "day"} big width={250} className="absolute -top-10 left-1/2 -translate-x-1/2" />}
      >
        {shown ? (
          <TournamentDetails t={shown} run={run?.id === shown.id ? run : undefined} today={today} mainButton={mainButton} onPick={() => open("players")} onJoin={(joined) => join(shown, joined)} />
        ) : (
          run && playing && (
            <PlayerPicker
              round={TEXT.round(run.round, roundsOf(playing))}
              choices={choices}
              used={used}
              current={run.moment === "picked" ? run.player : undefined}
              onPick={(player) => {
                onPick(player)
                close()
              }}
            />
          )
        )}
        {sheet.open && message}
      </Sheet>
      {!sheet.open && message}
    </AppShell>
  )
}

/** When the button I used is gone, or in the sheet that goes away, the focus stays in its place: on its card, or on its sheet. */
function keepFocus(place?: Element | null) {
  requestAnimationFrame(() => {
    const now = document.activeElement
    if (now === document.body || now?.closest("dialog:not([open])")) place?.querySelector("button")?.focus({ preventScroll: true })
  })
}

/** The year, as a list or as a calendar. The switch stays at the top while the year goes under it. */
function Year({ children }: { children: (view: View) => React.ReactNode }) {
  const [view, setView] = useState<View>(() => (location.hash === "#calendar" ? "calendar" : "list"))
  const top = useRef<HTMLElement>(null)
  // Each view keeps its own place.
  const places = useRef({ list: 0, calendar: 0 })

  useEffect(() => {
    const onHash = () => setView(location.hash === "#calendar" ? "calendar" : "list")
    addEventListener("hashchange", onHash)
    return () => removeEventListener("hashchange", onHash)
  }, [])

  function show(next: View) {
    places.current[view] = scrollY
    setView(next)
    try {
      history.replaceState(history.state, "", `#${next}`)
    } catch {
      /* no history here */
    }
  }

  // Before the switch is at the top of the screen, nothing moves. After, the view comes back where it was.
  useLayoutEffect(() => {
    const start = top.current!.getBoundingClientRect().top + scrollY
    if (scrollY > start) scrollTo(0, Math.max(start, places.current[view]))
  }, [view])

  return (
    <section ref={top}>
      <h2 className="type-head sr-only">{TEXT.year}</h2>
      <div role="group" aria-label={TEXT.year} className="glass glass-clear sticky! top-3 z-10 mb-5 grid grid-cols-2 rounded-full p-1 [--slab-share:58%] lg:mx-auto lg:w-96">
        {(["list", "calendar"] as const).map((v) => (
          <button
            key={v}
            aria-pressed={view === v}
            onClick={() => show(v)}
            className={cn("type-text min-h-11 rounded-full transition-colors", view === v ? "bg-chalk text-ink" : "hover:bg-chalk/10")}
          >
            {TEXT[v]}
          </button>
        ))}
      </div>
      <div key={view}>{children(view)}</div>
    </section>
  )
}
