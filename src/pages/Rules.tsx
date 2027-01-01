import { Check, Lock, X } from "lucide-react"
import type { ReactNode } from "react"
import { Link } from "react-router-dom"

import { AppShell, Box } from "@/components/court/AppShell"
import { Flag } from "@/components/court/PlayerLabel"
import { PickMoment } from "@/components/motion/Animations"
import { Ball } from "@/components/motion/Ball"
import { Trophy } from "@/components/motion/Trophy"
import { HowToTitle } from "@/components/rules/HowToTitle"
import { TryIt } from "@/components/rules/TryIt"
import { useAuth } from "@/lib/auth"
import { t, type MsgKey } from "@/lib/i18n"
import { formatTime } from "@/lib/time"
import { cn } from "@/lib/utils"

/** The reference text: a title, then its points. */
const RULES: MsgKey[][] = [
  ["rules.pickTitle", "rules.pick1", "rules.pick2", "rules.pick3", "rules.pick4"],
  ["rules.lockTitle", "rules.lock1", "rules.lock2", "rules.lock3", "rules.lock4"],
  ["rules.outTitle", "rules.out1", "rules.out2", "rules.out3", "rules.out4"],
  ["rules.winTitle", "rules.win1", "rules.win2"],
  ["rules.championTitle", "rules.champion1", "rules.champion2"],
  ["rules.reprieveTitle", "rules.reprieve1", "rules.reprieve2"],
  ["rules.seasonTitle", "rules.season1", "rules.season2", "rules.season3", "rules.season4"],
]
/** Four favourites, the first two already used. */
const FAVOURITES = ["ESP", "ITA", "GER", "SRB"]

/** How the game works: play it, then four pictures, then every rule. Public: linked from the footer, the landing included. */
export default function Rules() {
  const { session } = useAuth()
  const clock = (hour: number, minute: number) => formatTime(new Date(2027, 0, 1, hour, minute).getTime())
  return (
    <AppShell bare={!session} wide="page">
      <HowToTitle />
      <p className="type-title mb-6 max-w-[20ch] text-balance [--size:2rem] lg:hidden">{t("rules.tagline")}</p>
      <TryIt />

      <h2 className="type-head mt-12 mb-3">{t("game.four")}</h2>
      <div className="grid gap-4 sm:grid-cols-2">
        <Fact title={t("game.stayTitle")} line={t("game.stayLine")}>
          <span className="flex items-center gap-7">
            {([["won", Check], ["lost", X]] as const).map(([result, Icon]) => (
              <span key={result} className="flex items-center gap-2.5">
                <span className="[zoom:1.35]">
                  <PickMoment result={result} />
                </span>
                <Icon className="size-6" strokeWidth={3} />
              </span>
            ))}
          </span>
        </Fact>
        <Fact title={t("game.onceTitle")} line={t("game.onceLine")}>
          <span className="flex items-center gap-2">
            {FAVOURITES.map((code, i) => (
              <span key={code} className={cn("relative grid size-14 place-items-center rounded-full border-2 text-2xl", i < 2 ? "border-white/40" : "border-white bg-white/10")}>
                <Flag code={code} className={cn(i < 2 && "opacity-45")} />
                {i < 2 && <span className="absolute h-0.5 w-16 -rotate-45 bg-white" />}
              </span>
            ))}
          </span>
        </Fact>
        <Fact title={t("game.lockTitle")} line={t("game.lockLine")}>
          {/* The line of the day: the picks are open, they lock, the first match starts. */}
          <span className="type-text relative block h-20 w-full max-w-[330px]">
            <span className="absolute top-0 left-0">{t("game.changeMind")}</span>
            <span className="absolute top-9 left-0 h-1.5 w-[62%] rounded-full bg-white" />
            <span className="absolute top-9 right-0 h-1.5 w-[38%] rounded-full bg-white/25" />
            <span className="absolute top-[19px] left-[62%] grid size-10 -translate-x-1/2 place-items-center rounded-full bg-white text-ink">
              <Lock className="size-5" strokeWidth={2.5} />
            </span>
            <span className="absolute top-[29px] left-[88%] -translate-x-1/2">
              <Ball className="w-5" />
            </span>
            <span className="absolute top-[62px] left-[62%] -translate-x-1/2 font-semibold tabular-nums">{clock(10, 50)}</span>
            <span className="absolute top-[62px] left-[88%] -translate-x-1/2 font-semibold tabular-nums">{clock(11, 0)}</span>
          </span>
        </Fact>
        <Fact title={t("game.winTitle")} line={t("game.winLine")}>
          <span className="flex items-end gap-5">
            <Trophy metal="gold" level="grand_slam" className="h-22" />
            <span className="grid grid-cols-6 gap-1.5 pb-1">
              {Array.from({ length: 24 }, (_, i) => <span key={i} className={cn("size-3.5 rounded-full", i === 8 || i === 15 ? "bg-white" : "bg-white/22")} />)}
            </span>
          </span>
        </Fact>
      </div>

      <h2 className="type-head mt-12 mb-3">{t("game.every")}</h2>
      <div className="card hairlines overflow-clip">
        {RULES.map(([title, ...lines]) => (
          <details key={title} className="group">
            <summary className="flex min-h-14 cursor-pointer list-none items-center justify-between gap-3 px-4 text-[1.0625rem] font-semibold hover:bg-white/5 lg:px-6 [&::-webkit-details-marker]:hidden">
              {t(title)}
              <span aria-hidden="true" className="text-2xl font-medium transition-transform group-open:rotate-45">
                +
              </span>
            </summary>
            <ul className="list-disc space-y-2 px-4 pb-5 pl-9 leading-normal text-chalk/90 marker:text-white/50 lg:pl-11">
              {lines.map((line) => (
                <li key={line} className="max-w-[68ch]">
                  {t(line)}
                </li>
              ))}
            </ul>
          </details>
        ))}
      </div>

      <p className="mt-6 flex flex-wrap gap-x-6">
        <Link to="/points" className="text-action">
          {t("game.howPoints")}
        </Link>
        <Link to={session ? "/tournois" : "/connexion"} className="text-action">
          {session ? t("rules.seeTournaments") : t("rules.loginToPlay")}
        </Link>
      </p>
    </AppShell>
  )
}

/** A rule as a picture, its name and one line. */
function Fact({ title, line, children }: { title: string; line: string; children: ReactNode }) {
  return (
    <Box className="flex flex-col p-5 lg:p-6">
      <div aria-hidden="true" className="flex h-32 items-center justify-center">
        {children}
      </div>
      <h3 className="type-head mt-4">{title}</h3>
      <p className="type-text mt-1 text-chalk/85">{line}</p>
    </Box>
  )
}
