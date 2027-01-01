import { useSyncExternalStore, type ReactNode } from "react"
import { ArrowRight } from "lucide-react"
import { Link } from "react-router-dom"

import { SiteFooter, SiteHeader } from "@/components/court/AppShell"
import { Wordmark } from "@/components/court/Wordmark"
import { HomeStadium } from "@/components/home/HomeStadium"
import { BACK } from "@/components/home/plan"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { cn } from "@/lib/utils"

/**
 * Landing: inside the tournament's stadium, seen from above, and everything there is to say is on its court. Header, whole court
 * and footer fit in the window, without scrolling.
 *
 * Wide screens: the court in landscape.
 *   ┌───────┬────────┬────────┬───────┐
 *   │ Tennis│ pitch  │   1    │       │
 *   │ Draft ├────────┼────────┤   3   │
 *   │       │  CTA   │   2    │       │
 *   └───────┴────────┴────────┴───────┘
 *
 * Phones and upright windows: the court upright.
 *   Tennis Draft
 *   pitch, CTA
 *   ═══════════ net
 *     1, 2
 *     3
 */
export default function Landing() {
  const wide = useMedia("(min-width: 720px) and (min-aspect-ratio: 1/1)")
  return (
    <div className="flex min-h-svh flex-col bg-(--wall) text-chalk">
      <Header />
      <main className="flex flex-1">
        <HomeStadium upright={!wide}>{wide ? <WideCourt /> : <UprightCourt />}</HomeStadium>
      </main>
      <SiteFooter className={cn("border-0", !wide && "h-12")} />
    </div>
  )
}

/** Logged in: straight to the tournaments; otherwise to the login. */
function useEntryHref() {
  const { session } = useAuth()
  return session ? "/tournois" : "/connexion"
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

function Header() {
  const href = useEntryHref()
  return (
    <SiteHeader
      action={
        <Link to={href} className="btn btn-sm whitespace-nowrap">
          {t("landing.login")}
        </Link>
      }
    />
  )
}

/* ------------------------------------------------------------------ */

const back = `${BACK * 100}%`
const box = `${50 - BACK * 100}%`

/** The text grows with the court, here and upright. */
function WideCourt() {
  return (
    <div className="grid size-full grid-rows-2" style={{ gridTemplateColumns: `${back} ${box} ${box} ${back}` }}>
      <Zone className="row-span-2">
        <Title className="w-[88%]" />
      </Zone>
      <Zone>
        <Tagline className="text-[calc(2.9*var(--s))] leading-[1.4]" />
      </Zone>
      <Zone className="col-start-2">
        <Cta className="w-[calc(23.5*var(--s))] px-[calc(0.8*var(--s))] py-[calc(2.2*var(--s))] text-[calc(3*var(--s))]" />
      </Zone>
      <Steps>
        {stepsOf().map(([title, text], i) => (
          <Zone key={i} role="listitem" className={["col-start-3 row-start-1", "col-start-3 row-start-2", "col-start-4 row-span-2 row-start-1"][i]}>
            <span className="font-sans text-[max(14px,calc(2.1*var(--s)))] leading-tight font-bold [font-stretch:80%]">{i + 1}</span>
            <h2 className="font-display text-[calc(4.1*var(--s))] leading-[1.08]">{title}</h2>
            <p className="mt-[0.1em] font-sans text-[max(14px,calc(2.2*var(--s)))] leading-[1.28] text-balance">{text}</p>
          </Zone>
        ))}
      </Steps>
    </div>
  )
}

/** The words are across the boxes. */
function UprightCourt() {
  const [pick, survive, win] = stepsOf().map(([title, text], i) => (
    <div key={i} role="listitem">
      <h2 className="font-display text-[max(22px,calc(13*var(--s)))] leading-none">
        <span className="mr-[0.35em] opacity-80">{i + 1}</span>
        {title}
      </h2>
      <p className="mt-[0.2em] font-sans text-[max(15px,calc(8.2*var(--s)))] leading-[1.22] text-balance">{text}</p>
    </div>
  ))
  return (
    <div className="grid size-full" style={{ gridTemplateRows: `${back} ${box} ${box} ${back}` }}>
      <Zone>
        <Title className="w-[78%]" />
      </Zone>
      <Zone>
        <Tagline className="text-[max(15px,calc(8.5*var(--s)))] leading-[1.28]" />
        <Cta className="mt-[calc(5*var(--s))] w-[96%] px-1 py-[calc(4*var(--s))] text-[max(16px,calc(9.2*var(--s)))]" />
      </Zone>
      <Steps>
        <Zone className="gap-[calc(4*var(--s))]">
          {pick}
          {survive}
        </Zone>
        <Zone>{win}</Zone>
      </Steps>
    </div>
  )
}

/** A box of the court, content centred. */
function Zone({ className, children, role }: { className?: string; children: ReactNode; role?: string }) {
  return (
    <div role={role} className={cn("flex min-w-0 flex-col items-center justify-center px-[max(4px,calc(1.6*var(--s)))] text-center", className)}>
      {children}
    </div>
  )
}

function Title({ className }: { className?: string }) {
  return (
    <h1 className={cn("animate-rise mo-serve", className)} style={{ animationDelay: "200ms" }}>
      <Wordmark className="h-auto w-full" ballClassName="mo-serve-ball" />
    </h1>
  )
}

function Tagline({ className }: { className?: string }) {
  return (
    <p className={cn("animate-rise font-sans font-semibold text-balance", className)} style={{ animationDelay: "400ms" }}>
      {t("landing.tagline")}
    </p>
  )
}

function Cta({ className }: { className: string }) {
  const href = useEntryHref()
  return (
    <Link to={href} className={cn("btn btn-chalk group animate-rise", className)} style={{ animationDelay: "500ms" }}>
      <span className="text-balance">
        {t("landing.join")}{" "}
        <ArrowRight className="inline size-[1em] align-[-0.12em] transition-transform group-hover:translate-x-1" strokeWidth={2.75} aria-hidden="true" />
      </span>
    </Link>
  )
}

const stepsOf = () => [
  [t("landing.step1Title"), t("landing.step1Text")],
  [t("landing.step2Title"), t("landing.step2Text")],
  [t("landing.step3Title"), t("landing.step3Text")],
]

function Steps({ children }: { children: ReactNode }) {
  return (
    <section className="contents" aria-label={t("landing.howItWorks")}>
      <div role="list" className="contents">
        {children}
      </div>
    </section>
  )
}
