import { useEffect, useState, type FormEvent } from "react"
import { Link, useNavigate } from "react-router-dom"

import { AppShell, Box, CenteredTitle, ChalkButton, Empty, ErrorBox, Loading, ResultTag, Tag, TintButton } from "@/components/court/AppShell"
import { Flag } from "@/components/court/PlayerLabel"
import { Figure, MyFigures } from "@/components/court/Ranking"
import { Arena, Block } from "@/components/season/Parts"
import { crowdOf, dayAndMonth, seasonTournament } from "@/components/season/season"
import { useAuth } from "@/lib/auth"
import { dbError, roundName, t } from "@/lib/i18n"
import { categoryOf } from "@/lib/scoring"
import {
  displayName,
  fetchLastPicks,
  fetchWinners,
  supabase,
  type EntryStatus,
  type LastPick,
  type Tournament,
} from "@/lib/supabase"
import { fetchSeasons, isPreSeason, rankOrdinal, rankSeason, seasonsOf, type EntryPoints, type Ranked } from "@/lib/season"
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

type Row = { id: string; tournaments: Tournament | null }

export default function Profile() {
  const { session, profile } = useAuth()
  const navigate = useNavigate()
  const [rows, setRows] = useState<Row[] | null>(null)
  const [statuses, setStatuses] = useState<Record<string, EntryStatus>>({})
  const [winners, setWinners] = useState<Set<string>>(new Set())
  const [lastPicks, setLastPicks] = useState<Record<string, LastPick>>({})
  const [error, setError] = useState<string | null>(null)
  const [confirming, setConfirming] = useState(false)
  const [deleting, setDeleting] = useState(false)
  const [deleteError, setDeleteError] = useState<string | null>(null)

  const [season, setSeason] = useState<{ mine: Ranked[]; players: Record<number, number> } | null>(null)
  const [entryPoints, setEntryPoints] = useState<Record<string, EntryPoints>>({})

  // My place in every season (the ranking needs everyone's totals) and the points of each of my tournaments.
  useEffect(() => {
    const uid = session!.user.id
    Promise.all([fetchSeasons(), supabase.from("season_entry_points").select("*").eq("user_id", uid)])
      .then(([{ rows: all }, ep]) => {
        if (ep.error) throw new Error(ep.error.message)
        const mine: Ranked[] = []
        const players: Record<number, number> = {}
        // A season not started yet is everyone at 0: no place to show until its first tournament.
        for (const s of seasonsOf(all).filter((s) => !isPreSeason(all, s))) {
          const ranked = rankSeason(all.filter((r) => r.season === s))
          players[s] = ranked.length
          const me = ranked.find((r) => r.user_id === uid)
          if (me) mine.push(me)
        }
        setSeason({ mine, players })
        setEntryPoints(Object.fromEntries((ep.data as EntryPoints[]).map((x) => [x.entry_id, x])))
      })
      .catch((err: Error) => setError(err.message))
  }, [session])

  useEffect(() => {
    const uid = session!.user.id
    Promise.all([
      supabase.from("entries").select("id, tournaments(*)").eq("user_id", uid).order("joined_at", { ascending: false }),
      supabase.from("entry_status").select("*").eq("user_id", uid),
    ]).then(async ([e, s]) => {
      if (e.error || s.error) return setError((e.error ?? s.error)!.message)
      const rows = e.data as unknown as Row[]
      const finished = rows.filter((r) => r.tournaments?.status === "finished").map((r) => r.tournaments!.id)
      try {
        const [w, p] = await Promise.all([fetchWinners(finished), fetchLastPicks(s.data as EntryStatus[])])
        setWinners(w)
        setLastPicks(p)
      } catch (err) {
        return setError((err as Error).message)
      }
      setRows(rows)
      setStatuses(Object.fromEntries((s.data as EntryStatus[]).map((x) => [x.entry_id, x])))
    })
  }, [session])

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

      {/* On a computer: my season and the settings at the left, my tournaments at the right. */}
      <div className="grid gap-x-8 lg:grid-cols-2 lg:grid-rows-[auto_1fr]">
        <div className="min-w-0">{season && season.mine.length > 0 && <MySeasons mine={season.mine} players={season.players} />}</div>

        <div className="min-w-0 lg:row-span-2">
          <Block title={t("profile.myTournaments")}>
            {error && <ErrorBox message={error} />}
            {!rows && !error && <Loading />}
            {rows && rows.length === 0 && (
              <Empty>
                {t("profile.empty")}{" "}
                <Link to="/tournois" className="text-action">
                  {t("profile.seeTournaments")}
                </Link>
              </Empty>
            )}
            {rows && rows.length > 0 && (
              <ul className="card hairlines overflow-clip">
                {rows.map(
                  (r) =>
                    r.tournaments && (
                      <MyTournament key={r.id} row={r.tournaments} me={statuses[r.id]} last={lastPicks[r.id]} points={entryPoints[r.id]?.points} winner={winners.has(r.id)} />
                    ),
                )}
              </ul>
            )}
          </Block>
        </div>

        <div className="min-w-0 max-lg:mt-4">
          <TintButton onClick={signOut} className="w-full">
            {t("profile.signOut")}
          </TintButton>
          {!confirming ? (
            <p className="mt-4 text-center">
              <button onClick={() => setConfirming(true)} className="text-action">
                {t("profile.deleteAccount")}
              </button>
            </p>
          ) : (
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
      </div>
    </AppShell>
  )
}

/** My season: the current one in big numbers, past ones as one line each. */
function MySeasons({ mine, players }: { mine: Ranked[]; players: Record<number, number> }) {
  const [cur, ...past] = mine
  const bonus = cur.winner_bonus + cur.champion_bonus
  const figures: [string, number, number][] = [
    [t("profile.played"), cur.tournaments_played, 0],
    [t("profile.roundsWon"), cur.rounds_won, cur.round_points],
    [t("profile.won"), cur.tournaments_won, cur.winner_bonus],
    [t("profile.champions"), cur.champions_predicted, cur.champion_bonus],
  ]
  return (
    <Block
      title={t("profile.mySeason", { year: cur.season })}
      aside={
        <Link to="/saison" className="text-action -my-2.5">
          {t("profile.ranking")}
        </Link>
      }
    >
      <Box className="hairlines">
        <div className="px-4 pt-6 pb-5">
          <MyFigures me={cur} players={players[cur.season]} pointsNote={bonus > 0 ? t("profile.bonus", { n: bonus }) : undefined} />
        </div>
        <div className="grid grid-cols-2 gap-x-1 gap-y-4 px-2 py-5 min-[375px]:grid-cols-4 lg:px-3 text-[0.8125rem] leading-[1.125rem] font-medium">
          {figures.map(([label, value, points]) => (
            <Figure
              key={label}
              size="2.875rem"
              chars={2}
              value={value}
              label={
                <>
                  {label}
                  {points > 0 && <span className="block font-semibold text-white">{t("profile.plusPts", { n: points })}</span>}
                </>
              }
            />
          ))}
        </div>
        {past.map((s) => (
          <p key={s.season} className="type-text px-4 py-3.5 text-chalk/85 tabular-nums">
            {t("profile.pastSeason", { year: s.season, rank: rankOrdinal(s.rank), count: players[s.season], points: s.points })}
          </p>
        ))}
      </Box>
    </Block>
  )
}

/** One of my tournaments: its stadium, lights down when I am out, and where I stand. */
function MyTournament({ row, me, last, points, winner }: { row: Tournament; me?: EntryStatus; last?: LastPick; points?: number; winner: boolean }) {
  const drawn = seasonTournament({ row, me, last, points, rounds: [] }, 0)
  return (
    <li>
      <Link to={`/tournois/${row.id}`} className="flex items-center gap-3 px-3 py-4 hover:bg-white/5 lg:gap-4 lg:px-5">
        <span className="flex w-[84px] shrink-0 justify-center max-[359px]:hidden">
          <Arena t={drawn} crowd={crowdOf(drawn)} size={{ w: 84, h: 64 }} />
        </span>
        <span className="min-w-0 flex-1">
          <span className="block text-[1.0625rem] leading-snug font-semibold">{row.name}</span>
          <span className="type-text block text-chalk/85">
            <Flag code={row.country} className="mr-1.5" />
            {drawn.start ? dayAndMonth(drawn.start) : t("common.dateTbd")} · {categoryOf(row.category).label}
          </span>
          {last && (
            <span className="type-text mt-1 flex flex-wrap items-center gap-x-2">
              <span className="text-chalk/85">{t("profile.yourPick", { round: roundName(last.roundName) })}</span>
              <span className="inline-flex items-center gap-1.5 font-semibold">
                <Flag code={last.country} />
                {last.player}
              </span>
              {/* Beaten, and so out: said once, on the next line. */}
              {(me?.alive || last.result !== "lost") && <ResultTag result={last.result} />}
            </span>
          )}
          <span className="type-text mt-2 flex flex-wrap items-center gap-x-2.5 gap-y-1.5">
            {me ? <MyState status={row.status} me={me} winner={winner} /> : <Tag tone="neutral">{t("profile.joined")}</Tag>}
            <span className="text-chalk/85">
              {points !== undefined && (
                <span className="font-semibold text-white">
                  {points} {t("season.pts")}
                </span>
              )}
              {points !== undefined && !!me?.rounds_survived && " · "}
              {!!me?.rounds_survived && t("profile.roundsPassed", { count: me.rounds_survived })}
            </span>
          </span>
        </span>
      </Link>
    </li>
  )
}

/** `winner`: see fetchWinners (alive after the final). */
function MyState({ status, me, winner }: { status: Tournament["status"]; me: EntryStatus; winner: boolean }) {
  if (status === "registration") return <Tag tone="alive">{t("tournaments.stateJoined")}</Tag>
  if (status === "finished" && winner) return <Tag tone="win">{t("tournaments.stateWinner")}</Tag>
  if (!me.alive) return <Tag tone="out">{t("tournaments.stateOut")}</Tag>
  return <Tag tone="alive">{t("tournaments.stateAlive")}</Tag>
}
