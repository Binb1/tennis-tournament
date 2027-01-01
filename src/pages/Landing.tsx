import { useSyncExternalStore, type ReactNode } from "react"
import { ArrowRight } from "lucide-react"
import { Link } from "react-router-dom"

import { SiteFooter, SiteHeader } from "@/components/court/AppShell"
import { BACK, Stadium } from "@/components/court/Stadium"
import { Wordmark } from "@/components/court/Wordmark"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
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
 * Phones and upright windows: a singles court upright, as wide as the window, so the words stay readable.
 *   Tennis Draft
 *   pitch │ CTA
 *   ══════╧═════ net
 *     1   │  2
 *         3
 */
export default function Landing() {
  const wide = useMedia("(min-width: 720px) and (min-aspect-ratio: 1/1)")
  return (
    <div className="page-surface flex min-h-svh flex-col overflow-x-clip text-chalk">
      <Header />
      <main className={cn("flex flex-1 justify-center", wide ? "items-center py-2" : "py-2")}>{wide ? <FullCourt /> : <UprightCourt />}</main>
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
          <Cta className="w-[calc(122*var(--s))] px-[calc(6*var(--s))] py-[calc(13*var(--s))] text-[calc(16*var(--s))]" arrow="inline size-[1em] align-[-0.12em]" />
        </Zone>
        <Steps
          className="contents"
          zone={["col-start-3 row-start-1", "col-start-3 row-start-2", "col-start-4 row-span-2 row-start-1"]}
          size={{ n: "text-[max(14px,calc(10.5*var(--s)))]", title: "text-[calc(20.5*var(--s))]", text: "text-[max(14px,calc(11*var(--s)))]" }}
        />
      </div>
    </Stadium>
  )
}

/** Phones and upright windows: the text grows with the court here too. */
function UprightCourt() {
  const rows = { gridTemplateRows: `${back} ${box} ${box} ${back}` }
  return (
    <Stadium upright>
      <div className="grid size-full grid-cols-2" style={rows}>
        <Zone className="col-span-2">
          <Title className="w-[64%]" />
        </Zone>
        <Zone>
          <Tagline className="text-[max(15px,calc(34*var(--s)))]" />
        </Zone>
        <Zone>
          <Cta className="w-full rounded-[1.5em] max-w-[calc(310*var(--s))] px-1 py-[calc(30*var(--s))] text-[max(15px,calc(34*var(--s)))] leading-[1.15]" arrow="mx-auto mt-[0.35em] block size-[1.25em]" />
        </Zone>
        <Steps className="contents" zone={["", "", "col-span-2"]} size={{ n: "text-[max(14px,calc(28*var(--s)))]", title: "text-[calc(52*var(--s))]", text: "text-[max(14px,calc(28*var(--s)))]" }} />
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
    <h1 className={cn("animate-rise mo-serve", className)} style={{ animationDelay: "200ms" }}>
      <Wordmark className="h-auto w-full" ballClassName="mo-serve-ball" />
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

function Cta({ className, arrow }: { className: string; arrow: string }) {
  const href = useEntryHref()
  return (
    <Link to={href} className={cn("btn btn-chalk group animate-rise", className)} style={{ animationDelay: "500ms" }}>
      <span className="text-balance">
        {t("landing.join")}{" "}
        <ArrowRight className={cn("transition-transform group-hover:translate-x-1", arrow)} strokeWidth={2.75} aria-hidden="true" />
      </span>
    </Link>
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
