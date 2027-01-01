import { cn } from "@/lib/utils"
import "@/components/motion/motion.css"

/** A tennis ball in the light: the felt and its seam can turn, the light stays. Size it with a width. `print`: what is printed on it. */
export function Ball({ print, className }: { print?: string; className?: string }) {
  return (
    <span aria-hidden="true" className={cn("mo-ball", className)}>
      <svg viewBox="0 0 40 40">
        <path d="M1.1 13.4C1.7 12.8 3.1 11 4.8 9.7C6.4 8.4 9.1 6.9 11.3 5.6C13.5 4.2 16.1 2.7 18.1 1.8C20.1 .9 22.3 .5 23.2 .3M39.2 25.7C38.3 24.8 36.9 20.8 33.9 20.1C30.8 19.4 24.2 19.7 20.9 21.6C17.5 23.6 14.7 28.8 13.8 31.8C12.9 34.8 15.2 38.2 15.5 39.5" />
        {print && (
          <text x="20" y="29.5" textAnchor="middle">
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
