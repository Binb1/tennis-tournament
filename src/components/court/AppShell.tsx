import { useState, type ComponentProps, type ReactNode } from "react"
import { Link, NavLink } from "react-router-dom"
import { CircleAlert, Eye, EyeOff, ListOrdered, Search, Shield, Trophy, User, Users, type LucideIcon } from "lucide-react"

import { LangSwitch } from "@/components/court/LangSwitch"
import { PixelLoader } from "@/components/pixel/Animations"
import { Logo } from "@/components/court/Logo"
import { SurfaceMenu } from "@/components/court/SurfacePicker"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { cn, smooth } from "@/lib/utils"
import "@/components/pixel/pixel.css"

/** What every page is made of: the look of the iPhone app. The looks themselves are in index.css. */

/** A page: the wash of the court under its grain. On a computer it is a phone column, or `wide="page"` as wide as two columns, or `wide` all the way. */
export function AppShell({ children, bare = false, wide = false }: { children: ReactNode; bare?: boolean; wide?: boolean | "page" }) {
  const { profile } = useAuth()
  const items: [string, string, LucideIcon][] = [
    ["/tournois", t("shell.navTournaments"), Trophy],
    ["/saison", t("shell.navSeason"), ListOrdered],
    ["/ligues", t("shell.navLeagues"), Users],
    ["/profil", t("shell.navProfile"), User],
    ...(profile?.is_admin ? [["/admin", t("shell.navAdmin"), Shield] as [string, string, LucideIcon]] : []),
  ]
  return (
    // --tabbar: height of the phone tab bar, for sticky bars that must sit above it.
    <div
      className={cn(
        "page-surface flex min-h-svh flex-col overflow-x-clip text-chalk",
        !bare && "pb-(--tabbar) [--tabbar:calc(5.25rem+env(safe-area-inset-bottom))] md:[--tabbar:0px]",
      )}
    >
      <SiteHeader>
        {!bare && (
          <nav className="mr-2 hidden gap-4 text-base md:flex lg:gap-6">
            {items.map(([to, label]) => (
              <NavItem key={to} to={to}>
                {label}
              </NavItem>
            ))}
          </nav>
        )}
      </SiteHeader>
      <main className={cn("mx-auto w-full max-w-[600px] flex-1 px-4 pt-5 pb-16 md:pt-8", wide === "page" ? "lg:max-w-[1072px]" : wide && "lg:max-w-[1400px]")}>{children}</main>
      <SiteFooter />
      {!bare && <TabBar items={items} />}
    </div>
  )
}

/** Phone navigation: the same links as the header, on the same wall, in a capsule that floats at thumb height. */
function TabBar({ items }: { items: [string, string, LucideIcon][] }) {
  return (
    <nav
      aria-label={t("shell.navigation")}
      className="fixed inset-x-3 bottom-[calc(0.625rem+env(safe-area-inset-bottom))] z-30 mx-auto grid max-w-[440px] rounded-[2rem] bg-(--wall) p-1 shadow-[0_4px_16px_rgb(0_0_0/0.35)] md:hidden"
      style={{ gridTemplateColumns: `repeat(${items.length}, 1fr)` }}
    >
      {items.map(([to, label, Icon]) => (
        <NavLink
          key={to}
          to={to}
          className={({ isActive }) =>
            cn(
              "relative flex h-14 min-w-0 flex-col items-center justify-center gap-1 rounded-[1.75rem] text-[13px] leading-none [font-stretch:82%] max-[350px]:text-[12px] max-[350px]:[font-stretch:75%]",
              isActive ? "bg-white/16 font-bold" : "font-medium text-white/85",
            )
          }
        >
          <Icon className="size-6" aria-hidden="true" />
          {label}
        </NavLink>
      ))}
    </nav>
  )
}

/** The header of every page: the wall behind the court, and its line. `children` go before the language and the court, `action` after them. */
export function SiteHeader({ children, action }: { children?: ReactNode; action?: ReactNode }) {
  const { session } = useAuth()
  return (
    <header className="wall relative z-20">
      <div className="mx-auto flex max-w-[1400px] items-center justify-between gap-2 px-4 py-1.5 md:py-3">
        <Link to={session ? "/tournois" : "/"} className="flex min-h-11 shrink-0 items-center">
          <Logo className="h-[34px] w-auto min-[430px]:h-10 md:h-12" />
        </Link>
        {/* On a phone everything has to hold on one line, "Iniciar sesión" too. */}
        <div className="flex items-center gap-1.5 min-[430px]:gap-2 max-[430px]:[&_.btn]:px-3 [&_.btn]:rounded-xl">
          {children}
          <LangSwitch />
          <SurfaceMenu />
          {action}
        </div>
      </div>
    </header>
  )
}

export function SiteFooter({ className }: { className?: string }) {
  return (
    <footer className={cn("flex min-h-16 flex-wrap items-center justify-center gap-x-3 border-t border-white/15 py-3 min-[360px]:gap-x-4", className)}>
      <Logo className="h-7 w-auto opacity-60 max-[359px]:h-5" />
      <Link to="/regles" className="text-action text-[14px]">
        {t("shell.rules")}
      </Link>
      <Link to="/points" className="text-action text-[14px]">
        {t("shell.points")}
      </Link>
      <Link to="/sponsoring" className="text-action text-[14px]">
        {t("shell.sponsors")}
      </Link>
      {/* The outlines of some stadiums come from their maps. */}
      <a href="https://www.openstreetmap.org/copyright" className="w-full text-center text-[12px] text-chalk/75 hover:underline">
        © OpenStreetMap contributors
      </a>
    </footer>
  )
}

function NavItem({ to, children }: { to: string; children: ReactNode }) {
  return (
    <NavLink
      to={to}
      className={({ isActive }) =>
        cn(
          "inline-flex min-h-11 items-center transition-colors hover:text-white",
          isActive ? "font-bold" : "font-medium text-white/78",
        )
      }
    >
      {children}
    </NavLink>
  )
}

/** Page title in the face of the logo, with an optional quiet line over it. */
export function PageTitle({ eyebrow, children, aside }: { eyebrow?: ReactNode; children: ReactNode; aside?: ReactNode }) {
  return (
    <div className="mb-6">
      {eyebrow && <span className="micro-label mb-1.5">{eyebrow}</span>}
      <div className="flex items-end justify-between gap-4">
        <h1 className="min-w-0 font-display text-[2.5rem] [overflow-wrap:anywhere] leading-none text-balance md:text-[3.25rem]">{children}</h1>
        {aside}
      </div>
    </div>
  )
}

/** The name of a player or of a league, big in the middle of the page, over `children`: what goes with it. */
export function CenteredTitle({ title, children }: { title: string; children?: ReactNode }) {
  return (
    <div className="mb-8 text-center lg:mb-10">
      <h1 className="type-title [overflow-wrap:anywhere] text-balance [--size:3rem] lg:[--size:4.25rem]">{title}</h1>
      {children && <div className="type-text mt-3 text-chalk/85">{children}</div>}
    </div>
  )
}

/** Nothing here yet: a sentence, and what to do about it. */
export function Empty({ children }: { children: ReactNode }) {
  return <div className="card card-off px-5 py-8 text-center text-balance">{children}</div>
}

/** A card. Give it the padding. */
export function Box({ className, ...props }: ComponentProps<"div">) {
  return <div className={cn("card", className)} {...props} />
}

/* Links can have the looks of the buttons and fields too: btn, tab, capsule, field (index.css). */

/** The main action, only one in a view: a ball yellow pill. */
export function ChalkButton({ className, ...props }: ComponentProps<"button">) {
  return <button className={cn("btn btn-chalk", className)} {...props} />
}

/** Any other action: a quiet pill. */
export function TintButton({ className, ...props }: ComponentProps<"button">) {
  return <button className={cn("btn", className)} {...props} />
}

/** One choice of a list (rounds, seasons, leagues), as plain words; put them in a `tabs` line. Pass aria-pressed, or role="radio" and aria-checked. */
export function ChipButton({ className, ...props }: ComponentProps<"button">) {
  return <button className={cn("tab", className)} {...props} />
}

/** One choice out of a few, as plain words, always all visible. */
export function TextTabs<T extends string>({
  label,
  value,
  onChange,
  options,
  className,
}: {
  label: string
  value: T
  onChange: (v: T) => void
  options: [T, string][]
  className?: string
}) {
  return (
    <div role="radiogroup" aria-label={label} className={cn("tabs", className)}>
      {options.map(([key, text]) => (
        <button key={key} type="button" role="radio" aria-checked={value === key} onClick={() => onChange(key)} className="tab">
          {text}
        </button>
      ))}
    </div>
  )
}

export function Field({ label, hint, className, ...props }: ComponentProps<"input"> & { label: string; hint?: string }) {
  return (
    <label className="block">
      <span className="micro-label mb-2">{label}</span>
      <input className={cn("field", className)} {...props} />
      {hint && <span className="mt-1.5 block text-sm text-chalk/75">{hint}</span>}
    </label>
  )
}

/** Password input with a show/hide toggle, same look as Field. */
export function PasswordField({ label, hint, ...props }: Omit<ComponentProps<"input">, "type"> & { label: string; hint?: string }) {
  const [visible, setVisible] = useState(false)
  return (
    <div>
      <label className="block">
        <span className="micro-label mb-2">{label}</span>
        <span className="relative block">
          <input type={visible ? "text" : "password"} className="field pr-12" {...props} />
          <button
            type="button"
            onClick={() => setVisible((v) => !v)}
            aria-label={visible ? t("shell.hidePassword") : t("shell.showPassword")}
            aria-pressed={visible}
            className="absolute inset-y-0 right-0 inline-flex w-12 items-center justify-center rounded-lg text-white/80 hover:text-white"
          >
            {visible ? <EyeOff className="size-5" /> : <Eye className="size-5" />}
          </button>
        </span>
      </label>
      {hint && <span className="mt-1.5 block text-sm text-chalk/75">{hint}</span>}
    </div>
  )
}

export function SearchInput({ value, onChange, placeholder }: { value: string; onChange: (v: string) => void; placeholder: string }) {
  return (
    <label className="relative block">
      <span className="sr-only">{placeholder}</span>
      <Search className="pointer-events-none absolute top-1/2 left-4 size-5 -translate-y-1/2" />
      <input type="search" value={value} onChange={(e) => onChange(e.target.value)} placeholder={placeholder} className="field pl-12 [&::-webkit-search-cancel-button]:invert" />
    </label>
  )
}

/** DOM id of my row in a ranking, for FindMe. */
export const ME_ROW = "me-row"

/** Scrolls to my row in a ranking. `onFind` clears the search first, so the row is there. */
export function FindMe({ onFind }: { onFind: () => void }) {
  function find() {
    onFind()
    requestAnimationFrame(() => document.getElementById(ME_ROW)?.scrollIntoView({ behavior: smooth(), block: "center" }))
  }
  return (
    <TintButton onClick={find} className="shrink-0">
      {t("shell.findMe")}
    </TintButton>
  )
}

export function Loading({ label = t("shell.loading") }: { label?: string }) {
  return <PixelLoader label={label} />
}

/** A note, on a darker ground. `todo`: something to do or a warning, darker still, with an icon and bold text. */
export function Note({ todo = false, className, children, ...props }: ComponentProps<"div"> & { todo?: boolean }) {
  if (!todo) return <div className={cn("corner-16 bg-black/20 px-4 py-3 text-[15px]", className)} {...props}>{children}</div>
  return (
    <div className={cn("corner-16 flex gap-2.5 bg-black/45 px-4 py-3 text-[15px] font-semibold", className)} {...props}>
      <CircleAlert className="size-5 shrink-0" strokeWidth={2.5} aria-hidden="true" />
      <div className="min-w-0 flex-1">{children}</div>
    </div>
  )
}

/** Inline error (RPC messages: pass them through lib/i18n dbError). */
export function ErrorBox({ message, onRetry }: { message: string; onRetry?: () => void }) {
  return (
    <Note todo role="alert">
      <div className="flex items-start justify-between gap-3">
        <span>{message}</span>
        {onRetry && (
          <button onClick={onRetry} className="text-action -my-3 shrink-0">
            {t("shell.retry")}
          </button>
        )}
      </div>
    </Note>
  )
}

/** A status, in a small dark capsule. */
export function Tag({ tone, children }: { tone: "alive" | "out" | "win" | "neutral" | "alert"; children: ReactNode }) {
  return (
    <span
      className={cn(
        "capsule",
        tone === "alive" && "bg-canvas",
        tone === "out" && "text-chalk-dim",
        tone === "win" && "bg-white text-ink",
        tone === "alert" && "bg-ball text-ink",
      )}
    >
      {children}
    </span>
  )
}

/**
 * A tennis player's result in one round: Qualifié / Éliminé / À jouer.
 * Passive label (dot + text), so it never looks like a button.
 */
export function ResultTag({ result }: { result: "won" | "lost" | null | undefined }) {
  return (
    <span
      className={cn(
        "inline-flex shrink-0 items-center gap-1.5 text-[14px] font-semibold whitespace-nowrap",
        result === "lost" && "text-chalk-dim",
      )}
    >
      <span
        aria-hidden="true"
        className={cn(
          "size-2 rounded-full",
          result === "won" && "bg-white",
          result === "lost" && "bg-black/60",
          !result && "border border-chalk/80",
        )}
      />
      {result === "won" ? t("shell.resultWon") : result === "lost" ? t("shell.resultLost") : t("shell.resultPending")}
    </span>
  )
}
