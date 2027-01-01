import { useEffect, useState, type FormEvent, type ReactNode } from "react"
import { Link, useNavigate } from "react-router-dom"

import { AppShell, Box, ChalkButton, Empty, ErrorBox, Field, Loading, Note, PageTitle, TintButton } from "@/components/court/AppShell"
import { track } from "@/lib/analytics"
import { useAuth } from "@/lib/auth"
import { dbError, t } from "@/lib/i18n"
import { fetchMyLeagues, MAX_LEAGUES, type League } from "@/lib/leagues"
import { supabase } from "@/lib/supabase"
import { cn } from "@/lib/utils"

/** What the two buttons under the list open. */
type Open = "create" | "join" | null

/** My leagues (migration 0020): the list, then create one or join one with a code. */
export default function Leagues() {
  const { session } = useAuth()
  const uid = session?.user.id
  const navigate = useNavigate()
  const [leagues, setLeagues] = useState<League[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [reload, setReload] = useState(0)
  const [open, setOpen] = useState<Open>(null)

  useEffect(() => {
    let active = true
    setError(null)
    fetchMyLeagues()
      .then((l) => active && setLeagues(l))
      .catch((e: Error) => active && setError(e.message))
    return () => {
      active = false
    }
  }, [reload])

  const full = (leagues?.length ?? 0) >= MAX_LEAGUES

  const close = () => setOpen(null)
  const button = (form: Open, text: string) => (
    <TintButton onClick={() => setOpen(form)} className="w-full">
      {text}
    </TintButton>
  )

  return (
    <AppShell wide="page">
      <PageTitle>{t("leagues.title")}</PageTitle>

      {error && <ErrorBox message={error} onRetry={() => setReload((n) => n + 1)} />}
      {!leagues && !error && <Loading />}

      {leagues && (
        <>
          {leagues.length === 0 ? (
            <Empty>{t("leagues.none")}</Empty>
          ) : (
            <ul className={cn("grid gap-4", leagues.length > 1 && "lg:grid-cols-2", leagues.length > 2 && "lg:grid-cols-3")}>
              {leagues.map((l) => (
                <li key={l.id}>
                  <Link to={`/ligues/${l.id}`} className="card press flex h-full flex-col justify-center px-4 py-5 lg:min-h-36 lg:px-6">
                    <span className="type-name [overflow-wrap:anywhere] lg:[--size:2rem]">{l.name}</span>
                    <span className="type-text mt-1.5 text-chalk/85">
                      {t("leagues.members", { count: l.league_members.length })}
                      {l.owner_id === uid && ` · ${t("leagues.owner")}`}
                    </span>
                  </Link>
                </li>
              ))}
            </ul>
          )}

          <div className="mt-6">
            {full ? (
              <Note>{t("leagues.full", { max: MAX_LEAGUES })}</Note>
            ) : (
              <div className="grid items-start gap-3 lg:grid-cols-2 lg:gap-4">
                {open === "create" ? <CreateForm onCancel={close} onCreated={(id) => navigate(`/ligues/${id}`)} /> : button("create", t("leagues.createTitle"))}
                {open === "join" ? <JoinForm onCancel={close} onJoined={(id) => navigate(`/ligues/${id}`)} /> : button("join", t("leagues.joinTitle"))}
              </div>
            )}
          </div>
          <p className="type-text mt-6 max-w-[40rem] text-chalk/85">{t("leagues.intro", { max: MAX_LEAGUES })}</p>
        </>
      )}
    </AppShell>
  )
}

/** A form in its card: the field, then go or give up. */
function FormCard({ title, error, onSubmit, onCancel, go, children }: { title: string; error: string | null; onSubmit: (e: FormEvent) => void; onCancel: () => void; go: ReactNode; children: ReactNode }) {
  return (
    <Box className="animate-arrive p-4 lg:p-6">
      <h2 className="type-head mb-4">{title}</h2>
      <form onSubmit={onSubmit} className="space-y-4">
        {children}
        {error && <ErrorBox message={error} />}
        <div className="grid grid-cols-2 gap-3">
          <TintButton type="button" onClick={onCancel} className="px-3">
            {t("leagues.cancel")}
          </TintButton>
          {go}
        </div>
      </form>
    </Box>
  )
}

function JoinForm({ onCancel, onJoined }: { onCancel: () => void; onJoined: (id: string) => void }) {
  const [code, setCode] = useState("")
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

  async function submit(e: FormEvent) {
    e.preventDefault()
    setBusy(true)
    setError(null)
    const { data, error } = await supabase.rpc("join_league", { p_code: code })
    setBusy(false)
    if (error) return setError(dbError(error.message))
    track("league_joined", { via: "code" })
    onJoined(data as string)
  }

  return (
    <FormCard
      title={t("leagues.joinTitle")}
      error={error}
      onSubmit={submit}
      onCancel={onCancel}
      go={
        <ChalkButton type="submit" disabled={busy || code.length !== 6} className="px-3">
          {busy ? t("leagues.joining") : t("leagues.join")}
        </ChalkButton>
      }
    >
      <Field
        autoFocus
        label={t("leagues.codeLabel")}
        hint={t("leagues.codeHint")}
        value={code}
        onChange={(e) => setCode(e.target.value.toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 6))}
        autoComplete="off"
        autoCapitalize="characters"
        spellCheck={false}
        className="font-num text-xl tracking-[0.3em] uppercase"
        placeholder="ABC234"
      />
    </FormCard>
  )
}

function CreateForm({ onCancel, onCreated }: { onCancel: () => void; onCreated: (id: string) => void }) {
  const [name, setName] = useState("")
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

  async function submit(e: FormEvent) {
    e.preventDefault()
    setBusy(true)
    setError(null)
    const { data, error } = await supabase.rpc("create_league", { p_name: name })
    setBusy(false)
    if (error) return setError(dbError(error.message))
    track("league_created", {})
    onCreated(data as string)
  }

  return (
    <FormCard
      title={t("leagues.createTitle")}
      error={error}
      onSubmit={submit}
      onCancel={onCancel}
      go={
        <ChalkButton type="submit" disabled={busy || name.trim().length < 2} className="px-3">
          {busy ? t("leagues.creating") : t("leagues.create")}
        </ChalkButton>
      }
    >
      <Field
        autoFocus
        label={t("leagues.nameLabel")}
        placeholder={t("leagues.namePlaceholder")}
        value={name}
        onChange={(e) => setName(e.target.value)}
        maxLength={40}
        required
      />
    </FormCard>
  )
}
