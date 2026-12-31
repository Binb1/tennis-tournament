import { useEffect, useRef, useState, type CSSProperties, type ReactNode, type RefObject } from "react"
import { ChevronRight } from "lucide-react"

import { Box, ChalkButton, Note, Tag, TextTabs } from "@/components/court/AppShell"
import { StakeCard } from "@/components/court/PointsStake"
import { Flag, formatMatchTime } from "@/components/court/PlayerLabel"
import { PixelNetFault, PixelWin } from "@/components/pixel/Animations"
import { CHIP_LABEL, openRoundsOf, roundAt, shortName, type Data, type Derived, type TrailStep } from "@/components/tournament/data"
import { MyBracket } from "@/components/tournament/MyBracket"
import { BigWord, FlagDisc, HalfCourt, LiveDot, LockLine, Message, Part, Sheet, Statement } from "@/components/tournament/Parts"
import { ChampionPicker, PlayerPicker } from "@/components/tournament/Picker"
import { flagEmoji } from "@/lib/flags"
import { roundName, roundShort, t } from "@/lib/i18n"
import { bonusPoints } from "@/lib/scoring"
import { readSeen, writeSeen } from "@/lib/seen"
import type { Round } from "@/lib/supabase"
import { formatLeft, useNow } from "@/lib/time"
import { cn, lessMotion } from "@/lib/utils"

/** "Davidovich Fokina". */
const familyName = (name: string) => name.trim().split(/\s+/).slice(1).join(" ") || name

/** "My picks" tab: the round to pick for on my half of the court, my run, the champion, then what is at stake. */
export function MyPick({ data, d, onChanged, onPlan }: { data: Data; d: Derived; onChanged: () => Promise<void>; onPlan: () => void }) {
  const [sheet, setSheet] = useState<string | null>(null)
  const [saving, setSaving] = useState<string | null>(null)
  const courtButton = useRef<HTMLButtonElement>(null)
  const [view, setView] = useState<"list" | "tree">("list")
  const { t: tn, rounds } = data
  const openRounds = openRoundsOf(data, d)
  const round = openRounds[0]
  const alive = d.myStatus?.alive ?? true
  const drawn = data.players.length > 0

  const stake = !tn.test && rounds.length > 0 && (
    <StakeCard
      category={tn.category}
      rounds={rounds}
      scored={d.myEntry && tn.status !== "registration" ? data.myPoints : undefined}
      about={
        <>
          <Flag code={tn.country} /> {tn.tour} · {t("tournament.entries", { count: data.entries.length })}
        </>
      }
    />
  )
  if (!d.myEntry || !drawn) {
    return (
      <div className="grid items-start gap-6 lg:grid-cols-2">
        {!d.myEntry ? (
          <Message>{t(tn.status === "registration" ? "tournament.joinFirst" : "tournament.notJoined")}</Message>
        ) : (
          <Box className="p-4 lg:p-6">
            <p className="text-[1.0625rem]">{t("tournament.drawNotPublished")}</p>
            {round && (
              <div className="mt-4 border-t border-white/15 pt-4">
                <LockLine round={round} points={d.pointsOf(round)} />
              </div>
            )}
          </Box>
        )}
        {stake}
      </div>
    )
  }

  const past = d.trail(d.myEntry.id).filter((s) => d.locked(s.round))
  // Nothing left to pick: the court shows the one who is playing.
  const inPlay = alive && !round ? past.findLast((s) => s.state === "pending") : undefined
  // Queued players who lost before their round: that pick is a loss unless changed before the lock.
  const stale = alive ? openRounds.filter((r) => d.lostRound.has(d.myPicks.get(r.id) ?? "")) : []
  // The round on the court doesn't come back in the run.
  const later = alive ? openRounds.slice(1) : []
  const fillAll = (
    <button onClick={onPlan} className="flex min-h-14 w-full items-center gap-3 px-4 py-2.5 text-left font-semibold hover:bg-white/8 lg:px-5">
      <span className="flex-1">{t("tournament.fillAll")}</span>
      <span className="text-chalk-dim tabular-nums">
        {openRounds.filter((r) => d.myPicks.has(r.id)).length}/{openRounds.length}
      </span>
      <ChevronRight aria-hidden="true" className="size-5 text-white/75" />
    </button>
  )
  const run = past.length + later.length > 0 && (
    <Part
      title={t("tournament.myPath")}
      aside={
        alive &&
        round && (
          <TextTabs
            label={t("tournament.myPicksView")}
            value={view}
            onChange={setView}
            options={[
              ["list", t("tournament.viewList")],
              ["tree", t("tournament.viewBracket")],
            ]}
          />
        )
      }
      className="order-2"
    >
      {view === "tree" && alive && round ? (
        <>
          <MyBracket data={data} d={d} round={round} boxClassName="max-h-[70svh]" />
          {later.length > 0 && <Box className="mt-4 overflow-clip">{fillAll}</Box>}
        </>
      ) : (
        <RunList data={data} d={d} past={past} later={later} onSelect={setSheet} fillAll={fillAll} />
      )}
    </Part>
  )
  const toPick = rounds.find((r) => r.id === sheet && !d.locked(r))
  const close = () => setSheet(null)
  const picked = () => {
    close()
    // The court has a new button now: the focus can't go back to the one that opened the window.
    if (sheet === round?.id) requestAnimationFrame(() => courtButton.current?.focus())
  }

  return (
    <div className="flex flex-col gap-6 lg:grid lg:grid-cols-[minmax(0,1.1fr)_minmax(0,1fr)] lg:items-start lg:gap-8">
      <div className="contents lg:flex lg:flex-col lg:gap-6">
        <div className="order-1 space-y-4">
          {!alive ? (
            <Box className="p-4 lg:p-6">
              <Statement title={t("tournament.eliminated")}>
                {t("tournament.eliminatedAt", { round: roundAt(d, d.myStatus!.eliminated_round!) })}
              </Statement>
            </Box>
          ) : tn.status === "finished" ? (
            <Box className="p-4 lg:p-6">
              <Statement title={t("tournament.winner")}>{t("tournament.wonBody")}</Statement>
            </Box>
          ) : round || inPlay ? (
            <PickCourt d={d} round={round ?? inPlay!.round} onPick={round && (() => setSheet(round.id))} buttonRef={courtButton} />
          ) : (
            <Message>{t("tournament.noOpenRound")}</Message>
          )}
          {stale.length > 0 && (
            <Note todo role="alert">
              {t("tournament.stale", { rounds: stale.map((r) => roundName(r.name)).join(", ") })}
            </Note>
          )}
        </div>
        <Champion data={data} d={d} onOpen={() => setSheet("champion")} />
        {run && stake && <div className="order-4">{stake}</div>}
      </div>
      {run || stake}

      {toPick && (
        <Sheet title={roundName(toPick.name)} busy={!!saving} onClose={close}>
          <PlayerPicker data={data} d={d} round={toPick} saving={saving} setSaving={setSaving} onChanged={onChanged} onPicked={picked} />
        </Sheet>
      )}
      {sheet === "champion" && d.championOpen && (
        <Sheet title={t("tournament.whoWins")} busy={!!saving} onClose={close}>
          <ChampionPicker data={data} d={d} saving={saving} setSaving={setSaving} onChanged={onChanged} onPicked={close} />
        </Sheet>
      )}
    </div>
  )
}

/** A round on my half of the court: my player with his name as big as it fits, or the button to choose him. Without `onPick`: he is playing. */
function PickCourt({ d, round, onPick, buttonRef }: { d: Derived; round: Round; onPick?: () => void; buttonRef: RefObject<HTMLButtonElement | null> }) {
  const p = d.playerById.get(d.myPicks.get(round.id) ?? "")
  const m = p && d.matchOf.get(`${round.id}:${p.id}`)
  const opp = m && d.playerById.get((m.player1_id === p.id ? m.player2_id : m.player1_id) ?? "")
  const points = `+${t("stake.pts", { n: d.pointsOf(round) })}`
  const name = (
    <h2>
      <BigWord className="[--size:1.5rem] lg:[--size:1.75rem]">{roundName(round.name)}</BigWord>
    </h2>
  )
  const beside = onPick ? (
    <LockLine round={round} toDo={!p} />
  ) : (
    <p className="flex items-center gap-2.5 font-semibold">
      <LiveDot /> {t("tournament.runInPlay")}
    </p>
  )
  if (!p) {
    const [title, ...rest] = t("tournament.noPickYet").split(/(?<=[.。])\s*/)
    return (
      <HalfCourt left={name} right={<p className="type-name [--size:1.5rem] lg:[--size:1.75rem]">{points}</p>} beside={beside}>
        <Statement title={title.replace(/[.。]$/, "")}>{rest.join(" ")}</Statement>
        <ChalkButton ref={buttonRef} onClick={onPick} className="mt-4 mb-2 min-h-[52px] w-full">
          {t("tournaments.pickPlayer")}
        </ChalkButton>
      </HalfCourt>
    )
  }
  const family = familyName(p.name)
  const above = family === p.name ? t("tournament.myPick") : p.name.split(" ")[0]
  const out = d.lostRound.has(p.id)
  const when = m && (m.status === "live" ? [t("match.live"), m.score] : [opp?.ranking && `#${opp.ranking}`, m.score ?? formatMatchTime(m.scheduled_at, false)]).filter(Boolean).join(" · ")
  return (
    <HalfCourt
      left={
        <>
          {name}
          <p className="text-[0.9375rem]">{points}</p>
        </>
      }
      right={
        m && (
          <>
            <p className="leading-6 font-semibold lg:text-[1.0625rem]">
              {t("match.vs", { opp: opp ? [flagEmoji(opp.country), familyName(opp.name)].filter(Boolean).join(" ") : t("match.tbd") })}
            </p>
            <p className="text-[0.9375rem] leading-snug max-[430px]:text-[0.875rem]">
              {m.status === "live" && <LiveDot className="mr-2" />}
              {when}
            </p>
          </>
        )
      }
      beside={beside}
    >
      <div key={p.id} className="animate-arrive pb-1 lg:pb-3">
        <div className="flex items-center gap-3">
          <FlagDisc player={p} className="lg:size-11 lg:text-[22px]" />
          <p className="type-name min-w-0 flex-1 whitespace-nowrap [--size:1.75rem] lg:[--size:2.125rem]" style={{ "--fit": `${(31 / above.length / 0.54).toFixed(1)}vw` } as CSSProperties}>
            {above}
            {p.ranking && <span className="font-sans text-[min(1.0625rem,4.2vw)] font-semibold max-[380px]:block min-[381px]:ml-2">#{p.ranking}</span>}
          </p>
          {/* The whole back of the court opens it. */}
          {onPick && (
            <button ref={buttonRef} onClick={onPick} className="capsule static min-h-9 px-3.5 text-[0.9375rem] after:absolute after:inset-0 focus-visible:outline-none focus-visible:after:rounded-b-[8px] focus-visible:after:outline-2 focus-visible:after:outline-white">
              {t("tournament.change")}
            </button>
          )}
        </div>
        <BigWord className={cn("mt-1.5 -ml-0.5 [--size:4.125rem] lg:mt-3 lg:[--size:6.5rem]", out && "text-chalk-dim line-through decoration-4")}>{family}</BigWord>
      </div>
    </HalfCourt>
  )
}

/**
 * My run, one row per round, each saying where it stands: played, locked and in play, or open until its lock (tap to pick
 * it). Rounds after an elimination aren't listed.
 */
function RunList({
  data,
  d,
  past,
  later,
  onSelect,
  fillAll,
}: {
  data: Data
  d: Derived
  past: TrailStep[]
  later: Round[]
  onSelect: (id: string) => void
  fillAll: ReactNode
}) {
  const now = useNow(30_000)
  const rows = [
    ...past.map((s) => ({ round: s.round, state: s.state, pid: s.player?.id })),
    ...later.map((r) => ({ round: r, state: "open" as const, pid: d.myPicks.get(r.id) })),
  ]
  // Two picks who meet before both rounds are won: the later one is flagged. The round on the court counts too.
  const mine = data.rounds.flatMap((r) => (d.myPicks.has(r.id) ? [{ round: r, pid: d.myPicks.get(r.id)! }] : []))
  // The last locked round: the result to wait for, animated once it is in.
  const latest = data.t.status === "live" ? data.rounds.findLast(d.locked)?.id : undefined
  return (
    <ol className="card hairlines overflow-clip before:z-1">
      {rows.map(({ round, state, pid }) => {
        const p = d.playerById.get(pid ?? "")
        const isOpen = state === "open"
        const clash = isOpen && p ? mine.find((o) => o.pid !== p.id && o.round.idx < round.idx && (d.meetRound(p.id, o.pid) ?? Infinity) <= o.round.idx) : undefined
        const m = p && d.matchOf.get(`${round.id}:${p.id}`)
        const opp = m && d.playerById.get((m.player1_id === p.id ? m.player2_id : m.player1_id) ?? "")
        const line = isOpen
          ? t("tournament.runLocksIn", { left: formatLeft(new Date(round.locks_at).getTime() - now, false) })
          : state === "pending"
            ? t("tournament.runInPlay")
            : p && opp && (state === "won" || state === "lost")
              ? [t(state === "won" ? "match.beat" : "match.beatenBy", { opp: familyName(opp.name) }), m?.score?.replaceAll("-", "\u2011")].filter(Boolean).join(" · ")
              : p && roundName(round.name)
        const result = round.id === latest && p ? d.pickResult(p.id, round) : undefined
        const end: ReactNode = isOpen ? (
          <ChevronRight aria-hidden="true" className="size-5 text-white/75" />
        ) : state === "pending" ? (
          <LiveDot className="mx-1" />
        ) : (
          <span className="block text-[0.9375rem] font-semibold first-letter:uppercase">{t(CHIP_LABEL[state])}</span>
        )
        const body = (
          <>
            <span className="type-name w-11 shrink-0 [--size:1.875rem]">
              <span aria-hidden="true">{roundShort(round.name)}</span>
              <span className="sr-only">{roundName(round.name)}</span>
            </span>
            {p && <FlagDisc player={p} />}
            <span className="min-w-0 flex-1">
              <span className={cn("block font-semibold text-balance", (state === "lost" || (isOpen && p && d.lostRound.has(p.id))) && "line-through decoration-1")}>{p?.name ?? roundName(round.name)}</span>
              {line && <span className="block text-[0.8125rem] text-chalk-dim">{line}</span>}
              {clash && (
                <span className="capsule mt-1 max-w-full px-2 py-1 whitespace-normal">
                  {t("tournament.clashAt", { player: shortName(d.playerById.get(clash.pid)?.name ?? ""), round: roundName(clash.round.name) })}
                </span>
              )}
            </span>
            <span className="shrink-0 text-right">{result ? <ResultMoment key={result} id={`${result}:pick:${d.myEntry!.id}:${round.id}`} result={result} word={end} /> : end}</span>
          </>
        )
        const row = "flex min-h-[4.25rem] w-full items-center gap-3 px-4 py-2.5 text-left lg:px-5"
        return (
          // Won or in play: in the light. The others are in the shade.
          <li key={round.id} className={cn(state !== "won" && state !== "pending" && "bg-black/30")}>
            {isOpen ? (
              <button onClick={() => onSelect(round.id)} className={cn(row, "hover:bg-white/8")}>
                {body}
              </button>
            ) : (
              <div className={row}>{body}</div>
            )}
          </li>
        )
      })}
      {later.length > 0 && <li className="bg-black/30">{fillAll}</li>}
    </ol>
  )
}

/**
 * My pick's result, played once per device in the place of its word: the player jumps for a win, the ball clips the net
 * for a loss. Its room is always kept, so the row does not move.
 */
function ResultMoment({ id, result, word }: { id: string; result: "won" | "lost"; word: ReactNode }) {
  const [playing, setPlaying] = useState(() => readSeen(id) == null && !lessMotion())
  useEffect(() => {
    writeSeen(id)
    const end = setTimeout(() => setPlaying(false), 2400)
    return () => clearTimeout(end)
  }, [id])
  return (
    <span className="relative block min-w-14">
      <span className={cn("block transition-opacity duration-300", playing && "opacity-0")}>{word}</span>
      {playing && (
        <span aria-hidden="true" className="absolute inset-0 flex items-center justify-end">
          {result === "won" ? <PixelWin className="w-14 shrink-0" /> : <PixelNetFault className="w-14 shrink-0" />}
        </span>
      )}
    </span>
  )
}

/**
 * "Qui gagne le titre ?": one player, changeable until round 1 locks, scored even after elimination
 * (migration 0014). Others' predictions show once round 1 locks (in the leaderboard).
 */
function Champion({ data, d, onOpen }: { data: Data; d: Derived; onOpen: () => void }) {
  const p = d.playerById.get(d.championOf.get(d.myEntry!.id) ?? "")
  if (!p && !d.championOpen) return null
  const result = p && d.championResult(p.id)
  const body = (
    <>
      {p && <FlagDisc player={p} />}
      <span className="min-w-0 flex-1">
        <span className="block font-semibold">{p?.name ?? t("tournament.pickChampion")}</span>
        <span className="block text-[0.8125rem] text-pretty text-chalk-dim">
          +{t("stake.pts", { n: bonusPoints(data.t.category) })} · {t("tournament.championCounts")}
        </span>
      </span>
      {!d.championOpen ? (
        <Tag tone="neutral">{t(result === "won" ? "shell.resultWon" : result === "lost" ? "shell.resultLost" : "shell.resultPending")}</Tag>
      ) : p ? (
        <Tag tone="neutral">{t("tournament.change")}</Tag>
      ) : (
        <ChevronRight aria-hidden="true" className="size-5 shrink-0 text-white/75" />
      )}
    </>
  )
  const row = "flex min-h-[4.25rem] w-full items-center gap-3 rounded-[inherit] px-4 py-2.5 text-left lg:px-6"
  return (
    <Part title={t("tournament.champion")} className="order-3">
      <Box>
        {d.championOpen ? (
          <button onClick={onOpen} className={cn(row, "hover:bg-white/8")}>
            {body}
          </button>
        ) : (
          <div className={row}>{body}</div>
        )}
      </Box>
    </Part>
  )
}
