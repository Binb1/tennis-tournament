import { useState, type ReactNode } from "react"

import { Box, ErrorBox, Note, SearchInput } from "@/components/court/AppShell"
import { MatchLine } from "@/components/court/PlayerLabel"
import { roundAt, shortName, type Data, type Derived } from "@/components/tournament/data"
import { FlagDisc, LockLine } from "@/components/tournament/Parts"
import { track } from "@/lib/analytics"
import { dbError, roundName, t } from "@/lib/i18n"
import { supabase, type Player, type Round } from "@/lib/supabase"
import { cn } from "@/lib/utils"

const bySeed = (a: Player, b: Player) => (a.seed ?? 999) - (b.seed ?? 999) || a.name.localeCompare(b.name)

/** The list is long: what went wrong comes to the middle of the screen. */
const show = (el: HTMLElement | null) => el?.scrollIntoView({ block: "center" })

/** A player in a list: flag, name, seed, and what there is to say about him. */
function PlayerRow({ p, out = false, end, children }: { p: Player; out?: boolean; end?: ReactNode; children?: ReactNode }) {
  return (
    <>
      <FlagDisc player={p} className={cn(out && "opacity-60")} />
      <span className="min-w-0 flex-1">
        <span className={cn("block font-semibold [overflow-wrap:anywhere]", out && "font-medium text-chalk-dim line-through decoration-1")}>
          {p.name}
          {p.seed && <span className="ml-1.5 inline-block text-[0.8125rem] font-medium text-chalk-dim">[{p.seed}]</span>}
        </span>
        {children}
      </span>
      <span className="shrink-0 text-right text-[0.8125rem] text-chalk-dim tabular-nums">{end || (p.ranking && `#${p.ranking}`)}</span>
    </>
  )
}
const ROW = "flex min-h-[3.75rem] w-full items-center gap-3 px-4 py-2.5 text-left"

/** The one I have, with the way to remove him. */
function Mine({ p, title, remove, busy, onRemove, children }: { p?: Player; title: string; remove: string; busy: boolean; onRemove: () => void; children?: ReactNode }) {
  if (!p) return null
  return (
    <Box>
      <div className={ROW}>
        <PlayerRow p={p} end={<span className="capsule">{title}</span>}>
          {children}
        </PlayerRow>
      </div>
      <button onClick={onRemove} disabled={busy} className="text-action mx-4 mb-1">
        {remove}
      </button>
    </Box>
  )
}

/** The save that is running ("clear", or the id of the player), kept by the page around: it stays as it is until the answer. */
export type Saving = { saving: string | null; setSaving: (saving: string | null) => void }

/** Search + the draw for one open round. Tap a player to pick him (saved right away). */
export function PlayerPicker({
  data,
  d,
  round,
  saving,
  setSaving,
  onChanged,
  onPicked,
}: Saving & {
  data: Data
  d: Derived
  round: Round
  onChanged: () => Promise<void>
  /** After a successful pick. */
  onPicked?: () => void
}) {
  const [error, setError] = useState<string | null>(null)
  const [q, setQ] = useState("")
  const [showOut, setShowOut] = useState(false)
  const pickedId = d.myPicks.get(round.id)
  const planned = round.id !== d.currentRound?.id

  // My picks in the other rounds of my path.
  const others = data.rounds.flatMap((r) => {
    const pid = r.id === round.id ? undefined : d.myPicks.get(r.id)
    return pid ? [{ r, pid }] : []
  })
  // Both must win up to the round they meet in: one of the two picks is a sure loss.
  const clashes = (p: Player) => others.filter((o) => o.pid !== p.id && (d.meetRound(p.id, o.pid) ?? Infinity) <= Math.min(round.idx, o.r.idx))
  // Later open rounds whose pick can't survive this one: picking here removes them.
  const dropped = (p: Player) => clashes(p).filter((o) => o.r.idx > round.idx && !d.locked(o.r))
  // `why`: he can't be picked. `notes`: he can, but it changes other open rounds. The round being picked comes first:
  // only locked rounds block; a plan in another open round moves here (make_pick, migration 0018), a later pick he
  // meets is removed, an earlier one is flagged.
  const reason = (p: Player): { why?: string; notes: string[] } => {
    const lost = d.lostRound.get(p.id)
    if (lost === 0) return { why: t("tournament.withdrawn"), notes: [] }
    if (lost) return { why: t("tournament.outAt", { round: roundAt(d, lost) }), notes: [] }
    if (d.exempt(p.id, round)) return { why: t("tournament.byeAt", { round: roundName(round.name) }), notes: [] }
    const used = others.find((o) => o.pid === p.id)
    if (used && d.locked(used.r)) return { why: t("tournament.usedAt", { round: roundName(used.r.name) }), notes: [] }
    const named = (key: "tournament.clashAt" | "tournament.removesPick", o: { r: Round; pid: string }) =>
      t(key, { player: shortName(d.playerById.get(o.pid)?.name ?? ""), round: roundName(o.r.name) })
    const all = clashes(p)
    const blocking = all.find((o) => d.locked(o.r))
    if (blocking) return { why: named("tournament.clashAt", blocking), notes: [] }
    return {
      notes: [
        ...(used ? [t("tournament.movesHere", { round: roundName(used.r.name) })] : []),
        ...all.map((o) => named(o.r.idx > round.idx ? "tournament.removesPick" : "tournament.clashAt", o)),
      ],
    }
  }
  const needle = q.trim().toLowerCase()
  const all = data.players
    .filter((p) => p.id !== pickedId && (!needle || p.name.toLowerCase().includes(needle)))
    .map((p) => ({ p, ...reason(p) }))
    .sort((a, b) => Number(!!a.why) - Number(!!b.why) || bySeed(a.p, b.p))
  // The ones who can't be picked (mostly already out) stay folded, unless searched for.
  const hidden = needle ? 0 : all.filter((x) => x.why).length
  const list = showOut || needle ? all : all.filter((x) => !x.why)

  async function clear() {
    setSaving("clear")
    setError(null)
    const { error } = await supabase.rpc("clear_pick", { p_round_id: round.id })
    if (error) setError(dbError(error.message))
    else await onChanged()
    setSaving(null)
  }
  async function pick(p: Player) {
    const hadPick = !!pickedId
    const drop = dropped(p)
    setSaving(p.id)
    setError(null)
    let { error } = await supabase.rpc("make_pick", { p_round_id: round.id, p_player_id: p.id })
    if (!error) {
      const res = await Promise.all(drop.map((o) => supabase.rpc("clear_pick", { p_round_id: o.r.id })))
      error = res.find((r) => r.error)?.error ?? null
    }
    if (error) setError(dbError(error.message))
    await onChanged()
    setSaving(null)
    if (!error) {
      track("pick_made", { tournament_id: data.t.id, round_name: round.name, is_change: hadPick })
      onPicked?.()
    }
  }

  return (
    <section className="space-y-4">
      <Box className="p-4">
        <LockLine round={round} points={d.pointsOf(round)} planned={planned} toDo={!planned && !pickedId} />
        <p className="mt-3 border-t border-white/15 pt-3 text-[0.8125rem] text-pretty">
          {!pickedId && `${t(planned ? "tournament.canPrepare" : "tournament.noPickYet")} `}
          {t(round.idx === 1 ? "tournament.lockFirst" : "tournament.lockRound")}
        </p>
      </Box>
      {error && (
        <div ref={show}>
          <ErrorBox message={error} />
        </div>
      )}
      {pickedId && d.lostRound.has(pickedId) && <Note todo>{t("tournament.playerOutChange")}</Note>}
      <Mine
        p={d.playerById.get(pickedId ?? "")}
        title={t("tournament.myPick")}
        remove={saving === "clear" ? "…" : t("tournament.removePick")}
        busy={!!saving}
        onRemove={clear}
      >
        <MatchLine m={d.matchOf.get(`${round.id}:${pickedId}`)} pid={pickedId ?? ""} playerById={d.playerById} wrap />
      </Mine>
      <SearchInput value={q} onChange={setQ} placeholder={t("tournament.searchPlayer")} />
      <ul className="card hairlines">
        {list.map(({ p, why, notes }) => (
          <li key={p.id}>
            <button disabled={!!why || !!saving} onClick={() => pick(p)} className={cn(ROW, why ? "cursor-not-allowed" : "hover:bg-white/8", saving === p.id && "opacity-60")}>
              <PlayerRow p={p} out={!!why} end={saving === p.id && "…"}>
                {why ? (
                  <span className="block text-[0.8125rem]">{why}</span>
                ) : (
                  <MatchLine m={d.matchOf.get(`${round.id}:${p.id}`)} pid={p.id} playerById={d.playerById} wrap />
                )}
                {notes.map((n) => (
                  <span key={n} className="capsule mt-1 max-w-full px-2 py-1 whitespace-normal">
                    {n}
                  </span>
                ))}
              </PlayerRow>
            </button>
          </li>
        ))}
        {list.length === 0 && <li className="p-4">{t("tournament.noPlayer")}</li>}
      </ul>
      {hidden > 0 && (
        <button onClick={() => setShowOut(!showOut)} aria-expanded={showOut} className="text-action">
          {t(showOut ? "tournament.hideUnavailable" : "tournament.showUnavailable", { count: hidden })}
        </button>
      )}
    </section>
  )
}

/** The player who wins the title: changeable until round 1 locks. */
export function ChampionPicker({ data, d, saving, setSaving, onChanged, onPicked }: Saving & { data: Data; d: Derived; onChanged: () => Promise<void>; onPicked: () => void }) {
  const [q, setQ] = useState("")
  const [error, setError] = useState<string | null>(null)
  const pid = d.championOf.get(d.myEntry!.id)

  async function save(playerId: string | null) {
    setSaving(playerId ?? "clear")
    setError(null)
    const { error } = await supabase.rpc("set_champion_pick", { p_tournament_id: data.t.id, p_player_id: playerId })
    if (error) setError(dbError(error.message))
    else {
      await onChanged()
      onPicked()
    }
    setSaving(null)
  }

  const needle = q.trim().toLowerCase()
  const list = data.players.filter((p) => p.id !== pid && !d.lostRound.has(p.id) && (!needle || p.name.toLowerCase().includes(needle))).sort(bySeed)

  return (
    <section className="space-y-4">
      <p className="text-[0.9375rem] text-pretty">{t("tournament.championEditable")}</p>
      {error && (
        <div ref={show}>
          <ErrorBox message={error} />
        </div>
      )}
      <Mine
        p={d.playerById.get(pid ?? "")}
        title={t("tournament.myPick")}
        remove={saving === "clear" ? "…" : t("tournament.remove")}
        busy={!!saving}
        onRemove={() => save(null)}
      />
      <SearchInput value={q} onChange={setQ} placeholder={t("tournament.searchPlayer")} />
      <ul className="card hairlines">
        {list.map((p) => (
          <li key={p.id}>
            <button disabled={!!saving} onClick={() => save(p.id)} className={cn(ROW, "hover:bg-white/8", saving === p.id && "opacity-60")}>
              <PlayerRow p={p} end={saving === p.id && "…"} />
            </button>
          </li>
        ))}
        {list.length === 0 && <li className="p-4">{t("tournament.noPlayer")}</li>}
      </ul>
    </section>
  )
}
