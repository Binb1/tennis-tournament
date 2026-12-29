import { useEffect, useId, useMemo, useRef, useSyncExternalStore, type CSSProperties, type ReactNode } from "react"

import { bowl, depth, lighter, RIM, STAIR, turnAt, WALL, type Seat } from "@/components/court/bowl"
import { STADIUMS, type Stand, type StadiumLook } from "@/components/court/stadiums"
import { useTheme } from "@/lib/theme"

/** Same cream, ink and yellow on every court, as in index.css. */
const CREAM = "#fbf6ea"
const INK = "#1d1a2b"
const BALL = "#e4e65a"
const GREY = "#dfe3ea"

/** Real court proportions (m): doubles for the full court, singles for the upright one on phones. */
const LENGTH = 23.77
const DOUBLES = 10.97
const SINGLES = 8.23
const SERVICE_FROM_NET = 6.4
/** Baseline to service line, as a share of the length. */
export const BACK = (LENGTH / 2 - SERVICE_FROM_NET) / LENGTH

/**
 * The stadium of the current tournament, seen from above, with a crowd that does the wave (tap the stands to start one).
 * On a phone it takes the width of the window; on a wide screen the whole stadium fits between the header and the footer.
 * `children` go on the court, in the singles area; `--s` there is the zoom of the court (1: 502 px long), to scale the text.
 */
export function Stadium({ upright = false, children }: { upright?: boolean; children: ReactNode }) {
  const look = STADIUMS[useTheme()]
  const room = useRoom(upright)
  const plan = useMemo(() => (upright ? uprightPlan(look, room) : widePlan(look, room)), [look, room, upright])
  const { width, height, scale, court, singles, origin } = plan
  return (
    <div className="relative shrink-0" style={{ width, height }}>
      <Stands look={look} plan={plan} upright={upright} />
      <Crowd look={look} plan={plan} />
      <div
        className="absolute"
        style={
          {
            left: (origin.x - court.w / 2) * scale,
            top: (origin.y + court.y - singles / 2) * scale,
            width: court.w * scale,
            height: singles * scale,
            "--s": `${(court.w * scale) / DESIGN.w}px`,
          } as CSSProperties
        }
      >
        {children}
      </div>
    </div>
  )
}

/** Header, footer, and the ground above and below a wide stadium. */
const AROUND = 178

/**
 * The width to draw in (px). Wide screens: also the height, joined in one string because a store snapshot has to be a
 * plain value.
 */
function useRoom(upright: boolean) {
  return useSyncExternalStore(
    (cb) => {
      addEventListener("resize", cb)
      return () => removeEventListener("resize", cb)
    },
    () => {
      const width = document.documentElement.clientWidth
      // An upright stadium is about twice as tall as wide: on a tablet it stops before it needs a long scroll.
      return upright ? `${Math.min(width, Math.max(430, Math.min(640, Math.round((innerHeight - 100) * 0.47))))}` : `${width} ${innerHeight - AROUND}`
    },
  )
}

type Plan = ReturnType<typeof makePlan>

/** `scale` is px per stadium unit, `width` and `height` are the stadium in px, the rest is in units. `origin`: centre of the pit. */
function makePlan(stands: ReturnType<typeof bowl>, scale: number, court: { w: number; h: number; y: number }, singles: number) {
  const { left, right, top, bottom } = stands.bounds
  return { stands, scale, court, singles, width: (right - left) * scale, height: (bottom - top) * scale, origin: { x: -left, y: -top } }
}

/** The court the pits of stadiums.ts are made for, in units. */
const DESIGN = { w: 502, h: (502 * DOUBLES) / LENGTH }
/** The wide court we draw: larger, or it would be too small to read once the whole stadium fits. */
const COURT = { w: 790, h: (790 * DOUBLES) / LENGTH, y: 9 }
/** Px per unit. Any smaller, the words no longer fit in the boxes of the court, and the crowd is hard to read. */
const MIN_SCALE = 0.7
const MAX_SCALE = 2

/**
 * Doubles court in landscape: the largest whole stadium that fits. As `size` goes down everything shrinks together, until
 * MIN_SCALE; from there only the stands and their distance to the court get smaller, by losing rows.
 */
function widePlan(look: StadiumLook, room: string) {
  const [width, height] = room.split(" ").map(Number)
  for (let size = MAX_SCALE; ; size -= 0.005) {
    const scale = Math.max(size, MIN_SCALE)
    const stand = aroundCourt(look, Math.min(1, size / MIN_SCALE))
    const { pit, tiers } = stand
    const across = (pit.w + depth(tiers, "l") + depth(tiers, "r")) * scale
    const down = (pit.h + depth(tiers, "t") + depth(tiers, "b")) * scale
    if ((across <= width - 24 && down <= height) || size < 0.1) return makePlan(bowl(stand), scale, COURT, (COURT.h * SINGLES) / DOUBLES)
  }
}

/** The pit and the stands around the wide court, with a `share` (0 to 1) of the full rows. */
function aroundCourt({ pit, tiers }: Stand, share: number): Stand {
  const side = Math.max(43, ((pit.h - DESIGN.h) / 2) * share)
  const h = COURT.h + 2 * side
  // As rounded as the full one, and enough room at both ends for the corners of the court.
  const corner = (pit.corner * h) / pit.h
  const end = Math.max((pit.w - DESIGN.w) / 2, corner - Math.sqrt(Math.max(0, (corner - 16) ** 2 - (corner - side) ** 2)))
  const walk = tiers.length > 2 ? 9 : 14
  return {
    pit: { ...pit, w: COURT.w + 2 * end, h, corner },
    tiers: tiers.map((tier) => ({
      ...tier,
      rows: Math.max(2, Math.round(tier.rows * share)),
      walk: tier.walk && Math.max(walk, tier.walk * share),
      // The rim keeps its width, so the end of a stand counts with it: separate stands stay separate.
      ends: ((tier.ends ?? 0) + RIM) * share - RIM,
    })),
  }
}

/** Singles court upright: it keeps a readable width, the stands take what is left. */
function uprightPlan(look: StadiumLook, room: string) {
  const width = Number(room) - 2
  const { pit, tiers } = lighter(look)
  const w = Math.max(232, Math.round(width * 0.595))
  const h = (w * LENGTH) / SINGLES
  const scale = (width - w - 2 * GAP) / 2 / depth(tiers, "l")
  // As rounded as the wide one, and enough room at both ends for the corners of the court.
  const corner = Math.min(80, (0.73 * pit.corner * (w / 2 + GAP)) / (pit.h / 2))
  const end = Math.max(14, 3 + corner - Math.sqrt(Math.max(0, corner ** 2 - (corner - GAP) ** 2)))
  const stands = bowl({ pit: { ...pit, w: (w + 2 * GAP) / scale, h: (h + 2 * end) / scale, corner: corner / scale }, tiers })
  return makePlan(stands, scale, { w: w / scale, h: h / scale, y: 0 }, h / scale)
}
/** Between the sidelines and the wall, on phones (px). */
const GAP = 11

/* ------------------------------ Still part ------------------------------ */

function Stands({ look: { colors, pit }, plan, upright }: { look: StadiumLook; plan: Plan; upright: boolean }) {
  const { width, height, scale, court, singles, stands, origin } = plan
  const { outline } = stands
  const corners = pit.facets === "round" ? "round" : "miter"
  const all = stands.tiers.map((tier) => tier.floor).join("")
  return (
    <svg
      viewBox={`${-origin.x} ${-origin.y} ${width / scale} ${height / scale}`}
      aria-hidden="true"
      fillRule="evenodd"
      strokeLinejoin={corners}
      className="absolute inset-0 size-full overflow-visible"
    >
      {/* The rim is a thick stroke around all the tiers, drawn before them. */}
      <path d={all} transform="translate(16 20)" fill={INK} stroke={INK} strokeWidth={2 * RIM + 6} opacity="0.35" />
      <path d={all} stroke={CREAM} strokeWidth={2 * RIM} />
      <path d={all} fill={colors.concrete} stroke={colors.concrete} strokeWidth={2 * RIM - 8} />
      {stands.tiers.map((tier, i) => (
        <path key={i} d={tier.ribs} fill="none" stroke={CREAM} strokeWidth="11" strokeDasharray="1.6 22.4" />
      ))}
      {/* Each tier hides the end of the one above it, so from the outside in. */}
      {stands.tiers
        .map((tier, i) => (
          <g key={i}>
            <path d={tier.floor} fill={colors.concrete} />
            {i > 0 && <Shade on={tier.floor} from={tier.seats} />}
            <path d={tier.seats} fill={colors.seats} />
            <path d={tier.stairs} stroke={colors.concrete} strokeWidth={STAIR} />
            <path d={tier.stairs} stroke={colors.seats} strokeWidth={STAIR} strokeDasharray="1 3.4" strokeDashoffset="-3" opacity="0.75" />
          </g>
        ))
        .reverse()}
      {stands.tiers.map((tier, i) => (
        <g key={i}>
          <path d={tier.doors} stroke={CREAM} strokeWidth="15" />
          <path d={tier.doors} stroke={INK} strokeWidth="10.5" />
        </g>
      ))}
      <path d={outline(WALL + 1.5)} fill={CREAM} />
      <path d={outline(WALL)} fill={colors.wall} />
      <path d={stands.boards} fill="none" stroke={CREAM} strokeWidth="2.7" opacity="0.8" />
      <path d={outline(0)} fill={colors.surround} />
      <rect x={-court.w / 2} y={court.y - court.h / 2} width={court.w} height={court.h} fill="var(--color-clay)" />
      <Hollow d={outline(0)} />
      {upright ? <UprightLines w={court.w} h={court.h} px={1 / scale} /> : <Lines court={court} singles={singles} />}
      {!upright && <Staff wall={colors.wall} court={court} />}
    </svg>
  )
}

/* Shadows: the sun is at the top left. */

/** A tier's shadow on its walkway. */
function Shade({ on, from }: { on: string; from: string }) {
  const id = useId()
  return (
    <>
      <clipPath id={id}>
        <path d={on} clipRule="evenodd" />
      </clipPath>
      <g clipPath={`url(#${id})`}>
        <path d={from} transform="translate(7 9)" fill={INK} opacity="0.3" />
      </g>
    </>
  )
}

/** The stands' shadow in the pit. */
function Hollow({ d }: { d: string }) {
  const id = useId()
  return (
    <>
      <mask id={id}>
        <path d={d} fill="white" />
        <path d={d} transform="translate(20 26)" fill="black" />
      </mask>
      <path d={d} fill={INK} opacity="0.26" mask={`url(#${id})`} />
    </>
  )
}

/** Doubles court in landscape, net across the middle. */
function Lines({ court: { w, h, y }, singles }: { court: Plan["court"]; singles: number }) {
  const box = w / 2 - w * BACK
  const [top, bottom] = [y - singles / 2, y + singles / 2]
  const net = `M0 ${y - h * 0.55}V${y + h * 0.55}`
  return (
    <g fill="none" stroke={CREAM}>
      <rect x={-w / 2} y={y - h / 2} width={w} height={h} strokeWidth="4.5" />
      <path d={`M${-w / 2} ${top}h${w}M${-w / 2} ${bottom}h${w}M${-box} ${top}V${bottom}M${box} ${top}V${bottom}M${-box} ${y}H${box}`} strokeWidth="2.7" />
      <path d={net} stroke={INK} strokeWidth="7.6" />
      <path d={net} strokeWidth="2.7" />
    </g>
  )
}

/** Singles court upright, for phones. `px`: one pixel, in units. */
function UprightLines({ w, h, px }: { w: number; h: number; px: number }) {
  const box = h / 2 - h * BACK
  const net = `M${-w / 2 - 7 * px} 0H${w / 2 + 7 * px}`
  return (
    <g fill="none" stroke={CREAM}>
      <rect x={-w / 2} y={-h / 2} width={w} height={h} strokeWidth={3 * px} />
      <path d={`M${-w / 2} ${-box}h${w}M${-w / 2} ${box}h${w}M0 ${-box}V${box}`} strokeWidth={2.4 * px} />
      <path d={net} stroke={INK} strokeWidth={7 * px} />
      <path d={net} strokeWidth={2.4 * px} />
    </g>
  )
}

/** The umpire's chair, the two benches under their parasols, and the ball kids. */
function Staff({ wall, court }: { wall: string; court: Plan["court"] }) {
  const y = court.y - court.h * 0.55
  // The ball kids, just outside the corners of the court.
  const [end, top, bottom] = [court.w / 2 + 14, court.y - court.h / 2 - 8, court.y + court.h / 2 + 3]
  return (
    <>
      <rect x="4" y={y - 22} width="18" height="18" fill={INK} opacity="0.3" />
      <rect x="-9" y={y - 23} width="18" height="18" rx="3" fill={wall} stroke={CREAM} strokeWidth="2" />
      <circle cy={y - 14} r="4" fill={CREAM} />
      {[-1, 1].map((side) => (
        <g key={side} transform={`translate(${side * 62} ${y})`}>
          <rect x="-22" y="-24" width="44" height="8" rx="3" fill={CREAM} />
          <circle cx={side * 34 + 4} cy="-17" r="12" fill={INK} opacity="0.28" />
          <circle cx={side * 34} cy="-21" r="12" fill={BALL} />
          <circle cx={side * 34} cy="-21" r="3" fill={CREAM} />
        </g>
      ))}
      {[[-end, top], [-end, bottom], [end, top - 10], [end, bottom], [-7, court.y + court.h * 0.55 + 11]].map(([x, y]) => (
        <g key={`${x} ${y}`} transform={`translate(${x} ${y})`}>
          <path d="M0 0l15 8" stroke={INK} strokeWidth="6.2" strokeLinecap="round" opacity="0.32" />
          <ellipse rx="5" ry="3.3" fill={wall} />
          <circle r="2.3" fill="#3a2a22" />
        </g>
      ))}
    </>
  )
}

/* -------------------------------- Crowd -------------------------------- */

const WAVE = 3.8 // seconds for one wave
const REST = 13 // seconds between two waves

/** Every spectator is a dot on one canvas: they sway a little, and stand up when the wave passes. */
function Crowd({ look, plan: { width, height, scale, stands, origin } }: { look: StadiumLook; plan: Plan }) {
  const canvas = useRef<HTMLCanvasElement>(null)
  const start = useRef<(turn: number) => void>(undefined)

  useEffect(() => {
    const el = canvas.current!
    const ctx = el.getContext("2d")!
    const dpr = Math.min(2, window.devicePixelRatio || 1)
    el.width = Math.round(width * dpr)
    el.height = Math.round(height * dpr)
    ctx.setTransform(scale * dpr, 0, 0, scale * dpr, origin.x * scale * dpr, origin.y * scale * dpr)

    const colors = [CREAM, INK, ...look.colors.shirts, GREY, BALL]
    const people = colors.map((_, i) => stands.seats.filter((s) => s.person === i))
    const now = () => performance.now() / 1000
    let from = 0 // where the wave starts, 0 to 1 around the bowl
    let waveAt = -WAVE
    let nextWave = now() + 2
    let last = 0
    let frame = 0

    function dots(seats: Seat[], color: string, t: number, wave: number, shadow: boolean) {
      ctx.fillStyle = color
      ctx.beginPath()
      for (const s of seats) {
        const up = standing(s, wave, from)
        const r = s.r * (1 + up * 0.34)
        const x = shadow ? s.x + 1.2 + up * 3 : s.x + Math.sin(t * 1.1 + s.luck * 40) * 0.4 + s.ux * up * 3.6
        const y = shadow ? s.y + 1.5 + up * 3.4 : s.y + Math.cos(t * 0.9 + s.luck * 70) * 0.4 + s.uy * up * 3.6
        ctx.moveTo(x + r, y)
        ctx.arc(x, y, r, 0, 2 * Math.PI)
      }
      ctx.fill()
    }
    function draw(t: number) {
      const wave = (t - waveAt) / WAVE
      ctx.clearRect(-origin.x, -origin.y, width / scale, height / scale)
      ctx.globalAlpha = 0.5
      dots(stands.seats, INK, t, wave, true)
      ctx.globalAlpha = 1
      people.forEach((seats, i) => dots(seats, colors[i], t, wave, false))
    }
    function loop() {
      frame = requestAnimationFrame(loop)
      const t = now()
      if (t > nextWave) {
        from = 0
        waveAt = t
        nextWave = t + REST
      }
      // Swaying is slow: half the frames are enough between two waves.
      if (t - waveAt > WAVE && t - last < 0.03) return
      last = t
      draw(t)
    }

    if (matchMedia("(prefers-reduced-motion: reduce)").matches) {
      draw(0)
      return
    }
    start.current = (turn) => {
      from = turn
      waveAt = now()
      nextWave = waveAt + REST
    }
    draw(now())
    // Only on screen (the browser already pauses hidden tabs).
    const seen = new IntersectionObserver(([entry]) => {
      cancelAnimationFrame(frame)
      if (entry.isIntersecting) loop()
    })
    seen.observe(el)
    return () => {
      seen.disconnect()
      cancelAnimationFrame(frame)
      start.current = undefined
    }
  }, [look, width, height, scale, stands, origin])

  return (
    <canvas
      ref={canvas}
      aria-hidden="true"
      className="absolute inset-0 size-full"
      onClick={(e) => {
        const { offsetX, offsetY } = e.nativeEvent
        start.current?.(turnAt(offsetX - origin.x * scale, offsetY - origin.y * scale))
      }}
    />
  )
}

/** How much a spectator is up, 0 to 1, when the wave is at `wave` (0 to 1) of its lap. */
function standing(s: Seat, wave: number, from: number) {
  if (wave <= 0 || wave >= 1) return 0
  const near = 1 - Math.abs(wave * 1.15 - 0.075 - ((s.turn - from + 1) % 1)) / 0.075
  return near > 0 ? near * near * (3 - 2 * near) : 0
}
