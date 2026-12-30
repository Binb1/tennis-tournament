import { X } from "lucide-react"
import { useEffect, useRef, type CSSProperties, type PointerEvent, type ReactNode } from "react"

import { TEXT } from "@/components/season/texts"
import { cn } from "@/lib/utils"

/** The history is closed to a page inside some frames: the page works without it. */
function pushHistory() {
  try {
    history.pushState({ ...history.state, sheet: true }, "")
  } catch {
    /* no history here */
  }
}

/**
 * A sheet of glass over the page: a dialog, from the bottom on a phone. Escape, the Back button, a tap beside it or a pull
 * down close it. `object`: what lies over its top edge.
 */
export function Sheet({ open, onClose, className, style, object, children }: {
  open: boolean
  onClose: () => void
  className?: string
  style?: CSSProperties
  object?: ReactNode
  children: ReactNode
}) {
  const dialog = useRef<HTMLDialogElement>(null)
  // While it comes or goes, taps do not count: they were meant for what was there before.
  const settled = useRef(0)

  useEffect(() => {
    const el = dialog.current!
    if (open === el.open) return
    if (open) {
      el.showModal()
      settled.current = performance.now() + 400
      // After a reload, the entry of the sheet that was open is still there: it serves again.
      if (!history.state?.sheet) pushHistory()
    } else {
      el.close()
      settled.current = performance.now() + 350
      if (history.state?.sheet) history.back()
    }
  }, [open])

  useEffect(() => {
    const onBack = () => !history.state?.sheet && onClose()
    addEventListener("popstate", onBack)
    return () => removeEventListener("popstate", onBack)
  }, [onClose])

  function pull(down: PointerEvent<HTMLDivElement>) {
    const el = dialog.current!
    const handle = down.currentTarget
    let by = 0
    handle.setPointerCapture(down.pointerId)
    el.style.transition = "none"
    handle.onpointermove = (move) => {
      by = Math.max(0, move.clientY - down.clientY)
      el.style.translate = `0 ${by}px`
    }
    handle.onpointerup = handle.onpointercancel = () => {
      handle.onpointermove = null
      el.style.transition = el.style.translate = ""
      if (by > 90) onClose()
    }
  }

  return (
    <dialog
      ref={dialog}
      aria-labelledby="sheet-title"
      className={cn("sheet glass-see corner-22 fixed! max-md:rounded-b-none", className)}
      style={style}
      onCancel={(e) => {
        e.preventDefault()
        onClose()
      }}
      onClickCapture={(e) => {
        if (e.detail && performance.now() < settled.current) e.stopPropagation()
        else if (e.target === dialog.current) onClose()
      }}
    >
      <div className="max-h-[calc(100dvh-6rem)] overflow-y-auto overscroll-contain p-5 pb-[calc(1.25rem+env(safe-area-inset-bottom))] md:p-7">{children}</div>
      {object}
      <div className="absolute inset-x-0 top-0 h-[56px] touch-none md:hidden" onPointerDown={pull} />
      <button className="absolute top-3 right-3 z-2 grid size-11 place-items-center rounded-full bg-chalk/15 hover:bg-chalk/25" onClick={onClose} aria-label={TEXT.close}>
        <X className="size-5" strokeWidth={2.5} aria-hidden="true" />
      </button>
    </dialog>
  )
}
