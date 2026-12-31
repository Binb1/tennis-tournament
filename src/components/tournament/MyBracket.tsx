import { useEffect, useRef } from "react"

import { Bracket, BracketLegend } from "@/components/court/Bracket"
import { inPlayFrom, type Data, type Derived } from "@/components/tournament/data"
import { Message } from "@/components/tournament/Parts"
import { t } from "@/lib/i18n"
import type { Round } from "@/lib/supabase"
import { cn, smooth } from "@/lib/utils"

/**
 * My path in the draw: every pick drawn as winning its slots up to its round, the opponents it beats struck through.
 * Keeps the given round's pick in view: centred vertically, scrolled sideways only if hidden.
 */
export function MyBracket({ data, d, round, boxClassName }: { data: Data; d: Derived; round?: Round | null; boxClassName?: string }) {
  const from = inPlayFrom(data)
  const drawRef = useRef<HTMLDivElement>(null)
  const pickedId = round ? d.myPicks.get(round.id) : undefined
  const slotKey = round && pickedId ? [...d.myPath].find(([k, pid]) => pid === pickedId && k.startsWith(`${round.id}:`))?.[0] : undefined
  useEffect(() => {
    const box = drawRef.current
    const el = slotKey ? box?.querySelector<HTMLElement>(`[data-slot="${slotKey}"]`) : null
    if (!box || !el) return
    const b = box.getBoundingClientRect()
    const e = el.getBoundingClientRect()
    const left = e.left < b.left ? e.left - b.left : e.right > b.right ? e.right - b.right : 0
    box.scrollTo({
      top: box.scrollTop + e.top - b.top - (b.height - e.height) / 2,
      left: box.scrollLeft + left,
      behavior: smooth(),
    })
  }, [slotKey, from])

  if (data.matches.length === 0) return <Message>{t("tournament.noMatches")}</Message>
  return (
    <div className="space-y-3">
      <p className="text-[0.9375rem] text-pretty">{t("tournament.myBracketHint")}</p>
      <BracketLegend predicted />
      <div ref={drawRef} className={cn("corner-16 @container overflow-auto overscroll-contain bg-black/15 p-3", boxClassName)}>
        <Bracket
          rounds={data.rounds.slice(from)}
          before={data.rounds[from - 1]}
          matches={data.matches}
          playerById={d.playerById}
          drawSize={Math.max(2, data.t.draw_size / 2 ** from)}
          pickByRound={d.myPicks}
          projected={d.myPath}
        />
      </div>
    </div>
  )
}
