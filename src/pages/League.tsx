import { useCallback, useEffect, useState, type FormEvent } from "react"
import { Link, useNavigate, useParams } from "react-router-dom"
import { ArrowLeft, Copy, Pencil, Share2, X } from "lucide-react"
import { QRCodeSVG } from "qrcode.react"

import { AppShell, Box, CenteredTitle, ChalkButton, Empty, ErrorBox, Field, Loading, TintButton } from "@/components/court/AppShell"
import { MyFigures, playerPath, RankRow } from "@/components/court/Ranking"
import { Block } from "@/components/season/Parts"
import { useAuth } from "@/lib/auth"
import { dbError, locale, t } from "@/lib/i18n"
import { fetchMyLeagues, inviteUrl, memberIds, type League } from "@/lib/leagues"
import { fetchSeasons, isPreSeason, rankSeason, seasonsOf, type SeasonRow } from "@/lib/season"
import { displayName, supabase } from "@/lib/supabase"
import { cn } from "@/lib/utils"

/** One league: invite (code, QR code, link), members ranked on the current season, owner tools, leave. */
export default function LeaguePage() {
  const { id = "" } = useParams()
  const { session } = useAuth()
  const uid = session?.user.id
  const navigate = useNavigate()
  const [league, setLeague] = useState<League | null | undefined>(undefined)
  const [seasonRows, setSeasonRows] = useState<SeasonRow[]>([])
  const [error, setError] = useState<string | null>(null)
  const [actionError, setActionError] = useState<string | null>(null)

  const reload = useCallback(() => {
    setError(null)
    return Promise.all([fetchMyLeagues(), fetchSeasons()])
      .then(([ls, { rows }]) => {
        setLeague(ls.find((l) => l.id === id) ?? null)
        setSeasonRows(rows)
      })
      .catch((e: Error) => setError(e.message))
  }, [id])

  useEffect(() => {
    reload()
  }, [reload])

  async function rpc(fn: string, args: Record<string, string>) {
    setActionError(null)
    const { error } = await supabase.rpc(fn, args)
    if (error) {
      setActionError(dbError(error.message))
      return false
    }
    return true
  }

  if (error) return <AppShell><ErrorBox message={error} onRetry={reload} /></AppShell>
  if (league === undefined) return <AppShell><Loading /></AppShell>
  if (league === null)
    return (
      <AppShell>
        <BackLink />
        <Empty>{t("leagues.notFound")}</Empty>
      </AppShell>
    )

  const owner = league.owner_id === uid
  const season = seasonsOf(seasonRows)[0] ?? new Date().getFullYear()
  const ids = memberIds(league)
  const ranked = rankSeason(seasonRows.filter((r) => r.season === season && ids.has(r.user_id)))
  // Before the season's first tournament everyone is at 0: no ranks yet, members by name.
  const preSeason = isPreSeason(seasonRows, season)
  const rankOf = new Map(preSeason ? [] : ranked.map((r) => [r.user_id, r]))
  const me = uid ? rankOf.get(uid) : undefined
  // Members without points this season yet go last, by name.
  const members = [...league.league_members].sort(
    (a, b) =>
      (rankOf.get(a.user_id)?.rank ?? Infinity) - (rankOf.get(b.user_id)?.rank ?? Infinity) ||
      displayName(a.profiles).localeCompare(displayName(b.profiles), locale()),
  )

  return (
    <AppShell wide="page">
      <BackLink />
      <Title league={league} owner={owner} onSave={async (name) => (await rpc("rename_league", { p_league_id: league.id, p_name: name })) && reload()} />

      {actionError && <div className="mb-4"><ErrorBox message={actionError} /></div>}

      <div className="grid gap-x-8 lg:grid-cols-[minmax(0,1fr)_23.5rem] lg:items-start">
        <div className="min-w-0">
          {me && (
            <Box className="mb-8 px-4 py-6">
              <MyFigures me={me} players={ranked.length} />
            </Box>
          )}
          <Block
            title={t("leagues.standingsTitle", { year: season })}
            aside={
              <Link to={`/saison/classement?ligue=${league.id}`} className="text-action -my-2.5">
                {t("leagues.seeSeason")}
              </Link>
            }
          >
            <ol className="card hairlines overflow-clip">
              {members.map((m) => {
                const mine = m.user_id === uid
                return (
                  <RankRow
                    key={m.user_id}
                    rank={preSeason ? undefined : (rankOf.get(m.user_id)?.rank ?? "–")}
                    digits={String(members.length).length}
                    name={displayName(m.profiles)}
                    detail={m.user_id === league.owner_id ? t("leagues.owner") : undefined}
                    points={preSeason ? undefined : (rankOf.get(m.user_id)?.points ?? 0)}
                    mine={mine}
                    to={playerPath(m.user_id, uid, m.profiles?.deleted_at)}
                  >
                    {owner && !mine && (
                      <RemoveButton
                        name={displayName(m.profiles)}
                        onRemove={async () => (await rpc("remove_league_member", { p_league_id: league.id, p_user_id: m.user_id })) && reload()}
                      />
                    )}
                  </RankRow>
                )
              })}
            </ol>
          </Block>
        </div>

        <div className="min-w-0 max-lg:mt-4">
          <Invite
            league={league}
            owner={owner}
            onNewCode={async () => (await rpc("reset_league_code", { p_league_id: league.id })) && reload()}
          />
          <Leave
            owner={owner}
            onLeave={async () => {
              if (await rpc("leave_league", { p_league_id: league.id })) navigate("/ligues", { replace: true })
            }}
          />
        </div>
      </div>
    </AppShell>
  )
}

function BackLink() {
  return (
    <Link to="/ligues" className="mb-4 inline-flex min-h-11 items-center gap-1.5 text-[15px] font-semibold">
      <ArrowLeft className="size-4" aria-hidden="true" />
      {t("leagues.back")}
    </Link>
  )
}

/** The name and how many we are; the owner can change the name. */
function Title({ league, owner, onSave }: { league: League; owner: boolean; onSave: (name: string) => Promise<unknown> }) {
  const [editing, setEditing] = useState(false)
  const [name, setName] = useState(league.name)
  const [busy, setBusy] = useState(false)

  async function submit(e: FormEvent) {
    e.preventDefault()
    setBusy(true)
    await onSave(name)
    setBusy(false)
    setEditing(false)
  }

  if (!editing)
    return (
      <CenteredTitle title={league.name}>
        <div className="flex flex-wrap items-center justify-center gap-x-4 gap-y-2">
          {t("leagues.members", { count: league.league_members.length })}
          {owner && ` · ${t("leagues.owner")}`}
          {owner && (
            <button onClick={() => setEditing(true)} className="capsule after:absolute after:-inset-2.5">
              <Pencil className="size-3.5" aria-hidden="true" />
              {t("leagues.rename")}
            </button>
          )}
        </div>
      </CenteredTitle>
    )
  return (
    <form onSubmit={submit} className="card mx-auto mb-8 max-w-[600px] space-y-4 p-4 lg:p-6">
      <Field label={t("leagues.nameLabel")} value={name} onChange={(e) => setName(e.target.value)} maxLength={40} required autoFocus />
      <div className="flex gap-3">
        <ChalkButton type="submit" disabled={busy || name.trim().length < 2} className="flex-1">
          {t("leagues.save")}
        </ChalkButton>
        <TintButton type="button" onClick={() => setEditing(false)} className="flex-1">
          {t("leagues.cancel")}
        </TintButton>
      </div>
    </form>
  )
}

/** The code in big, its QR code (a link to /rejoindre/CODE), share or copy the link; the owner can draw a new code. */
function Invite({ league, owner, onNewCode }: { league: League; owner: boolean; onNewCode: () => Promise<unknown> }) {
  const [copied, setCopied] = useState(false)
  const [confirming, setConfirming] = useState(false)
  const url = inviteUrl(league.code)
  const canShare = typeof navigator !== "undefined" && !!navigator.share

  async function share() {
    try {
      await navigator.share({ title: league.name, text: t("leagues.shareText", { name: league.name }), url })
    } catch {
      // cancelled
    }
  }

  async function copy() {
    try {
      await navigator.clipboard.writeText(url)
      setCopied(true)
      setTimeout(() => setCopied(false), 2000)
    } catch {
      // clipboard blocked: the code is on screen anyway
    }
  }

  return (
    <Block title={t("leagues.inviteTitle")}>
      <Box className="flex flex-col items-center gap-5 px-4 py-6 text-center lg:px-6">
        {/* White quiet zone around the code: phone cameras need the contrast. */}
        <div className="corner-16 bg-white p-3.5">
          <QRCodeSVG value={url} size={156} level="M" title={t("leagues.qrLabel", { name: league.name })} />
        </div>
        <p className="type-title pl-[0.12em] tracking-[0.12em] select-all">{league.code}</p>
        <p className="type-text text-balance text-chalk/85">{t("leagues.inviteBody")}</p>
        <div className="w-full space-y-3">
          {canShare ? (
            <ChalkButton onClick={share} className="w-full">
              <Share2 className="size-4" aria-hidden="true" />
              {t("leagues.share")}
            </ChalkButton>
          ) : (
            <ChalkButton onClick={copy} className="w-full">
              <Copy className="size-4" aria-hidden="true" />
              {copied ? t("leagues.copied") : t("leagues.copy")}
            </ChalkButton>
          )}
          {owner && (
            <TintButton
              onClick={async () => {
                if (!confirming) return setConfirming(true)
                await onNewCode()
                setConfirming(false)
              }}
              className="w-full"
            >
              {confirming ? t("leagues.newCodeConfirm") : t("leagues.newCode")}
            </TintButton>
          )}
        </div>
      </Box>
    </Block>
  )
}

/** Two taps: the × turns into "Remove?". */
function RemoveButton({ name, onRemove }: { name: string; onRemove: () => Promise<unknown> }) {
  const [confirming, setConfirming] = useState(false)
  if (confirming)
    return (
      <button onClick={onRemove} onBlur={() => setConfirming(false)} autoFocus className="btn btn-sm btn-danger shrink-0">
        {t("leagues.removeConfirm")}
      </button>
    )
  return (
    <button onClick={() => setConfirming(true)} aria-label={t("leagues.remove", { name })} className="-mr-3 inline-flex size-11 shrink-0 items-center justify-center rounded-full hover:bg-white/10">
      <X className="size-4" aria-hidden="true" />
    </button>
  )
}

function Leave({ owner, onLeave }: { owner: boolean; onLeave: () => Promise<unknown> }) {
  const [confirming, setConfirming] = useState(false)
  return (
    <div className="space-y-2">
      {confirming && owner && <p className="type-text text-chalk/85">{t("leagues.leaveOwner")}</p>}
      <TintButton onClick={() => (confirming ? onLeave() : setConfirming(true))} className={cn("w-full", confirming && "btn-danger")}>
        {confirming ? t("leagues.leaveConfirm") : t("leagues.leave")}
      </TintButton>
    </div>
  )
}
