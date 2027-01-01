import { useLayoutEffect, useMemo, useRef, useState, type CSSProperties, type ReactNode } from "react"

import { STADIUMS } from "@/components/court/stadiums"
import { paint } from "@/components/home/painting"
import { planOf, type Plan } from "@/components/home/plan"
import { useTheme } from "@/lib/theme"

/**
 * Inside the stadium of the current tournament, seen from above: it takes all the room there is. It is painted once
 * (painting.ts), then only light layers over it change: here and there, some people stand up for a while.
 * `children` go on the court, as wide as the singles one; `--s` there is its length (wide) or its width (upright) in
 * hundredths, to size the text.
 */
export function HomeStadium({ upright, children }: { upright: boolean; children: ReactNode }) {
  const theme = useTheme()
  const room = useRef<HTMLDivElement>(null)
  const [size, setSize] = useState<{ width: number; height: number }>()
  useLayoutEffect(() => {
    const measure = () => setSize({ width: room.current!.clientWidth, height: room.current!.clientHeight })
    measure()
    const observer = new ResizeObserver(measure)
    observer.observe(room.current!)
    return () => observer.disconnect()
  }, [])
  const plan = useMemo(() => size && planOf(STADIUMS[theme], size, upright), [theme, size, upright])
  return (
    <div ref={room} className="relative flex flex-1 items-center justify-center overflow-clip" style={{ minHeight: plan?.least }}>
      {plan && (
        <>
          <Picture plan={plan} />
          <div
            className="pointer-events-none relative *:pointer-events-auto"
            style={{ width: upright ? plan.singles : plan.long, height: upright ? plan.long : plan.singles, "--s": `${(upright ? plan.singles : plan.long) / 100}px` } as CSSProperties}
          >
            {children}
          </div>
        </>
      )}
    </div>
  )
}

/** Of those who stand: how long their turn is, and where it begins, in seconds. Never together twice. */
const TURNS = [[5.3, 1], [5.9, 3.4], [6.7, 4], [7.3, 0.6], [7.9, 2.5], [8.7, 7]]

function Picture({ plan }: { plan: Plan }) {
  const theme = useTheme()
  const box = useRef<HTMLDivElement>(null)
  const painted = useRef(false)

  useLayoutEffect(() => {
    const [still, ...risen] = [...box.current!.querySelectorAll("canvas")].map((canvas) => canvas.getContext("2d")!)
    const { width, height } = plan
    const dpr = Math.min(2, devicePixelRatio || 1, 3200 / width)
    const begin = () => {
      for (const { canvas } of [still, ...risen]) Object.assign(canvas, { width: Math.ceil(width * dpr), height: Math.ceil(height * dpr) })
      paint(still, risen, plan, theme, dpr)
      painted.current = true
    }
    // At once the first time; after that, when the window has its new size.
    if (!painted.current) return begin()
    const later = window.setTimeout(begin, 120)
    return () => clearTimeout(later)
  }, [plan, theme])

  return (
    <div ref={box} aria-hidden="true" className="pointer-events-none absolute inset-0 *:absolute *:size-full">
      <canvas />
      {TURNS.map(([long, before]) => (
        <canvas key={long} className="animate-stand" style={{ animationDuration: `${long}s`, animationDelay: `-${before}s` }} />
      ))}
    </div>
  )
}
