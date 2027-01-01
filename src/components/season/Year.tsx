import { CalendarDays, List } from "lucide-react"
import { useState, type ReactNode } from "react"

import { Block, Choice } from "@/components/season/Parts"
import { t as text } from "@/lib/i18n"
import { readSeen, writeSeen } from "@/lib/seen"

type View = "list" | "calendar"
const VIEW = "year-view"

/** The year, as a list or as a calendar: as this device last saw it. */
export function Year({ children }: { children: (view: View) => ReactNode }) {
  const [view, setView] = useState<View>(() => (readSeen(VIEW) === "calendar" ? "calendar" : "list"))

  function show(next: View) {
    setView(next)
    writeSeen(VIEW, next)
  }

  return (
    <Block
      title={text("tournaments.year")}
      aside={
        <Choice
          label={text("tournaments.year")}
          value={view}
          onChange={show}
          options={[
            { value: "list", name: <><List className="size-5" aria-hidden="true" />{text("tournaments.list")}</> },
            { value: "calendar", name: <><CalendarDays className="size-5" aria-hidden="true" />{text("tournaments.calendar")}</> },
          ]}
        />
      }
    >
      <div key={view} className="pt-2 lg:pt-3">{children(view)}</div>
    </Block>
  )
}
