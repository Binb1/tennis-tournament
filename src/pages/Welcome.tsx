import { useState, type FormEvent } from "react"
import { useNavigate } from "react-router-dom"
import { ArrowRight } from "lucide-react"

import { AppShell, Box, ChalkButton, ErrorBox, Field, PageTitle } from "@/components/court/AppShell"
import { track } from "@/lib/analytics"
import { useAuth } from "@/lib/auth"
import { t, getLang } from "@/lib/i18n"
import { homePath } from "@/lib/leagues"
import { supabase } from "@/lib/supabase"
import { HandleField, parseSocials } from "@/components/court/Socials"

export default function Welcome() {
  const { session, refreshProfile } = useAuth()
  const navigate = useNavigate()
  const [form, setForm] = useState({ username: "", ranking: "", region: "", city: "", country: getLang() === "fr" ? "France" : "", x: "", instagram: "" })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const set = (k: keyof typeof form) => (e: { target: { value: string } }) => setForm({ ...form, [k]: e.target.value })

  async function submit(e: FormEvent) {
    e.preventDefault()
    if (!session) return
    const username = form.username.trim()
    if (username.length < 3 || username.length > 30) {
      setError(t("welcome.usernameLength"))
      return
    }
    const socials = parseSocials(form)
    if (!socials.ok) {
      setError(socials.error)
      return
    }
    setSaving(true)
    setError(null)
    const id = session.user.id
    // Handles are only sent when filled (new rows default to null).
    const handles = Object.fromEntries(Object.entries(socials.value).filter(([, v]) => v))
    const { error: e1 } = await supabase.from("profiles").upsert({ id, username, ...handles })
    if (e1) {
      setSaving(false)
      setError(e1.code === "23505" ? t("welcome.usernameTaken") : e1.message)
      return
    }
    const { error: e2 } = await supabase.from("profiles_private").upsert({
      id,
      email: session.user.email,
      ranking: form.ranking.trim() || null,
      region: form.region.trim() || null,
      city: form.city.trim() || null,
      // Required column: French players default to France, others may leave it empty.
      country: form.country.trim() || (getLang() === "fr" ? "France" : ""),
    })
    if (e2) {
      setSaving(false)
      setError(e2.message)
      return
    }
    track("signed_up", {})
    await refreshProfile()
    navigate(homePath(), { replace: true })
  }

  return (
    <AppShell bare wide="page">
      <div className="grid gap-x-16 lg:grid-cols-[5fr_6fr] lg:items-start lg:pt-10">
        <PageTitle eyebrow={t("welcome.eyebrow")}>{t("welcome.title")}</PageTitle>
        <form onSubmit={submit} className="space-y-5">
          <Box className="space-y-5 p-4 py-5 lg:p-8">
            <Field
              label={t("welcome.username")}
              required
              minLength={3}
              maxLength={30}
              autoComplete="username"
              value={form.username}
              onChange={set("username")}
              hint={t("welcome.usernameHint")}
            />
            <div className="grid gap-4 min-[400px]:grid-cols-2">
              <HandleField label="X (Twitter)" placeholder={t("welcome.optional")} value={form.x} onChange={set("x")} />
              <HandleField label="Instagram" placeholder={t("welcome.optional")} value={form.instagram} onChange={set("instagram")} />
            </div>
            <p className="type-text -mt-2 text-chalk/75">{t("welcome.socialsHint")}</p>
          </Box>
          <Box className="p-4 py-5 lg:p-8">
            <p className="type-text mb-5 text-chalk/85">{t("welcome.privateNote")}</p>
            <div className="space-y-5">
              <Field label={t("welcome.ranking")} placeholder={t("welcome.rankingPlaceholder")} value={form.ranking} onChange={set("ranking")} />
              <div className="grid grid-cols-2 gap-4">
                <Field label={t("welcome.region")} value={form.region} onChange={set("region")} />
                <Field label={t("welcome.city")} autoComplete="address-level2" value={form.city} onChange={set("city")} />
              </div>
              <Field label={t("welcome.country")} autoComplete="country-name" value={form.country} onChange={set("country")} />
            </div>
          </Box>
          {error && <ErrorBox message={error} />}
          <ChalkButton type="submit" disabled={saving} className="w-full">
            {saving ? t("welcome.saving") : t("welcome.submit")}
            <ArrowRight className="size-5" />
          </ChalkButton>
        </form>
      </div>
    </AppShell>
  )
}
