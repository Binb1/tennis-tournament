import { useState } from "react"

import { ChipButton, ResultTag, TextTabs } from "@/components/court/AppShell"
import { Bracket, BracketLegend } from "@/components/court/Bracket"
import { MatchLine, PlayerName } from "@/components/court/PlayerLabel"
import { inPlayFrom, type Data, type Derived } from "@/components/tournament/data"
import { Message } from "@/components/tournament/Parts"
import { Recap } from "@/components/tournament/Recap"
import { roundName, roundShort, t } from "@/lib/i18n"
import { formatDate, type Round } from "@/lib/supabase"
import { cn } from "@/lib/utils"

type DrawFilter = "all" | "todo" | "won" | "lost"

/** Every round in one capsule, always all visible. */
function RoundStrip({ rounds, value, onChange }: { rounds: Round[]; value: string; onChange: (id: string) => void }) {
  return (
    <div role="radiogroup" aria-label={t("tournament.rounds")} className="grid rounded-full bg-black/30 p-1 lg:min-w-[40rem]" style={{ gridTemplateColumns: `repeat(${rounds.length}, minmax(0, 1fr))` }}>
      {rounds.map((r) => (
        <button
          key={r.id}
          role="radio"
          aria-checked={r.id === value}
          onClick={() => onChange(r.id)}
          className="h-11 truncate rounded-full px-1 text-[0.9375rem] font-medium text-white/85 hover:text-white aria-checked:bg-white/20 aria-checked:font-bold aria-checked:text-white aria-checked:inset-ring aria-checked:inset-ring-white/40"
        >
          <span aria-hidden="true" className="lg:hidden">
            {roundShort(r.name)}
          </span>
          <span className="max-lg:sr-only">{roundName(r.name)}</span>
        </button>
      ))}
    </div>
  )
}

/** "Official draw" tab: who is in each round, or the draw as a tree from that round on. */
export function Draw({ data, d }: { data: Data; d: Derived }) {
  const [roundId, setRoundId] = useState<string>()
  const [filter, setFilter] = useState<DrawFilter>("all")
  const [view, setView] = useState<"list" | "tree">("list")
  const { rounds } = data
  if (rounds.length === 0) return <Message>{t("tournament.drawNotPublished")}</Message>
  // At first the list shows the round to pick for, and the tree starts at the round in play.
  const chosen = rounds.find((r) => r.id === roundId)
  const round = chosen ?? (view === "tree" ? rounds[inPlayFrom(data)] : (d.currentRound ?? rounds[rounds.length - 1]))
  const from = rounds.indexOf(round)

  const prev = d.roundByIdx.get(round.idx - 1)
  const inRound = data.players
    .filter((p) => (d.lostRound.get(p.id) ?? Infinity) >= round.idx)
    .filter((p) => !prev || d.result.get(`${p.id}:${prev.id}`) === "won")
    .map((p) => ({ p, res: d.result.get(`${p.id}:${round.id}`) ?? null }))
    .sort((a, b) => (a.p.seed ?? 999) - (b.p.seed ?? 999) || a.p.name.localeCompare(b.p.name))
  const keyOf = (res: "won" | "lost" | null): DrawFilter => res ?? "todo"
  const count = (f: DrawFilter) => (f === "all" ? inRound.length : inRound.filter((x) => keyOf(x.res) === f).length)
  const shown = inRound.filter((x) => filter === "all" || keyOf(x.res) === filter)
  const filters: [DrawFilter, string][] = [
    ["all", t("tournament.filterAll")],
    ["todo", t("tournament.filterTodo")],
    ["won", t("tournament.filterWon")],
    ["lost", t("tournament.filterLost")],
  ]

  return (
    <div className="space-y-4">
      <Recap data={data} d={d} />
      <div className="flex flex-col gap-3 lg:flex-row-reverse lg:items-center lg:justify-between">
        <TextTabs
          label={t("tournament.drawView")}
          value={view}
          onChange={setView}
          options={[
            ["list", t("tournament.viewList")],
            ["tree", t("tournament.viewTree")],
          ]}
          className="px-1"
        />
        <RoundStrip rounds={rounds} value={round.id} onChange={setRoundId} />
      </div>

      {view === "tree" ? (
        data.matches.length === 0 ? (
          <Message>{t("tournament.noMatches")}</Message>
        ) : (
          <>
            <div className="flex flex-wrap items-center justify-between gap-x-6 gap-y-2 px-1">
              <p className="text-[0.9375rem] text-pretty">{t("tournament.drawHint")}</p>
              <BracketLegend />
            </div>
            {/* Keyed by the start round: a new start remounts the box, so it starts scrolled to the left. */}
            <div key={from} className="@container -mx-4 overflow-x-auto overscroll-x-contain px-4">
              <Bracket
                rounds={rounds.slice(from)}
                before={rounds[from - 1]}
                matches={data.matches}
                playerById={d.playerById}
                drawSize={Math.max(2, data.t.draw_size / 2 ** from)}
                pickByRound={d.myPicks}
              />
            </div>
          </>
        )
      ) : (
        <>
          <p className="px-1 text-[0.9375rem]">{t("tournament.drawCount", { count: inRound.length, date: formatDate(round.locks_at, true) })}</p>
          {inRound.length === 0 ? (
            <Message>{t("tournament.noQualified")}</Message>
          ) : (
            <>
              <div role="group" aria-label={t("tournament.filterPlayers")} className="tabs px-1">
                {filters.map(([f, label]) => (
                  <ChipButton key={f} aria-pressed={filter === f} onClick={() => setFilter(f)} className="gap-1.5 text-[1rem]">
                    {label} <span className="tabular-nums">{count(f)}</span>
                  </ChipButton>
                ))}
              </div>
              {shown.length === 0 ? (
                <Message>{t("tournament.noPlayerInFilter")}</Message>
              ) : (
                // The lines between the rows are the gaps of the grid.
                <ul className="card grid grid-cols-1 overflow-clip before:z-1 md:grid-cols-2 xl:grid-cols-3">
                  {shown.map(({ p, res }) => (
                    <li key={p.id} className="border-white/16 shadow-[0_-1px_0_rgb(255_255_255/0.16)] md:border-r">
                      <div className="flex min-h-14 items-center gap-3 px-4 py-2">
                        <span className="min-w-0 flex-1">
                          <span className="flex items-baseline gap-2">
                            <PlayerName p={p} className={cn("[&>span]:whitespace-normal", res === "lost" ? "font-medium text-chalk-dim line-through" : "font-semibold")} />
                            {p.seed && <span className="shrink-0 text-[0.8125rem] text-chalk-dim tabular-nums">[{p.seed}]</span>}
                          </span>
                          <MatchLine m={d.matchOf.get(`${round.id}:${p.id}`)} pid={p.id} playerById={d.playerById} wrap />
                        </span>
                        <ResultTag result={res} />
                      </div>
                    </li>
                  ))}
                </ul>
              )}
            </>
          )}
        </>
      )}
    </div>
  )
}
