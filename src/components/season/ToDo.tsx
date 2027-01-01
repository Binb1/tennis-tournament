import { Check } from "lucide-react"
import type { ReactNode } from "react"
import { Link } from "react-router-dom"

import { JoinButton, type Joining } from "@/components/season/Join"
import { flatOf, in3D } from "@/components/season/arenas"
import { Arena, Badge, Block, Dot, Name } from "@/components/season/Parts"
import type { Play } from "@/components/season/plays"
import { cardOf, crowdOf, entriesText, isMasters, isSlam, pathOf, shortDate, whenWords, wholeDay } from "@/components/season/season"
import { ErrorBox } from "@/components/court/AppShell"
import { roundName, roundShort, t as text } from "@/lib/i18n"
import { formatLeft } from "@/lib/time"
import { cn } from "@/lib/utils"

/** Not mine yet, or not started. */
const isAhead = ({ moment }: Play) => moment === "join" || moment === "next"

/** What to do now; under their own title, the tournaments to join, or the next one. */
export function ToDo({ plays, now, joining }: { plays: Play[]; now: number; joining: Joining }) {
  return (
    <>
      <Plays plays={plays.filter((p) => !isAhead(p))} now={now} joining={joining} />
      <Plays plays={plays.filter(isAhead)} now={now} joining={joining} />
    </>
  )
}

/** The first pick to make, the first tournament to join, or the next one, is the big card with the main action; everything else is a low card. */
function Plays({ plays, now, joining }: { plays: Play[]; now: number; joining: Joining }) {
  if (!plays.length) return null
  const [{ moment }] = plays
  const titles: Partial<Record<Play["moment"], string>> = { pick: text("tournaments.toDo"), join: text("tournaments.joinOpen"), next: text("tournaments.next") }
  const big = moment in titles
  const title = titles[moment] ?? (plays.some((p) => p.player || p.win) ? text("tournaments.yourPicks", { count: plays.length }) : text("tournaments.onNow"))
  return (
    <Block title={title} over={big}>
      <ul className="animate-arrive space-y-4">
        {plays.map((play, i) => (
          <li key={play.t.id}>
            {big && i === 0 ? <BigCard play={play} now={now} joining={joining} /> : <LowCard play={play} first={i === 0} joining={joining} />}
            {joining.failed?.id === play.t.id && <div className="mt-2"><ErrorBox message={joining.failed.message} /></div>}
          </li>
        ))}
      </ul>
    </Block>
  )
}

/** The time left, its first part to write big: ["4 h", "59 min"], ["42", "min"]. */
function leftParts(ms: number) {
  const left = ms < 60_000 ? text("time.minutes", { m: "<1" }) : formatLeft(ms, false)
  const [, big, small] = /^(<?\d+(?:\s?\D+(?=\d))?)\s?(.*)$/.exec(left)!
  return [big, text("tournaments.leftToPick", { left: small })]
}

/** When it starts: "Starts in", "4" big, "days"; "Starts", "tomorrow" big. */
function startParts(start: Date, now: number) {
  const when = whenWords(start, now)
  if (!when) return
  const [, lead, big, small] = /^(\D*)(\d+)\s?(.*)$/.exec(when) ?? [when, "", when, ""]
  return { lead: `${text("tournaments.starts")} ${lead}`, big, small }
}

/** The big card: what happens now, the time left, the main action, beside the stadium. A picture stands over its edges; a drawing stays in it. */
function BigCard({ play, now, joining }: { play: Play; now: number; joining: Joining }) {
  const { t, moment, round, left, win } = play
  const ahead = isAhead(play)
  const starts = ahead && t.start && startParts(t.start, now)
  const [big, small] = starts ? [starts.big, starts.small] : leftParts(left)
  return (
    <div className="card p-4 lg:flex lg:flex-row-reverse lg:items-center lg:justify-between lg:gap-8 lg:p-8" style={cardOf(t)}>
      <Link className="cover" to={pathOf(t)} aria-label={t.name} />
      <Arena
        t={t}
        crowd="full"
        px={[360, 600]}
        alive
        className={cn("-mx-3 -mt-20 mb-1 md:mx-auto md:max-w-[520px] short:mx-auto short:-mt-24 short:max-w-[240px] lg:mx-0 lg:min-w-0 lg:flex-1", in3D(t) || flatOf(t) ? "lg:-mt-24 lg:-mr-4 lg:-mb-8 lg:max-w-[580px]" : "lg:my-0 lg:max-w-[440px]")}
      />
      <div className="pointer-events-none relative lg:w-[380px] lg:shrink-0">
        <h3>
          <Name className="type-title short:[--size:1.875rem] lg:[--size:3rem]">{t.name}</Name>
        </h3>
        <p className="type-text mt-2 flex flex-wrap items-center gap-2">
          <Badge category={t.category} />
          {ahead ? t.start && wholeDay(t.start) : round && roundName(round.name)}
        </p>
        {t.entries > 0 && <p className="type-text mt-2">{entriesText(t)}</p>}
        <Win win={win} className="mt-2" />
        {starts && <p className="type-text mt-3">{starts.lead}</p>}
        {starts && !small ? (
          <p>
            <Name className={cn("type-title", big.includes(" ") ? "[--size:3.25rem]" : "[--size:5rem]")}>{big}</Name>
          </p>
        ) : (starts || !ahead) && (
          <p className="mt-2.5 flex flex-wrap items-baseline gap-x-2.5 pb-0.5 whitespace-nowrap tabular-nums lg:mt-5 lg:pb-1.5">
            {/* Chinese characters are taller than the digits: smaller, so that they don't touch the next line. */}
            <span className="type-count -ml-0.5 uppercase max-[380px]:text-[min(4.5rem,25vw)] [&:lang(zh)]:text-[3.5rem]">{big}</span>
            {/* Long in some languages: smaller, so that it stays beside the time. */}
            <span className={small.length > 12 ? "type-name" : "type-title"}>{small}</span>
          </p>
        )}
        {moment === "next" && <p className="type-text mt-3">{text(t.joined ? "tournaments.nextIn" : "tournaments.nextJoin")}</p>}
        {ahead ? !t.joined && (
          <JoinButton t={t} joining={joining} className="btn btn-chalk pointer-events-auto mt-4 min-h-[52px] w-full" />
        ) : (
          <Link className="btn btn-chalk pointer-events-auto mt-3 min-h-[52px] w-full lg:mt-5" to={pathOf(t)}>
            {text("tournaments.pickPlayer")}
          </Link>
        )}
        {!ahead && <p className="mt-2 -mb-1 text-center text-[14px] font-medium lg:mt-3 lg:text-left">{text("tournaments.noPick")}</p>}
      </div>
    </div>
  )
}

/** One line for each thing to say: the round at the left, the stadium at the right. */
function LowCard({ play, first, joining }: { play: Play; first: boolean; joining: Joining }) {
  const { t, moment, round, player, left, stake, win } = play
  const time = formatLeft(left, false)
  const major = isSlam(t) || isMasters(t)
  const lines: Record<Play["moment"], ReactNode[]> = {
    join: [t.start && text("tournaments.from", { date: shortDate(t.start) })],
    next: [], // always big
    pick: [text("tournaments.pickPlayer"), text("tournaments.leftToPick", { left: time })],
    live: [<><Dot className="mr-3 inline-block align-[-4px]" />{player}</>, text("tournaments.ifWins", { count: stake })],
    picked: [player, text("tournaments.leftToChange", { left: time })],
    won: [t.state],
    waiting: [t.state],
  }
  const button = moment === "join" ? <JoinButton t={t} joining={joining} className="btn btn-sm" /> : first && moment === "picked" && (
    <Link className="btn btn-sm" to={pathOf(t)}>
      {text("tournaments.changePlayer")}
    </Link>
  )
  return (
      <div className="card press p-4 lg:flex lg:items-center lg:gap-8 lg:px-6" style={cardOf(t)}>
        <Link className="cover" to={pathOf(t)} aria-label={t.name} />
        <div className="pointer-events-none relative flex min-h-20 flex-1 items-center gap-4 lg:gap-6">
          {round && (
            <p className="type-name w-11 shrink-0 text-center lg:text-4xl">
              <span aria-hidden="true">{roundShort(round.name)}</span>
              <span className="sr-only">{roundName(round.name)}</span>
            </p>
          )}
          <div className="min-w-0 flex-1">
            {/* The text goes round the stadium. */}
            <Arena t={t} crowd={crowdOf(t)} px={[160, 220]} leans alive className={cn("float-right -mt-7 -mr-3 ml-2 lg:hidden", major ? "w-[36vw] max-w-[190px]" : "w-[32vw] max-w-[160px]")} />
            <h3>
              <Name className="type-name">{t.name}</Name>
            </h3>
            <p className="type-text mt-1.5 flex flex-wrap items-center gap-x-2 gap-y-1">
              <Badge category={t.category} />
              {entriesText(t)}
            </p>
            <Win win={win} className="mt-1.5" />
            {lines[moment].map((line, i) => line && <p key={i} className={cn("type-text", !i && "mt-1.5")}>{line}</p>)}
          </div>
        </div>
        {button && <div className="mt-4 grid lg:mt-0 lg:ml-auto lg:block">{button}</div>}
        <Arena t={t} crowd={crowdOf(t)} px={[160, 220]} leans alive className={cn("hidden lg:-my-9 lg:block", major ? "w-[230px]" : "w-[190px]")} />
      </div>
  )
}

/** My player went through. The first time this device shows it: balls in the air, behind the words. */
function Win({ win, className }: { win: Play["win"]; className: string }) {
  if (!win) return null
  return (
    <p className={cn("type-text", className)}>
      <Check className="mr-2 inline size-4 align-[-2px]" strokeWidth={3} aria-hidden="true" />
      {text("tournaments.playerWon", { player: win.player, points: win.points })}
    </p>
  )
}
