import { useSyncExternalStore, type ReactNode } from "react"
import { ArrowRight } from "lucide-react"
import { Link } from "react-router-dom"

import { SiteFooter, SiteHeader } from "@/components/court/AppShell"
import { BACK, Stadium } from "@/components/court/Stadium"
import { STADIUMS } from "@/components/court/stadiums"
import { Wordmark } from "@/components/court/Wordmark"
import { Button } from "@/components/ui/button"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { useTheme } from "@/lib/theme"
import { cn } from "@/lib/utils"

/**
 * Landing: the tournament's stadium seen from above, and everything there is to say is on its court.
 *
 * Wide screens: a doubles court in landscape, true scale. Header, whole stadium and footer fit in the window, without scrolling.
 *   ┌───────┬────────┬────────┬───────┐
 *   │ Tennis│ pitch  │   1    │       │
 *   │ Draft ├────────┼────────┤   3   │
 *   │       │  CTA   │   2    │       │
 *   └───────┴────────┴────────┴───────┘
 *
 * Phones and upright tablets: a singles court upright, so the words stay readable.
 *   Tennis Draft
 *   pitch │ CTA
 *   ══════╧═════ net
 *     1   │  2
 *         3
 */
export default function Landing() {
  const wide = useMedia("(min-width: 900px) and (min-aspect-ratio: 5/4)")
  const { ground } = STADIUMS[useTheme()].colors
  return (
    <div className="flex min-h-svh flex-col overflow-x-clip text-chalk" style={{ backgroundColor: ground }}>
      <Header />
      <main className={cn("flex flex-1 justify-center", wide ? "items-center py-2" : "pt-2 pb-6")}>{wide ? <FullCourt /> : <UprightCourt />}</main>
      <SiteFooter />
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

const back = `${BACK * 100}%`
const box = `${50 - BACK * 100}%`

/** Wide screens: the text grows with the court. */
function FullCourt() {
  const columns = { gridTemplateColumns: `${back} ${box} ${box} ${back}` }
  return (
    <Stadium>
      <div className="grid size-full grid-rows-2" style={columns}>
        <Zone className="row-span-2">
          <Title className="w-[92%]" />
        </Zone>
        <Zone>
          <Tagline className="text-[calc(14.5*var(--s))]" />
        </Zone>
        <Zone className="col-start-2">
          <Cta className="w-[calc(118*var(--s))] gap-[calc(3*var(--s))] px-1.5 py-[calc(7*var(--s))] text-[max(13px,calc(11*var(--s)))] tracking-[0.08em]" />
        </Zone>
        <Steps
          className="contents"
          zone={["col-start-3 row-start-1", "col-start-3 row-start-2", "col-start-4 row-span-2 row-start-1"]}
          size={{ n: "text-[max(13px,calc(10.5*var(--s)))]", title: "text-[calc(20.5*var(--s))]", text: "text-[max(13px,calc(11*var(--s)))]" }}
        />
      </div>
    </Stadium>
  )
}

/** Phones and upright tablets: the text has fixed sizes. */
function UprightCourt() {
  const rows = { gridTemplateRows: `${back} ${box} ${box} ${back}` }
  return (
    <Stadium upright>
      <div className="grid size-full grid-cols-2" style={rows}>
        <Zone className="col-span-2">
          <Title className="w-[64%]" />
        </Zone>
        <Zone>
          <Tagline className="text-base" />
        </Zone>
        <Zone>
          <Cta className="w-full max-w-36 gap-2 px-1 py-3.5 text-[13px] tracking-[0.03em]" />
        </Zone>
        <Steps className="contents" zone={["", "", "col-span-2"]} size={{ n: "text-sm", title: "text-2xl", text: "text-sm" }} />
      </div>
    </Stadium>
  )
}

/** A box of the court, content centred. */
function Zone({ className, children, role }: { className?: string; children: ReactNode; role?: string }) {
  return (
    <div role={role} className={cn("flex min-w-0 flex-col items-center justify-center px-[max(8px,calc(10*var(--s)))] text-center", className)}>
      {children}
    </div>
  )
}

function Title({ className }: { className?: string }) {
  return (
    <h1 className={cn("animate-rise px-serve", className)} style={{ animationDelay: "200ms" }}>
      <Wordmark className="h-auto w-full" ballClassName="px-serve-ball" />
    </h1>
  )
}

function Tagline({ className }: { className?: string }) {
  return (
    <p className={cn("animate-rise font-sans font-semibold text-balance", className, "leading-[1.4]")} style={{ animationDelay: "400ms" }}>
      {t("landing.tagline")}
    </p>
  )
}

function Cta({ className }: { className?: string }) {
  const href = useEntryHref()
  return (
    <Button
      asChild
      className={cn(
        "animate-rise h-auto flex-col rounded-[2px] bg-chalk font-sans font-bold whitespace-normal uppercase text-button-ink shadow-none outline outline-1 outline-offset-2 outline-chalk/70 [font-stretch:85%] hover:bg-white hover:outline-chalk",
        className,
        "leading-tight", // after the size, which resets it
      )}
      style={{ animationDelay: "500ms" }}
    >
      <Link to={href}>
        {t("landing.join")}
        <ArrowRight className="size-[1.25em] transition-transform group-hover/button:translate-x-1" />
      </Link>
    </Button>
  )
}

/** The 3 steps, one box each. */
function Steps({ className, zone, size }: { className?: string; zone: [string, string, string]; size: { n: string; title: string; text: string } }) {
  const steps = [
    [t("landing.step1Title"), t("landing.step1Text")],
    [t("landing.step2Title"), t("landing.step2Text")],
    [t("landing.step3Title"), t("landing.step3Text")],
  ]
  return (
    <section className={className} aria-label={t("landing.howItWorks")}>
      <div role="list" className="contents">
        {steps.map(([title, text], i) => (
          <Zone key={i} role="listitem" className={zone[i]}>
            <span className={cn("font-sans font-bold [font-stretch:80%]", size.n, "leading-tight")}>{i + 1}</span>
            <h2 className={cn("font-display", size.title, "leading-[1.08]")}>{title}</h2>
            <p className={cn("mt-[0.1em] font-sans text-balance", size.text, "leading-[1.28]")}>{text}</p>
          </Zone>
        ))}
      </div>
    </section>
  )
}
