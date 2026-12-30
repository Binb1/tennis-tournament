import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react"

import { t as text } from "@/lib/i18n"
import { cn } from "@/lib/utils"

type View = "list" | "calendar"

/** The year, as a list or as a calendar. On a phone the switch stays at the top while the year goes under it. */
export function Year({ children }: { children: (view: View) => ReactNode }) {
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
      <h2 className="type-head mb-3 lg:absolute lg:top-[15px] lg:left-0">{text("tournaments.year")}</h2>
      <div role="group" aria-label={text("tournaments.year")} className="glass-see glass-clear max-lg:sticky! max-lg:top-3 z-10 mb-5 grid grid-cols-2 rounded-full p-1 [--slab-share:58%] lg:ml-auto lg:w-80">
        {(["list", "calendar"] as const).map((v) => (
          <button
            key={v}
            aria-pressed={view === v}
            onClick={() => show(v)}
            className={cn("type-text min-h-11 rounded-full font-semibold transition-colors", view === v ? "bg-chalk text-ink" : "hover:bg-chalk/10")}
          >
            {text(`tournaments.${v}`)}
          </button>
        ))}
      </div>
      <div key={view}>{children(view)}</div>
    </section>
  )
}
