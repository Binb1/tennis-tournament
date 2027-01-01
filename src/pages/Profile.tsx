import { Check } from "lucide-react"
import { useState, type FormEvent } from "react"
import { Link, useNavigate } from "react-router-dom"

import { AppShell, Box, CenteredTitle, ChalkButton, ErrorBox, Loading, TextTabs, TintButton } from "@/components/court/AppShell"
import { Block } from "@/components/season/Parts"
import { MostPicked, Numbers, placesOf, Stadiums, stillIn } from "@/components/season/Person"
import { currentSeason } from "@/components/season/season"
import { stopsOf, useTour, type Stop } from "@/components/season/tour"
import { useAuth } from "@/lib/auth"
import { dbError, t } from "@/lib/i18n"
import { isPreSeason, rankSeason } from "@/lib/season"
import { displayName, supabase } from "@/lib/supabase"
import { useNow } from "@/lib/time"
import { cn } from "@/lib/utils"
import { HandleField, SocialLinks, parseSocials } from "@/components/court/Socials"

/** Public X / Instagram handles: shown as links, editable in place. */
function SocialsEditor() {
  const { session, profile, refreshProfile } = useAuth()
  const [editing, setEditing] = useState(false)
  const [form, setForm] = useState({ x: "", instagram: "" })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const hasAny = !!(profile?.x_handle || profile?.instagram_handle)

  function open() {
    setForm({ x: profile?.x_handle ?? "", instagram: profile?.instagram_handle ?? "" })
    setError(null)
    setEditing(true)
  }

  async function save(e: FormEvent) {
    e.preventDefault()
    if (!session) return
    const parsed = parseSocials(form)
    if (!parsed.ok) return setError(parsed.error)
    setSaving(true)
    setError(null)
    const { error } = await supabase.from("profiles").update(parsed.value).eq("id", session.user.id)
    if (error) {
      setSaving(false)
      return setError(error.message)
    }
    await refreshProfile()
    setSaving(false)
    setEditing(false)
  }

  if (!editing)
    return (
      <div className="flex flex-wrap items-center justify-center gap-x-5">
        <SocialLinks p={profile} />
        <button onClick={open} className="text-action">
          {hasAny ? t("profile.editSocials") : t("profile.addSocials")}
        </button>
      </div>
    )

  return (
    <form onSubmit={save} className="card mx-auto mt-4 max-w-[600px] space-y-4 p-4 text-left lg:p-6">
      <div className="grid gap-4 min-[400px]:grid-cols-2">
        <HandleField label="X (Twitter)" placeholder={t("profile.optional")} value={form.x} onChange={(e) => setForm({ ...form, x: e.target.value })} />
        <HandleField
          label="Instagram"
          placeholder={t("profile.optional")}
          value={form.instagram}
          onChange={(e) => setForm({ ...form, instagram: e.target.value })}
        />
      </div>
      <p className="type-text text-chalk/75">{t("profile.socialsHint")}</p>
      {error && <ErrorBox message={error} />}
      <div className="grid grid-cols-2 gap-3">
        <TintButton type="button" onClick={() => setEditing(false)} disabled={saving}>
          {t("profile.cancel")}
        </TintButton>
        <ChalkButton type="submit" disabled={saving}>
          {saving ? t("profile.saving") : t("profile.save")}
        </ChalkButton>
      </div>
    </form>
  )
}

/** My season in numbers and my stadiums; then my account. */
export default function Profile() {
  const { session, profile } = useAuth()
  const navigate = useNavigate()
  const uid = session!.user.id
  const now = useNow(30_000)
  const { data, error, retry } = useTour(uid, now)
  const [chosen, setChosen] = useState<number | null>(null)
  const [confirming, setConfirming] = useState(false)
  const [deleting, setDeleting] = useState(false)
  const [deleteError, setDeleteError] = useState<string | null>(null)

  async function signOut() {
    await supabase.auth.signOut()
    navigate("/", { replace: true })
  }

  async function deleteAccount() {
    setDeleting(true)
    setDeleteError(null)
    const { error } = await supabase.rpc("delete_my_account")
    if (error) {
      setDeleting(false)
      setDeleteError(dbError(error.message))
      return
    }
    await signOut()
  }

  return (
    <AppShell wide="page">
      <CenteredTitle title={displayName(profile)}>
        <p className="[overflow-wrap:anywhere]">{session?.user.email}</p>
        <SocialsEditor />
      </CenteredTitle>

      {error && <ErrorBox message={error} onRetry={retry} />}
      {!data && !error && <Loading />}
      {data && season(data)}

      <div className="mx-auto mt-2 max-w-[600px] border-t border-white/15 pt-6">
        <div className="flex flex-wrap items-center justify-center gap-x-6 gap-y-2">
          <TintButton onClick={signOut}>{t("profile.signOut")}</TintButton>
          {!confirming && (
            <button onClick={() => setConfirming(true)} className="text-action">
              {t("profile.deleteAccount")}
            </button>
          )}
        </div>
        {confirming && (
            <Box className="mt-6 p-4 lg:p-6">
              <p className="type-head">{t("profile.deleteTitle")}</p>
              <p className="type-text mt-2 text-chalk/90">{t("profile.deleteText", { name: t("common.deletedUser") })}</p>
              {deleteError && (
                <div className="mt-3">
                  <ErrorBox message={deleteError} />
                </div>
              )}
              <div className="mt-5 grid grid-cols-2 gap-3">
                <TintButton onClick={() => setConfirming(false)} disabled={deleting} className="px-3">
                  {t("profile.cancel")}
                </TintButton>
                <button onClick={deleteAccount} disabled={deleting} className="btn btn-danger px-3">
                  {deleting ? t("profile.deleting") : t("profile.delete")}
                </button>
              </div>
            </Box>
        )}
      </div>
    </AppShell>
  )

  function season({ calendar, me }: NonNullable<typeof data>) {
    const all = stopsOf(calendar, me, now).filter((s) => !s.t.mark && s.t.start)
    const current = currentSeason(all.map((s) => s.t), now)
    const yearOf = (s: Stop) => s.t.start!.getFullYear()
    const years = [...new Set([current, ...all.filter((s) => s.me).map(yearOf)])].sort((a, b) => b - a)
    const year = chosen ?? current
    const stops = all.filter((s) => yearOf(s) === year)
    const ranked = rankSeason((calendar.ranking ?? []).filter((r) => r.season === year))
    const rank = ranked.find((r) => r.user_id === uid)
    const live = stillIn(stops)
    return (
      <>
        {years.length > 1 && (
          <TextTabs label={t("tournaments.season")} value={String(year)} onChange={(y) => setChosen(Number(y))} options={years.map((y) => [String(y), String(y)])} className="-mt-4 mb-4" />
        )}
        {/* A past season I did not play has no numbers: the stadiums take the whole width. */}
        <div className={cn("grid gap-x-8", rank && "lg:grid-cols-2")}>
          {rank && (
            <div className="min-w-0">
              <Block
                title={t("profile.mySeason", { year })}
                aside={
                  <Link to="/saison" className="text-action -my-2.5">
                    {t("player.globe")}
                  </Link>
                }
              >
                <Numbers rank={rank} players={ranked.length} preSeason={isPreSeason(ranked, year)}>
                  {live.length > 0 && (
                    <p className="type-text flex items-center gap-2 px-4 py-3.5">
                      <Check className="size-4 shrink-0" strokeWidth={3} aria-hidden="true" />
                      {t("player.stillIn", { places: placesOf(live) })}
                    </p>
                  )}
                </Numbers>
              </Block>
              <MostPicked stops={stops} />
            </div>
          )}
          <div className="min-w-0">
            <Stadiums key={year} stops={stops} mine wide={!rank} />
            {!stops.some((s) => s.me) && (
              <Link to="/tournois" className="text-action -mt-4">
                {t("profile.seeTournaments")}
              </Link>
            )}
          </div>
        </div>
      </>
    )
  }
}
