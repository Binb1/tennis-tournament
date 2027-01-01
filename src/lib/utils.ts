import { clsx, type ClassValue } from "clsx"
import { twMerge } from "tailwind-merge"

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs))
}

/** Is less movement asked for on this device? */
export const lessMotion = () => matchMedia("(prefers-reduced-motion: reduce)").matches

/** How to scroll by code: at once when less movement is asked for. */
export const smooth = (): ScrollBehavior => (lessMotion() ? "instant" : "smooth")
