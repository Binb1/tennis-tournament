import { useLayoutEffect, useMemo, useRef, useState, type CSSProperties, type ReactNode } from "react"

import { STADIUMS } from "@/components/court/stadiums"
import { enliven } from "@/components/home/crowd"
import { paint } from "@/components/home/painting"
import { planOf, type Plan } from "@/components/home/plan"
import { useTheme } from "@/lib/theme"
import { lessMotion } from "@/lib/utils"

/**
 * Inside the stadium of the current tournament, seen from above: it takes all the room there is. It is painted once
 * (painting.ts), then its crowd comes alive over it (crowd.ts); it cheers where the stands are tapped.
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

function Picture({ plan }: { plan: Plan }) {
  const theme = useTheme()
  const box = useRef<HTMLDivElement>(null)
  const painted = useRef(false)
  const live = useRef<ReturnType<typeof enliven>>(undefined)

  useLayoutEffect(() => {
    const [still, over] = box.current!.querySelectorAll("canvas")
    const { width, height } = plan
    const dpr = Math.min(2, devicePixelRatio || 1, 3200 / width)
    const begin = () => {
      for (const canvas of [still, over]) Object.assign(canvas, { width: Math.ceil(width * dpr), height: Math.ceil(height * dpr) })
      const people = paint(still.getContext("2d")!, plan, theme, dpr)
      painted.current = true
      if (!lessMotion()) live.current = enliven(over, people, plan, dpr)
    }
    // At once the first time; after that, when the window has its new size.
    const later = painted.current ? window.setTimeout(begin, 120) : void begin()
    return () => {
      clearTimeout(later)
      live.current?.stop()
      live.current = undefined
    }
  }, [plan, theme])

  return (
    <div
      ref={box}
      aria-hidden="true"
      className="absolute inset-0 *:pointer-events-none *:absolute *:size-full"
      onClick={(e) => {
        const { left, top, width, height } = e.currentTarget.getBoundingClientRect()
        live.current?.cheer(e.clientX - left - width / 2, e.clientY - top - height / 2)
      }}
    >
      <canvas />
      <canvas />
    </div>
  )
}
