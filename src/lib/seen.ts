/**
 * Per-device memory for one-shot moments (a result animation, last seen rank).
 * localStorage can be missing or throw (private mode): then everything counts as never seen, and nothing breaks.
 */
export function readSeen(key: string): string | null {
  try {
    return localStorage.getItem(`tb:${key}`)
  } catch {
    return null
  }
}

export function writeSeen(key: string, value = "1") {
  try {
    localStorage.setItem(`tb:${key}`, value)
  } catch {
    // ignore
  }
}
