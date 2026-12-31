import { useEffect, useRef, useState } from "react"
import { ChevronDown } from "lucide-react"

import { t } from "@/lib/i18n"
import { dynamicTheme, setTheme, SLAMS, themeLabel, THEMES, useTheme, useThemeChoice, type ThemeChoice, type ThemeId } from "@/lib/theme"
import { cn } from "@/lib/utils"

/**
 * Court surface picker (header menu): "dynamic" first (the live Masters 1000's style, else the next Slam's), then the
 * four Grand Slams.
 */
export function SurfacePicker({ className, onPick }: { className?: string; onPick?: () => void }) {
  const current = useThemeChoice()
  const dynamic = dynamicTheme()
  const pick = (c: ThemeChoice) => {
    setTheme(c)
    onPick?.()
  }

  return (
    <div role="radiogroup" aria-label={t("theme.surface")} className={cn("space-y-3", className)}>
      <button
        type="button"
        role="radio"
        aria-checked={current === "dynamic"}
        onClick={() => pick("dynamic")}
        className="group flex w-full items-center gap-3 rounded-xl px-2 py-2 text-left hover:bg-white/10"
      >
        <Swatch id={dynamic} on={current === "dynamic"} />
        <span className="min-w-0">
          <span className={cn("block text-sm", current === "dynamic" ? "font-bold" : "font-medium")}>
            {t("theme.dynamic")} · {themeLabel(dynamic)}
          </span>
          <span className="block text-[14px] leading-snug text-chalk-dim">{t("theme.dynamicHint")}</span>
        </span>
      </button>
      <div role="group" aria-label={t("theme.groupSlam")}>
        <span className="micro-label px-2 pb-1">{t("theme.groupSlam")}</span>
        <div className="grid grid-cols-4 gap-1">
          {SLAMS.map(({ id }) => {
            const on = id === current
            return (
              <button
                key={id}
                type="button"
                role="radio"
                aria-checked={on}
                title={themeLabel(id)}
                onClick={() => pick(id)}
                className="group flex min-w-0 flex-col items-center gap-1.5 rounded-xl px-0.5 py-2 text-center hover:bg-white/10"
              >
                <Swatch id={id} on={on} />
                <span className={cn("text-[14px] leading-tight", on ? "font-bold" : "font-medium")}>
                  {themeLabel(id)}
                </span>
              </button>
            )
          })}
        </div>
      </div>
    </div>
  )
}

function Swatch({ id, on }: { id: ThemeId; on: boolean }) {
  return (
    <span
      className={cn(
        "block shrink-0 rounded-[4px] outline outline-offset-2 transition-[outline-color]",
        on ? "outline-2 outline-chalk" : "outline-1 outline-chalk/40 group-hover:outline-chalk/80",
      )}
    >
      <MiniCourt {...colorsOf(id)} className="h-[30px] w-[52px]" />
    </span>
  )
}

/** Header control: a mini court of the current surface, opening the picker in a popover. */
export function SurfaceMenu() {
  const current = useTheme()
  const [open, setOpen] = useState(false)
  const root = useRef<HTMLDivElement>(null)
  const trigger = useRef<HTMLButtonElement>(null)

  useEffect(() => {
    if (!open) return
    root.current?.querySelector<HTMLElement>('[aria-checked="true"]')?.focus()
    const onDown = (e: PointerEvent) => {
      if (!root.current?.contains(e.target as Node)) setOpen(false)
    }
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== "Escape") return
      setOpen(false)
      trigger.current?.focus()
    }
    document.addEventListener("pointerdown", onDown)
    document.addEventListener("keydown", onKey)
    return () => {
      document.removeEventListener("pointerdown", onDown)
      document.removeEventListener("keydown", onKey)
    }
  }, [open])

  function close() {
    setOpen(false)
    trigger.current?.focus()
  }

  return (
    <div ref={root} className="relative">
      <button
        ref={trigger}
        type="button"
        aria-expanded={open}
        aria-haspopup="true"
        aria-label={t("theme.surfaceCurrent", { name: THEMES.find((x) => x.id === current)!.label })}
        onClick={() => setOpen((o) => !o)}
        className="btn btn-sm"
      >
        <MiniCourt {...colorsOf(current)} className="h-[20px] w-[35px] md:h-6 md:w-[42px]" />
        <ChevronDown className="size-4 max-[480px]:hidden" aria-hidden="true" />
      </button>
      {open && (
        <div
          // Focusable, so a click on a swatch that doesn't take focus (Safari) keeps focus inside instead of closing.
          tabIndex={-1}
          className="absolute top-full right-0 z-50 mt-2 w-[min(20rem,calc(100vw-2rem))]"
          onBlur={(e) => {
            if (!e.currentTarget.contains(e.relatedTarget as Node | null)) setOpen(false)
          }}
        >
          <SurfacePicker onPick={close} className="card max-h-[calc(100svh-5rem)] overflow-y-auto overscroll-contain p-3" />
        </div>
      )}
    </div>
  )
}

const colorsOf = (id: ThemeId) => THEMES.find((x) => x.id === id)!

/** A landscape doubles court, drawn to scale (36 × 18 m, with a 3 m run-off). `tiny`: for 29 × 17 px, with few lines, each on whole pixels. */
export function MiniCourt({ court, outer, stripe, tiny = false, className }: { court: string; outer: string; stripe?: string; tiny?: boolean; className?: string }) {
  if (tiny)
    return (
      <svg viewBox="0 0 29 17" aria-hidden="true" className={cn("block h-[17px] w-[29px] shrink-0 rounded-[3px]", className)}>
        <rect width="29" height="17" fill={outer} />
        <path d="M2.5 2.5h24v12h-24zM8.5 2.5v12M20.5 2.5v12M8.5 8.5h12" fill={court} stroke="#fff" />
        <path d="M14.5 1v15" stroke="#10100c" />
      </svg>
    )
  return (
    <svg viewBox="0 0 42 24" aria-hidden="true" className={cn("block shrink-0", className)}>
      <rect width="42" height="24" fill={outer} />
      <rect x="3" y="3" width="36" height="18" fill={court} />
      {stripe && [7, 15, 23, 31].map((x) => <rect key={x} x={x} y="0" width="4" height="24" fill={stripe} />)}
      <g fill="none" stroke="#fff" strokeWidth="0.8">
        <rect x="3" y="3" width="36" height="18" />
        <path d="M3 5.3h36M3 18.7h36M11.4 5.3v13.4M30.6 5.3v13.4M11.4 12h19.2" />
      </g>
      <path d="M21 1.5v21" stroke="#10100c" strokeWidth="1" />
    </svg>
  )
}
