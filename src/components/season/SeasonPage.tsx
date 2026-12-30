import { useCallback, useEffect, useLayoutEffect, useRef, useState, type MouseEvent } from "react"

import { AppShell, PageTitle } from "@/components/court/AppShell"
import { Calendar } from "@/components/season/Calendar"
import { MonthList } from "@/components/season/MonthList"
import { NextPick } from "@/components/season/NextPick"
import { Arena } from "@/components/season/Parts"
import { PlayerPicker } from "@/components/season/PlayerPicker"
import { crowdOf, roundsOf, slab, type Choice, type Run, type SeasonTournament, type Standing } from "@/components/season/season"
import { SeasonLine } from "@/components/season/SeasonLine"
import { Sheet } from "@/components/season/Sheet"
import { TEXT } from "@/components/season/texts"
import { ThisWeek } from "@/components/season/ThisWeek"
import { TournamentDetails, YouLeft } from "@/components/season/TournamentDetails"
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
  /** The grain of the court, as on the backgrounds of the app. */
  grain?: boolean
}

/** The Tournaments page: what to do now, this week, my season, then the whole year as a list or as a calendar. */
export function SeasonPage({ all, today, run, me, choices, used, onPick, onJoin, mainButton = "btn-ball", grain = true }: Props) {
  // What the sheet shows ("players", or a tournament) stays while it goes away.
  const [sheet, setSheet] = useState({ open: false, shows: "" })
  const [left, setLeft] = useState<SeasonTournament | null>(null)
  // What I unfolded in the year stays so when I change view: a month of the list, the past of the calendar.
  const [month, setMonth] = useState<string | null>(null)
  const [past, setPast] = useState(false)
  const open = (shows: string) => setSheet({ open: true, shows })
  const close = useCallback(() => setSheet((s) => ({ ...s, open: false })), [])

  const card = useRef<HTMLDivElement>(null)
  const playing = run && all.find((t) => t.id === run.id)
  const shown = all.find((t) => t.id === sheet.shows)

  // The last button I used, and the one of its card. Safari does not focus a button on a tap: the page remembers it.
  const lastUsed = useRef<(HTMLElement | null | undefined)[]>([])
  function remember(e: MouseEvent) {
    const button = (e.target as Element).closest("button")
    if (button) lastUsed.current = [button, button.closest("li")?.querySelector("button")]
  }

  /** When what had the focus is gone, the focus stays near: in the open sheet, or where I was on the page. */
  const keepFocus = useCallback(() => {
    requestAnimationFrame(() => {
      const now = document.activeElement
      if (now && now !== document.body && !now.closest("dialog:not([open])")) return
      const inSheet = document.querySelector("dialog[open]")
      const places = inSheet ? [inSheet.querySelector("button")] : [...lastUsed.current, card.current?.querySelector("button")]
      places.find((button) => button?.isConnected)?.focus({ preventScroll: true })
    })
  }, [])

  useEffect(() => {
    if (sheet.open) document.getElementById("sheet-title")?.focus({ preventScroll: true })
    else if (sheet.shows) keepFocus()
  }, [sheet, keepFocus])

  useEffect(() => {
    if (!left) return
    const timer = setTimeout(() => {
      setLeft(null)
      keepFocus()
    }, 6000)
    return () => clearTimeout(timer)
  }, [left, keepFocus])

  function join(t: SeasonTournament, joined: boolean) {
    onJoin(t.id, joined)
    setLeft(joined ? null : t)
    keepFocus()
  }

  return (
    <AppShell wide grain={grain}>
      <div className="mx-auto max-w-[720px]" onClickCapture={remember}>
        {/* Its height ends on a whole pixel, and all the cards under it too: sharp rims. */}
        <div className="pb-[0.2px] md:pb-[0.6px]">
          <PageTitle>{TEXT.title}</PageTitle>
        </div>
        <div ref={card}>
          {run && playing && <NextPick t={playing} run={run} mainButton={mainButton} onPick={() => open("players")} onOpen={() => open(playing.id)} />}
        </div>
        <ThisWeek all={all} today={today} onOpen={open} />
        <SeasonLine all={all} today={today} me={me} />
        <Year>
          {(view) =>
            view === "list" ? (
              <MonthList all={all} today={today} run={run} month={month} onMonth={setMonth} onOpen={open} onJoin={(id) => join(all.find((t) => t.id === id)!, true)} />
            ) : (
              <Calendar all={all} today={today} run={run} pastOpen={past} onPast={setPast} onOpen={open} />
            )
          }
        </Year>
      </div>
      <Sheet
        open={sheet.open}
        onClose={close}
        className={shown ? "[--slab-share:90%]" : "[--slab-share:62%]"}
        style={shown && slab(shown.court)}
        object={shown && <Arena t={shown} crowd={crowdOf(shown, today, run)} size={250} className="absolute -top-[40px] left-1/2 -translate-x-1/2" />}
      >
        {shown ? (
          <TournamentDetails t={shown} run={run?.id === shown.id ? run : undefined} today={today} left={left?.id === shown.id} mainButton={mainButton} onPick={() => open("players")} onJoin={(joined) => join(shown, joined)} />
        ) : (
          run && playing && (
            <PlayerPicker
              round={TEXT.round(run.round, roundsOf(playing))}
              name={playing.name}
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
      </Sheet>
      {left && !sheet.open && (
        <YouLeft t={left} className="glass-see animate-arrive fixed! inset-x-4 bottom-[calc(var(--tabbar)+0.75rem)] z-20 mx-auto max-w-md rounded-[26px] [--slab-share:94%] [--slab:var(--color-ink)]" onUndo={() => join(left, true)} />
      )}
    </AppShell>
  )
}

/** The year, as a list or as a calendar. On a phone the switch stays at the top while the year goes under it. */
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
    if (scrollY >= start - 1) scrollTo(0, Math.max(start, places.current[view]))
  }, [view])

  return (
    <section ref={top} className="relative">
      <h2 className="type-head mb-3 lg:absolute lg:top-[15px] lg:left-0">{TEXT.year}</h2>
      <div role="group" aria-label={TEXT.year} className="glass-see glass-clear max-lg:sticky! max-lg:top-3 z-10 mb-5 grid grid-cols-2 rounded-full p-1 [--slab-share:58%] lg:ml-auto lg:w-80">
        {(["list", "calendar"] as const).map((v) => (
          <button
            key={v}
            aria-pressed={view === v}
            onClick={() => show(v)}
            className={cn("type-text min-h-11 rounded-full font-semibold transition-colors", view === v ? "bg-chalk text-ink" : "hover:bg-chalk/10")}
          >
            {TEXT[v]}
          </button>
        ))}
      </div>
      <div key={view}>{children(view)}</div>
    </section>
  )
}
