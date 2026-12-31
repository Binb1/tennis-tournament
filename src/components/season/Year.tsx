import { useEffect, useState, type ReactNode } from "react"

import { TextTabs } from "@/components/court/AppShell"
import { Block } from "@/components/season/Parts"
import { t as text } from "@/lib/i18n"

type View = "list" | "calendar"
const viewOf = (hash: string): View => (hash === "#calendar" ? "calendar" : "list")

/** The year, as a list or as a calendar. */
export function Year({ children }: { children: (view: View) => ReactNode }) {
  const [view, setView] = useState(() => viewOf(location.hash))
  useEffect(() => {
    const onHash = () => setView(viewOf(location.hash))
    addEventListener("hashchange", onHash)
    return () => removeEventListener("hashchange", onHash)
  }, [])

  function show(next: View) {
    setView(next)
    try {
      history.replaceState(history.state, "", `#${next}`)
    } catch {
      /* no history here */
    }
  }

  return (
    <Block
      title={text("tournaments.year")}
      aside={
        <TextTabs
          label={text("tournaments.year")}
          value={view}
          onChange={show}
          options={[
            ["list", text("tournaments.list")],
            ["calendar", text("tournaments.calendar")],
          ]}
        />
      }
    >
      <div key={view}>{children(view)}</div>
    </Block>
  )
}
