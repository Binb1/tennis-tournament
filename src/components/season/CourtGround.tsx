import { useMemo } from "react"

import { bowl, lighter, STAIR, WALL } from "@/components/court/bowl"
import { STADIUMS } from "@/components/court/stadiums"
import { useTheme } from "@/lib/theme"

/** Size of the drawing, and where the corner of the floor is in it. */
const WIDTH = 1200
const HEIGHT = 700
const CORNER = [WIDTH - 70, 84]

/**
 * What the glass has to show: on the site's court, tone on tone, the wide lanes left by the keeper's broom, and at the
 * top right the corner of the empty stands. It scrolls with the page, it is the ground.
 */
export function CourtGround() {
  const theme = useTheme()
  const stands = useMemo(() => {
    const look = lighter(STADIUMS[theme])
    const { w, h, corner } = look.pit
    // The middle of the rounded corner: at the same place for every stadium.
    const cut = corner * (1 - Math.SQRT1_2)
    return { ...bowl(look), x: w / 2 - cut, y: -h / 2 + cut }
  }, [theme])

  return (
    <div aria-hidden="true" className="pointer-events-none absolute -top-5 -bottom-16 left-1/2 w-screen bg-ink/3 -translate-x-1/2 overflow-hidden md:-top-8">
      {/* Grass has its own mown stripes. */}
      {theme !== "wimbledon" && <div className="court-lanes absolute inset-0" />}
      <svg width={WIDTH} height={HEIGHT} className="absolute top-0 right-0 fill-ink opacity-20 [mask:radial-gradient(circle_at_100%_0,#000_300px,transparent_560px)]">
        <g transform={`translate(${CORNER}) rotate(6) scale(1.45) translate(${-stands.x} ${-stands.y})`} fillRule="evenodd">
          {stands.tiers.map((tier, i) => (
            <g key={i}>
              <path d={tier.floor} opacity={0.35} />
              <path d={tier.seats} opacity={0.65} />
              <path d={tier.stairs} className="fill-none stroke-chalk" strokeWidth={STAIR} opacity={0.2} />
            </g>
          ))}
          <path d={stands.outline(0) + stands.outline(WALL)} opacity={0.9} />
        </g>
      </svg>
    </div>
  )
}
