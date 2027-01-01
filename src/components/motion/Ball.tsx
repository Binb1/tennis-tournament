import { cn } from "@/lib/utils"
import "@/components/motion/motion.css"

/** The ball of the logo, with its seam. It turns, its shade stays. Size it with a width. `print`: what is printed on it, between the seams. */
export function Ball({ print, className }: { print?: string; className?: string }) {
  return (
    <span aria-hidden="true" className={cn("mo-ball", className)}>
      <svg viewBox="0 0 40 40">
        <path d="M6 4.5Q18 20 6 35.5M34 4.5Q22 20 34 35.5" transform={print ? undefined : "rotate(32 20 20)"} />
        {print && (
          <text x="20" y="29" textAnchor="middle">
            {print}
          </text>
        )}
      </svg>
    </span>
  )
}

/** A ball that bounces on the ground with its shadow. Its size and its bounce: --size, --high, --beat. */
export function BouncingBall() {
  return (
    <span aria-hidden="true" className="mo-stand">
      <span className="mo-shadow" />
      <Ball className="mo-bounce" />
    </span>
  )
}
