import { useEffect, useState } from "react"
import { Link, Navigate, useNavigate, useParams } from "react-router-dom"

import { AppShell, Box, CenteredTitle, ChalkButton, Empty, ErrorBox, Loading, PageTitle, TintButton } from "@/components/court/AppShell"
import { track } from "@/lib/analytics"
import { useAuth } from "@/lib/auth"
import { dbError, t } from "@/lib/i18n"
import { clearPendingInvite, savePendingInvite } from "@/lib/leagues"
import { supabase } from "@/lib/supabase"

type Preview = { id: string; name: string; owner: string; members: number; is_member: boolean }

/**
 * /rejoindre/:code, the invite link (and what the QR code opens). Readable logged out: the league's name and owner,
 * then login. The code is kept on the device meanwhile (lib/leagues homePath), so sign-up / login lands back here.
 */
export default function JoinLeague() {
  const { code = "" } = useParams()
  const { session, profile, loading } = useAuth()
  const navigate = useNavigate()
  const [preview, setPreview] = useState<Preview | null | undefined>(undefined)
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const uid = session?.user.id

  useEffect(() => {
    if (loading) return
    let active = true
    supabase.rpc("league_by_code", { p_code: code }).then(({ data, error }) => {
      if (!active) return
      if (error) setError(error.message)
      else setPreview(((data as Preview[] | null) ?? [])[0] ?? null)
    })
    return () => {
      active = false
    }
  }, [code, loading, uid])

  // Logged in: the invite is handled here, no need to come back to it.
  useEffect(() => {
    if (session && profile) clearPendingInvite()
  }, [session, profile])

  if (session && !loading && !profile) {
    savePendingInvite(code)
    return <Navigate to="/bienvenue" replace />
  }

  async function join() {
    setBusy(true)
    setError(null)
    const { data, error } = await supabase.rpc("join_league", { p_code: code })
    setBusy(false)
    if (error) return setError(dbError(error.message))
    track("league_joined", { via: "link" })
    navigate(`/ligues/${data as string}`, { replace: true })
  }

  function login() {
    savePendingInvite(code)
    navigate("/connexion")
  }

  return (
    <AppShell bare={!session}>
      {(loading || preview === undefined) && !error && <Loading />}
      {error && <ErrorBox message={error} />}
      {preview === null && (
        <>
          <PageTitle eyebrow={t("leagues.inviteEyebrow")}>{code.toUpperCase()}</PageTitle>
          <Empty>{t("leagues.badCode")}</Empty>
          {session && (
            <Link to="/ligues" className="text-action mt-4">
              {t("leagues.back")}
            </Link>
          )}
        </>
      )}
      {preview && (
        <Box className="px-5 pt-8 pb-6 text-center lg:mt-10 lg:px-12 lg:pt-12 lg:pb-10">
          <p className="micro-label mb-2">{t("leagues.inviteEyebrow")}</p>
          <CenteredTitle title={preview.name}>
            {t("leagues.invitedBy", { owner: preview.owner })} · {t("leagues.members", { count: preview.members })}
          </CenteredTitle>
          {preview.is_member ? (
            <>
              <p className="type-text mb-4 text-chalk/85">{t("leagues.alreadyIn")}</p>
              <TintButton onClick={() => navigate(`/ligues/${preview.id}`, { replace: true })} className="w-full">
                {t("leagues.open")}
              </TintButton>
            </>
          ) : session ? (
            <ChalkButton onClick={join} disabled={busy} className="w-full">
              {busy ? t("leagues.joining") : t("leagues.join")}
            </ChalkButton>
          ) : (
            <>
              <ChalkButton onClick={login} className="w-full">
                {t("leagues.loginToJoin")}
              </ChalkButton>
              <p className="type-text mt-4 text-chalk/85">{t("leagues.loginHint")}</p>
            </>
          )}
        </Box>
      )}
    </AppShell>
  )
}
