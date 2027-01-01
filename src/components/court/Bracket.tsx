import { ChevronRight } from "lucide-react"

import { Flag } from "@/components/court/PlayerLabel"
import { locale, roundName, t } from "@/lib/i18n"
import type { Match, Player, Round } from "@/lib/supabase"
import { cn } from "@/lib/utils"

const SLOT_H = 104 // px per first-round slot
const nextPow2 = (n: number) => 2 ** Math.ceil(Math.log2(Math.max(1, n)))

/**
 * The draw as a bracket: rounds as columns, matches ordered by position.
 * Slot p of round k+1 is fed by slots 2p-1 and 2p of round k; a missing match is an empty slot
 * (its players are the winners of the two feeding matches, when known).
 * `projected` fills the bracket with my picks: a player picked for round k must win every match up to k, so he is
 * drawn as the winner of those slots, and fills the empty slots after them. Only real results are styled as results
 * (bold winner, dimmed loser, score); a prediction is only the lighter row of my picks, so the two never look alike.
 * Put it in a box that scrolls and is a container (@container): two rounds side by side on a phone, all of them on a computer.
 * `before`: the round just before the first column (when the bracket starts later), to fill that column's players.
 */
export function Bracket({
  rounds,
  matches,
  playerById,
  drawSize,
  pickByRound,
  projected,
  before,
}: {
  rounds: Round[]
  matches: Match[]
  playerById: Map<string, Player>
  drawSize: number
  /** Current user's pick per round id. */
  pickByRound: Map<string, string>
  /** Predicted winner per slot, keyed "<round id>:<position>". */
  projected?: Map<string, string>
  before?: Round
}) {
  const byRound = new Map<string, Map<number, Match>>()
  for (const m of matches) {
    if (!m.position) continue
    if (!byRound.has(m.round_id)) byRound.set(m.round_id, new Map())
    byRound.get(m.round_id)!.set(m.position, m)
  }
  // First-round slots: from the draw size and the positions actually used.
  let first = nextPow2(drawSize) / 2
  rounds.forEach((r, k) => {
    for (const pos of byRound.get(r.id)?.keys() ?? []) first = Math.max(first, nextPow2(pos) * 2 ** k)
  })
  const cols = rounds.slice(0, Math.log2(first) + 1).map((r, k) => ({ r, slots: first / 2 ** k }))

  // Walk the rounds in order so a derived slot can read the winners of the round before.
  const slotsByCol: Slot[][] = []
  cols.forEach(({ r, slots }, k) => {
    const out: Slot[] = []
    for (let p = 1; p <= slots; p++) {
      const m = byRound.get(r.id)?.get(p)
      const ahead = projected?.get(`${r.id}:${p}`)
      if (m) out.push({ p1: m.player1_id, p2: m.player2_id, m, ahead })
      else {
        // Real winner of the feeding slot, else my predicted one. The first column reads them from `before`.
        const prev = slotsByCol[k - 1]
        const feeder = (i: number) =>
          prev ? prev[i] : before ? { m: byRound.get(before.id)?.get(i + 1), ahead: projected?.get(`${before.id}:${i + 1}`) } : undefined
        const fed = (i: number) => {
          const f = feeder(i)
          return f?.m?.winner_id ?? f?.ahead ?? null
        }
        out.push({ p1: fed(2 * p - 2), p2: fed(2 * p - 1), ahead })
      }
    }
    slotsByCol.push(out)
  })

  return (
    <div className="flex w-max min-w-full">
      {cols.map(({ r }, k) => (
        <div key={r.id} className="max-w-[24rem] shrink-0 grow basis-[max(10.5rem,50cqi)] lg:basis-44">
          <h3 className="mb-1 pr-6 text-center text-[0.875rem] font-semibold">{roundName(r.name)}</h3>
          <ol className="flex flex-col" style={{ height: first * SLOT_H }}>
            {slotsByCol[k].map((s, i) => (
              <li key={i} data-slot={`${r.id}:${i + 1}`} className={cn("relative flex flex-1 items-center", k < cols.length - 1 && "pr-6")}>
                {/* The lines to the next match: half of the elbow, then what comes out of it. */}
                {k < cols.length - 1 && (
                  <span aria-hidden="true" className={cn("absolute right-3 h-1/2 w-3 border-r-[1.5px] border-white/40", i % 2 === 0 ? "top-1/2 rounded-tr-[3px] border-t-[1.5px]" : "bottom-1/2 rounded-br-[3px] border-b-[1.5px]")} />
                )}
                {k > 0 && <span aria-hidden="true" className="absolute top-1/2 -left-3 w-3 border-t-[1.5px] border-white/40" />}
                <MatchBox s={s} playerById={playerById} pick={pickByRound.get(r.id)} />
              </li>
            ))}
          </ol>
        </div>
      ))}
    </div>
  )
}

type Slot = {
  p1: string | null
  p2: string | null
  m?: Match
  /** My predicted winner of this slot. */
  ahead?: string
}

/** A match: when it is played, then the two players. The winner in bold with the games of each set, my pick on a lighter row. */
function MatchBox({ s, playerById, pick }: { s: Slot; playerById: Map<string, Player>; pick?: string }) {
  const m = s.m
  const done = m?.status === "done" && !!m.winner_id
  const bye = m?.score?.toLowerCase() === "bye"
  // The winner's games first: "6-4 3-6 7-6(5)", then maybe a word: "ret.".
  const parts = m?.score?.split(/\s+/) ?? []
  const sets = done ? parts.flatMap((x) => [...x.matchAll(/^(\d+)-(\d+)(?:\((\d+)\))?$/g)]) : []
  const word = done && !bye ? parts.filter((x) => !/^\d+-\d+/.test(x)).join(" ") : m?.status === "live" ? m.score : null
  const day = m?.scheduled_at && new Date(m.scheduled_at).toLocaleDateString(locale(), { day: "numeric", month: "short" })
  const head = bye ? t("bracket.bye") : [m?.status === "live" ? t("bracket.live") : (day ?? t("common.dateTbd")), word].filter(Boolean).join(" · ")
  // My predicted winner, when he is in this match and it isn't played yet.
  const aheadHere = !done && !!s.ahead && (s.p1 === s.ahead || s.p2 === s.ahead)

  const row = (pid: string | null) => {
    const p = pid ? playerById.get(pid) : undefined
    const won = done && pid === m!.winner_id
    const lost = done && !!pid && !won
    const mine = !!pid && (pid === pick || pid === s.ahead)
    return (
      <div className={cn("flex h-7 items-center gap-1 px-2 text-[0.875rem] [font-stretch:88%]", won && "font-bold", ((lost && !mine) || !p) && "text-chalk-dim", mine && "bg-white/17")}>
        {p ? (
          <>
            <Flag code={p.country} />
            <span className={cn("min-w-0 truncate", lost && mine && "line-through")} title={p.name}>
              {p.name.split(" ").slice(1).join(" ") || p.name}
            </span>
            {p.seed && <span className="shrink-0 text-[0.8125rem] font-medium text-chalk-dim tabular-nums">[{p.seed}]</span>}
            {won && <span className="sr-only">{t("bracket.won")}</span>}
            <span className="ml-auto flex shrink-0 tabular-nums">
              {sets.map(([, winner, loser, tie], i) => (
                <span key={i} className="w-[15px] text-center">
                  {won ? winner : loser}
                  {/* The tie-break figure goes with the lower number of the set. */}
                  {tie && Number(won ? winner : loser) < Number(won ? loser : winner) && <sup className="text-[0.5625rem]">{tie}</sup>}
                </span>
              ))}
            </span>
            {aheadHere && pid === s.ahead && <ChevronRight aria-label={t("bracket.throughPlanned")} className="size-3.5 shrink-0" />}
          </>
        ) : (
          t("bracket.tbd")
        )}
      </div>
    )
  }
  return (
    <div className={cn("w-full min-w-0 overflow-clip rounded-xl bg-(--tone)", !m && "border border-dashed border-white/45")}>
      <p className="truncate bg-white/6 px-2 py-1 text-[0.875rem] leading-tight [font-stretch:88%] font-semibold text-chalk-dim tabular-nums">{head}</p>
      {(!bye || s.p1) && row(s.p1)}
      {!bye && <div className="mx-2 border-t border-white/15" />}
      {(!bye || !s.p1) && row(s.p2)}
    </div>
  )
}

/** What the marks say: bold is a real result, a lighter row is my pick (with ▸ when it's only my prediction). */
export function BracketLegend({ predicted = false }: { predicted?: boolean }) {
  return (
    <div className="flex flex-wrap items-center gap-x-4 gap-y-1 text-[0.875rem]">
      <strong className="font-bold">{t("tournament.legendReal")}</strong>
      <span className="rounded-md bg-white/17 px-1.5 py-0.5">{t("tournament.legendMine")}</span>
      {predicted && (
        <span className="inline-flex items-center gap-1">
          <ChevronRight className="size-3.5" aria-hidden="true" />
          {t("tournament.legendPredicted")}
        </span>
      )}
    </div>
  )
}
