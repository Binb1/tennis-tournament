import { useState, type ComponentProps, type ReactNode } from "react"
import { Link, NavLink } from "react-router-dom"
import { CircleAlert, Eye, EyeOff, ListOrdered, Search, Shield, Trophy, User, Users, type LucideIcon } from "lucide-react"

import { LangSwitch } from "@/components/court/LangSwitch"
import { PixelLoader } from "@/components/pixel/Animations"
import { Logo } from "@/components/court/Logo"
import { SurfaceMenu } from "@/components/court/SurfacePicker"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { cn } from "@/lib/utils"
import "@/components/pixel/pixel.css"

/**
 * Clay-court building blocks for the app screens.
 * Structure is drawn with chalk lines; the net separates the header from the play area.
 */

/** `wide`: desktop pages that need more than the phone column (the picks planner and its draw). `grain`: the court has the grain of the app. */
export function AppShell({ children, bare = false, wide = false, grain = false }: { children: ReactNode; bare?: boolean; wide?: boolean; grain?: boolean }) {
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
        grain && "page-grain",
        !bare && "pb-(--tabbar) [--tabbar:calc(3.5rem+env(safe-area-inset-bottom))] md:[--tabbar:0px]",
      )}
    >
      <SiteHeader>
        {!bare && (
          <nav className="mr-2 hidden gap-4 text-sm font-medium md:flex lg:gap-5">
            {items.map(([to, label]) => (
              <NavItem key={to} to={to}>
                {label}
              </NavItem>
            ))}
          </nav>
        )}
      </SiteHeader>
      <main className={cn("mx-auto w-full max-w-[600px] flex-1 px-4 pt-5 pb-16 md:pt-8", wide && "lg:max-w-[1400px]")}>{children}</main>
      <SiteFooter />
      {!bare && <TabBar items={items} />}
    </div>
  )
}

/** Phone navigation: the same links as the header, at thumb height. */
function TabBar({ items }: { items: [string, string, LucideIcon][] }) {
  return (
    <nav
      aria-label={t("shell.navigation")}
      className="wall fixed inset-x-0 bottom-0 z-30 grid border-t-2 border-chalk/90 pb-[env(safe-area-inset-bottom)] md:hidden"
      style={{ gridTemplateColumns: `repeat(${items.length}, 1fr)` }}
    >
      {items.map(([to, label, Icon]) => (
        <NavLink
          key={to}
          to={to}
          className={({ isActive }) =>
            cn(
              "flex h-14 flex-col items-center justify-center gap-1 text-[11px] font-bold tracking-[0.1em] uppercase [font-stretch:85%]",
              isActive ? "text-chalk" : "text-chalk/80",
            )
          }
        >
          {({ isActive }) => (
            <>
              <Icon className="size-5" strokeWidth={isActive ? 2.5 : 2} aria-hidden="true" />
              <span className={cn("border-b-2 pb-px", isActive ? "border-chalk" : "border-transparent")}>{label}</span>
            </>
          )}
        </NavLink>
      ))}
    </nav>
  )
}

/**
 * The backdrop wall behind the baseline: the header on every page,
 * then a thin band in the tournament colours. The net of the logo takes the colour of the court.
 * `children` go before the language and the court, `action` after them.
 */
export function SiteHeader({ children, action }: { children?: ReactNode; action?: ReactNode }) {
  const { session } = useAuth()
  return (
    <header className="relative z-20">
      <div className="wall">
        <div className="mx-auto flex max-w-[1400px] items-center justify-between gap-2 px-4 py-1.5 md:py-4">
          <Link to={session ? "/tournois" : "/"} className="flex min-h-11 shrink-0 items-center">
            <Logo className="h-[34px] w-auto min-[430px]:h-10 md:h-12" />
          </Link>
          {/* On a phone everything has to hold on one line, "Iniciar sesión" too. */}
          <div className="flex items-center gap-1.5 min-[430px]:gap-2 max-[430px]:[&_.btn]:px-2.5 max-[430px]:[&_.btn]:text-base">
            {children}
            <LangSwitch />
            <SurfaceMenu />
            {action}
          </div>
        </div>
      </div>
      <div aria-hidden="true" className="wall-band" />
    </header>
  )
}

/** The stadium's far wall, mirrored at the bottom: the tournament band, then the wall. */
export function SiteFooter({ className }: { className?: string }) {
  return (
    <footer className={cn("relative z-10", className)}>
      <div aria-hidden="true" className="wall-band rotate-180" />
      <div className="wall flex h-16 items-center justify-center gap-3 min-[360px]:gap-4">
        <Logo className="h-7 w-auto opacity-60" />
        <Link to="/regles" className="text-action text-xs">
          {t("shell.rules")}
        </Link>
        <Link to="/points" className="text-action text-xs">
          {t("shell.points")}
        </Link>
        <Link to="/sponsoring" className="text-action text-xs">
          {t("shell.sponsors")}
        </Link>
      </div>
    </footer>
  )
}

function NavItem({ to, children }: { to: string; children: ReactNode }) {
  return (
    <NavLink
      to={to}
      className={({ isActive }) =>
        cn(
          "inline-flex min-h-11 items-center underline-offset-[6px] transition-colors hover:underline",
          isActive ? "underline decoration-chalk decoration-2" : "decoration-chalk/40",
        )
      }
    >
      {children}
    </NavLink>
  )
}

/** Page title in the display face, with an optional eyebrow, then the net. */
export function PageTitle({ eyebrow, children, aside }: { eyebrow?: ReactNode; children: ReactNode; aside?: ReactNode }) {
  return (
    <div className="mb-6">
      {eyebrow && <span className="micro-label mb-2">{eyebrow}</span>}
      <div className="flex items-end justify-between gap-4">
        <h1 className="chalk-text min-w-0 font-display text-[2.25rem] [overflow-wrap:anywhere] leading-[1.05] text-balance md:text-5xl">{children}</h1>
        {aside}
      </div>
      <Net className="mt-5" />
    </div>
  )
}

/** The net: chalk tape over a dark mesh band, a post at each end. The key separator. */
export function Net({ className }: { className?: string }) {
  return (
    <div aria-hidden="true" className={cn("relative h-[12px]", className)}>
      <span className="absolute inset-x-0 top-full h-2.5 bg-linear-to-b from-ink/25 to-transparent" />
      <span className="net-mesh absolute inset-0" />
      <span className="absolute inset-x-0 top-0 h-[3px] bg-chalk net-tape" />
      <span className="absolute -top-1 -bottom-1 left-0 w-[4px] rounded-[1px] bg-ink" />
      <span className="absolute -top-1 -bottom-1 right-0 w-[4px] rounded-[1px] bg-ink" />
    </div>
  )
}

/** A court box: chalk-outlined rectangle. */
export function Box({ className, ...props }: ComponentProps<"div">) {
  return <div className={cn("rounded-lg border-2 border-chalk/90", className)} {...props} />
}

/* The looks of the buttons and fields are in index.css (btn, tray, field), links can use them too. */

/** Main action: solid cream. */
export function ChalkButton({ className, ...props }: ComponentProps<"button">) {
  return <button className={cn("btn btn-chalk", className)} {...props} />
}

/** Second action: a tint of the court. */
export function TintButton({ className, ...props }: ComponentProps<"button">) {
  return <button className={cn("btn", className)} {...props} />
}

/** A filter, or one choice of a list (rounds, seasons, leagues). Pass aria-pressed, or role="radio" and aria-checked. */
export function ChipButton({ className, ...props }: ComponentProps<"button">) {
  return <button className={cn("btn btn-sm", className)} {...props} />
}

/** One choice out of a few, always all visible. */
export function Segmented<T extends string>({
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
    <div role="radiogroup" aria-label={label} className={cn("tray", className)}>
      {options.map(([key, text]) => (
        <button key={key} type="button" role="radio" aria-checked={value === key} onClick={() => onChange(key)} className="btn tray-btn">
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
      {hint && <span className="mt-1.5 block text-xs text-chalk/75">{hint}</span>}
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
            className="absolute inset-y-0 right-0 inline-flex w-12 items-center justify-center rounded-lg text-chalk/80 hover:text-chalk"
          >
            {visible ? <EyeOff className="size-5" /> : <Eye className="size-5" />}
          </button>
        </span>
      </label>
      {hint && <span className="mt-1.5 block text-xs text-chalk/75">{hint}</span>}
    </div>
  )
}

export function SearchInput({ value, onChange, placeholder }: { value: string; onChange: (v: string) => void; placeholder: string }) {
  return (
    <label className="relative block">
      <span className="sr-only">{placeholder}</span>
      <Search className="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-chalk/70" />
      <input type="search" value={value} onChange={(e) => onChange(e.target.value)} placeholder={placeholder} className="field pl-9" />
    </label>
  )
}

/** DOM id of my row in a ranking, for FindMe. */
export const ME_ROW = "me-row"

/** Scrolls to my row in a ranking. `onFind` clears the search first, so the row is there. */
export function FindMe({ onFind }: { onFind: () => void }) {
  function find() {
    onFind()
    requestAnimationFrame(() => document.getElementById(ME_ROW)?.scrollIntoView({ behavior: "smooth", block: "center" }))
  }
  return (
    <TintButton onClick={find} className="shrink-0 px-4">
      {t("shell.findMe")}
    </TintButton>
  )
}

export function Loading({ label = t("shell.loading") }: { label?: string }) {
  return <PixelLoader label={label} />
}

/** A note in a filled box. `todo`: something to do or a warning, darker, with an icon and bold text. */
export function Note({ todo = false, className, children, ...props }: ComponentProps<"div"> & { todo?: boolean }) {
  if (!todo) return <div className={cn("rounded-lg bg-brick/40 px-4 py-3 text-sm", className)} {...props}>{children}</div>
  return (
    <div className={cn("flex gap-2.5 rounded-lg bg-ink/85 px-4 py-3 text-sm font-semibold", className)} {...props}>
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

/** Status tag. */
export function Tag({ tone, children }: { tone: "alive" | "out" | "win" | "neutral" | "alert"; children: ReactNode }) {
  return (
    <span
      className={cn(
        "inline-flex items-center rounded-sm px-2 py-0.5 text-[11px] font-bold tracking-[0.12em] whitespace-nowrap uppercase [font-stretch:85%]",
        tone === "alive" && "bg-canvas text-chalk",
        tone === "out" && "bg-brick text-chalk-dim",
        tone === "win" && "bg-ball text-ink",
        tone === "neutral" && "border border-chalk/80 text-chalk",
        tone === "alert" && "bg-ink text-ball",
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
        "inline-flex shrink-0 items-center gap-1.5 text-[10px] font-bold tracking-[0.1em] whitespace-nowrap uppercase [font-stretch:85%]",
        result === "lost" ? "text-chalk/70" : "text-chalk/90",
      )}
    >
      <span
        aria-hidden="true"
        className={cn(
          "size-2 rounded-full",
          result === "won" && "bg-ball",
          result === "lost" && "bg-ink/70",
          !result && "border border-chalk/80",
        )}
      />
      {result === "won" ? t("shell.resultWon") : result === "lost" ? t("shell.resultLost") : t("shell.resultPending")}
    </span>
  )
}
