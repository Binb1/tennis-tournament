// Edge Function send-reminders: sends the notifications that are due to the iPhones (migration 0026 decides who, what and when).
// Called by pg_cron every 10 minutes, only when something is due (header x-cron-secret).
// A notification is claimed in the database before it is sent. If Apple takes it for none of the player's phones, the claim
// is given back and the next run tries again, as long as it is due. Failures go to PostHog, then Slack (sync-results/alerts.ts).
// Secrets (Edge Function secrets): CRON_SECRET, APNS_KEY (the whole text of the .p8 file).
// Deploy with --no-verify-jwt: cron sends no user token.
import { createClient } from "npm:@supabase/supabase-js@2"
import { capture } from "../sync-results/alerts.ts"
import { type Device, providerToken, send } from "./apns.ts"
import { type Notice, payload } from "./message.ts"

type Claimed = Notice & { user_id: string; devices: Device[] | null }

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } })

/** Apple refuses a token renewed more than once every 20 minutes, or older than an hour. */
let auth = { token: "", at: 0 }

// deno-lint-ignore no-explicit-any
async function sendNotifications(db: any) {
  // Before claiming anything: without a good key nothing can be sent.
  if (Date.now() - auth.at > 50 * 60_000) {
    const key = Deno.env.get("APNS_KEY")
    if (!key) throw new Error("secret APNS_KEY missing")
    auth = { token: await providerToken(key), at: Date.now() }
  }

  const { data, error } = await db.rpc("claim_notifications")
  if (error) throw new Error(error.message)
  // One message per player and kind. A pick reminder goes alone, and so does a tournament won.
  const messages = Map.groupBy(data as Claimed[], (n) => `${n.user_id} ${n.kind === "pick" || n.outcome === "title" ? n.round_id : n.kind}`)
  const reasons = new Set<string>()
  let sent = 0
  let failed = 0
  await Promise.all([...messages.values()].map(async (notices) => {
    const { user_id, kind, devices } = notices[0]
    const rounds = notices.map((n) => n.round_id).sort()
    const collapseId = kind === "pick" ? rounds[0] : `${kind}-${rounds[0]}`
    // Of no use once the first round locks; a result, half a day later.
    const expiration = new Date(kind === "result" ? Date.now() + 12 * 3600_000 : Math.min(...notices.map((n) => Date.parse(n.locks_at))))
    const results = await Promise.all((devices ?? []).map(async (device) => {
      const { result, reason } = await send(device, { payload: payload(notices, device), collapseId, expiration }, auth.token)
      if (result === "dead") await db.from("push_devices").delete().eq("token", device.token)
      if (result === "failed") reasons.add(reason!)
      return result
    }))
    if (results.includes("sent")) return sent++
    if (results.includes("failed")) failed++
    await db.from("push_reminders").delete().eq("user_id", user_id).eq("kind", kind).in("round_id", rounds)
  }))
  return { sent, failed, reasons: [...reasons] }
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("CRON_SECRET")
  if (!secret || req.headers.get("x-cron-secret") !== secret) return json({ error: "Non autorisé" }, 401)
  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!)
  try {
    const res = await sendNotifications(db)
    if (res.failed) {
      const problem = `⚠️ Notifications: ${res.failed} not sent (${res.reasons.join(", ")}), ${res.sent} sent. Trying again every 10 min.`
      await capture([{ kind: "reminders_failed", problem }], null)
    }
    return json(res)
  } catch (e) {
    const error = e instanceof Error ? e.message : String(e)
    await capture([{ kind: "reminders_failed", problem: `🚨 send-reminders crashed: ${error.slice(0, 200)}` }], null)
    return json({ error }, 500)
  }
})
