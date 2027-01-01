import { Check } from "lucide-react"
import type { ReactNode } from "react"
import { Link } from "react-router-dom"

import { JoinButton, type Joining } from "@/components/season/Join"
import { flatOf, in3D } from "@/components/season/arenas"
import { Arena, Badge, Block, Dot, Name } from "@/components/season/Parts"
import type { Play, Week } from "@/components/season/plays"
import { cardOf, crowdOf, entriesText, isMasters, isSlam, pathOf, whenWords, wholeDay } from "@/components/season/season"
import { ErrorBox } from "@/components/court/AppShell"
import { Flag } from "@/components/court/PlayerLabel"
import { roundName, roundShort, t as text } from "@/lib/i18n"
import { formatLeft } from "@/lib/time"
import { cn } from "@/lib/utils"

/** Not mine yet, or not started. */
const isAhead = ({ moment }: Play) => moment === "join" || moment === "next"
const canSignUp = (play: Play) => isAhead(play) && !play.t.joined

/** Something to do in it. */
const isOpen = (play: Play) => play.moment === "pick" || canSignUp(play)

/** What to do now, week by week: this one, then the one that comes, so that nobody forgets to sign up. */
export function ToDo({ weeks, now, joining }: { weeks: Week[]; now: number; joining: Joining }) {
  // Only one card of the page has the main action.
  const main = weeks.flatMap((week) => week.plays).find(isOpen)
  return weeks.map(({ ahead, plays }, i) => {
    const title = !i && ahead < 2 ? undefined : ahead === 1 ? text("tour.nextWeek") : plays.length > 1 ? text("tour.ahead") : undefined
    return <Plays key={ahead} title={title} plays={plays} main={main} now={now} joining={joining} />
  })
}

/** One play alone: the big card when there is something to do, else the low one. Several: side by side. */
function Plays({ title, plays, main, now, joining }: { title?: string; plays: Play[]; main?: Play; now: number; joining: Joining }) {
  const [play] = plays
  if (plays.length > 1)
    return <SideBySide title={title ?? text(plays.some((p) => p.t.joined) ? "tour.yourWeek" : "tournaments.joinOpen")} plays={plays} main={main} now={now} joining={joining} />
  const titles: Partial<Record<Play["moment"], string>> = { pick: text("tournaments.toDo"), join: text("tournaments.joinOpen"), next: text("tournaments.next") }
  const big = play.moment in titles
  return (
    <Block title={title ?? titles[play.moment] ?? (play.player || play.win ? text("tournaments.yourPicks", { count: 1 }) : text("tournaments.onNow"))} over={big}>
      <div className="animate-arrive">
        {big ? <BigCard play={play} main={play === main} now={now} joining={joining} /> : <LowCard play={play} />}
        <Failed play={play} joining={joining} />
      </div>
    </Block>
  )
}

const Failed = ({ play, joining }: { play: Play; joining: Joining }) =>
  joining.failed?.id === play.t.id && <div className="mt-2"><ErrorBox message={joining.failed.message} /></div>

/** Two or three to a row on a computer, one under the other on a phone. */
function SideBySide({ title, plays, main, now, joining }: { title: string; plays: Play[]; main?: Play; now: number; joining: Joining }) {
  const three = plays.length === 3 || plays.length > 4
  return (
    <Block title={title} over>
      <ul className={cn("animate-arrive grid gap-x-5 gap-y-16", three ? "lg:grid-cols-3" : "lg:grid-cols-2")}>
        {plays.map((play, i) => (
          <li key={play.t.id} className="flex min-w-0 flex-col">
            <WeekCard play={play} first={i === 0} main={play === main} small={three} now={now} joining={joining} />
            <Failed play={play} joining={joining} />
          </li>
        ))}
      </ul>
    </Block>
  )
}

/** One tournament beside others: the stadium over the edge of its card, where I stand, then the button, all at the same height as in the next card. */
function WeekCard({ play, first, main, small, now, joining }: { play: Play; first: boolean; main: boolean; small: boolean; now: number; joining: Joining }) {
  const { t, moment, round, player, country, left, stake, win } = play
  const ahead = isAhead(play)
  // Nothing once it has started: I can still join some.
  const starts = ahead && t.start && whenWords(t.start, now)
  const [big, rest] = leftParts(left)
  const actions: Partial<Record<Play["moment"], string>> = { pick: text("tournaments.pickPlayer"), picked: text("tournaments.changePlayer"), live: text("tour.follow") }
  const notes: Partial<Record<Play["moment"], string>> = {
    pick: text("tournaments.noPick"),
    picked: text("tournaments.leftToChange", { left: formatLeft(left, false) }),
    live: text("tournaments.ifWins", { count: stake }),
    next: text(t.joined ? "tournaments.nextIn" : "tournaments.nextJoin"),
  }
  const button = cn("btn pointer-events-auto mt-4 min-h-[52px] w-full", main && "btn-chalk")
  return (
    <div className="card flex flex-1 flex-col p-4 lg:p-6" style={cardOf(t)}>
      <Link className="cover" to={pathOf(t)} aria-label={t.name} />
      <Arena t={t} crowd="full" px={[360, 480]} alive className={cn("-mt-16 mb-2 self-center", small ? "w-[min(100%,300px)]" : "w-[min(100%,400px)]", !first && "max-lg:-mt-14 max-lg:w-[62%]")} />
      <div className="pointer-events-none relative flex flex-1 flex-col">
        <h3>
          <Name className={cn("type-title", small ? "[--size:2rem]" : "lg:[--size:2.5rem]")}>{t.name}</Name>
        </h3>
        <p className="type-text mt-2 flex flex-wrap items-center gap-x-2 gap-y-1">
          <Badge category={t.category} />
          {ahead ? t.start && wholeDay(t.start) : round && roundName(round.name)}
          <span className="text-chalk/85">{entriesText(t)}</span>
        </p>
        <div className="mt-auto pt-4">
          <Win win={win} className="mb-3" />
          {moment === "pick" && (
            <p className="flex flex-wrap items-baseline gap-x-2.5 whitespace-nowrap tabular-nums">
              <span className="type-count -ml-0.5 uppercase [&:lang(zh)]:text-[3.5rem]">{big}</span>
              <span className={small || rest.length > 12 ? "type-name" : "type-title"}>{rest}</span>
            </p>
          )}
          {player && moment !== "pick" && (
            <State label={moment === "live" ? text("tour.onCourt") : text("tour.yourPlayer")}>
              <span className="type-name flex items-center gap-2.5">
                {moment === "live" && <Dot />}
                <Flag code={country} className="font-sans text-[1.5rem]" />
                <span className="min-w-0 [overflow-wrap:anywhere]">{player}</span>
              </span>
            </State>
          )}
          {starts && (
            <State label={text("tournaments.starts")}>
              <span className="type-title">{starts}</span>
            </State>
          )}
          {!player && !starts && moment !== "pick" && <p className="type-name flex min-h-19 items-center">{t.state}</p>}
          {canSignUp(play) ? (
            <JoinButton t={t} joining={joining} className={button} />
          ) : (
            <Link to={pathOf(t)} className={button}>
              {actions[moment] ?? text("tour.see")}
            </Link>
          )}
          <p className="mt-3 text-center text-[14px] font-medium">{notes[moment] ?? "\u00a0"}</p>
        </div>
      </div>
    </div>
  )
}

/** A quiet word over what it says, as high as the time left of the card beside it. */
const State = ({ label, children }: { label: string; children: ReactNode }) => (
  <div className="flex min-h-19 flex-col justify-center gap-1">
    <p className="type-text text-chalk/85">{label}</p>
    {children}
  </div>
)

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
function BigCard({ play, main, now, joining }: { play: Play; main: boolean; now: number; joining: Joining }) {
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
          <JoinButton t={t} joining={joining} className={cn("btn pointer-events-auto mt-4 min-h-[52px] w-full", main && "btn-chalk")} />
        ) : (
          <Link className={cn("btn pointer-events-auto mt-3 min-h-[52px] w-full lg:mt-5", main && "btn-chalk")} to={pathOf(t)}>
            {text("tournaments.pickPlayer")}
          </Link>
        )}
        {!ahead && <p className="mt-2 -mb-1 text-center text-[14px] font-medium lg:mt-3 lg:text-left">{text("tournaments.noPick")}</p>}
      </div>
    </div>
  )
}

/** One line for each thing to say: the round at the left, the stadium at the right. */
function LowCard({ play }: { play: Play }) {
  const { t, moment, round, player, left, stake, win } = play
  const major = isSlam(t) || isMasters(t)
  const lines: ReactNode[] =
    moment === "live"
      ? [<><Dot className="mr-3 inline-block align-[-4px]" />{player}</>, text("tournaments.ifWins", { count: stake })]
      : moment === "picked"
        ? [player, text("tournaments.leftToChange", { left: formatLeft(left, false) })]
        : [t.state]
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
          {lines.map((line, i) => <p key={i} className={cn("type-text", !i && "mt-1.5")}>{line}</p>)}
        </div>
      </div>
      {moment === "picked" && (
        <div className="mt-4 grid lg:mt-0 lg:ml-auto lg:block">
          <Link className="btn btn-sm" to={pathOf(t)}>
            {text("tournaments.changePlayer")}
          </Link>
        </div>
      )}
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
