import { useLayoutEffect, useRef, useSyncExternalStore, type ReactNode } from "react"
import { ArrowRight } from "lucide-react"
import { Link } from "react-router-dom"

import { SiteFooter, SiteHeader } from "@/components/court/AppShell"
import { CourtLine } from "@/components/court/CourtLine"
import { PixelRally } from "@/components/pixel/Animations"
import { UmpireChair } from "@/components/court/UmpireChair"
import { Button } from "@/components/ui/button"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { cn } from "@/lib/utils"

/**
 * Landing: the page IS a singles court (23.77 m × 8.23 m), at true scale. Every separator is a real court line.
 * Header + court fill the first screen, the pitch and the 3 steps included; the footer sits just below the fold.
 *
 * Wide screens: the full court in landscape, net across the middle.
 *   ┌───────┬────────┬────────┬───────┐
 *   │ Tennis│ pitch  │   1    │       │
 *   │ Draft ├────────┼────────┤   3   │
 *   │ rally │  CTA   │   2    │       │
 *   └───────┴────────┴────────┴───────┘
 *
 * Phones: your half (baseline → net) in portrait, the 3 steps on a scoreboard past the net.
 *   baseline ───────┬───────  (centre mark)
 *   back court       headline + rally
 *   service line ───┬───────
 *   service boxes    pitch │ CTA
 *   net ════════════╧═══════
 *   [ 1 Pick │ 2 Survive │ 3 Win ]   scoreboard
 */

/** Logged in: straight to the tournaments; otherwise to the login. */
function useEntryHref() {
  const { session } = useAuth()
  return session ? "/tournois" : "/connexion"
}

/* Real court geometry, as % of the court length. */
const LENGTH = 23.77
const WIDTH = 8.23
const SERVICE_FROM_NET = 6.4
const BACK = ((LENGTH / 2 - SERVICE_FROM_NET) / LENGTH) * 100 // 23.075 %
/** Same, as % of half the court (baseline → net). */
const HALF_BACK = BACK * 2 // 46.15 %
const pct = (n: number) => `${n}%`

/** "Tennis Draft" is 6.75 em wide in Shrikhand: fill the court width, minus its padding. */
const WORDMARK_SIZE = "calc((100cqw - 32px) / 6.95)"

/** Height left under the header, on the first screen (--hdr is measured, --pad is main's vertical padding). */
const AVAIL = "(100svh - var(--hdr) - var(--pad))"

/**
 * The court sizes itself from the height left (AVAIL); on a very short screen it keeps a floor and the page scrolls.
 */
export default function Landing() {
  const wide = useMedia("(min-width: 900px) and (min-aspect-ratio: 5/4)")
  const ref = useRef<HTMLDivElement>(null)
  useLayoutEffect(() => {
    const page = ref.current!
    const header = page.querySelector("header")!
    const ro = new ResizeObserver(() => page.style.setProperty("--hdr", `${header.offsetHeight}px`))
    ro.observe(header)
    return () => ro.disconnect()
  }, [])
  return (
    <div ref={ref} className="surround-surface page-frame relative flex flex-col overflow-x-clip text-chalk [--hdr:62px]">
      <div className="flex min-h-svh flex-col">
        <Header />
        <main className="flex flex-1 items-center justify-center px-[30px] pt-5 pb-4 [--pad:2.25rem] md:px-12 md:py-8 md:[--pad:4rem]">
          {wide ? <LandscapeCourt /> : <HalfCourt />}
        </main>
      </div>
      <SiteFooter />
    </div>
  )
}

function useMedia(query: string) {
  return useSyncExternalStore(
    (cb) => {
      const m = matchMedia(query)
      m.addEventListener("change", cb)
      return () => m.removeEventListener("change", cb)
    },
    () => matchMedia(query).matches,
  )
}

/* ------------------------------------------------------------------ */

function Header() {
  const href = useEntryHref()
  return (
    <SiteHeader>
      <Link
        to={href}
        className="inline-flex min-h-11 items-center font-sans text-sm font-medium underline decoration-chalk/40 underline-offset-[6px] transition-colors hover:decoration-chalk"
      >
        {t("landing.login")}
      </Link>
    </SiteHeader>
  )
}

/* ------------------------------------------------------------------ */

/** A zone of the court, positioned in % of the court box. Content centred. */
function Zone({
  top,
  height,
  left = 0,
  width = 100,
  className,
  children,
  role,
}: {
  top: number
  height: number
  left?: number
  width?: number
  className?: string
  children: ReactNode
  role?: string
}) {
  return (
    <div
      role={role}
      className={cn(
        "absolute flex flex-col items-center justify-center px-[5cqw] text-center",
        className,
      )}
      style={{ top: pct(top), height: pct(height), left: pct(left), width: pct(width) }}
    >
      {children}
    </div>
  )
}

/* ------------------------------ Phones ------------------------------ */

/** Scoreboard height, reserved under the half court (with its gap). */
const BOARD = "8.75rem"

/**
 * Half the court, baseline → net, true scale; the 3 steps on a scoreboard past the net.
 * Width: as wide as fits, so that half court + scoreboard fill the height left.
 */
function HalfCourt() {
  const box = 100 - HALF_BACK
  return (
    <div
      className="flex flex-col"
      style={{ width: `min(100%, 560px, max(250px, (${AVAIL} - ${BOARD}) * ${(2 * WIDTH) / LENGTH}))` }}
    >
      <div className="@container court-fill relative w-full" style={{ aspectRatio: `${WIDTH} / ${LENGTH / 2}` }}>
        {/* the wear is drawn for a full court: keep its top half */}
        <span aria-hidden="true" className="pointer-events-none absolute inset-x-[-4%] top-[-3%] bottom-0 overflow-hidden">
          <span className="court-wear absolute inset-x-0 top-0 h-[206%]" />
        </span>
        <CourtLine axis="v" className="inset-y-0 left-0" delay={100} />
        <CourtLine axis="v" className="inset-y-0 right-0" delay={100} />
        <CourtLine axis="h" className="inset-x-0 top-0" origin="center" />
        <CourtLine axis="h" className="inset-x-0 -translate-y-1/2" style={{ top: pct(HALF_BACK) }} delay={300} origin="center" />
        <CourtLine axis="v" className="bottom-0 left-1/2 -translate-x-1/2" style={{ top: pct(HALF_BACK) }} delay={500} />
        <CourtLine axis="v" className="top-0 left-1/2 h-3 -translate-x-1/2 md:h-4" delay={600} />
        <Net className="top-full" />
        <UmpireChair className="absolute top-full left-full z-10 ml-[2px] w-[25px] -translate-y-1/2 md:ml-4 md:w-[40px]" />

        <Zone top={0} height={HALF_BACK}>
          <Wordmark />
          <div aria-hidden="true" className="animate-rise mt-[4cqw] w-[62%]" style={{ animationDelay: "300ms" }}>
            <PixelRally />
          </div>
        </Zone>
        <Zone top={HALF_BACK} height={box} width={50} className="px-[3cqw]">
          <Tagline />
        </Zone>
        <Zone top={HALF_BACK} height={box} left={50} width={50} className="px-[3cqw]">
          <Cta />
        </Zone>
      </div>
      <Scoreboard />
    </div>
  )
}

/** The 3 steps, as the stadium scoreboard (same skin as the tournament countdown). */
function Scoreboard() {
  const steps = [
    { n: "1", title: t("landing.step1Title"), text: t("landing.step1Text") },
    { n: "2", title: t("landing.step2Title"), text: t("landing.step2Text") },
    { n: "3", title: t("landing.step3Title"), text: t("landing.step3Text") },
  ]
  return (
    <section className="animate-rise mt-6 md:mt-8" style={{ animationDelay: "600ms" }}>
      <h2 className="sr-only">{t("landing.howItWorks")}</h2>
      <div role="list" className="scoreboard grid h-[calc(8.75rem-1.5rem)] grid-cols-3 divide-x-2 divide-chalk/25 border-2 md:h-[calc(8.75rem-2rem)]">
        {steps.map((s) => (
          <div key={s.n} role="listitem" className="flex flex-col items-center justify-center px-1.5 text-center">
            <span className="micro-label">{s.n}</span>
            <h3 className="scoreboard-digits mt-1 font-display text-[clamp(1.25rem,5.5vw,1.75rem)] leading-tight">{s.title}</h3>
            <p className="mt-0.5 font-sans text-[12px] leading-snug text-balance text-chalk/85 md:text-[13px]">{s.text}</p>
          </div>
        ))}
      </div>
    </section>
  )
}

/* --------------------------- Wide screens --------------------------- */

/** The full court in landscape, true scale, net in the middle. */
function LandscapeCourt() {
  const box = 50 - BACK
  return (
    <div
      className="@container court-fill relative"
      style={{ width: `min(100%, 1240px, max(780px, ${AVAIL} * ${LENGTH / WIDTH}))`, aspectRatio: `${LENGTH} / ${WIDTH}` }}
    >
      {/* the wear is drawn for a portrait court: turn it a quarter */}
      <span
        aria-hidden="true"
        className="court-wear pointer-events-none absolute top-1/2 left-1/2 rotate-90"
        style={{ width: pct((WIDTH / LENGTH) * 100 * 1.08), height: pct((LENGTH / WIDTH) * 100 * 1.06), translate: "-50% -50%" }}
      />
      <CourtLine axis="h" className="inset-x-0 top-0" delay={100} />
      <CourtLine axis="h" className="inset-x-0 bottom-0" delay={100} />
      <CourtLine axis="v" className="inset-y-0 left-0" origin="center" />
      <CourtLine axis="v" className="inset-y-0 right-0" origin="center" />
      <CourtLine axis="v" className="inset-y-0 -translate-x-1/2" style={{ left: pct(BACK) }} delay={300} origin="center" />
      <CourtLine axis="v" className="inset-y-0 -translate-x-1/2" style={{ left: pct(100 - BACK) }} delay={300} origin="center" />
      <CourtLine axis="h" className="top-1/2 -translate-y-1/2" style={{ left: pct(BACK), right: pct(BACK) }} delay={500} />
      <CourtLine axis="h" className="top-1/2 left-0 w-4 -translate-y-1/2" delay={600} />
      <CourtLine axis="h" className="top-1/2 right-0 w-4 -translate-y-1/2" delay={600} origin="end" />
      <NetV />
      <UmpireChair className="absolute bottom-full left-1/2 z-10 mb-3 w-[40px] -translate-x-1/2" />

      <Zone top={0} height={100} width={BACK} className="px-[1.5cqw]">
        <h1
          className="animate-rise chalk-text font-brand text-[calc((23cqw-40px)/3.8)] leading-[1.02]"
          style={{ animationDelay: "200ms" }}
        >
          Tennis
          <br />
          Draft
        </h1>
        <div aria-hidden="true" className="animate-rise mt-[2.5cqw] w-[88%]" style={{ animationDelay: "300ms" }}>
          <PixelRally />
        </div>
      </Zone>
      <Zone top={0} height={50} left={BACK} width={box} className="px-[1.5cqw]">
        <Tagline className="text-[clamp(1rem,1.9cqw,1.6rem)]" />
      </Zone>
      <Zone top={50} height={50} left={BACK} width={box} className="px-[1.5cqw]">
        <Cta />
      </Zone>

      <h2 className="sr-only">{t("landing.howItWorks")}</h2>
      <div role="list">
        <Zone role="listitem" top={0} height={50} left={50} width={box} className="px-[1.5cqw]">
          <Step n="1" title={t("landing.step1Title")} text={t("landing.step1Text")} />
        </Zone>
        <Zone role="listitem" top={50} height={50} left={50} width={box} className="px-[1.5cqw]">
          <Step n="2" title={t("landing.step2Title")} text={t("landing.step2Text")} />
        </Zone>
        <Zone role="listitem" top={0} height={100} left={100 - BACK} width={BACK} className="px-[1.5cqw]">
          <Step n="3" title={t("landing.step3Title")} text={t("landing.step3Text")} />
        </Zone>
      </div>
    </div>
  )
}

/** The net seen from above, across a landscape court. */
function NetV() {
  return (
    <div aria-hidden="true" className="absolute inset-y-0 left-1/2 z-10 w-4 -translate-x-1/2">
      <span className="absolute inset-y-0 left-full w-3 bg-linear-to-r from-ink/30 to-transparent" />
      <span className="net-mesh absolute inset-0" />
      <span className="absolute inset-y-0 left-0 w-1 bg-chalk net-tape" />
      <span className="absolute -right-1 -left-1 top-0 h-[5px] rounded-[1px] bg-ink" />
      <span className="absolute -right-1 -left-1 bottom-0 h-[5px] rounded-[1px] bg-ink" />
    </div>
  )
}

/* ------------------------------ Shared ------------------------------ */

function Wordmark() {
  return (
    <h1
      className="animate-rise chalk-text font-brand leading-[1.05] whitespace-nowrap"
      style={{ animationDelay: "200ms", fontSize: WORDMARK_SIZE }}
    >
      Tennis Draft
    </h1>
  )
}

function Tagline({ className }: { className?: string }) {
  return (
    <p
      className={cn("animate-rise font-sans text-[clamp(1rem,4.4cqw,1.5rem)] leading-snug font-medium text-balance", className)}
      style={{ animationDelay: "400ms" }}
    >
      {t("landing.tagline")}
    </p>
  )
}

function Cta({ compact = false }: { compact?: boolean }) {
  const href = useEntryHref()
  return (
    <Button
      asChild
      className={cn(
        "animate-rise h-auto w-full max-w-[15rem] flex-col rounded-[2px] bg-chalk font-sans text-[13px] leading-tight font-bold whitespace-normal uppercase tracking-[0.14em] text-button-ink shadow-none outline outline-1 outline-offset-[3px] outline-chalk/70 [font-stretch:85%] hover:bg-white hover:outline-chalk @md:text-[15px]",
        compact ? "gap-1.5 px-2.5 py-3" : "gap-2 px-4 py-4",
      )}
      style={{ animationDelay: "500ms" }}
    >
      <Link to={href}>
        {t("landing.join")}
        <ArrowRight className="size-5 transition-transform group-hover/button:translate-x-1" />
      </Link>
    </Button>
  )
}

/**
 * The net, on the net line: chalk top tape over a dark mesh band,
 * a soft shadow on the clay, a post at each sideline (inside the court).
 */
function Net({ className }: { className?: string }) {
  return (
    <div aria-hidden="true" className={cn("absolute inset-x-0 z-10 h-[14px] -translate-y-1/2 md:h-4", className)}>
      {/* cast shadow */}
      <span className="absolute inset-x-0 top-full h-3 bg-linear-to-b from-ink/30 to-transparent" />
      {/* mesh */}
      <span className="net-mesh absolute inset-0" />
      {/* tape */}
      <span className="absolute inset-x-0 top-0 h-[3px] bg-chalk net-tape md:h-1" />
      {/* posts */}
      <span className="absolute -top-1 -bottom-1 left-0 w-[5px] rounded-[1px] bg-ink" />
      <span className="absolute -top-1 -bottom-1 right-0 w-[5px] rounded-[1px] bg-ink" />
    </div>
  )
}

function Step({ n, title, text }: { n: string; title: string; text: string }) {
  return (
    <>
      <span className="micro-label">{n}</span>
      <h3 className="chalk-text mt-1 font-display text-[clamp(1.5rem,7cqw,2.5rem)] leading-tight">{title}</h3>
      <p className="mt-1 font-sans text-[clamp(0.875rem,3.6cqw,1.125rem)] leading-snug text-balance text-chalk/85">
        {text}
      </p>
    </>
  )
}
