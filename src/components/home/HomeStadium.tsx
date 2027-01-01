import { useLayoutEffect, useMemo, useRef, useState, type CSSProperties, type ReactNode } from "react"

import { STADIUMS } from "@/components/court/stadiums"
import { canvasOf } from "@/components/home/ground"
import { paint } from "@/components/home/painting"
import { planOf, type Plan } from "@/components/home/plan"
import { useTheme } from "@/lib/theme"

/**
 * Inside the stadium of the current tournament, seen from above: it takes all the room there is. It is painted once
 * (painting.ts), then only light layers move: a few phones, and a wave, now and then or from where the stands are tapped.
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

const LAP = 3800 // one wave, in ms
const REST = 13000 // between two waves
const DEEP = 150 // the wave, in px

function Picture({ plan }: { plan: Plan }) {
  const theme = useTheme()
  const box = useRef<HTMLDivElement>(null)
  const wave = useRef<(x: number, y: number) => void>(undefined)
  const painted = useRef(false)

  useLayoutEffect(() => {
    const [still, moving, ...sparks] = [...box.current!.querySelectorAll("canvas")].map((canvas) => canvas.getContext("2d")!)
    const { width, height } = plan
    const dpr = Math.min(2, devicePixelRatio || 1, 3200 / width)
    const [everyone, cheer] = canvasOf(width * dpr, height * dpr)
    let frame = 0
    let next = 0
    let onScreen = true

    /** The cheer, seen only through a soft ring that grows from where it started. */
    function run(x: number, y: number) {
      clearTimeout(next)
      cancelAnimationFrame(frame)
      const begin = performance.now()
      const most = Math.hypot(Math.max(x, width - x), Math.max(y, height - y)) + DEEP
      const draw = (now: number) => {
        const t = (now - begin) / LAP
        if (t >= 1) {
          moving.clearRect(0, 0, width, height)
          next = window.setTimeout(again, REST)
          return
        }
        const r = most * (1 - (1 - t) ** 1.7)
        const ring = moving.createRadialGradient(x, y, Math.max(0, r - DEEP), x, y, Math.max(1, r))
        ring.addColorStop(0, "transparent")
        ring.addColorStop(0.7, `rgb(0 0 0 / ${Math.max(0, Math.min(1, t * 7, (1 - t) * 3))})`)
        ring.addColorStop(1, "transparent")
        moving.globalCompositeOperation = "copy"
        moving.fillStyle = ring
        moving.fillRect(0, 0, width, height)
        moving.globalCompositeOperation = "source-in"
        moving.drawImage(everyone, 0, 0, width, height)
        frame = requestAnimationFrame(draw)
      }
      frame = requestAnimationFrame(draw)
    }
    const again = () => (onScreen && !document.hidden ? run(width, height / 2) : (next = window.setTimeout(again, 1000)))

    const begin = () => {
      for (const { canvas } of [still, moving, ...sparks]) Object.assign(canvas, { width: everyone.width, height: everyone.height })
      paint(still, cheer, sparks, plan, theme, dpr)
      moving.scale(dpr, dpr)
      painted.current = true
      if (matchMedia("(prefers-reduced-motion: reduce)").matches) return
      next = window.setTimeout(again, 2000)
      wave.current = run
    }
    // At once the first time; after that, when the window has its new size.
    if (painted.current) next = window.setTimeout(begin, 120)
    else begin()
    const seen = new IntersectionObserver(([entry]) => (onScreen = entry.isIntersecting))
    seen.observe(box.current!)
    return () => {
      seen.disconnect()
      clearTimeout(next)
      cancelAnimationFrame(frame)
      wave.current = undefined
    }
  }, [plan, theme])

  return (
    <div
      ref={box}
      aria-hidden="true"
      className="absolute inset-0 *:pointer-events-none *:absolute *:size-full"
      onClick={(e) => {
        const at = e.currentTarget.getBoundingClientRect()
        wave.current?.(e.clientX - at.left, e.clientY - at.top)
      }}
    >
      <canvas />
      <canvas />
      <canvas className="animate-phones" />
      <canvas className="animate-phones [animation-delay:-2.4s]" />
    </div>
  )
}
