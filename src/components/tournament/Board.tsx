import { useMemo, useState } from "react"
import { ArrowLeft } from "lucide-react"
import { Link } from "react-router-dom"

import { Box, ME_ROW, ResultTag, SearchInput, TintButton } from "@/components/court/AppShell"
import { LeagueScope, useLeagueScope } from "@/components/court/LeagueScope"
import { PlayerName } from "@/components/court/PlayerLabel"
import { playerPath } from "@/components/court/Ranking"
import { SocialIcons } from "@/components/court/Socials"
import { CHIP_LABEL, derive, ordinal, roundAt, shortName, type ChipState, type Data, type Derived, type EntryRow } from "@/components/tournament/data"
import { Bar, FlagDisc, HalfCourt, Message, Steps } from "@/components/tournament/Parts"
import { Recap } from "@/components/tournament/Recap"
import { flagEmoji } from "@/lib/flags"
import { locale, roundName, t } from "@/lib/i18n"
import { displayName, type Round } from "@/lib/supabase"
import { cn, smooth } from "@/lib/utils"

/** The leaderboard for everyone, or only the entries of one of my leagues (counts, funnel and stats included). */
export function Board({ data, d, uid, now }: { data: Data; d: Derived; uid?: string; now: number }) {
  const scope = useLeagueScope()
  const members = scope.members
  const scoped = useMemo(() => {
    if (!members) return { data, d }
    const entries = data.entries.filter((e) => e.user_id && members.has(e.user_id))
    const ids = new Set(entries.map((e) => e.id))
    const mine = <T extends { entry_id: string }>(rows: T[]) => rows.filter((r) => ids.has(r.entry_id))
    const sub = { ...data, entries, statuses: mine(data.statuses), picks: mine(data.picks), waivers: mine(data.waivers), champions: mine(data.champions) }
    return { data: sub, d: derive(sub, uid, now) }
  }, [data, d, members, uid, now])
  return <Leaderboard data={scoped.data} d={scoped.d} uid={uid} scope={scope} />
}

/** Where I stand on my half of the court, two other views (the grid of the picks, the stats), then the ranking. */
function Leaderboard({ data, d, uid, scope }: { data: Data; d: Derived; uid?: string; scope: ReturnType<typeof useLeagueScope> }) {
  const [q, setQ] = useState("")
  const [open, setOpen] = useState<string | null>(null)
  const [view, setView] = useState<"list" | "grid" | "stats">("list")

  const rows = data.entries
    .map((e) => {
      const s = d.statusByEntry.get(e.id)
      return {
        e,
        name: displayName(e.profiles),
        alive: s?.alive ?? true,
        survived: s?.rounds_survived ?? 0,
        out: s?.eliminated_round ?? null,
        trail: d.trail(e.id),
      }
    })
    .sort((a, b) => Number(b.alive) - Number(a.alive) || b.survived - a.survived || a.name.localeCompare(b.name, locale()))

  // Competition ranking: equal (alive, rounds survived) share a rank.
  const ranks = rows.map((_, i) => i)
  rows.forEach((r, i) => {
    const prev = rows[i - 1]
    if (prev && prev.alive === r.alive && prev.survived === r.survived) ranks[i] = ranks[i - 1]
  })

  const total = rows.length
  const myIdx = rows.findIndex((r) => !!uid && r.e.user_id === uid)
  const me = rows[myIdx]
  const tied = ranks.filter((x) => x === ranks[myIdx]).length > 1
  const aliveCount = rows.filter((r) => r.alive).length
  const finished = data.t.status === "finished"
  // Won only by surviving the final; nobody alive at the end = no winner.
  const statusOf = (r: (typeof rows)[number]) =>
    !r.alive ? t("tournament.outAt", { round: roundAt(d, r.out!) }) : !finished ? t("tournament.alive") : t(aliveCount > 1 ? "tournament.coWinner" : "tournament.winner")

  const lockedRounds = data.rounds.filter(d.locked)
  const needle = q.trim().toLowerCase()
  const shown = rows
    .map((r, i) => ({ ...r, rank: ranks[i] + 1 }))
    .filter((r) => !needle || r.name.toLowerCase().includes(needle) || r.trail.some((s) => s.player?.name.toLowerCase().includes(needle)))

  /** My row in the ranking, open. */
  function findMe() {
    setQ("")
    setView("list")
    setOpen(me.e.id)
    requestAnimationFrame(() => document.getElementById(ME_ROW)?.scrollIntoView({ behavior: smooth(), block: "center" }))
  }
  const still = (
    <>
      {t("tournament.stillAlive")} <strong className="ml-1 font-semibold tabular-nums">{aliveCount}/{total}</strong>
    </>
  )
  const views = [["grid", t("tournament.viewGrid")], ["stats", t("tournament.viewStats")]] as const
  const search = <SearchInput value={q} onChange={setQ} placeholder={t("tournament.searchBoard")} />

  if (total === 0) {
    return (
      <div className="space-y-4">
        <LeagueScope scope={scope} />
        <Message>{t("tournament.noEntries")}</Message>
      </div>
    )
  }

  return (
    <div className="grid gap-5 *:min-w-0 lg:grid-cols-[minmax(0,26rem)_minmax(0,1fr)] lg:items-start lg:gap-8">
      <div className="space-y-5 lg:sticky lg:top-6">
        {me ? (
          <HalfCourt
            left={<p className="font-semibold text-balance">{statusOf(me)}</p>}
            right={<p className="text-[0.9375rem]">{still}</p>}
            beside={<Recap data={data} d={d} />}
          >
            <div className="flex items-center justify-between gap-3">
              <h2 className="text-[1.0625rem] font-semibold">{t("tournament.myRanking")}</h2>
              <button onClick={findMe} className="capsule static min-h-9 px-3.5 after:absolute after:inset-0 focus-visible:outline-none focus-visible:after:outline-2 focus-visible:after:outline-white">
                {t("shell.findMe")}
              </button>
            </div>
            <p className="mt-1 flex flex-wrap items-baseline gap-x-4 pb-2">
              <span className="type-title -ml-0.5 [--fit:30vw] [--size:5.75rem]">{ordinal(ranks[myIdx] + 1)}</span>
              <span className="text-[1.0625rem] font-semibold">
                {t("profile.outOf", { count: total })}
                {tied && t("tournament.tied")}
              </span>
            </p>
          </HalfCourt>
        ) : (
          <Message>{still}</Message>
        )}
        <div role="group" aria-label={t("tournament.boardView")} className="flex gap-3 *:min-w-0 *:flex-1 max-[430px]:flex-wrap">
          {views.map(([key, label]) =>
            // The view on screen: its button goes back to the ranking.
            view === key ? (
              <TintButton key={key} onClick={() => setView("list")} className="px-3 whitespace-nowrap">
                <ArrowLeft className="size-4" aria-hidden="true" /> {t("tournament.viewList")}
              </TintButton>
            ) : (
              <TintButton key={key} onClick={() => setView(key)} className="px-3">
                {label}
              </TintButton>
            ),
          )}
          <LeagueScope scope={scope} className="flex-[1.6]! max-[430px]:basis-full!" />
        </div>
      </div>

      {view === "stats" ? (
        <Stats data={data} d={d} rounds={lockedRounds} />
      ) : (
        <div className="space-y-5">
          {search}
          {view === "grid" ? (
            <Grid d={d} rounds={lockedRounds} rows={shown} uid={uid} />
          ) : (
            <ul className="card hairlines overflow-clip">
              {shown.map((r) => {
                const on = open === r.e.id
                const mine = r === shown.find((x) => x.e.id === me?.e.id)
                const profile = mine ? undefined : playerPath(r.e.user_id, uid, r.e.profiles?.deleted_at)
                return (
                  <li key={r.e.id} id={mine ? ME_ROW : undefined} className={cn("scroll-mt-24", mine && "row-mine")}>
                    {/* div role=button: the row holds social links, and <a> can't nest in <button>. */}
                    <div
                      role="button"
                      tabIndex={0}
                      onClick={() => setOpen(on ? null : r.e.id)}
                      onKeyDown={(ev) => {
                        if (ev.target !== ev.currentTarget || (ev.key !== "Enter" && ev.key !== " ")) return
                        ev.preventDefault()
                        setOpen(on ? null : r.e.id)
                      }}
                      aria-expanded={on}
                      className="cursor-pointer px-4 py-2.5 text-left hover:bg-white/8 lg:px-6"
                    >
                      <div className="flex min-h-10 items-center gap-3">
                        <span className={cn("shrink-0 font-num text-[1.75rem] leading-none tabular-nums", total > 99 ? "w-11" : "w-8")}>{r.rank}</span>
                        <span className="flex min-w-0 flex-1 items-center gap-1.5 text-[1.0625rem] max-[380px]:flex-wrap max-[380px]:text-[1rem]">
                          <span className="min-w-0 leading-snug font-semibold [overflow-wrap:anywhere]">
                            {r.name}
                            {mine && <span className="ml-1.5 text-[0.9375rem] font-medium">{t("tournament.me")}</span>}
                          </span>
                          {!r.e.profiles?.deleted_at && <SocialIcons p={r.e.profiles} />}
                        </span>
                        <span className={cn("max-w-[45%] shrink-0 text-right text-balance max-[380px]:max-w-[5.5rem] text-[0.9375rem] leading-snug", r.alive ? "font-semibold" : "text-chalk-dim")}>{statusOf(r)}</span>
                      </div>
                      {on && r.trail.length > 0 && <Steps steps={r.trail} named className="mt-2 mb-1" />}
                      {on && d.championOf.has(r.e.id) && (
                        <p className="mt-2 mb-1 flex flex-wrap items-center gap-x-2 text-[0.875rem]">
                          <span className="text-chalk-dim">{t("tournament.championColon")}</span>
                          <PlayerName p={d.playerById.get(d.championOf.get(r.e.id)!)} className="font-semibold" />
                          {!d.championOpen && <ResultTag result={d.championResult(d.championOf.get(r.e.id)!)} />}
                        </p>
                      )}
                    </div>
                    {on && profile && (
                      <Link to={profile} className="text-action mx-4 mb-1 lg:mx-6">
                        {t("player.see", { name: r.name })}
                      </Link>
                    )}
                  </li>
                )
              })}
              {shown.length === 0 && <li className="p-4">{t("tournament.noResults")}</li>}
            </ul>
          )}
        </div>
      )}
    </div>
  )
}

/** Users × locked rounds. Sticky name column, horizontal scroll inside the box only. */
function Grid({ d, rounds, rows, uid }: { d: Derived; rounds: Round[]; rows: { e: EntryRow; name: string; out: number | null }[]; uid?: string }) {
  if (rounds.length === 0) return <Message>{t("tournament.gridEmpty")}</Message>
  if (rows.length === 0) return <Message>{t("tournament.noResults")}</Message>

  return (
    <div className="card overflow-clip">
      <div className="overflow-x-auto overscroll-x-contain">
        <table className="w-max min-w-full border-collapse text-left text-[0.9375rem]">
          <thead>
            <tr>
              <th scope="col" className="sticky left-0 z-10 bg-(--tone) px-4 py-3 text-[0.875rem] font-semibold">
                {t("tournament.username")}
              </th>
              {rounds.map((r) => (
                <th key={r.id} scope="col" className="px-3 py-3 text-[0.875rem] font-semibold whitespace-nowrap">
                  {roundName(r.name)}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {rows.map((row) => {
              const picks = d.picksByEntry.get(row.e.id)
              const me = !!uid && row.e.user_id === uid
              return (
                <tr key={row.e.id} className={cn("border-t border-white/16", me && "row-mine")}>
                  <th scope="row" className={cn("sticky left-0 z-10 max-w-[8.5rem] truncate px-4 py-3 font-semibold lg:max-w-[16rem]", me ? "row-mine" : "bg-(--tone)")} title={row.name}>
                    {row.name}
                  </th>
                  {rounds.map((r) => {
                    // After elimination the entry stops picking: leave the cell blank.
                    if (row.out != null && r.idx > row.out) return <td key={r.id} />
                    const pid = picks?.get(r.id)
                    const player = pid ? d.playerById.get(pid) : undefined
                    const res = pid ? d.pickResult(pid, r) : undefined
                    const state: ChipState = !pid ? d.noPick(row.e.id, r) : (res ?? "pending")
                    return (
                      <td
                        key={r.id}
                        title={`${roundName(r.name)} · ${player?.name ?? t(CHIP_LABEL[state])}`}
                        className={cn("px-3 py-3 whitespace-nowrap", state === "won" ? "font-semibold" : state !== "pending" && "text-chalk-dim")}
                      >
                        {player ? (
                          <>
                            {flagEmoji(player.country)} <span className={cn(state === "lost" && "line-through")}>{shortName(player.name)}</span>
                          </>
                        ) : state === "waived" ? (
                          t("tournament.chipWaived")
                        ) : (
                          "–"
                        )}
                        <span className="sr-only"> · {t(CHIP_LABEL[state])}</span>
                      </td>
                    )
                  })}
                </tr>
              )
            })}
          </tbody>
        </table>
      </div>
    </div>
  )
}

/** Fun facts over locked rounds, then each round with who was picked. All computed from picks + results. */
function Stats({ data, d, rounds }: { data: Data; d: Derived; rounds: Round[] }) {
  if (rounds.length === 0) return <Message>{t("tournament.statsEmpty")}</Message>

  const nameOf = new Map(data.entries.map((e) => [e.id, displayName(e.profiles)]))
  const percent = (n: number, of: number) => t("tournament.percent", { n: of ? Math.round((n / of) * 100) : 0 })

  // Every (round, player) that was picked, with who picked him and his result.
  const picked = rounds.flatMap((r) => {
    const byPlayer = new Map<string, string[]>()
    for (const p of d.livePicks) if (p.round_id === r.id) byPlayer.set(p.player_id, [...(byPlayer.get(p.player_id) ?? []), p.entry_id])
    return [...byPlayer].map(([pid, entries]) => ({ r, pid, p: d.playerById.get(pid), entries, res: d.pickResult(pid, r) ?? null }))
  })
  const bold = picked.filter((x) => x.res === "won").sort((a, b) => a.entries.length - b.entries.length || b.r.idx - a.r.idx)[0]
  const upset = picked.filter((x) => x.res === "lost").sort((a, b) => b.entries.length - a.entries.length || b.r.idx - a.r.idx)[0]

  const total = data.entries.length
  const inAfter = (idx: number) => data.statuses.filter((s) => s.eliminated_round == null || s.eliminated_round > idx).length
  const facts = [
    { title: t("tournament.boldest"), one: bold, none: t("tournament.noBold"), line: () => t("tournament.boldLine", { round: roundName(bold.r.name), count: bold.entries.length, names: bold.entries.map((id) => nameOf.get(id)).join(", ") }) },
    { title: t("tournament.upset"), one: upset, none: t("tournament.noUpset"), line: () => t("tournament.upsetLine", { round: roundName(upset.r.name), count: upset.entries.length }) },
  ]

  return (
    <div className="space-y-6">
      <div className="grid gap-4 md:grid-cols-2">
        {facts.map(({ title, one, none, line }) => (
          <Box key={title} className="p-4 lg:p-5">
            <h3 className="font-semibold">{title}</h3>
            {one ? (
              <>
                <p className="mt-3 flex items-center gap-3">
                  <FlagDisc player={one.p} />
                  <span className="type-name min-w-0">{one.p?.name ?? "?"}</span>
                </p>
                <p className="mt-2 text-[0.875rem] text-pretty">{line()}</p>
              </>
            ) : (
              <p className="mt-2 text-[0.9375rem]">{none}</p>
            )}
          </Box>
        ))}
        <Box className="p-4 md:col-span-2 lg:p-5">
          <h3 className="font-semibold">{t("tournament.stillAlive")}</h3>
          <ol className="mt-3 space-y-2.5">
            {[{ label: t("tournament.funnelEntries"), n: total }, ...rounds.map((r) => ({ label: roundName(r.name), n: inAfter(r.idx) }))].map((f) => (
              <li key={f.label} className="flex items-center gap-3 text-[0.875rem] font-medium">
                <span className="w-24 shrink-0">{f.label}</span>
                <Bar share={f.n / total} className="flex-1" />
                <span className="w-7 shrink-0 text-right font-semibold tabular-nums">{f.n}</span>
              </li>
            ))}
          </ol>
        </Box>
      </div>

      <h3 className="type-head px-1">{t("tournament.roundByRound")}</h3>
      <div className="-mt-3 grid gap-4 md:grid-cols-2">
        {[...rounds].reverse().map((r) => {
          const list = picked.filter((x) => x.r.id === r.id).sort((a, b) => b.entries.length - a.entries.length || (a.p?.name ?? "").localeCompare(b.p?.name ?? ""))
          const n = list.reduce((sum, x) => sum + x.entries.length, 0)
          const [entering, survived] = [inAfter(r.idx - 1), inAfter(r.idx)]
          return (
            <Box key={r.id} className="p-4 lg:p-5">
              <div className="flex flex-wrap items-baseline justify-between gap-x-3">
                <h4 className="type-name">{roundName(r.name)}</h4>
                <span className="text-[0.875rem] text-chalk-dim">{t("tournament.picksCount", { count: n })}</span>
              </div>
              <p className="mt-1 text-[0.875rem]">
                {t("tournament.survival")}{" "}
                <span className="font-semibold tabular-nums">
                  {list.some((x) => !x.res) ? t("tournament.chipPending") : `${survived}/${entering} · ${percent(survived, entering)}`}
                </span>
              </p>
              {n === 0 ? (
                <p className="mt-3 border-t border-white/15 pt-3 text-[0.9375rem]">{t("tournament.noPicksRound")}</p>
              ) : (
                <ol className="mt-3 space-y-3 border-t border-white/15 pt-3">
                  {list.map(({ p, pid, entries, res }) => (
                    <li key={pid} className="text-[0.9375rem]">
                      <div className="flex items-baseline justify-between gap-3">
                        <span className={cn("min-w-0 flex-1 font-semibold", res === "lost" && "font-medium text-chalk-dim")}>
                          {flagEmoji(p?.country)} <span className={cn(res === "lost" && "line-through")}>{p?.name ?? "?"}</span>
                          {res === "lost" && <span className="sr-only">{t("tournament.outSr")}</span>}
                        </span>
                        <span className="shrink-0 text-[0.875rem] tabular-nums">
                          {entries.length} · {percent(entries.length, n)}
                        </span>
                      </div>
                      <Bar share={entries.length / n} dim={res === "lost"} className="mt-1.5" />
                    </li>
                  ))}
                </ol>
              )}
            </Box>
          )
        })}
      </div>
    </div>
  )
}
