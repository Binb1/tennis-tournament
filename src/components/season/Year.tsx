import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react"

import { Segmented } from "@/components/court/AppShell"
import { t as text } from "@/lib/i18n"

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
      <h2 className="type-head mb-3 lg:absolute lg:top-3 lg:left-0">{text("tournaments.year")}</h2>
      {/* Solid: on a phone the year goes under it. */}
      <Segmented
        label={text("tournaments.year")}
        value={view}
        onChange={show}
        options={[
          ["list", text("tournaments.list")],
          ["calendar", text("tournaments.calendar")],
        ]}
        className="z-10 mb-5 bg-[color-mix(in_srgb,var(--color-clay),var(--color-ink)_32%)] max-lg:sticky max-lg:top-3 lg:ml-auto lg:w-80"
      />
      <div key={view}>{children(view)}</div>
    </section>
  )
}
