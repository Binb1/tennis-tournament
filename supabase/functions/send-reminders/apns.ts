// One push to one phone, through Apple (APNs). Nothing here logs a token or the key.

const KEY_ID = "4BP76G8638"
const TEAM_ID = "LRH789K7HF"
const TOPIC = "com.tennisdraft.moqa.studio"
const HOST = { production: "api.push.apple.com", sandbox: "api.sandbox.push.apple.com" }

/** Apple's reasons that mean "this token will never work again". Any other failure is not the phone's. */
const DEAD = ["BadDeviceToken", "Unregistered", "DeviceTokenNotForTopic"]

export type Device = { token: string; environment: keyof typeof HOST; language: string; time_zone: string }
export type Push = { payload: unknown; collapseId: string; expiration: Date }

const base64url = (data: string | ArrayBuffer) =>
  btoa(typeof data === "string" ? data : String.fromCharCode(...new Uint8Array(data)))
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "")

/** The token that signs our requests, from the text of the .p8 file (its line breaks may be lost, or written "\n"). */
export async function providerToken(p8: string, now = Date.now()): Promise<string> {
  const body = p8.replace(/-----[^-]+-----/g, "").replace(/\\n|\s/g, "")
  const der = Uint8Array.from(atob(body), (c) => c.charCodeAt(0))
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"])
  const claims = [{ alg: "ES256", kid: KEY_ID }, { iss: TEAM_ID, iat: Math.floor(now / 1000) }]
  const text = claims.map((c) => base64url(JSON.stringify(c))).join(".")
  const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(text))
  return `${text}.${base64url(signature)}`
}

/** "sent", "dead" (forget this token), or why it failed. Never throws. */
export async function send(device: Device, push: Push, auth: string): Promise<{ result: "sent" | "dead" | "failed"; reason?: string }> {
  try {
    const res = await fetch(`https://${HOST[device.environment]}/3/device/${device.token}`, {
      method: "POST",
      headers: {
        authorization: `bearer ${auth}`,
        "apns-topic": TOPIC,
        "apns-push-type": "alert",
        "apns-priority": "10",
        "apns-expiration": String(Math.floor(push.expiration.getTime() / 1000)),
        "apns-collapse-id": push.collapseId,
      },
      body: JSON.stringify(push.payload),
      signal: AbortSignal.timeout(10_000),
    })
    if (res.ok) return { result: "sent" }
    const reason = (await res.json().catch(() => null))?.reason ?? `HTTP ${res.status}`
    return { result: DEAD.includes(reason) ? "dead" : "failed", reason }
  } catch (e) {
    // Only the kind of error: its message can hold the address, and so the token.
    return { result: "failed", reason: e instanceof Error ? e.name : "network" }
  }
}
