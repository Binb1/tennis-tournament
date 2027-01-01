import { Check, ChevronLeft, ChevronRight } from "lucide-react"
import { useMemo, useState, type ReactNode } from "react"
import { Link } from "react-router-dom"

import { AppShell, Empty, ErrorBox, Loading, TextTabs } from "@/components/court/AppShell"
import { Globe, type Pin } from "@/components/season/globe/Globe"
import { JoinButton, type Joining } from "@/components/season/Join"
import { FirstServe, MyPlace } from "@/components/season/MyPlace"
import { Arena, Badge, Block, Choice } from "@/components/season/Parts"
import { playsOf } from "@/components/season/plays"
import { isOn, isOver, pathOf, whenWords, currentSeason } from "@/components/season/season"
import { SeasonTitle } from "@/components/season/SeasonTitle"
import { StopCard } from "@/components/season/StopCard"
import { stopsOf, useTour, type Stop } from "@/components/season/tour"
import { YearLine } from "@/components/season/YearLine"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { rankSeason } from "@/lib/season"
import { useNow } from "@/lib/time"
import { smooth } from "@/lib/utils"

/** How many lines a list shows before "Show all". */
const SHORT = 6

/** My season: the tour on a globe with my route, then my year, my results and what comes next. */
export default function Season() {
  const uid = useAuth().session!.user.id
  const now = useNow(30_000)
  const { data, error, retry, joining } = useTour(uid, now)
  const [chosenYear, setChosenYear] = useState<number | null>(null)

  // Tests and drafts, only there for the admins, and what has no date yet, are not on the map of the year.
  const all = useMemo(() => (data ? stopsOf(data.calendar, data.me, now).filter((s) => !s.t.mark && s.t.start) : []), [data, now])
  const current = currentSeason(all.map((s) => s.t), now)
  const yearOf = (s: Stop) => s.t.start!.getFullYear()
  const years = [...new Set([current, ...all.filter((s) => s.me).map(yearOf)])].sort((a, b) => a - b)
  const year = chosenYear ?? current
  const stops = useMemo(() => all.filter((s) => s.t.start!.getFullYear() === year), [all, year])

  const title = (
    <>
      <SeasonTitle year={year} />
      {years.length > 1 && <div className="mt-2"><Choice label={t("tournaments.season")} value={year} onChange={setChosenYear} options={years.map((y) => ({ value: y, name: y }))} /></div>}
    </>
  )
  if (!data || !stops.length)
    return (
      <AppShell wide="page">
        {title}
        <div className="mt-6">
          {error ? <ErrorBox message={error} onRetry={retry} /> : !data ? <Loading /> : <Empty>{t("tournaments.empty")}</Empty>}
        </div>
      </AppShell>
    )
  const ranked = rankSeason((data.calendar.ranking ?? []).filter((r) => r.season === year))
  const me = ranked.find((r) => r.user_id === uid && r.tournaments_played > 0)
  return (
    <AppShell wide>
      <MySeason key={year} stops={stops} now={now} title={title} joining={joining}>
        {(mine) => (me ? <MyPlace ranked={ranked} me={me} /> : <FirstServe mine={mine} now={now} />)}
      </MySeason>
    </AppShell>
  )
}

function MySeason({ stops, now, title, joining, children }: { stops: Stop[]; now: number; title: ReactNode; joining: Joining; children: (mine: Stop[]) => ReactNode }) {
  const [pick, setPick] = useState<string | null>(null)
  const mine = stops.filter((s) => s.me)
  // Where I am now: what waits for me, else what I still play, else what comes next; then the same with the tournaments of others.
  const waiting = mine.find((s) => playsOf([s], now)[0]?.moment === "pick")
  const today = waiting ?? [mine.filter((s) => s.me!.alive), stops].flatMap((list) => list.find((s) => isOn(s.t)) ?? list.find((s) => !isOver(s.t)) ?? [])[0] ?? mine.at(-1) ?? stops.at(-1)!
  const chosen = stops.find((s) => s.t.id === pick) ?? today

  // On the globe: those whose place is known.
  const pins = useMemo(
    () =>
      stops.flatMap((s): Pin[] =>
        s.at ? [{ id: s.t.id, at: s.at, t: s.t, kind: !s.me ? "other" : s === waiting || (isOn(s.t) && s.me.alive) ? "now" : s.t.won ? "won" : s.run ? "done" : "mine" }] : [],
      ),
    [stops, waiting],
  )
  const legs = useMemo(() => stops.filter((s) => s.me && s.at), [stops])
  const route = useMemo(() => legs.map((s) => s.t.id), [legs])
  // The whole globe first. Once I choose a stop the camera comes closer, and more where there are many, as in Europe.
  const from = chosen.at
  const crowd = from ? pins.filter(({ at }) => Math.hypot((at[0] - from[0]) * 0.7, at[1] - from[1]) < 9).length : 0
  const close = !pick ? undefined : crowd > 5 ? 3.9 : crowd > 2 ? 3.5 : 3

  // The arrows go through my tournaments.
  const at = mine.indexOf(chosen)
  const place = stops.indexOf(chosen)
  const before = mine.findLast((s) => stops.indexOf(s) < place)
  const after = mine.find((s) => stops.indexOf(s) > place)
  const arrow = "btn size-12 bg-(--tone)! p-0!"

  return (
    <>
      {/* As wide as the window. */}
      <section aria-label={t("tour.map")} className="relative -mt-5 ml-[calc(50%-50vw)] w-screen overflow-clip md:-mt-8 lg:h-[780px]">
        {/* On a phone the title and its tabs come first, then the globe. */}
        <div className="mx-auto max-w-[600px] px-4 pt-5 lg:hidden">{title}</div>
        <Globe
          pins={pins}
          legs={route}
          done={legs.filter((s) => isOver(s.t)).length}
          chosen={chosen.t.id}
          onChoose={setPick}
          close={close}
          middle={(w, h) => (w < 1024 ? [w / 2, h * 0.53] : [w / 2 - 55, h * 0.5])}
          radius={(w, h) => Math.min(w < 1024 ? w * 0.43 : w * 0.27, h * 0.43)}
          className="relative h-[min(92vw,430px)] touch-pan-y lg:absolute lg:inset-0 lg:h-full"
        />
        {/* The title stays easy to read when the land comes under it. */}
        <div aria-hidden="true" className="pointer-events-none absolute inset-y-0 left-0 hidden w-[34%] bg-linear-to-r from-(--page) to-transparent opacity-85 lg:block" />
        <div className="pointer-events-none relative mx-auto flex h-full max-w-[1400px] flex-col px-4 lg:px-6 *:pointer-events-auto max-lg:max-w-[600px] lg:flex-row lg:items-start lg:justify-between lg:gap-8">
          <div className="max-lg:order-2 max-lg:mt-8 lg:w-[272px] lg:pt-8">
            <div className="mb-4 max-lg:hidden">{title}</div>
            {children(mine)}
          </div>
          {/* Its top never moves, and leaves room for the stadium that stands out of it. */}
          <div className="max-lg:order-1 lg:w-[364px] lg:pt-26">
            <StopCard stop={chosen} now={now} joining={joining} />
            {mine.length > 0 && (
              <div className="card mt-3 flex items-center justify-between gap-3 rounded-full! p-1">
                <button className={arrow} aria-label={t("tour.previous")} disabled={!before} onClick={() => before && setPick(before.t.id)}>
                  <ChevronLeft aria-hidden="true" />
                </button>
                {chosen !== today ? (
                  <button className="text-action" onClick={() => setPick(today.t.id)}>
                    {t("tour.backToNow")}
                  </button>
                ) : (
                  at >= 0 && <p className="type-text text-chalk/85">{t("tour.stop", { n: at + 1, total: mine.length })}</p>
                )}
                <button className={arrow} aria-label={t("tour.following")} disabled={!after} onClick={() => after && setPick(after.t.id)}>
                  <ChevronRight aria-hidden="true" />
                </button>
              </div>
            )}
          </div>
        </div>
      </section>

      <div className="mx-auto max-w-[1240px] pt-8">
        <YearLine stops={stops} now={now} chosen={chosen} onChoose={setPick} />
        <div className="mt-10 grid gap-x-8 lg:grid-cols-[minmax(0,1.35fr)_minmax(0,1fr)]">
          <Results stops={mine.filter((s) => isOver(s.t))} />
          <Ahead
            stops={stops.filter((s) => s.t.status === "registration")}
            now={now}
            joining={joining}
            onChoose={(id) => {
              setPick(id)
              window.scrollTo({ top: 0, behavior: smooth() })
            }}
          />
        </div>
      </div>
    </>
  )
}

/** What I played, the latest first. */
function Results({ stops }: { stops: Stop[] }) {
  const [all, setAll] = useState(false)
  const [sort, setSort] = useState<"latest" | "best">("latest")
  const latest = stops.toReversed()
  const list = sort === "best" ? latest.sort((a, b) => b.run!.points - a.run!.points) : latest
  return (
    <Block
      title={t("tour.results")}
      aside={stops.length > 1 && <TextTabs label={t("tour.order")} value={sort} onChange={setSort} options={[["latest", t("tour.latest")], ["best", t("tour.best")]]} className="-my-2.5" />}
    >
      {!stops.length && <Empty>{t("tour.noResults")}</Empty>}
      {stops.length > 0 && (
        <ul className="card hairlines overflow-clip">
          {list.slice(0, all ? undefined : SHORT).map(({ t: tour, run }) => (
            <li key={tour.id}>
              <Link to={pathOf(tour)} className="grid grid-cols-[72px_minmax(0,1fr)_auto] items-center gap-x-3 px-3 py-2 hover:bg-white/5 lg:px-5">
                <Arena t={tour} px={[72, 72]} leans className="-my-1 w-[72px]" />
                <span className="min-w-0">
                  <span className="type-label block truncate">{tour.place}</span>
                  <span className="type-text mt-1 flex items-center gap-2 text-chalk/85">
                    <Badge category={tour.category} short className="py-0.5" />
                    <span className="truncate">{tour.state}</span>
                  </span>
                </span>
                <span className="text-right">
                  <span className="type-name tabular-nums">{run!.points}</span>
                  <span className="type-text ml-1 text-chalk/85">{t("season.pts")}</span>
                </span>
              </Link>
            </li>
          ))}
        </ul>
      )}
      {stops.length > SHORT && (
        <button className="text-action mt-2" onClick={() => setAll(!all)}>
          {all ? t("tour.showLess") : t("tour.showAll", { count: stops.length })}
        </button>
      )}
    </Block>
  )
}

/** What comes next, mine or not: joined in one tap. */
function Ahead({ stops, now, joining, onChoose }: { stops: Stop[]; now: number; joining: Joining; onChoose: (id: string) => void }) {
  if (!stops.length) return null
  return (
    <Block title={t("tour.ahead")}>
      <ul className="card hairlines overflow-clip">
        {stops.slice(0, SHORT).map(({ t: tour }) => (
          <li key={tour.id} className="px-3 lg:px-5">
            <div className="flex min-h-[74px] items-center gap-3">
              <button onClick={() => onChoose(tour.id)} className="min-w-0 flex-1 self-stretch py-2 text-left">
                <span className="type-label block truncate">{tour.place}</span>
                <span className="type-text mt-1 flex items-center gap-2 text-chalk/85">
                  <Badge category={tour.category} short className="py-0.5" />
                  {whenWords(tour.start!, now)}
                </span>
              </button>
              {tour.joined ? (
                <span className="capsule bg-canvas">
                  <Check className="size-3.5" strokeWidth={3.5} aria-hidden="true" />
                  {t("tournaments.stateJoined")}
                </span>
              ) : (
                tour.joinable && <JoinButton t={tour} joining={joining} className="btn btn-sm" />
              )}
            </div>
            {joining.failed?.id === tour.id && <div className="pb-3"><ErrorBox message={joining.failed.message} /></div>}
          </li>
        ))}
      </ul>
      <Link to="/tournois" className="text-action mt-2">
        {t("tour.wholeCalendar")}
      </Link>
    </Block>
  )
}
